extends Control
## Редактор дел. Открыть сцену tools/case_editor/case_editor.tscn и нажать F6
## (или «Запустить текущую сцену»). Подробно — docs/case_editor.md.
##
## Слева — дерево дела: общее, правда и хронология, карты, локации с
## объектами, персонажи с вопросами и версией. Справа — форма выбранного.
## Внизу — отчёт проверки. Файл дела — case.json (см. core/io/case_json.gd).

const Labels := preload("res://tools/case_editor/field_labels.gd")
const Form := preload("res://tools/case_editor/resource_form.gd")
const CASES_DIR := "res://content/cases/"
const MODES := ["res://content/modes/normal.tres", "res://content/modes/sherlock.tres"]

var case_data: CaseData
var cards: Array[CardData] = []
var suspects: Array[SuspectData] = []
var locations: Array[LocationData] = []
var notes := {}
var file_path := ""
var dirty := false

var _tree: Tree
var _form_host: VBoxContainer
var _scroll: ScrollContainer
var _report: RichTextLabel
var _status: Label
var _title: Label
var _add_menu: MenuButton
var _file_dialog: FileDialog
var _selected_meta = null
var _items := {} # ресурс -> TreeItem


func _ready() -> void:
	var w := get_window()
	if w != null:
		# Редактор — окно для компьютера: без растягивания под 1280x720 игры.
		w.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
		if not w.mode in [Window.MODE_MAXIMIZED, Window.MODE_FULLSCREEN]:
			w.size = Vector2i(1500, 920)
			w.move_to_center()
		w.title = "Редактор дел"
	theme = load("res://ui/theme/main_theme.tres") if ResourceLoader.exists("res://ui/theme/main_theme.tres") else null
	_build_ui()
	new_case()


# ================================================================ интерфейс

func _build_ui() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	var bg := ColorRect.new()
	bg.color = Color(0.11, 0.1, 0.13)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	var root := VBoxContainer.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_theme_constant_override("separation", 6)
	add_child(root)

	var bar := HBoxContainer.new()
	root.add_child(bar)
	for spec in [["Новое", new_case], ["Открыть…", _open_dialog], ["Сохранить", save],
			["Сохранить как…", _save_as_dialog], ["|", null], ["✔ Проверить", run_checks],
			["▶ Играть", play]]:
		if spec[0] == "|":
			bar.add_child(VSeparator.new())
			continue
		var b := Button.new()
		b.text = spec[0]
		b.pressed.connect(spec[1])
		bar.add_child(b)
	_title = Label.new()
	_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_title.clip_text = true
	bar.add_child(_title)

	var split := HSplitContainer.new()
	split.size_flags_vertical = Control.SIZE_EXPAND_FILL
	split.split_offset = 330
	root.add_child(split)

	var left := VBoxContainer.new()
	left.custom_minimum_size.x = 300
	split.add_child(left)
	var tools := HBoxContainer.new()
	left.add_child(tools)
	_add_menu = MenuButton.new()
	_add_menu.text = "＋ Добавить"
	_add_menu.flat = false
	_add_menu.get_popup().id_pressed.connect(_on_add)
	_add_menu.about_to_popup.connect(_fill_add_menu)
	tools.add_child(_add_menu)
	var dup := Button.new()
	dup.text = "Копия"
	dup.tooltip_text = "Сделать копию выбранного"
	dup.pressed.connect(_duplicate_selected)
	tools.add_child(dup)
	var del := Button.new()
	del.text = "Удалить"
	del.pressed.connect(_delete_selected)
	tools.add_child(del)
	_tree = Tree.new()
	_tree.hide_root = true
	_tree.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_tree.item_selected.connect(_on_tree_selected)
	left.add_child(_tree)

	_scroll = ScrollContainer.new()
	_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	split.add_child(_scroll)
	var margin := MarginContainer.new()
	margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 10)
	_scroll.add_child(margin)
	_form_host = VBoxContainer.new()
	_form_host.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	margin.add_child(_form_host)

	_status = Label.new()
	_status.add_theme_color_override("font_color", Color(0.7, 0.85, 1.0))
	_status.clip_text = true
	root.add_child(_status)
	# Отчёт проверки показывается справа, вместо формы (пункт «Результат проверки»).
	_report = RichTextLabel.new()
	_report.bbcode_enabled = true
	_report.selection_enabled = true
	_report.fit_content = true
	_report.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_report.text = "Нажмите «✔ Проверить», чтобы найти ошибки и проверить, что дело решается в обоих режимах."

	_file_dialog = FileDialog.new()
	_file_dialog.access = FileDialog.ACCESS_FILESYSTEM
	_file_dialog.use_native_dialog = false
	_file_dialog.size = Vector2i(900, 600)
	add_child(_file_dialog)


func status(msg: String) -> void:
	_status.text = msg


func _update_title() -> void:
	_title.text = "%s%s — %s" % ["● " if dirty else "", case_data.title if case_data.title != "" else String(case_data.id),
		file_path if file_path != "" else "не сохранено"]


