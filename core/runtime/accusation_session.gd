class_name AccusationSession
extends RefCounted
## Финальная дуэль (раздел 7). Две фазы.
##
## 1. ВЕРСИЯ ОБВИНЯЕМОГО. Он выкладывает свою историю вечера по времени
##    (SuspectData.story). Игрок выбирает звено и кладёт карту:
##    ложь ломается верной картой, правду не сломать ничем — каждая неудачная
##    попытка стоит 1 убедительности, обвиняемый защищается репликой.
##    Сломана вся ложь — защита рухнула.
## 2. ВАША ВЕРСИЯ. Игрок выкладывает мотив, место, время и орудие и
##    предъявляет обвинение. Время — только карта времени («18:00»).
##    Орудие — сам предмет, а если его не нашли — любая карта, которая на
##    него указывает (ChainLinkAnswer.fallback_cards: «Колотая рана»):
##      4 из 4 — признание;
##      3 из 4 — с шансом mode.partial_confession_chance он раскалывается
##               и сам рассказывает, как было (неверный пункт исправляется);
##               иначе держится, но один пункт можно заменить и предъявить снова;
##      меньше — обвинение провалено.
##
## Поток для интерфейса:
##   var a := runtime.start_accusation(suspect)   # или start_judge_hearing()
##   a.begin()
##   фаза STORY:   a.attack(statement, card) -> StepResult
##   фаза VERSION: a.place(link, card); a.present() -> StepResult
##   a.withdraw() — отозвать обвинение (провал)
##
## Суд (дело без обвиняемого): спорим с официальной версией судьи
## (CaseData.judge.story). Вашей версии у суда нет.
##   • Убийцы в деле нет: сломали всю ложь версии суда — дело закрыто, победа.
##   • Убийца есть (версия суда — «несчастный случай»): сломали хоть одно
##     звено — суд не принимает несчастный случай и возвращает дело на
##     дорасследование (RETURNED; в режиме с CASE_CLOSED — провал).
##     Не сломали ничего (сдались или кончилась убедительность) — дело
##     закрыто как несчастный случай: плохая концовка, убийца ушёл.

enum Status { IN_PROGRESS, CONFESSION, FAILED, RETURNED }
enum Phase { STORY, VERSION, DONE }

class StepResult:
	var ok: bool = true
	## Ошибка ввода (карта не подходит) — состояние не изменилось.
	var error: String = ""
	## Звено сломано.
	var broken: bool = false
	## Вся ложь сломана — переход к вашей версии.
	var defense_collapsed: bool = false
	## Звено сломано, но он отступил на запасную версию (fallback).
	var retreated: bool = false
	## Реплика обвиняемого.
	var line: String = ""
	## Для present(): сколько пунктов совпало.
	var correct: int = -1
	## 3 из 4 и повезло: он сам рассказал, как было.
	var partial_confession: bool = false
	## 3 из 4 и не повезло: можно заменить один пункт.
	var can_fix: bool = false
	## Какой пункт был неверен (если признался при 3 из 4), иначе -1.
	var corrected_link: int = -1

var runtime: CaseRuntime
## Обвиняемый или судья (если no_accused).
var accused: SuspectData
## Дело закрывается без обвиняемого — спор с судьёй.
var no_accused := false
var conviction: int
var status: Status = Status.IN_PROGRESS
var phase: Phase = Phase.STORY
## Версия обвиняемого в этой дуэли (своя или собранная движком).
var story: Array[StoryStatementData] = []
## Текущее звено на каждой позиции версии (после отступлений — fallback).
var current: Array[StoryStatementData] = []
## Что он говорил на позиции раньше (для показа зачёркнутым).
var history: Array = []
## Позиции, где ложь сломана окончательно.
var broken_slots: Array[int] = []
## Пункт вашей версии -> карта.
var placed: Dictionary = {}
## Сколько раз уже предъявляли версию (вторая попытка — после «можно заменить»).
var presentations := 0
## Пункт, который уже заменили после 3 из 4 (-1 — ещё не меняли).
var fixed_link := -1
## Пункты, зафиксированные после первой попытки: менять можно только один.
var _locked_after_first: Dictionary = {}
## Последняя реплика противника (признание, «вы ничего не доказали»...).
var final_line := ""
var _tried: Array[String] = []


func _init(p_runtime: CaseRuntime, p_accused: SuspectData, p_no_accused := false) -> void:
	runtime = p_runtime
	accused = p_accused
	no_accused = p_no_accused
	conviction = runtime.mode.player_conviction
	story = _build_story()
	for st in story:
		current.append(st)
		history.append([])


