@tool
class_name LocationData
extends Resource
## Локация: точка на карте местности + 3D-диорама + стол для допросов.

@export var id: StringName
@export var title: String = ""
@export_multiline var description: String = ""
## Сцена диорамы (корень — DioramaRoom). Объекты внутри неё ссылаются
## на InspectableData из списка ниже.
@export var diorama_scene: PackedScene
## Объекты со слотами в этой локации.
@export var inspectables: Array[InspectableData] = []
## Подозреваемые, которых можно допросить здесь (иконка у локации на карте).
@export var suspects: Array[SuspectData] = []
## Карта «Место», которая выдаётся при первом посещении.
@export var place_card: CardData

@export_group("Карта местности")
## Положение на карте местности (0..1 от размера карты).
@export var map_position: Vector2 = Vector2(0.5, 0.5)
@export var map_icon: Texture2D

@export_group("Допрос")
## Сцена стола для допросов в этой локации (пень, деревянный стол...).
## Пусто — будет стол по умолчанию.
@export var table_scene: PackedScene

@export_group("Доступность")
@export var starts_locked: bool = false
