@tool
class_name DioramaRoom
extends Node3D
## Корень сцены диорамы (одной локации). Хранит размеры для камеры и
## управляет стенами. Сама комната стоит ровно по осям, а «поворот на 45°»
## даёт камера: она смотрит из угла (базовый угол 45°) и вращается шагами
## по 90°.

## Размер комнаты (X, высота, Z) — для подгонки масштаба камеры.
@export var room_size: Vector3 = Vector3(6, 3, 6)
## Центр, вокруг которого вращается камера (в координатах комнаты).
@export var focus_offset: Vector3 = Vector3(0, 0.8, 0)
## Как близко камера при приближении к объекту (доля от обычного масштаба).
@export_range(0.1, 1.0) var focus_zoom: float = 0.45


func get_walls() -> Array[DioramaWall]:
	var out: Array[DioramaWall] = []
	_collect_walls(self, out)
	return out


func _collect_walls(node: Node, out: Array[DioramaWall]) -> void:
	for c in node.get_children():
		if c is DioramaWall:
			out.append(c)
		_collect_walls(c, out)


func get_interactables() -> Array[Interactable3D]:
	var out: Array[Interactable3D] = []
	_collect_interactables(self, out)
	return out


func _collect_interactables(node: Node, out: Array[Interactable3D]) -> void:
	for c in node.get_children():
		if c is Interactable3D:
			out.append(c)
		_collect_interactables(c, out)


func find_interactable(inspectable_id: StringName) -> Interactable3D:
	for i in get_interactables():
		if i.inspectable != null and i.inspectable.id == inspectable_id:
			return i
	return null


func get_characters() -> Array[Character3D]:
	var out: Array[Character3D] = []
	_collect_characters(self, out)
	return out


func _collect_characters(node: Node, out: Array[Character3D]) -> void:
	for c in node.get_children():
		if c is Character3D:
			out.append(c)
		_collect_characters(c, out)


func find_character(suspect_id: StringName) -> Character3D:
	for c in get_characters():
		if c.suspect != null and c.suspect.id == suspect_id:
			return c
	return null


## view_dir — горизонтальное направление от комнаты к камере.
func update_walls(view_dir: Vector3) -> void:
	for w in get_walls():
		w.update_for_view(view_dir)


func get_focus_point() -> Vector3:
	return global_transform * focus_offset
