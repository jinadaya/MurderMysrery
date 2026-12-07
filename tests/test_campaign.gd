extends TestCase
## Сквозной сюжет «Игра Таро»: нити в деле, подсказки Таро, факты кампании,
## письма, откровения, главы, счёт, сохранения и проверки.

const CASE_PATH := "res://content/cases/fireplace/case.tres"

var c: CaseData
var rt: CaseRuntime
var bus: Node


func before_each() -> void:
	c = load(CASE_PATH)
	bus = new_bus()
	rt = CaseRuntime.new(c, load("res://content/modes/normal.tres"), bus)


func card(id: String) -> CardData:
	return c.get_card(StringName(id))


func insp(id: String) -> InspectableData:
	return c.find_inspectable(StringName(id))


func _campaign(st: CampaignState = null) -> CampaignRuntime:
	return CampaignRuntime.new(load(CampaignData.DEFAULT_PATH), new_bus(), st)


func _find_threads() -> void:
	rt.visit_location(&"living_room")
	rt.try_inspect(insp("fireplace"), [card("act_examine"), card("item_magnifier")])
	rt.try_inspect(insp("bookshelf"), [card("act_examine"), card("tarot_tower")])


# ------------------------------------------------------------- в деле

func test_tarot_card_is_a_campaign_thread() -> void:
	rt.start_new([card("item_magnifier")])
	var found := []
	bus.taro_thread_found.connect(func(id, _card): found.append(id))
	_find_threads()
	check(rt.has_card(&"tarot_tower"), "карта Таро из золы")
	check(rt.has_card(&"ev_taro_bookmark"), "аркан как ключ к шкафу")
	check_eq(card("tarot_tower").type, GameTypes.CardType.TAROT)
	check_eq(rt.found_threads(), ["tower", "ledger"])
	check_eq(found, [&"tower", &"ledger"])


func test_thread_trigger_event() -> void:
	var t := TriggerData.new()
	t.id = &"taro_seen"
	t.event = TriggerData.Event.TARO_THREAD_FOUND
	t.subject = &"tower"
	var e := SetFlagEffect.new()
	e.flag = &"taro_seen"
	t.effects.append(e)
	c.triggers.append(t)
	rt.start_new([card("item_magnifier")])
	_find_threads()
	check(rt.get_flag(&"taro_seen"), "триггер «Найдена нить Таро»")
	c.triggers.erase(t)


func test_tarot_card_fits_any_slot_but_not_deck() -> void:
	rt.start_new([card("item_magnifier")])
	_find_threads()
	check(rt.get_inspect_cards().has(card("tarot_tower")), "аркан можно положить в слот «Любая карта»")
	check(not card("tarot_tower").is_deck_card())


func test_taro_hints_follow_conditions_and_order() -> void:
	rt.start_new([])
	check(rt.has_taro_hints())
	check_eq(rt.available_taro_hints().size(), 1, "в начале открыт только Отшельник")
	var drawn := []
	bus.taro_hint_drawn.connect(func(h, _t): drawn.append(h.id))
	check_eq(rt.draw_taro_hint().id, &"hermit")
	check(rt.draw_taro_hint() == null, "Колесо ждёт ножа")
	rt.give_card(card("ev_ash_knife"))
	check_eq(rt.draw_taro_hint().id, &"wheel")
	check_eq(drawn, [&"hermit", &"wheel"])
	check_eq(rt.state.taro_hints_drawn.size(), 2)
	check(rt.state.journal.back().begins_with("Таро:"), "подсказка в журнале")


func test_campaign_fact_condition_reads_snapshot_and_own_facts() -> void:
	var cond := CampaignFactCondition.new()
	cond.fact = &"won:ken"
	rt.start_new([])
	check(not cond.is_met(rt), "без кампании фактов нет")
	rt.start_new([], {"won:ken": true})
	check(cond.is_met(rt), "факт из снимка")
	var e := SetCampaignFactEffect.new()
	e.fact = &"spared_cook"
	e.apply(rt)
	var own := CampaignFactCondition.new()
	own.fact = &"spared_cook"
	check(own.is_met(rt), "своё дело видит записанный факт сразу")
	check_eq(rt.state.campaign_facts_set, ["spared_cook"])


