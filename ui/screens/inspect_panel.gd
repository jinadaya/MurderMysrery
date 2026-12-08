class_name InspectPanel
extends Control
## Осмотр объекта (уровень 3 расследования): камера диорамы спускается
## к объекту «на уровень глаз», а на полу перед ним лежит игровой коврик
## (InspectMat). Карты раскладываются прямо на коврике, в перспективе:
##
##   [Действие] [Предмет]  ➜  [Результат]
##
## Как играть:
##   1. Тап по слоту на коврике — он выбирается, внизу открывается колода
##      его типа: «Действие» → действия, «Предмет» → предметы,
##      «Знание» → знания, «Любая карта» → всё.
##   2. Тап по карте в руке (или перетаскивание на слот) — карта ложится
##      на коврик, выбор переходит на следующий пустой слот.
##   3. Тап по стрелке — проверить. Находка появляется в слоте
##      «Результат», точки под стрелкой — оставшиеся попытки.
##   4. Находка лежит в «Результате», пока её не заберёте: тап по ней
##      (или «Забрать») — карта летит в руку. Ушли, не забрав, — она
##      всё равно ваша (забирается сама).
##   5. Тап по занятому выбранному слоту (или «Убрать») — снять карту.
##
## Открывается, когда диорама шлёт EventBus.interactable_activated.
## 3D-часть (камера, коврик) — в DioramaView.enter_closeup / InspectMat;
## здесь — что нарисовано на гранях коврика, зоны нажатия и рука.

signal closed

const PAPER := Color("#ece0c4")
const PAPER_DARK := Color("#d9c7a0")
const INK := Color("#2b1d12")
const INK_SOFT := Color("#6b5640")
const FRAME := Color("#6b4a2a")
const GOLD := Color("#e0a92e")

## Слот на коврике: что ждёт, что лежит и какая грань его рисует.
class MatSlot:
	var definition: SlotDefinition
	var index := 0
	var card: CardData
	var face: MatFace


## Невидимая зона нажатия поверх грани коврика (четырёхугольник на экране).
class MatZone:
	extends Control
	signal tapped
	var polygon := PackedVector2Array()
	var can_drop: Callable
	var on_drop: Callable

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_STOP
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND

	func _has_point(p: Vector2) -> bool:
		return polygon.size() >= 3 and Geometry2D.is_point_in_polygon(p, polygon)

	func _gui_input(event: InputEvent) -> void:
		if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and not event.pressed:
			tapped.emit()
			accept_event()

	func _can_drop_data(_at: Vector2, data: Variant) -> bool:
		return can_drop.is_valid() and can_drop.call(data)

	func _drop_data(_at: Vector2, data: Variant) -> void:
		if on_drop.is_valid():
			on_drop.call(data)


## Стрелка «проверить» на коврике.
class ArrowGlyph:
	extends Control
	var lit := false

	func _draw() -> void:
		var w := size.x
		var h := size.y
		var pts := PackedVector2Array([
			Vector2(w * 0.08, h * 0.36), Vector2(w * 0.55, h * 0.36),
			Vector2(w * 0.55, h * 0.18), Vector2(w * 0.95, h * 0.5),
			Vector2(w * 0.55, h * 0.82), Vector2(w * 0.55, h * 0.64),
			Vector2(w * 0.08, h * 0.64)])
		var fill := Color("#f3d58a") if lit else Color("#e6d8b8")
		draw_colored_polygon(pts, fill)
		var outline := pts.duplicate()
		outline.append(pts[0])
		draw_polyline(outline, Color("#6b4a2a"), 3.0, true)


var inspectable: InspectableData
## Экран диорамы — у него камера и коврик. Задаёт экран расследования.
var diorama: DioramaView
var mat: InspectMat
var _slots: Array[MatSlot] = []
var _selected: MatSlot
## Что показать в слоте «Результат»: {header, color, cards}.
var _last_result := {}

var _ui: Control
var _note_title: Label
var _status: Label
var _desc: RichTextLabel
var _hints: RichTextLabel
var _result: RichTextLabel
var _result_note: PanelContainer
var _take_btn: Button
## Найденные карты, которые ещё лежат в «Результате» (не забраны).
var _to_take: Array[CardData] = []
var _deck_label: Label
var _remove: Button
var _hand: HandView
var _zones: Array[MatZone] = []
var _arrow_zone: MatZone


