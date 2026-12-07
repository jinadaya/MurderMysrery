extends VBoxContainer
## Форма для любого ресурса дела: строится по его @export-полям.
## Строка — поле ввода, флажок — галочка, перечисление — выпадающий список,
## ссылка на карту/персонажа/локацию — список id, вложенные ресурсы
## (рецепты, эффекты, условия, звенья версии) — вложенные формы.
##
## ctx — сам редактор (case_editor.gd): он знает все id дела и получает
## уведомления об изменениях.

const Labels := preload("res://tools/case_editor/field_labels.gd")
const FORM := "res://tools/case_editor/resource_form.gd"

## Поля-строки, у которых есть список подсказок (id объектов, флаги...).
const SUGGEST := {
	"inspectable_id": "inspectable", "location_id": "location", "suspect_id": "suspect",
	"parent": "answer_same", "suspect_card_id": "answer_of", "recipe_id": "recipe_of",
	"keyword": "bold_of_parent", "trigger": "trigger", "flag": "flag", "for_card_id": "card",
}

var res: Resource
var ctx
var skip: Array = []
var depth := 0


func setup(p_res: Resource, p_ctx, p_skip: Array = [], p_depth := 0) -> void:
	res = p_res
	ctx = p_ctx
	skip = p_skip
	depth = p_depth
	add_theme_constant_override("separation", 4)
	rebuild()


func rebuild() -> void:
	for ch in get_children():
		remove_child(ch)
		ch.queue_free()
	if res == null:
		return
	var pending_group := ""
	for p in res.get_property_list():
		if p.usage & PROPERTY_USAGE_CATEGORY:
			pending_group = ""
			continue
		if p.usage & PROPERTY_USAGE_GROUP:
			pending_group = p.name
			continue
		if not CaseJson._is_data_prop(p) or skip.has(p.name):
			continue
		if p.name == "is_opening_statement":
			continue
		if pending_group != "" and depth == 0:
			var h := Label.new()
			h.text = pending_group
			h.add_theme_color_override("font_color", Color(0.95, 0.8, 0.45))
			h.add_theme_font_size_override("font_size", 15)
			add_child(h)
		pending_group = ""
		var box := VBoxContainer.new()
		add_child(box)
		_build_field(box, p)


# ------------------------------------------------------------------ поля

func _row(box: Control, p: Dictionary) -> HBoxContainer:
	var row := HBoxContainer.new()
	var l := Label.new()
	l.text = Labels.label(p.name)
	l.custom_minimum_size.x = 210 if depth == 0 else 150
	l.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	l.tooltip_text = Labels.tip(p.name)
	l.mouse_filter = Control.MOUSE_FILTER_PASS
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	row.add_child(l)
	box.add_child(row)
	var tip := Labels.tip(p.name)
	if tip != "":
		l.text += " ⓘ"
	return row


