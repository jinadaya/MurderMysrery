extends Control
## Подготовка колоды: брифинг + выбор предметов и знаний в ограниченные слоты.

var _selected: Array[CardData] = []
var _counter: Label
var _grid: HFlowContainer
var _start: Button


func enter(_params: Dictionary) -> void:
	var c := UI.margin(32)
	add_child(UI.full_rect(c))
	var v := UI.vbox(12)
	c.add_child(v)
	v.add_child(UI.label("Брифинг", 28))
	v.add_child(UI.label(GameState.case_data.get_briefing(GameState.mode), 18, true))
	var help := UI.label("Выберите предметы и знания, которые возьмёте с собой. Брифинг намекает, что пригодится. Действия («Обыскать», «Изучить следы»…) брать не нужно — они всегда с вами.", 15, true)
	help.modulate.a = 0.75
	v.add_child(help)
	_counter = UI.label("", 20)
	v.add_child(_counter)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_grid = HFlowContainer.new()
	_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_grid.add_theme_constant_override("h_separation", 10)
	_grid.add_theme_constant_override("v_separation", 10)
	scroll.add_child(_grid)
	v.add_child(scroll)
	for card in GameState.case_data.deck_pool:
		var cv := CardView.new().setup(card, "заряды: %d" % GameState.mode.scaled_charges(card.charges) if card.charges >= 0 else "")
		cv.draggable = false
		cv.pressed.connect(_toggle)
		_grid.add_child(cv)
	var row := UI.hbox()
	row.add_child(UI.button("◀ Меню", func(): EventBus.screen_requested.emit(&"menu", {}), 160))
	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(sp)
	_start = UI.button("Выехать на место ▶", _go, 260)
	row.add_child(_start)
	v.add_child(row)
	_refresh()


func _toggle(card: CardData) -> void:
	if _selected.has(card):
		_selected.erase(card)
	elif _selected.size() < GameState.mode.deck_slots:
		_selected.append(card)
	_refresh()


func _refresh() -> void:
	_counter.text = "Колода: %d / %d" % [_selected.size(), GameState.mode.deck_slots]
	for cv in _grid.get_children():
		cv.set_selected(_selected.has(cv.card))


func _go() -> void:
	GameState.start_case(_selected)
	EventBus.screen_requested.emit(&"map", {})
