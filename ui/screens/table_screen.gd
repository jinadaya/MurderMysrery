extends Control
## Стол с собеседником: одна сцена для допроса, обвинения и суда.
## params:
##   {"suspect": SuspectData, "mode": &"interrogation", "location": LocationData}
##   {"suspect": SuspectData, "mode": &"accusation"}
##   {"judge": true, "mode": &"accusation"}   — закрыть дело без обвиняемого
##
## Здесь только отображение: правила — в InterrogationSession,
## AccusationSession и DuelRules. Слева — переписка (кто что сказал),
## справа — стол: вопросы и ответы на допросе, версии в финале.

var suspect: SuspectData
var is_accusation := false
var is_judge := false
## Откуда пришли: после разговора вернёмся в эту диораму.
var from_location: LocationData
var interrogation: InterrogationSession
var accusation: AccusationSession

## Допрос: какой ответ оспариваем. Финал: какое звено ломаем / какой пункт
## вашей версии заполняем.
var selected_answer: SuspectCardData
var selected_statement: StoryStatementData
var selected_link := -1

var _meter: Label
var _chat: RichTextLabel
var _board: VBoxContainer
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
		if is_judge:
			_narrate("Вы закрываете дело без обвиняемого. Суд излагает официальную версию — оспорьте её, если она неверна, или согласитесь.")
		else:
			_narrate("Вы обвиняете: %s. Сначала сломайте его версию вечера, потом изложите свою." % suspect.display_name)
		_speak(accusation.begin())
		if accusation.phase == AccusationSession.Phase.VERSION:
			_narrate("Ему нечего возразить — излагайте вашу версию.")
	else:
		interrogation = rt.start_interrogation(suspect)
		_speak(interrogation.begin())
		for sc in interrogation.answers():
			if sc.is_opening():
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
	left.custom_minimum_size = Vector2(380, 0)
	cols.add_child(left)
	var head := UI.hbox(12)
	var portrait := TextureRect.new()
	portrait.custom_minimum_size = Vector2(70, 140)
	portrait.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	portrait.texture = suspect.portrait if suspect.portrait else (suspect.sprite if suspect.sprite else Character3D.make_placeholder(suspect))
	head.add_child(portrait)
	var hv := UI.vbox(6)
	hv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hv.add_child(UI.label(suspect.display_name, 26))
	if suspect.description != "":
		var d := UI.label(suspect.description, 14, true)
		d.modulate.a = 0.7
		hv.add_child(d)
	_meter = UI.label("", 16, true)
	hv.add_child(_meter)
	head.add_child(hv)
	left.add_child(head)

	var chat_panel := UI.panel(Color(0.06, 0.05, 0.08, 0.9), 8)
	chat_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	left.add_child(chat_panel)
	# Переписка сама прокручивается к последней реплике (scroll_following).
	_chat = UI.rich()
	_chat.fit_content = false
	_chat.scroll_active = true
	_chat.scroll_following = true
	_chat.size_flags_vertical = Control.SIZE_EXPAND_FILL
	chat_panel.add_child(_chat)
	left.add_child(UI.button("Уйти" if is_accusation else "Закончить разговор", _leave, 220))

	# Правая колонка: стол и рука.
	var right := UI.vbox(10)
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cols.add_child(right)
	var table := UI.panel(Color(0.25, 0.17, 0.11, 0.95))
	table.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right.add_child(table)
	var tscroll := ScrollContainer.new()
	tscroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	table.add_child(tscroll)
	_board = UI.vbox(8)
	_board.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tscroll.add_child(_board)
	_actions = UI.hbox()
	right.add_child(_actions)
	_hand_label = UI.label("", 16, true)
	right.add_child(_hand_label)
	_hand = HandView.new()
	_hand.card_pressed.connect(_on_card)
	right.add_child(_hand)


# ---------------------------------------------------------------- переписка

## Реплика собеседника (с **жирными** словами).
func _speak(text: String) -> void:
	if text != "":
		_add("[color=#f0d9a0][b]%s:[/b][/color] «%s»" % [suspect.display_name, UI.markup(text.trim_prefix("«").trim_suffix("»"))])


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


func _gained(cards: Array) -> void:
	for c in cards:
		_narrate("Получена карта: %s %s." % [GameTypes.card_type_name(c.type).to_lower(), _q(c)])


