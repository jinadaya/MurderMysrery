@tool
class_name RecipeDoneCondition
extends ConditionData
## На объекте уже сработал рецепт (ссылки по id).

@export var inspectable_id: StringName
@export var recipe_id: StringName


func _check(runtime: CaseRuntime) -> bool:
	return runtime.state.get_inspectable(inspectable_id).completed.has(String(recipe_id))
