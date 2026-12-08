@tool
class_name ChainLinkAnswer
extends Resource
## Верный ответ для одного пункта вашей версии в финале
## (мотив, место, время, орудие).
## По правилу «двух путей» в accepted_cards должно быть минимум 2 карты
## (кроме места и времени: там ответ один и точный).
##
## Запасные карты (fallback) — для орудия: если сам предмет убийства игрок
## не нашёл, подходит любая карта, которая на него указывает («Колотая рана»,
## «Пустое место в подставке»). Нашёл предмет — класть нужно его.

@export var link: GameTypes.ChainLink = GameTypes.ChainLink.MOTIVE
@export var accepted_cards: Array[CardData] = []
## Или любая карта с одним из тегов.
@export var accepted_tags: Array[StringName] = []
## Засчитываются, только если ни одной карты из accepted_cards/accepted_tags
## у игрока нет (предмет не найден).
@export var fallback_cards: Array[CardData] = []
## Или любая карта с одним из этих тегов — на тех же условиях.
@export var fallback_tags: Array[StringName] = []


## Верна ли карта. hand — карты игрока: по ней видно, найден ли главный
## ответ (тогда запасные карты не засчитываются).
func accepts(card: CardData, hand: Array = []) -> bool:
	if card == null:
		return false
	if accepts_main(card):
		return true
	return accepts_fallback(card) and not main_found(hand)


func accepts_main(card: CardData) -> bool:
	return _matches(card, accepted_cards, accepted_tags)


func accepts_fallback(card: CardData) -> bool:
	return _matches(card, fallback_cards, fallback_tags)


func has_fallback() -> bool:
	return not fallback_cards.is_empty() or not fallback_tags.is_empty()


## Есть ли у игрока главная карта (например, сам предмет убийства).
func main_found(hand: Array) -> bool:
	for c in hand:
		if c is CardData and accepts_main(c):
			return true
	return false


static func _matches(card: CardData, cards: Array, tags: Array) -> bool:
	if card == null:
		return false
	for c in cards:
		if c != null and c.id == card.id:
			return true
	for t in tags:
		if card.has_tag(t):
			return true
	return false
