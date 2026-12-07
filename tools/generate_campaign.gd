extends SceneTree
## Генератор демо-кампании «Игра Таро» (content/campaign/campaign.tres).
##
## ВНИМАНИЕ: запуск ПЕРЕЗАПИСЫВАЕТ campaign.tres. Кампанию можно править и
## в инспекторе Godot (двойной клик по файлу) — скрипт оставлен как пример.
##
## Запуск:  godot --headless -s res://tools/generate_campaign.gd


func _initialize() -> void:
	var c := CampaignData.new()
	c.id = &"taro"
	c.title = "Игра Таро"
	c.antagonist = "Таро"
	c.intro = "Кто-то играет с вами. На местах преступлений он оставляет **карты Таро** и подсказывает загадками — но каждая его подсказка идёт ему в счёт. Ищите его нити, связывайте их и узнайте, кто такой Таро."
	c.chapters.assign([
		chapter(&"fireplace", "Пролог"),
		chapter(&"ken", "Глава 1"),
	])
	c.threads.assign([
		thread(&"tower", "Башня из золы", "XVI · Башня",
			"Первая карта. Таро предупреждает: всё, что строят на долгах и лжи, **рушится**. И он хочет, чтобы вы это видели.", &"fireplace"),
		thread(&"ledger", "Список должников «Т.»", "",
			"Чужая рука отметила повара в списке должников: «созрел». Таро **выбирает** людей в отчаянии.", &"fireplace"),
	])
	c.revelations.assign([
		revelation(&"organizer", "Таро не убивает сам",
			"Он находит человека на краю — должника, обиженного, загнанного — и подсказывает ему, **как**. Повар Гровс был не убийцей-одиночкой, а **инструментом**. А Башня в золе — подпись автора.",
			[&"tower", &"ledger"]),
	])
	c.letters.assign([
		letter(&"invitation", "Приглашение к игре", "0 · Шут",
			"Детектив, вы мне нравитесь. Давайте сыграем. Я буду оставлять вам **карты** — смотрите внимательнее. А если станет трудно, просто попросите: я подскажу. Но я всегда веду **счёт**. — Т.",
			req([], [])),
		letter(&"after_fireplace_seen", "Вы заметили мою Башню", "XVI · Башня",
			"Браво. Не каждый сыщик роется в золе с лупой. Башня — это я. Повар — лишь рука. Ищите мою **руку** и дальше. — Т.",
			req([&"done:fireplace", &"thread:tower"], [])),
		letter(&"after_fireplace_missed", "Вы прошли мимо", "XVI · Башня",
			"Повар пойман, поздравляю. Но в золе лежала моя визитная карточка, а вы её не заметили. В следующий раз смотрите **внимательнее**. — Т.",
			req([&"done:fireplace"], [&"thread:tower"])),
		letter(&"after_ken", "Колесница катится дальше", "VII · Колесница",
			"Склад, сок, двойные накладные… Неплохо. Но спросите себя: кто подсказал убийце про **грейпфрут**? До встречи на следующем месте. — Т.",
			req([&"done:ken"], [])),
	])
	var err := ResourceSaver.save(c, CampaignData.DEFAULT_PATH)
	print("Кампания сохранена: ", CampaignData.DEFAULT_PATH, " (", error_string(err), ")")
	quit()


func chapter(case_id: StringName, title: String) -> CampaignChapter:
	var ch := CampaignChapter.new()
	ch.case_id = case_id
	ch.title = title
	return ch


func thread(id: StringName, title: String, arcana: String, desc: String, case_id: StringName) -> ThreadData:
	var t := ThreadData.new()
	t.id = id
	t.title = title
	t.arcana = arcana
	t.description = desc
	t.case_id = case_id
	return t


func revelation(id: StringName, title: String, text: String, threads: Array[StringName]) -> RevelationData:
	var r := RevelationData.new()
	r.id = id
	r.title = title
	r.text = text
	r.threads = threads
	return r


func letter(id: StringName, title: String, arcana: String, text: String, requires: CampaignRequirement) -> TaroLetterData:
	var l := TaroLetterData.new()
	l.id = id
	l.title = title
	l.arcana = arcana
	l.text = text
	l.requires = requires
	return l


func req(all: Array[StringName], none: Array[StringName]) -> CampaignRequirement:
	if all.is_empty() and none.is_empty():
		return null
	var r := CampaignRequirement.new()
	r.facts_all = all
	r.facts_none = none
	return r
