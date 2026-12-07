@tool
class_name EmitEventEffect
extends EffectData
## Отправить в EventBus произвольное событие с именем.
## Это «крючок» для всего, о чём логика знать не должна: анимация двери в
## диораме, звук, катсцена. Любой узел подписывается на
## EventBus.custom_event и реагирует на нужное имя (см. EventListener3D).

@export var event_name: StringName
@export var payload: Dictionary = {}


func _apply(runtime: CaseRuntime) -> void:
	runtime.bus.custom_event.emit(event_name, payload)


func describe() -> String:
	return "Событие «%s»" % event_name
