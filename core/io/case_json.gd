class_name CaseJson
extends RefCounted
## Дело целиком в одном JSON-файле: сохранение (CaseData -> JSON) и загрузка
## (JSON -> CaseData). Формат описан в docs/case_json.md.
##
## Как это устроено. Кодек НЕ знает поля каждого класса поимённо: он
## перебирает экспортируемые свойства ресурса (@export) и пишет их как есть.
## Поэтому новые поля и новые классы (эффекты, условия, утверждения версии...)
## попадают в JSON сами, без правки этого файла.
##
## Правила записи:
##   • карты, подозреваемые и локации лежат в трёх списках верхнего уровня
##     ("cards", "suspects", "locations"), а везде, где на них ссылаются, пишется
##     только id: "card": "ev_letter";
##   • остальные ресурсы (рецепты, эффекты, условия, ответы...) пишутся
##     вложенными объектами; если класс объекта не совпадает с типом поля
##     (поле EffectData, а внутри GiveCardEffect), добавляется "$type";
##   • перечисления — словами: "type": "EVIDENCE", "kind": "LIE";
##   • цвета — "#rrggbb", векторы — [x, y] / [x, y, z];
##   • картинки и сцены — путём "res://...";
##   • поля со значением по умолчанию не пишутся — файл короче (кроме id,
##     trigger и перечислений).
##
##   var text := CaseJson.to_json(case_data)           # сохранить
##   var r := CaseJson.load_file("res://.../case.json") # загрузить
##   if r.ok(): GameState.select_case(r.case_data)

const FORMAT := "detective-case"
## Версия формата. Увеличиваем, когда меняется смысл старых полей
## (новые поля версию не меняют — они просто необязательны).
const VERSION := 1

## Классы, которые лежат в списках верхнего уровня и на которые ссылаются по id.
const POOLS := {
	&"CardData": "cards",
	&"SuspectData": "suspects",
	&"LocationData": "locations",
}
## Эти поля (и все перечисления) пишутся всегда, даже со значением по
## умолчанию: без них JSON труднее читать.
const ALWAYS_WRITE := ["id", "trigger"]
## Где в CaseData.meta лежат полные списки сущностей (заполняет загрузка
## и редактор): порядок в файле сохраняется, «ничьи» карты не теряются.
const POOL_META := [&"card_pool", &"suspect_pool", &"location_pool"]
## Служебные ключи объекта, которые не являются свойствами ресурса.
const META_KEYS := ["$type", "$comment", "room"]

## Результат загрузки.
var case_data: CaseData
var errors: PackedStringArray = []
var warnings: PackedStringArray = []

## Загрузка: id -> ресурс, по пулам ("cards" -> {id: CardData}).
var _refs := {}
## Сохранение: очередь сущностей и готовые словари.
var _pool_out := {}
var _pool_seen := {}
var _queue: Array = []

static var _class_paths := {}


func ok() -> bool:
	return errors.is_empty() and case_data != null


func report() -> String:
	var lines: PackedStringArray = []
	for e in errors:
		lines.append("ОШИБКА: " + e)
	for w in warnings:
		lines.append("внимание: " + w)
	return "\n".join(lines)


# =================================================================== запись

static func to_dict(c: CaseData) -> Dictionary:
	var w := CaseJson.new()
	return w._export(c)


static func to_json(c: CaseData) -> String:
	return JSON.stringify(to_dict(c), "\t", false)


static func save_file(c: CaseData, path: String) -> Error:
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		return FileAccess.get_open_error()
	f.store_string(to_json(c) + "\n")
	f.close()
	return OK


