@tool
class_name CounterCondition
extends ConditionData
## Сравнить числовой счётчик дела с числом. Счётчик, который ни разу не
## меняли, равен 0.

enum Compare {
	AT_LEAST, ## ≥
	AT_MOST,  ## ≤
	EQUAL,    ## =
}

@export var counter: StringName
@export var compare: Compare = Compare.AT_LEAST
@export var value: int = 1


func _check(runtime: CaseRuntime) -> bool:
	var v := runtime.get_counter(counter)
	match compare:
		Compare.AT_LEAST: return v >= value
		Compare.AT_MOST: return v <= value
		Compare.EQUAL: return v == value
	return false
