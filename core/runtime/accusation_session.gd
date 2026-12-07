class_name AccusationSession
extends RefCounted
## Финальная дуэль обвинения (раздел 7): игрок по очереди выкладывает пять
## звеньев, обвиняемый отвечает опровержениями, игрок их перебивает.
##
## Поток для интерфейса:
##   var a := runtime.start_accusation(suspect)
##   a.begin()
##   loop:
##     a.current_link()                 -> какое звено сейчас
##     a.place_link(card)               -> StepResult (может вернуть опровержение)
##     если a.pending_refutation != null:
##         a.counter(card) / a.concede() -> StepResult
##   пока a.is_finished() == false

const LINK_ORDER: Array[GameTypes.ChainLink] = [
	GameTypes.ChainLink.MOTIVE,
	GameTypes.ChainLink.WEAPON,
	GameTypes.ChainLink.PLACE,
	GameTypes.ChainLink.KILLER,
	GameTypes.ChainLink.PROOF,
]

enum Status { IN_PROGRESS, CONFESSION, FAILED }

class StepResult:
	var ok: bool = true
	## Ошибка ввода (карта не подходит) — состояние не изменилось.
	var error: String = ""
	var refutation: RefutationData
	var countered: bool = false
	var damage: int = 0
	var line: String = ""

var runtime: CaseRuntime
var accused: SuspectData
var conviction: int
var composure: int
var status: Status = Status.IN_PROGRESS
## Звено -> выложенная карта.
var placed: Dictionary = {}
## Карты, уже потраченные в дуэли (повторно класть нельзя).
var used_cards: Array[StringName] = []
var pending_refutation: RefutationData
var _link_index := 0
var _used_refutations: Array[RefutationData] = []
var _refutations: Array[RefutationData] = []


func _init(p_runtime: CaseRuntime, p_accused: SuspectData) -> void:
	runtime = p_runtime
	accused = p_accused
	conviction = runtime.mode.player_conviction
	composure = accused.composure if accused.composure > 0 else runtime.mode.default_composure
	_refutations = accused.refutations.duplicate()
	# Правило «невиновный защищается легко»: если автор дела не дал
	# невиновному непробиваемого алиби — добавляем его автоматически.
	if not is_accused_culprit():
		var has_unbeatable := false
		for r in _refutations:
			if r != null and r.unbeatable:
				has_unbeatable = true
		if not has_unbeatable:
			var alibi := RefutationData.new()
			alibi.id = &"auto_alibi"
			alibi.link = GameTypes.ChainLink.KILLER
			alibi.unbeatable = true
			alibi.text = "Я этого не делал(а), и вы ничем этого не докажете."
			_refutations.append(alibi)


func is_accused_culprit() -> bool:
	return runtime.case_data.culprit != null and runtime.case_data.culprit.id == accused.id


func begin() -> String:
	runtime.state.accusation_attempts_used += 1
	return runtime.say(accused, &"accused")


func is_finished() -> bool:
	return status != Status.IN_PROGRESS


func current_link() -> int:
	return LINK_ORDER[_link_index] if _link_index < LINK_ORDER.size() else -1


## Опровержения, которые увидит игрок (если режим показывает подсказки).
func visible_refutations() -> Array[RefutationData]:
	var out: Array[RefutationData] = []
	if runtime.mode.show_refutation_hints:
		for r in _refutations:
			if r != null:
				out.append(r)
	return out


## Карты, которые можно положить в текущее звено.
func cards_for_current_link() -> Array[CardData]:
	var out: Array[CardData] = []
	var link := current_link()
	if link < 0:
		return out
	for c in runtime.get_hand():
		if not used_cards.has(c.id) and DuelRules.can_place_in_link(link, c):
			out.append(c)
	return out


## Карты, которыми можно попробовать перебить опровержение.
func cards_for_counter() -> Array[CardData]:
	var out: Array[CardData] = []
	for c in runtime.get_hand():
		if not used_cards.has(c.id) and c.type != GameTypes.CardType.ACTION and c.type != GameTypes.CardType.ITEM:
			out.append(c)
	return out