func _export(c: CaseData) -> Dictionary:
	for pool in POOLS.values():
		_pool_out[pool] = []
		_pool_seen[pool] = {}
	# Списки всех сущностей в порядке автора (редактор хранит их в meta) —
	# чтобы не потерялись карты, на которые пока никто не ссылается.
	for meta in POOL_META:
		if c.has_meta(meta):
			for r in c.get_meta(meta):
				if r != null:
					_encode_resource(r, &"", false)
	var case_dict := _encode_object(c, &"CaseData")
	while not _queue.is_empty():
		var item: Array = _queue.pop_front()
		var res: Resource = item[0]
		var pool: String = item[1]
		_pool_out[pool].append(_encode_object(res, _pool_class(pool)))
		# Диорама-заглушка, собранная из "room", в сохранении снова пишется как "room".
		if res is LocationData and res.has_meta(&"room_layout"):
			var d: Dictionary = _pool_out[pool].back()
			d.erase("diorama_scene")
			d["room"] = res.get_meta(&"room_layout")
	var out := {
		"format": FORMAT,
		"version": VERSION,
	}
	if c.has_meta(&"notes") and not (c.get_meta(&"notes") as Dictionary).is_empty():
		out["notes"] = c.get_meta(&"notes")
	out["case"] = case_dict
	for pool in ["cards", "suspects", "locations"]:
		out[pool] = _pool_out[pool]
	return out


func _encode_object(res: Resource, declared: StringName, dry := false) -> Dictionary:
	var d := {}
	var cls := class_of(res)
	if cls != declared:
		d["$type"] = String(cls)
	var defaults: Resource = res.get_script().new() if res.get_script() else null
	for p in res.get_property_list():
		if not _is_data_prop(p):
			continue
		var v = res.get(p.name)
		var enc = _encode_value(v, p, dry)
		if defaults != null and not ALWAYS_WRITE.has(p.name) and p.hint != PROPERTY_HINT_ENUM:
			var def = _encode_value(defaults.get(p.name), p, true)
			if _same(enc, def):
				continue
		d[p.name] = enc
	return d


func _encode_value(v, p: Dictionary, dry := false):
	match p.type:
		TYPE_OBJECT:
			return _encode_resource(v, StringName(p.hint_string), dry)
		TYPE_ARRAY:
			var out := []
			var elem := _array_elem(p)
			for item in v:
				out.append(_encode_value(item, elem, dry))
			return out
		TYPE_INT:
			if p.hint == PROPERTY_HINT_ENUM:
				return _enum_name(int(v), p.hint_string)
			return int(v)
		TYPE_FLOAT:
			return float(v)
		TYPE_COLOR:
			return "#" + (v as Color).to_html((v as Color).a < 1.0)
		TYPE_VECTOR2, TYPE_VECTOR2I:
			return [v.x, v.y]
		TYPE_VECTOR3, TYPE_VECTOR3I:
			return [v.x, v.y, v.z]
		TYPE_STRING_NAME:
			return String(v)
		TYPE_PACKED_STRING_ARRAY:
			return Array(v)
		TYPE_DICTIONARY:
			return JSON.parse_string(JSON.stringify(v))
	return v


func _encode_resource(v, declared: StringName, dry: bool):
	if v == null:
		return null
	var res := v as Resource
	var pool := pool_of(res)
	if pool != "":
		var rid := String(res.get("id"))
		if rid == "":
			if not dry:
				warnings.append("Сущность без id (%s) не сохранена." % class_of(res))
			return null
		if not dry and not _pool_seen[pool].has(rid):
			_pool_seen[pool][rid] = res
			_queue.append([res, pool])
		elif not dry and _pool_seen[pool][rid] != res:
			warnings.append("Две разные сущности с id '%s' в «%s» — сохранена первая." % [rid, pool])
		return rid
	if res.get_script() != null and class_of(res) != &"":
		return _encode_object(res, declared, dry)
	# Картинка, сцена, звук — путём к файлу.
	var path := res.resource_path
	if path != "" and not path.contains("::"):
		return path
	if not dry and not (res is PackedScene):
		warnings.append("Ресурс %s без файла не сохранён (сохраните его в .tres/.png)." % res.get_class())
	return null


func _same(a, b) -> bool:
	if typeof(a) != typeof(b):
		return false
	return JSON.stringify(a) == JSON.stringify(b)


# =================================================================== чтение

static func load_file(path: String) -> CaseJson:
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		var r := CaseJson.new()
		r.errors.append("Не удалось открыть %s (%s)." % [path, error_string(FileAccess.get_open_error())])
		return r
	var r := parse(f.get_as_text())
	if r.case_data != null:
		r.case_data.set_meta(&"source_path", path)
	return r


