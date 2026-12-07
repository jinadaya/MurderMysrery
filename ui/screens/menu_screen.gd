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
	# Главы кампании: закрытые дела видны, но выбрать их нельзя.
	if GameState.case_data != null and not GameState.is_case_unlocked(GameState.case_data):
		GameState.select_case(null)
	for case_res in GameState.list_cases():
		var unlocked := GameState.is_case_unlocked(case_res)
		if GameState.case_data == null and unlocked:
			GameState.select_case(case_res)
		var chapter := GameState.campaign.chapter_title(case_res.id) if GameState.campaign != null else ""
		var text := ("🎓 " if case_res.is_tutorial else "") + ("" if unlocked else "🔒 ") \
			+ (chapter + ". " if chapter != "" else "") + case_res.title
		var cb := UI.button(text, func(): _pick_case(case_res), 260)
		cb.toggle_mode = true
		cb.button_group = cgroup
		cb.disabled = not unlocked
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
	var new_btn := UI.button("Новое дело", func(): EventBus.screen_requested.emit(&"deck", {}), 220)
	new_btn.disabled = GameState.case_data == null
	row.add_child(new_btn)
	var cont := UI.button("Продолжить", _continue, 220)
	cont.disabled = not GameState.has_save()
	row.add_child(cont)
	v.add_child(row)

	# Сквозной сюжет: счёт партии с Таро, письма, доска Таро.
	var camp := GameState.campaign
	if camp != null:
		var trow := UI.hbox(12)
		trow.alignment = BoxContainer.ALIGNMENT_CENTER
		var score := UI.label("%s — счёт: вы %d : %d %s" % [camp.data.title, camp.score_player(), camp.score_taro(), camp.data.antagonist], 16)
		score.modulate = Color("#c8b4ff")
		trow.add_child(score)
		var letters := camp.pending_letters().size()
		trow.add_child(UI.button("🂠 Доска %s" % camp.data.antagonist + (" · ✉ %d" % letters if letters > 0 else ""),
			func(): EventBus.screen_requested.emit(&"taro", {}), 260))
		v.add_child(trow)


func _pick_case(c: CaseData) -> void:
	GameState.select_case(c)
	_case_label.text = "Обучающее дело: подсказки проведут через все механики." if c != null and c.is_tutorial else ""


func _pick_mode(id: StringName) -> void:
	GameState.select_mode(id)
	_mode_desc.text = GameState.mode.description


func _continue() -> void:
	if GameState.load_game():
		EventBus.screen_requested.emit(&"map", {})
