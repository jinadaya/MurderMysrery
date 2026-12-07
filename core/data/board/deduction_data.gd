@tool
class_name DeductionData
extends Resource
## Вывод на доске выводов: игрок соединяет нитью две карты, и если автор
## дела задал такую пару, рождается карта-вывод («Сок отравили заранее»).
##
## Порядок карт неважен: «A + B» и «B + A» — одно и то же. Пара задаётся
## так же, как слоты рецепта (SlotCondition): конкретная карта, карта с
## меткой или карта типа. Выводы можно связывать дальше: вывод + улика →
## новый вывод.
##
## Лежат в CaseData.deductions. Правила — CaseRuntime.try_deduce.

@export var id: StringName
## Первая карта пары.
@export var first: SlotCondition
## Вторая карта пары.
@export var second: SlotCondition
## Карта-вывод, которую получит игрок (обычно тип «Вывод»).
@export var result_card: CardData
## Что игрок «понял» — текст момента озарения. **Жирные слова** работают.
@export_multiline var text: String = ""
@export_multiline var text_vague: String = ""
## Дополнительные эффекты: флаг, новый вопрос персонажу, новая локация…
@export var effects: Array[EffectData] = []
## Вывод возможен только при этих условиях (например, после разговора).
@export var conditions: Array[ConditionData] = []


## Подходит ли пара карт (в любом порядке).
func matches(a: CardData, b: CardData) -> bool:
	if a == null or b == null or a == b or first == null or second == null:
		return false
	return (first.matches(a) and second.matches(b)) or (first.matches(b) and second.matches(a))


## Карта участвует в этом выводе (для подсказки «что-то в этом есть»).
func uses_card(c: CardData) -> bool:
	return (first != null and first.could_use(c)) or (second != null and second.could_use(c))


func describe() -> String:
	return "%s + %s → %s" % [
		first.describe() if first else "?", second.describe() if second else "?",
		result_card.title if result_card else "?"]