## Название карты в кавычках (если их ещё нет).
static func _q(c: CardData) -> String:
	var t := UI.plain(c.title)
	return t if t.begins_with("«") else "«%s»" % t


func _refresh() -> void:
	UI.clear(_board)
	UI.clear(_actions)
	if is_accusation:
		_refresh_accusation()
	else:
		_refresh_interrogation()


static func _dots(v: int, m: int) -> String:
	return "●".repeat(max(0, v)) + "○".repeat(max(0, m - v))


## Панель, по которой можно кликнуть (весь блок — одна кнопка).
func _clickable(p: Control, on_click: Callable) -> void:
	p.mouse_filter = Control.MOUSE_FILTER_STOP
	p.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	p.gui_input.connect(func(ev: InputEvent):
		if ev is InputEventMouseButton and ev.button_index == MOUSE_BUTTON_LEFT and not ev.pressed:
			on_click.call())


static func _pass_mouse(node: Node) -> void:
	for c in node.get_children():
		if c is Control:
			c.mouse_filter = Control.MOUSE_FILTER_PASS if c is RichTextLabel else Control.MOUSE_FILTER_IGNORE
		_pass_mouse(c)


func _section(title: String) -> void:
	var l := UI.label(title, 15)
	l.modulate.a = 0.8
	_board.add_child(l)


# ------------------------------------------------------------------ допрос

func _refresh_interrogation() -> void:
	var s := interrogation
	_meter.text = "Напряжение: %s%s" % [_dots(s.tension(), s.max_tension()), "\nМолчит — нужна новая улика" if s.is_silent() else ""]

	_section("Спросите")
	var qs := s.questions()
	if qs.is_empty():
		_board.add_child(UI.label("Базовые вопросы заданы. Нажимайте на подчёркнутые слова в ответах — это уточнения.", 13, true))
	var qrow := HFlowContainer.new()
	qrow.add_theme_constant_override("h_separation", 8)
	qrow.add_theme_constant_override("v_separation", 8)
	for q in qs:
		var b := UI.button(q.question, ask.bind(q))
		b.disabled = s.is_silent()
		qrow.add_child(b)
	_board.add_child(qrow)

	var closed := s.closed_topics().size()
	if closed > 0:
		_section("Закрытые темы: %d — открывайте их вопросами, подчёркнутыми словами и картами" % closed)
		var crow := HFlowContainer.new()
		crow.add_theme_constant_override("h_separation", 6)
		for i in closed:
			var back := UI.panel(Color(0.2, 0.18, 0.25), 6)
			back.custom_minimum_size = Vector2(40, 56)
			var q := UI.label("?", 22)
			q.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			back.add_child(q)
			crow.add_child(back)
		_board.add_child(crow)
	else:
		_section("Все темы открыты")

	_section("Ответы — нажмите на ответ, чтобы оспорить его картой")
	for sc in s.answers():
		_board.add_child(_answer_view(sc))

	if s.is_silent():
		_hand_label.text = "Собеседник молчит. Найдите новую улику — и он заговорит."
	elif selected_answer != null:
		_hand_label.text = "Чем оспорить ответ «%s»?" % _short(UI.plain(selected_answer.text))
		_actions.add_child(UI.button("Отмена", select_answer.bind(selected_answer), 140))
	else:
		_hand_label.text = "Выберите ответ, чтобы оспорить его картой. Ложь, накрытая уликой, даёт Противоречие."
	_hand.show_cards(s.challenge_cards())
	var sel := selected_answer
	_hand.set_disabled_fn(func(c): return s.is_silent() or sel == null or s.was_tried(sel, c))


