class_name DuelRules
extends RefCounted
## Правила допроса и финала (разделы 6–7). Только чистые функции: «что будет,
## если положить эту карту». Состояние меняют InterrogationSession и
## AccusationSession.

## Пункты «вашей версии» в финале — по порядку на столе.
const VERSION_LINKS: Array[GameTypes.ChainLink] = [
	GameTypes.ChainLink.MOTIVE,
	GameTypes.ChainLink.PLACE,
	GameTypes.ChainLink.TIME,
	GameTypes.ChainLink.WEAPON,
]

## Какими картами можно оспаривать ответы на допросе и ломать версию в финале.
const ATTACK_TYPES: Array[GameTypes.CardType] = [
	GameTypes.CardType.EVIDENCE,
	GameTypes.CardType.TESTIMONY,
	GameTypes.CardType.CONTRADICTION,
	GameTypes.CardType.PLACE,
	GameTypes.CardType.DEDUCTION,
]


## Ломает ли карта звено версии подозреваемого.
static func breaks_statement(st: StoryStatementData, card: CardData, suspect: SuspectData) -> bool:
	if st == null or suspect == null:
		return false
	return st.is_broken_by(card, suspect.contradiction_ids())


## Какие типы карт подходят к пункту вашей версии. Роль карты не
## проверяется: угадать, какая из улик — мотив, должен сам игрок.
static func link_accepts_type(link: GameTypes.ChainLink, card_type: GameTypes.CardType) -> bool:
	match link:
		GameTypes.ChainLink.MOTIVE:
			return card_type in [GameTypes.CardType.EVIDENCE, GameTypes.CardType.TESTIMONY, GameTypes.CardType.CONTRADICTION, GameTypes.CardType.KNOWLEDGE, GameTypes.CardType.DEDUCTION]
		GameTypes.ChainLink.PLACE:
			return card_type in [GameTypes.CardType.PLACE, GameTypes.CardType.TESTIMONY, GameTypes.CardType.CONTRADICTION, GameTypes.CardType.DEDUCTION]
		GameTypes.ChainLink.TIME:
			# Время выкладывают точно: только карта времени («18:00»).
			return card_type == GameTypes.CardType.TIME
		GameTypes.ChainLink.WEAPON:
			return card_type in [GameTypes.CardType.EVIDENCE, GameTypes.CardType.ITEM, GameTypes.CardType.TESTIMONY, GameTypes.CardType.DEDUCTION]
	return false


static func can_place_in_link(link: GameTypes.ChainLink, card: CardData) -> bool:
	return card != null and link_accepts_type(link, card.type)


## Сколько пунктов версии совпали с решением дела. placed: link -> CardData.
## hand — карты игрока: если предмет убийства не найден, в «Орудие»
## засчитывается и запасная карта (ChainLinkAnswer.fallback_cards).
static func count_correct(case_data: CaseData, placed: Dictionary, hand: Array = []) -> int:
	var n := 0
	for link in placed:
		var ans := case_data.answer_for(link)
		if ans != null and ans.accepts(placed[link], _with_placed(hand, placed)):
			n += 1
	return n


## Выложенные в версию карты тоже считаются «в руке» (на случай, если
## интерфейс убирает их из руки).
static func _with_placed(hand: Array, placed: Dictionary) -> Array:
	var out := hand.duplicate()
	for l in placed:
		if not out.has(placed[l]):
			out.append(placed[l])
	return out
