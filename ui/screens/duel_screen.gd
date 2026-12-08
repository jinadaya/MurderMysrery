extends Control
## Допрос как карточная дуэль. Отдельная 3D-сцена (ui/duel/duel_stage.tscn
## или LocationData.table_scene): стол, за ним собеседник — 2D-спрайт.
##
## У вас в руке карты-вопросы и улики, у него — закрытая рука ответов.
##   • Карта-вопрос на стол — он отвечает: карта ответа ложится на стол
##     лицом вверх. **Жирные слова** в ответе — уточнения: нажмите на слово.
##   • Улика поверх его ответа — оспорить: ложь, накрытая верной картой,
##     даёт Противоречие (штамп «ЛОЖЬ»), промах растит напряжение.
##   • История разговора — по кнопке «📜 История».
##
## Правила — в InterrogationSession, экран только показывает и передаёт
## ходы. Публичные методы для тестов те же, что у старого стола:
## ask(sc), select_answer(sc), _on_card(card), chat_text(), interrogation.
##
## params: {"suspect": SuspectData, "location": LocationData}

const DEFAULT_STAGE := "res://ui/duel/duel_stage.tscn"
const POST_SHADER := "res://diorama/shaders/pixel_post.gdshader"
const QUESTION_COLOR := Color("#7a5a2a")

var suspect: SuspectData
var from_location: LocationData
var interrogation: InterrogationSession
var stage: DuelStage

## Ответ, выбранный на столе (чтобы оспорить его тапом по улике).
var selected_answer: SuspectCardData
## Улика, выбранная в руке (чтобы затем тапнуть по ответу).
var selected_card: CardData

var _name: Label
var _meter: Label
var _closed_row: HBoxContainer
var _closed_label: Label
var _bubble: PanelContainer
var _bubble_text: RichTextLabel
var _answers_row: HBoxContainer
var _answers_scroll: ScrollContainer
var _status: Label
var _hand: HandView
var _history: PanelContainer
var _chat: RichTextLabel
var _lines: PackedStringArray = []
## id ответа -> CardData карты-вопроса (карты-вопросы живут только на экране).
var _question_cards := {}


func enter(params: Dictionary) -> void:
	suspect = params.suspect
	from_location = params.get("location")
	_build_stage()
	_build_ui()
	interrogation = GameState.runtime.start_interrogation(suspect)
	_speak(interrogation.begin())
	for sc in interrogation.answers():
		if sc.is_opening():
			_speak(sc.text)
	_refresh()


# ------------------------------------------------------------------ 3D

func _build_stage() -> void:
	var box := SubViewportContainer.new()
	box.stretch = true
	box.stretch_shrink = 3
	box.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var mat := ShaderMaterial.new()
	mat.shader = load(POST_SHADER)
	mat.set_shader_parameter(&"color_levels", 10.0)
	mat.set_shader_parameter(&"dither_strength", 0.3)
	mat.set_shader_parameter(&"saturation", 1.05)
	box.material = mat
	add_child(UI.full_rect(box))
	var vp := SubViewport.new()
	vp.own_world_3d = true
	vp.msaa_3d = Viewport.MSAA_DISABLED
	vp.handle_input_locally = false
	box.add_child(vp)
	var scene: PackedScene = null
	if from_location != null and from_location.table_scene != null:
		scene = from_location.table_scene
	stage = (scene if scene else load(DEFAULT_STAGE)).instantiate()
	vp.add_child(stage)
	stage.set_suspect(suspect)


# ------------------------------------------------------------------ вёрстка

