class_name InspectMat
extends Node3D
## Игровой коврик осмотра: лежит на полу перед объектом, как ковёр перед
## камином на концепте. На нём в ряд: слоты под карты, стрелка «проверить»
## и слот результата.
##
##   [Действие] [Предмет] [Знание]   ➜   [Результат]
##
## Коврик и грани (MatFace) — в слое FACE_LAYER: его рисует отдельная
## чёткая камера поверх пиксельной диорамы. У неё свой, более крутой
## ракурс, чем у камеры комнаты: так и объект виден целиком, и карты на
## коврике читаются (как на концепте, где ковёр «развёрнут» к игроку).
##
## Локальные оси: начало — центр коврика на полу, +Z — к игроку (камере),
## +X — вправо. Что нарисовано на гранях, решает экран осмотра
## (InspectPanel); коврик отвечает только за раскладку.

## Слой визуализации граней (бит 20). Камера диорамы его не видит.
const FACE_LAYER := 1 << 19

const SLOT_SIZE := Vector2(0.40, 0.58)
const ARROW_SIZE := Vector2(0.30, 0.58)
const GAP := 0.07
const BORDER := 0.13

var slot_faces: Array[MatFace] = []
var arrow_face: MatFace
var result_face: MatFace
var rug: MatFace
## Размер коврика на полу (метры).
var rug_size := Vector2.ZERO


func build(slot_count: int) -> InspectMat:
	var widths: Array[float] = []
	for i in slot_count:
		widths.append(SLOT_SIZE.x)
	widths.append(ARROW_SIZE.x)
	widths.append(SLOT_SIZE.x)
	var total := 0.0
	for w in widths:
		total += w
	total += GAP * (widths.size() - 1)
	# Стрелку отделяем от слотов чуть шире — как на концепте.
	total += GAP * 2.0
	rug_size = Vector2(total + BORDER * 2.0, SLOT_SIZE.y + BORDER * 2.0)

	rug = MatFace.new()
	rug.name = "Rug"
	rug.px_per_m = 300.0
	add_child(rug)
	rug.setup(rug_size, FACE_LAYER, false, -1)
	rug.position.y = 0.004
	_draw_rug(rug)

	var x := -total / 2.0
	for i in widths.size():
		var w: float = widths[i]
		var size := Vector2(w, SLOT_SIZE.y if i != slot_count else ARROW_SIZE.y)
		var f := MatFace.new()
		add_child(f)
		f.setup(size, FACE_LAYER, false, 1)
		f.position = Vector3(x + w / 2.0, 0.012, 0.0)
		if i < slot_count:
			f.name = "Slot%d" % i
			slot_faces.append(f)
		elif i == slot_count:
			f.name = "Arrow"
			arrow_face = f
		else:
			f.name = "Result"
			result_face = f
		x += w + GAP
		if i == slot_count - 1 or i == slot_count:
			x += GAP
	return self


func all_faces() -> Array[MatFace]:
	var out: Array[MatFace] = []
	out.append_array(slot_faces)
	out.append(arrow_face)
	out.append(result_face)
	return out


## Коврик: тёмно-красное поле с золотистой каймой.
func _draw_rug(f: MatFace) -> void:
	var p := Panel.new()
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.size = f.logical_size()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color("#7a2626")
	sb.border_color = Color("#c79a4a")
	sb.set_border_width_all(4)
	sb.set_corner_radius_all(10)
	p.add_theme_stylebox_override("panel", sb)
	f.content.add_child(p)
	var inner := Panel.new()
	inner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	inner.position = Vector2(9, 9)
	inner.size = p.size - Vector2(18, 18)
	var sb2 := StyleBoxFlat.new()
	sb2.bg_color = Color("#8c2e2b")
	sb2.border_color = Color("#a8743a")
	sb2.set_border_width_all(2)
	sb2.set_corner_radius_all(6)
	inner.add_theme_stylebox_override("panel", sb2)
	f.content.add_child(inner)
