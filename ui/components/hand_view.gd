class_name HandView
extends ScrollContainer
## Рука карт: горизонтальный ряд с прокруткой (на телефоне — свайпом).

signal card_pressed(card: CardData)
## Карту со стола (CardTable) бросили обратно в руку.
signal card_returned(card: CardData)

## Принимать карты, брошенные со стола (доска выводов).
var accept_returns := false
## Масштаб карт в руке (1 — обычный размер). Меньше — когда руке нужно
## уступить место (осмотр предмета: коврик с картами на полу).
var card_scale := 1.0:
	set(v):
		card_scale = v
		custom_minimum_size = Vector2(0, CardView.SIZE.y * v + 16)

var _row: HBoxContainer
var _views: Dictionary = {} # id -> CardView


func _init() -> void:
	horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	custom_minimum_size = Vector2(0, CardView.SIZE.y + 16)
	_row = UI.hbox(8)
	_row.mouse_filter = Control.MOUSE_FILTER_PASS
	add_child(_row)


## cards — что показать; footer_fn(card) -> String — подпись (заряды).
func show_cards(cards: Array, footer_fn: Callable = Callable()) -> void:
	UI.clear(_row)
	_views.clear()
	for c in cards:
		var cv := CardView.new().setup(c, footer_fn.call(c) if footer_fn.is_valid() else "")
		cv.pressed.connect(func(card): card_pressed.emit(card))
		# Карту со стола можно бросить прямо на карты руки.
		cv.set_drag_forwarding(Callable(), _can_drop_data, _drop_data)
		if is_equal_approx(card_scale, 1.0):
			_row.add_child(cv)
		else:
			var holder := Control.new()
			holder.custom_minimum_size = CardView.SIZE * card_scale
			holder.mouse_filter = Control.MOUSE_FILTER_PASS
			cv.scale = Vector2(card_scale, card_scale)
			holder.add_child(cv)
			_row.add_child(holder)
		_views[c.id] = cv


func get_view(card_id: StringName) -> CardView:
	return _views.get(card_id)


func set_disabled_fn(fn: Callable) -> void:
	for id in _views:
		_views[id].set_disabled(fn.call(_views[id].card))


func set_selected(card_id: StringName) -> void:
	for id in _views:
		_views[id].set_selected(id == card_id)


func _can_drop_data(_at: Vector2, data: Variant) -> bool:
	return accept_returns and data is Dictionary and data.has("from") \
		and is_instance_valid(data.from) and data.from.has_meta(&"table_spot")


func _drop_data(_at: Vector2, data: Variant) -> void:
	card_returned.emit(data.card)
