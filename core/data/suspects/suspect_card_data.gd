@tool
class_name SuspectCardData
extends Resource
## Реплика-ответ на допросе (раздел 6). Из таких ответов строится дерево
## разговора:
##
##   • ВОПРОС ВЕРХНЕГО УРОВНЯ: parent пуст, question задан («Где вы были?»).
##     Игрок выбирает его из списка.
##   • ВСТУПЛЕНИЕ: parent и question пусты — звучит само в начале разговора.
##   • УТОЧНЕНИЕ: parent = id другого ответа. Открывается, когда игрок
##     нажимает на **жирное слово** keyword в тексте родителя, или кладёт
##     на родителя карту из opened_by_cards, или (opened_by_contradiction)
##     когда ложь родителя накрыта — это «правда, которую пришлось сказать».
##
## Любой прозвучавший ответ можно оспорить картой из руки:
##   ложь + верная карта  -> Противоречие (contradiction_card);
##   карта из opened_by_cards уточнения -> уточнение;
##   иначе -> обвиняемый объясняется (defense), напряжение +1.
##
## В текстах выделяйте **ключевые слова** двумя звёздочками: игра покажет
## их жирным. Это главная подсказка игроку. В колоду игрока эта карта
## никогда не попадает.

@export var id: StringName
@export var kind: GameTypes.SuspectCardKind = GameTypes.SuspectCardKind.FACT
## Вопрос игрока. Пусто = подозреваемый говорит это сам в начале разговора.
@export var question: String = ""
## Ответ. **Жирные слова** — подсказки игроку.
@export_multiline var text: String = ""
## Показание, которое игрок получит, услышав ответ.
@export var reveals_testimony: CardData

## Что он говорит, если ответ оспорили картой, которая ничего не меняет.
## Пусто — общая реплика диалога (повод miss).
@export_multiline var defense: String = ""

@export_group("Уточнение")
## id ответа-родителя. Пусто — вопрос верхнего уровня или вступление.
@export var parent: StringName
## Жирное слово в тексте родителя, по которому открывается уточнение.
## Если такого слова в тексте нет, игра покажет его отдельной ссылкой.
@export var keyword: String = ""
## Карты, положив которые на родителя, игрок тоже откроет уточнение.
@export var opened_by_cards: Array[CardData] = []
## Открывается само, когда ложь родителя накрыта Противоречием.
@export var opened_by_contradiction: bool = false
## Вопрос или уточнение доступно только при этих условиях. Так делаются
## «темы по находкам»: вопрос «Что это за письмо?» с условием HasCard(письмо)
## появится, как только игрок найдёт письмо. Пусто — всегда.
@export var conditions: Array[ConditionData] = []

@export_group("Ложь")
## Устарело: то же, что пустой question. Оставлено для совместимости.
@export var is_opening_statement: bool = false
## Карты, которыми можно оспорить эту ложь.
@export var contradicted_by: Array[CardData] = []
## Или любая карта с одной из этих скрытых меток.
@export var contradicted_by_tags: Array[StringName] = []
## Карта «Противоречие», которую получит игрок.
@export var contradiction_card: CardData

@export_group("Появление")
## Вопрос появляется только после AddSuspectCardEffect (например, когда
## игрок нашёл улику, о которой можно спросить).
@export var starts_hidden: bool = false
## Эффекты, когда ответ прозвучал (флаг, новая локация...).
@export var on_reveal_effects: Array[EffectData] = []


func is_lie() -> bool:
	return kind == GameTypes.SuspectCardKind.LIE


## Подозреваемый говорит это сам, без вопроса.
func is_opening() -> bool:
	return parent == &"" and (is_opening_statement or question == "")


func is_follow_up() -> bool:
	return parent != &""


func is_opened_by_card(card: CardData) -> bool:
	if card == null:
		return false
	for c in opened_by_cards:
		if c != null and c.id == card.id:
			return true
	return false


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
