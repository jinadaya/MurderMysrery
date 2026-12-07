@tool
class_name DioramaCameraRig
extends Node3D
## Камера диорамы: смотрит на комнату из угла (базовый поворот 45°) и
## вращается шагами по 90° (Q/E). Ортографическая проекция — как у
## классических изометрических диорам.
##
## Устройство:
##   DioramaCameraRig (этот узел, вращается по Y — «yaw»)
##     └ Camera3D (создаётся автоматически, наклонена на pitch_degrees)

signal rotation_started(step: int)
signal rotation_finished(step: int)
## Каждый кадр, пока камера поворачивается/двигается.
signal view_changed

## Базовый поворот: 45° = комната видна «из угла».
@export var base_yaw_degrees: float = 45.0
## Наклон камеры вниз. -30…-35 — классический изометрический вид.
@export_range(-89.0, -5.0) var pitch_degrees: float = -32.0
## Масштаб ортографической камеры (сколько метров по вертикали в кадре).
@export var ortho_size: float = 9.0
@export var distance: float = 20.0
## Длительность поворота на 90°, сек.
@export var rotate_duration: float = 0.35
@export var rotate_transition: Tween.TransitionType = Tween.TRANS_CUBIC
## Привязка камеры к пиксельной сетке — убирает «дрожание» пикселей при
## перемещении (раздел 10, «Пиксельная графика на 3D»).
@export var snap_to_pixels: bool = true

## Текущий шаг поворота 0..3.
var step: int = 0
var camera: Camera3D

var _yaw: float = 0.0
var _target_yaw: float = 0.0
var _tween: Tween
var _focus_tween: Tween
var _pivot: Vector3 = Vector3.ZERO
var _default_pivot: Vector3 = Vector3.ZERO
var _default_size: float = 9.0
var _queued_dir := 0


func _ready() -> void:
	camera = get_node_or_null("Camera3D")
	if camera == null:
		camera = Camera3D.new()
		camera.name = "Camera3D"
		add_child(camera)
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = ortho_size
	camera.near = 0.05
	camera.far = distance * 3.0
	_default_size = ortho_size
	_yaw = deg_to_rad(base_yaw_degrees)
	_target_yaw = _yaw
	_apply()


## Настроить под комнату: центр вращения и масштаб.
func frame_room(center: Vector3, room_size: Vector3) -> void:
	_default_pivot = center
	_pivot = center
	# Диагональ комнаты в изометрии + запас.
	var diag := Vector2(room_size.x, room_size.z).length()
	_default_size = max(diag * 0.75 + room_size.y * 0.5, 3.0)
	ortho_size = _default_size
	if camera:
		camera.size = ortho_size
	_apply()


## dir = -1 (Q, против часовой) или +1 (E, по часовой).
func rotate_step(dir: int) -> void:
	if is_rotating():
		_queued_dir = dir # одно нажатие «в запас», чтобы быстрые Q-Q не терялись
		return
	step = posmod(step + dir, 4)
	_target_yaw = _yaw + deg_to_rad(90.0) * dir
	rotation_started.emit(step)
	_tween = create_tween()
	_tween.tween_method(_set_yaw, _yaw, _target_yaw, rotate_duration) \
		.set_trans(rotate_transition).set_ease(Tween.EASE_IN_OUT)
	_tween.finished.connect(_on_rotation_done)


func is_rotating() -> bool:
	return _tween != null and _tween.is_running()


func _on_rotation_done() -> void:
	# Убираем накопление ошибки: yaw ровно base + step*90.
	_yaw = deg_to_rad(base_yaw_degrees + step * 90.0)
	_apply()
	rotation_finished.emit(step)
	if _queued_dir != 0:
		var d := _queued_dir
		_queued_dir = 0
		rotate_step(d)


func _set_yaw(v: float) -> void:
	_yaw = v
	_apply()


## Плавно приблизиться к точке (объекту).
func focus_on(world_pos: Vector3, zoom: float = 0.45, duration: float = 0.35) -> void:
	_tween_focus(world_pos, _default_size * zoom, duration)


func reset_focus(duration: float = 0.3) -> void:
	_tween_focus(_default_pivot, _default_size, duration)


func _tween_focus(pivot: Vector3, size: float, duration: float) -> void:
	if _focus_tween:
		_focus_tween.kill()
	_focus_tween = create_tween().set_parallel()
	_focus_tween.tween_method(_set_pivot, _pivot, pivot, duration) \
		.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_focus_tween.tween_method(_set_size, ortho_size, size, duration) \
		.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)


func _set_pivot(p: Vector3) -> void:
	_pivot = p
	_apply()


func _set_size(s: float) -> void:
	ortho_size = s
	camera.size = s


## Направление от центра комнаты к камере по горизонтали — для стен.
func view_dir() -> Vector3:
	var d := Vector3(sin(_yaw), 0.0, cos(_yaw))
	return d.normalized()


func _apply() -> void:
	if camera == null:
		return
	rotation = Vector3(0.0, _yaw, 0.0)
	camera.rotation = Vector3(deg_to_rad(pitch_degrees), 0.0, 0.0)
	camera.position = Vector3(0.0, 0.0, distance).rotated(Vector3.RIGHT, deg_to_rad(pitch_degrees))
	var p := _pivot
	if snap_to_pixels and not Engine.is_editor_hint():
		p = _snap(p)
	position = p
	view_changed.emit()


## Округляем положение центра в плоскости экрана до размера одного
## пикселя рендера: так соседние кадры попадают в ту же пиксельную сетку.
func _snap(p: Vector3) -> Vector3:
	var vp := get_viewport()
	if vp == null:
		return p
	var h := float(vp.get_visible_rect().size.y)
	if h <= 0.0:
		return p
	var texel := ortho_size / h
	var basis_cam := Basis.from_euler(Vector3(deg_to_rad(pitch_degrees), _yaw, 0.0))
	var local := basis_cam.inverse() * p
	local.x = round(local.x / texel) * texel
	local.y = round(local.y / texel) * texel
	return basis_cam * local