## Если автор не написал версию — собираем заглушку, чтобы дуэль
## работала по тем же правилам.
func _build_story() -> Array[StoryStatementData]:
	var out: Array[StoryStatementData] = []
	for st in accused.story:
		if st != null:
			out.append(st)
	if not out.is_empty():
		return out
	var st := StoryStatementData.new()
	st.id = &"auto"
	if no_accused:
		# Автор не написал версию суда (валидатор предупредит): суд говорит
		# одно утверждение, которое ломается любой уликой.
		var murder := runtime.case_data.culprit != null
		st.text = "Это был **несчастный случай**." if murder else "Это было **убийство**."
		st.defense = "Суду нужны факты, а не фантазии."
		st.is_lie = true
		for c in runtime.case_data.all_cards():
			if c.type == GameTypes.CardType.EVIDENCE:
				st.broken_by.append(c)
	elif is_accused_culprit():
		# Убийца без версии: сразу переходим к вашей версии.
		return out
	else:
		st.text = "Я этого не делал(а)."
		st.defense = "Можете проверять сколько угодно — это правда."
	out.append(st)
	return out


func is_accused_culprit() -> bool:
	return not no_accused and runtime.case_data.culprit != null and runtime.case_data.culprit.id == accused.id


## Верно ли выбран «противник»: настоящий убийца, или судья, когда
## убийцы в деле нет.
func is_correct_target() -> bool:
	if no_accused:
		return runtime.case_data.culprit == null
	return is_accused_culprit()


## Звено можно сломать: это ложь, и противник выбран верно (невиновному
## сломать нечего). У суда ложь ломается всегда — что из этого выйдет,
## решает _on_judge_break().
func _breakable(st: StoryStatementData) -> bool:
	if st == null or not st.is_lie or st.irrelevant:
		return false
	if no_accused:
		return true
	return is_accused_culprit()


func begin() -> String:
	runtime.state.accusation_attempts_used += 1
	if _all_lies_broken():
		_enter_version_phase()
	return runtime.say(accused, &"accused")


func is_finished() -> bool:
	return status != Status.IN_PROGRESS


func is_broken(st: StoryStatementData) -> bool:
	return broken_slots.has(current.find(st))


## Звенья версии в их текущем виде.
func statements() -> Array[StoryStatementData]:
	return current


## Подсказка к звену, если режим их показывает.
func hint_for(st: StoryStatementData) -> String:
	return st.hint if runtime.mode.show_story_hints else ""


## Карты, которыми можно ломать версию.
func attack_cards() -> Array[CardData]:
	return runtime.get_hand_of(DuelRules.ATTACK_TYPES)


func was_tried(st: StoryStatementData, card: CardData) -> bool:
	return _tried.has("%s|%s" % [st.id, card.id])


func attack(st: StoryStatementData, card: CardData) -> StepResult:
	var r := StepResult.new()
	if is_finished() or phase != Phase.STORY:
		r.ok = false
		r.error = "Сейчас нельзя спорить с версией."
		return r
	if st == null or card == null or not current.has(st):
		r.ok = false
		r.error = "Выберите звено и карту."
		return r
	if st.irrelevant:
		r.ok = false
		r.error = "Это к делу не относится — не тратьте на это время."
		return r
	if is_broken(st):
		r.ok = false
		r.error = "Это звено уже сломано."
		return r
	if was_tried(st, card):
		r.ok = false
		r.error = "Эту карту против этого звена вы уже пробовали."
		return r
	_tried.append("%s|%s" % [st.id, card.id])

	if _breakable(st) and DuelRules.breaks_statement(st, card, accused):
		var idx := current.find(st)
		r.broken = true
		r.line = st.broken_line
		if r.line != "":
			runtime.bus.line_spoken.emit(accused.id, r.line)
		runtime.bus.statement_broken.emit(accused.id, st.id)
		if st.fallback != null:
			# Отступает на запасную версию — её тоже придётся ломать.
			history[idx].append(st)
			current[idx] = st.fallback
			r.retreated = true
		else:
			broken_slots.append(idx)
		if no_accused and runtime.case_data.culprit != null:
			# Суд видит: несчастным случаем это не было.
			_finish(Status.RETURNED)
		elif not r.retreated and _all_lies_broken():
			r.defense_collapsed = true
			_enter_version_phase()
		return r

	conviction -= 1
	r.line = st.defense if st.defense != "" else runtime.say(accused, &"deflect", st.id)
	if st.defense != "":
		runtime.bus.line_spoken.emit(accused.id, st.defense)
	if conviction <= 0:
		_finish(Status.FAILED)
	return r


## Суд при живом убийце: игрок принимает версию «несчастный случай».
func accepts_accident() -> bool:
	return no_accused and runtime.case_data.culprit != null


## Отозвать обвинение (например, понял, что обвинил не того). В суде при
## живом убийце — согласиться с несчастным случаем.
func withdraw() -> void:
	if not is_finished():
		_finish(Status.FAILED)


func _all_lies_broken() -> bool:
	var any := false
	for i in current.size():
		if _breakable(current[i]) or broken_slots.has(i):
			any = true
			if not broken_slots.has(i):
				return false
	# Версия без лжи у верного противника (автор не написал) — тоже «рухнула».
	return any or (is_correct_target() and not _has_any_lie())


func _has_any_lie() -> bool:
	for st in story:
		if st.is_lie and not st.irrelevant:
			return true
	return false


func _enter_version_phase() -> void:
	if no_accused:
		_finish(Status.CONFESSION)
		return
	phase = Phase.VERSION
	runtime.bus.accusation_phase_changed.emit(&"version")


