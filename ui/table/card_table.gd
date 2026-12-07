class_name CardTable
extends Control
## Стол с картами «как настоящими»: карты лежат на фиксированных местах
## (узлы CardSpot в сцене стола), их можно брать, переносить, класть
## поверх других карт и уносить обратно в руку.
##
## Стол — только «физика» карт. Он не знает правил: когда игрок кладёт
## карту, стол шлёт сигнал, а экран решает, что это значит, и вызывает
## place() / remove() / move_back(). Поэтому один и тот же стол годится и
## для доски выводов, и для будущих экранов (стол допроса, раскладка финала).
##
## Как использовать:
##   var t: CardTable = load("res://ui/table/default_board.tscn").instantiate()
##   t.card_dropped.connect(_on_drop)      # карта брошена на место
##   t.place(card, "spot_1")               # положить карту
##
## Управление: перетаскивание мышью или пальцем. Для телефона есть и тап:
## выбрать карту (в руке или верхнюю в стопке) — тап по месту или карте.

## Карту положили на место. top — верхняя карта места ДО броска (null —
## место было пустым); from_spot — откуда взяли ("" — из руки).
signal card_dropped(card: CardData, spot: CardSpot, top: CardData, from_spot: String)
## Игрок нажал на верхнюю карту стопки (без перетаскивания).
signal card_pressed(card: CardData, spot: CardSpot)
## Игрок нажал на место (пустое или нет), не неся карту.
signal spot_pressed(spot: CardSpot)

## Насколько близко к месту нужно бросить карту, чтобы она туда «прилипла»
## (в долях от размера карты).
@export var snap_radius := 0.75
## Длительность «прилипания» карты к месту.
@export var snap_time := 0.12

## имя места -> Array[CardData]
var _stacks := {}
## CardData.id -> CardView на столе
var _views := {}
var _spots: Array[CardSpot] = []
var _cards_layer: Control


func _ready() -> void:
	_collect_spots(self)
	_cards_layer = Control.new()
	_cards_layer.name = "Cards"
	_cards_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(UI.full_rect(_cards_layer))
	for s in _spots:
		if not _stacks.has(String(s.name)):
			_stacks[String(s.name)] = []
		s.gui_input.connect(_on_spot_input.bind(s))
		s.set_drag_forwarding(Callable(), _can_drop_on_spot.bind(s), _drop_on_spot.bind(s))
	resized.connect(_relayout)


func _collect_spots(n: Node) -> void:
	for c in n.get_children():
		if c is CardSpot:
			_spots.append(c)
		_collect_spots(c)


func get_spots() -> Array[CardSpot]:
	return _spots


func get_spot(spot_name: String) -> CardSpot:
	for s in _spots:
		if String(s.name) == spot_name:
			return s
	return null


func stack_at(spot_name: String) -> Array:
	return _stacks.get(spot_name, [])


func top_card(spot_name: String) -> CardData:
	var st: Array = stack_at(spot_name)
	return st.back() if not st.is_empty() else null


## Где лежит карта ("" — не на столе).
func spot_of(card: CardData) -> String:
	for k in _stacks:
		for c in _stacks[k]:
			if c.id == card.id:
				return k
	return ""


func has_card(card: CardData) -> bool:
	return spot_of(card) != ""


func is_full(spot_name: String) -> bool:
	var s := get_spot(spot_name)
	return s != null and stack_at(spot_name).size() >= s.max_stack


## Положить карту на место (поверх стопки). Если карта уже лежит в другом
## месте, она переезжает. animate — плавно «долететь» до места.
func place(card: CardData, spot_name: String, animate := true) -> bool:
	if card == null or get_spot(spot_name) == null or is_full(spot_name):
		return false
	var from := spot_of(card)
	if from != "":
		_stacks[from].erase(_find_in(from, card))
	_stacks[spot_name].append(card)
	var v: CardView = _views.get(card.id)
	if v == null:
		v = _make_view(card)
	_relayout(animate)
	return true


func remove(card: CardData) -> void:
	var from := spot_of(card)
	if from == "":
		return
	_stacks[from].erase(_find_in(from, card))
	var v: CardView = _views.get(card.id)
	if v != null:
		_views.erase(card.id)
		v.queue_free()
	_relayout()


func clear() -> void:
	for k in _stacks:
		_stacks[k].clear()
	for id in _views:
		_views[id].queue_free()
	_views.clear()


## Раскладка для сохранения: имя места -> [id карт снизу вверх].
func to_layout() -> Dictionary:
	var out := {}
	for k in _stacks:
		if not _stacks[k].is_empty():
			out[k] = _stacks[k].map(func(c): return String(c.id))
	return out


