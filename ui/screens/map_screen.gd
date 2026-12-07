extends Control
## Карта местности (уровень 1): локации, журнал, обвинение.
## Разговоры с персонажами начинаются только в диорамах (клик по спрайту).
## Позиции локаций — LocationData.map_position (0..1 от размера карты).

var _map: Control
var _journal: RichTextLabel
var _hand: HandView
var _accuse_box: Control
var _notebook: RichTextLabel
var _watson_text: RichTextLabel
var _watson_btn: Button
var _taro_btn: Button


func enter(_params: Dictionary) -> void:
	var rt := GameState.runtime
	# Проигрыш (или тупик, найденный только что) — сразу на экран итога.
	if rt.is_case_lost() or rt.check_dead_end():
		_go_game_over.call_deferred()
		return
	var root := UI.margin(16)
	add_child(UI.full_rect(root))
	var cols := UI.hbox(16)
	root.add_child(cols)

	# --- Карта ---
	var left := UI.vbox()
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left.size_flags_stretch_ratio = 2.0
	cols.add_child(left)
	var top := UI.hbox()
	top.add_child(UI.label("Карта местности — «%s»" % rt.case_data.title, 24))
	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(sp)
	top.add_child(UI.button("Сохранить", func(): GameState.save_game(), 140))
	top.add_child(UI.button("Меню", func(): EventBus.screen_requested.emit(&"menu", {}), 100))
	left.add_child(top)
	_map = Panel.new()
	_map.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_map.clip_contents = true
	left.add_child(_map)
	if rt.case_data.map_texture:
		var tr := TextureRect.new()
		tr.texture = rt.case_data.map_texture
		tr.stretch_mode = TextureRect.STRETCH_SCALE
		_map.add_child(UI.full_rect(tr))
	else:
		var paper := ColorRect.new()
		paper.color = Color(0.78, 0.7, 0.55)
		_map.add_child(UI.full_rect(paper))
	_map.resized.connect(_layout_markers)

	var bottom := UI.hbox()
	var accuse_btn := UI.button("⚖ Закрыть дело…", _toggle_accuse, 220)
	bottom.add_child(accuse_btn)
	if not rt.case_data.deductions.is_empty():
		bottom.add_child(UI.button("🧵 Доска выводов", func(): EventBus.screen_requested.emit(&"board", {}), 200))
	if rt.mode.watson_hints != 0:
		_watson_btn = UI.button("", _ask_watson, 220)
		bottom.add_child(_watson_btn)
		_refresh_watson_button()
	if rt.has_taro_hints():
		_taro_btn = UI.button("🂠 Карта Таро", _draw_taro, 200)
		_taro_btn.tooltip_text = "Таро подскажет загадкой. Но каждая вытянутая карта — очко в его пользу."
		bottom.add_child(_taro_btn)
		_refresh_taro_button()
	_accuse_box = UI.hbox()
	_accuse_box.visible = false
	bottom.add_child(_accuse_box)
	left.add_child(bottom)
	for s in rt.case_data.suspects:
		if rt.state.get_suspect(s.id).met:
			_accuse_box.add_child(UI.button(s.display_name, func(): _accuse(s), 160))
	if _accuse_box.get_child_count() == 0:
		_accuse_box.add_child(UI.label("Обвинить можно тех, с кем вы говорили.", 14))
	_accuse_box.add_child(UI.button("Без обвиняемого — к судье", _judge, 280))
	if rt.accusation_attempts_left() <= 0:
		accuse_btn.disabled = true

	# --- Журнал и карты ---
	var right := UI.vbox()
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right.custom_minimum_size.x = 380
	cols.add_child(right)
	_watson_text = UI.rich()
	_watson_text.visible = false
	var wp := UI.panel(Color(0.12, 0.16, 0.2, 0.95))
	wp.add_child(_watson_text)
	wp.visible = false
	_watson_text.set_meta("panel", wp)
	right.add_child(wp)
	if not rt.case_data.questions.is_empty():
		right.add_child(UI.label("📓 Блокнот", 20))
		_notebook = UI.rich()
		_notebook.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		right.add_child(_notebook)
		_refresh_notebook()
	right.add_child(UI.label("Журнал", 20))
	var js := ScrollContainer.new()
	js.size_flags_vertical = Control.SIZE_EXPAND_FILL
	js.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_journal = UI.rich()
	_journal.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	js.add_child(_journal)
	right.add_child(js)
	right.add_child(UI.label("Ваши карты", 20))
	_hand = HandView.new()
	right.add_child(_hand)

	var lines: PackedStringArray = []
	if rt.state.case_outcome != "":
		lines.append("[b]Дело завершено: %s[/b]" % ("раскрыто" if rt.state.case_outcome == "won" else "закрыто"))
	lines.append(UI.markup(rt.case_data.get_briefing(rt.mode)))
	for j in rt.state.journal:
		lines.append("• " + UI.markup(j))
	_journal.text = "\n\n".join(lines)
	_hand.show_cards(rt.get_hand())
	_build_markers()


