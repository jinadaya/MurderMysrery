@tool
class_name AnswerRevealedCondition
extends ConditionData
## На допросе прозвучал ответ (карта персонажа SuspectCardData) —
## вопрос задан или уточнение открыто.

@export var suspect_id: StringName
@export var answer_id: StringName


func _check(runtime: CaseRuntime) -> bool:
	return runtime.state.get_suspect(suspect_id).revealed.has(String(answer_id))
