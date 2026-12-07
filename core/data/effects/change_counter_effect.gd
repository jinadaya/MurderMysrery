@tool
class_name ChangeCounterEffect
extends EffectData
## Изменить числовой счётчик дела: прибавить (amount может быть
## отрицательным) или установить значение.
##
## Счётчики — «флаги-числа»: время, подозрительность, сколько улик найдено.
## Проверяются условием CounterCondition, реагировать на них можно
## триггером с событием «Изменился счётчик».

enum Op {
	ADD, ## Прибавить amount.
	SET, ## Установить amount.
}

@export var counter: StringName
@export var op: Op = Op.ADD
@export var amount: int = 1


func _apply(runtime: CaseRuntime) -> void:
	if op == Op.SET:
		runtime.set_counter(counter, amount)
	else:
		runtime.add_counter(counter, amount)


func describe() -> String:
	if op == Op.SET:
		return "Счётчик %s = %d" % [counter, amount]
	return "Счётчик %s %+d" % [counter, amount]
