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
## Показывать теги на лицевой стороне. По умолчанию выключено: теги видны
## во всплывающей подсказке, а на карте не отвлекают.
static var show_tags := false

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
var _tags: Label
var _footer: Label
var _art: TextureRect


func _init() -> void:
	custom_minimum_size = SIZE
	mouse_filter = Control.MOUSE_FILTER_STOP
	_build()


func _build() -> void:
	_style = StyleBoxFlat.new()
	_style.set_corner_radius_all(8)
	_style.set_border_width_all(3)
	_style.set_content_margin_all(8)
	add_theme_stylebox_override("panel", _style)
	var v := UI.vbox(4)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(v)
	_type = UI.label("", 12)
	_type.modulate = Color(1, 1, 1, 0.7)
	_art = TextureRect.new()
	_art.custom_minimum_size = Vector2(0, 56)
	_art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_title = UI.label("", 16, true)
	_title.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_tags = UI.label("", 11, true)
	_tags.modulate = Color(1, 1, 1, 0.65)
	_footer = UI.label("", 12)
	for c in [_type, _art, _title, _tags, _footer]:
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
		_tags.text = ""
		_footer.text = ""
		_art.texture = null
		return
	_style.bg_color = col.darkened(0.35)
	_style.border_color = Color(1, 0.85, 0.3) if selected else col.lightened(0.2)
	_type.text = GameTypes.card_type_name(card.type)
	_title.text = card.title
	var tags: PackedStringArray = []
	for t in card.tags:
		tags.append("#" + String(t))
	_tags.text = " ".join(tags)
	_tags.visible = show_tags
	_footer.text = footer
	_art.texture = card.art
	_art.visible = card.art != null
	modulate = Color(1, 1, 1, 0.4) if disabled else Color.WHITE
	tooltip_text = card.description + ("\nТемы: " + ", ".join(Array(card.tags).map(func(t): return String(t))) if not card.tags.is_empty() else "")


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
	var preview := CardView.new().setup(card)
	preview.modulate.a = 0.8
	var holder := Control.new()
	holder.add_child(preview)
	preview.position = -SIZE / 2.0
	set_drag_preview(holder)
	return {"card": card, "from": self}