func _ready() -> void:
	UI.full_rect(self)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false
	_ui = Control.new()
	_ui.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(UI.full_rect(_ui))

	# Верх слева: отойти от объекта и записка с описанием.
	var top := UI.vbox(10)
	top.position = Vector2(16, 12)
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ui.add_child(top)
	var back := UI.button("◀ Отойти", close, 150)
	back.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	top.add_child(back)
	top.add_child(_build_note())

	# Верх справа: что нашлось при последней проверке (появляется после неё).
	_result_note = _paper()
	_result_note.rotation_degrees = 1.0
	_result_note.visible = false
	_ui.add_child(_result_note)
	var rv := UI.vbox(8)
	_result_note.add_child(rv)
	_result = _paper_rich(14)
	_result.custom_minimum_size.x = 316
	rv.add_child(_result)
	_take_btn = UI.button("✋ Забрать в колоду", take_found, 0)
	_take_btn.size_flags_horizontal = Control.SIZE_SHRINK_END
	rv.add_child(_take_btn)

	# Низ: колода выбранного слота.
	var bottom := UI.panel(Color(0.05, 0.04, 0.05, 0.72), 0)
	bottom.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	bottom.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_ui.add_child(bottom)
	var bv := UI.vbox(4)
	bottom.add_child(bv)
	var row := UI.hbox()
	_deck_label = UI.label("", 16)
	_deck_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(_deck_label)
	_remove = UI.button("Убрать с коврика", _remove_selected, 180)
	_remove.custom_minimum_size.y = 36
	row.add_child(_remove)
	bv.add_child(row)
	_hand = HandView.new()
	_hand.card_scale = 0.78
	_hand.card_pressed.connect(_on_hand_card)
	bv.add_child(_hand)

	EventBus.card_gained.connect(_on_cards_changed)
	EventBus.card_charges_changed.connect(_on_cards_changed)


## Листок бумаги с тенью: тёмный текст на светлом.
func _paper() -> PanelContainer:
	var note := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = PAPER
	sb.border_color = PAPER_DARK
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(4)
	sb.set_content_margin_all(12)
	sb.shadow_color = Color(0, 0, 0, 0.45)
	sb.shadow_size = 6
	sb.shadow_offset = Vector2(2, 4)
	note.add_theme_stylebox_override("panel", sb)
	note.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return note


## Записка, «приколотая» в углу: что это за объект и что о нём известно.
func _build_note() -> Control:
	var note := _paper()
	note.custom_minimum_size.x = 360
	note.rotation_degrees = -1.2
	var v := UI.vbox(6)
	v.custom_minimum_size.x = 336
	note.add_child(v)
	_note_title = UI.label("", 22)
	_note_title.add_theme_color_override("font_color", INK)
	v.add_child(_note_title)
	_status = UI.label("", 13)
	_status.add_theme_color_override("font_color", INK_SOFT)
	v.add_child(_status)
	_desc = _paper_rich(15)
	v.add_child(_desc)
	_hints = _paper_rich(14)
	v.add_child(_hints)
	return note


func _paper_rich(size: int) -> RichTextLabel:
	var r := UI.rich()
	r.custom_minimum_size.x = 336
	r.add_theme_font_size_override("normal_font_size", size)
	r.add_theme_font_size_override("bold_font_size", size)
	r.add_theme_color_override("default_color", INK)
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return r


func _on_cards_changed(_a = null, _b = null) -> void:
	if visible:
		_refresh_hand()


func _unhandled_input(event: InputEvent) -> void:
	if visible and event.is_action_pressed(&"back"):
		close()
		get_viewport().set_input_as_handled()


