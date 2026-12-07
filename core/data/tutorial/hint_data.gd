@tool
class_name HintData
extends Resource
## Подсказка обучения: всплывает, когда в игре случается «повод» (trigger).
## Подсказки лежат в CaseData.hints — так любое дело может учить игрока,
## а обучающий сценарий отличается от обычного только данными.
##
## Поводы (шлёт ui/components/hint_overlay.gd по событиям EventBus).
## Можно писать повод целиком («inspect_opened:fireplace») или только
## начало («inspect_opened») — тогда подходит любой объект.
##   case_started                  — дело началось (экран карты)
##   screen:<имя>                  — открыт экран: map, diorama, interrogation, accusation, judge
##   location_entered:<id>         — вход в локацию
##   rotated                       — игрок повернул диораму
##   inspect_opened:<id объекта>   — открыт крупный план объекта
##   inspect_success / inspect_partial / inspect_wrong / inspect_repeat
##   object_locked:<id>, object_reopened:<id>, object_unlocked:<id>
##   card_gained:<тип>             — evidence, testimony, item, contradiction, person, place…
##   card_gained:<id карты>
##   charges_empty                 — у предмета кончились заряды
##   talk_started:<id>             — начат разговор с персонажем
##   suspect_revealed              — прозвучал ответ на вопрос/уточнение
##   suspect_miss, suspect_silenced, contradiction
##   suspect_card_added:<id подозреваемого> — появился новый вопрос
##   location_unlocked:<id>
##   accusation_started, judge_started
##   statement_broken              — в финале сломано звено версии
##   accusation_version            — защита рухнула, игрок излагает свою версию

@export var id: StringName
@export var trigger: StringName
@export var title: String = ""
@export_multiline var text: String = ""
## Показывать, только если условия выполнены.
@export var conditions: Array[ConditionData] = []
## Показывать и в режиме «Шерлок» (по умолчанию обучение — только для
## режимов, где включены явные подсказки).
@export var show_in_vague_modes: bool = false
