@tool
class_name ConditionalEffect
extends EffectData
## «Если условия выполнены — эффекты then, иначе — эффекты otherwise».
## Условия берутся из базового поля conditions, но здесь они не блокируют
## эффект целиком, а выбирают ветку.

@export var then_effects: Array[EffectData] = []
@export var otherwise_effects: Array[EffectData] = []


func apply(runtime: CaseRuntime) -> void:
	if ConditionData.all_met(conditions, runtime):
		EffectData.apply_all(then_effects, runtime)
	else:
		EffectData.apply_all(otherwise_effects, runtime)
