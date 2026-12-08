class_name DuelStage
extends Node3D
## 3D-сцена допроса: стол, за ним — собеседник (2D-спрайт), камера с
## места сыщика. Это только декорация: карты и правила — в DuelScreen.
##
## Свою сцену стола сделайте так: скопируйте ui/duel/duel_stage.tscn,
## замените коробки своими моделями (стол, стены, лампа), оставьте узел
## SuspectSpot (Marker3D) там, где должен стоять собеседник, и укажите
## сцену в LocationData.table_scene. Пусто — эта сцена по умолчанию.

## Рост собеседника в метрах (спрайт масштабируется под него).
@export var suspect_height: float = 1.75

var _sprite: Sprite3D
var _base_pos: Vector3


func set_suspect(s: SuspectData) -> void:
	var spot: Node3D = get_node_or_null("SuspectSpot")
	if spot == null:
		spot = self
	if _sprite == null:
		_sprite = Sprite3D.new()
		_sprite.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
		_sprite.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		_sprite.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
		_sprite.shaded = false
		spot.add_child(_sprite)
	var tex: Texture2D = s.sprite if s.sprite else Character3D.make_placeholder(s)
	_sprite.texture = tex
	_sprite.pixel_size = suspect_height / float(tex.get_height())
	_sprite.position = Vector3(0, suspect_height / 2.0, 0)
	_base_pos = _sprite.position


## Собеседник вздрогнул (его поймали на лжи, он замолчал...).
func flinch() -> void:
	if _sprite == null:
		return
	var tw := create_tween()
	for dx in [0.06, -0.06, 0.04, -0.03, 0.0]:
		tw.tween_property(_sprite, "position", _base_pos + Vector3(dx, 0, 0), 0.05)


## Наклониться к столу (кладёт карту ответа).
func lean() -> void:
	if _sprite == null:
		return
	var tw := create_tween()
	tw.tween_property(_sprite, "position", _base_pos + Vector3(0, -0.05, 0.08), 0.12)
	tw.tween_property(_sprite, "position", _base_pos, 0.18)
