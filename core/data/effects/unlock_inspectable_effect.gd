@tool
class_name UnlockInspectableEffect
extends EffectData
## Открыть скрытый объект («за камином тайник»).
##
## Ссылка по id, а не на ресурс: так объекты могут открывать друг друга
## без циклических ссылок между файлами (Godot их не любит).
## Проверка опечаток: CaseValidator (см. docs/04_проверка_дела.md).

@export var inspectable_id: StringName


func _apply(runtime: CaseRuntime) -> void:
	runtime.unlock_inspectable(inspectable_id)


func describe() -> String:
	return "Открыть объект «%s»" % inspectable_id
