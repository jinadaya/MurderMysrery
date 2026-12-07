class_name CampaignValidator
extends RefCounted
## Проверка кампании (сквозного сюжета с Таро) на ошибки автора:
##   • главы ссылаются на существующие дела;
##   • каждая нить кампании лежит хотя бы на одной карте какого-то дела,
##     и наоборот — каждая нить на картах описана в кампании;
##   • откровения связывают существующие нити (2 и больше);
##   • факты в условиях кто-то может получить (won:/thread:/… с верными id,
##     свои слова — записаны эффектом «Записать факт кампании» в каком-то деле);
##   • каждое дело решается без кампании (это проверяет CaseSolver в
##     редакторе дел — здесь не повторяем, это долго).
##
## Запуск: tools/validate_campaign.gd (File > Run) или тесты.

var errors: PackedStringArray = []
var warnings: PackedStringArray = []

var _campaign: CampaignData
var _cases := {}           # id дела -> CaseData
var _thread_cards := {}    # id нити -> ["дело: карта", ...]
var _custom_facts := {}    # слово -> id дела, которое его пишет


static func validate(campaign: CampaignData, cases: Array) -> CampaignValidator:
	var v := CampaignValidator.new()
	v._run(campaign, cases)
	return v


func is_ok() -> bool:
	return errors.is_empty()


func report() -> String:
	var lines: PackedStringArray = []
	for e in errors:
		lines.append("ОШИБКА: " + e)
	for w in warnings:
		lines.append("внимание: " + w)
	if lines.is_empty():
		lines.append("Кампания «%s»: ошибок не найдено." % _campaign.title)
	return "\n".join(lines)


func _run(campaign: CampaignData, cases: Array) -> void:
	_campaign = campaign
	for c in cases:
		if c != null:
			_cases[c.id] = c
			_index_case(c)
	_check_threads()
	_check_chapters()
	_check_revelations()
	_check_letters()


func _index_case(c: CaseData) -> void:
	for card in c.campaign_thread_cards():
		var key := card.campaign_thread
		if not _thread_cards.has(key):
			_thread_cards[key] = []
		_thread_cards[key].append("%s: «%s»" % [c.id, card.title])
	var visited := {}
	var stack: Array = [c]
	while not stack.is_empty():
		var r: Resource = stack.pop_back()
		if r == null or visited.has(r) or r is PackedScene or r is Texture or r is Script:
			continue
		visited[r] = true
		if r is SetCampaignFactEffect and r.fact != &"":
			_custom_facts[String(r.fact)] = c.id
		stack.append_array(CaseValidator._sub_resources(r))


func _check_threads() -> void:
	var seen := {}
	for t in _campaign.threads:
		if t == null:
			errors.append("Пустой элемент в списке нитей.")
			continue
		if t.id == &"":
			errors.append("Нить без id: «%s»." % t.title)
			continue
		if seen.has(t.id):
			errors.append("Две нити с id '%s'." % t.id)
		seen[t.id] = true
		if not _thread_cards.has(t.id):
			warnings.append("Нить '%s' («%s») не лежит ни на одной карте дел — её нельзя найти." % [t.id, t.title])
		if t.case_id != &"" and not _cases.has(t.case_id):
			warnings.append("Нить '%s': нет дела с id '%s'." % [t.id, t.case_id])
	for key in _thread_cards:
		if not seen.has(key):
			warnings.append("Нить '%s' стоит на карте (%s), но в кампании не описана — на доске Таро будет без названия." % [key, ", ".join(_thread_cards[key])])


func _check_chapters() -> void:
	var seen := {}
	for ch in _campaign.chapters:
		if ch == null:
			errors.append("Пустой элемент в списке глав.")
			continue
		if not _cases.has(ch.case_id):
			errors.append("Глава «%s»: нет дела с id '%s'." % [ch.title, ch.case_id])
		if seen.has(ch.case_id):
			errors.append("Дело '%s' стоит в двух главах." % ch.case_id)
		seen[ch.case_id] = true
		_check_requirement(ch.requires, "Глава «%s»" % ch.title)


