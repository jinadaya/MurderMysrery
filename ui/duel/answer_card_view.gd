class_name AnswerCardView
extends PanelContainer
## Карта-ответ собеседника на столе допроса: бумажная карточка с вопросом
## сверху и ответом (жирные слова — ссылки-уточнения). На неё можно
## положить свою карту (улику), чтобы оспорить ответ.

signal pressed(answer: SuspectCardData)
signal card_dropped(answer: SuspectCardData, card: CardData)
signal keyword_clicked(answer_id: String)

const SIZE := Vector2(220, 150)

var answer: SuspectCardData
var _style: StyleBoxFlat
var _head: Label
var _text: RichTextLabel
var _contradicted := false


func _init() -> void:
	custom_minimum_size = SIZE
	clip_contents = true
	mouse_filter = Control.MOUSE_FILTER_STOP
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_style = StyleBoxFlat.new()
	_style.set_corner_radius_all(8)
	_style.set_border_width_all(3)
	_style.set_content_margin_all(8)
	_style.shadow_color = Color(0, 0, 0, 0.45)
	_style.shadow_size = 4
	_style.shadow_offset = Vector2(2, 3)
	add_theme_stylebox_override("panel", _style)
	var v := UI.vbox(2)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(v)
	_head = UI.label("", 12, true)
	_head.max_lines_visible = 2
	_head.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(_head)
	_text = UI.rich()
	_text.fit_content = false
	_text.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_text.add_theme_font_size_override("normal_font_size", 14)
	_text.add_theme_font_size_override("bold_font_size", 14)
	_text.add_theme_color_override("default_color", Color(0.15, 0.1, 0.08))
	_text.mouse_filter = Control.MOUSE_FILTER_PASS
	_text.meta_clicked.connect(func(m): keyword_clicked.emit(str(m)))
	v.add_child(_text)


## links — уточнения по жирным словам (слово -> id ответа-уточнения).
func setup(p_answer: SuspectCardData, links: Dictionary, contradicted: bool, selected: bool) -> AnswerCardView:
	answer = p_answer
	var q := answer.question if answer.question != "" else ("↳ " + answer.keyword if answer.keyword != "" else "Сам говорит")
	_head.text = q
	_head.add_theme_color_override("font_color", Color(0.4, 0.32, 0.25))
	_text.text = UI.markup_links(answer.text, links, true)
	_style.bg_color = Color(0.96, 0.9, 0.72) if selected else Color(0.9, 0.86, 0.76)
	_style.border_color = Color(0.75, 0.15, 0.1) if contradicted else (Color(1, 0.75, 0.2) if selected else Color(0.6, 0.52, 0.4))
	_contradicted = contradicted
	queue_redraw()
	tooltip_text = UI.plain(answer.text)
	return self


## Красный штамп «ЛОЖЬ» поверх раскрытой лжи.
func _draw() -> void:
	if not _contradicted:
		return
	var font := get_theme_default_font()
	draw_set_transform(Vector2(size.x - 92, size.y - 22), deg_to_rad(-12))
	draw_rect(Rect2(-6, -24, 84, 32), Color(0.75, 0.1, 0.08, 0.9), false, 3.0)
	draw_string(font, Vector2(0, 0), "ЛОЖЬ", HORIZONTAL_ALIGNMENT_LEFT, -1, 22, Color(0.75, 0.1, 0.08, 0.9))
	draw_set_transform(Vector2.ZERO)


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and not event.pressed:
		pressed.emit(answer)
		accept_event()


func _can_drop_data(_at: Vector2, data: Variant) -> bool:
	return data is Dictionary and data.has("card") and data.card is CardData


func _drop_data(_at: Vector2, data: Variant) -> void:
	card_dropped.emit(answer, data.card)
