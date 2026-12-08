class_name MatFace
extends Node3D
## Одна «картонка» на игровом коврике осмотра: слот, стрелка или результат.
## Плоский прямоугольник на полу, на который натянута текстура обычного
## интерфейса (Control в SubViewport). Так карты лежат на полу в настоящей
## перспективе, а рисуются тем же кодом, что и везде (CardView и т.д.).
##
## Грани рисуются в отдельном слое (InspectMat.FACE_LAYER): его снимает
## чёткая камера поверх пиксельной диорамы, чтобы текст карт читался.

## Размер на полу в метрах (ширина по X, глубина по Z).
var size_m := Vector2(0.4, 0.57)
## Сколько пикселей текстуры на метр (чёткость текста).
var px_per_m := 520.0
## Сколько «логических» пикселей интерфейса на метр: в них собирается
## содержимое грани (слот 0.40 м = 152 px — карта 132 px с рамкой).
const LOGICAL_PER_M := 380.0
## Корень интерфейса этой грани: кладите сюда свои Control.
var content: Control

var _vp: SubViewport
var _mesh: MeshInstance3D
var _mat: StandardMaterial3D


func setup(p_size_m: Vector2, layer: int, shaded := false, priority := 0) -> MatFace:
	size_m = p_size_m
	_vp = SubViewport.new()
	_vp.transparent_bg = true
	_vp.disable_3d = true
	_vp.size = Vector2i(size_m * px_per_m)
	_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	_vp.gui_disable_input = true
	add_child(_vp)
	content = Control.new()
	content.mouse_filter = Control.MOUSE_FILTER_IGNORE
	# Интерфейс собирается в «логических» пикселях (как на экране), а
	# в текстуру рисуется крупнее — так он чёткий и в перспективе.
	var k := px_per_m / LOGICAL_PER_M
	content.size = size_m * LOGICAL_PER_M
	content.scale = Vector2(k, k)
	_vp.add_child(content)

	_mesh = MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = size_m
	_mesh.mesh = pm
	_mesh.layers = layer
	_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_mat = StandardMaterial3D.new()
	if not shaded:
		_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_mat.roughness = 1.0
	_mat.render_priority = priority
	_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR
	_mat.albedo_texture = _vp.get_texture()
	_mesh.material_override = _mat
	add_child(_mesh)
	return self


## Логический размер интерфейса грани (пиксели «как на экране»).
func logical_size() -> Vector2:
	return content.size


func clear() -> void:
	for c in content.get_children():
		c.queue_free()


## Прозрачность всей грани (для появления и вспышек).
func set_alpha(a: float) -> void:
	if _mat:
		_mat.albedo_color.a = a


func get_alpha() -> float:
	return _mat.albedo_color.a if _mat else 1.0


## Четыре угла на полу в мировых координатах: ближний левый, ближний
## правый, дальний правый, дальний левый (для зон нажатия на экране).
func world_corners() -> PackedVector3Array:
	var hx := size_m.x / 2.0
	var hz := size_m.y / 2.0
	var t := global_transform
	return PackedVector3Array([
		t * Vector3(-hx, 0, hz), t * Vector3(hx, 0, hz),
		t * Vector3(hx, 0, -hz), t * Vector3(-hx, 0, -hz)])