func _build_ui() -> void:
	var root := Control.new()
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(UI.full_rect(root))

	# Верх слева: кто, напряжение, кнопки.
	var top := UI.vbox(6)
	top.position = Vector2(20, 16)
	root.add_child(top)
	_name = UI.label(suspect.display_name, 26)
	top.add_child(_name)
	_meter = UI.label("", 16, true)
	_meter.custom_minimum_size.x = 300
	top.add_child(_meter)
	var btns := UI.hbox()
	btns.add_child(UI.button("📜 История", _toggle_history, 150))
	btns.add_child(UI.button("Закончить разговор", _leave, 220))
	top.add_child(btns)

	# Верх справа: его закрытая рука.
	var hand_box := UI.vbox(4)
	hand_box.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	hand_box.position = Vector2(-20, 16)
	hand_box.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	root.add_child(hand_box)
	_closed_label = UI.label("", 14)
	_closed_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	hand_box.add_child(_closed_label)
	_closed_row = UI.hbox(-18)
	_closed_row.alignment = BoxContainer.ALIGNMENT_END
	hand_box.add_child(_closed_row)

	# Реплика собеседника — «облачко» рядом с ним.
	_bubble = UI.panel(Color(0.97, 0.94, 0.85, 0.97), 14)
	_bubble.position = Vector2(700, 120)
	_bubble.custom_minimum_size = Vector2(520, 0)
	root.add_child(_bubble)
	_bubble_text = UI.rich()
	_bubble_text.custom_minimum_size = Vector2(496, 0)
	_bubble_text.add_theme_color_override("default_color", Color(0.12, 0.08, 0.06))
	_bubble_text.add_theme_font_size_override("normal_font_size", 18)
	_bubble_text.add_theme_font_size_override("bold_font_size", 18)
	_bubble_text.meta_clicked.connect(_on_meta)
	_bubble.add_child(_bubble_text)

	# Стол: ответы, которые он выложил. Сюда же кладут карты-вопросы.
	_answers_scroll = ScrollContainer.new()
	_answers_scroll.position = Vector2(20, 300)
	_answers_scroll.size = Vector2(1240, AnswerCardView.SIZE.y + 20)
	_answers_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_answers_scroll.set_drag_forwarding(Callable(), _can_drop_on_table, _drop_on_table)
	root.add_child(_answers_scroll)
	_answers_row = UI.hbox(12)
	_answers_row.mouse_filter = Control.MOUSE_FILTER_PASS
	_answers_scroll.add_child(_answers_row)

	_status = UI.label("", 15, true)
	_status.position = Vector2(20, 478)
	_status.size = Vector2(1240, 30)
	_status.add_theme_color_override("font_outline_color", Color.BLACK)
	_status.add_theme_constant_override("outline_size", 6)
	root.add_child(_status)

	_hand = HandView.new()
	_hand.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	_hand.offset_top = -(CardView.SIZE.y + 24)
	_hand.offset_left = 20
	_hand.offset_right = -20
	_hand.offset_bottom = -8
	_hand.card_pressed.connect(_on_card)
	root.add_child(_hand)

	# История — по кнопке.
	_history = UI.panel(Color(0.06, 0.05, 0.08, 0.95), 8)
	_history.set_anchors_and_offsets_preset(Control.PRESET_RIGHT_WIDE)
	_history.offset_left = -440
	_history.offset_right = -16
	_history.offset_top = 16
	_history.offset_bottom = -(CardView.SIZE.y + 36)
	_history.visible = false
	root.add_child(_history)
	var hv := UI.vbox(6)
	_history.add_child(hv)
	var hh := UI.hbox()
	var ht := UI.label("История разговора", 18)
	ht.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hh.add_child(ht)
	hh.add_child(UI.button("✕", _toggle_history, 48))
	hv.add_child(hh)
	_chat = UI.rich()
	_chat.fit_content = false
	_chat.scroll_active = true
	_chat.scroll_following = true
	_chat.size_flags_vertical = Control.SIZE_EXPAND_FILL
	hv.add_child(_chat)


func _toggle_history() -> void:
	_history.visible = not _history.visible


# ------------------------------------------------------------------ история

func _speak(text: String) -> void:
	if text == "":
		return
	var t := text.trim_prefix("«").trim_suffix("»")
	_add("[color=#f0d9a0][b]%s:[/b][/color] «%s»" % [suspect.display_name, UI.markup(t)])
	_show_bubble(t)


func _you(text: String) -> void:
	_add("[color=#9fc7f0][b]Вы:[/b][/color] " + text)


func _narrate(text: String) -> void:
	_add("[color=#9a9a9a][i]%s[/i][/color]" % text)
	_status.text = text


func _add(line: String) -> void:
	_lines.append(line)
	_chat.text = "\n\n".join(_lines)


## Весь текст переписки (для тестов).
func chat_text() -> String:
	return _chat.get_parsed_text()


