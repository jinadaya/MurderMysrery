extends TestCase
## Допрос и финал (разделы 6–7).

var f: TestFixtures
var rt: CaseRuntime


func before_each() -> void:
	f = TestFixtures.new()
	rt = CaseRuntime.new(f.case_data, f.normal, new_bus())
	rt.start_new([f.lamp, f.medicine])


# ------------------------------------------------------------------ допрос

func test_begin_gives_person_and_opening_statement() -> void:
	var s := rt.start_interrogation(f.cook)
	s.begin()
	check(rt.has_card(&"person_cook"), "карта персоны")
	check(rt.has_card(&"t_library"), "вступление = показание")
	check_eq(s.answers().size(), 1, "вступление прозвучало само")
	check_eq(s.questions().size(), 2, "два вопроса верхнего уровня")


func test_ask_question_and_keyword_follow_up() -> void:
	var s := rt.start_interrogation(f.cook)
	s.begin()
	var fact := f.cook.find_card(&"fact_kitchen")
	check(s.follow_ups(fact).is_empty(), "уточнение недоступно, пока не спросили")
	s.ask(fact)
	check_eq(s.follow_ups(fact).size(), 1, "жирное слово «кухне» стало уточнением")
	var r := s.ask(s.follow_ups(fact)[0])
	check(rt.has_card(&"t_kitchen"), "уточнение дало показание")
	check_eq(r.gained.size(), 1)
	check_eq(s.tension(), 0, "вопросы ничего не стоят")


func test_card_opens_follow_up() -> void:
	var s := rt.start_interrogation(f.cook)
	s.begin()
	var fact := f.cook.find_card(&"fact_kitchen")
	s.ask(fact)
	rt.give_card(f.knife)
	var r := s.challenge(fact, f.knife)
	check_eq(r.kind, InterrogationSession.Kind.FOLLOW_UP)
	check(rt.has_card(&"t_kitchen"))
	check_eq(s.tension(), 0)


func test_challenge_truth_is_miss_until_silent_and_new_evidence_wakes() -> void:
	var s := rt.start_interrogation(f.cook)
	s.begin()
	var fact := f.cook.find_card(&"fact_kitchen")
	s.ask(fact)
	rt.give_card(f.letter)
	var r := s.challenge(fact, f.letter)
	check_eq(r.kind, InterrogationSession.Kind.MISS)
	check_eq(r.line, "Спросите горничную.", "своя реплика защиты")
	check_eq(s.tension(), 1)
	check_eq(s.challenge(fact, f.letter).kind, InterrogationSession.Kind.REPEAT, "повтор не поднимает напряжение")
	rt.give_card(f.testimony_library)
	s.challenge(fact, f.testimony_library)
	rt.give_card(f.place_hall)
	r = s.challenge(fact, f.place_hall)
	check(r.became_silent, "замолчал на максимуме")
	check_eq(s.ask(f.cook.find_card(&"alibi")).answer.id, &"alibi")
	check(not s.is_revealed(f.cook.find_card(&"alibi")), "молчит — вопросы не работают")
	rt.give_card(f.footprint) # новая улика
	check(not s.is_silent(), "заговорил после новой улики")


func test_contradiction_reveals_truth() -> void:
	var s := rt.start_interrogation(f.cook)
	s.begin()
	rt.give_card(f.garden_soil)
	var lie := f.cook.find_card(&"lie_library")
	var r := s.challenge(lie, f.garden_soil)
	check_eq(r.kind, InterrogationSession.Kind.CONTRADICTION)
	check(rt.has_card(&"contra_cook"))
	check_eq(r.revealed.size(), 1, "правда после лжи прозвучала")
	check(s.is_revealed(f.cook.find_card(&"truth_garden")))


func test_follow_up_conditions() -> void:
	var cond := HasCardCondition.new()
	cond.card = f.place_hall
	var fu := f.cook.find_card(&"fu_knife")
	fu.conditions.assign([cond])
	var s := rt.start_interrogation(f.cook)
	s.begin()
	var fact := f.cook.find_card(&"fact_kitchen")
	s.ask(fact)
	check(s.follow_ups(fact).is_empty(), "условие не выполнено")
	rt.give_card(f.place_hall)
	check_eq(s.follow_ups(fact).size(), 1, "условие выполнено")


# -------------------------------------------------------------------- финал

func _prepare_full_case() -> void:
	var s := rt.start_interrogation(f.cook)
	s.begin()
	rt.give_card(f.testimony_kitchen)
	rt.give_card(f.knife)
	rt.give_card(f.footprint)
	rt.give_card(f.garden_soil)
	s.challenge(f.cook.find_card(&"lie_library"), f.garden_soil)
	rt.visit_location(&"hall")


func _st(a: AccusationSession, id: StringName) -> StoryStatementData:
	for st in a.current:
		if st.id == id:
			return st
	return null