# ================================================================ дерево

func _rebuild_tree() -> void:
	_tree.clear()
	_items.clear()
	var root := _tree.create_item()
	_item(root, "📁 Дело: общее и решение", case_data)
	_item(root, "✔ Результат проверки", "report")
	_item(root, "🕰 Правда и хронология", "notes")
	var cards_root := _item(root, "🃏 Карты (%d)" % cards.size(), "cards")
	var by_type := {}
	for c in cards:
		if not by_type.has(c.type):
			by_type[c.type] = []
		by_type[c.type].append(c)
	var types := by_type.keys()
	types.sort()
	for t in types:
		var g := _item(cards_root, GameTypes.card_type_name(t), "cards")
		g.set_custom_color(0, Color(0.75, 0.75, 0.6))
		for c in by_type[t]:
			_item(g, ref_title(c), c)
	var loc_root := _item(root, "🏠 Локации (%d)" % locations.size(), "locations")
	for l in locations:
		var li := _item(loc_root, ref_title(l), l)
		for i in l.inspectables:
			if i != null:
				_item(li, "🔍 %s" % _insp_title(i), i)
	var sus_root := _item(root, "🧑 Персонажи (%d)" % suspects.size(), "suspects")
	for s in suspects:
		var si := _item(sus_root, ref_title(s) + (" (судья)" if s == case_data.judge else "") + (" — убийца" if s == case_data.culprit else ""), s)
		_add_answers(si, s, &"")
		var st := _item(si, "⚖ Версия для финала (%d)" % s.story.size(), ["story", s])
		st.set_custom_color(0, Color(0.9, 0.7, 0.5))
	if _selected_meta != null and _items.has(_key(_selected_meta)):
		var it: TreeItem = _items[_key(_selected_meta)]
		it.select(0)
		_tree.scroll_to_item(it)


func _add_answers(parent_item: TreeItem, s: SuspectData, parent_id: StringName) -> void:
	for sc in s.hand:
		if sc == null or sc.parent != parent_id:
			continue
		var it := _item(parent_item, _answer_title(sc), ["answer", s, sc])
		if sc.is_lie():
			it.set_custom_color(0, Color(1.0, 0.55, 0.5))
		elif sc.opened_by_contradiction:
			it.set_custom_color(0, Color(0.75, 0.6, 1.0))
		if sc.id != &"":
			_add_answers(it, s, sc.id)


func _item(parent: TreeItem, text: String, meta) -> TreeItem:
	var it := _tree.create_item(parent)
	it.set_text(0, text)
	it.set_metadata(0, meta)
	_items[_key(meta)] = it
	return it


func _key(meta):
	if meta is Array:
		return meta[meta.size() - 1] if meta[0] == "answer" else "story:%d" % meta[1].get_instance_id()
	return meta


func _answer_title(sc: SuspectCardData) -> String:
	var mark := "❓ "
	if sc.parent != &"":
		mark = "↳ «%s» " % sc.keyword if sc.keyword != "" else "↳ "
		if sc.opened_by_contradiction:
			mark = "🔒 "
	elif sc.question == "":
		mark = "💬 "
	var head := sc.question if sc.question != "" else sc.text.replace("**", "")
	if not sc.conditions.is_empty():
		mark += "⏳"
	if sc.starts_hidden:
		mark += "👁"
	return "%s%s%s" % [mark, head.left(46), " [ЛОЖЬ]" if sc.is_lie() else ""]


func _insp_title(i: InspectableData) -> String:
	return "%s (%s)" % [i.title, i.id] if i.title != "" else String(i.id)


func _on_tree_selected() -> void:
	var it := _tree.get_selected()
	if it == null:
		return
	_selected_meta = it.get_metadata(0)
	_show_form(_selected_meta)


func _clear_form() -> void:
	for ch in _form_host.get_children():
		_form_host.remove_child(ch)
		if ch != _report:
			ch.queue_free()


func _heading(text: String, sub := "") -> void:
	var h := Label.new()
	h.text = text
	h.add_theme_font_size_override("font_size", 22)
	_form_host.add_child(h)
	if sub != "":
		var l := Label.new()
		l.text = sub
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.add_theme_color_override("font_color", Color(0.7, 0.7, 0.75))
		_form_host.add_child(l)
	_form_host.add_child(HSeparator.new())


func _add_form(res: Resource, skip: Array = []) -> void:
	var f = Form.new()
	f.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	f.setup(res, self, skip)
	_form_host.add_child(f)


