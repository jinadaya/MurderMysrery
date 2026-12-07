class_name InspectPanel
extends Control
## Крупный план объекта со слотами (уровень 3 расследования).
## Открывается, когда диорама шлёт EventBus.interactable_activated.
##
## Тап по карте в руке — положить её в первый подходящий пустой слот.
## Тап по слоту — убрать карту. Можно и перетаскивать.

signal closed

var inspectable: InspectableData
var _slots: Array[SlotView] = []

var _title: Label
var _status: Label
var _desc: Label
var _slots_row: HBoxContainer
var _result: RichTextLabel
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

	_desc = UI.label("", 18, true)
	v.add_child(_desc)

	var mid := UI.hbox(16)
	_slots_row = UI.hbox(12)
	mid.add_child(_slots_row)
	var actions := UI.vbox()
	_apply = UI.button("Применить", _on_apply, 160)
	actions.add_child(_apply)
	actions.add_child(UI.button("Очистить", _clear_slots, 160))
	mid.add_child(actions)
	_result = UI.rich()
	_result.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_result.custom_minimum_size = Vector2(240, 0)
	mid.add_child(_result)
	v.add_child(mid)

	v.add_child(UI.label("Карты (действия + ваша колода):", 14))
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
	_desc.text = insp.get_description(rt.mode)
	_result.text = ""
	UI.clear(_slots_row)
	_slots.clear()
	for i in insp.slots.size():
		var sv := SlotView.new().setup(insp.slots[i], i)
		sv.card_dropped.connect(_on_drop)
		sv.clear_requested.connect(_on_slot_clear)
		_slots_row.add_child(sv)
		_slots.append(sv)
	_refresh_status()
	_refresh_hand()
	visible = true


func close() -> void:
	visible = false
	closed.emit()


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


func _refresh_hand() -> void:
	var rt := GameState.runtime
	var cards := rt.get_inspect_cards()
	_hand.show_cards(cards, func(c: CardData):
		var n := rt.get_charges(c.id)
		return "Заряды: %d" % n if n >= 0 else "")
	var in_slots := _slots.map(func(s): return s.card)
	_hand.set_disabled_fn(func(c):
		return in_slots.has(c) or not rt.is_card_usable(c) or not _any_slot_accepts(c))


func _any_slot_accepts(c: CardData) -> bool:
	for s in _slots:
		if s.accepts(c):
			return true
	return false


func _on_hand_card(card: CardData) -> void:
	for s in _slots:
		if s.card == null and s.accepts(card):
			s.set_card(card)
			_refresh_hand()
			return


func _on_slot_clear(slot: SlotView) -> void:
	slot.set_card(null)
	_refresh_hand()


func _on_drop(slot: SlotView, card: CardData) -> void:
	for s in _slots:
		if s.card == card:
			s.set_card(null)
	slot.set_card(card)
	_refresh_hand()


func _clear_slots() -> void:
	for s in _slots:
		s.set_card(null)
	_refresh_hand()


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
	lines.append(res.text())
	for c in res.gained:
		lines.append("[b]+ %s: %s[/b]" % [GameTypes.card_type_name(c.type), c.title])
	if res.locked_now:
		lines.append("[i]Больше здесь ничего не найти… пока не появится что-то новое.[/i]")
	_result.text = "\n".join(lines)
	if res.outcome in [InspectResult.Outcome.SUCCESS, InspectResult.Outcome.PARTIAL, InspectResult.Outcome.WRONG]:
		_clear_slots()
	_refresh_status()
	_refresh_hand()
