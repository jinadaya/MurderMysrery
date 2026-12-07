extends TestCase
## Правила мини-игры со слотами (раздел 5 дизайн-документа).

var f: TestFixtures
var rt: CaseRuntime


func before_each() -> void:
	f = TestFixtures.new()
	rt = CaseRuntime.new(f.case_data, f.normal, new_bus())
	rt.start_new([f.lamp, f.medicine])


func test_most_specific_recipe_wins() -> void:
	var r := RecipeResolver.resolve(f.fireplace, [f.search, f.lamp])
	check_eq(r.id, &"search_lamp")
	r = RecipeResolver.resolve(f.fireplace, [f.search, null])
	check_eq(r.id, &"search_empty")
	check(RecipeResolver.resolve(f.fireplace, [f.inspect, f.lamp]) == null, "неподходящая комбинация")


func test_success_gives_card_and_spends_charge() -> void:
	var before := rt.get_charges(&"lamp")
	var res := rt.try_inspect(f.fireplace, [f.search, f.lamp])
	check_eq(res.outcome, InspectResult.Outcome.SUCCESS)
	check(rt.has_card(&"footprint"), "получен след")
	check_eq(rt.get_charges(&"lamp"), before - 1, "заряд потрачен")
	check_eq(res.texts.size(), 1)


func test_repeat_is_free() -> void:
	rt.try_inspect(f.fireplace, [f.search, f.lamp])
	var charges := rt.get_charges(&"lamp")
	var res := rt.try_inspect(f.fireplace, [f.search, f.lamp])
	check_eq(res.outcome, InspectResult.Outcome.REPEAT)
	check_eq(rt.get_charges(&"lamp"), charges, "повтор не тратит заряд")
	check_eq(res.texts.size(), 1, "повтор показывает тот же текст")


func test_partial_does_not_cost_attempt() -> void:
	var res := rt.try_inspect(f.fireplace, [f.search, null])
	check_eq(res.outcome, InspectResult.Outcome.PARTIAL)
	check_eq(rt.attempts_left(f.fireplace), f.normal.wrong_attempts_per_object)
	check_eq(rt.secrets_left(f.fireplace), 2, "частичный не считается секретом")


func test_wrong_attempts_lock_object_and_reopen_on_new_card() -> void:
	f.fireplace.slots[1].kind = GameTypes.SlotKind.ANY
	rt.try_inspect(f.fireplace, [f.inspect, f.lamp])
	rt.try_inspect(f.fireplace, [f.inspect, null])
	var again := rt.try_inspect(f.fireplace, [f.inspect, null])
	check_eq(again.outcome, InspectResult.Outcome.REPEAT, "повтор неверной комбинации бесплатен")
	check(not rt.is_inspectable_locked(f.fireplace), "после 2 ошибок ещё открыт")
	var res := rt.try_inspect(f.fireplace, [f.inspect, f.medicine])
	check_eq(res.outcome, InspectResult.Outcome.WRONG)
	check(res.locked_now, "объект закрыт после 3 ошибок")
	check_eq(rt.try_inspect(f.fireplace, [f.search, f.lamp]).outcome, InspectResult.Outcome.LOCKED)
	# Лопатка подходит к непройденному рецепту -> объект открывается.
	rt.give_card(f.medicine) # не подходит ни к одному рецепту
	check(rt.is_inspectable_locked(f.fireplace), "неподходящая карта не открывает")
	rt.give_card(f.shovel)
	check(not rt.is_inspectable_locked(f.fireplace), "повторное открытие")
	check(rt.state.get_inspectable(&"fireplace").reopened)
	res = rt.try_inspect(f.fireplace, [f.search, f.shovel])
	check_eq(res.outcome, InspectResult.Outcome.SUCCESS)
	check(rt.has_card(&"knife"))


func test_invalid_card_in_wrong_slot() -> void:
	var res := rt.try_inspect(f.fireplace, [f.lamp, f.search])
	check_eq(res.outcome, InspectResult.Outcome.INVALID)
	check_eq(rt.attempts_left(f.fireplace), 3)


func test_exhausted_item_unusable() -> void:
	rt.state.charges["lamp"] = 0
	var res := rt.try_inspect(f.fireplace, [f.search, f.lamp])
	check_eq(res.outcome, InspectResult.Outcome.INVALID)


func test_sherlock_charges_and_attempts() -> void:
	var rt2 := CaseRuntime.new(f.case_data, f.sherlock, new_bus())
	rt2.start_new([f.lamp])
	check_eq(rt2.attempts_left(f.fireplace), f.sherlock.wrong_attempts_per_object)
	check(rt2.get_charges(&"lamp") <= rt.get_charges(&"lamp"), "в Шерлоке зарядов не больше")


func test_place_card_on_first_visit() -> void:
	rt.visit_location(&"hall")
	check(rt.has_card(&"place_hall"))


func test_card_index_finds_cards_from_effects() -> void:
	f.case_data.rebuild_card_index()
	check(f.case_data.get_card(&"knife") != null, "карта из эффекта рецепта")
	check(f.case_data.get_card(&"t_kitchen") != null, "карта из руки подозреваемого")


func test_save_load_roundtrip() -> void:
	rt.try_inspect(f.fireplace, [f.search, f.lamp])
	rt.set_flag(&"door_open")
	var json := JSON.stringify(rt.state.to_dict())
	var restored := CaseState.from_dict(JSON.parse_string(json))
	check_eq(restored.hand, rt.state.hand)
	check_eq(restored.charges, rt.state.charges)
	check(restored.flags.get("door_open", false))
	check(restored.get_inspectable(&"fireplace").completed.has("search_lamp"))
	var rt3 := CaseRuntime.new(f.case_data, f.normal, new_bus(), restored)
	var res := rt3.try_inspect(f.fireplace, [f.search, f.lamp])
	check_eq(res.outcome, InspectResult.Outcome.REPEAT, "после загрузки идемпотентность сохраняется")


func test_cards_for_slot_split_by_type() -> void:
	rt.give_card(f.footprint)
	var action_slot := f.fireplace.slots[0]
	var tool_slot := f.fireplace.slots[1]
	var actions := rt.get_cards_for_slot(action_slot)
	check(actions.all(func(c): return c.type == GameTypes.CardType.ACTION) and actions.size() == 2, "слот «Действие» — только действия")
	var tools := rt.get_cards_for_slot(tool_slot)
	check(tools.size() == 1 and tools[0] == f.lamp, "слот «Инструмент» — только предметы")
	var any := SlotDefinition.make(GameTypes.SlotKind.ANY)
	check(rt.get_cards_for_slot(any).has(f.footprint), "слот «Любая карта» — и улики тоже")


func test_new_card_restores_attempts_of_open_object() -> void:
	# Две ошибки, объект ещё открыт; находим лопату (подходит к рецепту) —
	# попытки возвращаются, неверная комбинация с ней не закроет объект.
	f.fireplace.slots[1].kind = GameTypes.SlotKind.ANY
	rt.try_inspect(f.fireplace, [f.inspect, f.lamp])
	rt.try_inspect(f.fireplace, [f.inspect, null])
	check_eq(rt.attempts_left(f.fireplace), f.normal.wrong_attempts_per_object - 2)
	rt.give_card(f.shovel)
	check_eq(rt.attempts_left(f.fireplace), f.normal.wrong_attempts_per_object, "попытки восстановлены")
	check(not rt.is_inspectable_locked(f.fireplace), "объект открыт")