func _show_form(meta) -> void:
	_clear_form()
	_scroll.scroll_vertical = 0
	if meta is CaseData:
		_heading("Дело", "Брифинг, колода, убийца и верная «ваша версия». Локации и персонажей добавляйте в дереве слева.")
		_add_form(meta, ["locations", "suspects"])
	elif meta is String and meta == "report":
		_heading("Результат проверки", "Ошибки данных, жирные слова и решаемость в обоих режимах. Робот-сыщик проходит дело на настоящем движке игры: пробует все рецепты, допрашивает всех, накрывает ложь, а потом проверяет финал.")
		if _report.get_parent() != null:
			_report.get_parent().remove_child(_report)
		_form_host.add_child(_report)
	elif meta is String and meta == "notes":
		_heading("Правда и хронология", "Что случилось на самом деле. Игрок этого не видит: это ваша шпаргалка, по ней удобно сверять показания и версии.")
		_notes_form()
	elif meta is String:
		_heading({"cards": "Карты", "locations": "Локации", "suspects": "Персонажи"}[meta],
			"Выберите элемент в дереве или нажмите «＋ Добавить».")
	elif meta is CardData:
		_heading("Карта «%s»" % meta.title, _card_uses(meta))
		_add_form(meta)
	elif meta is LocationData:
		_heading("Локация «%s»" % meta.title, "Объекты локации — в дереве под ней. Без сцены диорамы игра соберёт комнату-заглушку сама.")
		_add_form(meta, ["inspectables"])
	elif meta is InspectableData:
		_heading("Объект «%s»" % meta.title, "Слоты: например Действие + Инструмент. Рецепт: что положить в каждый слот и что из этого выйдет. Частичный рецепт — почти верная комбинация.")
		_add_form(meta)
	elif meta is SuspectData:
		_heading(meta.display_name, "Вопросы и ответы — в дереве под персонажем: ❓ базовый вопрос, 💬 говорит сам, ↳ уточнение по жирному слову, 🔒 секретная правда после Противоречия, ⏳ тема появляется по условию (например, нашли письмо), [ЛОЖЬ] — можно накрыть уликой.")
		_add_form(meta, ["hand", "story"])
	elif meta is Array and meta[0] == "answer":
		var sc: SuspectCardData = meta[2]
		_heading("%s: ответ" % meta[1].display_name,
			"Базовая тема: пустое «Уточнение к ответу» + вопрос игрока.\n" +
			"Динамическая тема («спросить про письмо»): добавьте в «Условия» → «Есть карта» → письмо.\n" +
			"Закрытая карта-тема: уточнение с «Жирным словом» = слово из текста родителя, обведённое **так**.\n" +
			"Противоречие (секрет): ответ-ложь + «Ложь накрывают карты» + «Карта Противоречия».")
		_add_form(sc)
		_bold_hint(meta[1], sc)
	elif meta is Array and meta[0] == "story":
		var s: SuspectData = meta[1]
		_heading("%s: версия для финала" % s.display_name,
			"Его история вечера по времени. Ложь ломается картами; «Запасная версия» — куда он отступит. У невиновного вся версия — правда.")
		var skip := []
		for p in s.get_property_list():
			if CaseJson._is_data_prop(p) and p.name != "story":
				skip.append(p.name)
		_add_form(s, skip)


func _bold_hint(s: SuspectData, sc: SuspectCardData) -> void:
	var words := bold_words(sc.text)
	if words.is_empty():
		return
	var used := []
	for c in s.hand:
		if c != null and c.parent == sc.id and c.keyword != "":
			used.append(c.keyword)
	var parts: PackedStringArray = []
	for w in words:
		parts.append(("✔ " if used.has(w) else "○ ") + w)
	var l := Label.new()
	l.text = "Жирные слова в ответе: " + "   ".join(parts) + "\n✔ — есть уточнение, ○ — просто подсказка (уточнение можно добавить: ＋ Добавить → Уточнение)."
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.add_theme_color_override("font_color", Color(0.85, 0.8, 0.6))
	_form_host.add_child(HSeparator.new())
	_form_host.add_child(l)


static func bold_words(text: String) -> Array:
	var out := []
	var re := RegEx.create_from_string("\\*\\*(.+?)\\*\\*")
	for m in re.search_all(text):
		out.append(m.get_string(1))
	return out


func _card_uses(c: CardData) -> String:
	var n := _count_refs(c)
	return "Используется в деле: %d раз(а)." % n if n > 0 else "Пока нигде не используется — добавьте её в рецепт, ответ или решение."


# ------------------------------------------------------------ правда и хронология

func _notes_form() -> void:
	var l := Label.new()
	l.text = "Что произошло на самом деле"
	_form_host.add_child(l)
	var te := TextEdit.new()
	te.text = notes.get("truth", "")
	te.custom_minimum_size.y = 160
	te.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
	te.text_changed.connect(func():
		notes["truth"] = te.text
		_mark_dirty())
	_form_host.add_child(te)
	var l2 := Label.new()
	l2.text = "Хронология: время — кто — что делал (правда)"
	_form_host.add_child(l2)
	var list := VBoxContainer.new()
	_form_host.add_child(list)
	_fill_timeline(list)


