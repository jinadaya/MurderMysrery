extends Control
## Стол с собеседником: одна сцена для допроса, обвинения и суда.
## params:
##   {"suspect": SuspectData, "mode": &"interrogation", "location": LocationData}
##   {"suspect": SuspectData, "mode": &"accusation"}
##   {"judge": true, "mode": &"accusation"}   — закрыть дело без обвиняемого
##
## Здесь только отображение: правила — в InterrogationSession,
## AccusationSession и DuelRules. Разговор показан как переписка:
## кто что сказал, что вы выложили и что из этого вышло.

var suspect: SuspectData
var is_accusation := false
var is_judge := false
## Откуда пришли: после разговора вернёмся в эту диораму.
var from_location: LocationData
var interrogation: InterrogationSession
var accusation: AccusationSession

var _meter: Label
var _chat: RichTextLabel
var _table_row: HBoxContainer
var _chain_row: HBoxContainer
var _hints: Label
var _hand: HandView
var _hand_label: Label
var _actions: HBoxContainer
var _lines: PackedStringArray = []


func enter(params: Dictionary) -> void:
	var rt := GameState.runtime
	is_accusation = params.get("mode") == &"accusation"
	is_judge = params.get("judge", false)
	from_location = params.get("location")
	suspect = rt.get_judge() if is_judge else params.suspect
	_build()
	if is_accusation:
		accusation = rt.start_judge_hearing() if is_judge else rt.start_accusation(suspect)
		_narrate("Вы закрываете дело без обвиняемого и излагаете версию суду." if is_judge
			else "Вы обвиняете: %s. Выкладывайте цепочку по звеньям." % suspect.display_name)
		_speak(accusation.begin())
	else:
		interrogation = rt.start_interrogation(suspect)
		_speak(interrogation.begin())
		for sc in interrogation.present_cards():
			if sc.is_opening_statement and sc.text != "":
				_speak(sc.text)
	_refresh()


# ---------------------------------------------------------------- вёрстка

func _build() -> void:
	var root := UI.margin(20)
	add_child(UI.full_rect(root))
	var cols := UI.hbox(16)
	root.add_child(cols)

	# Левая колонка: собеседник и переписка.
	var left := UI.vbox(10)
	left.custom_minimum_size = Vector2(360, 0)
	cols.add_child(left)
	var head := UI.hbox(12)
	var portrait := TextureRect.new()
	portrait.custom_minimum_size = Vector2(80, 160)
	portrait.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	portrait.texture = suspect.portrait if suspect.portrait else (suspect.sprite if suspect.sprite else Character3D.make_placeholder(suspect))
	head.add_child(portrait)
	var hv := UI.vbox(6)
	hv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hv.add_child(UI.label(suspect.display_name, 28))
	if suspect.description != "":
		var d := UI.label(suspect.description, 14, true)
		d.modulate.a = 0.7
		hv.add_child(d)
	_meter = UI.label("", 17, true)
	hv.add_child(_meter)
	head.add_child(hv)
	left.add_child(head)

	var chat_panel := UI.panel(Color(0.06, 0.05, 0.08, 0.9), 8)
	chat_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	left.add_child(chat_panel)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	chat_panel.add_child(scroll)
	_chat = UI.rich()
	_chat.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(_chat)
	_chat.resized.connect(func(): scroll.scroll_vertical = int(_chat.size.y))
	left.add_child(UI.button("Уйти" if is_accusation else "Закончить разговор", _leave, 220))

	# Правая колонка: стол и рука.
	var right := UI.vbox(10)
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cols.add_child(right)
	var table := UI.panel(Color(0.25, 0.17, 0.11, 0.95))
	table.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right.add_child(table)
	var tv := UI.vbox(8)
	table.add_child(tv)
	tv.add_child(UI.label("Цепочка" if is_accusation else "Карты собеседника", 15))
	_table_row = UI.hbox(10)
	_chain_row = UI.hbox(8)
	_hints = UI.label("", 14, true)
	_hints.modulate.a = 0.85
	tv.add_child(_table_row)
	tv.add_child(_chain_row)
	tv.add_child(_hints)
	_actions = UI.hbox()
	right.add_child(_actions)
	_hand_label = UI.label("", 16, true)
	right.add_child(_hand_label)
	_hand = HandView.new()
	_hand.card_pressed.connect(_on_card)
	right.add_child(_hand)


