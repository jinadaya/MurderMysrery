class_name CaseRuntime
extends RefCounted
## «Движок» одного прохождения дела: связывает статичные данные (CaseData),
## настройки режима (ModeSettings) и изменяемое состояние (CaseState).
##
## Все изменения состояния идут через методы этого класса — он же
## рассылает сигналы в EventBus. Эффекты, условия, сессии допроса и финала
## работают только через него. Интерфейс тоже вызывает только его методы
## (обычно через GameState.runtime).
##
## Не зависит от дерева сцен: в тестах создаётся напрямую с отдельным bus.

var case_data: CaseData
var mode: ModeSettings
var state: CaseState
## Объект с сигналами EventBus (автозагрузка или тестовый экземпляр).
var bus: Node
## Случайность финала (шанс признания при 3 из 4). В тестах можно задать seed.
var rng := RandomNumberGenerator.new()

## Буфер текстов: пока идёт обработка действия, show_text копит тексты
## сюда, чтобы вернуть их в результате (InspectResult.texts).
var _capture: Array = []
var _capturing := false
## Глубина вложенных событий: триггер может вызвать событие, которое
## запустит другой триггер. Ограничение спасает от бесконечной петли.
var _event_depth := 0
const MAX_EVENT_DEPTH := 16


func _init(p_case: CaseData, p_mode: ModeSettings, p_bus: Node, p_state: CaseState = null) -> void:
	case_data = p_case
	mode = p_mode
	bus = p_bus
	state = p_state
	rng.randomize()


## Начать новое дело. deck — выбранные игроком предметы и знания.
## campaign_facts — снимок фактов кампании (CampaignRuntime.facts_snapshot());
## пусто — дело без кампании, и оно обязано решаться и так.
func start_new(deck: Array[CardData], campaign_facts: Dictionary = {}) -> void:
	state = CaseState.new()
	state.case_id = String(case_data.id)
	state.mode_id = String(mode.id)
	state.campaign_facts = campaign_facts.duplicate()
	for f in case_data.starting_flags:
		state.flags[String(f)] = true
	for loc in case_data.locations:
		if loc != null and not loc.starts_locked:
			state.unlocked_locations.append(String(loc.id))
		if loc == null:
			continue
		for insp in loc.inspectables:
			if insp != null:
				state.get_inspectable(insp.id).unlocked = not insp.starts_hidden
	for c in case_data.starting_cards:
		_add_card_silent(c)
	for c in deck:
		_add_card_silent(c)
	bus.case_started.emit(case_data)
	notify_event(TriggerData.Event.CASE_STARTED)
	refresh_questions()


# =========================================================================
#  Карты
# =========================================================================

func has_card(card_id: StringName) -> bool:
	return state.hand.has(String(card_id))


## Карты игрока (без пула действий).
func get_hand() -> Array[CardData]:
	var out: Array[CardData] = []
	for id in state.hand:
		var c := case_data.get_card(StringName(id))
		if c != null:
			out.append(c)
	return out


## Карты игрока определённых типов.
func get_hand_of(types: Array) -> Array[CardData]:
	var out: Array[CardData] = []
	for c in get_hand():
		if types.has(c.type):
			out.append(c)
	return out


## Карты, доступные в мини-игре со слотами: действия + рука.
func get_inspect_cards() -> Array[CardData]:
	var out: Array[CardData] = []
	out.append_array(case_data.action_cards)
	for c in get_hand():
		if c.type in [GameTypes.CardType.ITEM, GameTypes.CardType.KNOWLEDGE, GameTypes.CardType.EVIDENCE, GameTypes.CardType.TAROT]:
			out.append(c)
	return out


## Колода для конкретного слота мини-игры: слот «Действие» показывает
## только действия, «Инструмент» — предметы, «Знание» — знания,
## «Любая карта» — всё, что можно выложить на объект.
func get_cards_for_slot(slot: SlotDefinition) -> Array[CardData]:
	var out: Array[CardData] = []
	for c in get_inspect_cards():
		if slot.accepts(c):
			out.append(c)
	return out


func get_charges(card_id: StringName) -> int:
	return state.charges.get(String(card_id), -1)