# ------------------------------------------------------------ ваша версия

func links() -> Array[GameTypes.ChainLink]:
	return DuelRules.VERSION_LINKS


func cards_for_link(link: GameTypes.ChainLink) -> Array[CardData]:
	var out: Array[CardData] = []
	for c in runtime.get_hand():
		if DuelRules.can_place_in_link(link, c):
			out.append(c)
	return out


## Можно ли сейчас менять пункт (после 3 из 4 — только один).
func can_change(link: GameTypes.ChainLink) -> bool:
	if phase != Phase.VERSION or is_finished():
		return false
	if presentations == 0:
		return true
	return fixed_link == -1 or fixed_link == link


func place(link: GameTypes.ChainLink, card: CardData) -> StepResult:
	var r := StepResult.new()
	if not can_change(link):
		r.ok = false
		r.error = "Этот пункт уже не изменить." if presentations > 0 else "Сейчас нельзя выкладывать версию."
		return r
	if not DuelRules.can_place_in_link(link, card):
		r.ok = false
		r.error = "Эта карта не подходит к пункту «%s»." % GameTypes.chain_link_name(link)
		return r
	if presentations > 0:
		var prev: CardData = _locked_after_first.get(link)
		if prev != null and prev.id != card.id:
			fixed_link = link
		elif prev != null and prev.id == card.id and fixed_link == link:
			fixed_link = -1
	placed[link] = card
	return r


func is_version_complete() -> bool:
	for l in links():
		if not placed.has(l):
			return false
	return true


func correct_links() -> int:
	return DuelRules.count_correct(runtime.case_data, placed, runtime.get_hand())


## Предъявить вашу версию.
func present() -> StepResult:
	var r := StepResult.new()
	if phase != Phase.VERSION or is_finished():
		r.ok = false
		r.error = "Сейчас нельзя предъявить версию."
		return r
	if not is_version_complete():
		r.ok = false
		r.error = "Заполните все пункты: мотив, место, время, орудие."
		return r
	presentations += 1
	var n := correct_links()
	r.correct = n
	var total := links().size()
	if n >= total:
		_finish(Status.CONFESSION)
		return r
	if n == total - 1 and presentations == 1:
		if runtime.rng.randf() < runtime.mode.partial_confession_chance:
			r.partial_confession = true
			r.corrected_link = _wrong_link()
			_finish(Status.CONFESSION)
			return r
		r.can_fix = true
		r.line = runtime.say(accused, &"holds")
		_locked_after_first = placed.duplicate()
		return r
	_finish(Status.FAILED)
	return r


func _wrong_link() -> int:
	for l in links():
		var ans := runtime.case_data.answer_for(l)
		if ans != null and not ans.accepts(placed.get(l), runtime.get_hand()):
			return l
	return -1


## Верная карта для пункта (для рассказа обвиняемого при 3 из 4).
func right_card_for(link: int) -> CardData:
	var ans := runtime.case_data.answer_for(link)
	if ans == null:
		return null
	for c in ans.accepted_cards:
		if c != null:
			return c
	return null


func _finish(s: Status) -> void:
	status = s
	phase = Phase.DONE
	var won := s == Status.CONFESSION
	var accident := s == Status.FAILED and accepts_accident()
	var result := {
		"status": s,
		"returned": s == Status.RETURNED,
		"accident": accident,
		"won": won,
		"accused": &"" if no_accused else accused.id,
		"no_accused": no_accused,
		"correct_culprit": is_correct_target(),
		"correct_links": correct_links(),
		"total_links": 0 if no_accused else links().size(),
		"case_closed": false,
		"line": "",
	}
	if won:
		runtime.state.case_outcome = "won"
		result["line"] = runtime.say(accused, &"confess")
	elif s == Status.RETURNED:
		result["line"] = runtime.say(accused, &"returned")
		if runtime.mode.accusation_fail_rule == GameTypes.AccusationFailRule.CASE_CLOSED:
			runtime.lose_case("court")
			result["case_closed"] = true
		else:
			# Дорасследование: попытка не тратится.
			runtime.state.accusation_attempts_used -= 1
	elif accident:
		# Дело закрыто как несчастный случай — убийца ушёл.
		result["line"] = runtime.say(accused, &"acquitted")
		runtime.lose_case("accident")
		result["case_closed"] = true
	else:
		# Невиновного обвинить можно — это обычная неудачная попытка.
		# Проигрыш — только когда обвинение доведено до конца: попыток больше нет.
		result["line"] = runtime.say(accused, &"acquitted")
		if runtime.accusation_attempts_left() <= 0:
			var wrong := not no_accused and not is_correct_target()
			runtime.lose_case("wrong_accused" if wrong else "not_convinced")
			result["case_closed"] = true
		else:
			# Вторая попытка с потерями: карты, выложенные в вашу версию, сгорают
			# (места и время остаются — их не потерять).
			for link in placed:
				var c: CardData = placed[link]
				if c.type != GameTypes.CardType.PLACE and c.type != GameTypes.CardType.TIME:
					runtime.remove_card(c.id)
	final_line = result["line"]
	runtime.bus.accusation_finished.emit(result)
