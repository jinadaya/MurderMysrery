@tool
extends EditorScript
## Проверка кампании (сквозной сюжет с Таро). Откройте этот файл в
## редакторе скриптов и нажмите File > Run (Ctrl+Shift+X).


func _run() -> void:
	if not ResourceLoader.exists(CampaignData.DEFAULT_PATH):
		print("Кампании нет: %s" % CampaignData.DEFAULT_PATH)
		return
	var campaign: CampaignData = load(CampaignData.DEFAULT_PATH)
	var cases: Array = []
	for d in DirAccess.get_directories_at("res://content/cases/"):
		var path := "res://content/cases/%s/case.tres" % d
		var json := "res://content/cases/%s/case.json" % d
		if ResourceLoader.exists(path):
			cases.append(load(path))
		elif FileAccess.file_exists(json):
			var r := CaseJson.load_file(json)
			if r.ok():
				cases.append(r.case_data)
	print(CampaignValidator.validate(campaign, cases).report())
