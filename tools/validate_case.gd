@tool
extends EditorScript
## Проверка дела из редактора: откройте этот файл в редакторе скриптов
## и нажмите File > Run (Ctrl+Shift+X). Результат — в панели Output.
## Чтобы проверить другое дело — поменяйте путь.

const CASE_PATH := "res://content/cases/fireplace/case.tres"


func _run() -> void:
	var c: CaseData = load(CASE_PATH)
	var v := CaseValidator.validate(c)
	print(v.report())