func _build_field(box: VBoxContainer, p: Dictionary) -> void:
	for ch in box.get_children():
		box.remove_child(ch)
		ch.queue_free()
	var name: String = p.name
	var v = res.get(name)
	match p.type:
		TYPE_BOOL:
			var row := _row(box, p)
			var cb := CheckBox.new()
			cb.button_pressed = v
			cb.text = "да" if v else "нет"
			cb.toggled.connect(func(on):
				cb.text = "да" if on else "нет"
				_assign(name, on))
			row.add_child(cb)
		TYPE_INT:
			var row := _row(box, p)
			if p.hint == PROPERTY_HINT_ENUM:
				row.add_child(_enum_option(p.hint_string, v, func(n): _assign(name, n)))
			else:
				var sb := SpinBox.new()
				sb.min_value = -1
				sb.max_value = 9999
				sb.value = v
				sb.value_changed.connect(func(x): _assign(name, int(x)))
				row.add_child(sb)
		TYPE_FLOAT:
			var row := _row(box, p)
			var sb := SpinBox.new()
			sb.min_value = -100
			sb.max_value = 100
			sb.step = 0.01
			sb.value = v
			sb.value_changed.connect(func(x): _assign(name, x))
			row.add_child(sb)
		TYPE_STRING, TYPE_STRING_NAME:
			var row := _row(box, p)
			if p.hint == PROPERTY_HINT_MULTILINE_TEXT:
				var te := TextEdit.new()
				te.text = v
				te.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
				te.scroll_fit_content_height = true
				te.custom_minimum_size = Vector2(0, 56)
				te.size_flags_horizontal = Control.SIZE_EXPAND_FILL
				te.text_changed.connect(func(): _assign(name, te.text if p.type == TYPE_STRING else StringName(te.text), false))
				row.add_child(te)
			else:
				var le := LineEdit.new()
				le.text = String(v)
				le.size_flags_horizontal = Control.SIZE_EXPAND_FILL
				le.text_changed.connect(func(t): _assign(name, t if p.type == TYPE_STRING else StringName(t), false))
				row.add_child(le)
				if SUGGEST.has(name):
					row.add_child(_suggest_button(le, SUGGEST[name], func(t): _assign(name, t if p.type == TYPE_STRING else StringName(t))))
		TYPE_COLOR:
			var row := _row(box, p)
			var cp := ColorPickerButton.new()
			cp.color = v
			cp.custom_minimum_size = Vector2(60, 28)
			cp.color_changed.connect(func(c): _assign(name, c, false))
			row.add_child(cp)
		TYPE_VECTOR2:
			var row := _row(box, p)
			for axis in ["x", "y"]:
				var sb := SpinBox.new()
				sb.min_value = -100
				sb.max_value = 100
				sb.step = 0.01
				sb.prefix = axis
				sb.value = v[axis]
				sb.value_changed.connect(func(x):
					var cur: Vector2 = res.get(name)
					cur[axis] = x
					_assign(name, cur, false))
				row.add_child(sb)
		TYPE_OBJECT:
			_build_object_field(box, p, v)
		TYPE_ARRAY:
			_build_array_field(box, p, v)
		TYPE_DICTIONARY:
			var row := _row(box, p)
			var le := LineEdit.new()
			le.text = JSON.stringify(v)
			le.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			le.text_submitted.connect(func(t):
				var d = JSON.parse_string(t)
				if d is Dictionary:
					_assign(name, d))
			row.add_child(le)
		_:
			var row := _row(box, p)
			var l := Label.new()
			l.text = str(v)
			row.add_child(l)


func _build_object_field(box: VBoxContainer, p: Dictionary, v) -> void:
	var name: String = p.name
	var cls := StringName(p.hint_string)
	if CaseJson.POOLS.has(cls):
		var row := _row(box, p)
		row.add_child(_ref_option(cls, v, func(r): _assign(name, r)))
		return
	if CaseJson.script_for(cls) == null:
		# Картинка, сцена — путём к файлу.
		var row := _row(box, p)
		var le := LineEdit.new()
		le.text = v.resource_path if v != null else ""
		le.placeholder_text = "res://…"
		le.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		le.text_submitted.connect(func(t):
			if t == "":
				_assign(name, null)
			elif ResourceLoader.exists(t):
				_assign(name, load(t))
			else:
				ctx.status("Файл не найден: " + t))
		row.add_child(le)
		return
	var row := _row(box, p)
	if v == null:
		row.add_child(_add_button(cls, func(obj):
			_assign(name, obj)
			_build_field(box, p)))
		return
	var del := Button.new()
	del.text = "✕ убрать"
	del.pressed.connect(func():
		_assign(name, null)
		_build_field(box, p))
	row.add_child(del)
	box.add_child(_nested_panel(v, cls, func(newobj):
		_assign(name, newobj)
		_build_field(box, p)))


