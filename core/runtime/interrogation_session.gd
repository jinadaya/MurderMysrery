class_name InterrogationSession
extends RefCounted
## Допрос (раздел 6): вопросы, ответы и попытки их оспорить.
##
##   var s := runtime.start_interrogation(suspect)
##   s.begin()                    -> приветствие («Что вам нужно?»)
##   s.questions()                -> вопросы, которые ещё не задавали
##   s.ask(sc)                    -> AskResult: ответ, полученные показания
##   s.answers()                  -> прозвучавшие ответы
##   s.follow_ups(sc)             -> уточнения по **жирным словам** ответа
##   s.ask(follow_up)             -> то же, что вопрос
##   s.challenge(sc, card)        -> PlayResult: оспорить ответ картой
##
## Вопросы и уточнения ничего не стоят. Оспорить ложь верной картой —
## получить Противоречие (и правду). Карта, открывающая уточнение, — тоже
## удача. Иначе собеседник объясняется, напряжение +1; на максимуме он
## замолкает до новой улики.
## Всё состояние — в CaseState, разговор можно прервать и продолжить.

enum Kind {
	CONTRADICTION, ## Ложь накрыта, получено Противоречие.
	FOLLOW_UP,     ## Карта открыла уточнение.
	MISS,          ## Мимо, напряжение +1.
	REPEAT,        ## Эту карту против этого ответа уже пробовали.
	SILENT,        ## Подозреваемый молчит.
	ALREADY,       ## Ложь уже накрыта.
}

class AskResult:
	var answer: SuspectCardData
	var gained: Array[CardData] = []
	## Ответ (text) — для удобства интерфейса.
	var line: String = ""

class PlayResult:
	var kind: Kind = Kind.MISS
	var suspect_card: SuspectCardData
	var gained: Array[CardData] = []
	## Реплика подозреваемого в ответ.
	var line: String = ""
	var became_silent: bool = false
	## Открытые этим ходом уточнения (правда после Противоречия и т.п.).
	var revealed: Array[SuspectCardData] = []

var runtime: CaseRuntime
var suspect: SuspectData


func _init(p_runtime: CaseRuntime, p_suspect: SuspectData) -> void:
	runtime = p_runtime
	suspect = p_suspect


## Начало разговора: знакомство, приветствие, слова «без вопроса».
## Возвращает реплику приветствия.
func begin() -> String:
	runtime.meet_suspect(suspect)
	var greeting := runtime.say(suspect, &"greeting")
	for sc in present_cards():
		if sc.is_opening() and not is_revealed(sc):
			_reveal(sc)
	return greeting


func st() -> CaseState.SuspectState:
	return runtime.state.get_suspect(suspect.id)


## Все вопросы/ответы этой партии (кроме ещё скрытых).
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


## Вопросы верхнего уровня, которые ещё можно задать.
func questions() -> Array[SuspectCardData]:
	var out: Array[SuspectCardData] = []
	for sc in present_cards():
		if not sc.is_follow_up() and not sc.is_opening() and not is_revealed(sc) and is_available(sc):
			out.append(sc)
	return out


## Закрытые темы: всё, что собеседник ещё может рассказать (рубашкой вверх).
## Правда, которую открывает только Противоречие, сюда не входит — это секрет.
func closed_topics() -> Array[SuspectCardData]:
	var out: Array[SuspectCardData] = []
	for sc in present_cards():
		if not is_revealed(sc) and not sc.opened_by_contradiction:
			out.append(sc)
	return out


## Уточнения к ответу, которые можно открыть по жирному слову прямо сейчас.
## (Скрытая метка уточнения = его keyword = жирное слово в ответе.)
func follow_ups(sc: SuspectCardData) -> Array[SuspectCardData]:
	var out: Array[SuspectCardData] = []
	for child in present_cards():
		if child.parent == sc.id and child.keyword != "" and not is_revealed(child) and is_available(child):
			out.append(child)
	return out


