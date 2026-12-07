extends Node
## Дымовой тест в настоящем режиме игры (с автозагрузками):
## компилирует все скрипты, проходит экраны по очереди и, если есть
## рендер, сохраняет скриншоты в user://smoke/.
##
## Запуск: godot --headless res://tests/smoke.tscn
## Со скриншотами (нужен экран/xvfb): godot res://tests/smoke.tscn -- --shots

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


func _shot(name: String) -> void:
	for i in 6:
		await get_tree().process_frame
	if not shots:
		return
	DirAccess.make_dir_recursive_absolute("user://smoke")
	var img := get_viewport().get_texture().get_image()
	img.save_png("user://smoke/%s.png" % name)
	print("SMOKE: снимок ", ProjectSettings.globalize_path("user://smoke/%s.png" % name))


func _run() -> void:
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
	if not opened[0]:
		printerr("SMOKE: клик по камину не открыл объект")
		errors += 1
	else:
		print("SMOKE: клик по камину открыл крупный план")
	var panel: InspectPanel = main.find_children("*", "InspectPanel", true, false)[0]
	panel._on_hand_card(c.get_card(&"act_search"))
	panel._on_hand_card(c.get_card(&"item_lamp"))
	await _shot("07_inspect_slots")
	panel._on_apply()
	await _shot("08_inspect_result")
	EventBus.screen_requested.emit(&"interrogation", {"suspect": c.find_suspect(&"cook")})
	await _shot("09_interrogation")
	EventBus.screen_requested.emit(&"accusation", {"suspect": c.find_suspect(&"cook")})
	await _shot("10_accusation")
