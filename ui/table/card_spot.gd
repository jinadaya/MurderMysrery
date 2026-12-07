@tool
class_name CardSpot
extends Control
## Место на столе, куда можно положить карту (или стопку карт).
##
## Расставляйте узлы CardSpot в сцене стола (CardTable) там, где карты
## «реально могут лежать»: под кнопками на пробковой доске, в рамках на
## столе сыщика. Размер места = размер карты; в редакторе место видно как
## пунктирная рамка, в игре — как еле заметный контур.
##
## Само место ничего не решает: что значит положить карту поверх другой,
## решает экран, который использует стол (например, доска выводов).

## Сколько карт можно положить стопкой.
@export_range(1, 12) var max_stack: int = 5
## Сдвиг каждой следующей карты в стопке (чтобы были видны названия нижних).
@export var stack_offset := Vector2(0, 44)
## Подпись под местом (необязательно): «Улики», «Подозреваемые»…
@export var caption: String = "":
	set(v):
		caption = v
		queue_redraw()
## Цвет контура места.
@export var outline_color := Color(1, 1, 1, 0.22):
	set(v):
		outline_color = v
		queue_redraw()

## Нарисовать «кнопку» над местом (как на пробковой доске).
@export var show_pin := true:
	set(v):
		show_pin = v
		queue_redraw()

## Подсветка, когда над местом несут карту (ставит CardTable).
var hot := false:
	set(v):
		hot = v
		queue_redraw()


func _init() -> void:
	custom_minimum_size = CardView.SIZE
	size = CardView.SIZE
	mouse_filter = Control.MOUSE_FILTER_PASS


func _draw() -> void:
	var r := Rect2(Vector2.ZERO, size)
	var col := Color(1, 0.85, 0.3, 0.9) if hot else outline_color
	if hot:
		draw_rect(r, Color(1, 0.85, 0.3, 0.12))
	# Пунктирная рамка.
	var dash := 10.0
	var pts := [r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y), r.position]
	for i in 4:
		var a: Vector2 = pts[i]
		var b: Vector2 = pts[i + 1]
		var len := a.distance_to(b)
		var dir := (b - a) / len
		var t := 0.0
		while t < len:
			draw_line(a + dir * t, a + dir * min(t + dash, len), col, 2.0)
			t += dash * 2
	if show_pin:
		draw_circle(Vector2(size.x / 2.0, -6), 7, Color(0.75, 0.15, 0.12))
		draw_circle(Vector2(size.x / 2.0 - 2, -8), 2.5, Color(1, 0.6, 0.55))
	if caption != "":
		var font := get_theme_default_font()
		draw_string(font, Vector2(0, size.y + 18), caption, HORIZONTAL_ALIGNMENT_CENTER, size.x, 14, col)


## Где лежит карта номер i в стопке (в координатах места).
func card_offset(i: int) -> Vector2:
	return stack_offset * i
