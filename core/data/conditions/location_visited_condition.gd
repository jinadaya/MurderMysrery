@tool
class_name LocationVisitedCondition
extends ConditionData
## Игрок хотя бы раз заходил в локацию (ссылка по id).

@export var location_id: StringName


func _check(runtime: CaseRuntime) -> bool:
	return runtime.state.visited_locations.has(String(location_id))