func _answer_view(sc: SuspectCardData) -> Control:
	var s := interrogation
	var contradicted := s.is_contradicted(sc)
	var sel := sc == selected_answer
	var p := UI.panel(Color(0.95, 0.88, 0.65) if sel else Color(0.9, 0.86, 0.75), 8)
	var v := UI.vbox(2)
	p.add_child(v)
	var q := sc.question if sc.question != "" else ("↳ " + sc.keyword if sc.keyword != "" else "")
	if q != "" or contradicted:
		var head := UI.label(("ЛОЖЬ РАСКРЫТА · " if contradicted else "") + q, 12, true)
		head.add_theme_color_override("font_color", Color(0.65, 0.2, 0.15) if contradicted else Color(0.35, 0.3, 0.25))
		v.add_child(head)
	var links := {}
	var extra: Array[SuspectCardData] = []
	for f in s.follow_ups(sc):
		var key := f.keyword.to_lower()
		links[key] = String(f.id)
		if not ("**%s**" % key) in sc.text.to_lower():
			extra.append(f)
	var t := UI.rich(UI.markup_links(sc.text, links, true))
	t.add_theme_color_override("default_color", Color(0.15, 0.1, 0.1))
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	t.meta_clicked.connect(_on_meta)
	v.add_child(t)
	for f in extra:
		var l := UI.rich("↳ [url=%s][b][color=%s][u]%s[/u][/color][/b][/url]" % [f.id, UI.LINK_COLOR_LIGHT, f.keyword])
		l.meta_clicked.connect(_on_meta)
		v.add_child(l)
	_pass_mouse(p)
	_clickable(p, select_answer.bind(sc))
	return p


static func _short(t: String) -> String:
	return t if t.length() <= 60 else t.substr(0, 57) + "…"


func _on_meta(meta) -> void:
	var sc := suspect.find_card(StringName(str(meta)))
	if sc != null:
		ask(sc)


## Задать вопрос или уточнение.
func ask(sc: SuspectCardData) -> void:
	_you(sc.question if sc.question != "" else "«%s?»" % sc.keyword.capitalize())
	var r := interrogation.ask(sc)
	_speak(r.line)
	_gained(r.gained)
	_refresh()


func select_answer(sc: SuspectCardData) -> void:
	if interrogation.is_contradicted(sc):
		_narrate("Эта ложь уже раскрыта.")
		return
	selected_answer = null if selected_answer == sc else sc
	_refresh()


func _challenge(card: CardData) -> void:
	var sc := selected_answer
	if sc == null:
		_narrate("Сначала выберите ответ, который хотите оспорить.")
		return
	_you("кладёте %s против слов «%s»." % [_q(card), _short(UI.plain(sc.text))])
	var res := interrogation.challenge(sc, card)
	match res.kind:
		InterrogationSession.Kind.CONTRADICTION:
			_speak(res.line)
			_narrate("Улика противоречит его словам — получено Противоречие.")
			for f in res.revealed:
				_speak(f.text)
		InterrogationSession.Kind.FOLLOW_UP:
			_speak(res.line)
		InterrogationSession.Kind.MISS:
			_speak(res.line)
			_narrate("Собеседник замолчал. Найдите новую улику." if res.became_silent else "Это его не смутило. Напряжение растёт.")
		_:
			_speak(res.line)
	_gained(res.gained)
	selected_answer = null
	_refresh()


# -------------------------------------------------------------------- финал

func _refresh_accusation() -> void:
	var a := accusation
	var rt := GameState.runtime
	_meter.text = "Ваша убедительность: %s" % _dots(a.conviction, rt.mode.player_conviction)

	# Когда защита рухнула, «ваша версия» важнее — она наверху.
	if a.phase == AccusationSession.Phase.VERSION or (a.is_finished() and not a.placed.is_empty()):
		_section("Ваша версия")
		var vrow := HBoxContainer.new()
		vrow.add_theme_constant_override("separation", 8)
		for link in a.links():
			vrow.add_child(_link_view(link))
		_board.add_child(vrow)

	_section("Официальная версия суда" if is_judge else "Версия обвиняемого")
	var row := HFlowContainer.new()
	row.add_theme_constant_override("h_separation", 8)
	row.add_theme_constant_override("v_separation", 8)
	for i in a.current.size():
		row.add_child(_statement_view(i))
	_board.add_child(row)

	if a.is_finished():
		_hand.show_cards([])
		_hand_label.text = ""
		_actions.add_child(UI.button("На карту", func(): EventBus.screen_requested.emit(&"map", {}), 200))
		return

	if a.phase == AccusationSession.Phase.STORY:
		if selected_statement != null:
			_hand_label.text = "Чем сломать «%s»?" % _short(UI.plain(selected_statement.text))
		else:
			_hand_label.text = "Выберите звено версии и положите карту, которая его опровергает. Правду сломать нельзя — каждая ошибка стоит убедительности."
		_hand.show_cards(a.attack_cards())
		var sel := selected_statement
		_hand.set_disabled_fn(func(c): return sel == null or a.was_tried(sel, c))
		if a.accepts_accident():
			_actions.add_child(UI.button("Согласиться: несчастный случай", _withdraw, 300))
		else:
			_actions.add_child(UI.button("Отозвать обвинение", _withdraw, 240))
	else:
		if selected_link < 0 or not a.can_change(selected_link):
			selected_link = _first_free_link()
		if selected_link >= 0:
			_hand_label.text = _link_prompt(selected_link)
			_hand.show_cards(a.cards_for_link(selected_link))
			if a.placed.has(selected_link):
				_hand.set_selected(a.placed[selected_link].id)
		else:
			_hand_label.text = ""
			_hand.show_cards([])
		var present := UI.button("Предъявить обвинение", _present, 260)
		present.disabled = not a.is_version_complete()
		_actions.add_child(present)
		if a.presentations > 0:
			_actions.add_child(UI.label("Можно заменить один пункт.", 15))


