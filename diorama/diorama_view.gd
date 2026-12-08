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

## Крупный план объекта «на уровне глаз» (см. enter_closeup).
signal closeup_arrived
signal closeup_left

## Настройки вида у объекта (метры и градусы).
@export_group("Крупный план")
## Угол обзора камеры комнаты по вертикали.
@export var closeup_fov := 55.0
## Где по высоте экрана центр объекта (0 — верх, 1 — низ).
@export_range(0.1, 0.6) var closeup_object_screen_v := 0.22
## Какую долю высоты экрана занимает объект.
@export_range(0.2, 0.8) var closeup_object_screen_h := 0.34
## Высота глаз камеры комнаты.
@export var closeup_eye_height := 1.4
## Коврик: угол взгляда на него сверху (90 — строго сверху).
@export_range(30.0, 90.0) var mat_view_elevation := 58.0
## Коврик: доля ширины экрана.
@export_range(0.3, 1.0) var mat_screen_width := 0.6
## Коврик: где по высоте экрана его центр.
@export_range(0.3, 0.9) var mat_screen_v := 0.52
## Зазор между объектом и дальним краем коврика (по полу).
@export var closeup_mat_gap := 0.25
## Длительность пролёта камеры.
@export var closeup_duration := 0.8

## Открыт ли сейчас крупный план (или камера летит к нему/от него).
var in_closeup := false
var mat: InspectMat
var closeup_camera: Camera3D
var _crisp_box: SubViewportContainer
var _crisp_cam: Camera3D
var _closeup_tween: Tween
var _swoop := {}
var _hidden_nodes: Array[Node3D] = []
var _blockers_hidden := false
## Солнце диорамы и его исходная дальность теней (на время пролёта меняем).
var _sun: DirectionalLight3D
var _sun_max_distance := 100.0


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


# ------------------------------------------------------------------ крупный план

## Камера слетает из изометрии к объекту и встаёт «на уровень глаз»;
## на полу перед объектом появляется игровой коврик (InspectMat) на
## slot_count слотов. Возвращает коврик сразу, пролёт идёт в фоне
## (по окончании — сигнал closeup_arrived).
##
## Камер две: камера комнаты (пиксельная) смотрит на объект, чёткая —
## на коврик, круче сверху. Так объект виден целиком, а карты читаются.
func enter_closeup(insp: InspectableData, slot_count: int) -> InspectMat:
	if in_closeup:
		_finish_closeup_now()
	in_closeup = true
	_set_overlay_visible(false)
	_set_hovered(null)
	var node: Interactable3D = room.find_interactable(insp.id) if room else null

	mat = InspectMat.new()
	mat.name = "InspectMat"
	(room if room else _room_holder).add_child(mat)
	mat.build(slot_count)
	var pose := _closeup_pose(node)
	mat.global_transform = pose.mat
	for f in mat.all_faces() + [mat.rug]:
		f.set_alpha(0.0)

	_hide_blockers(pose, node)

	closeup_camera = Camera3D.new()
	closeup_camera.name = "CloseupCamera"
	closeup_camera.near = 0.05
	closeup_camera.cull_mask = 0xFFFFF & ~InspectMat.FACE_LAYER
	_rig.get_parent().add_child(closeup_camera)
	_build_crisp_layer()
	_crisp_cam.fov = closeup_fov
	_crisp_cam.global_transform = pose.mat_camera

	var cam := _rig.camera
	# Узкий объектив издалека почти не отличается от изометрии — поэтому
	# первый кадр пролёта совпадает с видом диорамы.
	var fov0 := 5.0
	_swoop = {
		basis0 = cam.global_basis.orthonormalized(), target0 = _rig.global_position,
		h0 = _rig.ortho_size, fov0 = fov0,
		basis1 = pose.camera.basis, target1 = pose.target,
		fov1 = closeup_fov,
		dir0 = _rig.view_dir(), dir1 = pose.forward,
		h1 = 2.0 * pose.camera.origin.distance_to(pose.target) * tan(deg_to_rad(closeup_fov) / 2.0),
	}
	closeup_camera.far = (_swoop.h0 / 2.0) / tan(deg_to_rad(fov0) / 2.0) + 60.0
	_sun = _rig.get_node_or_null("Sun") as DirectionalLight3D
	if _sun:
		_sun_max_distance = _sun.directional_shadow_max_distance
	_apply_swoop(0.0)
	closeup_camera.current = true
	_run_swoop(0.0, 1.0, func():
		if mat == null:
			return
		for f in mat.all_faces() + [mat.rug]:
			var tw := create_tween()
			tw.tween_method(f.set_alpha, 0.0, 1.0, 0.2)
		closeup_arrived.emit())
	return mat