func test_case_state_keeps_campaign_fields() -> void:
	rt.start_new([card("item_magnifier")], {"thread:old": true})
	_find_threads()
	rt.draw_taro_hint()
	rt.set_campaign_fact(&"x")
	var back := CaseState.from_dict(JSON.parse_string(JSON.stringify(rt.state.to_dict())))
	check_eq(back.campaign_threads, ["tower", "ledger"])
	check_eq(back.taro_hints_drawn, ["hermit"])
	check_eq(back.campaign_facts_set, ["x"])
	check(back.campaign_facts.has("thread:old"))
	# Старое сохранение без полей кампании читается.
	var old := CaseState.from_dict({"version": 2, "hand": ["a"]})
	check(old.campaign_threads.is_empty() and old.campaign_facts.is_empty())


# ------------------------------------------------------------- кампания

func test_record_case_score_and_letters() -> void:
	var camp := _campaign()
	check_eq(camp.pending_letters().map(func(l): return l.id), [&"invitation"])
	rt.start_new([card("item_magnifier")], camp.facts_snapshot())
	_find_threads()
	rt.draw_taro_hint()
	rt.state.case_outcome = "won"
	camp.record_case(rt.state)
	check(camp.has_fact("won:fireplace") and camp.has_fact("done:fireplace"))
	check(camp.has_fact("thread:tower") and camp.has_fact("thread:ledger"))
	check_eq(camp.found_threads(), [&"tower", &"ledger"])
	check_eq(camp.score_player(), 2, "две нити")
	check_eq(camp.score_taro(), 1, "одна подсказка Таро")
	var ids := camp.pending_letters().map(func(l): return l.id)
	check(ids.has(&"after_fireplace_seen") and not ids.has(&"after_fireplace_missed"), "письмо зависит от находки")
	camp.mark_letter_read(&"invitation")
	check_eq(camp.read_letters().size(), 1)
	# Переигровка не накручивает счёт: считается последнее прохождение.
	camp.record_case(rt.state)
	check_eq(camp.score_taro(), 1)


func test_missed_thread_letter_and_taro_leads() -> void:
	var camp := _campaign()
	rt.start_new([])
	rt.draw_taro_hint()
	rt.state.case_outcome = "closed"
	camp.record_case(rt.state)
	var ids := camp.pending_letters().map(func(l): return l.id)
	check(ids.has(&"after_fireplace_missed"))
	check(not camp.has_fact("won:fireplace"))
	check_eq(camp.score_taro(), 2, "подсказка + проваленное дело")
	check(camp.facts_snapshot().has(CampaignFacts.TARO_LEADS), "Таро впереди")


func test_revelation_by_linking_threads() -> void:
	var camp := _campaign()
	var st := CaseState.new()
	st.case_id = "fireplace"
	st.case_outcome = "won"
	st.campaign_threads.assign(["tower"])
	camp.record_case(st)
	check(camp.try_link([&"tower", &"ledger"]) == null, "нить ledger не найдена")
	st.campaign_threads.assign(["tower", "ledger"])
	camp.record_case(st)
	var r := camp.try_link([&"ledger", &"tower"])
	check(r != null and r.id == &"organizer", "порядок нитей неважен")
	check(camp.has_fact("revelation:organizer"))
	check_eq(camp.score_player(), 3, "две нити + откровение")


func test_automatic_revelation_and_chapters() -> void:
	var data := CampaignData.new()
	var t1 := ThreadData.new()
	t1.id = &"a"
	var t2 := ThreadData.new()
	t2.id = &"b"
	data.threads.assign([t1, t2])
	var rev := RevelationData.new()
	rev.id = &"auto"
	rev.threads.assign([&"a", &"b"])
	rev.automatic = true
	data.revelations.append(rev)
	var final := CampaignChapter.new()
	final.case_id = &"duel"
	final.requires = CampaignRequirement.new()
	final.requires.min_revelations = 1
	data.chapters.append(final)
	var camp := CampaignRuntime.new(data, new_bus())
	check(not camp.is_case_unlocked(&"duel"), "финал закрыт")
	check(camp.is_case_unlocked(&"other"), "дела вне глав открыты всегда")
	var st := CaseState.new()
	st.case_id = "x"
	st.campaign_threads.assign(["a", "b"])
	camp.record_case(st)
	check(camp.is_revealed(rev), "откровение раскрылось само")
	check(camp.is_case_unlocked(&"duel"), "финал открылся")