## Можно ли сейчас использовать карту (у предмета остались заряды).
func is_card_usable(card: CardData) -> bool:
	if card == null:
		return false
	if card.type == GameTypes.CardType.ACTION:
		return true
	return has_card(card.id) and get_charges(card.id) != 0


func give_card(card: CardData) -> void:
	if card == null or has_card(card.id):
		return
	_add_card_silent(card)
	bus.card_gained.emit(card)
	_check_reopen(card)
	_check_unsilence(card)
	notify_event(TriggerData.Event.CARD_GAINED, card.id)
	if card.is_campaign_thread():
		bus.taro_thread_found.emit(card.campaign_thread, card)
		notify_event(TriggerData.Event.TARO_THREAD_FOUND, card.campaign_thread)
	# Карты, которые приходят вместе с этой (например, «18:00» к показанию).
	for extra in card.reveals:
		give_card(extra)


func remove_card(card_id: StringName) -> void:
	var key := String(card_id)
	if not state.hand.has(key):
		return
	state.hand.erase(key)
	bus.card_removed.emit(case_data.get_card(card_id))


func _add_card_silent(card: CardData) -> void:
	if card == null or has_card(card.id):
		return
	state.hand.append(String(card.id))
	if card.is_campaign_thread() and not state.campaign_threads.has(String(card.campaign_thread)):
		state.campaign_threads.append(String(card.campaign_thread))
	if card.type == GameTypes.CardType.ITEM and card.charges >= 0:
		state.charges[String(card.id)] = mode.scaled_charges(card.charges)


func _spend_charge(card: CardData) -> void:
	var key := String(card.id)
	if not state.charges.has(key):
		return
	state.charges[key] = max(0, state.charges[key] - 1)
	bus.card_charges_changed.emit(card, state.charges[key])


# =========================================================================
#  Флаги, тексты
# =========================================================================

func get_flag(flag: StringName) -> bool:
	return state.flags.get(String(flag), false)


func set_flag(flag: StringName, value: bool = true) -> void:
	if get_flag(flag) == value:
		return
	state.flags[String(flag)] = value
	bus.flag_changed.emit(flag, value)
	notify_event(TriggerData.Event.FLAG_CHANGED, flag)


# =========================================================================
#  Счётчики
# =========================================================================

## Значение счётчика (0, если его ни разу не меняли).
func get_counter(counter: StringName) -> int:
	return int(state.counters.get(String(counter), 0))


func set_counter(counter: StringName, value: int) -> void:
	if get_counter(counter) == value and state.counters.has(String(counter)):
		return
	state.counters[String(counter)] = value
	bus.counter_changed.emit(counter, value)
	notify_event(TriggerData.Event.COUNTER_CHANGED, counter)


func add_counter(counter: StringName, delta: int) -> void:
	set_counter(counter, get_counter(counter) + delta)


# =========================================================================
#  Триггеры дела
# =========================================================================

## Сообщить движку о событии: он проверит триггеры дела (CaseData.triggers).
## Вызывают сам CaseRuntime и сессии допроса/финала. subject — id того,
## с чем событие случилось (карта, флаг, локация, персонаж...).
func notify_event(event: TriggerData.Event, subject: StringName = &"") -> void:
	if state == null:
		return
	if not case_data.triggers.is_empty():
		_run_triggers(event, subject)
	# Вопросы блокнота проверяем после триггеров: триггер мог дать ответ.
	refresh_questions()


func _run_triggers(event: TriggerData.Event, subject: StringName) -> void:
	if _event_depth >= MAX_EVENT_DEPTH:
		push_warning("Триггеры: слишком длинная цепочка событий (петля?), остановлено на %s:%s." % [TriggerData.event_name(event), subject])
		return
	_event_depth += 1
	for t in case_data.triggers:
		if t == null or not t.matches(event, subject):
			continue
		var key := String(t.id)
		if t.is_once() and state.fired_triggers.has(key):
			continue
		if not ConditionData.all_met(t.conditions, self):
			continue
		# Отмечаем ДО эффектов: если эффект вызовет то же событие,
		# once-триггер не сработает второй раз.
		if t.is_once():
			state.fired_triggers.append(key)
		bus.trigger_fired.emit(t.id)
		EffectData.apply_all(t.effects, self)
	_event_depth -= 1


