extends Control
## Доска выводов: карты лежат на доске «как настоящие». Игрок переносит их
## из руки на места доски (CardSpot), между местами и обратно в руку.
## Положить карту ПОВЕРХ другой — значит связать их: экран вызывает
## CaseRuntime.try_deduce. Получился вывод — он ложится сверху стопки,
## а обе карты остаются под ним. Не получилось — карта возвращается туда,
## откуда её взяли.
##
## «Физика» карт — в CardTable (ui/table/), правила — в CaseRuntime; экран
## только связывает их. Сцену доски можно заменить своей:
## CaseData.board_scene (корень CardTable, места — узлы CardSpot).

const DEFAULT_BOARD := "res://ui/table/default_board.tscn"

var table: CardTable
var _result: RichTextLabel
var _done: RichTextLabel
var _hand: HandView


func enter(_params: Dictionary) -> void:
	var rt := GameState.runtime
	var root := UI.margin(16)
	add_child(UI.full_rect(root))
	var v := UI.vbox(10)
	root.add_child(v)

	var top := UI.hbox()
	top.add_child(UI.label("🧵 Доска выводов", 24))
	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(sp)
	top.add_child(UI.button("← Карта", func(): EventBus.screen_requested.emit(&"map", {}), 140))
	v.add_child(top)
	v.add_child(UI.label("Перенесите карты на доску. Положите карту поверх другой, чтобы связать их. Ошибки ничего не стоят. Карту можно унести обратно в руку.", 15, true))

	var mid := UI.hbox(16)
	mid.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(mid)
	var scene: PackedScene = rt.case_data.board_scene if rt.case_data.board_scene else load(DEFAULT_BOARD)
	table = scene.instantiate()
	mid.add_child(table)
	table.card_dropped.connect(_on_dropped)
	table.card_pressed.connect(_on_table_card_pressed)

	var side := UI.vbox(8)
	side.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mid.add_child(side)
	_result = UI.rich()
	_result.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	side.add_child(_result)
	side.add_child(UI.label("Сделанные выводы", 18))
	var ds := ScrollContainer.new()
	ds.size_flags_vertical = Control.SIZE_EXPAND_FILL
	ds.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_done = UI.rich()
	_done.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ds.add_child(_done)
	side.add_child(ds)

	_hand = HandView.new()
	_hand.accept_returns = true
	_hand.card_pressed.connect(_on_hand_card)
	_hand.card_returned.connect(_on_returned)
	v.add_child(_hand)

	table.load_layout(rt.state.board_layout, _resolve)
	_refresh_hand()
	_refresh_done()


func _resolve(id: StringName) -> CardData:
	var rt := GameState.runtime
	return rt.case_data.get_card(id) if rt.has_card(id) else null


## Рука — карты, которых ещё нет на доске.
func _refresh_hand() -> void:
	var cards: Array = GameState.runtime.get_board_cards().filter(func(c): return not table.has_card(c))
	_hand.show_cards(cards)
	if table.carried != null:
		_hand.set_selected(table.carried.id)


func _save_layout() -> void:
	GameState.runtime.state.board_layout = table.to_layout()


## Тап по карте в руке: «взять» её, следующий тап по месту положит.
func _on_hand_card(card: CardData) -> void:
	table.carry(null if table.carried == card else card)
	_refresh_hand()


func _on_table_card_pressed(card: CardData, _spot: CardSpot) -> void:
	table.carry(null if table.carried == card else card, table.spot_of(card))


func _on_returned(card: CardData) -> void:
	table.remove(card)
	_save_layout()
	_refresh_hand()


func _on_dropped(card: CardData, spot: CardSpot, top: CardData, _from: String) -> void:
	if top == null:
		table.place(card, String(spot.name))
	else:
		_link(card, top, String(spot.name))
	_save_layout()
	_refresh_hand()


## Карту положили поверх другой — пробуем связать.
func _link(card: CardData, top: CardData, spot_name: String) -> void:
	var r := GameState.runtime.try_deduce(card, top)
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
	if r.outcome == DeductionResult.Outcome.SUCCESS:
		# Обе карты остаются в стопке, вывод ложится сверху.
		table.place(card, spot_name)
		if r.deduction.result_card != null:
			if not table.place(r.deduction.result_card, spot_name):
				_result.text += "\n[i]Стопка полна — вывод ждёт в руке.[/i]"
		_refresh_done()
	# Иначе карта остаётся, где была: в руке или на своём месте.


func _refresh_done() -> void:
	var rt := GameState.runtime
	var lines: PackedStringArray = []
	for d in rt.get_done_deductions():
		var title := d.result_card.title if d.result_card else String(d.id)
		lines.append("• [b]%s[/b]" % UI.plain(title))
	_done.text = "\n".join(lines) if not lines.is_empty() else "[i]Пока ни одного.[/i]"
