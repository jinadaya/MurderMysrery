@tool
class_name SlotCondition
extends Resource
## Что должно лежать в одном слоте, чтобы рецепт сработал.
##
## Точность (score) нужна для правила «самый точный рецепт побеждает»:
## если подходят несколько рецептов, срабатывает тот, у которого сумма
## точностей по слотам больше. «Обыскать + Фонарик» точнее, чем
## «Обыскать + пусто», а «Обыскать + любой предмет с тегом свет» — между ними.

enum Mode {
	SPECIFIC_CARD, ## Конкретная карта (поле card).
	HAS_TAG,       ## Любая карта с тегом (поле tag).
	OF_TYPE,       ## Любая карта указанного типа (поле card_type).
	ANY_CARD,      ## Любая карта, но слот не пустой.
	EMPTY,         ## Слот обязан быть пустым.
	IGNORE,        ## Неважно, что в слоте (в том числе пусто).
}

@export var mode: Mode = Mode.SPECIFIC_CARD
@export var card: CardData
@export var tag: StringName
@export var card_type: GameTypes.CardType = GameTypes.CardType.ITEM

const SCORE := {
	Mode.SPECIFIC_CARD: 8,
	Mode.HAS_TAG: 4,
	Mode.OF_TYPE: 2,
	Mode.ANY_CARD: 1,
	Mode.EMPTY: 1,
	Mode.IGNORE: 0,
}


## Подходит ли карта (null = пустой слот).
func matches(c: CardData) -> bool:
	match mode:
		Mode.SPECIFIC_CARD:
			return c != null and card != null and c.id == card.id
		Mode.HAS_TAG:
			return c != null and c.has_tag(tag)
		Mode.OF_TYPE:
			return c != null and c.type == card_type
		Mode.ANY_CARD:
			return c != null
		Mode.EMPTY:
			return c == null
		Mode.IGNORE:
			return true
	return false


func score() -> int:
	return SCORE.get(mode, 0)


## Может ли эта карта вообще когда-нибудь подойти (для повторного открытия
## объекта: «появилась карта, подходящая к непройденному рецепту»).
func could_use(c: CardData) -> bool:
	match mode:
		Mode.SPECIFIC_CARD, Mode.HAS_TAG, Mode.OF_TYPE:
			return matches(c)
	return false


func describe() -> String:
	match mode:
		Mode.SPECIFIC_CARD: return card.title if card else "?"
		Mode.HAS_TAG: return "#" + String(tag)
		Mode.OF_TYPE: return GameTypes.card_type_name(card_type)
		Mode.ANY_CARD: return "любая"
		Mode.EMPTY: return "пусто"
		Mode.IGNORE: return "*"
	return "?"


## Удобный конструктор для кода и тестов.
static func specific(c: CardData) -> SlotCondition:
	var s := SlotCondition.new()
	s.mode = Mode.SPECIFIC_CARD
	s.card = c
	return s


static func make(m: Mode) -> SlotCondition:
	var s := SlotCondition.new()
	s.mode = m
	return s
