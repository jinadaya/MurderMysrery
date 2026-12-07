class_name CampaignRuntime
extends RefCounted
## «Движок» кампании: сквозная игра с Таро поверх отдельных дел.
##
## Связь с делами — только через факты (CampaignFacts) и CaseState:
##   • в начале дела GameState передаёт в CaseRuntime снимок фактов
##     (facts_snapshot) — дело может на них сослаться условием, но не
##     обязано;
##   • в конце дела record_case(state) забирает из CaseState исход, найденные
##     нити, вытянутые подсказки Таро и факты, которые дело записало.
## Ни CaseRuntime, ни CaseData о CampaignRuntime не знают.
##
## Счёт партии «Вы : Таро» считается заново из состояния (а не копится),
## поэтому переигровка дела не накручивает очки:
##   вы   — по очку за каждую найденную нить и раскрытое откровение;
##   Таро — по очку за каждую вытянутую у него подсказку (по последнему
##          прохождению каждого дела) и за каждое нераскрытое дело.

var data: CampaignData
var state: CampaignState
## Объект с сигналами EventBus (автозагрузка или тестовый экземпляр).
var bus: Node


func _init(p_data: CampaignData, p_bus: Node, p_state: CampaignState = null) -> void:
	data = p_data
	bus = p_bus
	state = p_state if p_state != null else CampaignState.new()
	state.campaign_id = String(data.id)
	_refresh_automatic()


# =========================================================================
#  Факты
# =========================================================================

func has_fact(fact) -> bool:
	return state.has(String(fact))


## Все факты + вычисляемые (taro_leads). Это и есть снимок для дела.
func facts_snapshot() -> Dictionary:
	var out := state.facts.duplicate()
	if score_taro() > score_player():
		out[CampaignFacts.TARO_LEADS] = true
	return out


func requirement_met(req: CampaignRequirement) -> bool:
	return CampaignRequirement.met(req, facts_snapshot())


# =========================================================================
#  Дела и главы
# =========================================================================

## Открыто ли дело в меню. Дела вне глав кампании открыты всегда.
func is_case_unlocked(case_id: StringName) -> bool:
	var ch := data.find_chapter(case_id)
	return ch == null or requirement_met(ch.requires)


func chapter_title(case_id: StringName) -> String:
	var ch := data.find_chapter(case_id)
	return ch.title if ch != null else ""


## Забрать итоги дела. Вызывается, когда у дела появился исход
## (GameState слушает accusation_finished). Повторный вызов для того же
## прохождения безопасен.
func record_case(cs: CaseState) -> void:
	if cs == null or cs.case_id == "":
		return
	var cid := cs.case_id
	var changed := state.add(CampaignFacts.done(cid))
	if cs.case_outcome == "won":
		changed = state.add(CampaignFacts.won(cid)) or changed
	for t in cs.campaign_threads:
		if state.add(CampaignFacts.thread(t)):
			state.thread_order.append(t)
			changed = true
	for f in cs.campaign_facts_set:
		changed = state.add(f) or changed
	state.case_results[cid] = {
		"outcome": cs.case_outcome,
		"taro_hints": cs.taro_hints_drawn.size(),
		"threads": cs.campaign_threads.duplicate(),
	}
	_refresh_automatic()
	bus.campaign_changed.emit()


# =========================================================================
#  Нити и счёт
# =========================================================================

## Найденные нити в порядке находки (с лицом из CampaignData, если оно есть).
func found_threads() -> Array[StringName]:
	var out: Array[StringName] = []
	for t in state.thread_order:
		out.append(StringName(t))
	# Факты могли прийти не через record_case (например, из старого сохранения).
	for k in state.facts:
		var key := String(k)
		if key.begins_with(CampaignFacts.THREAD):
			var id := StringName(key.trim_prefix(CampaignFacts.THREAD))
			if not out.has(id):
				out.append(id)
	return out


