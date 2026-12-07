@tool
class_name CampaignData
extends Resource
## Сквозной сюжет поверх дел: злодей Таро, его нити, письма, откровения
## и порядок глав. Лежит отдельно от дел (content/campaign/campaign.tres):
## дела о кампании не знают, кампания знает о делах только их id.
##
## Подробно — docs/campaign.md.

## Где игра ищет кампанию. Нет файла — дела живут сами по себе.
const DEFAULT_PATH := "res://content/campaign/campaign.tres"

@export var id: StringName = &"taro"
@export var title: String = "Игра Таро"
## Имя злодея в интерфейсе.
@export var antagonist: String = "Таро"
## Вступление на доске Таро.
@export_multiline var intro: String = ""

@export_group("Сюжет")
## Порядок дел и когда они открываются.
@export var chapters: Array[CampaignChapter] = []
## Все нити кампании (их лица на доске Таро).
@export var threads: Array[ThreadData] = []
## Что игрок узнаёт, связывая нити.
@export var revelations: Array[RevelationData] = []
## Письма-вызовы между делами (порядок = порядок в меню).
@export var letters: Array[TaroLetterData] = []


func find_thread(thread_id: StringName) -> ThreadData:
	for t in threads:
		if t != null and t.id == thread_id:
			return t
	return null


func find_revelation(rev_id: StringName) -> RevelationData:
	for r in revelations:
		if r != null and r.id == rev_id:
			return r
	return null


func find_letter(letter_id: StringName) -> TaroLetterData:
	for l in letters:
		if l != null and l.id == letter_id:
			return l
	return null


func find_chapter(case_id: StringName) -> CampaignChapter:
	for c in chapters:
		if c != null and c.case_id == case_id:
			return c
	return null
