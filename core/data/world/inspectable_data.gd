@tool
class_name InspectableData
extends Resource
## Объект со слотами (камин, шкаф, тело). Раздел 5, уровень 3.
## В диораме ему соответствует узел Interactable3D, который ссылается на
## этот ресурс. Сам ресурс про 3D ничего не знает.

@export var id: StringName
@export var title: String = ""
## Описание с подсказками («зола ещё тёплая, в ней что-то тяжёлое»).
@export_multiline var description: String = ""
@export_multiline var description_vague: String = ""
@export var slots: Array[SlotDefinition] = []
@export var recipes: Array[RecipeData] = []

@export_group("Если ничего не подошло")
@export_multiline var fallback_text: String = "Ничего нового."
@export_multiline var fallback_text_vague: String = ""

@export_group("Правила")
## Лимит неверных попыток. -1 = взять из настроек режима.
@export var max_wrong_attempts: int = -1
## Объект скрыт до эффекта UnlockInspectableEffect («тайник»).
@export var starts_hidden: bool = false
## Дополнительные условия доступности (флаги и т.п.).
@export var available_when: Array[ConditionData] = []


func get_description(mode: ModeSettings) -> String:
	return mode.pick_text(description, description_vague) if mode else description


func get_fallback(mode: ModeSettings) -> String:
	return mode.pick_text(fallback_text, fallback_text_vague) if mode else fallback_text


func find_recipe(recipe_id: StringName) -> RecipeData:
	for r in recipes:
		if r != null and r.id == recipe_id:
			return r
	return null


## Рецепты-«секреты» (не частичные): их показывает счётчик ненайденного.
func secret_recipes() -> Array[RecipeData]:
	var out: Array[RecipeData] = []
	for r in recipes:
		if r != null and not r.partial and not r.counts_as_wrong_attempt:
			out.append(r)
	return out
