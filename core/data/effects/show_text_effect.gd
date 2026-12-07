@tool
class_name ShowTextEffect
extends EffectData
## Показать текст игроку (результат осмотра, реплика рассказчика).

@export_multiline var text: String = ""
## Текст для режима с туманными подсказками. Пусто — берётся обычный.
@export_multiline var text_vague: String = ""


func _apply(runtime: CaseRuntime) -> void:
	runtime.show_text(runtime.mode.pick_text(text, text_vague))


func describe() -> String:
	return "Текст: " + text.left(40)