## Восстановить раскладку. resolve(id) -> CardData (или null — пропустить).
func load_layout(layout: Dictionary, resolve: Callable) -> void:
	clear()
	for k in layout:
		if get_spot(k) == null:
			continue
		for id in layout[k]:
			var c: CardData = resolve.call(StringName(id))
			if c != null:
				place(c, k, false)


## Выбранная тапом карта (несётся «в руке»).
var carried: CardData
var carried_from := ""


func carry(card: CardData, from_spot := "") -> void:
	carried = card
	carried_from = from_spot
	for id in _views:
		_views[id].set_selected(card != null and id == card.id)


# ---------------------------------------------------------------- вид

func _find_in(spot_name: String, card: CardData) -> CardData:
	for c in _stacks[spot_name]:
		if c.id == card.id:
			return c
	return null


func _make_view(card: CardData) -> CardView:
	var v := CardView.new().setup(card)
	v.pressed.connect(_on_card_pressed)
	# Бросок на карту = бросок на её место.
	v.set_drag_forwarding(Callable(), _can_drop_on_card.bind(v), _drop_on_card.bind(v))
	_cards_layer.add_child(v)
	# Вне контейнера размер карты никто не задаёт — задаём сами, иначе
	# перенос строк в названии растянет карту в высоту.
	v.size = CardView.SIZE
	_views[card.id] = v
	return v


func _relayout(animate := false) -> void:
	for s in _spots:
		var st: Array = _stacks.get(String(s.name), [])
		for i in st.size():
			var v: CardView = _views.get(st[i].id)
			if v == null:
				continue
			var target := s.global_position - _cards_layer.global_position + s.card_offset(i)
			_cards_layer.move_child(v, -1)
			var top := i == st.size() - 1
			v.draggable = top
			v.mouse_filter = Control.MOUSE_FILTER_STOP if top else Control.MOUSE_FILTER_IGNORE
			v.set_meta(&"table_spot", String(s.name))
			v.size = CardView.SIZE
			if animate and v.position != Vector2.ZERO and v.position.distance_to(target) > 1.0:
				var tw := create_tween()
				tw.tween_property(v, "position", target, snap_time).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
			else:
				v.position = target


# -------------------------------------------------------------- ввод

func _payload_card(data: Variant) -> CardData:
	return data.card if data is Dictionary and data.has("card") and data.card is CardData else null


func _can_drop_on_spot(_at: Vector2, data: Variant, spot: CardSpot) -> bool:
	var c := _payload_card(data)
	_set_hot(spot if c != null else null)
	return c != null and (not is_full(String(spot.name)) or spot_of(c) == String(spot.name))


func _drop_on_spot(_at: Vector2, data: Variant, spot: CardSpot) -> void:
	_set_hot(null)
	_emit_drop(_payload_card(data), spot)


func _can_drop_on_card(at: Vector2, data: Variant, v: CardView) -> bool:
	var spot := get_spot(v.get_meta(&"table_spot", ""))
	return spot != null and _payload_card(data) != v.card and _can_drop_on_spot(at, data, spot)


func _drop_on_card(at: Vector2, data: Variant, v: CardView) -> void:
	var spot := get_spot(v.get_meta(&"table_spot", ""))
	if spot != null:
		_drop_on_spot(at, data, spot)


## Бросок мимо мест: ищем ближайшее место в радиусе «прилипания».
func _can_drop_data(at: Vector2, data: Variant) -> bool:
	var s := _nearest_spot(at)
	if s == null:
		_set_hot(null)
		return false
	return _can_drop_on_spot(at, data, s)


func _drop_data(at: Vector2, data: Variant) -> void:
	var s := _nearest_spot(at)
	if s != null:
		_drop_on_spot(at, data, s)


func _nearest_spot(at: Vector2) -> CardSpot:
	var best: CardSpot = null
	var best_d := CardView.SIZE.length() * snap_radius
	for s in _spots:
		var center := s.global_position - global_position + s.size / 2.0
		var d := center.distance_to(at)
		if d < best_d:
			best_d = d
			best = s
	return best


func _emit_drop(card: CardData, spot: CardSpot) -> void:
	if card == null:
		return
	var from := spot_of(card)
	if from == String(spot.name):
		_relayout(true)
		return
	carry(null)
	card_dropped.emit(card, spot, top_card(String(spot.name)), from)


func _set_hot(spot: CardSpot) -> void:
	for s in _spots:
		s.hot = s == spot


func _notification(what: int) -> void:
	if what == NOTIFICATION_DRAG_END:
		_set_hot(null)


func _on_card_pressed(card: CardData) -> void:
	var spot := get_spot(spot_of(card))
	if carried != null and carried.id != card.id and spot != null:
		_emit_drop(carried, spot)
		return
	card_pressed.emit(card, spot)


func _on_spot_input(event: InputEvent, spot: CardSpot) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and not event.pressed:
		if carried != null:
			_emit_drop(carried, spot)
		else:
			spot_pressed.emit(spot)