func _fill_timeline(list: VBoxContainer) -> void:
	for ch in list.get_children():
		list.remove_child(ch)
		ch.queue_free()
	if not notes.has("timeline"):
		notes["timeline"] = []
	var tl: Array = notes["timeline"]
	for i in tl.size():
		var row := HBoxContainer.new()
		var e: Dictionary = tl[i]
		for spec in [["time", 80, "18:00"], ["who", 160, "кто"], ["what", 0, "что делал"]]:
			var le := LineEdit.new()
			le.text = str(e.get(spec[0], ""))
			le.placeholder_text = spec[2]
			if spec[1] > 0:
				le.custom_minimum_size.x = spec[1]
			else:
				le.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			le.text_changed.connect(func(t):
				e[spec[0]] = t
				_mark_dirty())
			row.add_child(le)
		var del := Button.new()
		del.text = "✕"
		del.pressed.connect(func():
			tl.remove_at(i)
			_mark_dirty()
			_fill_timeline(list))
		row.add_child(del)
		list.add_child(row)
	var add := Button.new()
	add.text = "＋ строка"
	add.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	add.pressed.connect(func():
		tl.append({"time": "", "who": "", "what": ""})
		tl.sort_custom(func(a, b): return str(a.time) < str(b.time) if a.time != "" and b.time != "" else false)
		_mark_dirty()
		_fill_timeline(list))
	list.add_child(add)


# ================================================================ для форм (ctx)

func ref_items(cls: StringName) -> Array:
	match cls:
		&"CardData": return cards
		&"SuspectData": return suspects
		&"LocationData": return locations
	return []


func ref_title(r) -> String:
	if r is CardData:
		return "%s (%s)" % [r.title, r.id] if r.title != "" else String(r.id)
	if r is SuspectData:
		return "%s (%s)" % [r.display_name, r.id] if r.display_name != "" else String(r.id)
	if r is LocationData:
		return "%s (%s)" % [r.title, r.id] if r.title != "" else String(r.id)
	return str(r)


func create_card(type := GameTypes.CardType.EVIDENCE, id_hint := "ev_new", title := "Новая карта") -> CardData:
	var c := CardData.new()
	c.id = StringName(_unique_id(id_hint, cards.map(func(x): return String(x.id))))
	c.title = title
	c.type = type
	cards.append(c)
	_selected_meta = _selected_meta
	_mark_dirty()
	call_deferred("_rebuild_tree")
	status("Создана карта %s — заполните её в разделе «Карты»." % c.id)
	return c


## Подсказки для полей-строк (id объектов, флаги, жирные слова...).
func suggest(kind: String, res: Resource) -> Array:
	var out := []
	match kind:
		"inspectable":
			for l in locations:
				for i in l.inspectables:
					if i != null:
						out.append([i.id, "%s — %s" % [i.id, i.title]])
		"location":
			for l in locations:
				out.append([l.id, ref_title(l)])
		"suspect":
			for s in suspects:
				out.append([s.id, ref_title(s)])
		"card":
			for c in cards:
				out.append([c.id, ref_title(c)])
		"answer_same":
			var owner := _owner_of(res)
			if owner != null:
				for sc in owner.hand:
					if sc != null and sc != res:
						out.append([sc.id, "%s — %s" % [sc.id, _answer_title(sc)]])
		"answer_of":
			var s := _find_suspect(res.get("suspect_id"))
			if s != null:
				for sc in s.hand:
					if sc != null:
						out.append([sc.id, "%s — %s" % [sc.id, _answer_title(sc)]])
		"recipe_of":
			var insp := _find_insp(res.get("inspectable_id"))
			if insp != null:
				for r in insp.recipes:
					if r != null:
						out.append([r.id, String(r.id)])
		"bold_of_parent":
			var owner := _owner_of(res)
			if owner != null and res is SuspectCardData:
				var p := owner.find_card(res.parent)
				if p != null:
					for w in bold_words(p.text):
						out.append([w, w])
		"trigger":
			var list: Array = Labels.HINT_TRIGGERS if res is HintData else Labels.DIALOGUE_TRIGGERS
			for t in list:
				out.append([t, t])
		"flag":
			var seen := {}
			var collect := func(r):
				if "flag" in r and r.flag != &"":
					seen[r.flag] = true
			_walk(case_data, collect, {})
			for f in case_data.starting_flags:
				seen[f] = true
			for f in seen:
				out.append([f, String(f)])
	return out


func on_changed(res: Resource, field: String, structural: bool) -> void:
	_mark_dirty()
	if field in ["id", "title", "display_name", "question", "text", "keyword", "kind", "type", "parent",
			"opened_by_contradiction", "conditions", "starts_hidden", "story"]:
		_refresh_tree_text(res, field)