static func parse(text: String) -> CaseJson:
	var json := JSON.new()
	var err := json.parse(text)
	if err != OK:
		var r := CaseJson.new()
		r.errors.append("JSON не читается: строка %d: %s" % [json.get_error_line(), json.get_error_message()])
		return r
	if typeof(json.data) != TYPE_DICTIONARY:
		var r := CaseJson.new()
		r.errors.append("В корне JSON должен быть объект { ... }.")
		return r
	return from_dict(json.data)


static func from_dict(d: Dictionary) -> CaseJson:
	var r := CaseJson.new()
	r._import(d)
	return r


func _import(d: Dictionary) -> void:
	if d.get("format", FORMAT) != FORMAT:
		errors.append("Это не файл дела (format = %s)." % d.get("format"))
		return
	var ver := int(d.get("version", VERSION))
	if ver > VERSION:
		errors.append("Файл версии %d, игра понимает до %d. Обновите игру." % [ver, VERSION])
		return
	if not d.has("case") or typeof(d["case"]) != TYPE_DICTIONARY:
		errors.append("Нет раздела \"case\".")
		return
	# Шаг 1: создаём пустые сущности с id, чтобы ссылки работали в любом порядке.
	var pending: Array = []
	for cls in POOLS:
		var pool: String = POOLS[cls]
		_refs[pool] = {}
		var list = d.get(pool, [])
		if typeof(list) != TYPE_ARRAY:
			errors.append("\"%s\" должен быть списком." % pool)
			continue
		for i in list.size():
			var item = list[i]
			var where := "%s[%d]" % [pool, i]
			if typeof(item) != TYPE_DICTIONARY:
				errors.append("%s: ожидается объект." % where)
				continue
			var rid := str(item.get("id", ""))
			if rid == "":
				errors.append("%s: нет id." % where)
				continue
			where = "%s[%s]" % [pool, rid]
			if _refs[pool].has(rid):
				errors.append("%s: id повторяется." % where)
				continue
			var res := _instantiate(item, cls, where)
			if res == null:
				continue
			_refs[pool][rid] = res
			pending.append([res, item, cls, where])
	# Шаг 2: заполняем поля.
	for p in pending:
		_decode_into(p[0], p[1], p[3])
	case_data = CaseData.new()
	_decode_into(case_data, d["case"], "case")
	for i in POOLS.size():
		var pool: String = POOLS.values()[i]
		case_data.set_meta(POOL_META[i], _refs[pool].values())
	# "notes" — записки автора (правда, хронология). Игра их не читает.
	if d.get("notes") is Dictionary:
		case_data.set_meta(&"notes", d["notes"])
	# Шаг 3: комнаты-заглушки для локаций без готовой сцены.
	for p in pending:
		if p[0] is LocationData:
			_build_room(p[0], p[1], p[3])


func _instantiate(d: Dictionary, declared: StringName, where: String) -> Resource:
	var cls := StringName(d.get("$type", declared))
	var script := script_for(cls)
	if script == null:
		errors.append("%s: неизвестный тип \"%s\"." % [where, cls])
		return null
	if cls != declared and not is_subclass(cls, declared):
		errors.append("%s: тип %s не подходит сюда (нужен %s)." % [where, cls, declared])
		return null
	return script.new()


func _decode_into(res: Resource, d: Dictionary, where: String) -> void:
	var known := {}
	for p in res.get_property_list():
		if not _is_data_prop(p):
			continue
		known[p.name] = true
		if not d.has(p.name):
			continue
		var v = _decode_value(d[p.name], p, "%s.%s" % [where, p.name])
		if v == null and p.type == TYPE_OBJECT:
			res.set(p.name, null)
		elif p.type == TYPE_ARRAY:
			var arr: Array = res.get(p.name)
			var typed: Array = arr.duplicate()
			typed.clear()
			typed.assign(v if v is Array else [])
			res.set(p.name, typed)
		elif v != null:
			res.set(p.name, v)
	for k in d:
		if not known.has(k) and not META_KEYS.has(k):
			warnings.append("%s: неизвестное поле \"%s\" (опечатка?) — пропущено." % [where, k])


