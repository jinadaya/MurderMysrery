@tool
class_name FlagCondition
extends ConditionData
## Флаг сюжета равен значению (по умолчанию — флаг установлен в true).

@export var flag: StringName
@export var expected: bool = true


func _check(runtime: CaseRuntime) -> bool:
	return runtime.get_flag(flag) == expected
