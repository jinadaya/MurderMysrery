@tool
class_name ModeSettings
extends Resource
## Все переключатели режима сложности (раздел 8). Системы читают только
## эти поля и не знают, какой режим выбран, поэтому «Свой режим» — это
## просто ещё один .tres файл.
## Пресеты: res://content/modes/normal.tres и sherlock.tres.

@export var id: StringName
@export var display_name: String = ""
@export_multiline var description: String = ""

@export_group("Расследование")
## Неверных попыток на объект.
@export var wrong_attempts_per_object: int = 3
## Показывать счётчик ненайденных секретов на объекте.
@export var show_secrets_counter: bool = true
## Использовать туманные варианты текстов (поля *_vague).
@export var vague_hints: bool = false
## Подсвечивать объект, когда он снова доступен.
@export var reopen_indicator: bool = true
## Множитель зарядов предметов («щедрые» / «ограниченные»).
@export var item_charges_multiplier: float = 1.0
## Добавка к зарядам после умножения.
@export var item_charges_bonus: int = 0

@export_group("Подготовка")
@export var deck_slots: int = 10

@export_group("Допрос")
## Карты подозреваемого лежат лицом вверх (видны темы).
@export var suspect_cards_face_up: bool = true
@export var max_tension: int = 3
@export var silence_rule: GameTypes.SilenceRule = GameTypes.SilenceRule.UNTIL_ANY_NEW_EVIDENCE

@export_group("Финал")
## Показывать, какими опровержениями будет защищаться обвиняемый.
@export var show_refutation_hints: bool = true
## Убедительность игрока.
@export var player_conviction: int = 3
## Самообладание обвиняемого по умолчанию.
@export var default_composure: int = 5
## Бонус к урону, если соседние звенья имеют общий тег.
@export var coherence_bonus: int = 1
@export var accusation_fail_rule: GameTypes.AccusationFailRule = GameTypes.AccusationFailRule.RETRY_WITH_LOSSES
## Сколько всего попыток обвинения (при RETRY_WITH_LOSSES).
@export var accusation_attempts: int = 2


func pick_text(normal: String, vague: String) -> String:
	if vague_hints and vague != "":
		return vague
	return normal


func scaled_charges(base: int) -> int:
	if base < 0:
		return -1
	return max(1, int(round(base * item_charges_multiplier)) + item_charges_bonus)