func _build_markers() -> void:
	var rt := GameState.runtime
	for loc in rt.case_data.locations:
		if not rt.is_location_available(loc.id):
			continue
		var box := UI.vbox(4)
		box.set_meta("location", loc)
		var b := UI.button("📍 " + loc.title, func(): EventBus.screen_requested.emit(&"diorama", {"location": loc}))
		box.add_child(b)
		_map.add_child(box)
	_layout_markers.call_deferred()


func _layout_markers() -> void:
	for box in _map.get_children():
		if box.has_meta("location"):
			var loc: LocationData = box.get_meta("location")
			box.position = loc.map_position * _map.size - box.size / 2.0


## Открытые вопросы — сверху, решённые — зачёркнуты, с ответом.
func _refresh_notebook() -> void:
	var rt := GameState.runtime
	var lines: PackedStringArray = []
	for q in rt.get_notebook():
		if rt.question_status(q) == CaseRuntime.QuestionStatus.ANSWERED:
			var line := "✔ [s]%s[/s]" % UI.plain(q.text)
			if q.answer != "":
				line += "\n    [i]%s[/i]" % UI.markup(q.answer)
			lines.append("[color=#9a9a9a]%s[/color]" % line)
		else:
			lines.append("❓ " + UI.markup(q.text))
	_notebook.text = "\n".join(lines) if not lines.is_empty() else "[i]Пока вопросов нет.[/i]"


func _ask_watson() -> void:
	var text := GameState.runtime.ask_watson()
	_watson_text.text = "[b]Ватсон:[/b] " + UI.markup(text)
	_watson_text.visible = true
	_watson_text.get_meta("panel").visible = true
	_refresh_watson_button()


func _draw_taro() -> void:
	var rt := GameState.runtime
	var h := rt.draw_taro_hint()
	if h == null:
		_watson_text.text = "[color=#c8b4ff][b]Таро:[/b][/color] [i]Колода молчит. «Не всё сразу, детектив».[/i]"
	else:
		var head := "[color=#c8b4ff][b]Таро выкладывает карту%s:[/b][/color] " % ((" «%s»" % h.arcana) if h.arcana != "" else "")
		_watson_text.text = head + UI.markup(rt.taro_hint_text(h))
		_journal.text += "\n\n• " + UI.markup("Таро: " + rt.taro_hint_text(h))
	_watson_text.visible = true
	_watson_text.get_meta("panel").visible = true
	_refresh_taro_button()


func _refresh_taro_button() -> void:
	var n := GameState.runtime.available_taro_hints().size()
	_taro_btn.text = "🂠 Карта Таро" + (" (%d)" % n if n > 0 else "")
	_taro_btn.disabled = n == 0


func _refresh_watson_button() -> void:
	var left := GameState.runtime.watson_left()
	_watson_btn.text = "🔎 Спросить Ватсона" + ("" if left < 0 else " (%d)" % left)
	_watson_btn.disabled = left == 0


func _go_game_over() -> void:
	EventBus.screen_requested.emit(&"game_over", {})


func _toggle_accuse() -> void:
	_accuse_box.visible = not _accuse_box.visible


func _accuse(s: SuspectData) -> void:
	EventBus.screen_requested.emit(&"accusation", {"suspect": s})


func _judge() -> void:
	EventBus.screen_requested.emit(&"accusation", {"judge": true})
