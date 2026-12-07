@tool
class_name SuspectCardData
extends Resource
## Карта в «руке» подозреваемого: Факт, Ложь или Алиби (раздел 6).
## В колоду игрока никогда не попадает.

@export var id: StringName
@export var kind: GameTypes.SuspectCardKind = GameTypes.SuspectCardKind.FACT
## Что подозреваемый говорит, когда карта открывается.
@export_multiline var text: String = ""
## Теги темы. Если у карты игрока есть общий тег — эта карта переворачивается.
@export var tags: Array[StringName] = []
## Показание, которое получит игрок, когда карта откроется.
@export var reveals_testimony: CardData

@export_group("Ложь")
## Это вступительное заявление: подозреваемый выкладывает его сам в начале
## допроса (обычно ложь: «Я весь вечер был в библиотеке»).
@export var is_opening_statement: bool = false
## Улики, которые накрывают эту ложь.
@export var contradicted_by: Array[CardData] = []
## Или любые карты с этими тегами накрывают ложь.
@export var contradicted_by_tags: Array[StringName] = []
## Карта «Противоречие», которую получит игрок.
@export var contradiction_card: CardData

@export_group("Появление")
## Карта появляется в руке только после AddSuspectCardEffect.
@export var starts_hidden: bool = false
## Эффекты при открытии (флаг, новая локация...).
@export var on_reveal_effects: Array[EffectData] = []


func is_lie() -> bool:
	return kind == GameTypes.SuspectCardKind.LIE


func can_be_contradicted_by(card: CardData) -> bool:
	if not is_lie() or card == null:
		return false
	for c in contradicted_by:
		if c != null and c.id == card.id:
			return true
	for t in contradicted_by_tags:
		if card.has_tag(t):
			return true
	return false
