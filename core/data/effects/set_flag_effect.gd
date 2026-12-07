@tool
class_name SetFlagEffect
extends EffectData
## Установить флаг сюжета. Флаги — универсальный способ связать что угодно
## с чем угодно: рецепт ставит флаг, а дверь в диораме / реплика / другой
## рецепт проверяют его через FlagCondition.

@export var flag: StringName
@export var value: bool = true


func _apply(runtime: CaseRuntime) -> void:
	runtime.set_flag(flag, value)


func describe() -> String:
	return "Флаг %s = %s" % [flag, value]
