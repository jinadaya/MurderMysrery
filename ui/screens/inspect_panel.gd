class_name InspectPanel
extends Control
## Крупный план объекта со слотами (уровень 3 расследования).
## Открывается, когда диорама шлёт EventBus.interactable_activated.
##
## Как играть:
##   1. Тап по слоту — он выбирается, снизу открывается колода карт его
##      типа: слот «Действие» → действия, «Инструмент» → предметы,
##      «Знание» → знания, «Любая карта» → всё.
##   2. Тап по карте — она ложится в выбранный слот, выбор переходит
##      на следующий пустой слот.
##   3. «Убрать» — освободить выбранный слот. Можно и перетаскивать.

signal closed

var inspectable: InspectableData
var _slots: Array[SlotView] = []
var _selected: SlotView

var _title: Label
var _status: Label
var _desc: RichTextLabel
var _slots_row: HBoxContainer
var _result: RichTextLabel
## Подсказки «что можно сделать с объектом» (только в режимах с явными подсказками).
var _hints: RichTextLabel
var _deck_label: Label
var _remove: Button
var _hand: HandView
var _apply: Button


func _ready() -> void:
	UI.full_rect(self)
	mouse_filter = Control.MOUSE_FILTER_STOP # клики не уходят в диораму
	visible = false
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.35)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(UI.full_rect(dim))

	var p := UI.panel()
	p.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	p.offset_left = 40
	p.offset_right = -40
	p.offset_top = 70
	p.offset_bottom = -20
	add_child(p)
	var v := UI.vbox(10)
	p.add_child(v)

	var head := UI.hbox()
	_title = UI.label("", 26)
	_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_status = UI.label("", 16)
	head.add_child(_title)
	head.add_child(_status)
	head.add_child(UI.button("✕ Закрыть", close, 140))
	v.add_child(head)

	_desc = UI.rich()
	_desc.add_theme_font_size_override("normal_font_size", 18)
	_desc.add_theme_font_size_override("bold_font_size", 18)
	_desc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_child(_desc)

	var mid := UI.hbox(16)
	_slots_row = UI.hbox(12)
	mid.add_child(_slots_row)
	var actions := UI.vbox()
	_apply = UI.button("Применить", _on_apply, 160)
	actions.add_child(_apply)
	actions.add_child(UI.button("Очистить всё", _clear_slots, 160))
	mid.add_child(actions)
	# Результат в прокрутке высотой со слот: длинный текст находки не
	# растягивает окно, а прокручивается.
	var rs := ScrollContainer.new()
	rs.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rs.custom_minimum_size = Vector2(240, CardView.SIZE.y + 40)
	rs.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	mid.add_child(rs)
	var rv := UI.vbox(6)
	rv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rs.add_child(rv)
	_hints = UI.rich()
	_hints.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rv.add_child(_hints)
	_result = UI.rich()
	_result.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rv.add_child(_result)
	v.add_child(mid)

	var deck_row := UI.hbox()
	_deck_label = UI.label("", 16)
	_deck_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	deck_row.add_child(_deck_label)
	_remove = UI.button("Убрать из слота", _remove_selected, 180)
	deck_row.add_child(_remove)
	v.add_child(deck_row)
	_hand = HandView.new()
	_hand.card_pressed.connect(_on_hand_card)
	v.add_child(_hand)

	EventBus.card_gained.connect(_on_cards_changed)
	EventBus.card_charges_changed.connect(_on_cards_changed)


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
	_title.text = insp.title
	_desc.text = UI.markup(insp.get_description(rt.mode))
	_result.text = ""
	UI.clear(_slots_row)
	_slots.clear()
	for i in insp.slots.size():
		var sv := SlotView.new().setup(insp.slots[i], i)
		sv.set_card(null)
		sv.selected.connect(select_slot)
		sv.card_dropped.connect(_on_drop)
		_slots_row.add_child(sv)
		_slots.append(sv)
	_refresh_status()
	select_slot(_slots[0] if not _slots.is_empty() else null)
	visible = true


