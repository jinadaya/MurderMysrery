class_name DuelRules
extends RefCounted
## Правила карточной партии (раздел 6–7). Общие для допроса и финала.
## Только чистые функции: «что будет, если положить эту карту».
## Изменением состояния занимаются InterrogationSession и AccusationSession.


## Какую ложь на столе накрывает карта игрока (или null).
static func find_contradicted_lie(lies_on_table: Array, card: CardData) -> SuspectCardData:
	for lie in lies_on_table:
		if lie != null and lie.can_be_contradicted_by(card):
			return lie
	return null


## Какую скрытую карту подозреваемого переворачивает карта игрока
## (первая с общим тегом) или null.
static func find_reveal(hidden_cards: Array, card: CardData) -> SuspectCardData:
	for sc in hidden_cards:
		if sc != null and card.shares_tag_with(sc.tags):
			return sc
	return null


## Перебивает ли карта опровержение.
static func counters(refutation: RefutationData, card: CardData) -> bool:
	return refutation != null and refutation.is_countered_by(card)


## Урон по самообладанию за звено: 1 + бонус за связность истории
## (общий тег с картой предыдущего звена).
static func link_damage(prev_card: CardData, card: CardData, coherence_bonus: int) -> int:
	var dmg := 1
	if prev_card != null and card != null and card.shares_tag_with(prev_card.tags):
		dmg += coherence_bonus
	return dmg


## Какие типы карт можно положить в звено (таблица раздела 7).
static func link_accepts_type(link: GameTypes.ChainLink, card_type: GameTypes.CardType) -> bool:
	match link:
		GameTypes.ChainLink.MOTIVE, GameTypes.ChainLink.PROOF:
			return card_type in [GameTypes.CardType.EVIDENCE, GameTypes.CardType.TESTIMONY, GameTypes.CardType.CONTRADICTION]
		GameTypes.ChainLink.WEAPON:
			return card_type == GameTypes.CardType.EVIDENCE
		GameTypes.ChainLink.PLACE:
			return card_type == GameTypes.CardType.PLACE
		GameTypes.ChainLink.KILLER:
			return card_type == GameTypes.CardType.PERSON
	return false


## Можно ли положить карту в звено: тип подходит И у карты есть эта роль.
## Для Места и Убийцы роль не требуется — подходит любая карта Места/Персоны.
static func can_place_in_link(link: GameTypes.ChainLink, card: CardData) -> bool:
	if card == null or not link_accepts_type(link, card.type):
		return false
	if link == GameTypes.ChainLink.PLACE or link == GameTypes.ChainLink.KILLER:
		return true
	if card.type == GameTypes.CardType.CONTRADICTION:
		return true
	return card.can_fill_link(link)