## Нити дела, которые кампания ждёт (по ThreadData.case_id), и сколько из них найдено.
func threads_of_case(case_id: StringName) -> Array[ThreadData]:
	var out: Array[ThreadData] = []
	for t in data.threads:
		if t != null and t.case_id == case_id:
			out.append(t)
	return out


func score_player() -> int:
	return CampaignFacts.count(state.facts, CampaignFacts.THREAD) \
		+ CampaignFacts.count(state.facts, CampaignFacts.REVELATION)


func score_taro() -> int:
	var n := 0
	for cid in state.case_results:
		var r: Dictionary = state.case_results[cid]
		n += int(r.get("taro_hints", 0))
		if r.get("outcome", "") != "won":
			n += 1
	return n


# =========================================================================
#  Письма Таро
# =========================================================================

## Письма, которые пришли, но ещё не прочитаны (по порядку кампании).
func pending_letters() -> Array[TaroLetterData]:
	var out: Array[TaroLetterData] = []
	var facts := facts_snapshot()
	for l in data.letters:
		if l != null and not facts.has(CampaignFacts.letter(l.id)) \
				and CampaignRequirement.met(l.requires, facts):
			out.append(l)
	return out


func read_letters() -> Array[TaroLetterData]:
	var out: Array[TaroLetterData] = []
	for l in data.letters:
		if l != null and has_fact(CampaignFacts.letter(l.id)):
			out.append(l)
	return out


func mark_letter_read(letter_id: StringName) -> void:
	if state.add(CampaignFacts.letter(letter_id)):
		_refresh_automatic()
		bus.campaign_changed.emit()


# =========================================================================
#  Доска Таро: откровения
# =========================================================================

func is_revealed(rev: RevelationData) -> bool:
	return rev != null and has_fact(CampaignFacts.revelation(rev.id))


func found_revelations() -> Array[RevelationData]:
	var out: Array[RevelationData] = []
	for r in data.revelations:
		if is_revealed(r):
			out.append(r)
	return out


static func _link_signature(ids: Array) -> String:
	var s: Array = []
	for i in ids:
		s.append(String(i))
	s.sort()
	return "+".join(s)


func _all_threads_found(rev: RevelationData) -> bool:
	for t in rev.threads:
		if not has_fact(CampaignFacts.thread(t)):
			return false
	return true


## Игрок связал нити на доске Таро. Возвращает раскрытое откровение или
## null (ошибка бесплатна). Повтор уже раскрытого возвращает его же.
func try_link(thread_ids: Array) -> RevelationData:
	if thread_ids.size() < 2:
		return null
	for t in thread_ids:
		if not has_fact(CampaignFacts.thread(t)):
			return null
	var sig := _link_signature(thread_ids)
	for r in data.revelations:
		if r == null or r.threads.size() != thread_ids.size():
			continue
		if _link_signature(r.threads) != sig or not requirement_met(r.requires):
			continue
		state.links_tried[sig] = String(r.id)
		_reveal(r)
		return r
	state.links_tried[sig] = ""
	return null


func _reveal(r: RevelationData) -> void:
	if state.add(CampaignFacts.revelation(r.id)):
		bus.revelation_found.emit(r)
		bus.campaign_changed.emit()
		_refresh_automatic()


## Откровения с automatic раскрываются сами, когда все нити найдены.
func _refresh_automatic() -> void:
	for r in data.revelations:
		if r != null and r.automatic and not is_revealed(r) and _all_threads_found(r) \
				and requirement_met(r.requires):
			_reveal(r)


# =========================================================================
#  Сохранение
# =========================================================================

func to_dict() -> Dictionary:
	return state.to_dict()


func save(path: String) -> bool:
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		push_error("Не удалось сохранить кампанию: %s" % FileAccess.get_open_error())
		return false
	f.store_string(JSON.stringify(state.to_dict(), "\t"))
	return true


static func load_state(path: String) -> CampaignState:
	if not FileAccess.file_exists(path):
		return null
	var parsed = JSON.parse_string(FileAccess.get_file_as_string(path))
	if typeof(parsed) != TYPE_DICTIONARY:
		return null
	return CampaignState.from_dict(parsed)
