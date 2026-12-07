class_name RecipeResolver
extends RefCounted
## «Объект + карты в слотах + состояние -> какой рецепт сработал».
## Чистая функция: ничего не меняет и не рисует, поэтому легко тестируется.


## Найти лучший рецепт или null.
## slot_cards — массив длиной = числу слотов, null = пустой слот.
## runtime может быть null (тогда requirements не проверяются).
static func resolve(inspectable: InspectableData, slot_cards: Array, runtime: CaseRuntime = null) -> RecipeData:
	var best: RecipeData = null
	var best_score := -1
	for r in inspectable.recipes:
		if r == null:
			continue
		if runtime != null and not ConditionData.all_met(r.requirements, runtime):
			continue
		var s := r.match_score(slot_cards)
		# Строго больше: при равенстве побеждает рецепт выше в списке.
		if s > best_score:
			best_score = s
			best = r
	return best


## Сигнатура комбинации для идемпотентности: "search|lamp|_".
static func signature(slot_cards: Array) -> String:
	var parts: PackedStringArray = []
	for c in slot_cards:
		parts.append(String(c.id) if c != null else "_")
	return "|".join(parts)