# ---------------------------------------------------------------- переписка

## Реплика собеседника.
func _speak(text: String) -> void:
	if text != "":
		_add("[color=#f0d9a0][b]%s:[/b][/color] «%s»" % [suspect.display_name, text.trim_prefix("«").trim_suffix("»")])


## Ваш ход.
func _you(text: String) -> void:
	_add("[color=#9fc7f0][b]Вы:[/b][/color] " + text)


## Пояснение: что произошло по правилам.
func _narrate(text: String) -> void:
	_add("[color=#9a9a9a][i]%s[/i][/color]" % text)


func _add(line: String) -> void:
	_lines.append(line)
	_chat.text = "\n\n".join(_lines)


## Весь текст переписки (для тестов).
func chat_text() -> String:
	return _chat.get_parsed_text()


func _refresh() -> void:
	if is_accusation:
		_refresh_accusation()
	else:
		_refresh_interrogation()


# ------------------------------------------------------------------ допрос

func _refresh_interrogation() -> void:
	var s := interrogation
	var rt := GameState.runtime
	_meter.text = "Напряжение: %s%s" % [_dots(s.tension(), s.max_tension()), "\nМолчит — нужна новая улика" if s.st().silent else ""]
	UI.clear(_table_row)
	UI.clear(_actions)
	for sc in s.present_cards():
		_table_row.add_child(_suspect_card_view(sc, s.is_revealed(sc), s.is_contradicted(sc), rt.mode.suspect_cards_face_up))
	_hand_label.text = "Покажите карту. Если она по теме закрытой карты собеседника — он раскроется. Улика против его лжи даёт Противоречие."
	_hand.show_cards(s.playable_cards())
	_hand.set_disabled_fn(func(c): return s.st().played.has(String(c.id)) or s.st().silent)


static func _dots(v: int, m: int) -> String:
	return "●".repeat(max(0, v)) + "○".repeat(max(0, m - v))


func _suspect_card_view(sc: SuspectCardData, revealed: bool, contradicted: bool, face_up: bool) -> Control:
	var p := UI.panel(Color(0.9, 0.86, 0.75) if revealed else Color(0.2, 0.18, 0.25), 8)
	p.custom_minimum_size = Vector2(170, 120)
	var v := UI.vbox(4)
	p.add_child(v)
	var kind: String = ["Факт", "Ложь", "Алиби"][sc.kind]
	if revealed:
		var head := UI.label("ЛОЖЬ РАСКРЫТА" if contradicted else "Сказал(а):", 12)
		head.add_theme_color_override("font_color", Color(0.6, 0.2, 0.15) if contradicted else Color(0.35, 0.3, 0.25))
		v.add_child(head)
		var t := UI.label(sc.text, 14, true)
		t.add_theme_color_override("font_color", Color(0.15, 0.1, 0.1))
		v.add_child(t)
	elif face_up:
		v.add_child(UI.label(kind + "  ?", 18))
		var topic := UI.label("тема: " + ", ".join(Array(sc.tags).map(func(x): return String(x))), 12, true)
		topic.modulate.a = 0.55
		v.add_child(topic)
	else:
		v.add_child(UI.label("?", 28))
	return p


# -------------------------------------------------------------------- финал

