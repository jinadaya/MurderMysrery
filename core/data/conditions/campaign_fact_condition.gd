@tool
class_name CampaignFactCondition
extends ConditionData
## Есть факт кампании (CampaignFacts): «дело Кена раскрыто» (won:ken),
## «найдена нить Башня» (thread:tower), «Таро впереди» (taro_leads) или
## слово, записанное другим делом.
##
## Факты берутся из снимка, сделанного в начале дела, плюс факты, которые
## это дело записало само. Без кампании снимок пуст: условие не выполняется
## (а с «НЕ» — выполняется). Робот-сыщик проверяет дело именно так, поэтому
## дело, которое без прошлых дел не решается, проверка поймает.

@export var fact: StringName


func _check(runtime: CaseRuntime) -> bool:
	return runtime.has_campaign_fact(fact)
