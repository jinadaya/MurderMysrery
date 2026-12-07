@tool
class_name RevelationData
extends Resource
## Откровение на доске Таро: игрок связывает несколько нитей из разных
## дел и узнаёт что-то о злодее («Таро — бывший врач», «Он мстит суду»).
## Из откровений постепенно складывается его личность и мотив.
##
## Порядок нитей неважен. Ошибка бесплатна, как на доске выводов.

@export var id: StringName
@export var title: String = ""
## Что игрок понял. **Жирные слова** работают.
@export_multiline var text: String = ""
## Какие нити нужно связать (id нитей, 2 и больше).
@export var threads: Array[StringName] = []
## Раскрыться само, как только все нити найдены (без доски).
@export var automatic: bool = false
## Дополнительное условие кампании (например, только после письма).
@export var requires: CampaignRequirement