func test_accusation_story_then_version_win() -> void:
	_prepare_full_case()
	var a := rt.start_accusation(f.cook)
	a.begin()
	check_eq(a.phase, AccusationSession.Phase.STORY)
	var step := a.attack(_st(a, &"dinner"), f.knife)
	check(step.ok and not step.broken, "правду не сломать")
	check_eq(a.conviction, f.normal.player_conviction - 1)
	check_eq(step.line, "Все видели.")
	step = a.attack(_st(a, &"home"), f.knife)
	check(not step.ok, "«к делу не относится» не рассматривается")
	check_eq(a.conviction, f.normal.player_conviction - 1, "и ничего не стоит")
	step = a.attack(_st(a, &"library"), f.garden_soil)
	check(step.broken and step.retreated, "сломано, отступил на запасную версию")
	check(_st(a, &"garden") != null, "запасная версия на столе")
	step = a.attack(_st(a, &"garden"), f.footprint)
	check(step.broken and step.defense_collapsed, "защита рухнула")
	check_eq(a.phase, AccusationSession.Phase.VERSION)

	var L := GameTypes.ChainLink
	check(not a.place(L.PLACE, f.knife).ok, "нож — не место")
	check(a.place(L.MOTIVE, f.letter).ok)
	check(a.place(L.PLACE, f.place_hall).ok)
	check(not a.place(L.TIME, f.garden_soil).ok, "во «Время» кладут только карту времени")
	check(a.place(L.TIME, f.time_eight).ok)
	check(a.place(L.WEAPON, f.knife).ok)
	var r := a.present()
	check_eq(r.correct, 4)
	check_eq(a.status, AccusationSession.Status.CONFESSION, "признание")
	check_eq(rt.state.case_outcome, "won")


func _to_version(a: AccusationSession) -> void:
	a.begin()
	a.attack(_st(a, &"library"), f.contradiction)
	a.attack(_st(a, &"garden"), f.footprint)


func test_contradiction_breaks_his_lie() -> void:
	_prepare_full_case()
	var a := rt.start_accusation(f.cook)
	a.begin()
	check(a.attack(_st(a, &"library"), f.contradiction).broken, "его Противоречие ломает его ложь")


func test_three_of_four_lucky_confesses() -> void:
	_prepare_full_case()
	var m := f.normal.duplicate()
	m.partial_confession_chance = 1.0
	rt.mode = m
	var a := rt.start_accusation(f.cook)
	_to_version(a)
	var L := GameTypes.ChainLink
	a.place(L.MOTIVE, f.letter)
	a.place(L.PLACE, f.place_hall)
	a.place(L.TIME, f.time_dinner) # неверно
	a.place(L.WEAPON, f.knife)
	var r := a.present()
	check_eq(r.correct, 3)
	check(r.partial_confession)
	check_eq(r.corrected_link, L.TIME)
	check_eq(a.status, AccusationSession.Status.CONFESSION)


func test_three_of_four_unlucky_can_fix_one() -> void:
	_prepare_full_case()
	var m := f.normal.duplicate()
	m.partial_confession_chance = 0.0
	rt.mode = m
	var a := rt.start_accusation(f.cook)
	_to_version(a)
	var L := GameTypes.ChainLink
	a.place(L.MOTIVE, f.letter)
	a.place(L.PLACE, f.place_hall)
	a.place(L.TIME, f.time_dinner)
	a.place(L.WEAPON, f.knife)
	var r := a.present()
	check(r.can_fix and not a.is_finished(), "держится, можно заменить пункт")
	check(a.place(L.TIME, f.time_eight).ok, "меняем время")
	check(not a.can_change(L.MOTIVE), "второй пункт уже не поменять")
	r = a.present()
	check_eq(r.correct, 4)
	check_eq(a.status, AccusationSession.Status.CONFESSION)


func test_two_of_four_fails_and_burns_cards() -> void:
	_prepare_full_case()
	var a := rt.start_accusation(f.cook)
	_to_version(a)
	var L := GameTypes.ChainLink
	a.place(L.MOTIVE, f.testimony_kitchen)
	a.place(L.PLACE, f.place_hall)
	a.place(L.TIME, f.time_dinner)
	a.place(L.WEAPON, f.garden_soil)
	a.present()
	check_eq(a.status, AccusationSession.Status.FAILED)
	check_eq(rt.state.case_outcome, "", "в Нормальном есть вторая попытка")
	check(not rt.has_card(&"t_kitchen"), "выложенные карты сгорели")
	check(rt.has_card(&"place_hall"), "места не сгорают")
	check(rt.has_card(&"time_1930"), "карты времени не сгорают")


func test_innocent_cannot_be_broken() -> void:
	_prepare_full_case()
	rt.meet_suspect(f.gardener)
	var a := rt.start_accusation(f.gardener)
	a.begin()
	check_eq(a.current.size(), 1, "версия-заглушка невиновного")
	var st: StoryStatementData = a.current[0]
	for c in [f.knife, f.footprint, f.contradiction]:
		a.attack(st, c)
	check_eq(a.status, AccusationSession.Status.FAILED, "убедительность кончилась")
	check_eq(rt.state.case_outcome, "", "невиновный — обычная неудачная попытка, дело не проиграно")
	# Доводим обвинение до конца: тратим все попытки на невиновного.
	while rt.accusation_attempts_left() > 0:
		var again := rt.start_accusation(f.gardener)
		again.begin()
		again.withdraw()
	check_eq(rt.state.case_outcome, "closed", "попытки кончились — дело проиграно")
	check_eq(rt.state.fail_reason, "wrong_accused")
	check(not CaseRuntime.fail_reason_text("wrong_accused").contains(f.cook.display_name), "причина не раскрывает убийцу")


