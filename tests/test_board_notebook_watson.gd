extends TestCase
## Доска выводов, блокнот вопросов и «Спросить Ватсона».

var f: TestFixtures
var rt: CaseRuntime
var conclusion: CardData
var ded: DeductionData


func before_each() -> void:
	f = TestFixtures.new()
	# Вывод: след из камина + земля из сада → «Убийца пришёл из сада».
	conclusion = TestFixtures.card("ded_garden", GameTypes.CardType.DEDUCTION, ["сад", "вывод"])
	ded = DeductionData.new()
	ded.id = &"from_garden"
	ded.first = SlotCondition.specific(f.footprint)
	ded.second = SlotCondition.new()
	ded.second.mode = SlotCondition.Mode.HAS_TAG
	ded.second.tag = &"сад"
	ded.result_card = conclusion
	ded.text = "Убийца пришёл из **сада**!"
	f.case_data.deductions.append(ded)


func _start(mode: ModeSettings = null) -> void:
	rt = CaseRuntime.new(f.case_data, mode if mode else f.normal, new_bus())
	rt.start_new([f.lamp, f.medicine])


static func has_card(card: CardData) -> HasCardCondition:
	var c := HasCardCondition.new()
	c.card = card
	return c


# --------------------------------------------------------------- доска

func test_deduction_in_any_order_gives_card() -> void:
	_start()
	rt.give_card(f.footprint)
	rt.give_card(f.garden_soil)
	var r := rt.try_deduce(f.garden_soil, f.footprint)
	check_eq(r.outcome, DeductionResult.Outcome.SUCCESS)
	check(rt.has_card(&"ded_garden"), "получен вывод")
	check(r.texts.has("Убийца пришёл из **сада**!"), "текст озарения")
	check_eq(r.gained.size(), 1)
	var again := rt.try_deduce(f.footprint, f.garden_soil)
	check_eq(again.outcome, DeductionResult.Outcome.REPEAT, "повтор")


func test_wrong_pair_close_hint_only_in_normal() -> void:
	_start()
	rt.give_card(f.footprint)
	rt.give_card(f.knife)
	check_eq(rt.try_deduce(f.footprint, f.knife).outcome, DeductionResult.Outcome.CLOSE, "Нормальный: «что-то в этом есть»")
	check_eq(rt.try_deduce(f.knife, f.letter).outcome, DeductionResult.Outcome.WRONG)
	_start(f.sherlock)
	rt.give_card(f.footprint)
	rt.give_card(f.knife)
	check_eq(rt.try_deduce(f.footprint, f.knife).outcome, DeductionResult.Outcome.WRONG, "Шерлок молчит")


func test_invalid_pairs() -> void:
	_start()
	check_eq(rt.try_deduce(f.letter, f.letter).outcome, DeductionResult.Outcome.INVALID, "одна и та же карта")
	check_eq(rt.try_deduce(f.letter, f.footprint).outcome, DeductionResult.Outcome.INVALID, "карты нет в руке")


func test_deduction_card_is_attack_and_version_card() -> void:
	check(DuelRules.ATTACK_TYPES.has(GameTypes.CardType.DEDUCTION), "выводом можно возражать")
	for link in DuelRules.VERSION_LINKS:
		if link == GameTypes.ChainLink.TIME:
			check(not DuelRules.link_accepts_type(link, GameTypes.CardType.DEDUCTION), "во «Время» — только карты времени")
			check(DuelRules.link_accepts_type(link, GameTypes.CardType.TIME))
		else:
			check(DuelRules.link_accepts_type(link, GameTypes.CardType.DEDUCTION), "вывод подходит к пункту версии")


func test_deduction_fires_trigger_and_saves() -> void:
	var t := TriggerData.new()
	t.id = &"eureka"
	t.event = TriggerData.Event.DEDUCTION_MADE
	t.subject = &"from_garden"
	var fl := SetFlagEffect.new()
	fl.flag = &"eureka"
	t.effects.append(fl)
	f.case_data.triggers.append(t)
	_start()
	rt.give_card(f.footprint)
	rt.give_card(f.garden_soil)
	rt.try_deduce(f.footprint, f.garden_soil)
	check(rt.get_flag(&"eureka"), "триггер «Сделан вывод»")
	var st := CaseState.from_dict(JSON.parse_string(JSON.stringify(rt.state.to_dict())))
	check(st.deductions_done.has("from_garden"), "вывод в сохранении")


func test_solver_uses_board() -> void:
	# Ложь повара ломается только выводом: без доски дело не решить.
	f.case_data.suspects[0].story[1].broken_by.assign([conclusion])
	var r := CaseSolver.solve(f.case_data, f.normal)
	check(r.obtained.has("ded_garden"), "робот-сыщик делает выводы на доске")


# --------------------------------------------------------------- блокнот