func _refresh_tree_text(res: Resource, field: String) -> void:
	# Структура меняется (родитель, тип карты, судья/убийца) — дерево целиком.
	if field in ["parent", "type", "story"] or res is CaseData:
		call_deferred("_rebuild_tree")
		return
	var it: TreeItem = _items.get(res)
	if it == null:
		return
	if res is SuspectCardData:
		it.set_text(0, _answer_title(res))
	elif res is InspectableData:
		it.set_text(0, "🔍 " + _insp_title(res))
	else:
		it.set_text(0, ref_title(res))


func _mark_dirty() -> void:
	dirty = true
	_update_title()


# ================================================================ добавление

const ADD_ITEMS := {
	0: "Карта: улика", 1: "Карта: показание", 2: "Карта: противоречие", 3: "Карта: предмет",
	4: "Карта: знание", 5: "Карта: действие", 6: "Карта Таро (аркан, нить кампании)", 10: "Локация", 11: "Объект в локации",
	20: "Персонаж", 21: "Базовый вопрос персонажу", 22: "Уточнение к выбранному ответу",
	23: "Звено версии для финала",
}


func _fill_add_menu() -> void:
	var pm := _add_menu.get_popup()
	pm.clear()
	for id in ADD_ITEMS:
		if id in [10, 20]:
			pm.add_separator()
		pm.add_item(ADD_ITEMS[id], id)
	pm.set_item_disabled(pm.get_item_index(11), _sel_location() == null)
	pm.set_item_disabled(pm.get_item_index(21), _sel_suspect() == null)
	pm.set_item_disabled(pm.get_item_index(22), not (_selected_meta is Array and _selected_meta[0] == "answer"))
	pm.set_item_disabled(pm.get_item_index(23), _sel_suspect() == null)


func _on_add(id: int) -> void:
	var T := GameTypes.CardType
	match id:
		0: _select(create_card(T.EVIDENCE, "ev_new", "Новая улика"))
		1: _select(create_card(T.TESTIMONY, "t_new", "«Новое показание»"))
		2: _select(create_card(T.CONTRADICTION, "c_new", "Новое противоречие"))
		3: _select(create_card(T.ITEM, "item_new", "Новый предмет"))
		4: _select(create_card(T.KNOWLEDGE, "know_new", "Новое знание"))
		5: _select(create_card(T.ACTION, "act_new", "Новое действие"))
		6:
			var tc := create_card(T.TAROT, "tarot_new", "Карта Таро")
			tc.campaign_thread = StringName(String(tc.id).trim_prefix("tarot_"))
			tc.description = "Аркан, оставленный на месте. Таро снова здесь."
			_select(tc)
		10:
			var l := LocationData.new()
			l.id = StringName(_unique_id("room", locations.map(func(x): return String(x.id))))
			l.title = "Новая локация"
			l.place_card = create_card(T.PLACE, "pl_" + String(l.id), l.title)
			locations.append(l)
			case_data.locations.append(l)
			_select(l)
		11:
			var l := _sel_location()
			var i := InspectableData.new()
			var all := []
			for x in locations:
				for y in x.inspectables:
					all.append(String(y.id))
			i.id = StringName(_unique_id("object", all))
			i.title = "Новый объект"
			var a := SlotDefinition.new()
			a.kind = GameTypes.SlotKind.ACTION
			var b := SlotDefinition.new()
			b.kind = GameTypes.SlotKind.TOOL
			i.slots.assign([a, b])
			l.inspectables.append(i)
			_select(i)
		20:
			_select(_new_suspect())
		21, 22:
			var s := _sel_suspect()
			var sc := SuspectCardData.new()
			sc.id = StringName(_unique_id("q", s.hand.map(func(x): return String(x.id))))
			if id == 21:
				sc.question = "Новый вопрос?"
				sc.text = "Ответ. Выделите **ключевое слово** звёздочками."
			else:
				var parent: SuspectCardData = _selected_meta[2]
				sc.parent = parent.id
				var words := bold_words(parent.text)
				sc.keyword = words[0] if not words.is_empty() else ""
				sc.text = "Уточнение."
			s.hand.append(sc)
			_select(["answer", s, sc])
		23:
			var s := _sel_suspect()
			var st := StoryStatementData.new()
			st.id = StringName(_unique_id("s", s.story.map(func(x): return String(x.id))))
			st.time = "00:00"
			st.text = "Что он утверждает."
			s.story.append(st)
			_select(["story", s])
	_mark_dirty()


func _new_suspect() -> SuspectData:
	var s := SuspectData.new()
	s.id = StringName(_unique_id("person", suspects.map(func(x): return String(x.id))))
	s.display_name = "Новый персонаж"
	s.person_card = create_card(GameTypes.CardType.PERSON, "p_" + String(s.id), s.display_name)
	s.dialogue = DialogueData.new()
	for spec in [["greeting", "Что вам нужно?"], ["miss", "И что?"], ["repeat", "Я уже ответил."],
			["silent", "Больше ни слова."], ["accused", "Я?! Вы ошибаетесь."], ["deflect", "Это правда."],
			["confess", "Да… это был я."], ["acquitted", "Я же говорил."]]:
		var dl := DialogueLine.new()
		dl.trigger = StringName(spec[0])
		dl.text = spec[1]
		s.dialogue.lines.append(dl)
	suspects.append(s)
	case_data.suspects.append(s)
	return s