func show_text(text: String) -> void:
	if text == "":
		return
	if _capturing:
		_capture.append(text)
	state.journal.append(text)
	bus.text_shown.emit(text)


## Повод для подсказки обучения. Показывает первую подходящую
## непоказанную подсказку дела (HintData) и возвращает её (или null).
## trigger вида "inspect_opened:fireplace" подходит и подсказкам с
## поводом "inspect_opened".
func trigger_hint(trigger: StringName) -> HintData:
	var full := String(trigger)
	var base := full.get_slice(":", 0)
	for h in case_data.hints:
		if h == null or state.shown_hints.has(String(h.id)):
			continue
		var t := String(h.trigger)
		if t != full and t != base:
			continue
		if mode.vague_hints and not h.show_in_vague_modes:
			continue
		if not ConditionData.all_met(h.conditions, self):
			continue
		state.shown_hints.append(String(h.id))
		bus.hint_shown.emit(h)
		return h
	return null


# =========================================================================
#  Доска выводов
# =========================================================================

## Карты, которые можно класть на доску: всё, кроме действий и карт времени
## (время нужно только для вашей версии в финале).
func get_board_cards() -> Array[CardData]:
	var out: Array[CardData] = []
	for c in get_hand():
		if c.type != GameTypes.CardType.ACTION and c.type != GameTypes.CardType.TIME:
			out.append(c)
	return out


func is_deduction_done(d: DeductionData) -> bool:
	return d != null and state.deductions_done.has(String(d.id))


## Сделанные выводы — в порядке, в котором их сделали.
func get_done_deductions() -> Array[DeductionData]:
	var out: Array[DeductionData] = []
	for id in state.deductions_done:
		for d in case_data.deductions:
			if d != null and String(d.id) == id:
				out.append(d)
	return out


static func _pair_signature(a: CardData, b: CardData) -> String:
	var ids := [String(a.id), String(b.id)]
	ids.sort()
	return "+".join(ids)


## Главное действие доски: игрок связал нитью две карты.
## Ошибка ничего не стоит (доска — место подумать), но в Шерлоке не
## подсказывает, что игрок был близко.
func try_deduce(a: CardData, b: CardData) -> DeductionResult:
	var res := DeductionResult.new()
	if a == null or b == null or a.id == b.id or not has_card(a.id) or not has_card(b.id) \
			or a.type == GameTypes.CardType.ACTION or b.type == GameTypes.CardType.ACTION:
		res.outcome = DeductionResult.Outcome.INVALID
		res.texts.append("Свяжите две разные карты из своих.")
		return res
	var sig := _pair_signature(a, b)
	if state.deduction_tried.has(sig):
		var prev: String = state.deduction_tried[sig]
		res.outcome = DeductionResult.Outcome.REPEAT
		for d in case_data.deductions:
			if d != null and String(d.id) == prev:
				res.deduction = d
				res.texts.append(mode.pick_text(d.text, d.text_vague))
		if res.texts.is_empty() or res.texts[0] == "":
			res.texts = ["Эти карты вы уже сопоставляли."]
		return res
	var found: DeductionData = null
	for d in case_data.deductions:
		if d != null and d.matches(a, b) and ConditionData.all_met(d.conditions, self):
			found = d
			break
	if found != null and is_deduction_done(found):
		state.deduction_tried[sig] = String(found.id)
		res.outcome = DeductionResult.Outcome.REPEAT
		res.deduction = found
		res.texts.append("Этот вывод вы уже сделали.")
		return res
	if found == null:
		state.deduction_tried[sig] = ""
		res.outcome = DeductionResult.Outcome.WRONG
		if mode.deduction_close_hint and (_card_in_open_deduction(a) or _card_in_open_deduction(b)):
			res.outcome = DeductionResult.Outcome.CLOSE
			res.texts.append("Что-то в этом есть… но одной из карт не хватает пары.")
		else:
			res.texts.append("Нет, эти факты никак не связаны.")
		return res
	state.deduction_tried[sig] = String(found.id)
	state.deductions_done.append(String(found.id))
	var hand_before := state.hand.duplicate()
	var effects: Array = []
	var t := mode.pick_text(found.text, found.text_vague)
	if t != "":
		var st := ShowTextEffect.new()
		st.text = t
		effects.append(st)
	if found.result_card != null:
		var g := GiveCardEffect.new()
		g.card = found.result_card
		effects.append(g)
	effects.append_array(found.effects)
	res.texts.assign(_run_effects_capturing(effects,
		notify_event.bind(TriggerData.Event.DEDUCTION_MADE, found.id)))
	for id in state.hand:
		if not hand_before.has(id):
			res.gained.append(case_data.get_card(StringName(id)))
	res.outcome = DeductionResult.Outcome.SUCCESS
	res.deduction = found
	bus.deduction_made.emit(found)
	return res