func _build_array_field(box: VBoxContainer, p: Dictionary, arr: Array) -> void:
	var name: String = p.name
	var elem := CaseJson._array_elem(p)
	var row := _row(box, p)
	# Список строк/меток — одной строкой через запятую.
	if elem.type in [TYPE_STRING_NAME, TYPE_STRING]:
		var le := LineEdit.new()
		le.text = ", ".join(arr.map(func(x): return String(x)))
		le.placeholder_text = "через запятую"
		le.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		le.text_changed.connect(func(t):
			var out := []
			for part in t.split(","):
				var s: String = part.strip_edges()
				if s != "":
					out.append(StringName(s) if elem.type == TYPE_STRING_NAME else s)
			_set_array(name, out, false))
		row.add_child(le)
		return
	# Набор значений перечисления — галочками.
	if elem.type == TYPE_INT and elem.hint == PROPERTY_HINT_ENUM:
		var flow := HFlowContainer.new()
		flow.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var i := 0
		for part in elem.hint_string.split(","):
			var kv: PackedStringArray = part.split(":")
			var n := i if kv.size() < 2 else int(kv[1])
			i = n + 1
			var cb := CheckBox.new()
			cb.text = Labels.enum_label(kv[0])
			cb.button_pressed = arr.has(n)
			cb.toggled.connect(func(on):
				var cur: Array = res.get(name).duplicate()
				if on and not cur.has(n):
					cur.append(n)
				elif not on:
					cur.erase(n)
				_set_array(name, cur))
			flow.add_child(cb)
		row.add_child(flow)
		return
	var cls := StringName(elem.hint_string)
	# Список ссылок (карты, персонажи) — «фишки» с крестиком + добавить.
	if CaseJson.POOLS.has(cls):
		var flow := HFlowContainer.new()
		flow.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		for item in arr:
			if item == null:
				continue
			var chip := Button.new()
			chip.text = "%s ✕" % ctx.ref_title(item)
			chip.tooltip_text = "Убрать из списка. id: %s" % item.id
			chip.pressed.connect(func():
				var cur: Array = res.get(name).duplicate()
				cur.erase(item)
				_set_array(name, cur)
				_build_field(box, p))
			flow.add_child(chip)
		flow.add_child(_ref_option(cls, null, func(r):
			if r == null:
				return
			var cur: Array = res.get(name).duplicate()
			if not cur.has(r):
				cur.append(r)
			_set_array(name, cur)
			_build_field(box, p), "＋ добавить…"))
		row.add_child(flow)
		return
	# Список вложенных ресурсов: рецепты, эффекты, условия, звенья версии.
	var list := VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(list)
	for idx in arr.size():
		var item = arr[idx]
		if item == null:
			continue
		var tools := HBoxContainer.new()
		var n := Label.new()
		n.text = "%d." % (idx + 1)
		tools.add_child(n)
		tools.add_child(_spacer())
		for spec in [["↑", -1], ["↓", 1]]:
			var b := Button.new()
			b.text = spec[0]
			b.flat = true
			b.disabled = (idx == 0 and spec[1] < 0) or (idx == arr.size() - 1 and spec[1] > 0)
			b.pressed.connect(func():
				var cur: Array = res.get(name).duplicate()
				var j: int = idx + spec[1]
				var t = cur[idx]
				cur[idx] = cur[j]
				cur[j] = t
				_set_array(name, cur)
				_build_field(box, p))
			tools.add_child(b)
		var del := Button.new()
		del.text = "✕"
		del.flat = true
		del.tooltip_text = "Удалить"
		del.pressed.connect(func():
			var cur: Array = res.get(name).duplicate()
			cur.remove_at(idx)
			_set_array(name, cur)
			_build_field(box, p))
		tools.add_child(del)
		list.add_child(tools)
		list.add_child(_nested_panel(item, cls, func(newobj):
			var cur: Array = res.get(name).duplicate()
			cur[idx] = newobj
			_set_array(name, cur)
			_build_field(box, p)))
	list.add_child(_add_button(cls, func(obj):
		var cur: Array = res.get(name).duplicate()
		cur.append(obj)
		_set_array(name, cur)
		_build_field(box, p)))


# -------------------------------------------------------------- виджеты

func _spacer() -> Control:
	var c := Control.new()
	c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return c


func _enum_option(hint_string: String, value: int, on_pick: Callable) -> OptionButton:
	var ob := OptionButton.new()
	var i := 0
	for part in hint_string.split(","):
		var kv: PackedStringArray = part.split(":")
		var n := i if kv.size() < 2 else int(kv[1])
		i = n + 1
		ob.add_item(Labels.enum_label(kv[0]), n)
		if n == value:
			ob.select(ob.item_count - 1)
	ob.item_selected.connect(func(idx): on_pick.call(ob.get_item_id(idx)))
	return ob


