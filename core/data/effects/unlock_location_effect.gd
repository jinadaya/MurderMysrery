@tool
class_name UnlockLocationEffect
extends EffectData
## Открыть новую локацию на карте местности (ссылка по id).

@export var location_id: StringName


func _apply(runtime: CaseRuntime) -> void:
	runtime.unlock_location(location_id)


func describe() -> String:
	return "Открыть локацию «%s»" % location_id
