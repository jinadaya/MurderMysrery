extends TestCase
## «Дело 1. Кен Ситхи»: проверка данных и полное прохождение по
## главному пути из документа дела.

const L := GameTypes.ChainLink

var c: CaseData
var rt: CaseRuntime


func before_each() -> void:
	c = load("res://content/cases/ken/case.tres")
	rt = CaseRuntime.new(c, load("res://content/modes/normal.tres"), new_bus())


func card(id: String) -> CardData:
	return c.get_card(StringName(id))


func insp(id: String) -> InspectableData:
	return c.find_inspectable(StringName(id))


func _do(obj: String, a: String, b = null) -> InspectResult:
	var slots: Array = [card(a)]
	if b != null:
		slots.append(card(b))
	return rt.try_inspect(insp(obj), slots)


func test_validator_has_no_errors() -> void:
	var v := CaseValidator.validate(c)
	check(v.is_ok(), v.report())
	if not v.warnings.is_empty():
		print(v.report())


func test_full_playthrough() -> void:
	rt.start_new([card("item_lamp"), card("item_magnifier"), card("item_lockpick"), card("know_medicine"), card("know_chemistry")])
	rt.visit_location(&"locker_room")
	check_eq(_do("body", "act_examine", "know_medicine").outcome, InspectResult.Outcome.SUCCESS)
	check_eq(_do("table", "act_examine", "item_lamp").outcome, InspectResult.Outcome.SUCCESS)
	_do("ken_locker", "act_search", "item_lockpick")
	check(rt.has_card(&"ev_tax_letter"), "письмо в налоговую")
	_do("ken_locker", "act_examine", "know_medicine")
	_do("sink", "act_sniff")
	_do("fridge", "act_search", "item_lamp")
	check(rt.has_card(&"ev_fridge_shelves"))

	# Барбара: «прибрала» -> бутылка в подсобке -> подсобка открылась.
	var barbara := c.find_suspect(&"barbara")
	var s := rt.start_interrogation(barbara)
	s.begin()
	check_eq(s.questions().size(), 3, "три базовых вопроса")
	var doing := barbara.find_card(&"doing")
	s.ask(doing)
	check(not rt.is_inspectable_available(insp("storeroom")), "подсобка скрыта")
	check_eq(s.challenge(doing, card("ev_bottle_ring")).kind, InterrogationSession.Kind.FOLLOW_UP, "липкий круг -> бутылка")
	check(rt.is_inspectable_available(insp("storeroom")), "подсобка открылась")
	var saw := barbara.find_card(&"saw")
	s.ask(saw)
	s.ask(s.follow_ups(saw)[0])
	check(rt.has_card(&"t_barbara_juice"), "пакет сока пропал")

	rt.visit_location(&"warehouse")
	check_eq(_do("storeroom", "act_sniff", "know_chemistry").outcome, InspectResult.Outcome.SUCCESS)
	_do("post_log", "act_examine", "item_magnifier")
	check(rt.has_card(&"ev_forged_log"))

	# Шонни: журнал -> Противоречие -> «покурить» -> видел Деви.
	var shonny := c.find_suspect(&"shonny")
	s = rt.start_interrogation(shonny)
	s.begin()
	var where := shonny.find_card(&"where")
	s.ask(where)
	check_eq(s.challenge(where, card("ev_forged_log")).kind, InterrogationSession.Kind.CONTRADICTION)
	var truth := shonny.find_card(&"where_truth")
	check(s.is_revealed(truth), "правда про перекур")
	s.ask(s.follow_ups(truth)[0])
	check(rt.has_card(&"t_shonny_saw_devi"), "Шонни видел Деви")

	# Ива: «шесть часов» появилось после показания Шонни.
	var iva := c.find_suspect(&"iva")
	s = rt.start_interrogation(iva)
	s.begin()
	var iwhere := iva.find_card(&"where")
	s.ask(iwhere)
	check_eq(s.follow_ups(iwhere).size(), 2, "приёмная + шесть часов")
	for f in s.follow_ups(iwhere):
		s.ask(f)
	check(rt.has_card(&"t_iva_saw_devi") and rt.has_card(&"t_devi_office"))
	var idoing := iva.find_card(&"doing")
	s.ask(idoing)
	check_eq(s.challenge(idoing, card("ev_tax_letter")).kind, InterrogationSession.Kind.CONTRADICTION)
	check(rt.has_card(&"t_iva_ken_asked"))
	s.ask(iva.find_card(&"doing_marks"))
	check(rt.has_card(&"know_customs"), "знание выдано в деле")

	# Офис: пакет в корзине.
	rt.visit_location(&"office")
	_do("basket", "act_search")
	check(rt.has_card(&"ev_juice_pack"))

	# Деви: ложь про раздевалку.
	var devi := c.find_suspect(&"devi")
	s = rt.start_interrogation(devi)
	s.begin()
	var dsaw := devi.find_card(&"saw")
	s.ask(dsaw)
	check_eq(s.challenge(dsaw, card("t_shonny_saw_devi")).kind, InterrogationSession.Kind.CONTRADICTION)
	check(rt.has_card(&"c_devi_locker"))

	# Финал.
	var a := rt.start_accusation(devi)
	a.begin()
	var by_id := func(id): return a.current.filter(func(x): return x.id == id)[0]
	var r := a.attack(by_id.call(&"d1940"), card("t_devi_office"))
	check(not r.broken, "19:40 — правда, ловушка")
	r = a.attack(by_id.call(&"d18"), card("c_devi_locker"))
	check(r.retreated, "отступил: заглянул проверить порядок")
	r = a.attack(by_id.call(&"d18b"), card("ev_juice_pack"))
	check(r.broken and not r.retreated)
	r = a.attack(by_id.call(&"d1830"), card("ev_tax_letter"))
	check(r.retreated, "отступил: уволил сгоряча")
	rt.give_card(card("t_iva_pills"))
	r = a.attack(by_id.call(&"d1830b"), card("t_iva_pills"))
	check(r.defense_collapsed, "защита рухнула")
	a.place(L.MOTIVE, card("ev_tax_letter"))
	a.place(L.PLACE, card("pl_locker_room"))
	a.place(L.TIME, card("t_iva_saw_devi"))
	a.place(L.WEAPON, card("ev_juice_bottle"))
	r = a.present()
	check_eq(r.correct, 4)
	check_eq(a.status, AccusationSession.Status.CONFESSION, "Деви признался")
	check("не хотел убивать" in a.final_line)


func test_time_trap_gives_three_of_four() -> void:
	rt.start_new([])
	for id in ["ev_tax_letter", "pl_locker_room", "t_devi_office", "ev_juice_bottle"]:
		rt.give_card(card(id))
	var placed := {L.MOTIVE: card("ev_tax_letter"), L.PLACE: card("pl_locker_room"),
		L.TIME: card("t_devi_office"), L.WEAPON: card("ev_juice_bottle")}
	check_eq(DuelRules.count_correct(c, placed), 3, "19:40 — ловушка, 3 из 4")


func test_judge_returns_case_if_anything_found() -> void:
	rt.start_new([])
	rt.give_card(card("ev_fridge_shelves"))
	var a := rt.start_judge_hearing()
	a.begin()
	check_eq(a.current.size(), 3)
	check(a.attack(a.current[0], card("ev_fridge_shelves")).broken)
	check_eq(a.status, AccusationSession.Status.RETURNED)
