extends Control
## Доска выводов: игрок кладёт две карты и связывает их нитью. Если пара
## верная, рождается карта-вывод (DeductionData). Правила — в
## CaseRuntime.try_deduce, экран только показывает и передаёт нажатия.
##
## Управление как в мини-игре со слотами: тап по слоту выбирает его, тап по
## карте снизу кладёт её в выбранный слот; карту можно и перетащить.

var _slots: Array[SlotView] = []
var _selected: SlotView
var _result: RichTextLabel
var _done: RichTextLabel
var _hand: HandView


func enter(_params: Dictionary) -> void:
	var root := UI.margin(16)
	add_child(UI.full_rect(root))
	var v := UI.vbox(12)
	root.add_child(v)

	var top := UI.hbox()
	top.add_child(UI.label("🧵 Доска выводов", 24))
	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(sp)
	top.add_child(UI.button("← Карта", func(): EventBus.screen_requested.emit(&"map", {}), 140))
	v.add_child(top)
	v.add_child(UI.label("Положите рядом две карты, которые, по-вашему, связаны, и протяните между ними нить. Ошибки ничего не стоят — здесь можно думать.", 15, true))

	var mid := UI.hbox(24)
	v.add_child(mid)
	var pair := UI.hbox(12)
	mid.add_child(pair)
	for i in 2:
		var def := SlotDefinition.make(GameTypes.SlotKind.ANY, "Карта %d" % (i + 1))
		var sv := SlotView.new().setup(def, i)
		sv.set_card(null)
		sv.selected.connect(_select)
		sv.card_dropped.connect(_on_drop)
		pair.add_child(sv)
		_slots.append(sv)
		if i == 0:
			var thread := UI.label("🧵", 40)
			thread.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			pair.add_child(thread)

	var side := UI.vbox(8)
	side.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mid.add_child(side)
	var actions := UI.hbox()
	actions.add_child(UI.button("Связать", _on_link, 160))
	actions.add_child(UI.button("Очистить", _clear, 140))
	side.add_child(actions)
	_result = UI.rich()
	_result.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	side.add_child(_result)

	v.add_child(UI.label("Сделанные выводы", 18))
	var ds := ScrollContainer.new()
	ds.size_flags_vertical = Control.SIZE_EXPAND_FILL
	ds.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_done = UI.rich()
	_done.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ds.add_child(_done)
	v.add_child(ds)

	_hand = HandView.new()
	_hand.card_pressed.connect(_on_hand_card)
	v.add_child(_hand)

	_select(_slots[0])
	_refresh_done()


func _select(slot: SlotView) -> void:
	_selected = slot
	for s in _slots:
		s.set_selected(s == slot)
	_refresh_hand()


func _refresh_hand() -> void:
	var rt := GameState.runtime
	_hand.show_cards(rt.get_board_cards())
	var other := _slots.filter(func(s): return s != _selected).map(func(s): return s.card)
	_hand.set_disabled_fn(func(c): return other.has(c))
	if _selected != null and _selected.card != null:
		_hand.set_selected(_selected.card.id)


func _on_hand_card(card: CardData) -> void:
	if _selected == null:
		return
	_selected.set_card(card)
	for s in _slots:
		if s.card == null:
			_select(s)
			return
	_refresh_hand()


func _on_drop(slot: SlotView, card: CardData) -> void:
	for s in _slots:
		if s.card == card:
			s.set_card(null)
	slot.set_card(card)
	_select(slot)


func _clear() -> void:
	for s in _slots:
		s.set_card(null)
	_select(_slots[0])


func _on_link() -> void:
	var r := GameState.runtime.try_deduce(_slots[0].card, _slots[1].card)
	var header := ""
	match r.outcome:
		DeductionResult.Outcome.SUCCESS: header = "[color=#9fe3e3]Эврика![/color]"
		DeductionResult.Outcome.CLOSE: header = "[color=#e3d39f]Тепло…[/color]"
		DeductionResult.Outcome.REPEAT: header = "[color=#aaaaaa]Уже думали об этом.[/color]"
		DeductionResult.Outcome.WRONG: header = "[color=#e39f9f]Не сходится.[/color]"
	var lines: PackedStringArray = [header] if header != "" else []
	for t in r.texts:
		lines.append(UI.markup(t))
	for c in r.gained:
		lines.append("[b]+ %s: %s[/b]" % [GameTypes.card_type_name(c.type), UI.plain(c.title)])
	_result.text = "\n".join(lines)
	if r.outcome != DeductionResult.Outcome.INVALID:
		_clear()
	_refresh_done()


func _refresh_done() -> void:
	var rt := GameState.runtime
	var lines: PackedStringArray = []
	for d in rt.get_done_deductions():
		var title := d.result_card.title if d.result_card else String(d.id)
		lines.append("• [b]%s[/b] — %s" % [UI.plain(title), UI.markup(rt.mode.pick_text(d.text, d.text_vague))])
	_done.text = "\n".join(lines) if not lines.is_empty() else "[i]Пока ни одного. Соберите улики и показания — и сопоставьте их.[/i]"
