@tool
class_name AddSuspectCardEffect
extends EffectData
## Добавить карту в руку подозреваемого (новая тема для допроса).
## Карта должна быть в SuspectData.hand с флагом starts_hidden = true.
## Ссылки по id, чтобы не было циклов между файлами.

@export var suspect_id: StringName
@export var suspect_card_id: StringName


func _apply(runtime: CaseRuntime) -> void:
	runtime.add_suspect_card(suspect_id, suspect_card_id)


func describe() -> String:
	return "Подозреваемому %s добавить карту %s" % [suspect_id, suspect_card_id]
