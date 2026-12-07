class_name HandView
extends ScrollContainer
## Рука карт: горизонтальный ряд с прокруткой (на телефоне — свайпом).

signal card_pressed(card: CardData)

var _row: HBoxContainer
var _views: Dictionary = {} # id -> CardView


func _init() -> void:
	horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	custom_minimum_size = Vector2(0, CardView.SIZE.y + 16)
	_row = UI.hbox(8)
	add_child(_row)


## cards — что показать; footer_fn(card) -> String — подпись (заряды).
func show_cards(cards: Array, footer_fn: Callable = Callable()) -> void:
	UI.clear(_row)
	_views.clear()
	for c in cards:
		var cv := CardView.new().setup(c, footer_fn.call(c) if footer_fn.is_valid() else "")
		cv.pressed.connect(func(card): card_pressed.emit(card))
		_row.add_child(cv)
		_views[c.id] = cv


func get_view(card_id: StringName) -> CardView:
	return _views.get(card_id)


func set_disabled_fn(fn: Callable) -> void:
	for id in _views:
		_views[id].set_disabled(fn.call(_views[id].card))


func set_selected(card_id: StringName) -> void:
	for id in _views:
		_views[id].set_selected(id == card_id)