func open(insp: InspectableData) -> void:
	inspectable = insp
	var rt := GameState.runtime
	_note_title.text = insp.title
	_desc.text = UI.markup(insp.get_description(rt.mode), true)
	_show_result("")
	_last_result = {}
	for z in _zones:
		z.queue_free()
	_zones.clear()
	_slots.clear()

	# Без диорамы (тесты) коврика нет: работает только логика слотов.
	mat = diorama.enter_closeup(insp, insp.slots.size()) if diorama else null
	for i in insp.slots.size():
		var s := MatSlot.new()
		s.definition = insp.slots[i]
		s.index = i
		s.face = mat.slot_faces[i] if mat else null
		_slots.append(s)
		_add_zone(s.face, func(): _on_slot_tapped(s), func(d): return _can_drop(s, d), func(d): _on_drop(s, d.card))
	if mat:
		_arrow_zone = _add_zone(mat.arrow_face, _on_apply, Callable(), Callable())
		_add_zone(mat.result_face, take_found, Callable(), Callable())

	_refresh_status()
	select_slot(_slots[0] if not _slots.is_empty() else null)
	_redraw_faces()
	visible = true
	# Интерфейс проявляется, когда камера долетела.
	_ui.modulate.a = 0.0
	var tw := create_tween()
	tw.tween_interval(diorama.closeup_duration * 0.7 if diorama else 0.0)
	tw.tween_property(_ui, "modulate:a", 1.0, 0.25)


func close() -> void:
	if not visible:
		return
	_to_take.clear() # карты уже в колоде — просто не показываем полёт
	visible = false
	for z in _zones:
		z.queue_free()
	_zones.clear()
	if diorama:
		diorama.exit_closeup()
	mat = null
	closed.emit()


func _add_zone(face: MatFace, on_tap: Callable, can_drop: Callable, on_drop: Callable) -> MatZone:
	var z := MatZone.new()
	z.set_meta(&"face", face)
	z.tapped.connect(on_tap)
	z.can_drop = can_drop
	z.on_drop = on_drop
	add_child(z)
	move_child(z, 0) # под интерфейсом (рука, записка)
	_zones.append(z)
	return z


## Зоны нажатия следуют за гранями на экране (камера летит, окно меняет размер).
func _process(_dt: float) -> void:
	if not visible or diorama == null:
		return
	var inv := get_global_transform_with_canvas().affine_inverse()
	for z in _zones:
		var face: MatFace = z.get_meta(&"face")
		if face == null or not is_instance_valid(face):
			continue
		var pts := PackedVector2Array()
		for c in face.world_corners():
			pts.append(inv * diorama.closeup_to_screen(c))
		var r := Rect2(pts[0], Vector2.ZERO)
		for p in pts:
			r = r.expand(p)
		z.position = r.position
		z.size = r.size
		for i in pts.size():
			pts[i] -= r.position
		z.polygon = pts


# ------------------------------------------------------------------ слоты

## Выбрать слот и показать колоду его типа.
func select_slot(slot: MatSlot) -> void:
	_selected = slot
	_redraw_faces()
	_refresh_hand()


func _on_slot_tapped(slot: MatSlot) -> void:
	# Повторный тап по выбранному занятому слоту — снять карту.
	if slot == _selected and slot.card != null:
		_remove_selected()
		return
	select_slot(slot)


func _can_drop(slot: MatSlot, data: Variant) -> bool:
	return data is Dictionary and data.has("card") and slot.definition.accepts(data.card) \
		and GameState.runtime.is_card_usable(data.card)


func _put(slot: MatSlot, card: CardData) -> void:
	for s in _slots:
		if s != slot and s.card == card:
			s.card = null
	slot.card = card
	if not _to_take.is_empty():
		take_found()
	_last_result = {}
	_bounce(slot.face)


func _on_hand_card(card: CardData) -> void:
	if _selected == null:
		return
	_put(_selected, card)
	# Переходим к следующему пустому слоту, чтобы класть карты подряд.
	for s in _slots:
		if s.card == null:
			select_slot(s)
			return
	select_slot(_selected)


func _remove_selected() -> void:
	if _selected != null:
		_selected.card = null
		select_slot(_selected)


func _on_drop(slot: MatSlot, card: CardData) -> void:
	_put(slot, card)
	select_slot(slot)


func _clear_slots() -> void:
	for s in _slots:
		s.card = null
	select_slot(_slots[0] if not _slots.is_empty() else null)


func _filled() -> int:
	return _slots.filter(func(s): return s.card != null).size()


# ------------------------------------------------------------------ проверка