## Обратно в изометрию: коврик исчезает, камера улетает назад.
func exit_closeup() -> void:
	if not in_closeup:
		return
	if mat:
		for f in mat.all_faces() + [mat.rug]:
			var tw := create_tween()
			tw.tween_method(f.set_alpha, f.get_alpha(), 0.0, 0.15)
	_set_overlay_visible(true)
	_run_swoop(1.0, 0.0, _finish_closeup_now)


func _finish_closeup_now() -> void:
	if _closeup_tween:
		_closeup_tween.kill()
	if mat:
		mat.queue_free()
		mat = null
	if closeup_camera:
		closeup_camera.queue_free()
		closeup_camera = null
	if _crisp_box:
		_crisp_box.queue_free()
		_crisp_box = null
		_crisp_cam = null
	_set_blockers_hidden(false)
	_hidden_nodes.clear()
	if _sun:
		_sun.directional_shadow_max_distance = _sun_max_distance
		_sun = null
	_rig.camera.current = true
	in_closeup = false
	_swoop = {}
	_update_walls()
	closeup_left.emit()


## Точка коврика (мир) -> глобальные экранные координаты.
func closeup_to_screen(world: Vector3) -> Vector2:
	if _crisp_cam == null:
		return Vector2.ZERO
	return _crisp_box.get_global_transform_with_canvas() * _crisp_cam.unproject_position(world)


## Летит ли ещё камера.
func is_swooping() -> bool:
	return _closeup_tween != null and _closeup_tween.is_running()


## Угол (рад) от оси камеры до точки на высоте v экрана (0 — верх, 1 — низ).
static func _screen_v_angle(v: float, fov_deg: float) -> float:
	return atan((v - 0.5) * 2.0 * tan(deg_to_rad(fov_deg) / 2.0))