## Выбор карты/персонажа/локации по id.
func _ref_option(cls: StringName, current, on_pick: Callable, empty_text := "— нет —") -> OptionButton:
	var ob := OptionButton.new()
	ob.fit_to_longest_item = false
	ob.custom_minimum_size.x = 260
	ob.add_item(empty_text)
	var items: Array = ctx.ref_items(cls)
	for it in items:
		ob.add_item(ctx.ref_title(it))
		if it == current:
			ob.select(ob.item_count - 1)
	if cls == &"CardData":
		ob.add_item("＋ новая карта…")
	ob.item_selected.connect(func(idx):
		if idx == 0:
			on_pick.call(null)
		elif idx - 1 < items.size():
			on_pick.call(items[idx - 1])
		else:
			on_pick.call(ctx.create_card()))
	return ob


## Кнопка «добавить»: для базовых классов (эффект, условие) — меню вида.
func _add_button(cls: StringName, on_make: Callable) -> Control:
	var subs := CaseJson.subclasses_of(cls)
	if subs.is_empty():
		var b := Button.new()
		b.text = "＋ добавить"
		b.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		b.pressed.connect(func(): on_make.call(CaseJson.script_for(cls).new()))
		return b
	var mb := MenuButton.new()
	mb.text = "＋ добавить…"
	mb.flat = false
	mb.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	var pm := mb.get_popup()
	for i in subs.size():
		pm.add_item(Labels.class_label(subs[i]), i)
	pm.id_pressed.connect(func(id): on_make.call(CaseJson.script_for(subs[id]).new()))
	return mb


func _nested_panel(obj: Resource, declared: StringName, on_replace: Callable) -> PanelContainer:
	var panel := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(1, 1, 1, 0.04 + 0.02 * (depth % 3))
	sb.border_color = Color(1, 1, 1, 0.12)
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(4)
	sb.set_content_margin_all(6)
	panel.add_theme_stylebox_override("panel", sb)
	var v := VBoxContainer.new()
	panel.add_child(v)
	var subs := CaseJson.subclasses_of(declared)
	if not subs.is_empty():
		var head := HBoxContainer.new()
		var l := Label.new()
		l.text = "Вид:"
		head.add_child(l)
		var ob := OptionButton.new()
		var cur := CaseJson.class_of(obj)
		for i in subs.size():
			ob.add_item(Labels.class_label(subs[i]), i)
			if subs[i] == cur:
				ob.select(i)
		ob.item_selected.connect(func(i): on_replace.call(CaseJson.script_for(subs[i]).new()))
		head.add_child(ob)
		v.add_child(head)
	var form = load(FORM).new()
	form.setup(obj, ctx, [], depth + 1)
	v.add_child(form)
	return panel


## Поле ввода + кнопка «▾» со списком подходящих значений.
func _suggest_button(le: LineEdit, kind: String, on_pick: Callable) -> MenuButton:
	var mb := MenuButton.new()
	mb.text = "▾"
	mb.flat = false
	mb.tooltip_text = "Выбрать из списка"
	var pm := mb.get_popup()
	mb.about_to_popup.connect(func():
		pm.clear()
		var opts: Array = ctx.suggest(kind, res)
		if opts.is_empty():
			pm.add_item("(вариантов нет)")
			pm.set_item_disabled(0, true)
		for i in opts.size():
			pm.add_item(opts[i][1], i)
			pm.set_item_metadata(i, opts[i][0]))
	pm.index_pressed.connect(func(i):
		var val = pm.get_item_metadata(i)
		if val == null:
			return
		le.text = String(val)
		on_pick.call(String(val)))
	return mb


# -------------------------------------------------------------- запись

func _assign(fname: String, value, structural := true) -> void:
	res.set(fname, value)
	ctx.on_changed(res, fname, structural)


func _set_array(name: String, items: Array, structural := true) -> void:
	var arr: Array = res.get(name)
	var typed: Array = arr.duplicate()
	typed.clear()
	typed.assign(items)
	res.set(name, typed)
	ctx.on_changed(res, name, structural)
