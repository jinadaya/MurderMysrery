@tool
class_name RefutationData
extends Resource
## Опровержение в финальной дуэли («У меня алиби», «Нож брал садовник»).
## Раздел 7. Фиксировано для дела: игрок может узнать его заранее.

@export var id: StringName
## На какое звено цепочки отвечает.
@export var link: GameTypes.ChainLink = GameTypes.ChainLink.KILLER
@export_multiline var text: String = ""
## Карты, которые перебивают опровержение.
@export var countered_by: Array[CardData] = []
## Или любая карта с одним из этих тегов.
@export var countered_by_tags: Array[StringName] = []
## Опровержение основано на лжи — любое Противоречие этого подозреваемого
## его бьёт.
@export var based_on_lie: bool = false
## Настоящее алиби невиновного: перебить нельзя ничем.
@export var unbeatable: bool = false
## Подсказка, показываемая в режимах с show_refutation_hints.
@export var hint: String = ""


func is_countered_by(card: CardData) -> bool:
	if unbeatable or card == null:
		return false
	if based_on_lie and card.type == GameTypes.CardType.CONTRADICTION:
		return true
	for c in countered_by:
		if c != null and c.id == card.id:
			return true
	for t in countered_by_tags:
		if card.has_tag(t):
			return true
	return false
