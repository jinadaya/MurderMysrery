class_name DioramaView
extends Control
## Экран диорамы (уровень 2 расследования). Показывает 3D-комнату в
## пиксельном стиле, крутит её на Q/E, подсвечивает и выбирает объекты.
##
## Ничего не знает о слотах и картах: по клику на объект он только шлёт
## EventBus.interactable_activated(inspectable). Экран расследования
## (или любой другой подписчик) решает, что с этим делать.
##
## Пиксельность: 3D рисуется в SubViewport уменьшенного размера
## (stretch_shrink = pixel_size) и растягивается без сглаживания.

signal back_pressed

## Во сколько раз уменьшено разрешение 3D (размер «пикселя»).
@export_range(1, 8) var pixel_size: int = 3:
	set(v):
		pixel_size = v
		if is_node_ready():
			_container.stretch_shrink = v
## Сцена комнаты для запуска без дела (песочница диорамы).
@export var preview_room: PackedScene

@onready var _container: SubViewportContainer = %ViewportContainer
@onready var _viewport: SubViewport = %SubViewport
@onready var _rig: DioramaCameraRig = %CameraRig
@onready var _room_holder: Node3D = %RoomHolder
@onready var _title: Label = %Title
@onready var _hover_label: Label = %HoverLabel
@onready var _rotate_left: Button = %RotateLeft
@onready var _rotate_right: Button = %RotateRight
@onready var _back: Button = %Back

var room: DioramaRoom
var location: LocationData
var _hovered: Pickable3D
## Пока открыт крупный план объекта — диорама не реагирует на клики и Q/E.
var input_locked := false


func _ready() -> void:
	_container.stretch_shrink = pixel_size
	_rotate_left.pressed.connect(func(): rotate_view(-1))
	_rotate_right.pressed.connect(func(): rotate_view(1))
	_back.pressed.connect(func(): back_pressed.emit())
	_rig.view_changed.connect(_update_walls)
	_rig.rotation_finished.connect(func(s): EventBus.diorama_rotated.emit(s))
	_hover_label.text = ""
	if preview_room != null and room == null:
		show_room(preview_room, "Песочница диорамы")


## Показать локацию дела.
func show_location(loc: LocationData) -> void:
	location = loc
	if loc.diorama_scene == null:
		push_warning("У локации %s нет diorama_scene" % loc.id)
		_clear_room()
		_title.text = loc.title
		return
	show_room(loc.diorama_scene, loc.title)


## Показать произвольную сцену комнаты.
func show_room(scene: PackedScene, title: String = "") -> void:
	_clear_room()
	var inst := scene.instantiate()
	if not inst is DioramaRoom:
		push_error("Корень сцены диорамы должен быть DioramaRoom")
		inst.queue_free()
		return
	room = inst
	_room_holder.add_child(room)
	_rig.frame_room(room.get_focus_point(), room.room_size)
	_title.text = title
	_update_walls()


func _clear_room() -> void:
	_set_hovered(null)
	if room != null:
		room.queue_free()
		room = null


func rotate_view(dir: int) -> void:
	_set_hovered(null)
	_rig.rotate_step(dir)


## Приблизить камеру к объекту (при открытии крупного плана).
func focus_inspectable(insp: InspectableData) -> void:
	if room == null:
		return
	var node := room.find_interactable(insp.id)
	if node != null:
		_rig.focus_on(node.global_position, room.focus_zoom)


func focus_character(suspect: SuspectData) -> void:
	if room == null:
		return
	var node := room.find_character(suspect.id)
	if node != null:
		_rig.focus_on(node.global_position + Vector3(0, 1.0, 0), room.focus_zoom)


func reset_focus() -> void:
	_rig.reset_focus()


func _update_walls() -> void:
	if room != null:
		room.update_walls(_rig.view_dir())


func _unhandled_input(event: InputEvent) -> void:
	if not is_visible_in_tree() or input_locked:
		return
	if event.is_action_pressed(&"rotate_left"):
		rotate_view(-1)
		get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed(&"rotate_right"):
		rotate_view(1)
		get_viewport().set_input_as_handled()
		return
	if event is InputEventMouseMotion:
		_set_hovered(_pick(event.position))
	elif event.is_action_pressed(&"interact") and event is InputEventMouseButton:
		var hit := _pick(event.position)
		_set_hovered(hit)
		if hit != null:
			get_viewport().set_input_as_handled()
			hit.activate()


## Луч из камеры в точку экрана -> Pickable3D или null.
func _pick(screen_pos: Vector2) -> Pickable3D:
	if room == null or _rig.is_rotating():
		return null
	# Экранные координаты -> координаты маленького SubViewport.
	var local := _container.get_global_transform_with_canvas().affine_inverse() * screen_pos
	if not Rect2(Vector2.ZERO, _container.size).has_point(local):
		return null
	var vp_pos := local / float(_container.stretch_shrink)
	var cam := _rig.camera
	var from := cam.project_ray_origin(vp_pos)
	var to := from + cam.project_ray_normal(vp_pos) * 200.0
	var q := PhysicsRayQueryParameters3D.create(from, to, Pickable3D.PICK_LAYER)
	q.collide_with_areas = true
	q.collide_with_bodies = false
	var space := cam.get_world_3d().direct_space_state
	# Пропускаем объекты, спрятанные стеной, и ищем дальше по лучу.
	var exclude: Array[RID] = []
	for i in 8:
		q.exclude = exclude
		var hit := space.intersect_ray(q)
		if hit.is_empty():
			return null
		var col = hit.collider
		if col is Pickable3D and col.is_pickable():
			return col
		exclude.append(hit.rid)
	return null


func _set_hovered(node: Pickable3D) -> void:
	if node == _hovered:
		return
	if _hovered != null and is_instance_valid(_hovered):
		_hovered.set_hovered(false)
	_hovered = node
	if node != null:
		node.set_hovered(true)
		_hover_label.text = node.get_title()
		if node is Interactable3D:
			EventBus.interactable_hovered.emit(node.inspectable)
	else:
		_hover_label.text = ""
		EventBus.interactable_hovered.emit(null)
