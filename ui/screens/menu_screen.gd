extends Control
## Главное меню: выбор режима, новое дело, продолжить.

var _mode_desc: Label
var _case_label: Label


func enter(_params: Dictionary) -> void:
	var c := UI.margin(48)
	add_child(UI.full_rect(c))
	var v := UI.vbox(16)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	c.add_child(v)
	var title := UI.label("Детективные карты", 48)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(title)
	# Выбор дела: все папки content/cases/*/case.tres, обучение первым.
	var cases := UI.hbox(12)
	cases.alignment = BoxContainer.ALIGNMENT_CENTER
	var cgroup := ButtonGroup.new()
	for case_res in GameState.list_cases():
		var cb := UI.button(("🎓 " if case_res.is_tutorial else "") + case_res.title, func(): _pick_case(case_res), 260)
		cb.toggle_mode = true
		cb.button_group = cgroup
		cb.button_pressed = GameState.case_data != null and GameState.case_data.resource_path == case_res.resource_path
		cases.add_child(cb)
	v.add_child(cases)
	_case_label = UI.label("", 16, true)
	_case_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(_case_label)
	_pick_case(GameState.case_data)

	var modes := UI.hbox(12)
	modes.alignment = BoxContainer.ALIGNMENT_CENTER
	var group := ButtonGroup.new()
	for id in GameState.MODE_PRESETS:
		var m: ModeSettings = load(GameState.MODE_PRESETS[id])
		var b := UI.button(m.display_name, func(): _pick_mode(id), 280)
		b.toggle_mode = true
		b.button_group = group
		b.button_pressed = GameState.mode.id == id
		modes.add_child(b)
	v.add_child(modes)
	_mode_desc = UI.label("", 16, true)
	_mode_desc.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(_mode_desc)
	_pick_mode(GameState.mode.id)

	var row := UI.hbox(12)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_child(UI.button("Новое дело", func(): EventBus.screen_requested.emit(&"deck", {}), 220))
	var cont := UI.button("Продолжить", _continue, 220)
	cont.disabled = not GameState.has_save()
	row.add_child(cont)
	v.add_child(row)


func _pick_case(c: CaseData) -> void:
	GameState.select_case(c)
	_case_label.text = "Обучающее дело: подсказки проведут через все механики." if c.is_tutorial else ""


func _pick_mode(id: StringName) -> void:
	GameState.select_mode(id)
	_mode_desc.text = GameState.mode.description


func _continue() -> void:
	if GameState.load_game():
		EventBus.screen_requested.emit(&"map", {})