func _card_in_open_deduction(c: CardData) -> bool:
	for d in case_data.deductions:
		if d != null and not is_deduction_done(d) and d.uses_card(c) and ConditionData.all_met(d.conditions, self):
			return true
	return false


# =========================================================================
#  Блокнот
# =========================================================================

enum QuestionStatus { HIDDEN, OPEN, ANSWERED }


func question_status(q: QuestionData) -> QuestionStatus:
	var key := String(q.id)
	if state.answered_questions.has(key):
		return QuestionStatus.ANSWERED
	if state.opened_questions.has(key):
		return QuestionStatus.OPEN
	return QuestionStatus.HIDDEN


## Вопросы блокнота в порядке дела: сначала открытые, потом решённые.
func get_notebook() -> Array[QuestionData]:
	var open: Array[QuestionData] = []
	var done: Array[QuestionData] = []
	for q in case_data.questions:
		if q == null:
			continue
		match question_status(q):
			QuestionStatus.OPEN: open.append(q)
			QuestionStatus.ANSWERED: done.append(q)
	return open + done


## Проверить вопросы блокнота: какие появились, какие решены. Вызывается
## после каждого события (notify_event); можно вызвать и вручную.
## Решённым вопрос становится, только если он уже появился, — поэтому
## игрок всегда видит вопрос раньше ответа (кроме случая, когда оба
## условия выполнились одним действием: тогда он сразу появляется решённым).
func refresh_questions() -> void:
	for q in case_data.questions:
		if q == null:
			continue
		var key := String(q.id)
		if state.answered_questions.has(key):
			continue
		if not state.opened_questions.has(key):
			if not ConditionData.all_met(q.opens_when, self):
				continue
			state.opened_questions.append(key)
			bus.question_opened.emit(q)
		if not q.answered_when.is_empty() and ConditionData.all_met(q.answered_when, self):
			state.answered_questions.append(key)
			bus.question_answered.emit(q)


# =========================================================================
#  Ватсон
# =========================================================================

## Сколько подсказок Ватсона ещё можно взять (-1 — без ограничений).
func watson_left() -> int:
	if mode.watson_hints < 0:
		return -1
	return max(0, mode.watson_hints - state.watson_used)


## «Спросить Ватсона»: подсказка о следующем шаге. Повторный вопрос про
## тот же шаг даёт подсказку подробнее. Платная (если в режиме подсказки
## ограничены) только новая информация: повтор того же текста бесплатен.
func ask_watson() -> String:
	var advice := Watson.advise(self)
	var text := advice.text
	var mark := advice.key
	var last := state.watson_last
	var repeat := false
	if last == advice.key + "#d" or (last == advice.key and advice.detailed == ""):
		repeat = true
		text = advice.detailed if last.ends_with("#d") else advice.text
		mark = last
	elif last == advice.key:
		text = advice.detailed
		mark = advice.key + "#d"
	if not repeat:
		if watson_left() == 0:
			return "Ватсон разводит руками: «Дальше вы сами, мой друг»."
		state.watson_used += 1
	state.watson_last = mark
	bus.watson_advised.emit(text)
	return text


