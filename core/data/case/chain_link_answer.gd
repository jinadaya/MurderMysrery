@tool
class_name ChainLinkAnswer
extends Resource
## Верный ответ для одного пункта вашей версии в финале
## (мотив, место, время, орудие).
## По правилу «двух путей» в accepted_cards должно быть минимум 2 карты.

@export var link: GameTypes.ChainLink = GameTypes.ChainLink.MOTIVE
@export var accepted_cards: Array[CardData] = []
## Или любая карта с одним из тегов.
@export var accepted_tags: Array[StringName] = []


func accepts(card: CardData) -> bool:
	if card == null:
		return false
	for c in accepted_cards:
		if c != null and c.id == card.id:
			return true
	for t in accepted_tags:
		if card.has_tag(t):
			return true
	return false