func _statement_view(i: int) -> Control:
	var a := accusation
	var st: StoryStatementData = a.current[i]
	var broken := a.broken_slots.has(i)
	var sel := st == selected_statement
	var col := Color(0.35, 0.33, 0.3) if st.irrelevant else (Color(0.55, 0.25, 0.2) if broken else (Color(0.95, 0.88, 0.65) if sel else Color(0.9, 0.86, 0.75)))
	var p := UI.panel(col, 8)
	p.custom_minimum_size = Vector2(180, 100)
	var v := UI.vbox(3)
	p.add_child(v)
	var head := UI.label(st.time if st.time != "" else "—", 18)
	head.add_theme_color_override("font_color", Color(0.25, 0.18, 0.12) if not (broken or st.irrelevant) else Color(0.95, 0.9, 0.85))
	v.add_child(head)
	for old in a.history[i]:
		var o := UI.rich("[s]%s[/s]" % UI.plain(old.text))
		o.add_theme_color_override("default_color", Color(1, 0.9, 0.85, 0.6) if broken else Color(0.4, 0.3, 0.25, 0.8))
		o.custom_minimum_size = Vector2(170, 0)
		v.add_child(o)
	var t := UI.rich(UI.markup(st.text, not (broken or st.irrelevant)))
	t.custom_minimum_size = Vector2(170, 0)
	t.add_theme_color_override("default_color", Color(0.95, 0.9, 0.85) if (broken or st.irrelevant) else Color(0.15, 0.1, 0.1))
	v.add_child(t)
	var note := ""
	if broken:
		note = "СЛОМАНО"
	elif st.irrelevant:
		note = "к делу не относится"
	elif a.hint_for(st) != "":
		note = "Подсказка: " + a.hint_for(st)
	if note != "":
		var n := UI.label(note, 12, true)
		n.add_theme_color_override("font_color", Color(1, 0.85, 0.6) if (broken or st.irrelevant) else Color(0.4, 0.3, 0.2))
		v.add_child(n)
	_pass_mouse(p)
	_clickable(p, select_statement.bind(st))
	return p


func _link_view(link: int) -> Control:
	var a := accusation
	var box := UI.vbox(2)
	var cur := link == selected_link and not a.is_finished()
	box.add_child(UI.label(("▶ " if cur else "") + GameTypes.chain_link_name(link), 14))
	if a.placed.has(link):
		var cv := CardView.new().setup(a.placed[link])
		cv.draggable = false
		cv.set_selected(cur)
		cv.pressed.connect(func(_c): select_link(link))
		box.add_child(cv)
	else:
		var empty := UI.panel(Color(1, 0.85, 0.3, 0.2) if cur else Color(0, 0, 0, 0.3), 8)
		empty.custom_minimum_size = CardView.SIZE
		_clickable(empty, select_link.bind(link))
		box.add_child(empty)
	return box


## Что класть в пункт вашей версии.
static func _link_prompt(link: int) -> String:
	match link:
		GameTypes.ChainLink.TIME:
			return "Пункт «Время»: когда преступник сделал своё дело? Положите карту времени."
		GameTypes.ChainLink.WEAPON:
			return "Пункт «Орудие»: чем убили? Нашли сам предмет — кладите его, не нашли — улику, которая на него указывает."
	return "Пункт «%s»: выберите карту." % GameTypes.chain_link_name(link)


func _first_free_link() -> int:
	for l in accusation.links():
		if not accusation.placed.has(l) and accusation.can_change(l):
			return l
	for l in accusation.links():
		if accusation.can_change(l):
			return l
	return -1


