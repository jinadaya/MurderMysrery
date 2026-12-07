class_name SlotView
extends PanelContainer
## Слот объекта. Тап по слоту — выбрать его: снизу откроется колода карт
## нужного типа (действия, предметы, знания). Карту можно и перетащить.

signal selected(slot: SlotView)
signal card_dropped(slot: SlotView, card: CardData)

var definition: SlotDefinition
var index := 0
var card: CardData
var is_selected := false

var _label: Label
var _holder: Control
var _style: StyleBoxFlat


func _init() -> void:
	custom_minimum_size = CardView.SIZE + Vector2(16, 40)
	_style = StyleBoxFlat.new()
	_style.bg_color = Color(0, 0, 0, 0.35)
	_style.set_border_width_all(3)
	_style.set_corner_radius_all(10)
	_style.set_content_margin_all(8)
	add_theme_stylebox_override("panel", _style)
	var v := UI.vbox(4)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(v)
	_label = UI.label("", 14)
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(_label)
	_holder = CenterContainer.new()
	_holder.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(_holder)
	_update_style()


func setup(def: SlotDefinition, i: int) -> SlotView:
	definition = def
	index = i
	_label.text = def.get_label()
	return self


func set_card(c: CardData) -> void:
	card = c
	UI.clear(_holder)
	if c != null:
		var cv := CardView.new().setup(c)
		cv.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cv.draggable = false
		_holder.add_child(cv)
	else:
		var hint := UI.label("нажмите,\nчтобы выбрать", 13)
		hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		hint.modulate.a = 0.5
		hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_holder.add_child(hint)


func set_selected(v: bool) -> void:
	is_selected = v
	_update_style()


func _update_style() -> void:
	_style.border_color = Color(1, 0.85, 0.3) if is_selected else Color(1, 1, 1, 0.3)
	_style.bg_color = Color(0.25, 0.2, 0.05, 0.5) if is_selected else Color(0, 0, 0, 0.35)


func accepts(c: CardData) -> bool:
	return definition != null and definition.accepts(c)


func _can_drop_data(_at: Vector2, data: Variant) -> bool:
	return data is Dictionary and data.has("card") and accepts(data.card)


func _drop_data(_at: Vector2, data: Variant) -> void:
	card_dropped.emit(self, data.card)


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		selected.emit(self)
		accept_event()
