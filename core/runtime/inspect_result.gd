class_name InspectResult
extends RefCounted
## Результат нажатия «Применить» на объекте.

enum Outcome {
	SUCCESS, ## Сработал рецепт-секрет.
	PARTIAL, ## Частичный результат.
	REPEAT,  ## Эту комбинацию / рецепт уже пробовали — ничего не тратится.
	WRONG,   ## Ничего не подошло, потрачена попытка.
	LOCKED,  ## Объект закрыт (попытки кончились).
	INVALID, ## Карты не подходят к слотам / все слоты пусты.
}

var outcome: Outcome = Outcome.INVALID
var recipe: RecipeData
## Тексты для показа игроку по порядку.
var texts: Array[String] = []
## Полученные карты.
var gained: Array[CardData] = []
var attempts_left: int = 0
## Объект закрылся именно этой попыткой.
var locked_now: bool = false


func text() -> String:
	return "\n\n".join(texts)


func _to_string() -> String:
	return "InspectResult(%s, %s)" % [Outcome.keys()[outcome], recipe.id if recipe else "-"]
