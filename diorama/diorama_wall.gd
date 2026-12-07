@tool
class_name DioramaWall
extends Node3D
## Стена диорамы. Когда стена оказывается «спереди» (между камерой и
## комнатой), она прячется ВМЕСТЕ со всеми дочерними узлами: картинами,
## полками, окнами, объектами-Interactable3D.
##
## Как пользоваться:
##   1. Добавьте узел DioramaWall в сцену комнаты.
##   2. Поверните его так, чтобы локальная ось +Z (синяя стрелка) смотрела
##      НАРУЖУ из комнаты.
##   3. Всё, что «висит» на стене, делайте дочерним узлом стены.
## Комната (DioramaRoom) найдёт стену сама.

signal visibility_toggled(hidden: bool)

## Порог: стена прячется, когда направление «наружу» совпадает с
## направлением на камеру сильнее этого значения (-1..1). 0 = ровно на
## середине поворота.
@export_range(-1.0, 1.0) var hide_threshold: float = 0.0
## Никогда не прятать (например, низкая перегородка).
@export var never_hide: bool = false

var is_hidden_by_camera := false


func _enter_tree() -> void:
	add_to_group(&"diorama_wall")


## Направление «наружу» в мировых координатах, по горизонтали.
func outward() -> Vector3:
	var z := global_basis.z
	z.y = 0.0
	return z.normalized()


## view_dir — направление от комнаты к камере (горизонтальное).
func update_for_view(view_dir: Vector3) -> void:
	var should_hide := not never_hide and outward().dot(view_dir) > hide_threshold
	if should_hide == is_hidden_by_camera:
		return
	is_hidden_by_camera = should_hide
	visible = not should_hide
	_set_picking(self, not should_hide)
	visibility_toggled.emit(should_hide)


## Спрятанные объекты не должны ловить клики: отключаем луч у всех
## CollisionObject3D внутри стены.
func _set_picking(node: Node, enabled: bool) -> void:
	for child in node.get_children():
		if child is CollisionObject3D:
			child.input_ray_pickable = enabled
			if child.has_method("set_blocked_by_wall"):
				child.set_blocked_by_wall(not enabled)
		_set_picking(child, enabled)