func _on_apply() -> void:
	if _filled() == 0:
		_show_result("[color=#6b5640]Сначала положите карты на коврик.[/color]")
		return
	var cards: Array = _slots.map(func(s): return s.card)
	var res := GameState.runtime.try_inspect(inspectable, cards)
	var header := ""
	var color := INK
	match res.outcome:
		InspectResult.Outcome.SUCCESS:
			header = "Находка!"
			color = Color("#1f5a24")
		InspectResult.Outcome.PARTIAL:
			header = "Кое-что есть…"
			color = Color("#7a4a00")
		InspectResult.Outcome.REPEAT:
			header = "Уже проверяли"
			color = INK_SOFT
		InspectResult.Outcome.WRONG:
			header = "Мимо"
			color = Color("#8a1c12")
		InspectResult.Outcome.LOCKED:
			header = "Закрыто"
			color = Color("#8a1c12")
	_last_result = {header = header, color = color, cards = res.gained}
	_to_take.assign(res.gained)
	var lines: PackedStringArray = []
	if header != "":
		lines.append("[b][color=#%s]%s[/color][/b]" % [color.to_html(false), header])
	lines.append(UI.markup(res.text(), true))
	for c in res.gained:
		lines.append("[b]+ %s: %s[/b]" % [GameTypes.card_type_name(c.type), UI.plain(c.title)])
	if res.locked_now:
		lines.append("[i]Больше здесь ничего не найти… пока не появится что-то новое.[/i]")
	_show_result("\n".join(lines))
	if res.outcome in [InspectResult.Outcome.SUCCESS, InspectResult.Outcome.PARTIAL, InspectResult.Outcome.WRONG]:
		for s in _slots:
			s.card = null
		_selected = _slots[0] if not _slots.is_empty() else null
	if mat:
		_bounce(mat.result_face)
	_refresh_status()
	_redraw_faces()
	_refresh_hand()


# ------------------------------------------------------------------ записка и рука

func _show_result(text: String) -> void:
	_result.text = text
	_result_note.visible = text != ""
	if text != "":
		_result_note.modulate.a = 0.0
		create_tween().tween_property(_result_note, "modulate:a", 1.0, 0.2)
		# Высоту пересчитаем по новому тексту.
		_take_btn.visible = not _to_take.is_empty()
		_result_note.reset_size()
		_result_note.position = Vector2(_ui.size.x - 16 - _result_note.size.x, 12)


func _refresh_status() -> void:
	var rt := GameState.runtime
	var parts: PackedStringArray = []
	if rt.is_inspectable_locked(inspectable):
		parts.append("Закрыт")
	else:
		parts.append("Попыток: %d" % rt.attempts_left(inspectable))
	if rt.mode.show_secrets_counter:
		parts.append("Секретов: %d" % rt.secrets_left(inspectable))
	_status.text = "   ".join(parts)
	_refresh_hints()


## Что можно сделать с объектом (в «Нормальном»; в «Шерлоке» — молчим).
func _refresh_hints() -> void:
	var rt := GameState.runtime
	_hints.visible = rt.mode.object_hints
	if not rt.mode.object_hints:
		return
	var h := rt.inspect_hints(inspectable)
	var lines: PackedStringArray = []
	if h.left == 0:
		lines.append("[color=#1f5a24]✔ Здесь вы нашли всё, что можно найти сейчас.[/color]")
	else:
		if not h.actions.is_empty():
			lines.append("💡 Стоит попробовать: " + ", ".join(h.actions.map(func(c): return "[b]«%s»[/b]" % UI.plain(c.title))))
		if h.ready:
			lines.append("[color=#7a4a00]У вас уже есть карты, чтобы найти здесь что-то ещё.[/color]")
		else:
			lines.append("[color=#6b5640]Похоже, нужна карта, которой у вас пока нет. Вернитесь с новой находкой.[/color]")
	_hints.text = "\n".join(lines)


