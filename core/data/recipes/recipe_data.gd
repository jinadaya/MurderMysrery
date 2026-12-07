@tool
class_name RecipeData
extends Resource
## Рецепт объекта: «если в слотах лежат такие карты — случается вот это».
## Раздел 5 дизайн-документа.

## id рецепта, уникальный в пределах объекта (для сохранений и условий).
@export var id: StringName
## Условие на каждый слот по порядку. Если условий меньше, чем слотов,
## недостающие слоты считаются «IGNORE».
@export var slots: Array[SlotCondition] = []
## Эффекты при срабатывании: выдать карту, текст, флаг, открыть объект...
@export var effects: Array[EffectData] = []
## Дополнительные условия (флаги, наличие карт). Не выполнены — рецепт
## не рассматривается вовсе.
@export var requirements: Array[ConditionData] = []

@export_group("Правила")
## Частичный результат: даёт крупицу информации, но не считается
## «секретом» объекта (не уменьшает счётчик ненайденных и не нужен для
## повторного открытия). Неверной попыткой тоже не считается.
@export var partial: bool = false
## Тратить ли заряды предметов, лежащих в слотах, при срабатывании.
@export var consume_item_charges: bool = true
## Считать срабатывание неверной попыткой (рецепт-«ловушка»).
@export var counts_as_wrong_attempt: bool = false


func get_condition(slot_index: int) -> SlotCondition:
	if slot_index < slots.size() and slots[slot_index] != null:
		return slots[slot_index]
	return null


## Сумма точности или -1, если рецепт не подходит к картам.
func match_score(slot_cards: Array) -> int:
	var total := 0
	var n: int = max(slots.size(), slot_cards.size())
	for i in n:
		var c: CardData = slot_cards[i] if i < slot_cards.size() else null
		var cond := get_condition(i)
		if cond == null:
			continue # IGNORE
		if not cond.matches(c):
			return -1
		total += cond.score()
	return total


## Может ли карта участвовать в этом рецепте (для повторного открытия).
func uses_card(c: CardData) -> bool:
	for cond in slots:
		if cond != null and cond.could_use(c):
			return true
	return false


func describe() -> String:
	var parts: PackedStringArray = []
	for s in slots:
		parts.append(s.describe() if s else "*")
	return "%s [%s]" % [id, " + ".join(parts)]