func _questions() -> void:
	var q1 := QuestionData.new()
	q1.id = &"who_knife"
	q1.text = "Откуда в камине **нож**?"
	q1.opens_when.append(has_card(f.knife))
	q1.answered_when.append(has_card(f.testimony_kitchen))
	q1.answer = "Нож пропал с кухни."
	var q2 := QuestionData.new()
	q2.id = &"where_cook"
	q2.text = "Где был повар?"
	var ar := AnswerRevealedCondition.new()
	ar.suspect_id = &"cook"
	ar.answer_id = &"truth_garden"
	q2.answered_when.append(ar)
	f.case_data.questions.assign([q1, q2])


func test_notebook_opens_and_answers() -> void:
	_questions()
	_start()
	check_eq(rt.get_notebook().size(), 1, "с начала — только вопрос без условий")
	rt.give_card(f.knife)
	check_eq(rt.question_status(f.case_data.questions[0]), CaseRuntime.QuestionStatus.OPEN, "нашли нож — вопрос")
	rt.give_card(f.testimony_kitchen)
	check_eq(rt.question_status(f.case_data.questions[0]), CaseRuntime.QuestionStatus.ANSWERED, "ответ найден")
	check_eq(rt.get_notebook()[0].id, &"where_cook", "открытые — выше решённых")


func test_notebook_answer_from_interrogation() -> void:
	_questions()
	_start()
	rt.give_card(f.garden_soil)
	var s := rt.start_interrogation(f.cook)
	s.begin()
	var lie: SuspectCardData = f.cook.find_card(&"lie_library")
	s.challenge(lie, f.garden_soil)
	check_eq(rt.question_status(f.case_data.questions[1]), CaseRuntime.QuestionStatus.ANSWERED, "правда прозвучала — вопрос решён")


func test_validator_checks_board_and_notebook() -> void:
	var bad := DeductionData.new()
	bad.id = &"bad"
	bad.first = SlotCondition.make(SlotCondition.Mode.ANY_CARD)
	f.case_data.deductions.append(bad)
	var q := QuestionData.new()
	q.id = &"q"
	q.text = "?"
	var ar := AnswerRevealedCondition.new()
	ar.suspect_id = &"cook"
	ar.answer_id = &"nope"
	q.opens_when.append(ar)
	f.case_data.questions.append(q)
	var rep := CaseValidator.validate(f.case_data).report()
	check(rep.contains("Вывод 'bad'"), "плохая пара")
	check(rep.contains("никогда не закроется"), "вопрос без решения")
	check(rep.contains("нет ответа 'nope'"), "опечатка в ответе")


func test_board_and_notebook_roundtrip_json() -> void:
	_questions()
	var r := CaseJson.parse(CaseJson.to_json(f.case_data))
	check(r.ok(), r.report())
	check_eq(r.case_data.deductions[0].id, &"from_garden")
	check_eq(r.case_data.deductions[0].first.card.id, &"footprint")
	check_eq(r.case_data.questions[1].answered_when[0].answer_id, &"truth_garden")


# --------------------------------------------------------------- Ватсон

func test_watson_points_to_new_location_then_object() -> void:
	_start()
	rt.visit_location(&"hall")
	var t := rt.ask_watson()
	check(t.contains("Мы ещё не были"), "сначала — непосещённая локация: " + t)
	rt.visit_location(&"shed")
	t = rt.ask_watson()
	check(t.contains("стоит ещё раз изучить"), "потом — объект: " + t)
	var t2 := rt.ask_watson()
	check(t2.contains("попробуйте") and t2.contains("«"), "повтор — подробнее: " + t2)


func test_watson_question_and_deduction() -> void:
	f.hall.suspects.assign([f.cook])
	f.fireplace.recipes.clear()
	_start()
	rt.visit_location(&"hall")
	rt.visit_location(&"shed")
	f.shed_box.recipes.clear()
	var t := rt.ask_watson()
	check(t.contains("Повар") and t.contains("спросить"), "вопрос на допросе: " + t)
	var s := rt.start_interrogation(f.cook)
	s.begin()
	for q in s.questions():
		s.ask(q)
	for a in s.answers():
		for fu in s.follow_ups(a):
			s.ask(fu)
	rt.give_card(f.footprint)
	rt.give_card(f.garden_soil)
	t = rt.ask_watson()
	check(t.contains("доску выводов"), "доска: " + t)
	t = rt.ask_watson()
	check(t.contains("свяжите"), "подробно: " + t)


func test_watson_limited_in_sherlock() -> void:
	_start(f.sherlock)
	check_eq(rt.watson_left(), 2)
	var t := rt.ask_watson()
	check_eq(rt.ask_watson(), t, "повтор без новой информации")
	check_eq(rt.watson_left(), 1, "повтор бесплатный")
	rt.visit_location(&"hall")
	rt.ask_watson()
	check_eq(rt.watson_left(), 0)
	rt.visit_location(&"shed")
	check(rt.ask_watson().contains("сами"), "подсказки кончились")