func _select(meta) -> void:
	_selected_meta = meta
	_rebuild_tree()
	_show_form(meta)


func _sel_location() -> LocationData:
	var m = _selected_meta
	if m is LocationData:
		return m
	if m is InspectableData:
		for l in locations:
			if l.inspectables.has(m):
				return l
	return null


func _sel_suspect() -> SuspectData:
	var m = _selected_meta
	if m is SuspectData:
		return m
	if m is Array:
		return m[1]
	return null


func _unique_id(base: String, taken: Array) -> String:
	if not taken.has(base):
		return base
	var i := 2
	while taken.has("%s_%d" % [base, i]):
		i += 1
	return "%s_%d" % [base, i]


# ================================================================ копия и удаление

func _duplicate_selected() -> void:
	var m = _selected_meta
	if m is CardData:
		var c: CardData = m.duplicate()
		c.id = StringName(_unique_id(String(m.id), cards.map(func(x): return String(x.id))))
		cards.insert(cards.find(m) + 1, c)
		_select(c)
	elif m is Array and m[0] == "answer":
		var s: SuspectData = m[1]
		var sc: SuspectCardData = m[2].duplicate(true)
		sc.id = StringName(_unique_id(String(sc.id), s.hand.map(func(x): return String(x.id))))
		s.hand.insert(s.hand.find(m[2]) + 1, sc)
		_select(["answer", s, sc])
	elif m is InspectableData:
		var l := _sel_location()
		var i: InspectableData = m.duplicate(true)
		i.id = StringName(String(i.id) + "_copy")
		l.inspectables.append(i)
		_select(i)
	else:
		status("Копировать можно карту, объект или ответ.")
		return
	_mark_dirty()


func _delete_selected() -> void:
	var m = _selected_meta
	if m is CardData:
		var n := _count_refs(m)
		if n > 0:
			status("Карта «%s» используется в деле (%d раз) — сначала уберите её оттуда." % [m.title, n])
			return
		cards.erase(m)
	elif m is LocationData:
		locations.erase(m)
		case_data.locations.erase(m)
	elif m is InspectableData:
		_sel_location().inspectables.erase(m)
	elif m is SuspectData:
		if m == case_data.culprit or m == case_data.judge:
			status("Это убийца или судья — сначала поменяйте это в разделе «Дело».")
			return
		suspects.erase(m)
		case_data.suspects.erase(m)
		for l in locations:
			l.suspects.erase(m)
	elif m is Array and m[0] == "answer":
		var s: SuspectData = m[1]
		for c in s.hand:
			if c != null and c.parent == m[2].id and m[2].id != &"":
				status("У этого ответа есть уточнения — сначала удалите их.")
				return
		s.hand.erase(m[2])
	else:
		status("Выберите, что удалить.")
		return
	_selected_meta = null
	_clear_form()
	_rebuild_tree()
	_mark_dirty()
	status("Удалено.")


## Сколько раз ресурс упоминается в деле (кроме списков-реестров).
func _count_refs(target: Resource) -> int:
	var n := [0]
	var visited := {}
	var roots: Array = [case_data]
	roots.append_array(cards)
	roots.append_array(suspects)
	roots.append_array(locations)
	for r in roots:
		_count_in(r, target, n, visited)
	return n[0]


func _count_in(r: Resource, target: Resource, n: Array, visited: Dictionary) -> void:
	if r == null or visited.has(r):
		return
	visited[r] = true
	for p in r.get_property_list():
		if not CaseJson._is_data_prop(p):
			continue
		var v = r.get(p.name)
		var items: Array = v if v is Array else [v]
		for x in items:
			if x is Resource and x == target:
				n[0] += 1
			elif x is Resource and not (x is CardData) and x.get_script() != null:
				_count_in(x, target, n, visited)


func _walk(r: Resource, f: Callable, visited: Dictionary) -> void:
	if r == null or visited.has(r) or r.get_script() == null:
		return
	visited[r] = true
	f.call(r)
	for p in r.get_property_list():
		if not CaseJson._is_data_prop(p):
			continue
		var v = r.get(p.name)
		if v is Resource:
			_walk(v, f, visited)
		elif v is Array:
			for x in v:
				if x is Resource:
					_walk(x, f, visited)


func _owner_of(res: Resource) -> SuspectData:
	if _selected_meta is Array:
		return _selected_meta[1]
	for s in suspects:
		if s.hand.has(res):
			return s
	return null


func _find_suspect(id) -> SuspectData:
	for s in suspects:
		if s.id == StringName(str(id)):
			return s
	return null


func _find_insp(id) -> InspectableData:
	for l in locations:
		for i in l.inspectables:
			if i != null and i.id == StringName(str(id)):
				return i
	return null


