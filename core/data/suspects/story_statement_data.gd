@tool
class_name StoryStatementData
extends Resource
## Одно звено «версии» обвиняемого в финале (раздел 7).
##
## Обвиняемый выкладывает свою историю вечера по времени:
##   19:00  Я был на **кухне**.          — правда
##   19:30  Подал **ужин**.               — правда
##   20:00  Вернулся на **кухню**.        — ЛОЖЬ: садовник видел его у сарая
##   21:00  Ушёл домой.                   — к делу не относится
##
## Игрок выбирает звено и кладёт карту. Ложь (is_lie) ломается картой из
## broken_by / по метке / любым Противоречием этого подозреваемого.
## Если у сломанного звена есть fallback, обвиняемый отступает на новую,
## более слабую версию — её тоже надо сломать.
## Правду сломать нельзя: каждая попытка стоит убедительности, а обвиняемый
## отвечает репликой defense. Звенья irrelevant («ушёл домой в 21:00»)
## игра не рассматривает вовсе. Когда сломана вся ложь — защита рухнула,
## и игрок излагает свою версию (мотив, место, время, орудие).

@export var id: StringName
## Время или подпись звена: «19:30», «после ужина».
@export var time: String = ""
## Что утверждает обвиняемый. **Жирные слова** — подсказки.
@export_multiline var text: String = ""
## Это ложь, которую можно сломать.
@export var is_lie: bool = false
## К делу не относится: игра это звено не рассматривает (карту не положить).
@export var irrelevant: bool = false
## На что он отступает, когда это звено сломано («Ну, заглянул в
## раздевалку проверить порядок»). Обычно тоже ложь со своим broken_by.
@export var fallback: StoryStatementData

@export_group("Чем сломать")
@export var broken_by: Array[CardData] = []
## Или любая карта с одной из скрытых меток.
@export var broken_by_tags: Array[StringName] = []
## Любое Противоречие, полученное на допросе этого же человека, тоже ломает.
@export var broken_by_his_contradictions: bool = true

@export_group("Реплики")
## Ответ на неудачную попытку («Спросите горничную!»). Пусто — общая
## реплика из диалога (повод deflect).
@export_multiline var defense: String = ""
## Что он говорит, когда ложь сломана («Ладно… я выходил в сад»).
@export_multiline var broken_line: String = ""
## Подсказка в режимах с show_story_hints («Кто видел его в восемь?»).
@export var hint: String = ""


## contradictions — id карт Противоречий, которые даёт ложь этого человека.
func is_broken_by(card: CardData, contradictions: Array = []) -> bool:
	if not is_lie or irrelevant or card == null:
		return false
	for c in broken_by:
		if c != null and c.id == card.id:
			return true
	for t in broken_by_tags:
		if card.has_tag(t):
			return true
	return broken_by_his_contradictions and card.type == GameTypes.CardType.CONTRADICTION and contradictions.has(card.id)
