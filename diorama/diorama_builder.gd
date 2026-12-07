class_name DioramaBuilder
extends RefCounted
## Сборка диорам-заглушек кодом: пол, четыре стены DioramaWall, коробки,
## Interactable3D и Character3D. Этим пользуются генераторы дел
## (tools/case_builder.gd) и загрузчик дел из JSON — чтобы комнату можно было
## описать данными, не открывая редактор.
##
## Координаты: комната с центром в (0, 0, 0), пол на y = 0. У стены +Z смотрит
## НАРУЖУ, поэтому предметы на стене ставятся с отрицательным z (внутрь).
##   var r := DioramaBuilder.room("Kitchen", Vector3(5, 2.8, 4), пол, стены)
##   DioramaBuilder.interactable(r.walls.north, "Safe", insp, размер, позиция, цвет)
##   var scene := DioramaBuilder.pack(r.room)


static func mat(color: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = 0.9
	return m


static func box(parent: Node, n: String, size: Vector3, pos: Vector3, color: Color) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = n
	var mesh := BoxMesh.new()
	mesh.size = size
	mesh.material = mat(color)
	mi.mesh = mesh
	mi.position = pos
	parent.add_child(mi)
	return mi


## Interactable3D с одной коробкой-заглушкой и формой для клика.
static func interactable(parent: Node, n: String, data: InspectableData, size: Vector3, pos: Vector3, color: Color) -> Interactable3D:
	var a := Interactable3D.new()
	a.name = n
	a.inspectable = data
	a.position = pos
	parent.add_child(a)
	box(a, "Mesh", size, Vector3(0, size.y / 2.0, 0), color)
	var cs := CollisionShape3D.new()
	cs.name = "Shape"
	var shape := BoxShape3D.new()
	shape.size = size + Vector3(0.1, 0.1, 0.1)
	cs.shape = shape
	cs.position = Vector3(0, size.y / 2.0, 0)
	a.add_child(cs)
	return a


## Стена: узел DioramaWall на краю комнаты, +Z смотрит наружу.
static func wall(room: Node, n: String, length: float, height: float, pos: Vector3, yaw_deg: float, color: Color) -> DioramaWall:
	var w := DioramaWall.new()
	w.name = n
	w.position = pos
	w.rotation_degrees = Vector3(0, yaw_deg, 0)
	room.add_child(w)
	# Стены не отбрасывают тень, иначе пол комнаты будет в тени от них.
	box(w, "WallMesh", Vector3(length, height, 0.2), Vector3(0, height / 2.0, 0), color).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	box(w, "Baseboard", Vector3(length, 0.15, 0.06), Vector3(0, 0.075, -0.12), color.darkened(0.4)).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return w


static func room(n: String, size: Vector3, floor_color: Color, wall_color: Color) -> Dictionary:
	var room := DioramaRoom.new()
	room.name = n
	room.room_size = size
	box(room, "Floor", Vector3(size.x, 0.2, size.z), Vector3(0, -0.1, 0), floor_color).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var hx := size.x / 2.0
	var hz := size.z / 2.0
	var walls := {
		north = wall(room, "WallNorth", size.x, size.y, Vector3(0, 0, -hz), 180, wall_color),
		south = wall(room, "WallSouth", size.x, size.y, Vector3(0, 0, hz), 0, wall_color),
		east = wall(room, "WallEast", size.z, size.y, Vector3(hx, 0, 0), 90, wall_color.darkened(0.08)),
		west = wall(room, "WallWest", size.z, size.y, Vector3(-hx, 0, 0), -90, wall_color.darkened(0.08)),
	}
	return {room = room, walls = walls}


## Персонаж — 2D-спрайт в диораме (заглушка-силуэт, пока нет арта).
static func character(parent: Node, n: String, sus: SuspectData, pos: Vector3) -> Character3D:
	var c := Character3D.new()
	c.name = n
	c.suspect = sus
	c.position = pos
	parent.add_child(c)
	return c



## Упаковать собранную комнату в PackedScene (комната после этого удаляется).
static func pack(room: Node) -> PackedScene:
	_set_owner(room, room)
	var ps := PackedScene.new()
	var err := ps.pack(room)
	if err != OK:
		push_error("DioramaBuilder.pack: %s" % err)
	room.free()
	return ps


static func _set_owner(node: Node, owner_node: Node) -> void:
	for c in node.get_children():
		c.owner = owner_node
		_set_owner(c, owner_node)
