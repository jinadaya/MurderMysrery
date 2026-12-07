@tool
class_name DialogueData
extends Resource
## Набор реплик персонажа. Система допроса спрашивает:
## «есть реплика на повод X?» — и получает первую подходящую.

@export var lines: Array[DialogueLine] = []


## Найти реплику. Вызывающий (CaseRuntime.say) применит эффекты и
## отметит once-реплики как сказанные.
func pick(trigger: StringName, runtime: CaseRuntime, card_id: StringName = &"", owner_id: StringName = &"") -> DialogueLine:
	var fallback: DialogueLine = null
	for i in lines.size():
		var l := lines[i]
		if l == null or l.trigger != trigger:
			continue
		if l.once and runtime.state.said_lines.has("%s:%d" % [owner_id, i]):
			continue
		if not ConditionData.all_met(l.conditions, runtime):
			continue
		if l.for_card_id != &"":
			if l.for_card_id == card_id:
				return l
			continue
		if fallback == null:
			fallback = l
	return fallback
