class_name SlotView
extends PanelContainer
## Слот объекта: принимает карту (тапом из руки или перетаскиванием).
## Тап по заполненному слоту — убрать карту.

signal card_dropped(slot: SlotView, card: CardData)
signal clear_requested(slot: SlotView)

var definition: SlotDefinition
var index := 0
var card: CardData

var _label: Label
var _holder: Control
var _style: StyleBoxFlat


func _init() -> void:
	custom_minimum_size = CardView.SIZE + Vector2(16, 40)
	_style = StyleBoxFlat.new()
	_style.bg_color = Color(0, 0, 0, 0.35)
	_style.border_color = Color(1, 1, 1, 0.35)
	_style.set_border_width_all(2)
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


func accepts(c: CardData) -> bool:
	return definition != null and definition.accepts(c)


func highlight(on: bool) -> void:
	_style.border_color = Color(1, 0.85, 0.3) if on else Color(1, 1, 1, 0.35)


func _can_drop_data(_at: Vector2, data: Variant) -> bool:
	return data is Dictionary and data.has("card") and accepts(data.card)


func _drop_data(_at: Vector2, data: Variant) -> void:
	card_dropped.emit(self, data.card)


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed and card != null:
		clear_requested.emit(self)
		accept_event()
