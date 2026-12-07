@tool
class_name Interactable3D
extends Area3D
## Точка интереса в диораме (камин, шкаф, тело). Ссылается на
## InspectableData — логика объекта живёт там, а этот узел отвечает только
## за 3D: форму для клика, подсветку, видимость.
##
## Состав узла:
##   Interactable3D (этот скрипт)
##     ├ MeshInstance3D …   — модели объекта (любые, сколько угодно)
##     └ CollisionShape3D   — форма для клика (обязательно)
##
## Клик/тап обрабатывает DioramaView: он пускает луч и вызывает activate().

## Слой физики для лучей диорамы.
const PICK_LAYER := 1 << 1

@export var inspectable: InspectableData:
	set(v):
		inspectable = v
		update_configuration_warnings()
## Цвет подсветки при наведении.
@export var highlight_color: Color = Color(1.0, 0.85, 0.3, 0.35)
## Высота значка «снова доступен» над объектом.
@export var marker_height: float = 1.2

var _hovered := false
var _blocked_by_wall := false
var _marker: Label3D
static var _highlight_mat: StandardMaterial3D


func _ready() -> void:
	collision_layer = PICK_LAYER
	collision_mask = 0
	monitoring = false
	if Engine.is_editor_hint():
		return
	_marker = Label3D.new()
	_marker.text = "!"
	_marker.font_size = 96
	_marker.modulate = Color(1, 0.9, 0.2)
	_marker.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_marker.no_depth_test = true
	_marker.position = Vector3(0, marker_height, 0)
	_marker.visible = false
	add_child(_marker)
	var bus := Services.bus()
	if bus:
		for sig in [bus.inspectable_unlocked, bus.inspectable_reopened,
				bus.inspectable_locked, bus.flag_changed, bus.inspect_resolved,
				bus.case_started, bus.case_loaded]:
			sig.connect(_on_state_changed)
	refresh()


func _get_configuration_warnings() -> PackedStringArray:
	var w: PackedStringArray = []
	if inspectable == null:
		w.append("Не задан inspectable (InspectableData).")
	var has_shape := false
	for c in get_children():
		if c is CollisionShape3D:
			has_shape = true
	if not has_shape:
		w.append("Добавьте CollisionShape3D, иначе по объекту нельзя кликнуть.")
	return w


func _on_state_changed(_a = null, _b = null) -> void:
	refresh()


## Перечитать состояние: доступен ли объект, показать ли значок.
func refresh() -> void:
	var rt := Services.runtime()
	if rt == null or inspectable == null:
		visible = true
		return
	var available := rt.is_inspectable_available(inspectable)
	visible = available
	input_ray_pickable = available and not _blocked_by_wall
	var st := rt.state.get_inspectable(inspectable.id)
	_marker.visible = available and st.reopened and rt.mode.reopen_indicator


func is_pickable() -> bool:
	return is_visible_in_tree() and input_ray_pickable and not _blocked_by_wall


func set_blocked_by_wall(blocked: bool) -> void:
	_blocked_by_wall = blocked
	if blocked:
		set_hovered(false)


func set_hovered(on: bool) -> void:
	if on == _hovered:
		return
	_hovered = on
	if _highlight_mat == null:
		_highlight_mat = StandardMaterial3D.new()
		_highlight_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_highlight_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_highlight_mat.albedo_color = highlight_color
	_apply_overlay(self, _highlight_mat if on else null)


func _apply_overlay(node: Node, mat: Material) -> void:
	for c in node.get_children():
		if c is GeometryInstance3D and c != _marker:
			c.material_overlay = mat
		_apply_overlay(c, mat)


func activate() -> void:
	var bus := Services.bus()
	if bus:
		bus.interactable_activated.emit(inspectable)


func get_title() -> String:
	return inspectable.title if inspectable else name
