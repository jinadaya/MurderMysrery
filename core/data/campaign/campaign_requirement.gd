@tool
class_name CampaignRequirement
extends Resource
## Условие кампании: проверяется по «фактам кампании» (CampaignFacts),
## а не по состоянию дела. Используется главами (открыть дело), письмами
## Таро (когда прийти) и откровениями (когда раскрыться самим).
##
## Факты — это строки: "won:ken" (дело раскрыто), "done:ken" (дело
## завершено с любым исходом), "thread:tower" (найдена нить), "revelation:x",
## "letter:x" (прочитано письмо), "taro_leads" (Таро впереди по счёту) и
## любые слова, которые дела записали эффектом «Записать факт кампании».
##
## Все заполненные поля должны выполняться. Пустое условие выполнено всегда.

## Все эти факты должны быть.
@export var facts_all: Array[StringName] = []
## Хотя бы один из этих фактов (пусто — не проверяется).
@export var facts_any: Array[StringName] = []
## Ни одного из этих фактов.
@export var facts_none: Array[StringName] = []
## Найдено не меньше стольких нитей (0 — не проверяется).
@export var min_threads: int = 0
## Раскрыто не меньше стольких откровений (0 — не проверяется).
@export var min_revelations: int = 0


func is_met(facts: Dictionary) -> bool:
	for f in facts_all:
		if not facts.has(String(f)):
			return false
	if not facts_any.is_empty():
		var any := false
		for f in facts_any:
			if facts.has(String(f)):
				any = true
				break
		if not any:
			return false
	for f in facts_none:
		if facts.has(String(f)):
			return false
	if min_threads > 0 and CampaignFacts.count(facts, CampaignFacts.THREAD) < min_threads:
		return false
	if min_revelations > 0 and CampaignFacts.count(facts, CampaignFacts.REVELATION) < min_revelations:
		return false
	return true


## Все факты, которые упоминает условие (для проверки кампании).
func mentioned_facts() -> Array[StringName]:
	var out: Array[StringName] = []
	out.append_array(facts_all)
	out.append_array(facts_any)
	out.append_array(facts_none)
	return out


static func met(req: CampaignRequirement, facts: Dictionary) -> bool:
	return req == null or req.is_met(facts)