# =========================================================================
#  Кампания и Таро
# =========================================================================
## Дело не знает кампанию: оно читает снимок фактов, сделанный в начале,
## и копит свои находки (нити, факты, подсказки Таро) в CaseState. Кампания
## (CampaignRuntime.record_case) забирает их, когда дело завершено.

## Есть ли факт кампании: из снимка на начало дела или записанный этим делом.
func has_campaign_fact(fact: StringName) -> bool:
	var key := String(fact)
	return state.campaign_facts.has(key) or state.campaign_facts_set.has(key)


func set_campaign_fact(fact: StringName) -> void:
	var key := String(fact)
	if key == "" or state.campaign_facts_set.has(key):
		return
	state.campaign_facts_set.append(key)
	# Условия «Факт кампании» могли стать верными — как при смене флага.
	notify_event(TriggerData.Event.ANY_CHANGE)


## Найденные в этом деле нити Таро (id).
func found_threads() -> Array[String]:
	return state.campaign_threads.duplicate()


## Подсказки Таро, которые можно вытянуть прямо сейчас.
func available_taro_hints() -> Array[TaroHintData]:
	var out: Array[TaroHintData] = []
	for h in case_data.taro_hints:
		if h != null and not state.taro_hints_drawn.has(String(h.id)) \
				and ConditionData.all_met(h.conditions, self):
			out.append(h)
	return out


func has_taro_hints() -> bool:
	return not case_data.taro_hints.is_empty()


## «Вытянуть карту Таро»: первая доступная подсказка. Каждая вытянутая
## карта — очко Таро в счёте кампании. null — Таро молчит (всё вытянуто
## или подсказки ещё закрыты условиями).
func draw_taro_hint() -> TaroHintData:
	var avail := available_taro_hints()
	if avail.is_empty():
		return null
	var h := avail[0]
	state.taro_hints_drawn.append(String(h.id))
	var t := taro_hint_text(h)
	state.journal.append("Таро: %s" % t)
	bus.taro_hint_drawn.emit(h, t)
	notify_event(TriggerData.Event.TARO_HINT_DRAWN, h.id)
	return h


func taro_hint_text(h: TaroHintData) -> String:
	return mode.pick_text(h.text, h.text_vague)


## Вытянутые подсказки — по порядку.
func drawn_taro_hints() -> Array[TaroHintData]:
	var out: Array[TaroHintData] = []
	for id in state.taro_hints_drawn:
		var h := case_data.find_taro_hint(StringName(id))
		if h != null:
			out.append(h)
	return out


# =========================================================================
#  Локации
# =========================================================================

func is_location_available(loc_id: StringName) -> bool:
	return state.unlocked_locations.has(String(loc_id))


func unlock_location(loc_id: StringName) -> void:
	if is_location_available(loc_id):
		return
	state.unlocked_locations.append(String(loc_id))
	bus.location_unlocked.emit(loc_id)
	notify_event(TriggerData.Event.LOCATION_UNLOCKED, loc_id)


## Вызывать при входе в диораму. Выдаёт карту «Место» при первом визите.
func visit_location(loc_id: StringName) -> void:
	var key := String(loc_id)
	if state.visited_locations.has(key):
		return
	state.visited_locations.append(key)
	bus.location_visited.emit(loc_id)
	var loc := case_data.find_location(loc_id)
	if loc != null and loc.place_card != null:
		give_card(loc.place_card)
	notify_event(TriggerData.Event.LOCATION_VISITED, loc_id)


# =========================================================================
#  Объекты со слотами
# =========================================================================

func is_inspectable_available(insp: InspectableData) -> bool:
	if insp == null:
		return false
	return state.get_inspectable(insp.id).unlocked and ConditionData.all_met(insp.available_when, self)


func unlock_inspectable(insp_id: StringName) -> void:
	var s := state.get_inspectable(insp_id)
	if s.unlocked:
		return
	s.unlocked = true
	bus.inspectable_unlocked.emit(insp_id)


func max_wrong_attempts(insp: InspectableData) -> int:
	return insp.max_wrong_attempts if insp.max_wrong_attempts >= 0 else mode.wrong_attempts_per_object