# ================================================================ файлы

func new_case() -> void:
	case_data = CaseData.new()
	case_data.id = &"new_case"
	case_data.title = "Новое дело"
	case_data.briefing = "Что случилось и что знает игрок. **Жирным** — главное."
	cards.clear()
	suspects.clear()
	locations.clear()
	notes = {"truth": "", "timeline": []}
	var T := GameTypes.CardType
	for spec in [["act_search", "Обыскать"], ["act_examine", "Изучить следы"]]:
		case_data.action_cards.append(create_card(T.ACTION, spec[0], spec[1]))
	for spec in [["item_lamp", "Фонарик", T.ITEM], ["item_magnifier", "Лупа", T.ITEM], ["know_medicine", "Медицина", T.KNOWLEDGE]]:
		var c := create_card(spec[2], spec[0], spec[1])
		if c.type == T.ITEM:
			c.charges = 3
		case_data.deck_pool.append(c)
	for link in [GameTypes.ChainLink.MOTIVE, GameTypes.ChainLink.PLACE, GameTypes.ChainLink.TIME, GameTypes.ChainLink.WEAPON]:
		var a := ChainLinkAnswer.new()
		a.link = link
		case_data.solution.append(a)
	var judge := _new_suspect()
	judge.id = &"judge"
	judge.display_name = "Судья"
	judge.person_card.id = &"p_judge"
	judge.person_card.title = "Судья"
	case_data.suspects.erase(judge)
	case_data.judge = judge
	file_path = ""
	dirty = false
	_selected_meta = case_data
	_rebuild_tree()
	_show_form(case_data)
	_update_title()
	status("Новое дело. Начните с «Правды и хронологии», потом карты, локации, персонажи.")


func _open_dialog() -> void:
	_file_dialog.file_mode = FileDialog.FILE_MODE_OPEN_FILE
	_file_dialog.filters = PackedStringArray(["*.json ; Дело в JSON", "*.tres ; Дело Godot (.tres)"])
	_file_dialog.current_dir = ProjectSettings.globalize_path(CASES_DIR)
	_connect_dialog(open_file)
	_file_dialog.popup_centered()


func _save_as_dialog() -> void:
	_file_dialog.file_mode = FileDialog.FILE_MODE_SAVE_FILE
	_file_dialog.filters = PackedStringArray(["*.json ; Дело в JSON"])
	var dir := CASES_DIR.path_join(String(case_data.id))
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(dir))
	_file_dialog.current_dir = ProjectSettings.globalize_path(dir)
	_file_dialog.current_file = "case.json"
	_connect_dialog(func(p):
		file_path = p
		save())
	_file_dialog.popup_centered()


func _connect_dialog(cb: Callable) -> void:
	for c in _file_dialog.file_selected.get_connections():
		_file_dialog.file_selected.disconnect(c.callable)
	_file_dialog.file_selected.connect(cb)


func open_file(path: String) -> void:
	var c: CaseData
	if path.ends_with(".json"):
		var r := CaseJson.load_file(path)
		if not r.ok():
			_show_report("[color=#ff8080]Файл не открылся:[/color]\n" + r.report())
			return
		c = r.case_data
		if not r.warnings.is_empty():
			_show_report("[color=#ffd080]Открыто с замечаниями:[/color]\n" + r.report())
	else:
		var tres := load(path) as CaseData
		if tres == null:
			status("Это не дело: " + path)
			return
		# Работаем с копией через JSON: .tres в кэше Godot не трогаем,
		# а заодно сразу видно, что дело без потерь переводится в JSON.
		var r := CaseJson.from_dict(CaseJson.to_dict(tres))
		if not r.ok():
			_show_report("[color=#ff8080]Дело не переводится в JSON:[/color]\n" + _esc(r.report()))
			return
		c = r.case_data
	_load_case(c)
	file_path = path if path.ends_with(".json") else ""
	dirty = false
	_update_title()
	status("Открыто: %s%s" % [path, "" if path.ends_with(".json") else ". Сохраните как case.json, чтобы дальше работать в JSON."])


func _load_case(c: CaseData) -> void:
	case_data = c
	cards.assign(c.get_meta(&"card_pool") if c.has_meta(&"card_pool") else c.all_cards())
	var sus: Array = c.get_meta(&"suspect_pool") if c.has_meta(&"suspect_pool") else []
	if sus.is_empty():
		sus = c.suspects.duplicate()
		if c.judge != null and not sus.has(c.judge):
			sus.append(c.judge)
	suspects.assign(sus)
	var locs: Array = c.get_meta(&"location_pool") if c.has_meta(&"location_pool") else c.locations.duplicate()
	locations.assign(locs)
	notes = (c.get_meta(&"notes") as Dictionary).duplicate(true) if c.has_meta(&"notes") else {"truth": "", "timeline": []}
	_selected_meta = case_data
	_rebuild_tree()
	_show_form(case_data)


