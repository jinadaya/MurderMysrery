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
## Скрытые метки: нож, кухня, ночь. Игроку НЕ показываются (это слишком
## сильная подсказка). Нужны автору, чтобы описывать правила пачкой:
## «любая карта с меткой сад опровергает эту ложь», условия рецептов и т.п.
## Подсказкой для игрока служат **жирные слова** в текстах.
@export var tags: Array[StringName] = []
## Карты, которые игрок получает вместе с этой. Обычно это карты времени:
## показание «В шесть Деви выходил из раздевалки» сразу даёт карту «18:00»,
## чтобы в пункт «Время» вашей версии было что положить.
@export var reveals: Array[CardData] = []

@export_group("Предмет")
## Сколько раз можно использовать (только для предметов). -1 = бесконечно.
@export var charges: int = -1

@export_group("Кампания")
## Нить кампании (id из CampaignData.threads): карта — след злодея Таро,
## который ведёт к сквозному сюжету. Для раскрытия дела нить не нужна:
## когда игрок её получает, движок записывает её в CaseState, а в конце
## дела кампания забирает её себе. Пусто — обычная карта.
## Обычно это карта типа «Аркан», но нитью может быть любая карта
## (одинаковая визитка, слишком профессиональный яд…).
@export var campaign_thread: StringName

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


func is_deck_card() -> bool:
	return type == GameTypes.CardType.ITEM or type == GameTypes.CardType.KNOWLEDGE


func is_campaign_thread() -> bool:
	return campaign_thread != &""


func get_description(mode: ModeSettings) -> String:
	if mode != null and mode.vague_hints and description_vague != "":
		return description_vague
	return description


func _to_string() -> String:
	return "Card(%s)" % id
