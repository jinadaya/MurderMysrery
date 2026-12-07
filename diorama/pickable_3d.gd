@tool
class_name Pickable3D
extends Area3D
## Базовый класс всего, на что можно кликнуть в диораме: объектов со
## слотами (Interactable3D) и персонажей (Character3D).
## DioramaView пускает луч по слою PICK_LAYER и вызывает activate().
##
## Наследнику нужно переопределить get_title(), activate() и, по желанию,
## _apply_highlight() — как выглядит подсветка при наведении.

## Слой физики для лучей диорамы.
const PICK_LAYER := 1 << 1

var _hovered := false
var _blocked_by_wall := false


func _ready() -> void:
	collision_layer = PICK_LAYER
	collision_mask = 0
	monitoring = false


func is_pickable() -> bool:
	return is_visible_in_tree() and input_ray_pickable and not _blocked_by_wall


## Вызывается стеной DioramaWall, когда она прячется/появляется.
func set_blocked_by_wall(blocked: bool) -> void:
	_blocked_by_wall = blocked
	if blocked:
		set_hovered(false)


func set_hovered(on: bool) -> void:
	if on == _hovered:
		return
	_hovered = on
	_apply_highlight(on)


func _apply_highlight(_on: bool) -> void:
	pass


func activate() -> void:
	pass


func get_title() -> String:
	return name


func _has_shape() -> bool:
	for c in get_children():
		if c is CollisionShape3D:
			return true
	return false
