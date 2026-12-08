class_name CaseState
extends RefCounted
## Всё, что меняется во время прохождения дела (раздел 10, «Состояние»).
## Только простые типы и id-строки — поэтому состояние легко сохранить в
## JSON (to_dict / from_dict). Статичные ресурсы (CardData и т.д.) здесь
## НЕ хранятся, только их id.

const VERSION := 3

var case_id: String = ""
var mode_id: String = ""

## Карты игрока по порядку получения (id).
var hand: Array[String] = []
## Оставшиеся заряды предметов: id -> int.
var charges: Dictionary = {}
## Флаги сюжета: имя -> bool.
var flags: Dictionary = {}
## Числовые счётчики: имя -> int (с версии 2).
var counters: Dictionary = {}
## id триггеров с once, которые уже сработали (с версии 2).
var fired_triggers: Array[String] = []
## Доска выводов: id сделанных выводов и пробованные пары (сигнатура -> id вывода или "").
var deductions_done: Array[String] = []
var deduction_tried: Dictionary = {}
## Раскладка карт на доске (только для интерфейса): место -> [id карт снизу вверх].
var board_layout: Dictionary = {}
## Блокнот: появившиеся и решённые вопросы (id).
var opened_questions: Array[String] = []
var answered_questions: Array[String] = []
## Ватсон: сколько подсказок взято и ключ последней (повтор — подробнее).
var watson_used: int = 0
var watson_last: String = ""
var unlocked_locations: Array[String] = []
var visited_locations: Array[String] = []
## id объекта -> InspectableState
var inspectables: Dictionary = {}
## id подозреваемого -> SuspectState
var suspects: Dictionary = {}
## Сказанные once-реплики ("suspect_id:index").
var said_lines: Array[String] = []
## Уже показанные подсказки обучения (id).
var shown_hints: Array[String] = []
## Журнал (тексты результатов) — для карты-журнала и отладки.
var journal: Array[String] = []
var accusation_attempts_used: int = 0
## --- Кампания (с версии 3). Дело не знает кампанию: оно получает снимок
## фактов на входе и копит находки на выходе, а кампания забирает их в конце.
## Снимок фактов кампании на начало дела (факт -> true). Только чтение.
var campaign_facts: Dictionary = {}
## Факты, которые дело записало само (SetCampaignFactEffect).
var campaign_facts_set: Array[String] = []
## Найденные в деле нити Таро (id нитей).
var campaign_threads: Array[String] = []
## Вытянутые подсказки Таро (id, по порядку).
var taro_hints_drawn: Array[String] = []
## "", "won", "failed", "closed"
var case_outcome: String = ""
## Почему дело проиграно (когда case_outcome = "closed"): wrong_accused,
## not_convinced, accident, court, dead_end. Игроку показываем причину,
## но не разгадку.
var fail_reason: String = ""


class InspectableState:
	## Объект открыт (для starts_hidden-объектов).
	var unlocked: bool = true
	## Сигнатура комбинации -> id рецепта ("" = неверная комбинация).
	var tried: Dictionary = {}
	var wrong_attempts: int = 0
	## id сработавших рецептов.
	var completed: Array[String] = []
	## Тексты, которые показывал рецепт (для идемпотентного повтора).
	var recipe_texts: Dictionary = {}
	## Объект закрыт (кончились попытки).
	var locked: bool = false
	## Объект снова открылся после закрытия (для индикатора).
	var reopened: bool = false

	func to_dict() -> Dictionary:
		return {
			"unlocked": unlocked, "tried": tried, "wrong_attempts": wrong_attempts,
			"completed": completed, "recipe_texts": recipe_texts,
			"locked": locked, "reopened": reopened,
		}

	static func from_dict(d: Dictionary) -> InspectableState:
		var s := InspectableState.new()
		s.unlocked = d.get("unlocked", true)
		s.tried = d.get("tried", {})
		s.wrong_attempts = int(d.get("wrong_attempts", 0))
		s.completed.assign(d.get("completed", []))
		s.recipe_texts = d.get("recipe_texts", {})
		s.locked = d.get("locked", false)
		s.reopened = d.get("reopened", false)
		return s


