@tool
class_name Character3D
extends Pickable3D
## Персонаж в диораме — 2D-спрайт, который всегда повёрнут к камере
## (billboard по оси Y). Клик/тап по нему начинает разговор (допрос).
## Разговаривать можно только так — из диорамы, а не с карты местности.
##
## Состав узла:
##   Character3D (этот скрипт, поле suspect)
##     └ CollisionShape3D — создаётся автоматически, если его нет
## Спрайт берётся из SuspectData.sprite; если его нет — рисуется заглушка.

@export var suspect: SuspectData:
	set(v):
		suspect = v
		if is_node_ready():
			_build_sprite()
		update_configuration_warnings()
## Рост персонажа в метрах (под него масштабируется спрайт).
@export var height: float = 1.7
## Персонаж стоит здесь, только пока условия выполнены (например, после
## флага «повар вернулся на кухню»). Пусто — стоит всегда.
@export var present_when: Array[ConditionData] = []

var _sprite: Sprite3D
var _name_label: Label3D


func _ready() -> void:
	super()
	_build_sprite()
	if not _has_shape():
		var cs := CollisionShape3D.new()
		var shape := CapsuleShape3D.new()
		shape.radius = 0.35
		shape.height = height
		cs.shape = shape
		cs.position = Vector3(0, height / 2.0, 0)
		add_child(cs)
	if Engine.is_editor_hint():
		return
	var bus := Services.bus()
	if bus:
		for sig in [bus.flag_changed, bus.card_gained, bus.case_started, bus.case_loaded]:
			sig.connect(_on_state_changed)
	refresh()


func _get_configuration_warnings() -> PackedStringArray:
	return PackedStringArray(["Не задан suspect (SuspectData)."]) if suspect == null else PackedStringArray()


func _build_sprite() -> void:
	if _sprite == null:
		_sprite = Sprite3D.new()
		_sprite.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
		_sprite.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		_sprite.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
		_sprite.shaded = false
		add_child(_sprite)
	var tex: Texture2D = suspect.sprite if suspect and suspect.sprite else make_placeholder(suspect)
	_sprite.texture = tex
	_sprite.pixel_size = height / float(tex.get_height())
	_sprite.position = Vector3(0, height / 2.0, 0)


func _on_state_changed(_a = null, _b = null) -> void:
	refresh()


func refresh() -> void:
	var rt := Services.runtime()
	if rt == null:
		return
	var present := ConditionData.all_met(present_when, rt)
	visible = present
	input_ray_pickable = present and not _blocked_by_wall


func _apply_highlight(on: bool) -> void:
	if _sprite:
		_sprite.modulate = Color(1.35, 1.3, 1.0) if on else Color.WHITE


func activate() -> void:
	var bus := Services.bus()
	if bus and suspect:
		bus.character_activated.emit(suspect)


func get_title() -> String:
	return ("Поговорить: " + suspect.display_name) if suspect else name


## Спрайт-заглушка 16×40: силуэт с головой, цвет из SuspectData.placeholder_color.
static func make_placeholder(s: SuspectData) -> Texture2D:
	var w := 16
	var h := 40
	var img := Image.create_empty(w, h, false, Image.FORMAT_RGBA8)
	var body: Color = s.placeholder_color if s else Color(0.5, 0.5, 0.6)
	var dark := body.darkened(0.35)
	var skin := Color(0.93, 0.78, 0.62)
	for y in h:
		for x in w:
			var c := Color(0, 0, 0, 0)
			var dx := x - 7.5
			if y < 10 and dx * dx + (y - 5.0) * (y - 5.0) <= 16.0:
				c = skin
			elif y >= 10 and y < 30 and abs(dx) <= 5.5 - (0.0 if y > 12 else 1.0):
				c = body
			elif y >= 30 and (abs(x - 5) <= 1 or abs(x - 10) <= 1):
				c = dark
			img.set_pixel(x, y, c)
	return ImageTexture.create_from_image(img)
