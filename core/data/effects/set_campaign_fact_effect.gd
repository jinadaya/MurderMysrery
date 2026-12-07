@tool
class_name SetCampaignFactEffect
extends EffectData
## Записать факт кампании: «игрок пощадил повара», «нашёл шифр».
## Факт уходит в кампанию, когда дело завершится (любым исходом), и его
## могут проверить следующие дела, письма Таро и главы. В этом же деле
## условие «Факт кампании» видит его сразу.

@export var fact: StringName


func _apply(runtime: CaseRuntime) -> void:
	runtime.set_campaign_fact(fact)


func describe() -> String:
	return "Факт кампании: %s" % fact