## Уточнение доступно: ответ-родитель прозвучал, условия выполнены,
## а если оно — правда после лжи, то ложь уже накрыта.
func is_available(sc: SuspectCardData) -> bool:
	if not sc.is_follow_up():
		return ConditionData.all_met(sc.conditions, runtime)
	var p := suspect.find_card(sc.parent)
	if p == null or not is_revealed(p):
		return false
	if sc.opened_by_contradiction and not is_contradicted(p):
		return false
	return ConditionData.all_met(sc.conditions, runtime)


## Прозвучавшие ответы — в порядке, в котором их услышали.
func answers() -> Array[SuspectCardData]:
	var out: Array[SuspectCardData] = []
	for id in st().revealed:
		var sc := suspect.find_card(StringName(id))
		if sc != null:
			out.append(sc)
	return out


func is_silent() -> bool:
	return st().silent


func tension() -> int:
	return st().tension


func max_tension() -> int:
	return runtime.max_tension(suspect)


## Карты, которыми можно оспаривать ответы.
func challenge_cards() -> Array[CardData]:
	return runtime.get_hand_of(DuelRules.ATTACK_TYPES)


## Пробовали ли уже эту карту против этого ответа.
func was_tried(sc: SuspectCardData, card: CardData) -> bool:
	return st().played.has(_key(sc, card))


func ask(sc: SuspectCardData) -> AskResult:
	var r := AskResult.new()
	r.answer = sc
	if st().silent or sc == null or not is_available(sc):
		r.line = runtime.say(suspect, &"silent")
		return r
	if not is_revealed(sc):
		r.gained = _reveal(sc)
	r.line = sc.text
	return r


func challenge(sc: SuspectCardData, card: CardData) -> PlayResult:
	var r := PlayResult.new()
	r.suspect_card = sc
	var s := st()
	if s.silent:
		r.kind = Kind.SILENT
		r.line = runtime.say(suspect, &"silent")
		return r
	if is_contradicted(sc):
		r.kind = Kind.ALREADY
		return r
	if was_tried(sc, card):
		r.kind = Kind.REPEAT
		r.line = runtime.say(suspect, &"repeat", card.id)
		return r
	s.played.append(_key(sc, card))

	if sc.can_be_contradicted_by(card):
		s.contradicted.append(String(sc.id))
		r.kind = Kind.CONTRADICTION
		if sc.contradiction_card != null and not runtime.has_card(sc.contradiction_card.id):
			runtime.give_card(sc.contradiction_card)
			r.gained.append(sc.contradiction_card)
		runtime.bus.contradiction_found.emit(suspect.id, sc.contradiction_card)
		runtime.notify_event(TriggerData.Event.CONTRADICTION, suspect.id)
		r.line = runtime.say(suspect, &"contradiction", sc.id)
		for child in present_cards():
			if child.parent == sc.id and child.opened_by_contradiction and not is_revealed(child) and is_available(child):
				r.gained.append_array(_reveal(child))
				r.revealed.append(child)
		return r

	for child in present_cards():
		if child.parent == sc.id and child.is_opened_by_card(card) and not is_revealed(child) and is_available(child):
			r.kind = Kind.FOLLOW_UP
			r.gained.append_array(_reveal(child))
			r.revealed.append(child)
			r.line = child.text
			return r

	r.kind = Kind.MISS
	s.tension += 1
	runtime.bus.suspect_tension_changed.emit(suspect.id, s.tension, max_tension())
	if s.tension >= max_tension():
		s.silent = true
		r.became_silent = true
		runtime.bus.suspect_silenced.emit(suspect.id)
		runtime.notify_event(TriggerData.Event.SUSPECT_SILENCED, suspect.id)
		r.line = runtime.say(suspect, &"silent")
	else:
		r.line = sc.defense if sc.defense != "" else runtime.say(suspect, &"miss", sc.id)
	return r


static func _key(sc: SuspectCardData, card: CardData) -> String:
	return "%s|%s" % [sc.id, card.id]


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
	runtime.notify_event(TriggerData.Event.ANSWER_REVEALED, suspect.id)
	return gained
