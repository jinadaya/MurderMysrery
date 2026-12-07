extends TestCase
## Триггеры дела (TriggerData) и числовые счётчики.

var f: TestFixtures
var rt: CaseRuntime


func before_each() -> void:
	f = TestFixtures.new()


func _start() -> void:
	rt = CaseRuntime.new(f.case_data, f.normal, new_bus())
	rt.start_new([f.lamp, f.medicine])


static func trig(id: String, event: TriggerData.Event, subject: String, effects: Array, conds: Array = [], once := true) -> TriggerData:
	var t := TriggerData.new()
	t.id = StringName(id)
	t.event = event
	t.subject = StringName(subject)
	t.effects.assign(effects)
	t.conditions.assign(conds)
	t.once = once
	return t


static func add(counter: String, n := 1) -> ChangeCounterEffect:
	var e := ChangeCounterEffect.new()
	e.counter = StringName(counter)
	e.amount = n
	return e


static func at_least(counter: String, n: int) -> CounterCondition:
	var c := CounterCondition.new()
	c.counter = StringName(counter)
	c.value = n
	return c


static func flag(name: String) -> SetFlagEffect:
	var e := SetFlagEffect.new()
	e.flag = StringName(name)
	return e


func test_counters_start_at_zero_and_change() -> void:
	_start()
	check_eq(rt.get_counter(&"time"), 0)
	add("time", 3).apply(rt)
	add("time", -1).apply(rt)
	check_eq(rt.get_counter(&"time"), 2)
	var e := add("time", 7)
	e.op = ChangeCounterEffect.Op.SET
	e.apply(rt)
	check_eq(rt.get_counter(&"time"), 7)
	check(at_least("time", 7).is_met(rt), "≥ 7")
	check(not at_least("time", 8).is_met(rt), "не ≥ 8")


func test_card_gained_trigger_with_subject() -> void:
	f.case_data.triggers.append(trig("phone", TriggerData.Event.CARD_GAINED, "footprint", [flag("phone_rang")]))
	_start()
	rt.give_card(f.knife)
	check(not rt.get_flag(&"phone_rang"), "другая карта не подходит")
	rt.try_inspect(f.fireplace, [f.search, f.lamp])
	check(rt.get_flag(&"phone_rang"), "след получен — триггер сработал")


func test_recipe_trigger_text_is_in_inspect_result() -> void:
	f.case_data.triggers.append(trig("after_fp", TriggerData.Event.RECIPE_DONE, "search_lamp", [TestFixtures.text("Наверху хлопнула дверь.")]))
	_start()
	var res := rt.try_inspect(f.fireplace, [f.search, f.lamp])
	check(res.texts.has("Наверху хлопнула дверь."), "текст триггера в результате осмотра")


func test_any_event_fires_once_when_conditions_met() -> void:
	# «Как только найдено 2 улики» — счётчик считает другой триггер.
	f.case_data.triggers.append(trig("count", TriggerData.Event.CARD_GAINED, "", [add("cards")], [], false))
	f.case_data.triggers.append(trig("enough", TriggerData.Event.ANY_CHANGE, "", [add("bonus")], [at_least("cards", 2)]))
	_start()
	rt.give_card(f.knife)
	check_eq(rt.get_counter(&"bonus"), 0, "одной карты мало")
	rt.give_card(f.garden_soil)
	check_eq(rt.get_counter(&"bonus"), 1, "две карты — сработал")
	rt.give_card(f.shovel)
	check_eq(rt.get_counter(&"bonus"), 1, "«Любое изменение» срабатывает один раз")


func test_repeatable_trigger_and_loop_guard() -> void:
	# Триггер сам себя запускает: счётчик меняет счётчик. Движок не зависает.
	f.case_data.triggers.append(trig("loop", TriggerData.Event.COUNTER_CHANGED, "x", [add("x")], [], false))
	_start()
	add("x").apply(rt)
	check(rt.get_counter(&"x") <= CaseRuntime.MAX_EVENT_DEPTH + 1, "петля остановлена")


func test_location_and_case_started_events() -> void:
	f.case_data.triggers.append(trig("start", TriggerData.Event.CASE_STARTED, "", [flag("started")]))
	f.case_data.triggers.append(trig("shed", TriggerData.Event.LOCATION_VISITED, "shed", [flag("in_shed")]))
	_start()
	check(rt.get_flag(&"started"), "дело началось")
	rt.visit_location(&"hall")
	check(not rt.get_flag(&"in_shed"), "другая локация")
	rt.visit_location(&"shed")
	check(rt.get_flag(&"in_shed"), "сарай")


func test_fired_triggers_and_counters_survive_save() -> void:
	f.case_data.triggers.append(trig("once", TriggerData.Event.CARD_GAINED, "", [add("n")]))
	_start()
	rt.give_card(f.knife)
	var json := JSON.stringify(rt.state.to_dict())
	var st := CaseState.from_dict(JSON.parse_string(json))
	var rt2 := CaseRuntime.new(f.case_data, f.normal, new_bus(), st)
	check_eq(rt2.get_counter(&"n"), 1, "счётчик сохранился")
	rt2.give_card(f.garden_soil)
	check_eq(rt2.get_counter(&"n"), 1, "once-триггер не сработал повторно после загрузки")


func test_old_save_without_counters_loads() -> void:
	var st := CaseState.from_dict({"version": 1, "hand": ["lamp"], "flags": {}})
	check(st.counters.is_empty() and st.fired_triggers.is_empty(), "старое сохранение")


func test_validator_checks_triggers() -> void:
	f.case_data.triggers.append(trig("", TriggerData.Event.CARD_GAINED, "no_such_card", [flag("x")]))
	f.case_data.triggers.append(trig("t", TriggerData.Event.LOCATION_VISITED, "nowhere", []))
	var v := CaseValidator.validate(f.case_data)
	var rep := v.report()
	check(rep.contains("Триггер без id"), "пустой id")
	check(rep.contains("no_such_card"), "нет карты")
	check(rep.contains("nowhere"), "нет локации")
	check(rep.contains("ничего не делает"), "нет эффектов")


func test_triggers_roundtrip_through_case_json() -> void:
	f.case_data.triggers.append(trig("enough", TriggerData.Event.ANY_CHANGE, "", [add("bonus", 2)], [at_least("cards", 2)]))
	var text := CaseJson.to_json(f.case_data)
	check(text.contains("\"ANY_CHANGE\""), "событие словом")
	var r := CaseJson.parse(text)
	check(r.ok(), r.report())
	var t: TriggerData = r.case_data.triggers[0]
	check_eq(t.id, &"enough")
	check_eq(t.event, TriggerData.Event.ANY_CHANGE)
	check(t.effects[0] is ChangeCounterEffect and t.effects[0].amount == 2, "эффект")
	check(t.conditions[0] is CounterCondition and t.conditions[0].value == 2, "условие")