func attempts_left(insp: InspectableData) -> int:
	return max(0, max_wrong_attempts(insp) - state.get_inspectable(insp.id).wrong_attempts)


func is_inspectable_locked(insp: InspectableData) -> bool:
	return state.get_inspectable(insp.id).locked


## Сколько секретов объекта ещё не найдено (для счётчика в Нормальном).
func secrets_left(insp: InspectableData) -> int:
	var s := state.get_inspectable(insp.id)
	var n := 0
	for r in insp.secret_recipes():
		if not s.completed.has(String(r.id)):
			n += 1
	return n


## Подсказки к объекту для крупного плана (ModeSettings.object_hints).
## Ничего не меняет. Возвращает:
##   actions — действия, которые участвуют в ещё не найденных секретах;
##   ready   — у игрока уже есть карты хотя бы на один секрет;
##   left    — сколько секретов не найдено (с учётом условий рецептов).
## Какие именно предметы нужны, подсказка не говорит.
func inspect_hints(insp: InspectableData) -> Dictionary:
	var out := {actions = [] as Array[CardData], ready = false, left = 0}
	var s := state.get_inspectable(insp.id)
	for r in insp.secret_recipes():
		if s.completed.has(String(r.id)) or not ConditionData.all_met(r.requirements, self):
			continue
		out.left += 1
		for i in r.slots.size():
			var sc: SlotCondition = r.slots[i]
			if sc != null and sc.mode == SlotCondition.Mode.SPECIFIC_CARD and sc.card != null \
					and sc.card.type == GameTypes.CardType.ACTION and not out.actions.has(sc.card):
				out.actions.append(sc.card)
		if not out.ready and not CaseSolver._find_combo(self, insp, r).is_empty():
			out.ready = true
	return out


## Главное действие мини-игры: игрок нажал «Применить».
## slot_cards — по одной карте (или null) на каждый слот объекта.
func try_inspect(insp: InspectableData, slot_cards: Array) -> InspectResult:
	var res := InspectResult.new()
	var s := state.get_inspectable(insp.id)
	res.attempts_left = attempts_left(insp)

	if s.locked:
		res.outcome = InspectResult.Outcome.LOCKED
		res.texts.append("Здесь больше нечего искать… пока.")
		return _finish_inspect(insp, res)

	# Проверка: карты подходят к слотам, хоть одна карта выложена.
	var any := false
	for i in slot_cards.size():
		var c: CardData = slot_cards[i]
		if c == null:
			continue
		any = true
		if i >= insp.slots.size() or not insp.slots[i].accepts(c) or not is_card_usable(c):
			res.outcome = InspectResult.Outcome.INVALID
			res.texts.append("Эта карта сюда не подходит.")
			return _finish_inspect(insp, res)
	if not any:
		res.outcome = InspectResult.Outcome.INVALID
		res.texts.append("Положите карты в слоты.")
		return _finish_inspect(insp, res)

	var sig := RecipeResolver.signature(slot_cards)

	# Идемпотентность: повтор уже сделанной комбинации ничего не тратит.
	if s.tried.has(sig):
		var prev_id: String = s.tried[sig]
		res.outcome = InspectResult.Outcome.REPEAT
		res.recipe = insp.find_recipe(StringName(prev_id)) if prev_id != "" else null
		if prev_id != "" and s.recipe_texts.has(prev_id):
			res.texts.assign(s.recipe_texts[prev_id])
		else:
			res.texts.append(insp.get_fallback(mode))
		return _finish_inspect(insp, res)

	var recipe := RecipeResolver.resolve(insp, slot_cards, self)

	# Рецепт уже срабатывал другой комбинацией — тоже повтор.
	if recipe != null and s.completed.has(String(recipe.id)):
		s.tried[sig] = String(recipe.id)
		res.outcome = InspectResult.Outcome.REPEAT
		res.recipe = recipe
		res.texts.assign(s.recipe_texts.get(String(recipe.id), []))
		return _finish_inspect(insp, res)

	if recipe == null or recipe.counts_as_wrong_attempt:
		s.tried[sig] = ""
		s.wrong_attempts += 1
		res.outcome = InspectResult.Outcome.WRONG
		if recipe != null:
			res.texts.assign(_run_effects_capturing(recipe.effects))
		if res.texts.is_empty():
			res.texts.append(insp.get_fallback(mode))
		if s.wrong_attempts >= max_wrong_attempts(insp):
			s.locked = true
			s.reopened = false
			res.locked_now = true
			bus.inspectable_locked.emit(insp.id)
		res.attempts_left = attempts_left(insp)
		return _finish_inspect(insp, res)

	# Рецепт сработал.
	s.tried[sig] = String(recipe.id)
	s.completed.append(String(recipe.id))
	s.reopened = false
	var hand_before := state.hand.duplicate()
	# Триггеры «Сработал рецепт» запускаем внутри захвата текстов: их
	# тексты и карты игрок увидит в результате этого же действия.
	res.texts.assign(_run_effects_capturing(recipe.effects,
		notify_event.bind(TriggerData.Event.RECIPE_DONE, recipe.id)))
	s.recipe_texts[String(recipe.id)] = res.texts.duplicate()
	for id in state.hand:
		if not hand_before.has(id):
			res.gained.append(case_data.get_card(StringName(id)))
	if recipe.consume_item_charges:
		for c in slot_cards:
			if c != null and c.type == GameTypes.CardType.ITEM:
				_spend_charge(c)
	res.recipe = recipe
	res.outcome = InspectResult.Outcome.PARTIAL if recipe.partial else InspectResult.Outcome.SUCCESS
	res.attempts_left = attempts_left(insp)
	return _finish_inspect(insp, res)


