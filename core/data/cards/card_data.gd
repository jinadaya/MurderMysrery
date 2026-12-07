@tool
class_name CardData
extends Resource
## Одна карта игры. Одна структура на все типы карт (раздел 3):
## разница только в значениях полей.
##
## Карта — статичные данные. Во время игры её НЕ меняем (заряды и т.п.
## живут в CaseState), потому что Godot раздаёт один и тот же .tres всем.

## Уникальный идентификатор. По нему карта хранится в сохранениях.
## Пишите латиницей: "evidence_footprint_42".
@export var id: StringName
@export var title: String = ""
## Описание для «Нормального» режима (явные подсказки).
@export_multiline var description: String = ""
## Описание для режимов с туманными подсказками («Шерлок»). Пусто — берётся обычное.
@export_multiline var description_vague: String = ""
@export var type: GameTypes.CardType = GameTypes.CardType.EVIDENCE
## Теги-метки: нож, кухня, ночь. На них держатся допросы и финал.
@export var tags: Array[StringName] = []

@export_group("Предмет")
## Сколько раз можно использовать (только для предметов). -1 = бесконечно.
@export var charges: int = -1

@export_group("Финал")
## В какие звенья цепочки обвинения можно положить карту.
@export var chain_roles: Array[GameTypes.ChainLink] = []

@export_group("Внешний вид")
## Иконка/арт карты. Пусто — интерфейс нарисует заглушку.
@export var art: Texture2D
## Цвет рамки-заглушки, пока нет арта.
@export var placeholder_color: Color = Color(0, 0, 0, 0)


func has_tag(tag: StringName) -> bool:
	return tags.has(tag)


func shares_tag_with(other_tags: Array) -> bool:
	for t in tags:
		if other_tags.has(t):
			return true
	return false


func common_tags(other_tags: Array) -> Array[StringName]:
	var out: Array[StringName] = []
	for t in tags:
		if other_tags.has(t):
			out.append(t)
	return out


func can_fill_link(link: GameTypes.ChainLink) -> bool:
	return chain_roles.has(link)


func is_deck_card() -> bool:
	return type == GameTypes.CardType.ITEM or type == GameTypes.CardType.KNOWLEDGE


func get_description(mode: ModeSettings) -> String:
	if mode != null and mode.vague_hints and description_vague != "":
		return description_vague
	return description


func _to_string() -> String:
	return "Card(%s)" % id