## Облачко: последняя реплика; жирные слова, у которых есть уточнение, — ссылки.
var _bubble_answer: SuspectCardData

func _show_bubble(text: String, answer: SuspectCardData = null) -> void:
	_bubble_answer = answer
	var links := _links_for(answer) if answer != null else {}
	_bubble_text.text = "[b]%s:[/b] «%s»" % [suspect.display_name, UI.markup_links(text, links, true)]


func _links_for(sc: SuspectCardData) -> Dictionary:
	var links := {}
	for f in interrogation.follow_ups(sc):
		links[f.keyword.to_lower()] = String(f.id)
	return links


func _gained(cards: Array) -> void:
	for c in cards:
		_narrate("Получена карта: %s «%s»." % [GameTypes.card_type_name(c.type).to_lower(), UI.plain(c.title).trim_prefix("«").trim_suffix("»")])


# ------------------------------------------------------------------ стол

func _refresh() -> void:
	var s := interrogation
	_meter.text = "Напряжение: %s%s" % ["●".repeat(s.tension()) + "○".repeat(max(0, s.max_tension() - s.tension())),
		"\nМолчит — нужна новая улика" if s.is_silent() else ""]

	# Закрытая рука собеседника: рубашки.
	UI.clear(_closed_row)
	var closed := s.closed_topics().size()
	_closed_label.text = "Закрытых ответов: %d" % closed if closed > 0 else "Все темы открыты"
	for i in min(closed, 8):
		var back := CardView.new()
		back.custom_minimum_size = Vector2(56, 78)
		back.size = Vector2(56, 78)
		back.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var dummy := CardData.new()
		back.setup(dummy)
		back.set_face_down(true)
		_closed_row.add_child(back)

	# Ответы на столе.
	var known := {}
	for v in _answers_row.get_children():
		if v is AnswerCardView:
			known[v.answer.id] = true
	UI.clear(_answers_row)
	var answers := s.answers()
	if answers.is_empty():
		var hint := UI.label("Положите на стол карту-вопрос из руки.", 16)
		hint.add_theme_color_override("font_outline_color", Color.BLACK)
		hint.add_theme_constant_override("outline_size", 6)
		_answers_row.add_child(hint)
	for sc in answers:
		var v := AnswerCardView.new().setup(sc, _links_for(sc), s.is_contradicted(sc), sc == selected_answer)
		v.pressed.connect(select_answer)
		v.card_dropped.connect(_on_dropped_on_answer)
		v.keyword_clicked.connect(_on_meta)
		_answers_row.add_child(v)
		if not known.has(sc.id):
			# Новая карта ответа: «ложится» на стол.
			v.modulate.a = 0.0
			v.scale = Vector2(0.7, 0.7)
			v.pivot_offset = AnswerCardView.SIZE / 2.0
			var tw := v.create_tween().set_parallel()
			tw.tween_property(v, "modulate:a", 1.0, 0.2)
			tw.tween_property(v, "scale", Vector2.ONE, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
			_scroll_to.call_deferred(v)

	# Рука: карты-вопросы и улики.
	var hand: Array = []
	if not s.is_silent():
		for q in s.questions():
			hand.append(_question_card(q))
	hand.append_array(s.challenge_cards())
	_hand.show_cards(hand)
	var sel := selected_answer
	_hand.set_disabled_fn(func(c):
		if c.has_meta(&"question_id"):
			return s.is_silent()
		return s.is_silent() or (sel != null and s.was_tried(sel, c)))
	if selected_card != null:
		_hand.set_selected(selected_card.id)

	if s.is_silent():
		_status.text = "Собеседник молчит. Найдите новую улику — и он заговорит."
	elif selected_answer != null:
		_status.text = "Чем оспорить этот ответ? Положите на него улику или выберите её в руке."
	elif selected_card != null:
		_status.text = "Положите «%s» на его ответ на столе." % UI.plain(selected_card.title)


## Карта-вопрос для руки (живёт только на этом экране).
func _question_card(sc: SuspectCardData) -> CardData:
	if not _question_cards.has(sc.id):
		var c := CardData.new()
		c.id = StringName("q_" + String(sc.id))
		c.title = sc.question
		c.type = GameTypes.CardType.KNOWLEDGE
		c.placeholder_color = QUESTION_COLOR
		c.set_meta(&"type_label", "Вопрос")
		c.set_meta(&"question_id", sc.id)
		_question_cards[sc.id] = c
	return _question_cards[sc.id]


func _can_drop_on_table(_at: Vector2, data: Variant) -> bool:
	return data is Dictionary and data.has("card") and data.card is CardData and data.card.has_meta(&"question_id")


func _drop_on_table(_at: Vector2, data: Variant) -> void:
	_on_card(data.card)


func _on_dropped_on_answer(answer: SuspectCardData, card: CardData) -> void:
	if card.has_meta(&"question_id"):
		_on_card(card)
		return
	selected_answer = answer
	_challenge(card)


# ------------------------------------------------------------------ ходы

## Карта из руки: вопрос — задать; улика — оспорить выбранный ответ.
func _on_card(card: CardData) -> void:
	if card.has_meta(&"question_id"):
		ask(suspect.find_card(card.get_meta(&"question_id")))
		return
	if selected_answer != null:
		_challenge(card)
	else:
		selected_card = null if selected_card == card else card
		_refresh()


func _on_meta(meta) -> void:
	var sc := suspect.find_card(StringName(str(meta)))
	if sc != null:
		ask(sc)


## Задать вопрос или уточнение.
func ask(sc: SuspectCardData) -> void:
	if sc == null:
		return
	_you(sc.question if sc.question != "" else "«%s?»" % sc.keyword.capitalize())
	var r := interrogation.ask(sc)
	if r.line != "":
		_add("[color=#f0d9a0][b]%s:[/b][/color] «%s»" % [suspect.display_name, UI.markup(r.line.trim_prefix("«").trim_suffix("»"))])
		_show_bubble(r.line.trim_prefix("«").trim_suffix("»"), sc)
	stage.lean()
	_status.text = ""
	_gained(r.gained)
	_refresh()


func select_answer(sc: SuspectCardData) -> void:
	if interrogation.is_contradicted(sc):
		_show_bubble(sc.text, sc)
		_narrate("Эта ложь уже раскрыта.")
		return
	if selected_card != null:
		selected_answer = sc
		var c := selected_card
		selected_card = null
		_challenge(c)
		return
	selected_answer = null if selected_answer == sc else sc
	if selected_answer != null:
		_show_bubble(sc.text, sc)
	_refresh()


func _challenge(card: CardData) -> void:
	var sc := selected_answer
	if sc == null:
		_narrate("Сначала выберите ответ на столе.")
		return
	_you("кладёте «%s» на слова «%s»." % [UI.plain(card.title).trim_prefix("«").trim_suffix("»"), _short(UI.plain(sc.text))])
	var res := interrogation.challenge(sc, card)
	match res.kind:
		InterrogationSession.Kind.CONTRADICTION:
			_speak(res.line)
			stage.flinch()
			_narrate("Улика противоречит его словам — получено Противоречие.")
			for f in res.revealed:
				_speak(f.text)
		InterrogationSession.Kind.FOLLOW_UP:
			_speak(res.line)
		InterrogationSession.Kind.MISS:
			_speak(res.line)
			if res.became_silent:
				stage.flinch()
			_narrate("Собеседник замолчал. Найдите новую улику." if res.became_silent else "Это его не смутило. Напряжение растёт.")
		_:
			_speak(res.line)
	_gained(res.gained)
	selected_answer = null
	selected_card = null
	_refresh()


static func _short(t: String) -> String:
	return t if t.length() <= 50 else t.substr(0, 47) + "…"


func _leave() -> void:
	if GameState.runtime.is_case_lost():
		EventBus.screen_requested.emit(&"game_over", {})
	elif from_location != null:
		EventBus.screen_requested.emit(&"diorama", {"location": from_location})
	else:
		EventBus.screen_requested.emit(&"map", {})


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"back"):
		if _history.visible:
			_history.visible = false
		else:
			_leave()
		get_viewport().set_input_as_handled()


func _scroll_to(v) -> void:
	if is_instance_valid(v) and v.is_inside_tree() and _answers_scroll.is_ancestor_of(v):
		_answers_scroll.ensure_control_visible(v)
