extends Node
## Дымовой тест в настоящем режиме игры (с автозагрузками):
## компилирует все скрипты, проходит экраны по очереди и, если есть
## рендер, сохраняет скриншоты в user://smoke/.
##
## Запуск: godot --headless res://tests/smoke.tscn
## Со скриншотами (нужен экран/xvfb): godot res://tests/smoke.tscn -- --shots
## Без подсказок обучения на скриншотах: -- --shots --clean

var shots := false
var errors := 0


func _ready() -> void:
	shots = "--shots" in OS.get_cmdline_user_args()
	_compile_all("res://")
	await _run()
	print("SMOKE: ошибок: %d" % errors)
	get_tree().quit(1 if errors > 0 else 0)


func _compile_all(dir: String) -> void:
	for f in DirAccess.get_files_at(dir):
		if f.ends_with(".gd"):
			var s: GDScript = load(dir.path_join(f))
			if s == null or not s.can_instantiate() and not s.is_abstract():
				printerr("SMOKE: не компилируется ", dir.path_join(f))
				errors += 1
	for d in DirAccess.get_directories_at(dir):
		if not d.begins_with("."):
			_compile_all(dir.path_join(d))


func _expect(cond: bool, what: String) -> void:
	if cond:
		print("SMOKE: ok — ", what)
	else:
		printerr("SMOKE: FAIL — ", what)
		errors += 1


func _shot(name: String) -> void:
	for i in 6:
		await get_tree().process_frame
	if not shots:
		return
	if "--clean" in OS.get_cmdline_user_args():
		# Скриншоты для документации — без подсказок обучения.
		for h in get_tree().root.find_children("*", "HintOverlay", true, false):
			h.dismiss_all()
		await get_tree().process_frame
	DirAccess.make_dir_recursive_absolute("user://smoke")
	var img := get_viewport().get_texture().get_image()
	img.save_png("user://smoke/%s.png" % name)
	print("SMOKE: снимок ", ProjectSettings.globalize_path("user://smoke/%s.png" % name))


## Перетащить контрол мышью в точку (настоящие события ввода).
func _drag(from: Control, to: Vector2) -> void:
	for h in get_tree().root.find_children("*", "HintOverlay", true, false):
		h.dismiss_all()
	var start := from.get_global_rect().get_center()
	var hover := InputEventMouseMotion.new()
	hover.position = start
	hover.global_position = start
	get_viewport().push_input(hover, true)
	await get_tree().process_frame
	var press := InputEventMouseButton.new()
	press.button_mask = MOUSE_BUTTON_MASK_LEFT
	press.button_index = MOUSE_BUTTON_LEFT
	press.pressed = true
	press.position = start
	press.global_position = start
	get_viewport().push_input(press, true)
	await get_tree().process_frame
	for i in 8:
		var m := InputEventMouseMotion.new()
		var p := start.lerp(to, (i + 1) / 8.0)
		m.position = p
		m.global_position = p
		m.relative = (to - start) / 8.0
		m.button_mask = MOUSE_BUTTON_MASK_LEFT
		get_viewport().push_input(m, true)
		await get_tree().process_frame
	var rel := InputEventMouseButton.new()
	rel.button_index = MOUSE_BUTTON_LEFT
	rel.pressed = false
	rel.position = to
	rel.global_position = to
	get_viewport().push_input(rel, true)
	for i in 4:
		await get_tree().process_frame


