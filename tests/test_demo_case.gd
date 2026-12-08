extends TestCase
## Демо-дело «Нож в золе»: проверка данных и полное прохождение.

const CASE_PATH := "res://content/cases/fireplace/case.tres"

const L := GameTypes.ChainLink

var c: CaseData
var rt: CaseRuntime


func before_each() -> void:
	c = load(CASE_PATH)
	rt = CaseRuntime.new(c, load("res://content/modes/normal.tres"), new_bus())


func card(id: String) -> CardData:
	return c.get_card(StringName(id))


func insp(id: String) -> InspectableData:
	return c.find_inspectable(StringName(id))


func test_validator_has_no_errors() -> void:
	var v := CaseValidator.validate(c)
	check(v.is_ok(), v.report())
	if not v.warnings.is_empty():
		print(v.report())


func test_validator_catches_typo() -> void:
	var bad := UnlockInspectableEffect.new()
	bad.inspectable_id = &"no_such_object"
	var r := RecipeData.new()
	r.id = &"typo"
	r.effects.append(bad)
	var i := InspectableData.new()
	i.id = &"tmp"
	i.slots.append(SlotDefinition.make(GameTypes.SlotKind.ACTION))
	i.recipes.append(r)
	var loc := LocationData.new()
	loc.id = &"tmp_loc"
	loc.inspectables.append(i)
	var c2 := c.duplicate()
	c2.locations = c.locations.duplicate()
	c2.locations.append(loc)
	var v := CaseValidator.validate(c2)
	check(not v.is_ok(), "опечатка в id должна ловиться")


func test_full_playthrough() -> void:
	rt.start_new([card("item_lamp"), card("item_magnifier"), card("item_lockpick"), card("know_medicine"), card("know_gossip")])
	var A := func(id): return card(id)
	rt.visit_location(&"living_room")
	check_eq(rt.try_inspect(insp("fireplace"), [A.call("act_search"), A.call("item_lamp")]).outcome, InspectResult.Outcome.SUCCESS)
	check_eq(rt.try_inspect(insp("body"), [A.call("act_search"), null]).outcome, InspectResult.Outcome.SUCCESS)
	check(not rt.is_inspectable_available(insp("secret_safe")), "тайник скрыт")
	rt.try_inspect(insp("bookshelf"), [A.call("act_examine"), A.call("know_gossip")])
	check(rt.is_inspectable_available(insp("secret_safe")), "тайник открыт")
	check_eq(rt.try_inspect(insp("secret_safe"), [A.call("act_force"), A.call("item_lockpick")]).outcome, InspectResult.Outcome.SUCCESS)
	rt.visit_location(&"shed")
	rt.try_inspect(insp("toolbox"), [A.call("act_search")])
	check(rt.has_card(&"item_shovel"))
	rt.try_inspect(insp("boots"), [A.call("act_examine"), A.call("item_magnifier")])
	rt.try_inspect(insp("fireplace"), [A.call("act_search"), A.call("item_shovel")])
	check(rt.has_card(&"ev_ash_knife"), "нож из золы")

	var cook := c.find_suspect(&"cook")
	var s := rt.start_interrogation(cook)
	s.begin()
	check_eq(s.questions().size(), 4, "три базовых вопроса + вопрос про нож (нож уже найден)")
	check(not rt.is_location_available(&"kitchen"))
	s.ask(cook.find_card(&"q_knife"))
	check(rt.is_location_available(&"kitchen"), "кухня открылась после ответа про нож")
	var doing := cook.find_card(&"doing")
	s.ask(doing)
	s.ask(s.follow_ups(doing)[0])
	check(rt.has_card(&"t_cook_dinner"), "уточнение «подал ужин»")
	var dinner := cook.find_card(&"doing_dinner")
	check_eq(s.challenge(dinner, A.call("ev_receipt")).kind, InterrogationSession.Kind.FOLLOW_UP, "расписка открывает долг")
	check(rt.has_card(&"t_cook_debt"))
	var where := cook.find_card(&"where")
	s.ask(where)
	check_eq(s.challenge(where, A.call("ev_garden_soil")).kind, InterrogationSession.Kind.CONTRADICTION)
	check(rt.has_card(&"c_cook_lied"))

	var a := rt.start_accusation(cook)
	a.begin()
	var lie: StoryStatementData = a.current[2]
	check(a.attack(lie, A.call("c_cook_lied")).retreated, "отступил на «был в саду»")
	var st: StoryStatementData = a.current[2]
	check(a.attack(st, A.call("ev_footprint")).defense_collapsed, "след у камина ломает защиту")
	a.place(L.MOTIVE, A.call("ev_receipt"))
	a.place(L.PLACE, A.call("pl_living_room"))
	check(rt.has_card(&"time_2000"), "карта «20:00» пришла с показаниями")
	check(not a.place(L.TIME, A.call("c_cook_lied")).ok, "во «Время» — только карта времени")
	a.place(L.TIME, A.call("time_2000"))
	a.place(L.WEAPON, A.call("ev_ash_knife"))
	var r := a.present()
	check_eq(r.correct, 4)
	check_eq(a.status, AccusationSession.Status.CONFESSION, "признание повара")
