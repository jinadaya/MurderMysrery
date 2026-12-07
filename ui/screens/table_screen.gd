extends Control
## Стол с подозреваемым: одна сцена для допроса и для финала (раздел 10).
## params: {"suspect": SuspectData, "mode": &"interrogation" | &"accusation"}
##
## Здесь только отображение: правила — в InterrogationSession,
## AccusationSession и DuelRules.

var suspect: SuspectData
var is_accusation := false
var interrogation: InterrogationSession
var accusation: AccusationSession

var _name: Label
var _meter: Label
var _speech: RichTextLabel
var _table_row: HBoxContainer
var _chain_row: HBoxContainer
var _hints: Label
var _hand: HandView
var _hand_label: Label
var _actions: HBoxContainer
var _log: PackedStringArray = []


func enter(params: Dictionary) -> void:
	suspect = params.suspect
	is_accusation = params.get("mode") == &"accusation"
	_build()
	var rt := GameState.runtime
	if is_accusation:
		accusation = rt.start_accusation(suspect)
		_say(accusation.begin())
	else:
		interrogation = rt.start_interrogation(suspect)
		_say(interrogation.begin())
		for sc in interrogation.present_cards():
			if sc.is_opening_statement and sc.text != "":
				_say("«%s»" % sc.text)
	_refresh()


func _build() -> void:
	var root := UI.margin(20)
	add_child(UI.full_rect(root))
	var v := UI.vbox(12)
	root.add_child(v)

	var head := UI.hbox(16)
	var portrait := ColorRect.new() # заглушка спрайта
	portrait.custom_minimum_size = Vector2(96, 96)
	portrait.color = Color(0.35, 0.3, 0.4)
	if suspect.portrait:
		var tr := TextureRect.new()
		tr.texture = suspect.portrait
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		portrait.add_child(UI.full_rect(tr))
	head.add_child(portrait)
	var hv := UI.vbox(4)
	hv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_name = UI.label("", 28)
	_meter = UI.label("", 18)
	hv.add_child(_name)
	hv.add_child(_meter)
	head.add_child(hv)
	head.add_child(UI.button("Встать из-за стола", _leave, 220))
	v.add_child(head)

	_speech = UI.rich()
	_speech.custom_minimum_size = Vector2(0, 90)
	v.add_child(_speech)

	# Стол: карты подозреваемого (допрос) или цепочка обвинения (финал).
	var table := UI.panel(Color(0.25, 0.17, 0.11, 0.95))
	table.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(table)
	var tv := UI.vbox(8)
	table.add_child(tv)
	_table_row = UI.hbox(10)
	_chain_row = UI.hbox(10)
	_hints = UI.label("", 14, true)
	tv.add_child(_table_row)
	tv.add_child(_chain_row)
	tv.add_child(_hints)

	_actions = UI.hbox()
	v.add_child(_actions)
	_hand_label = UI.label("", 16)
	v.add_child(_hand_label)
	_hand = HandView.new()
	_hand.card_pressed.connect(_on_card)
	v.add_child(_hand)


func _say(text: String) -> void:
	if text == "":
		return
	_log.append(text)
	while _log.size() > 4:
		_log.remove_at(0)
	_speech.text = "\n".join(_log)


func _refresh() -> void:
	_name.text = suspect.display_name + ("  — ОБВИНЕНИЕ" if is_accusation else "")
	if is_accusation:
		_refresh_accusation()
	else:
		_refresh_interrogation()


# ------------------------------------------------------------------ допрос

func _refresh_interrogation() -> void:
	var s := interrogation
	var rt := GameState.runtime
	_meter.text = "Напряжение: %d / %d%s" % [s.tension(), s.max_tension(), "   (молчит)" if s.st().silent else ""]
	UI.clear(_table_row)
	for sc in s.present_cards():
		_table_row.add_child(_suspect_card_view(sc, s.is_revealed(sc), s.is_contradicted(sc), rt.mode.suspect_cards_face_up))
	_hand_label.text = "Выложите карту: общий тег переворачивает карту подозреваемого, улика против лжи даёт Противоречие."
	_hand.show_cards(s.playable_cards())
	_hand.set_disabled_fn(func(c): return s.st().played.has(String(c.id)) or s.st().silent)


