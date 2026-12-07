class_name CampaignState
extends RefCounted
## Состояние кампании — то, что переживает одно дело: факты (раскрытые
## дела, нити, откровения, письма), итоги каждого дела. Сохраняется
## отдельно от дела: user://campaign.json (GameState.CAMPAIGN_SAVE_PATH).
## Только простые типы, как в CaseState.

const VERSION := 1

var campaign_id: String = ""
## Факты кампании: факт -> true (см. CampaignFacts).
var facts: Dictionary = {}
## Итог последнего прохождения каждого дела:
## id дела -> {"outcome": "won"/"closed"/"failed", "taro_hints": n, "threads": [..]}.
var case_results: Dictionary = {}
## Порядок находок (для доски Таро): id нитей в порядке, в котором их нашли.
var thread_order: Array[String] = []
## Пробованные на доске Таро связки (сигнатура -> id откровения или "").
var links_tried: Dictionary = {}


func has(fact: String) -> bool:
	return facts.has(fact)


func add(fact: String) -> bool:
	if fact == "" or facts.has(fact):
		return false
	facts[fact] = true
	return true


func to_dict() -> Dictionary:
	return {
		"version": VERSION, "campaign_id": campaign_id,
		"facts": facts, "case_results": case_results,
		"thread_order": thread_order, "links_tried": links_tried,
	}


static func from_dict(d: Dictionary) -> CampaignState:
	var s := CampaignState.new()
	s.campaign_id = d.get("campaign_id", "")
	s.facts = d.get("facts", {})
	s.case_results = d.get("case_results", {})
	for k in s.case_results:
		var r: Dictionary = s.case_results[k]
		r["taro_hints"] = int(r.get("taro_hints", 0))
	s.thread_order.assign(d.get("thread_order", []))
	s.links_tried = d.get("links_tried", {})
	return s
