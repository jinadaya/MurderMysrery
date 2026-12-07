@tool
class_name AnyOfCondition
extends ConditionData
## Выполнено хотя бы одно из вложенных условий («ИЛИ»).
## Для «И» просто кладите условия списком — списки везде работают как «И».

@export var conditions: Array[ConditionData] = []


func _check(runtime: CaseRuntime) -> bool:
	for c in conditions:
		if c != null and c.is_met(runtime):
			return true
	return false
