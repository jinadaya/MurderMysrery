extends Control
## Доска Таро — сквозной сюжет поверх дел (CampaignRuntime).
##
##   • письма-вызовы: новые сверху (нажать — прочитать), прочитанные ниже;
##   • найденные нити из всех дел: отметьте 2 и больше и нажмите «Связать»;
##     верная связка раскрывает откровение о злодее, ошибка бесплатна;
##   • откровения — то, что игрок уже знает о Таро;
##   • счёт партии «вы : Таро».
##
## Экран только читает кампанию и вызывает её методы (try_link,
## mark_letter_read); обновляется по EventBus.campaign_changed.

var _reader: RichTextLabel
var _selected: Array[StringName] = []
var _body: Control


func enter(_params: Dictionary) -> void:
	EventBus.campaign_changed.connect(_rebuild)
	var root := UI.margin(16)
	add_child(UI.full_rect(root))
	_body = UI.vbox(12)
	root.add_child(_body)
	_rebuild()


func _rebuild() -> void:
	var camp := GameState.campaign
	UI.clear(_body)
	if camp == null:
		_body.add_child(UI.label("Кампании нет.", 24))
		_body.add_child(UI.button("Меню", func(): EventBus.screen_requested.emit(&"menu", {}), 140))
		return
	var top := UI.hbox()
	top.add_child(UI.label("🂠 %s" % camp.data.title, 28))
	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(sp)
	var score := UI.label("Счёт: вы %d : %d %s" % [camp.score_player(), camp.score_taro(), camp.data.antagonist], 20)
	score.modulate = Color("#c8b4ff")
	top.add_child(score)
	top.add_child(UI.button("Меню", func(): EventBus.screen_requested.emit(&"menu", {}), 120))
	_body.add_child(top)
	if camp.data.intro != "":
		_body.add_child(UI.rich("[i]%s[/i]" % UI.markup(camp.data.intro)))

	var cols := UI.hbox(16)
	cols.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_body.add_child(cols)

	# --- Письма ---
	var letters := _column(cols, "✉ Письма", 1.0)
	for l in camp.pending_letters():
		letters.add_child(UI.button("✉ Новое: " + l.title, func(): _read_letter(l), 0))
	for l in camp.read_letters():
		letters.add_child(UI.button("📜 " + l.title, func(): _show_letter(l), 0))
	if letters.get_child_count() == 1:
		letters.add_child(UI.label("Писем пока нет.", 14))

	# --- Нити ---
	var threads := _column(cols, "🧵 Нити", 1.6)
	var flow := HFlowContainer.new()
	flow.add_theme_constant_override("h_separation", 8)
	flow.add_theme_constant_override("v_separation", 8)
	threads.add_child(flow)
	var found := camp.found_threads()
	for tid in found:
		var view := CardView.new().setup(_thread_card(camp, tid), "")
		view.set_selected(_selected.has(tid))
		view.draggable = false
		view.pressed.connect(func(_c): _toggle(tid))
		flow.add_child(view)
	var missing := camp.data.threads.filter(func(t): return t != null and not found.has(t.id)).size()
	if found.is_empty():
		threads.add_child(UI.label("Нитей пока нет. Ищите карты Таро на местах преступлений.", 14, true))
	if missing > 0:
		threads.add_child(UI.label("Ещё не найдено нитей: %d." % missing, 14))
	var link := UI.button("Связать выбранные нити (%d)" % _selected.size(), _link, 0)
	link.disabled = _selected.size() < 2
	threads.add_child(link)

	# --- Откровения ---
	var revs := _column(cols, "👁 Что известно о %s" % camp.data.antagonist, 1.4)
	for r in camp.found_revelations():
		revs.add_child(UI.rich("[b]%s[/b]\n%s" % [UI.plain(r.title), UI.markup(r.text)]))
	var hidden := camp.data.revelations.size() - camp.found_revelations().size()
	if hidden > 0:
		revs.add_child(UI.label("Нераскрытых откровений: %d." % hidden, 14))

	var rp := UI.panel(Color(0.16, 0.1, 0.2, 0.95))
	_reader = UI.rich()
	rp.add_child(_reader)
	_body.add_child(rp)
	rp.visible = false
	_reader.set_meta("panel", rp)


func _column(parent: Control, title: String, ratio: float) -> VBoxContainer:
	var v := UI.vbox(8)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.size_flags_stretch_ratio = ratio
	v.add_child(UI.label(title, 20))
	parent.add_child(v)
	return v


## Лицо нити для CardView: карта-аркан из ThreadData (или заглушка по id).
func _thread_card(camp: CampaignRuntime, tid: StringName) -> CardData:
	var t := camp.data.find_thread(tid)
	var c := CardData.new()
	c.id = tid
	c.type = GameTypes.CardType.TAROT
	c.title = (t.arcana + "\n" if t != null and t.arcana != "" else "") + (t.title if t != null else String(tid))
	c.description = t.description if t != null else ""
	c.art = t.art if t != null else null
	return c


func _toggle(tid: StringName) -> void:
	if _selected.has(tid):
		_selected.erase(tid)
	else:
		_selected.append(tid)
	_rebuild()
	var t := GameState.campaign.data.find_thread(tid)
	if t != null and _selected.has(tid):
		_say("[b]%s[/b]\n%s" % [UI.plain(t.title), UI.markup(t.description)])


func _link() -> void:
	var camp := GameState.campaign
	var ids := _selected.duplicate()
	_selected.clear()
	var r := camp.try_link(ids)
	GameState.save_campaign()
	# try_link шлёт campaign_changed — экран уже перерисован.
	if r == null:
		_rebuild()
		_say("[i]Нити не сходятся. %s усмехается.[/i]" % camp.data.antagonist)
	else:
		_say("[b]Откровение: %s[/b]\n%s" % [UI.plain(r.title), UI.markup(r.text)])


func _read_letter(l: TaroLetterData) -> void:
	GameState.campaign.mark_letter_read(l.id)
	GameState.save_campaign()
	_show_letter(l)


func _show_letter(l: TaroLetterData) -> void:
	var head := "[b]%s[/b]" % UI.plain(l.title)
	if l.arcana != "":
		head += "  [color=#c8b4ff](в конверте — карта «%s»)[/color]" % l.arcana
	_say(head + "\n\n" + UI.markup(l.text))


func _say(bb: String) -> void:
	_reader.text = bb
	_reader.get_meta("panel").visible = true