func select_statement(st: StoryStatementData) -> void:
	if accusation.phase != AccusationSession.Phase.STORY or accusation.is_finished():
		return
	if st.irrelevant:
		_narrate("Это к делу не относится.")
		return
	if accusation.is_broken(st):
		return
	selected_statement = null if selected_statement == st else st
	_refresh()


func select_link(link: int) -> void:
	if not accusation.can_change(link):
		_narrate("Этот пункт уже не изменить.")
		return
	selected_link = link
	_refresh()


func _withdraw() -> void:
	_you("соглашаетесь с версией суда." if accusation.accepts_accident() else "отзываете обвинение.")
	accusation.withdraw()
	_after_finish()


func _attack(card: CardData) -> void:
	var a := accusation
	var st := selected_statement
	if st == null:
		_narrate("Сначала выберите звено версии.")
		return
	var r := a.attack(st, card)
	if not r.ok:
		_narrate(r.error)
		return
	_you("%s — против «%s»." % [_q(card), _short(UI.plain(st.text))])
	if r.broken:
		_speak(r.line)
		if r.retreated:
			var now: StoryStatementData = st
			for i in a.history.size():
				if a.history[i].has(st):
					now = a.current[i]
			_narrate("Звено сломано, но он отступает на новую версию.")
			_speak(now.text)
		else:
			_narrate("Звено сломано!")
		if r.defense_collapsed:
			_narrate("Его защита рухнула. Теперь изложите свою версию: мотив, место, время, орудие.")
	else:
		_speak(r.line)
		_narrate("Это правда — не сломать. Убедительность −1.")
	selected_statement = null
	_after_finish()


func _place(card: CardData) -> void:
	var r := accusation.place(selected_link, card)
	if not r.ok:
		_narrate(r.error)
		return
	selected_link = _first_free_link() if accusation.presentations == 0 else selected_link
	_refresh()


func _present() -> void:
	var a := accusation
	var parts: PackedStringArray = []
	for l in a.links():
		parts.append("%s — %s" % [GameTypes.chain_link_name(l), _q(a.placed[l])])
	_you("излагаете версию: " + "; ".join(parts) + ".")
	var r := a.present()
	if not r.ok:
		_narrate(r.error)
		return
	_narrate("Совпало пунктов: %d из %d." % [r.correct, a.links().size()])
	if r.partial_confession and r.corrected_link >= 0:
		var right := a.right_card_for(r.corrected_link)
		_narrate("Он раскалывается и рассказывает, как всё было. Вы ошиблись в пункте «%s»%s." % [
			GameTypes.chain_link_name(r.corrected_link), (": на самом деле — %s" % _q(right)) if right else ""])
	elif r.can_fix:
		_speak(r.line)
		_narrate("Он держится. Один пункт неверен — замените одну карту и предъявите снова.")
		selected_link = -1
	_after_finish()


func _after_finish() -> void:
	var a := accusation
	if a.is_finished():
		_speak(a.final_line)
		match a.status:
			AccusationSession.Status.CONFESSION:
				_narrate("Суд принял вашу версию. Дело закрыто." if is_judge else "Признание! Дело раскрыто.")
			AccusationSession.Status.RETURNED:
				_narrate("Суд не принимает несчастный случай: кто-то помог этому случаю. Дело возвращено на дорасследование."
					if GameState.runtime.state.case_outcome == "" else "Суд не принимает несчастный случай. Дело закрыто — провал.")
			_:
				if a.accepts_accident():
					_narrate("Дело закрыто как несчастный случай.")
				else:
					_narrate("Обвинение провалено.")
					if GameState.runtime.accusation_attempts_left() > 0:
						_narrate("Можно попробовать ещё раз, но карты, выложенные в вашу версию, сгорели.")
	_refresh()


# -------------------------------------------------------------------- ходы

func _on_card(card: CardData) -> void:
	if not is_accusation:
		_challenge(card)
	elif accusation.phase == AccusationSession.Phase.STORY:
		_attack(card)
	else:
		_place(card)


func _leave() -> void:
	if GameState.runtime.is_case_lost():
		EventBus.screen_requested.emit(&"game_over", {})
	elif from_location != null:
		EventBus.screen_requested.emit(&"diorama", {"location": from_location})
	else:
		EventBus.screen_requested.emit(&"map", {})
