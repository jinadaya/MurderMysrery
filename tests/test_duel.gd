extends TestCase
## Допрос и финал (разделы 6–7).

var f: TestFixtures
var rt: CaseRuntime


func before_each() -> void:
	f = TestFixtures.new()
	rt = CaseRuntime.new(f.case_data, f.normal, new_bus())
	rt.start_new([f.lamp, f.medicine])


func test_begin_gives_person_and_opening_statement() -> void:
	var s := rt.start_interrogation(f.cook)
	s.begin()
	check(rt.has_card(&"person_cook"), "карта персоны")
	check(rt.has_card(&"t_library"), "вступительное заявление = показание")
	check_eq(s.open_lies().size(), 1)


func test_tag_match_reveals_fact() -> void:
	var s := rt.start_interrogation(f.cook)
	s.begin()
	rt.give_card(f.knife)
	var r := s.play_card(f.knife)
	check_eq(r.kind, InterrogationSession.Kind.REVEALED)
	check_eq(r.suspect_card.id, &"fact_knife")
	check(r.matched_tags.has(&"кухня"))
	check(rt.has_card(&"t_kitchen"))


func test_miss_raises_tension_until_silent_and_new_evidence_wakes() -> void:
	var s := rt.start_interrogation(f.cook)
	s.begin()
	var r := s.play_card(f.medicine)
	check_eq(r.kind, InterrogationSession.Kind.MISS)
	check_eq(s.tension(), 1)
	check_eq(s.play_card(f.medicine).kind, InterrogationSession.Kind.REPEAT, "повтор не поднимает напряжение")
	s.play_card(f.place_hall if rt.has_card(&"place_hall") else f.letter)
	rt.give_card(f.lamp)
	var extra := TestFixtures.card("misc", GameTypes.CardType.TESTIMONY, ["ничего"])
	rt.give_card(extra)
	r = s.play_card(extra)
	check(r.became_silent, "замолчал на максимуме")
	check_eq(s.play_card(f.knife).kind, InterrogationSession.Kind.SILENT)
	rt.give_card(f.footprint) # новая улика
	check(not s.st().silent, "заговорил после новой улики")


func test_contradiction() -> void:
	var s := rt.start_interrogation(f.cook)
	s.begin()
	rt.give_card(f.garden_soil)
	var r := s.play_card(f.garden_soil)
	check_eq(r.kind, InterrogationSession.Kind.CONTRADICTION)
	check(rt.has_card(&"contra_cook"))


func _prepare_full_case() -> void:
	var s := rt.start_interrogation(f.cook)
	s.begin()
	rt.give_card(f.testimony_kitchen)
	rt.give_card(f.knife)
	rt.give_card(f.footprint)
	rt.give_card(f.garden_soil)
	s.play_card(f.garden_soil) # противоречие
	rt.visit_location(&"hall")


func test_accusation_win() -> void:
	_prepare_full_case()
	var a := rt.start_accusation(f.cook)
	a.begin()
	check_eq(a.current_link(), GameTypes.ChainLink.MOTIVE)
	check(a.place_link(f.letter).ok)
	var step := a.place_link(f.knife)
	check(step.refutation != null, "опровержение на орудие")
	# перебиваем картой с тегом «кухня»: нож уже на столе, нужен другой — показание
	rt.give_card(f.testimony_kitchen)
	step = a.counter(f.testimony_kitchen)
	check(step.countered, "опровержение перебито")
	a.place_link(f.place_hall)
	step = a.place_link(f.person_cook)
	check(step.refutation != null and step.refutation.based_on_lie)
	step = a.counter(f.contradiction)
	check(step.countered, "противоречие бьёт ложь")
	check_eq(a.status, AccusationSession.Status.CONFESSION, "признание")
	check_eq(rt.state.case_outcome, "won")
	check_eq(a.correct_links(), 4)


func test_wrong_card_for_link_rejected() -> void:
	_prepare_full_case()
	var a := rt.start_accusation(f.cook)
	a.begin()
	var step := a.place_link(f.knife) # нож не мотив
	check(not step.ok)
	check_eq(a.current_link(), GameTypes.ChainLink.MOTIVE)


func test_innocent_defends_easily() -> void:
	_prepare_full_case()
	rt.meet_suspect(f.gardener)
	var a := rt.start_accusation(f.gardener)
	a.begin()
	a.place_link(f.letter)
	a.place_link(f.knife)
	a.place_link(f.place_hall)
	var step := a.place_link(f.gardener.person_card)
	check(step.refutation != null and step.refutation.unbeatable, "непробиваемое алиби")
	a.counter(f.contradiction)
	check(a.conviction < f.normal.player_conviction)
	a.place_link(f.footprint)
	check_eq(a.status, AccusationSession.Status.FAILED)
	check_eq(rt.state.case_outcome, "", "в Нормальном есть вторая попытка")
	check(not rt.has_card(&"knife"), "выложенные карты сгорели")


func test_judge_hearing_fails_when_there_is_a_killer() -> void:
	_prepare_full_case()
	var a := rt.start_judge_hearing()
	a.begin()
	check(a.no_accused)
	check(not a.links.has(GameTypes.ChainLink.KILLER), "у суда нет звена «Убийца»")
	var step := a.place_link(f.letter)
	check(step.refutation != null and step.refutation.unbeatable, "суд не верит, если убийца есть")
	check(a.visible_refutations().all(func(r): return r.id != &"auto_alibi"), "автоматическое возражение не подсказывается")


func test_judge_hearing_wins_when_no_killer() -> void:
	f.case_data.culprit = null
	_prepare_full_case()
	var a := rt.start_judge_hearing()
	a.begin()
	a.place_link(f.letter)
	a.place_link(f.knife)
	if a.pending_refutation:
		a.counter(f.testimony_kitchen)
	a.place_link(f.place_hall)
	if not a.is_finished():
		a.place_link(f.footprint)
	check_eq(a.status, AccusationSession.Status.CONFESSION, "суд принял версию")
	check_eq(rt.state.case_outcome, "won")