## Где встанут камеры и коврик. forward — по полу от объекта к игроку.
func _closeup_pose(node: Interactable3D) -> Dictionary:
	var center := room.get_focus_point() if room else Vector3.ZERO
	var obj_pos := node.global_position if node else center
	var forward := Vector3.ZERO
	if node and node.closeup_direction != Vector3.ZERO:
		forward = node.global_basis * node.closeup_direction
	elif node and _wall_of(node):
		forward = -_wall_of(node).outward()
	else:
		# Объект посреди комнаты: подходим с той стороны, откуда смотрели.
		forward = _rig.view_dir()
	forward.y = 0.0
	forward = forward.normalized() if forward.length() > 0.01 else Vector3.BACK
	var right := Vector3.UP.cross(forward).normalized()
	# Размеры объекта: насколько выступает к игроку, высота, ширина.
	var front := 0.3
	var bottom := obj_pos.y
	var top := obj_pos.y + 1.0
	var width := 1.0
	if node:
		var box := _visual_aabb(node)
		if box.size != Vector3.ZERO:
			front = -INF
			var lo := INF
			var hi := -INF
			for i in 8:
				var pt := box.get_endpoint(i)
				front = max(front, (pt - obj_pos).dot(forward))
				lo = min(lo, (pt - obj_pos).dot(right))
				hi = max(hi, (pt - obj_pos).dot(right))
			bottom = box.position.y
			top = box.end.y
			width = hi - lo
	var ground := Vector3(obj_pos.x, 0.0, obj_pos.z)
	var obj_front := ground + forward * front

	# Камера комнаты: объект целиком в верхней части кадра.
	var half := deg_to_rad(closeup_fov) / 2.0
	var aspect := 16.0 / 9.0
	var vp_size := Vector2(_container.size) if _container else Vector2.ZERO
	if vp_size.y > 0:
		aspect = vp_size.x / vp_size.y
	var obj_h: float = max(top - min(bottom, 0.0), 0.4)
	var dist_h := obj_h / (2.0 * tan(half) * closeup_object_screen_h)
	var dist_w := width / (2.0 * tan(half) * aspect * 0.7)
	var dist: float = clamp(max(dist_h, dist_w), 2.4, 6.0)
	var obj_center: Vector3 = obj_front + Vector3.UP * ((min(bottom, 0.0) + top) / 2.0)
	var eye := obj_center + forward * dist
	# Низкие предметы (тело на полу) — смотрим чуть ниже, не в упор сверху.
	eye.y = min(closeup_eye_height, top + 0.8)
	var to_obj := obj_center - eye
	var a := atan2(-to_obj.y, Vector2(to_obj.x, to_obj.z).length()) # вниз от горизонта
	var pitch := a - _screen_v_angle(closeup_object_screen_v, closeup_fov)
	var look := (-forward).rotated(right, -pitch)
	var cam_t := Transform3D(Basis.IDENTITY, eye).looking_at(eye + look, Vector3.UP)
	var target := eye + look * dist

	# Коврик лежит на полу перед объектом.
	var depth := mat.rug_size.y if mat else 0.84
	var mat_w := mat.rug_size.x if mat else 2.0
	var mat_center := ground + forward * (front + closeup_mat_gap + depth / 2.0)
	var mat_t := Transform3D(Basis(right, Vector3.UP, forward), mat_center)
	# Чёткая камера коврика: сверху под углом, коврик на mat_screen_v.
	var tan_hx := tan(half) * aspect
	var r := (mat_w / 2.0) / (mat_screen_width * tan_hx)
	var el := deg_to_rad(mat_view_elevation)
	var mat_eye := mat_center + forward * r * cos(el) + Vector3.UP * r * sin(el)
	var mpitch := el - _screen_v_angle(mat_screen_v, closeup_fov)
	var mlook := (-forward).rotated(right, -mpitch)
	var mat_cam := Transform3D(Basis.IDENTITY, mat_eye).looking_at(mat_eye + mlook, Vector3.UP)
	return {
		forward = forward,
		mat = mat_t,
		camera = cam_t,
		target = target,
		eye = eye,
		obj_center = obj_center,
		mat_camera = mat_cam,
	}


func _wall_of(node: Node) -> DioramaWall:
	var p := node.get_parent()
	while p != null and p != room:
		if p is DioramaWall:
			return p
		p = p.get_parent()
	return null


func _visual_aabb(node: Node3D) -> AABB:
	var out := AABB()
	var first := true
	for c in node.find_children("*", "VisualInstance3D", true, false):
		if c is Label3D or not c.visible:
			continue
		var b: AABB = c.global_transform * c.get_aabb()
		out = b if first else out.merge(b)
		first = false
	return out


## Находим персонажей и предметы между камерой и объектом. Прячутся они
## посреди пролёта (_set_blockers_hidden), а не в первом кадре — без рывка.
func _hide_blockers(pose: Dictionary, keep: Node) -> void:
	if room == null:
		return
	var a: Vector3 = pose.eye
	a.y = 0
	var b: Vector3 = pose.obj_center
	b.y = 0
	var nodes: Array = []
	nodes.append_array(room.get_characters())
	nodes.append_array(room.get_interactables())
	for n in nodes:
		if n == keep or not n.visible:
			continue
		var p: Vector3 = n.global_position
		p.y = 0
		var seg := Geometry3D.get_closest_point_to_segment(p, a, b)
		var r := 0.9
		var box := _visual_aabb(n)
		if box.size != Vector3.ZERO:
			r += max(box.size.x, box.size.z) / 2.0
		if seg.distance_to(p) < r and p.distance_to(b) > 0.3:
			_hidden_nodes.append(n)


