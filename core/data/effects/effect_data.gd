@tool
class_name EffectData
extends Resource
## Базовый эффект: «что происходит» в результате рецепта, реплики, допроса.
## Рецепт хранит список эффектов, поэтому одно действие может сделать
## сразу несколько вещей: дать улику + показать текст + открыть тайник.
##
## Новый вид эффекта = новый класс-наследник с методом _apply().
## Эффект НЕ трогает интерфейс напрямую: он меняет состояние через
## CaseRuntime, а тот рассылает сигналы в EventBus.

## Необязательные условия: если не выполнены, эффект пропускается.
@export var conditions: Array[ConditionData] = []


func apply(runtime: CaseRuntime) -> void:
	if ConditionData.all_met(conditions, runtime):
		_apply(runtime)


func _apply(_runtime: CaseRuntime) -> void:
	pass


## Короткое описание для отладки и редакторских инструментов.
func describe() -> String:
	return get_script().get_global_name()


static func apply_all(effects: Array, runtime: CaseRuntime) -> void:
	for e in effects:
		if e != null:
			e.apply(runtime)