func _run() -> void:
	# Своя кампания с чистого листа: прогресс игрока не трогаем.
	DirAccess.make_dir_recursive_absolute("user://smoke")
	DirAccess.remove_absolute("user://smoke/campaign.json")
	GameState.load_campaign(CampaignData.DEFAULT_PATH, "user://smoke/campaign.json")
	var main: Control = load("res://ui/screens/main.tscn").instantiate()
	add_child(main)
	await _shot("01_menu")
	EventBus.screen_requested.emit(&"deck", {})
	await _shot("02_deck")
	var c: CaseData = GameState.case_data
	var deck: Array[CardData] = []
	for id in ["item_lamp", "item_magnifier", "item_lockpick", "know_medicine", "know_gossip"]:
		deck.append(c.get_card(id))
	GameState.start_case(deck)
	EventBus.screen_requested.emit(&"map", {})
	await _shot("03_map")
	var living := c.find_location(&"living_room")
	EventBus.screen_requested.emit(&"diorama", {"location": living})
	await _shot("04_diorama_step0")
	var view: DioramaView = main.find_children("*", "DioramaView", true, false)[0]
	for i in 3:
		view.rotate_view(1)
		await get_tree().create_timer(0.6).timeout
		await _shot("05_diorama_step%d" % (i + 1))
		var hidden := []
		for w in view.room.get_walls():
			if w.is_hidden_by_camera:
				hidden.append(w.name)
		print("SMOKE: шаг %d, спрятаны стены: %s" % [i + 1, hidden])
	# Возвращаемся к шагу 0 и кликаем «мышью» по камину — проверка луча.
	view.rotate_view(1)
	await get_tree().create_timer(0.6).timeout
	await _shot("05b_back_to_step0")
	var hints: HintOverlay = main.find_children("*", "HintOverlay", true, false)[0]
	_expect(GameState.runtime.state.shown_hints.has("rotate"), "подсказка о повороте показана")
	hints.dismiss_all()
	var node := view.room.find_interactable(&"fireplace")
	var cam := view._rig.camera
	var vp_pos := cam.unproject_position(node.global_position + Vector3(0, 0.7, 0))
	var screen := view._container.get_global_transform_with_canvas() * (vp_pos * view._container.stretch_shrink)
	var opened := [false]
	EventBus.interactable_activated.connect(func(i): opened[0] = i.id == &"fireplace")
	var motion := InputEventMouseMotion.new()
	motion.position = screen
	get_viewport().push_input(motion)
	await get_tree().process_frame
	var ev := InputEventMouseButton.new()
	ev.button_index = MOUSE_BUTTON_LEFT
	ev.pressed = true
	ev.position = screen
	get_viewport().push_input(ev)
	await _shot("06_inspect")
	if DisplayServer.get_name() == "headless":
		# Без рендера луч проверить нельзя — открываем объект напрямую.
		if not opened[0]:
			EventBus.interactable_activated.emit(c.find_inspectable(&"fireplace"))
			await _shot("06_inspect")
	else:
		_expect(opened[0], "клик мышью по камину открыл крупный план")
	var panel: InspectPanel = main.find_children("*", "InspectPanel", true, false)[0]
	# Камера слетает к объекту, на полу — коврик со слотами.
	await get_tree().create_timer(1.2).timeout
	_expect(view.in_closeup and view.mat != null, "осмотр: камера у объекта, коврик на полу")
	_expect(view.mat.slot_faces.size() == panel._slots.size(), "на коврике столько слотов, сколько у объекта")
	panel._on_hand_card(c.get_card(&"act_search"))
	if DisplayServer.get_name() != "headless":
		# Перетаскиваем фонарик из руки прямо на слот на коврике.
		await _drag(panel._hand.get_view(&"item_lamp"), panel._zones[1].get_global_rect().get_center())
		_expect(panel._slots[1].card == c.get_card(&"item_lamp"), "карту перетащили на слот коврика")
	else:
		panel._on_hand_card(c.get_card(&"item_lamp"))
	await _shot("07_inspect_slots")
	panel._on_apply()
	await _shot("08_inspect_result")
	_expect(not panel._last_result.is_empty(), "результат лёг в слот «Результат»")
	_expect(panel._to_take.size() == 1, "находка лежит в «Результате», пока её не забрали")
	panel.take_found()
	await get_tree().create_timer(0.7).timeout
	_expect(panel._to_take.is_empty() and GameState.runtime.has_card(&"ev_footprint"), "находку забрали в колоду")
	# Колода по типу слота: выбран слот «Предмет» -> в руке только предметы.
	panel.select_slot(panel._slots[1])
	var tools_only := panel._hand._views.values().all(func(v): return v.card.type == GameTypes.CardType.ITEM)
	_expect(tools_only and not panel._hand._views.is_empty(), "слот «Предмет» показывает только предметы")
	await _shot("08b_tool_deck")
	panel.close()
	await get_tree().create_timer(1.0).timeout
	_expect(not view.in_closeup and view.mat == null, "после осмотра камера вернулась в изометрию")
	# Разговор начинается кликом по персонажу в диораме.
	EventBus.character_activated.emit(c.find_suspect(&"cook"))
	await get_tree().create_timer(0.6).timeout
	await _shot("09_interrogation")
	var table = main.get_child(main.get_child_count() - 1)
	_expect(table.get("interrogation") != null, "клик по персонажу открыл разговор")
	var cook := c.find_suspect(&"cook")
	table.ask(cook.find_card(&"where"))
	table.ask(cook.find_card(&"doing"))
	table.ask(cook.find_card(&"doing_dinner"))
	table.select_answer(cook.find_card(&"where"))
	table._on_card(c.get_card(&"ev_footprint"))
	await _shot("09b_interrogation_chat")
	_expect("Вы:" in table.chat_text(), "в переписке видно, что сказал игрок")
	_expect(GameState.runtime.has_card(&"t_cook_dinner"), "уточнение по жирному слову сработало")
	# Таро: карта в золе, аркан как ключ к шкафу, подсказка с карты местности.
	GameState.runtime.try_inspect(c.find_inspectable(&"fireplace"), [c.get_card(&"act_examine"), c.get_card(&"item_magnifier")])
	GameState.runtime.try_inspect(c.find_inspectable(&"bookshelf"), [c.get_card(&"act_examine"), c.get_card(&"tarot_tower")])
	_expect(GameState.runtime.found_threads().size() == 2, "найдены обе нити Таро")
	EventBus.screen_requested.emit(&"map", {})
	await _shot("18_map_taro_card")
	var map = main.get_child(main.get_child_count() - 1)
	map._taro_btn.pressed.emit()
	await _shot("18_map_taro_card")
	_expect("Таро выкладывает карту" in map._watson_text.text, "Таро ответил загадкой")
	EventBus.screen_requested.emit(&"accusation", {"suspect": cook})
	await _shot("10_accusation")
	table = main.get_child(main.get_child_count() - 1)
	table.select_statement(table.accusation.current[2])
	await _shot("10b_accusation_selected")
	_expect(table.accusation.phase == AccusationSession.Phase.STORY, "финал начинается с версии обвиняемого")
	var rt := GameState.runtime
	for id in ["c_cook_lied", "ev_footprint", "ev_receipt", "pl_living_room", "ev_ash_knife", "time_2000"]:
		rt.give_card(c.get_card(id))
	table._on_card(c.get_card(&"c_cook_lied"))
	await _shot("10c_accusation_retreat")
	table.select_statement(table.accusation.current[2])
	table._on_card(c.get_card(&"ev_footprint"))
	await _shot("10d_version_phase")
	_expect(table.accusation.phase == AccusationSession.Phase.VERSION, "защита рухнула — ваша версия")
	for pair in [[GameTypes.ChainLink.MOTIVE, "ev_receipt"], [GameTypes.ChainLink.PLACE, "pl_living_room"],
			[GameTypes.ChainLink.TIME, "time_2000"], [GameTypes.ChainLink.WEAPON, "ev_ash_knife"]]:
		table.select_link(pair[0])
		table._on_card(c.get_card(pair[1]))
	await _shot("10e_version_filled")
	table.select_link(GameTypes.ChainLink.TIME)
	_expect(table.accusation.cards_for_link(GameTypes.ChainLink.TIME).all(func(x): return x.type == GameTypes.CardType.TIME), "во «Время» предлагаются только карты времени")
	await _shot("10e_version_time")
	table._present()
	await _shot("10f_confession")
	_expect(table.accusation.status == AccusationSession.Status.CONFESSION, "признание через интерфейс")
	_expect("Признание" in table.chat_text(), "признание видно в переписке")
	_expect(GameState.campaign.has_fact("won:fireplace") and GameState.campaign.has_fact("thread:tower"), "кампания записала дело и нити")
	_expect(FileAccess.file_exists("user://smoke/campaign.json"), "кампания сохранилась")
	EventBus.screen_requested.emit(&"menu", {})
	await _shot("19_menu_taro_score")
	EventBus.screen_requested.emit(&"taro", {})
	var taro = main.get_child(main.get_child_count() - 1)
	_expect(GameState.campaign.pending_letters().size() == 2, "пришли письма: приглашение и «Вы заметили мою Башню»")
	taro._read_letter(GameState.campaign.pending_letters()[1])
	taro._toggle(&"tower")
	taro._toggle(&"ledger")
	taro._link()
	await _shot("20_taro_board")
	_expect(GameState.campaign.has_fact("revelation:organizer"), "на доске Таро раскрыто откровение")
	_expect("Откровение" in taro._reader.text, "откровение показано игроку")
	EventBus.screen_requested.emit(&"accusation", {"judge": true})
	await _shot("11_judge")
	table = main.get_child(main.get_child_count() - 1)
	_expect(table.accusation.no_accused and table.accusation.accepts_accident(), "суд излагает версию «несчастный случай»")

	# Дело Кена: раздевалка и допрос Барбары.
	var ken: CaseData = load("res://content/cases/ken/case.tres")
	GameState.select_case(ken)
	var kdeck: Array[CardData] = []
	for id in ["item_lamp", "item_magnifier", "item_lockpick", "know_medicine", "know_chemistry"]:
		kdeck.append(ken.get_card(id))
	GameState.start_case(kdeck)
	EventBus.screen_requested.emit(&"diorama", {"location": ken.find_location(&"locker_room")})
	await get_tree().create_timer(0.6).timeout
	await _shot("12_ken_locker_room")
	EventBus.screen_requested.emit(&"diorama", {"location": ken.find_location(&"warehouse")})
	await get_tree().create_timer(0.6).timeout
	await _shot("13_ken_warehouse")
	EventBus.screen_requested.emit(&"diorama", {"location": ken.find_location(&"office")})
	await get_tree().create_timer(0.6).timeout
	await _shot("14_ken_office")
	EventBus.character_activated.emit(ken.find_suspect(&"barbara"))
	await get_tree().create_timer(0.6).timeout
	table = main.get_child(main.get_child_count() - 1)
	var barbara := ken.find_suspect(&"barbara")
	table.ask(barbara.find_card(&"doing"))
	table.ask(barbara.find_card(&"saw"))
	await _shot("15_ken_barbara")
	_expect(table.interrogation.follow_ups(barbara.find_card(&"saw")).size() == 1, "у Барбары есть уточнение «молоко»")

	# Доска выводов, блокнот и Ватсон (дело Кена).
	var krt := GameState.runtime
	krt.give_card(ken.get_card(&"ev_heart"))
	krt.give_card(ken.get_card(&"ev_juice_bottle"))
	krt.give_card(ken.get_card(&"ev_leaflet_ken"))
	EventBus.screen_requested.emit(&"map", {})
	await get_tree().process_frame
	var map_s: Control = main.get_child(main.get_child_count() - 1)
	map_s._ask_watson()
	await _shot("16_ken_map_notebook_watson")
	_expect(map_s._notebook != null and map_s._notebook.text.contains("сердце"), "в блокноте появился вопрос про сердце")
	_expect(map_s._watson_text.text.begins_with("[b]Ватсон:"), "Ватсон ответил")
	EventBus.screen_requested.emit(&"board", {})
	await get_tree().process_frame
	var board: Control = main.get_child(main.get_child_count() - 1)
	var spot1: CardSpot = board.table.get_spot("Spot1")
	board._on_dropped(ken.get_card(&"ev_heart"), board.table.get_spot("Spot3"), null, "")
	board._on_dropped(ken.get_card(&"ev_leaflet_ken"), spot1, null, "")
	board._on_dropped(ken.get_card(&"ev_juice_bottle"), spot1, ken.get_card(&"ev_leaflet_ken"), "")
	_expect(board.table.stack_at("Spot1").size() == 3, "стопка: вкладыш, сок и вывод сверху")
	_expect(board.table.top_card("Spot1").id == &"ded_juice_poison", "вывод лёг поверх стопки")
	# Неверная пара: карта не ложится, остаётся в руке.
	board._on_dropped(ken.get_card(&"item_lamp"), board.table.get_spot("Spot3"), ken.get_card(&"ev_heart"), "")
	_expect(not board.table.has_card(ken.get_card(&"item_lamp")), "неверная пара — карта вернулась в руку")
	_expect(krt.has_card(&"ded_juice_poison"), "на доске сделан вывод «сок»")
	_expect(board._result.text.contains("Не сходится") or board._result.text.contains("Тепло"), "доска ответила на неверную пару")
	EventBus.screen_requested.emit(&"map", {})
	await get_tree().process_frame
	EventBus.screen_requested.emit(&"board", {})
	await get_tree().process_frame
	board = main.get_child(main.get_child_count() - 1)
	_expect(board.table.stack_at("Spot1").size() == 3 and board.table.has_card(ken.get_card(&"ev_heart")), "раскладка доски сохранилась")
	# Настоящее перетаскивание мышью: карта из руки — на пустое место 5.
	krt.give_card(ken.get_card(&"ev_blister"))
	board._refresh_hand()
	await get_tree().process_frame
	var hv: CardView = board._hand.get_view(&"ev_blister")
	board._hand.ensure_control_visible(hv)
	await get_tree().process_frame
	var spot5: CardSpot = board.table.get_spot("Spot5")
	await _drag(hv, spot5.get_global_rect().get_center())
	_expect(board.table.top_card("Spot5") != null and board.table.top_card("Spot5").id == &"ev_blister", "карту перетащили мышью на место")
	# И обратно в руку.
	var tv: CardView = board.table._views[&"ev_blister"]
	await _drag(tv, board._hand.get_global_rect().get_center())
	_expect(not board.table.has_card(ken.get_card(&"ev_blister")), "карту унесли со стола в руку")
	await _shot("17_ken_board")
	# Проигрыш: неверно обвинили — экран провала без разгадки.
	krt.lose_case("wrong_accused")
	EventBus.screen_requested.emit(&"map", {})
	await get_tree().create_timer(0.3).timeout
	var over: Control = main.get_child(main.get_child_count() - 1)
	_expect(over.get_script() == preload("res://ui/screens/game_over_screen.gd"), "проигрыш ведёт на экран провала")
	await _shot("18_game_over")
