@tool
class_name ConditionData
extends Resource
## Базовое условие: «выполняется ли что-то в текущем состоянии дела».
## Используется рецептами, эффектами, репликами диалогов, объектами диорамы.
##
## Чтобы добавить новый вид условия — унаследуйтесь и переопределите _check().
## Больше ничего менять не нужно: инспектор сам покажет новый класс в списке.

## Инвертировать результат («НЕ выполнено»).
@export var invert: bool = false


## Вызывать снаружи именно этот метод (он учитывает invert).
func is_met(runtime: CaseRuntime) -> bool:
	var r := _check(runtime)
	return not r if invert else r


func _check(_runtime: CaseRuntime) -> bool:
	return true


## Проверить список условий (все должны выполняться). Пустой список = true.
static func all_met(conditions: Array, runtime: CaseRuntime) -> bool:
	for c in conditions:
		if c != null and not c.is_met(runtime):
			return false
	return true