func _decode_value(v, p: Dictionary, where: String):
	match p.type:
		TYPE_OBJECT:
			return _decode_resource(v, StringName(p.hint_string), where)
		TYPE_ARRAY:
			if v == null:
				return []
			if typeof(v) != TYPE_ARRAY:
				errors.append("%s: ожидается список [...]." % where)
				return []
			var elem := _array_elem(p)
			var out := []
			for i in v.size():
				var item = _decode_value(v[i], elem, "%s[%d]" % [where, i])
				if item != null:
					out.append(item)
			return out
		TYPE_INT:
			if p.hint == PROPERTY_HINT_ENUM:
				return _enum_value(v, p.hint_string, where)
			if typeof(v) != TYPE_FLOAT and typeof(v) != TYPE_INT:
				errors.append("%s: ожидается число." % where)
				return null
			return int(v)
		TYPE_FLOAT:
			if typeof(v) != TYPE_FLOAT and typeof(v) != TYPE_INT:
				errors.append("%s: ожидается число." % where)
				return null
			return float(v)
		TYPE_BOOL:
			if typeof(v) != TYPE_BOOL:
				errors.append("%s: ожидается true или false." % where)
				return null
			return v
		TYPE_STRING:
			return str(v) if v != null else ""
		TYPE_STRING_NAME:
			return StringName(str(v)) if v != null else &""
		TYPE_COLOR:
			if typeof(v) == TYPE_STRING and Color.html_is_valid(v):
				return Color.html(v)
			errors.append("%s: цвет пишется как \"#rrggbb\"." % where)
			return null
		TYPE_VECTOR2:
			if v is Array and v.size() == 2:
				return Vector2(v[0], v[1])
			errors.append("%s: ожидается [x, y]." % where)
			return null
		TYPE_VECTOR3:
			if v is Array and v.size() == 3:
				return Vector3(v[0], v[1], v[2])
			errors.append("%s: ожидается [x, y, z]." % where)
			return null
		TYPE_PACKED_STRING_ARRAY:
			return PackedStringArray(v if v is Array else [])
		TYPE_DICTIONARY:
			return v if v is Dictionary else {}
	return v


func _decode_resource(v, declared: StringName, where: String) -> Resource:
	if v == null:
		return null
	var pool: String = ""
	for cls in POOLS:
		if declared == cls:
			pool = POOLS[cls]
	if pool != "":
		if typeof(v) != TYPE_STRING:
			errors.append("%s: здесь ожидается id из \"%s\" строкой." % [where, pool])
			return null
		if v == "":
			return null
		if not _refs.get(pool, {}).has(v):
			errors.append("%s: нет %s с id '%s'." % [where, _pool_word(pool), v])
			return null
		return _refs[pool][v]
	if typeof(v) == TYPE_STRING:
		if not ResourceLoader.exists(v):
			errors.append("%s: файл не найден: %s" % [where, v])
			return null
		return load(v)
	if typeof(v) == TYPE_DICTIONARY:
		var res := _instantiate(v, declared, where)
		if res != null:
			_decode_into(res, v, where)
		return res
	errors.append("%s: непонятное значение." % where)
	return null


# ============================================================ комнаты

## "room" у локации — описание диорамы-заглушки:
##   "room": { "size": [6, 2.8, 5], "floor": "#77787f", "walls": "#8c9e99",
##             "objects": [ { "inspectable": "ken_locker", "wall": "north",
##                            "size": [0.7, 1.9, 0.5], "pos": [0.2, 0, -0.3],
##                            "color": "#8c5940" },
##                          { "name": "Bench", "size": [...], "pos": [...] } ],
##             "characters": [ { "suspect": "barbara", "pos": [2.2, 0, 1.4] } ] }
## Объект без "inspectable" — просто мебель. "wall" — к какой стене прикрепить
## (north/south/east/west), без него — на полу. Чего не хватает, расставится само.
## Если у локации нет ни "room", ни "diorama_scene" — комната соберётся целиком сама.
func _build_room(loc: LocationData, d: Dictionary, where: String) -> void:
	if loc.diorama_scene != null and not d.has("room"):
		return
	var spec: Dictionary = d.get("room", {}) if d.get("room") is Dictionary else {}
	loc.diorama_scene = RoomLayout.build(loc, spec, func(msg): warnings.append("%s.room: %s" % [where, msg]))
	loc.set_meta(&"room_layout", spec)