## Чёткий слой поверх пиксельной диорамы: та же сцена, но только грани
## коврика, в полном разрешении — чтобы текст на картах читался.
func _build_crisp_layer() -> void:
	_crisp_box = SubViewportContainer.new()
	_crisp_box.name = "CrispLayer"
	_crisp_box.stretch = true
	_crisp_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_crisp_box)
	move_child(_crisp_box, _container.get_index() + 1)
	UI.full_rect(_crisp_box)
	var vp := SubViewport.new()
	vp.transparent_bg = true
	vp.world_3d = _viewport.find_world_3d()
	vp.handle_input_locally = false
	vp.msaa_3d = Viewport.MSAA_4X
	_crisp_box.add_child(vp)
	_crisp_cam = Camera3D.new()
	_crisp_cam.cull_mask = InspectMat.FACE_LAYER
	_crisp_cam.near = 0.05
	# Своё окружение без фона: иначе цвет фона комнаты закроет диораму.
	var env := Environment.new()
	env.background_mode = Environment.BG_CLEAR_COLOR
	env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	_crisp_cam.environment = env
	vp.add_child(_crisp_cam)
	_crisp_cam.current = true


func _run_swoop(from: float, to: float, done: Callable) -> void:
	if _closeup_tween:
		_closeup_tween.kill()
	_closeup_tween = create_tween()
	_closeup_tween.tween_method(_apply_swoop, from, to, closeup_duration) \
		.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	_closeup_tween.finished.connect(done)


## t = 0 — вид диорамы (узкий объектив издалека повторяет изометрию),
## t = 1 — камера у объекта. Между ними высота кадра и угол обзора
## меняются плавно, поэтому пролёт выглядит как «спуск» в комнату.
func _apply_swoop(t: float) -> void:
	if closeup_camera == null or _swoop.is_empty():
		return
	var e := t
	var basis: Basis = _swoop.basis0.slerp(_swoop.basis1, e)
	var target: Vector3 = _swoop.target0.lerp(_swoop.target1, e)
	var fov: float = exp(lerp(log(_swoop.fov0), log(_swoop.fov1), e))
	var h: float = lerp(_swoop.h0, _swoop.h1, e)
	var d := (h / 2.0) / tan(deg_to_rad(fov) / 2.0)
	closeup_camera.fov = fov
	# Посреди пути камера чуть приподнимается — пролетает над мебелью.
	var lift := Vector3.UP * sin(PI * t) * 0.8
	closeup_camera.global_transform = Transform3D(basis, target + basis.z * d + lift)
	# Стены и загораживающие предметы меняются по ходу движения, а не
	# скачком в начале или в конце: стены — по направлению взгляда,
	# которое плавно поворачивается от изометрии к объекту.
	if room:
		var dir: Vector3 = _swoop.dir0.slerp(_swoop.dir1, clamp(t * 1.4 - 0.2, 0.0, 1.0))
		room.update_walls(dir)
	_set_blockers_hidden(t > 0.5)
	# Тени: у направленного света они рисуются только до max_distance от
	# камеры. В начале пролёта камера далеко — тени пропадали и «мигали».
	# Держим дальность ровно такой, чтобы вся комната всегда была в тени.
	if _sun and room:
		var reach := room.room_size.length()
		var to_room := closeup_camera.global_position.distance_to(room.get_focus_point())
		_sun.directional_shadow_max_distance = to_room + reach


func _set_blockers_hidden(v: bool) -> void:
	if v == _blockers_hidden:
		return
	_blockers_hidden = v
	for n in _hidden_nodes:
		if not is_instance_valid(n):
			continue
		if n is Interactable3D:
			n.hidden_for_closeup = v
		else:
			n.visible = not v


## Кнопки и подписи диорамы плавно гаснут/проявляются вместе с пролётом.
func _set_overlay_visible(v: bool) -> void:
	for n in [_title, _hover_label, _rotate_left, _rotate_right, _back]:
		if v:
			n.visible = true
		var tw: Tween = n.create_tween()
		tw.tween_property(n, "modulate:a", 1.0 if v else 0.0, 0.25)
		if not v:
			tw.tween_callback(n.hide)


func _update_walls() -> void:
	if room != null and not in_closeup:
		room.update_walls(_rig.view_dir())


func _unhandled_input(event: InputEvent) -> void:
	if not is_visible_in_tree() or input_locked or in_closeup:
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
