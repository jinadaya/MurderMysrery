class_name RoomLayout
extends RefCounted
## Диорама-заглушка из описания "room" в case.json (см. CaseJson._build_room).
## Всё, что не описано, расставляется само: объекты вдоль северной стены и
## по полу, персонажи ближе к зрителю. Так новое дело можно сразу сыграть,
## а настоящую комнату сделать позже и указать в "diorama_scene".

const WALLS := ["north", "south", "east", "west"]
const PALETTE := [
	Color(0.55, 0.35, 0.25), Color(0.35, 0.45, 0.55), Color(0.5, 0.42, 0.3),
	Color(0.4, 0.5, 0.35), Color(0.6, 0.55, 0.4), Color(0.45, 0.35, 0.5),
]


static func build(loc: LocationData, spec: Dictionary, warn: Callable) -> PackedScene:
	var placed := {}
	var objects: Array = spec.get("objects", []) if spec.get("objects") is Array else []
	var chars: Array = spec.get("characters", []) if spec.get("characters") is Array else []
	var auto_insp: Array[InspectableData] = []
	for i in loc.inspectables:
		if i != null and not _mentions(objects, "inspectable", String(i.id)):
			auto_insp.append(i)
	var auto_sus: Array[SuspectData] = []
	for s in loc.suspects:
		if s != null and not _mentions(chars, "suspect", String(s.id)):
			auto_sus.append(s)

	var default_w: float = clamp(4.0 + auto_insp.size() * 0.8, 5.0, 9.0)
	var size := _vec3(spec.get("size"), Vector3(default_w, 2.8, default_w * 0.8))
	var floor_c := _color(spec.get("floor"), Color(0.42, 0.38, 0.33))
	var wall_c := _color(spec.get("walls"), Color(0.6, 0.56, 0.48))
	var name := String(loc.id).to_pascal_case() if loc.id != &"" else "Room"
	var r := DioramaBuilder.room(name, size, floor_c, wall_c)
	var room: Node3D = r.room
	var walls: Dictionary = r.walls

	for i in objects.size():
		var o = objects[i]
		if not (o is Dictionary):
			warn.call("objects[%d]: ожидается объект." % i)
			continue
		var parent: Node3D = room
		var wall_name := str(o.get("wall", ""))
		if wall_name != "":
			if not walls.has(wall_name):
				warn.call("objects[%d]: стена \"%s\" — бывают north/south/east/west." % [i, wall_name])
			else:
				parent = walls[wall_name]
		var osize := _vec3(o.get("size"), Vector3(0.9, 1.0, 0.6))
		var pos := _vec3(o.get("pos"), Vector3(0, 0, -0.4) if parent != room else Vector3.ZERO)
		var col := _color(o.get("color"), PALETTE[i % PALETTE.size()])
		var iid := str(o.get("inspectable", ""))
		if iid != "":
			var insp := _find_insp(loc, iid)
			if insp == null:
				warn.call("objects[%d]: объекта '%s' нет в inspectables этой локации." % [i, iid])
				continue
			DioramaBuilder.interactable(parent, str(o.get("name", iid.to_pascal_case())), insp, osize, pos, col)
		else:
			DioramaBuilder.box(parent, str(o.get("name", "Decor%d" % i)), osize, pos + Vector3(0, osize.y / 2.0, 0), col)

	# Автоматическая расстановка: сначала вдоль северной стены, потом по полу.
	var n := auto_insp.size()
	var per_wall := int(ceil(n / 2.0)) if n > 2 else n
	for k in n:
		var insp := auto_insp[k]
		var col: Color = PALETTE[k % PALETTE.size()]
		var nm := String(insp.id).to_pascal_case()
		if k < per_wall:
			var x := lerpf(-size.x / 2.0 + 0.9, size.x / 2.0 - 0.9, (k + 0.5) / per_wall) if per_wall > 1 else 0.0
			DioramaBuilder.interactable(walls.north, nm, insp, Vector3(0.9, 1.2, 0.6), Vector3(-x, 0, -0.45), col)
		else:
			var j := k - per_wall
			var cnt := n - per_wall
			var x := lerpf(-size.x / 2.0 + 1.0, size.x / 2.0 - 1.0, (j + 0.5) / cnt) if cnt > 1 else 0.0
			DioramaBuilder.interactable(room, nm, insp, Vector3(0.9, 0.7, 0.7), Vector3(x, 0, -0.1), col)

	for i in chars.size():
		var c = chars[i]
		if not (c is Dictionary):
			continue
		var sid := str(c.get("suspect", ""))
		var sus: SuspectData = null
		for s in loc.suspects:
			if s != null and String(s.id) == sid:
				sus = s
		if sus == null:
			warn.call("characters[%d]: персонажа '%s' нет в suspects этой локации." % [i, sid])
			continue
		DioramaBuilder.character(room, sid.to_pascal_case(), sus, _vec3(c.get("pos"), Vector3(0, 0, size.z / 4.0)))
	for k in auto_sus.size():
		var x := lerpf(-size.x / 2.0 + 1.0, size.x / 2.0 - 1.0, (k + 0.5) / auto_sus.size()) if auto_sus.size() > 1 else size.x / 4.0
		DioramaBuilder.character(room, String(auto_sus[k].id).to_pascal_case(), auto_sus[k], Vector3(x, 0, size.z / 2.0 - 0.9))
	return DioramaBuilder.pack(room)


static func _mentions(list: Array, key: String, id: String) -> bool:
	for o in list:
		if o is Dictionary and str(o.get(key, "")) == id:
			return true
	return false


static func _find_insp(loc: LocationData, iid: String) -> InspectableData:
	for i in loc.inspectables:
		if i != null and String(i.id) == iid:
			return i
	return null


static func _vec3(v, def: Vector3) -> Vector3:
	if v is Array and v.size() == 3:
		return Vector3(v[0], v[1], v[2])
	return def


static func _color(v, def: Color) -> Color:
	if v is String and Color.html_is_valid(v):
		return Color.html(v)
	return def