func _refresh_hand() -> void:
	var rt := GameState.runtime
	if _selected == null:
		_deck_label.text = "Выберите место на коврике"
		_hand.show_cards([])
		_remove.visible = false
		return
	var cards := rt.get_cards_for_slot(_selected.definition)
	_deck_label.text = "%s — колода: %s%s" % [_selected.definition.get_label(), _deck_name(_selected.definition.kind), "" if not cards.is_empty() else " (пусто)"]
	_remove.visible = _selected.card != null
	var useful: Array = rt.inspect_hints(inspectable).actions if rt.mode.object_hints else []
	_hand.show_cards(cards, func(c: CardData):
		var n := rt.get_charges(c.id)
		if n >= 0:
			return "Заряды: %d" % n
		return "💡 стоит попробовать" if useful.has(c) else "")
	var in_other_slots := _slots.filter(func(s): return s != _selected).map(func(s): return s.card)
	_hand.set_disabled_fn(func(c): return in_other_slots.has(c) or not rt.is_card_usable(c))
	if _selected.card != null:
		_hand.set_selected(_selected.card.id)
	# Находка ещё лежит на коврике — в руке её пока нет.
	for c in _to_take:
		var v := _hand.get_view(c.id)
		if v:
			v.modulate.a = 0.0


static func _deck_name(kind: int) -> String:
	match kind:
		GameTypes.SlotKind.ACTION: return "действия"
		GameTypes.SlotKind.TOOL: return "предметы"
		GameTypes.SlotKind.KNOWLEDGE: return "знания"
	return "все карты"


# ------------------------------------------------------------------ грани коврика

func _redraw_faces() -> void:
	if mat == null:
		return
	for s in _slots:
		_draw_slot(s)
	_draw_arrow()
	_draw_result()


## Бумажная рамка с табличкой-заголовком, как на концепте.
func _frame(face: MatFace, title: String, selected: bool) -> Control:
	face.clear()
	var sz := face.logical_size()
	var p := Panel.new()
	p.size = sz
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color("#f2e3bf") if selected else PAPER
	sb.border_color = GOLD if selected else FRAME
	sb.set_border_width_all(5 if selected else 3)
	sb.set_corner_radius_all(10)
	p.add_theme_stylebox_override("panel", sb)
	face.content.add_child(p)
	if title != "":
		var plate := PanelContainer.new()
		var psb := StyleBoxFlat.new()
		psb.bg_color = PAPER_DARK
		psb.border_color = FRAME
		psb.set_border_width_all(2)
		psb.set_corner_radius_all(4)
		psb.content_margin_left = 6
		psb.content_margin_right = 6
		plate.add_theme_stylebox_override("panel", psb)
		var l := UI.label(title.to_upper(), 14)
		l.add_theme_color_override("font_color", INK)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		plate.add_child(l)
		plate.position = Vector2(10, 8)
		plate.size = Vector2(sz.x - 20, 24)
		face.content.add_child(plate)
	return p


## Карта на коврике: обычный CardView, вписанный в рамку под табличкой.
func _place_card(face: MatFace, card: CardData, footer := "") -> void:
	var sz := face.logical_size()
	var cv := CardView.new().setup(card, footer)
	cv.draggable = false
	var avail := Vector2(sz.x - 14, sz.y - 42)
	var k: float = min(avail.x / CardView.SIZE.x, avail.y / CardView.SIZE.y)
	cv.size = CardView.SIZE
	cv.scale = Vector2(k, k)
	cv.position = Vector2((sz.x - CardView.SIZE.x * k) / 2.0, 36 + (avail.y - CardView.SIZE.y * k) / 2.0)
	face.content.add_child(cv)


func _hint_text(face: MatFace, text: String, color: Color, size := 14) -> void:
	var sz := face.logical_size()
	var l := UI.label(text, size, true)
	l.add_theme_color_override("font_color", color)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.position = Vector2(10, 36)
	l.size = Vector2(sz.x - 20, sz.y - 48)
	face.content.add_child(l)


func _draw_slot(s: MatSlot) -> void:
	_frame(s.face, s.definition.get_label(), s == _selected)
	if s.card != null:
		_place_card(s.face, s.card)
	else:
		_hint_text(s.face, "положите\nкарту" if s == _selected else "", INK_SOFT)