class SuspectState:
	var met: bool = false
	## Открытые карты подозреваемого (id SuspectCardData).
	var revealed: Array[String] = []
	## Скрытые карты, добавленные эффектом AddSuspectCardEffect.
	var added: Array[String] = []
	## Ложь, уже накрытая противоречием.
	var contradicted: Array[String] = []
	## Карты игрока, уже показанные этому подозреваемому.
	var played: Array[String] = []
	var tension: int = 0
	var silent: bool = false

	func to_dict() -> Dictionary:
		return {
			"met": met, "revealed": revealed, "added": added,
			"contradicted": contradicted, "played": played,
			"tension": tension, "silent": silent,
		}

	static func from_dict(d: Dictionary) -> SuspectState:
		var s := SuspectState.new()
		s.met = d.get("met", false)
		s.revealed.assign(d.get("revealed", []))
		s.added.assign(d.get("added", []))
		s.contradicted.assign(d.get("contradicted", []))
		s.played.assign(d.get("played", []))
		s.tension = int(d.get("tension", 0))
		s.silent = d.get("silent", false)
		return s


func get_inspectable(id: StringName) -> InspectableState:
	var key := String(id)
	if not inspectables.has(key):
		inspectables[key] = InspectableState.new()
	return inspectables[key]


func get_suspect(id: StringName) -> SuspectState:
	var key := String(id)
	if not suspects.has(key):
		suspects[key] = SuspectState.new()
	return suspects[key]


func to_dict() -> Dictionary:
	var insp := {}
	for k in inspectables:
		insp[k] = inspectables[k].to_dict()
	var sus := {}
	for k in suspects:
		sus[k] = suspects[k].to_dict()
	return {
		"version": VERSION,
		"case_id": case_id, "mode_id": mode_id,
		"hand": hand, "charges": charges, "flags": flags,
		"counters": counters, "fired_triggers": fired_triggers,
		"deductions_done": deductions_done, "deduction_tried": deduction_tried,
		"board_layout": board_layout,
		"opened_questions": opened_questions, "answered_questions": answered_questions,
		"watson_used": watson_used, "watson_last": watson_last,
		"unlocked_locations": unlocked_locations, "visited_locations": visited_locations,
		"inspectables": insp, "suspects": sus,
		"said_lines": said_lines, "journal": journal, "shown_hints": shown_hints,
		"accusation_attempts_used": accusation_attempts_used,
		"case_outcome": case_outcome, "fail_reason": fail_reason,
		"campaign_facts": campaign_facts, "campaign_facts_set": campaign_facts_set,
		"campaign_threads": campaign_threads, "taro_hints_drawn": taro_hints_drawn,
	}


static func from_dict(d: Dictionary) -> CaseState:
	var s := CaseState.new()
	s.case_id = d.get("case_id", "")
	s.mode_id = d.get("mode_id", "")
	s.hand.assign(d.get("hand", []))
	# JSON превращает все числа во float — возвращаем int.
	for k in d.get("charges", {}):
		s.charges[k] = int(d["charges"][k])
	s.flags = d.get("flags", {})
	# Версия 1 не знала счётчиков и триггеров — пустые значения подходят.
	for k in d.get("counters", {}):
		s.counters[k] = int(d["counters"][k])
	s.fired_triggers.assign(d.get("fired_triggers", []))
	s.deductions_done.assign(d.get("deductions_done", []))
	s.deduction_tried = d.get("deduction_tried", {})
	s.board_layout = d.get("board_layout", {})
	s.opened_questions.assign(d.get("opened_questions", []))
	s.answered_questions.assign(d.get("answered_questions", []))
	s.watson_used = int(d.get("watson_used", 0))
	s.watson_last = d.get("watson_last", "")
	s.unlocked_locations.assign(d.get("unlocked_locations", []))
	s.visited_locations.assign(d.get("visited_locations", []))
	var insp: Dictionary = d.get("inspectables", {})
	for k in insp:
		s.inspectables[k] = InspectableState.from_dict(insp[k])
	var sus: Dictionary = d.get("suspects", {})
	for k in sus:
		s.suspects[k] = SuspectState.from_dict(sus[k])
	s.said_lines.assign(d.get("said_lines", []))
	s.shown_hints.assign(d.get("shown_hints", []))
	s.journal.assign(d.get("journal", []))
	s.accusation_attempts_used = int(d.get("accusation_attempts_used", 0))
	s.case_outcome = d.get("case_outcome", "")
	s.fail_reason = d.get("fail_reason", "")
	# Версии 1–2 не знали кампании — пустые значения подходят.
	s.campaign_facts = d.get("campaign_facts", {})
	s.campaign_facts_set.assign(d.get("campaign_facts_set", []))
	s.campaign_threads.assign(d.get("campaign_threads", []))
	s.taro_hints_drawn.assign(d.get("taro_hints_drawn", []))
	return s