func _suspect_card_view(sc: SuspectCardData, revealed: bool, contradicted: bool, face_up: bool) -> Control:
	var p := UI.panel(Color(0.9, 0.86, 0.75) if revealed else Color(0.2, 0.18, 0.25), 8)
	p.custom_minimum_size = Vector2(170, 120)
	var v := UI.vbox(4)
	p.add_child(v)
	var kind: String = ["Факт", "Ложь", "Алиби"][sc.kind]
	var tags := " ".join(Array(sc.tags).map(func(t): return "#" + String(t)))
	var title: Label
	if revealed:
		title = UI.label(("ЛОЖЬ НАКРЫТА: " if contradicted else "") + sc.text, 14, true)
		title.add_theme_color_override("font_color", Color(0.15, 0.1, 0.1))
	elif face_up:
		title = UI.label("%s\n%s" % [kind, tags], 14, true)
	else:
		title = UI.label("?", 28)
	v.add_child(title)
	return p


# -------------------------------------------------------------------- финал

func _refresh_accusation() -> void:
	var a := accusation
	_meter.text = "Ваша убедительность: %d    Самообладание: %d" % [a.conviction, a.composure]
	UI.clear(_chain_row)
	UI.clear(_actions)
	for link in AccusationSession.LINK_ORDER:
		var box := UI.vbox(2)
		var cur: bool = link == a.current_link() and not a.is_finished()
		box.add_child(UI.label(("▶ " if cur else "") + GameTypes.chain_link_name(link), 14))
		if a.placed.has(link):
			var cv := CardView.new().setup(a.placed[link])
			cv.draggable = false
			box.add_child(cv)
		else:
			var empty := UI.panel(Color(0, 0, 0, 0.3), 8)
			empty.custom_minimum_size = CardView.SIZE
			box.add_child(empty)
		_chain_row.add_child(box)
	var hints: PackedStringArray = []
	for r in a.visible_refutations():
		hints.append("%s: «%s»%s" % [GameTypes.chain_link_name(r.link), r.text, ("  — " + r.hint) if r.hint != "" else ""])
	_hints.text = ("Чем он будет защищаться:\n" + "\n".join(hints)) if not hints.is_empty() else ""

	if a.is_finished():
		_hand.show_cards([])
		_hand_label.text = ""
		_actions.add_child(UI.button("На карту", func(): EventBus.screen_requested.emit(&"map", {}), 200))
		return
	if a.pending_refutation != null:
		_hand_label.text = "Перебейте опровержение: «%s»" % a.pending_refutation.text
		_hand.show_cards(a.cards_for_counter())
		_actions.add_child(UI.button("Нечем возразить", _concede, 220))
	else:
		_hand_label.text = "Выложите звено «%s»" % GameTypes.chain_link_name(a.current_link())
		_hand.show_cards(a.cards_for_current_link())


func _concede() -> void:
	accusation.concede()
	_say("Вы не нашли, что ответить.")
	_after_accusation_step()


func _after_accusation_step() -> void:
	if accusation.is_finished():
		var won := accusation.status == AccusationSession.Status.CONFESSION
		_say("[b]%s[/b]" % ("Признание! Дело раскрыто." if won else "Обвинение провалено."))
		if not won and GameState.runtime.accusation_attempts_left() > 0:
			_say("Можно попробовать ещё раз, но выложенные карты сгорели.")
	_refresh()


# -------------------------------------------------------------------- общее

func _on_card(card: CardData) -> void:
	if is_accusation:
		var a := accusation
		var r: AccusationSession.StepResult
		if a.pending_refutation != null:
			r = a.counter(card)
			_say("Перебито!" if r.countered else "Не убедило.")
		else:
			r = a.place_link(card)
			if not r.ok:
				_say(r.error)
			elif r.refutation != null:
				_say("«%s»" % r.refutation.text)
			else:
				_say("Звено принято. Самообладание −%d." % r.damage)
		_after_accusation_step()
		return
	var res := interrogation.play_card(card)
	match res.kind:
		InterrogationSession.Kind.REVEALED:
			_say("«%s»  [i](совпал тег: %s)[/i]" % [res.suspect_card.text, ", ".join(res.matched_tags)])
		InterrogationSession.Kind.CONTRADICTION:
			_say("[b]Противоречие![/b]")
	_say(res.line)
	for c in res.gained:
		_say("[b]+ %s: %s[/b]" % [GameTypes.card_type_name(c.type), c.title])
	_refresh()


func _leave() -> void:
	EventBus.screen_requested.emit(&"map", {})