func _draw_arrow() -> void:
	var face := mat.arrow_face
	face.clear()
	var sz := face.logical_size()
	var ready := _filled() == _slots.size() and not _slots.is_empty()
	var g := ArrowGlyph.new()
	g.lit = ready
	g.position = Vector2(4, sz.y * 0.22)
	g.size = Vector2(sz.x - 8, sz.y * 0.36)
	face.content.add_child(g)
	var l := UI.label("ПРОВЕРИТЬ", 15)
	l.add_theme_color_override("font_color", Color("#f3e6c8"))
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.position = Vector2(0, sz.y * 0.6)
	l.size = Vector2(sz.x, 22)
	face.content.add_child(l)
	# Попытки — зарубки под стрелкой: ● осталось, ○ потрачено.
	var rt := GameState.runtime
	var total := rt.max_wrong_attempts(inspectable)
	var left := rt.attempts_left(inspectable)
	var dots := ""
	for i in total:
		dots += "●" if i < left else "○"
	var d := UI.label(dots if not rt.is_inspectable_locked(inspectable) else "закрыто", 20)
	d.add_theme_color_override("font_color", Color("#f3e6c8"))
	d.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	d.position = Vector2(0, sz.y * 0.6 + 24)
	d.size = Vector2(sz.x, 28)
	face.content.add_child(d)


func _draw_result() -> void:
	var face := mat.result_face
	_frame(face, "Результат", false)
	if _last_result.is_empty():
		_hint_text(face, "?", Color(INK_SOFT, 0.5), 48)
		return
	if not _to_take.is_empty():
		var more := " (+ ещё %d)" % (_to_take.size() - 1) if _to_take.size() > 1 else ""
		_place_card(face, _to_take[0], "✋ забрать" + more)
	elif not _last_result.cards.is_empty():
		_hint_text(face, "✔ В колоде", Color("#1f5a24"), 18)
	else:
		_hint_text(face, _last_result.header, _last_result.color, 20)


## Забрать находку из «Результата»: карта летит в руку.
func take_found() -> void:
	if _to_take.is_empty():
		return
	var cards := _to_take.duplicate()
	_to_take.clear()
	_take_btn.visible = false
	_result_note.reset_size()
	var from := Vector2(size.x * 0.7, size.y * 0.5)
	if mat:
		for z in _zones:
			if z.get_meta(&"face") == mat.result_face:
				from = z.position + z.size / 2.0
	for i in cards.size():
		_fly_to_hand(cards[i], from, i * 0.12)
	if mat:
		_draw_result()
		_bounce(mat.result_face)


## Карта взлетает с коврика и опускается в руку (или к подписи колоды,
## если в руке сейчас карты другого типа).
func _fly_to_hand(card: CardData, from: Vector2, delay: float) -> void:
	var cv := CardView.new().setup(card)
	cv.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cv.draggable = false
	cv.pivot_offset = CardView.SIZE / 2.0
	cv.position = from - CardView.SIZE / 2.0
	cv.scale = Vector2(0.9, 0.9)
	_ui.add_child(cv)
	var target := _deck_label.get_global_rect().position + Vector2(40, 0)
	var in_hand := _hand.get_view(card.id)
	if in_hand:
		target = in_hand.get_global_rect().get_center()
		in_hand.modulate.a = 0.0
	target = get_global_transform_with_canvas().affine_inverse() * target
	var end := target - CardView.SIZE / 2.0
	var p0 := cv.position
	var mid := (p0 + end) / 2.0 + Vector2(0, -120)
	var tw := cv.create_tween()
	tw.tween_interval(delay)
	tw.tween_property(cv, "scale", Vector2(1.1, 1.1), 0.12)
	# Дуга: вверх с коврика и вниз в руку.
	tw.tween_method(func(t: float): cv.position = p0.lerp(mid, t).lerp(mid.lerp(end, t), t),
		0.0, 1.0, 0.45).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tw.parallel().tween_property(cv, "scale", Vector2(_hand.card_scale, _hand.card_scale), 0.45)
	tw.tween_callback(func():
		var v := _hand.get_view(card.id)
		if v:
			v.modulate.a = 1.0
			var b := v.create_tween()
			v.modulate = Color(1.6, 1.5, 1.0)
			b.tween_property(v, "modulate", Color.WHITE, 0.3)
		cv.queue_free())


## Грань чуть «подпрыгивает», когда на неё легла карта.
func _bounce(face: MatFace) -> void:
	if face == null or not face.is_inside_tree():
		return
	var tw := face.create_tween()
	face.scale = Vector3(1.08, 1, 1.08)
	tw.tween_property(face, "scale", Vector3.ONE, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
