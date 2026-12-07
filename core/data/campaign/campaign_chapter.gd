@tool
class_name CampaignChapter
extends Resource
## Глава кампании: какое дело и когда оно открывается в меню.
## Дела, которых нет в главах, кампания не трогает — они открыты всегда.

## id дела (CaseData.id).
@export var case_id: StringName
## Подпись главы в меню: «Глава 2». Пусто — без подписи.
@export var title: String = ""
## Когда дело открывается. Пусто — сразу.
@export var requires: CampaignRequirement
