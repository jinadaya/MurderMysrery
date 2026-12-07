class_name InterrogationSession
extends RefCounted
## Одна партия-допрос с подозреваемым (раздел 6).
## Интерфейс (TableView) создаёт сессию через runtime.start_interrogation()
## и вызывает play_card(). Всё состояние хранится в CaseState, поэтому
## партию можно прервать и продолжить позже.

enum Kind {
	REVEALED,      ## Перевёрнута карта подозреваемого, получено показание.
	CONTRADICTION, ## Ложь накрыта, получено Противоречие.
	MISS,          ## Мимо, напряжение +1.
	REPEAT,        ## Карту уже показывали — ничего не происходит.
	SILENT,        ## Подозреваемый молчит.
}

class PlayResult:
	var kind: Kind = Kind.MISS
	var suspect_card: SuspectCardData
	var matched_tags: Array[StringName] = []
	var gained: Array[CardData] = []
	## Реплика подозреваемого в ответ.
	var line: String = ""
	var became_silent: bool = false

var runtime: CaseRuntime
var suspect: SuspectData


func _init(p_runtime: CaseRuntime, p_suspect: SuspectData) -> void:
	runtime = p_runtime
	suspect = p_suspect


## Начало партии: знакомство, вступительное заявление, приветствие.
## Возвращает реплику приветствия.
func begin() -> String:
	runtime.meet_suspect(suspect)
	for sc in present_cards():
		if sc.is_opening_statement and not is_revealed(sc):
			_reveal(sc)
	return runtime.say(suspect, &"greeting")


func st() -> CaseState.SuspectState:
	return runtime.state.get_suspect(suspect.id)


## Карты подозреваемого, лежащие на столе (открытые и закрытые).
func present_cards() -> Array[SuspectCardData]:
	var out: Array[SuspectCardData] = []
	for sc in suspect.hand:
		if sc != null and runtime.is_suspect_card_present(suspect, sc):
			out.append(sc)
	return out


func is_revealed(sc: SuspectCardData) -> bool:
	return st().revealed.has(String(sc.id))


func is_contradicted(sc: SuspectCardData) -> bool:
	return st().contradicted.has(String(sc.id))


func hidden_cards() -> Array[SuspectCardData]:
	var out: Array[SuspectCardData] = []
	for sc in present_cards():
		if not is_revealed(sc):
			out.append(sc)
	return out


## Открытая ложь, ещё не накрытая.
func open_lies() -> Array[SuspectCardData]:
	var out: Array[SuspectCardData] = []
	for sc in present_cards():
		if sc.is_lie() and is_revealed(sc) and not is_contradicted(sc):
			out.append(sc)
	return out


func is_finished() -> bool:
	return st().silent or hidden_cards().is_empty() and open_lies().is_empty()


func tension() -> int:
	return st().tension


func max_tension() -> int:
	return runtime.max_tension(suspect)


## Карты игрока, которые можно выкладывать в допросе.
func playable_cards() -> Array[CardData]:
	return runtime.get_hand_of([
		GameTypes.CardType.EVIDENCE, GameTypes.CardType.TESTIMONY,
		GameTypes.CardType.KNOWLEDGE, GameTypes.CardType.PERSON,
		GameTypes.CardType.PLACE, GameTypes.CardType.CONTRADICTION,
	])


func play_card(card: CardData) -> PlayResult:
	var r := PlayResult.new()
	var s := st()
	if s.silent:
		r.kind = Kind.SILENT
		r.line = runtime.say(suspect, &"silent")
		return r
	if s.played.has(String(card.id)):
		r.kind = Kind.REPEAT
		r.line = runtime.say(suspect, &"repeat", card.id)
		return r
	s.played.append(String(card.id))

	# 1. Накрыть ложь.
	var lie := DuelRules.find_contradicted_lie(open_lies(), card)
	if lie != null:
		s.contradicted.append(String(lie.id))
		r.kind = Kind.CONTRADICTION
		r.suspect_card = lie
		if lie.contradiction_card != null:
			runtime.give_card(lie.contradiction_card)
			r.gained.append(lie.contradiction_card)
		runtime.bus.contradiction_found.emit(suspect.id, lie.contradiction_card)
		r.line = runtime.say(suspect, &"contradiction", lie.id)
		return r

	# 2. Перевернуть карту с общим тегом.
	var sc := DuelRules.find_reveal(hidden_cards(), card)
	if sc != null:
		r.kind = Kind.REVEALED
		r.suspect_card = sc
		r.matched_tags = card.common_tags(sc.tags)
		r.gained = _reveal(sc)
		r.line = runtime.say(suspect, &"revealed", sc.id)
		return r

	# 3. Мимо.
	r.kind = Kind.MISS
	s.tension += 1
	runtime.bus.suspect_tension_changed.emit(suspect.id, s.tension, max_tension())
	if s.tension >= max_tension():
		s.silent = true
		r.became_silent = true
		runtime.bus.suspect_silenced.emit(suspect.id)
		r.line = runtime.say(suspect, &"silent")
	else:
		r.line = runtime.say(suspect, &"miss", card.id)
	return r


func _reveal(sc: SuspectCardData) -> Array[CardData]:
	var gained: Array[CardData] = []
	st().revealed.append(String(sc.id))
	runtime.bus.suspect_card_revealed.emit(suspect.id, sc.id)
	if sc.text != "":
		runtime.bus.line_spoken.emit(suspect.id, sc.text)
	if sc.reveals_testimony != null and not runtime.has_card(sc.reveals_testimony.id):
		runtime.give_card(sc.reveals_testimony)
		gained.append(sc.reveals_testimony)
	EffectData.apply_all(sc.on_reveal_effects, runtime)
	return gained