func place_link(card: CardData) -> StepResult:
	var r := StepResult.new()
	var link := current_link()
	if is_finished() or pending_refutation != null or link < 0:
		r.ok = false
		r.error = "Сейчас нельзя класть звено."
		return r
	if used_cards.has(card.id) or not DuelRules.can_place_in_link(link, card):
		r.ok = false
		r.error = "Эта карта не подходит для звена «%s»." % GameTypes.chain_link_name(link)
		return r
	placed[link] = card
	used_cards.append(card.id)

	var ref := _next_refutation(link)
	if ref != null:
		pending_refutation = ref
		_used_refutations.append(ref)
		r.refutation = ref
		r.line = ref.text
		runtime.bus.line_spoken.emit(accused.id, ref.text)
		return r

	# Опровергнуть нечем — звено бьёт по самообладанию.
	r.damage = _damage_for(link)
	composure -= r.damage
	_advance()
	return r


func counter(card: CardData) -> StepResult:
	var r := StepResult.new()
	if pending_refutation == null:
		r.ok = false
		r.error = "Нечего перебивать."
		return r
	if used_cards.has(card.id):
		r.ok = false
		r.error = "Эта карта уже на столе."
		return r
	used_cards.append(card.id)
	r.refutation = pending_refutation
	if DuelRules.counters(pending_refutation, card):
		r.countered = true
		r.damage = _damage_for(current_link())
		composure -= r.damage
	else:
		conviction -= 1
	pending_refutation = null
	_advance()
	return r


## Игрок не отбивает опровержение.
func concede() -> StepResult:
	var r := StepResult.new()
	r.refutation = pending_refutation
	conviction -= 1
	pending_refutation = null
	_advance()
	return r


func _damage_for(link: int) -> int:
	var idx := LINK_ORDER.find(link)
	var prev: CardData = placed.get(LINK_ORDER[idx - 1]) if idx > 0 else null
	return DuelRules.link_damage(prev, placed.get(link), runtime.mode.coherence_bonus)


func _next_refutation(link: int) -> RefutationData:
	for ref in _refutations:
		if ref != null and ref.link == link and not _used_refutations.has(ref):
			return ref
	return null


func _advance() -> void:
	if composure <= 0:
		_finish(Status.CONFESSION)
		return
	if conviction <= 0:
		_finish(Status.FAILED)
		return
	_link_index += 1
	if _link_index >= LINK_ORDER.size():
		# Все звенья выложены, но обвиняемый держится.
		_finish(Status.FAILED)


## Сколько звеньев выложено верно (по CaseData.solution).
func correct_links() -> int:
	var n := 0
	for link in placed:
		if link == GameTypes.ChainLink.KILLER:
			if is_accused_culprit() and accused.person_card != null and placed[link].id == accused.person_card.id:
				n += 1
			continue
		var ans := runtime.case_data.answer_for(link)
		if ans != null and ans.accepts(placed[link]):
			n += 1
	return n


func _finish(s: Status) -> void:
	status = s
	var won := s == Status.CONFESSION
	var result := {
		"won": won,
		"accused": accused.id,
		"correct_culprit": is_accused_culprit(),
		"correct_links": correct_links(),
		"total_links": LINK_ORDER.size(),
		"case_closed": false,
		"line": "",
	}
	if won:
		runtime.state.case_outcome = "won"
		result["line"] = runtime.say(accused, &"confess")
	else:
		result["line"] = runtime.say(accused, &"acquitted")
		if runtime.accusation_attempts_left() <= 0:
			runtime.state.case_outcome = "closed"
			result["case_closed"] = true
		else:
			# Вторая попытка с потерями: выложенные карты сгорают.
			for link in placed:
				var c: CardData = placed[link]
				if c.type != GameTypes.CardType.PERSON and c.type != GameTypes.CardType.PLACE:
					runtime.remove_card(c.id)
	runtime.bus.accusation_finished.emit(result)