func _prepare_for_save() -> void:
	case_data.set_meta(&"card_pool", cards.duplicate())
	case_data.set_meta(&"suspect_pool", suspects.duplicate())
	case_data.set_meta(&"location_pool", locations.duplicate())
	case_data.set_meta(&"notes", notes)
	case_data.rebuild_card_index()


func save() -> void:
	if file_path == "":
		_save_as_dialog()
		return
	_prepare_for_save()
	var err := CaseJson.save_file(case_data, file_path)
	if err != OK:
		status("Не удалось сохранить: %s" % error_string(err))
		return
	dirty = false
	_update_title()
	var tres := file_path.get_base_dir().path_join("case.tres")
	status("Сохранено: %s%s" % [file_path, "  (внимание: рядом лежит case.tres — меню игры возьмёт его, а не JSON)" if FileAccess.file_exists(tres) else ""])


# ================================================================ проверка и игра

## Собрать дело заново из JSON — ровно то, что получит игра.
func _roundtrip() -> CaseJson:
	_prepare_for_save()
	var r := CaseJson.from_dict(CaseJson.to_dict(case_data))
	return r


func run_checks() -> void:
	var out: PackedStringArray = []
	var r := _roundtrip()
	if not r.ok():
		out.append("[color=#ff8080][b]Файл дела с ошибками:[/b][/color]")
		out.append(_esc(r.report()))
		_show_report("\n".join(out))
		return
	var c := r.case_data
	var v := CaseValidator.validate(c)
	out.append("[b]Проверка данных[/b]")
	if v.errors.is_empty() and v.warnings.is_empty():
		out.append("[color=#90ee90]✔ Ошибок не найдено.[/color]")
	for e in v.errors:
		out.append("[color=#ff8080]✘ %s[/color]" % _esc(e))
	for w in v.warnings:
		out.append("[color=#ffd080]• %s[/color]" % _esc(w))
	for w in r.warnings:
		out.append("[color=#ffd080]• %s[/color]" % _esc(w))
	for w in _keyword_checks(c):
		out.append("[color=#ffd080]• %s[/color]" % _esc(w))
	out.append("")
	out.append("[b]Решаемость (робот проходит дело на движке игры)[/b]")
	for m in MODES:
		var sol := CaseSolver.solve(c, load(m))
		var color := "#90ee90" if sol.solvable else "#ff8080"
		var lines := sol.report().split("\n")
		out.append("[color=%s]%s[/color]" % [color, _esc(lines[0])])
		for i in range(1, lines.size()):
			out.append("[color=%s]%s[/color]" % ["#ff8080" if lines[i].contains("✘") else "#ffd080", _esc(lines[i])])
	# Сквозной сюжет: какие нити Таро лежат в деле и знает ли о них кампания.
	var campaign: CampaignData = load(CampaignData.DEFAULT_PATH) if ResourceLoader.exists(CampaignData.DEFAULT_PATH) else null
	var taro := CampaignValidator.case_summary(c, campaign)
	if not taro.is_empty():
		out.append("")
		out.append("[b]Таро (сквозной сюжет)[/b]")
		for line in taro:
			out.append("[color=%s]%s[/color]" % ["#ffd080" if line.begins_with("•") else "#c8b4ff", _esc(line)])
	_show_report("\n".join(out))
	status("Проверка завершена.")


## Жирные слова и уточнения: keyword должен стоять **жирным** в тексте родителя.
func _keyword_checks(c: CaseData) -> PackedStringArray:
	var out: PackedStringArray = []
	var all := c.suspects.duplicate()
	if c.judge != null:
		all.append(c.judge)
	for s in all:
		for sc in s.hand:
			# Динамическая тема (с условием) может нарочно не стоять в тексте:
			# игра покажет её отдельной ссылкой, когда условие выполнится.
			if sc == null or sc.parent == &"" or sc.keyword == "" or not sc.conditions.is_empty():
				continue
			var p: SuspectCardData = s.find_card(sc.parent)
			if p != null and not bold_words(p.text).has(sc.keyword):
				out.append("%s/%s: слова «%s» нет **жирным** в ответе-родителе '%s' — игра покажет его отдельной ссылкой." % [s.id, sc.id, sc.keyword, p.id])
	return out


func _show_report(bb: String) -> void:
	_report.text = ""
	_report.append_text(bb)
	_select("report")


func _esc(t: String) -> String:
	return t.replace("[", "[lb]")


func play() -> void:
	var r := _roundtrip()
	if not r.ok():
		_show_report("[color=#ff8080]Нельзя запустить — в деле ошибки:[/color]\n" + _esc(r.report()))
		return
	var main: Node = load("res://ui/screens/main.tscn").instantiate()
	main.set("default_case", r.case_data)
	var tree := get_tree()
	tree.root.add_child(main)
	tree.current_scene = main
	queue_free()


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE and is_instance_valid(_report) and _report.get_parent() == null:
		_report.free()
