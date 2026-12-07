@tool
class_name QuestionData
extends Resource
## Вопрос в блокноте сыщика: «Кто звонил Кену в 23:00?».
##
## Блокнот даёт игроку цели, но не подсказывает ответы: вопрос появляется,
## когда игрок наткнулся на загадку (opens_when), и закрывается, когда
## ответ найден (answered_when). Оба списка — обычные условия: «Есть карта»,
## «Флаг», «Прозвучал ответ», «Счётчик»…
##
## Появившийся вопрос не исчезает, закрытый — не открывается снова.
## Лежат в CaseData.questions. Проверяет их CaseRuntime.refresh_questions.

@export var id: StringName
## Сам вопрос. **Жирные слова** работают.
@export_multiline var text: String = ""
## Когда вопрос появляется в блокноте. Пусто — с начала дела.
@export var opens_when: Array[ConditionData] = []
## Когда вопрос считается решённым. Пусто — никогда (вопрос-напоминание).
@export var answered_when: Array[ConditionData] = []
## Что записать под решённым вопросом: «Звонила Барбара».
@export_multiline var answer: String = ""
