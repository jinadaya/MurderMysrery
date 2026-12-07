@tool
class_name TriggerData
extends Resource
## Триггер дела: «когда в игре случилось СОБЫТИЕ и выполнены УСЛОВИЯ —
## выполнить ЭФФЕКТЫ». Лежат в CaseData.triggers.
##
## Это способ делать сюжетные повороты без кода: «после третьей улики
## звонит телефон», «как только посетили сарай — открывается погреб»,
## «когда счётчик time дошёл до 8 — свидетель уезжает».
##
## Рецепты и реплики тоже запускают эффекты, но только «на месте» (у объекта,
## в разговоре). Триггер слушает всё дело целиком.
##
## Проверяет триггеры CaseRuntime (метод notify_event): правила по-прежнему
## живут в одном месте, а триггер — это только данные.

## События, на которые может реагировать триггер. В subject — id того,
## с чем событие случилось (карта, флаг, локация...).
## Новые значения — ТОЛЬКО в конец списка (в .tres они хранятся числами).
enum Event {
	ANY_CHANGE,        ## Любое изменение: «как только условия выполнились».
	CASE_STARTED,      ## Дело началось.
	CARD_GAINED,       ## Получена карта (subject — id карты).
	FLAG_CHANGED,      ## Изменился флаг (subject — имя флага).
	LOCATION_VISITED,  ## Первое посещение локации (subject — id локации).
	LOCATION_UNLOCKED, ## Локация открылась (subject — id локации).
	RECIPE_DONE,       ## Сработал рецепт (subject — id рецепта).
	SUSPECT_MET,       ## Знакомство с персонажем (subject — id персонажа).
	CONTRADICTION,     ## Найдено Противоречие (subject — id персонажа).
	SUSPECT_SILENCED,  ## Персонаж замолчал (subject — id персонажа).
	COUNTER_CHANGED,   ## Изменился счётчик (subject — имя счётчика).
	DEDUCTION_MADE,    ## Сделан вывод на доске (subject — id вывода).
	ANSWER_REVEALED,   ## Прозвучал ответ на допросе (subject — id персонажа).
	TARO_THREAD_FOUND, ## Найдена нить Таро (subject — id нити).
	TARO_HINT_DRAWN,   ## Вытянута подсказка Таро (subject — id подсказки).
}

@export var id: StringName
## Когда проверять триггер.
@export var event: Event = Event.ANY_CHANGE
## С чем должно случиться событие (id карты, флага, локации...).
## Пусто — подходит любое.
@export var subject: StringName
## Дополнительные условия: все должны выполняться.
@export var conditions: Array[ConditionData] = []
## Что происходит.
@export var effects: Array[EffectData] = []
## Сработать только один раз (для события «Любое» — всегда один раз,
## иначе триггер срабатывал бы на каждое действие игрока).
@export var once: bool = true


func matches(e: Event, subj: StringName) -> bool:
	if event == Event.ANY_CHANGE:
		return true
	if event != e:
		return false
	return subject == &"" or subject == subj


func is_once() -> bool:
	return once or event == Event.ANY_CHANGE


static func event_name(e: int) -> String:
	match e:
		Event.ANY_CHANGE: return "Любое изменение"
		Event.CASE_STARTED: return "Дело началось"
		Event.CARD_GAINED: return "Получена карта"
		Event.FLAG_CHANGED: return "Изменился флаг"
		Event.LOCATION_VISITED: return "Посещена локация"
		Event.LOCATION_UNLOCKED: return "Открылась локация"
		Event.RECIPE_DONE: return "Сработал рецепт"
		Event.SUSPECT_MET: return "Знакомство с персонажем"
		Event.CONTRADICTION: return "Найдено Противоречие"
		Event.SUSPECT_SILENCED: return "Персонаж замолчал"
		Event.COUNTER_CHANGED: return "Изменился счётчик"
		Event.DEDUCTION_MADE: return "Сделан вывод"
		Event.ANSWER_REVEALED: return "Прозвучал ответ"
		Event.TARO_THREAD_FOUND: return "Найдена нить Таро"
		Event.TARO_HINT_DRAWN: return "Вытянута карта Таро"
	return "?"