## Применить эффекты и вернуть тексты, которые они показали.
## after — что ещё сделать, пока тексты собираются (например, триггеры).
func _run_effects_capturing(effects: Array, after := Callable()) -> Array:
	_capture.clear()
	_capturing = true
	EffectData.apply_all(effects, self)
	if after.is_valid():
		after.call()
	_capturing = false
	var out := _capture.duplicate()
	_capture.clear()
	return out


func _finish_inspect(insp: InspectableData, res: InspectResult) -> InspectResult:
	bus.inspect_resolved.emit(insp, res)
	return res


## Новая карта, подходящая к непройденному рецепту объекта, возвращает
## объекту все попытки (раздел 5): закрытый объект снова открывается, а у
## открытого восстанавливается счётчик — иначе игрок, потративший попытки
## до находки, мог бы «сжечь» объект неверной комбинацией с новой картой.
func _check_reopen(new_card: CardData) -> void:
	for loc in case_data.locations:
		if loc == null:
			continue
		for insp in loc.inspectables:
			if insp == null:
				continue
			var s := state.get_inspectable(insp.id)
			if not s.locked and s.wrong_attempts == 0:
				continue
			for r in insp.secret_recipes():
				if not s.completed.has(String(r.id)) and r.uses_card(new_card):
					var was_locked := s.locked
					s.locked = false
					s.wrong_attempts = 0
					if was_locked:
						s.reopened = true
						bus.inspectable_reopened.emit(insp.id)
					else:
						bus.inspectable_attempts_restored.emit(insp.id)
					break


# =========================================================================
#  Подозреваемые
# =========================================================================

func max_tension(suspect: SuspectData) -> int:
	return suspect.max_tension if suspect.max_tension > 0 else mode.max_tension


## Карта в руке подозреваемого «на столе» (видна в этой партии):
## не скрытая или добавленная эффектом.
func is_suspect_card_present(suspect: SuspectData, card: SuspectCardData) -> bool:
	if not card.starts_hidden:
		return true
	return state.get_suspect(suspect.id).added.has(String(card.id))


func add_suspect_card(suspect_id: StringName, card_id: StringName) -> void:
	var s := state.get_suspect(suspect_id)
	if s.added.has(String(card_id)):
		return
	s.added.append(String(card_id))
	bus.suspect_card_added.emit(suspect_id, card_id)


