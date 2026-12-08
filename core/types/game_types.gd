class_name GameTypes
extends RefCounted
## Общие перечисления игры. Собраны в одном месте, чтобы ресурсы и системы
## ссылались на одни и те же значения: GameTypes.CardType.ITEM и т.д.
##
## ВАЖНО: в .tres файлах перечисления хранятся числами. Новые значения
## добавляйте ТОЛЬКО в конец списка, иначе уже созданные ресурсы «съедут».

## Тип карты (раздел 3 дизайн-документа).
enum CardType {
	ACTION,        ## Действие: отдельный пул, только в мини-игре со слотами.
	ITEM,          ## Предмет: берётся в колоду, имеет заряды.
	KNOWLEDGE,     ## Знание: берётся в колоду.
	EVIDENCE,      ## Улика: только с объектов.
	TESTIMONY,     ## Показание: только из допросов.
	CONTRADICTION, ## Противоречие: когда ложь накрыта уликой.
	PERSON,        ## Персона: выдаётся при знакомстве с подозреваемым.
	PLACE,         ## Место: выдаётся при первом посещении локации.
	DEDUCTION,     ## Вывод: игрок связал две карты на доске выводов.
	TAROT,         ## Аркан: карта Таро, которую злодей кампании оставил на месте (знак, нить кампании).
	TIME,          ## Время: точное время («18:00»). Только они кладутся в пункт «Время» вашей версии.
}

## Звенья «вашей версии» в финале: мотив, место, время, орудие.
## KILLER и PROOF остались от первой версии дуэли и в финале больше не
## используются (убийца — это сам обвиняемый). Их не удаляем, чтобы не
## «съехали» числа в уже сохранённых .tres.
enum ChainLink {
	MOTIVE, ## Мотив
	WEAPON, ## Орудие
	PLACE,  ## Место
	KILLER, ## (не используется)
	PROOF,  ## (не используется)
	TIME,   ## Время
}

## Что ожидает слот объекта (раздел 5, уровень 3).
enum SlotKind {
	ACTION,    ## Действие
	TOOL,      ## Инструмент (карта-предмет)
	KNOWLEDGE, ## Знание
	ANY,       ## Любая карта
}

## Ответ подозреваемого на вопрос допроса.
enum SuspectCardKind {
	FACT,  ## Правда.
	LIE,   ## Ложь: её можно оспорить уликой и получить Противоречие.
	ALIBI, ## Правда, которая его защищает.
}

## Что происходит, когда напряжение в допросе дошло до максимума (раздел 8).
enum SilenceRule {
	UNTIL_ANY_NEW_EVIDENCE,     ## Молчит до любой новой улики (Нормальный).
	UNTIL_RELEVANT_EVIDENCE,    ## Молчит до новой улики, опровергающей его ложь (Шерлок).
	FOREVER,                    ## Молчит навсегда.
}

## Что при провале обвинения (раздел 7).
enum AccusationFailRule {
	RETRY_WITH_LOSSES, ## Вторая попытка, выложенные карты сгорают.
	CASE_CLOSED,       ## Дело закрыто, плохая концовка.
}


static func card_type_name(t: int) -> String:
	match t:
		CardType.ACTION: return "Действие"
		CardType.ITEM: return "Предмет"
		CardType.KNOWLEDGE: return "Знание"
		CardType.EVIDENCE: return "Улика"
		CardType.TESTIMONY: return "Показание"
		CardType.CONTRADICTION: return "Противоречие"
		CardType.PERSON: return "Персона"
		CardType.PLACE: return "Место"
		CardType.DEDUCTION: return "Вывод"
		CardType.TAROT: return "Аркан"
		CardType.TIME: return "Время"
	return "?"


static func chain_link_name(l: int) -> String:
	match l:
		ChainLink.MOTIVE: return "Мотив"
		ChainLink.WEAPON: return "Орудие"
		ChainLink.PLACE: return "Место"
		ChainLink.KILLER: return "Убийца"
		ChainLink.PROOF: return "Доказательство"
		ChainLink.TIME: return "Время"
	return "?"


static func slot_kind_name(k: int) -> String:
	match k:
		SlotKind.ACTION: return "Действие"
		SlotKind.TOOL: return "Предмет"
		SlotKind.KNOWLEDGE: return "Знание"
		SlotKind.ANY: return "Любая карта"
	return "?"


## Какие типы карт можно положить в слот данного вида.
static func slot_accepts(kind: int, card_type: int) -> bool:
	match kind:
		SlotKind.ACTION: return card_type == CardType.ACTION
		SlotKind.TOOL: return card_type == CardType.ITEM
		SlotKind.KNOWLEDGE: return card_type == CardType.KNOWLEDGE
		SlotKind.ANY: return true
	return false