# ============================================================ помощники

static func _is_data_prop(p: Dictionary) -> bool:
	return (p.usage & PROPERTY_USAGE_SCRIPT_VARIABLE) and (p.usage & PROPERTY_USAGE_STORAGE) and not String(p.name).begins_with("_")


## Описание элемента типизированного массива: "24/17:CardData", "2/2:Motive:0,...", "21:".
static func _array_elem(p: Dictionary) -> Dictionary:
	var hs: String = p.hint_string
	var e := {type = TYPE_NIL, hint = 0, hint_string = ""}
	if hs == "":
		return e
	var colon := hs.find(":")
	var head := hs.substr(0, colon)
	var tail := hs.substr(colon + 1)
	var parts := head.split("/")
	e.type = int(parts[0])
	if parts.size() > 1:
		e.hint = int(parts[1])
	e.hint_string = tail
	return e


## Имя значения перечисления: "Specific Card:0,Has Tag:1" -> "SPECIFIC_CARD".
static func _enum_name(value: int, hint_string: String) -> String:
	var i := 0
	for part in hint_string.split(","):
		var kv := part.split(":")
		var n := i if kv.size() < 2 else int(kv[1])
		if n == value:
			return kv[0].strip_edges().to_upper().replace(" ", "_")
		i = n + 1
	return str(value)


func _enum_value(v, hint_string: String, where: String):
	if typeof(v) == TYPE_INT or typeof(v) == TYPE_FLOAT:
		return int(v)
	var want := str(v).strip_edges().to_upper().replace(" ", "_")
	var i := 0
	var names: PackedStringArray = []
	for part in hint_string.split(","):
		var kv := part.split(":")
		var n := i if kv.size() < 2 else int(kv[1])
		var nm := kv[0].strip_edges().to_upper().replace(" ", "_")
		names.append(nm)
		if nm == want:
			return n
		i = n + 1
	errors.append("%s: \"%s\" — нет такого значения. Можно: %s." % [where, v, ", ".join(names)])
	return null


static func _pool_class(pool: String) -> StringName:
	for cls in POOLS:
		if POOLS[cls] == pool:
			return cls
	return &""


static func _pool_word(pool: String) -> String:
	return {"cards": "карты", "suspects": "персонажа", "locations": "локации"}.get(pool, pool)


## В какой список верхнего уровня попадает ресурс ("" — пишется вложенно).
static func pool_of(res: Resource) -> String:
	if res is CardData:
		return "cards"
	if res is SuspectData:
		return "suspects"
	if res is LocationData:
		return "locations"
	return ""


static func class_of(res: Resource) -> StringName:
	var s: Script = res.get_script()
	while s != null:
		var n := s.get_global_name()
		if n != &"":
			return n
		s = s.get_base_script()
	return StringName(res.get_class())


static func _class_index() -> Dictionary:
	if _class_paths.is_empty():
		for c in ProjectSettings.get_global_class_list():
			_class_paths[StringName(c["class"])] = c
	return _class_paths


static func script_for(cls: StringName) -> Script:
	var info = _class_index().get(cls)
	if info == null:
		return null
	return load(info.path)


static func is_subclass(cls: StringName, base: StringName) -> bool:
	var idx := _class_index()
	var cur := cls
	while cur != &"" and idx.has(cur):
		if cur == base:
			return true
		cur = StringName(idx[cur].base)
	return cur == base


## Все классы-наследники base (для выпадающих списков редактора).
static func subclasses_of(base: StringName) -> Array[StringName]:
	var out: Array[StringName] = []
	for cls in _class_index():
		if cls != base and is_subclass(cls, base):
			out.append(cls)
	out.sort()
	return out
