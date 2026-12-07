@tool
class_name DialogueLine
extends Resource
## Одна реплика, привязанная к «поводу» (trigger).
##
## Стандартные поводы, которые шлёт игра:
##   greeting       — начало допроса;
##   revealed       — открыта карта (в контексте есть id карты);
##   miss           — карта игрока мимо;
##   contradiction  — ложь накрыта;
##   silent         — подозреваемый замолчал;
##   repeat         — карту уже показывали;
##   accused        — начало финальной дуэли;
##   confess        — признание;
##   acquitted      — обвинение провалено.
## Можно придумывать свои поводы и вызывать их из кода: DialogueData.pick().

@export var trigger: StringName = &"greeting"
## Если задан — реплика только для конкретной карты подозреваемого
## (повод revealed) или карты игрока (повод miss/repeat).
@export var for_card_id: StringName
@export_multiline var text: String = ""
@export var conditions: Array[ConditionData] = []
## Эффекты, когда реплика прозвучала.
@export var effects: Array[EffectData] = []
## Сказать только один раз за дело.
@export var once: bool = false