func close() -> void:
	visible = false
	closed.emit()


## Выбрать слот и показать колоду его типа.
func select_slot(slot: SlotView) -> void:
	_selected = slot
	for s in _slots:
		s.set_selected(s == slot)
	_refresh_hand()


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
		lines.append("[color=#9fe39f]✔ Здесь вы нашли всё, что можно найти сейчас.[/color]")
	else:
		if not h.actions.is_empty():
			lines.append("💡 Стоит попробовать: " + ", ".join(h.actions.map(func(c): return "[b]«%s»[/b]" % UI.plain(c.title))))
		if h.ready:
			lines.append("[color=#ffcf6e]У вас уже есть карты, чтобы найти здесь что-то ещё.[/color]")
		else:
			lines.append("[color=#9a9a9a]Похоже, нужна карта, которой у вас пока нет. Вернитесь с новой находкой.[/color]")
	_hints.text = "\n".join(lines)


func _refresh_hand() -> void:
	var rt := GameState.runtime
	if _selected == null:
		_deck_label.text = "Выберите слот"
		_hand.show_cards([])
		_remove.visible = false
		return
	var cards := rt.get_cards_for_slot(_selected.definition)
	_deck_label.text = "Колода: %s%s" % [_deck_name(_selected.definition.kind), "" if not cards.is_empty() else " — пусто"]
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


static func _deck_name(kind: int) -> String:
	match kind:
		GameTypes.SlotKind.ACTION: return "действия"
		GameTypes.SlotKind.TOOL: return "предметы"
		GameTypes.SlotKind.KNOWLEDGE: return "знания"
	return "все карты"


func _on_hand_card(card: CardData) -> void:
	if _selected == null:
		return
	_selected.set_card(card)
	# Переходим к следующему пустому слоту, чтобы класть карты подряд.
	for s in _slots:
		if s.card == null:
			select_slot(s)
			return
	_refresh_hand()


func _remove_selected() -> void:
	if _selected != null:
		_selected.set_card(null)
		_refresh_hand()


func _on_drop(slot: SlotView, card: CardData) -> void:
	for s in _slots:
		if s.card == card:
			s.set_card(null)
	slot.set_card(card)
	select_slot(slot)


func _clear_slots() -> void:
	for s in _slots:
		s.set_card(null)
	select_slot(_slots[0] if not _slots.is_empty() else null)


func _on_apply() -> void:
	var cards: Array = _slots.map(func(s): return s.card)
	var res := GameState.runtime.try_inspect(inspectable, cards)
	var header := ""
	match res.outcome:
		InspectResult.Outcome.SUCCESS: header = "[color=#9fe39f]Находка![/color]"
		InspectResult.Outcome.PARTIAL: header = "[color=#e3d39f]Кое-что есть…[/color]"
		InspectResult.Outcome.REPEAT: header = "[color=#aaaaaa]Уже проверяли.[/color]"
		InspectResult.Outcome.WRONG: header = "[color=#e39f9f]Мимо.[/color]"
		InspectResult.Outcome.LOCKED: header = "[color=#e39f9f]Объект закрыт.[/color]"
	var lines: PackedStringArray = [header] if header != "" else []
	lines.append(UI.markup(res.text()))
	for c in res.gained:
		lines.append("[b]+ %s: %s[/b]" % [GameTypes.card_type_name(c.type), UI.plain(c.title)])
	if res.locked_now:
		lines.append("[i]Больше здесь ничего не найти… пока не появится что-то новое.[/i]")
	_result.text = "\n".join(lines)
	if res.outcome in [InspectResult.Outcome.SUCCESS, InspectResult.Outcome.PARTIAL, InspectResult.Outcome.WRONG]:
		_clear_slots()
	_refresh_status()
	_refresh_hand()