func test_campaign_state_roundtrip() -> void:
	var camp := _campaign()
	var st := CaseState.new()
	st.case_id = "fireplace"
	st.case_outcome = "won"
	st.campaign_threads.assign(["tower"])
	st.taro_hints_drawn.assign(["hermit", "wheel"])
	camp.record_case(st)
	camp.mark_letter_read(&"invitation")
	var back := CampaignState.from_dict(JSON.parse_string(JSON.stringify(camp.to_dict())))
	var camp2 := _campaign(back)
	check_eq(camp2.score_taro(), 2)
	check_eq(camp2.score_player(), 1)
	check(camp2.has_fact("letter:invitation"))
	check_eq(camp2.found_threads(), [&"tower"])


# ------------------------------------------------------------- проверки

func test_campaign_validator_on_demo() -> void:
	var cases := [c, load("res://content/cases/ken/case.tres")]
	var v := CampaignValidator.validate(load(CampaignData.DEFAULT_PATH), cases)
	check(v.is_ok(), v.report())


func test_campaign_validator_catches_typos() -> void:
	var data := CampaignData.new()
	var ch := CampaignChapter.new()
	ch.case_id = &"no_case"
	ch.requires = CampaignRequirement.new()
	ch.requires.facts_all.assign([&"thread:nope", &"made_up_fact"])
	data.chapters.append(ch)
	var rev := RevelationData.new()
	rev.id = &"r"
	rev.threads.assign([&"tower"])
	data.revelations.append(rev)
	var v := CampaignValidator.validate(data, [c])
	check(not v.is_ok())
	var rep := v.report()
	check(rep.contains("no_case"), rep)
	check(rep.contains("thread:nope"), rep)
	check(rep.contains("made_up_fact"), rep)
	check(rep.contains("минимум 2 нити"), rep)
	check(rep.contains("tower"), "нить на карте не описана в кампании: " + rep)


func test_case_validator_taro_checks() -> void:
	var v := CaseValidator.validate(c)
	check(v.is_ok(), v.report())
	var stray := CardData.new()
	stray.id = &"tarot_stray"
	stray.title = "Ничья карта"
	stray.type = GameTypes.CardType.TAROT
	c.starting_cards.append(stray)
	c.rebuild_card_index()
	var v2 := CaseValidator.validate(c)
	check(v2.report().contains("не помечен нитью"), v2.report())
	c.starting_cards.erase(stray)
	c.rebuild_card_index()


func test_solver_solves_without_campaign_and_reports_threads() -> void:
	var sol := CaseSolver.solve(c, load("res://content/modes/normal.tres"))
	check(sol.solvable, sol.report())
	check(sol.report().contains("Нити Таро: найдено 2 из 2"), sol.report())


func test_json_roundtrip_keeps_taro() -> void:
	var r := CaseJson.from_dict(CaseJson.to_dict(c))
	check(r.ok(), r.report())
	var c2 := r.case_data
	check_eq(c2.get_card(&"tarot_tower").campaign_thread, &"tower")
	check_eq(c2.get_card(&"tarot_tower").type, GameTypes.CardType.TAROT)
	check_eq(c2.taro_hints.size(), 4)
	check_eq(c2.taro_hints[1].conditions.size(), 1)


func test_editor_summary_lists_threads() -> void:
	var lines := CampaignValidator.case_summary(c, load(CampaignData.DEFAULT_PATH))
	var text := "\n".join(lines)
	check(text.contains("Башня из золы"), text)
	check(text.contains("Подсказок Таро: 4"), text)
	check(not text.contains("•"), "без предупреждений: " + text)