func meet_suspect(suspect: SuspectData) -> void:
	var s := state.get_suspect(suspect.id)
	if s.met:
		return
	s.met = true
	if suspect.person_card != null:
		give_card(suspect.person_card)
	bus.suspect_met.emit(suspect.id)
	notify_event(TriggerData.Event.SUSPECT_MET, suspect.id)


## Произнести реплику персонажа на повод trigger. Возвращает текст или "".
func say(suspect: SuspectData, trigger: StringName, card_id: StringName = &"") -> String:
	if suspect == null or suspect.dialogue == null:
		return ""
	var line := suspect.dialogue.pick(trigger, self, card_id, suspect.id)
	if line == null:
		return ""
	if line.once:
		state.said_lines.append("%s:%d" % [suspect.id, suspect.dialogue.lines.find(line)])
	EffectData.apply_all(line.effects, self)
	bus.line_spoken.emit(suspect.id, line.text)
	return line.text


func _check_unsilence(new_card: CardData) -> void:
	if new_card.type not in [GameTypes.CardType.EVIDENCE, GameTypes.CardType.DEDUCTION]:
		return
	for sus in case_data.suspects:
		if sus == null:
			continue
		var s := state.get_suspect(sus.id)
		if not s.silent:
			continue
		var wake := false
		match mode.silence_rule:
			GameTypes.SilenceRule.UNTIL_ANY_NEW_EVIDENCE:
				wake = true
			GameTypes.SilenceRule.UNTIL_RELEVANT_EVIDENCE:
				for sc in sus.hand:
					if sc != null and sc.can_be_contradicted_by(new_card):
						wake = true
		if wake:
			s.silent = false
			s.tension = 0
			bus.suspect_talks_again.emit(sus.id)


func start_interrogation(suspect: SuspectData) -> InterrogationSession:
	return InterrogationSession.new(self, suspect)


# =========================================================================
#  Финал
# =========================================================================

## Дело проиграно (неверное обвинение, провал финала, тупик).
func is_case_lost() -> bool:
	return state.case_outcome == "closed"


## Проиграть дело. reason — см. CaseState.fail_reason.
func lose_case(reason: String) -> void:
	if state.case_outcome != "":
		return
	state.case_outcome = "closed"
	state.fail_reason = reason
	bus.case_lost.emit(reason)


## Тупик: Ватсон не видит ни одного шага, а для финала не хватает карт.
## Тогда дело разваливается. Возвращает true, если дело проиграно сейчас.
## Вызывает экран карты местности (а не каждое действие), чтобы игрок
## успел увидеть результат своего последнего хода.
func check_dead_end() -> bool:
	if state.case_outcome != "":
		return false
	if Watson.advise(self).key != "stuck":
		return false
	lose_case("dead_end")
	return true


## Текст причины проигрыша — без разгадки, чтобы дело можно было перепройти.
static func fail_reason_text(reason: String) -> String:
	match reason:
		"wrong_accused": return "Вы обвинили не того человека. Настоящий виновный на свободе — а кто он, вам ещё предстоит понять."
		"not_convinced": return "Обвинение не убедило: доводов не хватило, а попытки закончились."
		"accident": return "Дело закрыто как несчастный случай. Вы согласились с официальной версией."
		"court": return "Суд не принял вашу позицию, дело закрыто."
		"dead_end": return "Расследование зашло в тупик: идти больше некуда, а улик для обвинения не хватает."
	return "Дело закрыто, но не раскрыто."


func accusation_attempts_left() -> int:
	if state.case_outcome != "":
		return 0
	var total := mode.accusation_attempts if mode.accusation_fail_rule == GameTypes.AccusationFailRule.RETRY_WITH_LOSSES else 1
	return max(0, total - state.accusation_attempts_used)


func start_accusation(accused: SuspectData) -> AccusationSession:
	return AccusationSession.new(self, accused)


## Закрыть дело без обвиняемого: спор с судьёй (CaseData.judge или
## судья по умолчанию).
func start_judge_hearing() -> AccusationSession:
	return AccusationSession.new(self, get_judge(), true)


func get_judge() -> SuspectData:
	if case_data.judge != null:
		return case_data.judge
	var j := SuspectData.new()
	j.id = &"judge"
	j.display_name = "Судья"
	return j
