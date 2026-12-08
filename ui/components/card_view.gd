class_name CardView
extends PanelContainer
## Одна карта в интерфейсе. Главная точка для «накрутки графики» карт:
## замените _build() своей сценой/стилем — остальной код работает с
## сигналом pressed и методами setup/set_selected/set_disabled.
##
## Управление: клик/тап = pressed; также можно перетащить карту
## (drag & drop) на слот — на телефоне работает через эмуляцию мыши.

signal pressed(card: CardData)

const SIZE := Vector2(132, 180)
## Скрытые метки карты (CardData.tags) игроку не показываются — подсказкой
## служат **жирные слова** в текстах.

var card: CardData
var face_down := false
var selected := false
var disabled := false
var draggable := true
## Доп. строка внизу (заряды, «новая» и т.п.).
var footer := ""

var _style: StyleBoxFlat
var _title: Label
var _type: Label
var _footer: Label
var _desc: Label
var _art: TextureRect


func _init() -> void:
	custom_minimum_size = SIZE
	clip_contents = true
	mouse_filter = Control.MOUSE_FILTER_STOP
	_build()


func _build() -> void:
	_style = StyleBoxFlat.new()
	_style.set_corner_radius_all(8)
	_style.set_border_width_all(3)
	_style.set_content_margin_all(8)
	add_theme_stylebox_override("panel", _style)
	# Содержимое лежит в обычном Control, а не прямо в контейнере: так
	# текст карты никогда не увеличивает её размер (и не растягивает слот,
	# руку или окно), а лишнее просто обрезается.
	var body := Control.new()
	body.mouse_filter = Control.MOUSE_FILTER_IGNORE
	body.clip_contents = true
	add_child(body)
	var v := UI.vbox(4)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	body.add_child(v)
	_type = UI.label("", 12)
	_type.modulate = Color(1, 1, 1, 0.7)
	_art = TextureRect.new()
	_art.custom_minimum_size = Vector2(0, 56)
	_art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_title = UI.label("", 16, true)
	# Ограничиваем число строк: длинное название не должно растягивать
	# карту (а с ней слот и всё окно) в высоту.
	_title.max_lines_visible = 3
	_title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	# Короткое пояснение — только у действий, чтобы их не путали
	# («Обыскать» — внутрь, «Изучить следы» — поверхность).
	_desc = UI.label("", 11, true)
	_desc.max_lines_visible = 3
	_desc.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_desc.modulate = Color(1, 1, 1, 0.75)
	_desc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_footer = UI.label("", 12)
	for c in [_type, _art, _title, _desc, _footer]:
		c.mouse_filter = Control.MOUSE_FILTER_IGNORE
		v.add_child(c)


func setup(p_card: CardData, p_footer := "") -> CardView:
	card = p_card
	footer = p_footer
	_refresh()
	return self


func set_selected(v: bool) -> void:
	selected = v
	_refresh()


func set_disabled(v: bool) -> void:
	disabled = v
	_refresh()


func set_face_down(v: bool) -> void:
	face_down = v
	_refresh()


func _refresh() -> void:
	if card == null:
		return
	var col := card.placeholder_color if card.placeholder_color.a > 0 else UI.type_color(card.type)
	if face_down:
		_style.bg_color = Color(0.15, 0.13, 0.18)
		_style.border_color = Color(0.4, 0.35, 0.45)
		_type.text = ""
		_title.text = "?"
		_footer.text = ""
		_art.texture = null
		_desc.visible = false
		return
	_style.bg_color = col.darkened(0.35)
	_style.border_color = Color(1, 0.85, 0.3) if selected else col.lightened(0.2)
	# Карта может назвать свой тип сама (например, «Вопрос» на допросе).
	_type.text = str(card.get_meta(&"type_label", GameTypes.card_type_name(card.type)))
	_title.text = UI.plain(card.title)
	_desc.text = UI.plain(card.description) if card.type == GameTypes.CardType.ACTION else ""
	_desc.visible = _desc.text != ""
	_footer.text = footer
	_art.texture = card.art
	_art.visible = card.art != null
	modulate = Color(1, 1, 1, 0.4) if disabled else Color.WHITE
	tooltip_text = UI.plain(card.description)


func _gui_input(event: InputEvent) -> void:
	if disabled:
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and not event.pressed:
		# Срабатываем на отпускание, чтобы не мешать перетаскиванию.
		if get_global_rect().has_point(event.global_position):
			pressed.emit(card)
			accept_event()


func _get_drag_data(_at: Vector2) -> Variant:
	if disabled or not draggable or card == null or face_down:
		return null
	# Карта «в руке»: чуть наклонена и приподнята, а на месте остаётся
	# её бледный след — так видно, откуда её взяли.
	var preview := CardView.new().setup(card)
	preview.rotation_degrees = -4.0
	preview.scale = Vector2(1.06, 1.06)
	preview.position = -SIZE / 2.0
	var holder := Control.new()
	holder.add_child(preview)
	set_drag_preview(holder)
	modulate.a = 0.3
	return {"card": card, "from": self}


func _notification(what: int) -> void:
	if what == NOTIFICATION_DRAG_END and card != null:
		_refresh()