func _check_revelations() -> void:
	var seen := {}
	for r in _campaign.revelations:
		if r == null:
			errors.append("Пустой элемент в списке откровений.")
			continue
		var name := "Откровение '%s'" % r.id
		if r.id == &"":
			errors.append("Откровение без id: «%s»." % r.title)
		elif seen.has(r.id):
			errors.append("Два откровения с id '%s'." % r.id)
		seen[r.id] = true
		if r.threads.size() < 2 and not r.automatic:
			errors.append("%s: нужно связать минимум 2 нити (или отметить «раскрывается само»)." % name)
		for t in r.threads:
			if _campaign.find_thread(t) == null:
				errors.append("%s: нет нити '%s'." % [name, t])
		_check_requirement(r.requires, name)


func _check_letters() -> void:
	var seen := {}
	for l in _campaign.letters:
		if l == null:
			errors.append("Пустой элемент в списке писем.")
			continue
		if l.id == &"":
			errors.append("Письмо без id: «%s»." % l.title)
		elif seen.has(l.id):
			errors.append("Два письма с id '%s'." % l.id)
		seen[l.id] = true
		if l.text == "":
			warnings.append("Письмо '%s' без текста." % l.id)
		_check_requirement(l.requires, "Письмо '%s'" % l.id)


func _check_requirement(req: CampaignRequirement, where: String) -> void:
	if req == null:
		return
	for f in req.mentioned_facts():
		var problem := fact_problem(String(f))
		if problem != "":
			errors.append("%s: %s" % [where, problem])


## Почему факт никогда не появится ("" — всё в порядке).
func fact_problem(fact: String) -> String:
	if fact == "":
		return "пустой факт."
	if fact == CampaignFacts.TARO_LEADS:
		return ""
	if fact.begins_with(CampaignFacts.WON) or fact.begins_with(CampaignFacts.DONE):
		var cid := StringName(fact.get_slice(":", 1))
		return "" if _cases.has(cid) else "факт '%s': нет дела с id '%s'." % [fact, cid]
	if fact.begins_with(CampaignFacts.THREAD):
		var tid := StringName(fact.trim_prefix(CampaignFacts.THREAD))
		return "" if _thread_cards.has(tid) or _campaign.find_thread(tid) != null else "факт '%s': нет такой нити." % fact
	if fact.begins_with(CampaignFacts.REVELATION):
		return "" if _campaign.find_revelation(StringName(fact.trim_prefix(CampaignFacts.REVELATION))) != null else "факт '%s': нет такого откровения." % fact
	if fact.begins_with(CampaignFacts.LETTER):
		return "" if _campaign.find_letter(StringName(fact.trim_prefix(CampaignFacts.LETTER))) != null else "факт '%s': нет такого письма." % fact
	return "" if _custom_facts.has(fact) else "факт '%s' не записывает ни одно дело (эффект «Записать факт кампании»)." % fact


## Сводка для редактора дел: нити Таро в деле и что о них знает кампания.
## Строки с «•» — предупреждения.
static func case_summary(c: CaseData, campaign: CampaignData) -> PackedStringArray:
	var out: PackedStringArray = []
	var cards := c.campaign_thread_cards()
	for card in cards:
		var t: ThreadData = campaign.find_thread(card.campaign_thread) if campaign != null else null
		if t != null:
			out.append("Нить «%s» → %s%s" % [card.title, t.title, (" (%s)" % t.arcana) if t.arcana != "" else ""])
		elif campaign != null:
			out.append("• Нить «%s» ('%s') не описана в кампании." % [card.title, card.campaign_thread])
		else:
			out.append("Нить «%s» ('%s')" % [card.title, card.campaign_thread])
	if campaign != null:
		for t in campaign.threads:
			if t != null and t.case_id == c.id and not cards.any(func(x): return x.campaign_thread == t.id):
				out.append("• Кампания ждёт в этом деле нить '%s' («%s»), но её нет ни на одной карте." % [t.id, t.title])
	if not c.taro_hints.is_empty():
		out.append("Подсказок Таро: %d." % c.taro_hints.size())
	return out