func _refresh_accusation() -> void:
	var a := accusation
	_meter.text = "Ваша убедительность: %s\n%s: %d" % [
		_dots(a.conviction, GameState.runtime.mode.player_conviction),
		"Сомнения суда" if is_judge else "Самообладание", max(a.composure, 0)]
	UI.clear(_chain_row)
	UI.clear(_actions)
	for link in a.links:
		var box := UI.vbox(2)
		var cur: bool = link == a.current_link() and not a.is_finished()
		box.add_child(UI.label(("▶ " if cur else "") + GameTypes.chain_link_name(link), 14))
		if a.placed.has(link):
			var cv := CardView.new().setup(a.placed[link])
			cv.draggable = false
			box.add_child(cv)
		else:
			var empty := UI.panel(Color(1, 0.85, 0.3, 0.15) if cur else Color(0, 0, 0, 0.3), 8)
			empty.custom_minimum_size = CardView.SIZE
			box.add_child(empty)
		_chain_row.add_child(box)
	var hints: PackedStringArray = []
	for r in a.visible_refutations():
		hints.append("• %s: «%s»%s" % [GameTypes.chain_link_name(r.link), r.text, ("  (%s)" % r.hint) if r.hint != "" else ""])
	if hints.is_empty():
		_hints.text = ""
	else:
		_hints.text = ("Возражения суда:\n" if is_judge else "Чем будет защищаться:\n") + "\n".join(hints)

	if a.is_finished():
		_hand.show_cards([])
		_hand_label.text = ""
		_actions.add_child(UI.button("На карту", func(): EventBus.screen_requested.emit(&"map", {}), 200))
		return
	if a.pending_refutation != null:
		_hand_label.text = "Чем ответить на «%s»?" % a.pending_refutation.text
		_hand.show_cards(a.cards_for_counter())
		_actions.add_child(UI.button("Нечем возразить", _concede, 220))
	else:
		_hand_label.text = "Выложите звено «%s»" % GameTypes.chain_link_name(a.current_link())
		_hand.show_cards(a.cards_for_current_link())


func _concede() -> void:
	_you("молчите.")
	accusation.concede()
	_narrate("Убедительность −1.")
	_after_accusation_step()


func _after_accusation_step() -> void:
	if accusation.is_finished():
		var won := accusation.status == AccusationSession.Status.CONFESSION
		if is_judge:
			_narrate("Суд принял вашу версию. Дело закрыто." if won else "Суд не убеждён.")
		else:
			_narrate("Признание! Дело раскрыто." if won else "Обвинение провалено.")
		if not won and GameState.runtime.accusation_attempts_left() > 0:
			_narrate("Можно попробовать ещё раз, но выложенные карты сгорели.")
	_refresh()


# -------------------------------------------------------------------- ходы

func _on_card(card: CardData) -> void:
	if is_accusation:
		_on_accusation_card(card)
		return
	_you("показываете «%s»." % card.title)
	var res := interrogation.play_card(card)
	match res.kind:
		InterrogationSession.Kind.REVEALED:
			_speak(res.suspect_card.text)
			_speak(res.line)
			_narrate("Попали в тему (%s) — карта собеседника раскрыта." % ", ".join(res.matched_tags))
		InterrogationSession.Kind.CONTRADICTION:
			_speak(res.line)
			_narrate("Улика противоречит его словам: «%s»." % res.suspect_card.text)
		InterrogationSession.Kind.MISS:
			_speak(res.line)
			_narrate("Собеседник замолчал. Найдите новую улику." if res.became_silent else "Не по теме. Напряжение растёт.")
		_:
			_speak(res.line)
	for c in res.gained:
		_narrate("Получена карта: %s «%s»." % [GameTypes.card_type_name(c.type).to_lower(), c.title])
	_refresh()


func _on_accusation_card(card: CardData) -> void:
	var a := accusation
	if a.pending_refutation != null:
		_you("отвечаете картой «%s»." % card.title)
		var r := a.counter(card)
		_narrate("Возражение отбито." if r.countered else "Не убедило. Убедительность −1.")
	else:
		var link := a.current_link()
		var r := a.place_link(card)
		if not r.ok:
			_narrate(r.error)
			return
		_you("%s — «%s»." % [GameTypes.chain_link_name(link), card.title])
		if r.refutation != null:
			_speak(r.refutation.text)
		else:
			_narrate("Возразить нечего. %s −%d." % ["Сомнения суда" if is_judge else "Самообладание", r.damage])
	_after_accusation_step()


func _leave() -> void:
	if from_location != null:
		EventBus.screen_requested.emit(&"diorama", {"location": from_location})
	else:
		EventBus.screen_requested.emit(&"map", {})