func test_judge_returns_case_when_there_is_a_killer() -> void:
	_prepare_full_case()
	var a := rt.start_judge_hearing()
	a.begin()
	check(a.no_accused and a.accepts_accident())
	var r := a.attack(a.current[0], f.knife)
	check(r.broken)
	check_eq(a.status, AccusationSession.Status.RETURNED, "суд вернул дело")
	check_eq(rt.state.case_outcome, "", "дорасследование, дело не закрыто")
	check_eq(rt.accusation_attempts_left(), f.normal.accusation_attempts, "попытка не потрачена")


func test_judge_accident_accepted_is_bad_ending() -> void:
	_prepare_full_case()
	var a := rt.start_judge_hearing()
	a.begin()
	a.withdraw()
	check_eq(a.status, AccusationSession.Status.FAILED)
	check_eq(rt.state.case_outcome, "closed", "закрыто как несчастный случай")


func test_judge_hearing_wins_when_no_killer() -> void:
	f.case_data.culprit = null
	_prepare_full_case()
	var a := rt.start_judge_hearing()
	a.begin()
	a.attack(a.current[0], f.knife)
	check_eq(a.status, AccusationSession.Status.CONFESSION, "суд принял версию")
	check_eq(rt.state.case_outcome, "won")


func test_dead_end_loses_case() -> void:
	# Всё, что можно, сделано, а улик на финал нет: дело разваливается.
	f.case_data.solution[0].accepted_cards.clear()
	f.case_data.solution[0].accepted_tags.assign([&"нет_такой_метки"])
	var solver := CaseSolver.solve(f.case_data, f.normal)
	check(not solver.solvable, "дело специально нерешаемо")
	# Пройти всё, что можно, тем же роботом.
	rt = CaseRuntime.new(f.case_data, f.normal, new_bus())
	var deck: Array[CardData] = [f.lamp, f.medicine]
	rt.start_new(deck)
	for i in 20:
		var before := rt.state.hand.size()
		for loc in f.case_data.locations:
			rt.visit_location(loc.id)
			for insp in loc.inspectables:
				CaseSolver._try_recipes(rt, insp, false)
				CaseSolver._try_recipes(rt, insp, true)
			for s in f.case_data.suspects:
				CaseSolver._interrogate(rt, s)
		if rt.state.hand.size() == before:
			break
	check(rt.check_dead_end(), "тупик распознан")
	check_eq(rt.state.fail_reason, "dead_end")


func test_no_dead_end_while_there_is_work() -> void:
	var fresh := CaseRuntime.new(f.case_data, f.normal, new_bus())
	fresh.start_new([f.lamp, f.medicine])
	check(not fresh.check_dead_end(), "в начале дела тупика нет")


func test_time_cards_come_with_clues() -> void:
	check(not rt.has_card(&"time_2000"))
	rt.give_card(f.footprint)
	check(rt.has_card(&"time_2000"), "след приносит карту «20:00»")
	rt.give_card(f.testimony_kitchen)
	check(rt.has_card(&"time_1930"), "показание приносит карту «19:30»")
	check(not rt.get_board_cards().has(f.time_eight), "время на доску выводов не кладут")


func test_weapon_fallback_only_without_weapon() -> void:
	var ans := f.case_data.answer_for(GameTypes.ChainLink.WEAPON)
	check(ans.accepts(f.knife, []), "сам нож верен всегда")
	check(ans.accepts(f.wound, [f.wound]), "ножа нет — рана подходит")
	check(not ans.accepts(f.wound, [f.wound, f.knife]), "нож найден — класть надо нож")
	check(not ans.accepts(f.footprint, [f.footprint]), "неподходящая улика не засчитывается")


func test_accusation_wins_with_wound_when_knife_not_found() -> void:
	var s := rt.start_interrogation(f.cook)
	s.begin()
	rt.give_card(f.testimony_kitchen)
	rt.give_card(f.footprint)
	rt.give_card(f.garden_soil)
	rt.give_card(f.wound)
	s.challenge(f.cook.find_card(&"lie_library"), f.garden_soil)
	rt.visit_location(&"hall")
	var a := rt.start_accusation(f.cook)
	_to_version(a)
	check_eq(a.phase, AccusationSession.Phase.VERSION)
	var L := GameTypes.ChainLink
	a.place(L.MOTIVE, f.letter)
	a.place(L.PLACE, f.place_hall)
	a.place(L.TIME, f.time_eight)
	check(a.place(L.WEAPON, f.wound).ok)
	check_eq(a.present().correct, 4, "нож не найден — «Колотая рана» засчитана")
