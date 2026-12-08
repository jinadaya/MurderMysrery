class_name CaseValidator
extends RefCounted
## Проверка дела на ошибки автора: опечатки в id, рецепты, которые нельзя
## собрать, звенья финала без двух путей, объекты без 3D-узла и т.п.
##
## Запуск:
##   • в редакторе: откройте tools/validate_case.gd и нажмите File > Run;
##   • в тестах: tests/test_demo_case.gd проверяет демо-дело.

var errors: PackedStringArray = []
var warnings: PackedStringArray = []

var _case: CaseData
var _inspectable_ids := {}
var _location_ids := {}
var _suspect_ids := {}
var _suspect_card_ids := {} # suspect_id -> {card_id: SuspectCardData}
var _added_suspect_cards := {} # "suspect:card" -> true


static func validate(c: CaseData) -> CaseValidator:
	var v := CaseValidator.new()
	v._run(c)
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
		lines.append("Дело «%s»: ошибок не найдено." % _case.title)
	return "\n".join(lines)


func _err(msg: String) -> void:
	errors.append(msg)


func _warn(msg: String) -> void:
	warnings.append(msg)


func _run(c: CaseData) -> void:
	_case = c
	if c.id == &"":
		_err("У дела не задан id.")
	c.rebuild_card_index()
	_check_card_ids()
	_index_world()
	_check_locations()
	_check_suspects()
	_walk_effects_and_conditions(c, {})
	_check_hidden_cards_are_added()
	_check_solution()
	_check_triggers()
	_check_deductions()
	_check_questions()
	_check_taro()
	if c.action_cards.is_empty():
		_warn("Пул действий (action_cards) пуст — мини-игра со слотами будет без действий.")


func _check_card_ids() -> void:
	var seen := {}
	var queue: Array = [_case]
	var visited := {}
	while not queue.is_empty():
		var r: Resource = queue.pop_back()
		if r == null or visited.has(r):
			continue
		visited[r] = true
		if r is CardData:
			if r.id == &"":
				_err("Карта без id: «%s»." % r.title)
			elif seen.has(r.id) and seen[r.id] != r:
				_err("Две разные карты с id '%s' (%s и %s)." % [r.id, seen[r.id].resource_path, r.resource_path])
			seen[r.id] = r
			continue
		if r is PackedScene or r is Texture or r is Script:
			continue
		for v in _sub_resources(r):
			queue.append(v)
	for a in _case.action_cards:
		if a != null and a.type != GameTypes.CardType.ACTION:
			_err("В action_cards лежит не действие: %s." % a.id)
	for d in _case.deck_pool:
		if d != null and not d.is_deck_card():
			_warn("В deck_pool лежит не предмет/знание: %s." % d.id)


func _index_world() -> void:
	for l in _case.locations:
		if l == null:
			_err("Пустой элемент в списке локаций.")
			continue
		if _location_ids.has(l.id):
			_err("Повторяется id локации '%s'." % l.id)
		_location_ids[l.id] = l
		for i in l.inspectables:
			if i == null:
				continue
			if _inspectable_ids.has(i.id):
				_err("Повторяется id объекта '%s'." % i.id)
			_inspectable_ids[i.id] = i
	for s in _case.suspects:
		if s == null:
			continue
		_suspect_ids[s.id] = s
		var cards := {}
		for sc in s.hand:
			if sc != null:
				if cards.has(sc.id):
					_err("У подозреваемого %s повторяется id карты '%s'." % [s.id, sc.id])
				cards[sc.id] = sc
		_suspect_card_ids[s.id] = cards


func _check_locations() -> void:
	for l in _case.locations:
		if l == null:
			continue
		if l.diorama_scene == null:
			_warn("У локации '%s' нет сцены диорамы." % l.id)
		else:
			_check_diorama(l)
		for i in l.inspectables:
			if i == null:
				_err("Пустой объект в локации '%s'." % l.id)
				continue
			_check_inspectable(i)


func _check_diorama(l: LocationData) -> void:
	var inst := l.diorama_scene.instantiate()
	if not inst is DioramaRoom:
		_err("Корень диорамы '%s' не DioramaRoom." % l.id)
		inst.free()
		return
	var room := inst as DioramaRoom
	var chars := {}
	for ch in room.get_characters():
		if ch.suspect == null:
			_warn("В диораме '%s' персонаж %s без suspect." % [l.id, ch.name])
		else:
			chars[ch.suspect.id] = true
	for s in l.suspects:
		if s != null and not chars.has(s.id):
			_warn("Подозреваемый '%s' указан в локации '%s', но в диораме нет Character3D для него — с ним нельзя будет поговорить." % [s.id, l.id])
	var present := {}
	for node in room.get_interactables():
		if node.inspectable == null:
			_warn("В диораме '%s' узел %s без inspectable." % [l.id, node.name])
			continue
		present[node.inspectable.id] = true
		if not _inspectable_ids.has(node.inspectable.id):
			_warn("В диораме '%s' объект '%s', которого нет в списке inspectables локации." % [l.id, node.inspectable.id])
	for i in l.inspectables:
		if i != null and not present.has(i.id):
			_warn("Объект '%s' есть в локации '%s', но в диораме нет Interactable3D для него." % [i.id, l.id])
	room.free()


func _check_inspectable(i: InspectableData) -> void:
	if i.slots.is_empty():
		_err("У объекта '%s' нет слотов." % i.id)
	var recipe_ids := {}
	for r in i.recipes:
		if r == null:
			continue
		if recipe_ids.has(r.id):
			_err("У объекта '%s' повторяется id рецепта '%s'." % [i.id, r.id])
		recipe_ids[r.id] = true
		if r.slots.size() > i.slots.size():
			_err("Рецепт '%s/%s' описывает %d слотов, а у объекта их %d." % [i.id, r.id, r.slots.size(), i.slots.size()])
		for idx in r.slots.size():
			var cond := r.slots[idx]
			if cond == null or idx >= i.slots.size():
				continue
			var kind := i.slots[idx].kind
			if cond.mode == SlotCondition.Mode.SPECIFIC_CARD:
				if cond.card == null:
					_err("Рецепт '%s/%s', слот %d: не выбрана карта." % [i.id, r.id, idx + 1])
				elif not GameTypes.slot_accepts(kind, cond.card.type):
					_err("Рецепт '%s/%s', слот %d: карта %s (%s) не лезет в слот «%s»." % [
						i.id, r.id, idx + 1, cond.card.id, GameTypes.card_type_name(cond.card.type), GameTypes.slot_kind_name(kind)])
			elif cond.mode == SlotCondition.Mode.HAS_TAG and cond.tag == &"":
				_err("Рецепт '%s/%s', слот %d: не задан тег." % [i.id, r.id, idx + 1])
		if r.effects.is_empty():
			_warn("Рецепт '%s/%s' ничего не делает (нет эффектов)." % [i.id, r.id])


func _check_suspects() -> void:
	var placed := {}
	for l in _case.locations:
		if l != null:
			for s in l.suspects:
				if s != null:
					placed[s.id] = true
	for s in _case.suspects:
		if s == null:
			continue
		if not placed.has(s.id):
			_warn("Подозреваемый '%s' не стоит ни в одной локации (LocationData.suspects) — поговорить с ним нельзя." % s.id)
		if s.person_card == null:
			_warn("У подозреваемого '%s' нет карты Персоны." % s.id)
		elif s.person_card.type != GameTypes.CardType.PERSON:
			_err("person_card подозреваемого '%s' не типа Персона." % s.id)
		for sc in s.hand:
			if sc == null:
				continue
			if sc.text == "":
				_warn("Ответ '%s/%s' без текста." % [s.id, sc.id])
			if sc.is_lie() and sc.contradiction_card == null:
				_warn("Ложь '%s/%s' не даёт карты Противоречия." % [s.id, sc.id])
			if sc.is_lie() and sc.contradicted_by.is_empty() and sc.contradicted_by_tags.is_empty():
				_warn("Ложь '%s/%s' ничем нельзя оспорить." % [s.id, sc.id])
		_check_story(s, s == _case.culprit, "Версия '%s'" % s.id)
		_check_follow_ups(s)
	var judge := _case.judge
	if judge == null or judge.story.is_empty():
		_warn("У судьи нет версии (CaseData.judge.story) — суд будет спорить заглушкой.")
	else:
		_check_story(judge, true, "Версия суда")


## Версия в финале: у убийцы (и у суда, когда убийцы нет) должна быть
## ложь, и каждую ложь должно быть чем сломать.
func _check_story(s: SuspectData, must_have_lie: bool, what: String) -> void:
	var ids := {}
	var lies := 0
	for st in s.story:
		if st == null:
			_err("%s: пустое звено." % what)
			continue
		if ids.has(st.id):
			_err("%s: повторяется id звена '%s'." % [what, st.id])
		ids[st.id] = true
		_check_statement(s, st, what)
		if st.is_lie and not st.irrelevant:
			lies += 1
	if must_have_lie and s.story.is_empty():
		_warn("%s пуста — фаза спора с его версией будет пропущена." % what)
	elif must_have_lie and lies == 0:
		_warn("%s: нет ни одной лжи — ломать нечего." % what)


func _check_statement(s: SuspectData, st: StoryStatementData, what: String) -> void:
	var depth := 0
	while st != null and depth < 10:
		if st.is_lie and not st.irrelevant:
			var contra := st.broken_by_his_contradictions and not s.contradiction_ids().is_empty()
			if st.broken_by.is_empty() and st.broken_by_tags.is_empty() and not contra:
				_err("%s: ложь '%s' нечем сломать." % [what, st.id])
		elif st.fallback != null:
			_warn("%s: у правдивого звена '%s' есть fallback — он не сработает." % [what, st.id])
		st = st.fallback
		depth += 1


## Уточнения допроса: родитель существует, у уточнения есть способ открыться.
func _check_follow_ups(s: SuspectData) -> void:
	for sc in s.hand:
		if sc == null or not sc.is_follow_up():
			continue
		var p := s.find_card(sc.parent)
		if p == null:
			_err("Уточнение '%s/%s': нет ответа-родителя '%s'." % [s.id, sc.id, sc.parent])
			continue
		if sc.keyword == "" and sc.opened_by_cards.is_empty() and not sc.opened_by_contradiction:
			_warn("Уточнение '%s/%s' нечем открыть: нет ни keyword, ни opened_by_cards, ни opened_by_contradiction." % [s.id, sc.id])
		if sc.opened_by_contradiction and not p.is_lie():
			_warn("Уточнение '%s/%s' открывается Противоречием, но родитель '%s' — не ложь." % [s.id, sc.id, p.id])


## Обходим все ресурсы дела и проверяем ссылки по id в эффектах и условиях.
func _walk_effects_and_conditions(r: Resource, visited: Dictionary) -> void:
	if r == null or visited.has(r):
		return
	visited[r] = true
	if r is UnlockInspectableEffect and not _inspectable_ids.has(r.inspectable_id):
		_err("UnlockInspectableEffect: нет объекта с id '%s'." % r.inspectable_id)
	elif r is UnlockLocationEffect and not _location_ids.has(r.location_id):
		_err("UnlockLocationEffect: нет локации с id '%s'." % r.location_id)
	elif r is AddSuspectCardEffect:
		if not _suspect_card_ids.has(r.suspect_id):
			_err("AddSuspectCardEffect: нет подозреваемого '%s'." % r.suspect_id)
		elif not _suspect_card_ids[r.suspect_id].has(r.suspect_card_id):
			_err("AddSuspectCardEffect: у '%s' нет карты '%s'." % [r.suspect_id, r.suspect_card_id])
		_added_suspect_cards["%s:%s" % [r.suspect_id, r.suspect_card_id]] = true
	elif r is LocationVisitedCondition and not _location_ids.has(r.location_id):
		_err("LocationVisitedCondition: нет локации '%s'." % r.location_id)
	elif r is AnswerRevealedCondition:
		if not _suspect_card_ids.has(r.suspect_id):
			_err("AnswerRevealedCondition: нет персонажа '%s'." % r.suspect_id)
		elif not _suspect_card_ids[r.suspect_id].has(r.answer_id):
			_err("AnswerRevealedCondition: у '%s' нет ответа '%s'." % [r.suspect_id, r.answer_id])
	elif r is CampaignFactCondition and r.fact == &"":
		_err("Условие «Факт кампании» без факта.")
	elif r is SetCampaignFactEffect and r.fact == &"":
		_err("Эффект «Записать факт кампании» без факта.")
	elif r is RecipeDoneCondition:
		if not _inspectable_ids.has(r.inspectable_id):
			_err("RecipeDoneCondition: нет объекта '%s'." % r.inspectable_id)
		elif _inspectable_ids[r.inspectable_id].find_recipe(r.recipe_id) == null:
			_err("RecipeDoneCondition: у '%s' нет рецепта '%s'." % [r.inspectable_id, r.recipe_id])
	if r is PackedScene or r is Texture or r is Script:
		return
	for v in _sub_resources(r):
		_walk_effects_and_conditions(v, visited)


func _check_hidden_cards_are_added() -> void:
	for s in _case.suspects:
		if s == null:
			continue
		for sc in s.hand:
			if sc != null and sc.starts_hidden and not _added_suspect_cards.has("%s:%s" % [s.id, sc.id]):
				_warn("Скрытая карта '%s/%s' нигде не добавляется (AddSuspectCardEffect)." % [s.id, sc.id])


func _check_solution() -> void:
	if _case.culprit == null:
		_warn("Убийца не указан: верный финал — закрыть дело без обвиняемого (суд).")
	elif not _suspect_ids.has(_case.culprit.id):
		_err("Убийца '%s' не входит в список подозреваемых." % _case.culprit.id)
	if _case.culprit == null:
		return
	for link in DuelRules.VERSION_LINKS:
		var ans := _case.answer_for(link)
		var name := GameTypes.chain_link_name(link)
		if ans == null:
			_warn("В решении нет пункта «%s»." % name)
			continue
		var ways := ans.accepted_cards.size() + ans.accepted_tags.size() + ans.fallback_cards.size() + ans.fallback_tags.size()
		# Место и время — один точный ответ, правило двух путей к ним не применяется.
		if ways < 2 and link != GameTypes.ChainLink.PLACE and link != GameTypes.ChainLink.TIME:
			_warn("Пункт «%s» доказывается меньше чем двумя путями (правило двух путей)." % name)
		for c in ans.accepted_cards + ans.fallback_cards:
			if c != null and not DuelRules.can_place_in_link(link, c):
				var why := " Во «Время» кладутся только карты времени («18:00»)." if link == GameTypes.ChainLink.TIME else ""
				_err("Карту %s нельзя положить в пункт «%s» (не тот тип карты).%s" % [c.id, name, why])
		if ans.has_fallback() and ans.accepted_cards.is_empty() and ans.accepted_tags.is_empty():
			_warn("Пункт «%s»: есть только запасные карты, а главной (самого предмета) нет." % name)


static func _sub_resources(r: Resource) -> Array:
	var out := []
	for p in r.get_property_list():
		if not (p.usage & PROPERTY_USAGE_STORAGE):
			continue
		var v = r.get(p.name)
		if v is Resource:
			out.append(v)
		elif v is Array:
			for item in v:
				if item is Resource:
					out.append(item)
	return out


## Триггеры дела: id нужен, чтобы помнить «уже сработал»; subject должен
## ссылаться на то, что есть в деле.
func _check_triggers() -> void:
	var seen := {}
	for t in _case.triggers:
		if t == null:
			_err("Пустой элемент в списке триггеров.")
			continue
		var name := "Триггер '%s'" % t.id
		if t.id == &"":
			_err("Триггер без id (событие «%s»)." % TriggerData.event_name(t.event))
		elif seen.has(t.id):
			_err("Два триггера с id '%s'." % t.id)
		seen[t.id] = true
		if t.effects.is_empty():
			_warn("%s ничего не делает: список эффектов пуст." % name)
		if t.event == TriggerData.Event.ANY_CHANGE and t.conditions.is_empty():
			_warn("%s: событие «Любое изменение» без условий сработает сразу в начале дела." % name)
		if t.subject == &"":
			continue
		match t.event:
			TriggerData.Event.CARD_GAINED:
				if _case.get_card(t.subject) == null:
					_err("%s: нет карты с id '%s'." % [name, t.subject])
			TriggerData.Event.LOCATION_VISITED, TriggerData.Event.LOCATION_UNLOCKED:
				if not _location_ids.has(t.subject):
					_err("%s: нет локации с id '%s'." % [name, t.subject])
			TriggerData.Event.SUSPECT_MET, TriggerData.Event.CONTRADICTION, TriggerData.Event.SUSPECT_SILENCED:
				if not _suspect_ids.has(t.subject):
					_err("%s: нет персонажа с id '%s'." % [name, t.subject])
			TriggerData.Event.RECIPE_DONE:
				var found := false
				for i in _inspectable_ids.values():
					if i.find_recipe(t.subject) != null:
						found = true
				if not found:
					_err("%s: нет рецепта с id '%s'." % [name, t.subject])


## Доска выводов: у вывода есть id, обе карты пары и карта-результат.
func _check_deductions() -> void:
	var seen := {}
	for d in _case.deductions:
		if d == null:
			_err("Пустой элемент в списке выводов.")
			continue
		var name := "Вывод '%s'" % d.id
		if d.id == &"":
			_err("Вывод без id (%s)." % d.describe())
		elif seen.has(d.id):
			_err("Два вывода с id '%s'." % d.id)
		seen[d.id] = true
		for part in [d.first, d.second]:
			if part == null:
				_err("%s: не задана одна из карт пары." % name)
			elif part.mode in [SlotCondition.Mode.EMPTY, SlotCondition.Mode.IGNORE, SlotCondition.Mode.ANY_CARD]:
				_err("%s: карта пары должна быть конкретной картой, картой с меткой или типа." % name)
			elif part.mode == SlotCondition.Mode.SPECIFIC_CARD and part.card == null:
				_err("%s: не выбрана карта пары." % name)
		if d.result_card == null and d.effects.is_empty():
			_warn("%s ничего не даёт: нет карты-вывода и эффектов." % name)
		elif d.result_card != null and d.result_card.type != GameTypes.CardType.DEDUCTION:
			_warn("%s: карта-вывод «%s» не типа «Вывод» — так тоже можно, но игроку будет непривычно." % [name, d.result_card.title])


## Таро: подсказки с id и текстом; арканы помечены нитью; нить не нужна
## для финала (дело должно решаться и без сквозного сюжета).
func _check_taro() -> void:
	var seen := {}
	for h in _case.taro_hints:
		if h == null:
			_err("Пустой элемент в подсказках Таро.")
			continue
		if h.id == &"":
			_err("Подсказка Таро без id: «%s»." % h.text.left(40))
		elif seen.has(h.id):
			_err("Две подсказки Таро с id '%s'." % h.id)
		seen[h.id] = true
		if h.text == "":
			_err("Подсказка Таро '%s' без текста." % h.id)
	var threads := {}
	for c in _case.all_cards():
		if c.type == GameTypes.CardType.TAROT and not c.is_campaign_thread():
			_warn("Аркан «%s» не помечен нитью кампании — кампания его не заметит." % c.title)
		if not c.is_campaign_thread():
			continue
		if threads.has(c.campaign_thread):
			_warn("Нить кампании '%s' стоит на двух картах: «%s» и «%s»." % [c.campaign_thread, threads[c.campaign_thread], c.title])
		threads[c.campaign_thread] = c.title
		if _case.starting_cards.has(c) or _case.deck_pool.has(c):
			_warn("Нить кампании «%s» выдаётся без поиска (на старте или в колоде)." % c.title)
		for a in _case.solution:
			if a != null and a.accepted_cards.has(c):
				_warn("Нить кампании «%s» стоит в решении финала. Дело должно решаться и без неё — проверьте, что на это звено есть другие карты." % c.title)


## Блокнот: id нужен для сохранения; вопрос без условий решения висит вечно.
func _check_questions() -> void:
	var seen := {}
	for q in _case.questions:
		if q == null:
			_err("Пустой элемент в блокноте.")
			continue
		if q.id == &"":
			_err("Вопрос блокнота без id: «%s»." % q.text.left(40))
		elif seen.has(q.id):
			_err("Два вопроса блокнота с id '%s'." % q.id)
		seen[q.id] = true
		if q.text == "":
			_err("Вопрос блокнота '%s' без текста." % q.id)
		if q.answered_when.is_empty():
			_warn("Вопрос блокнота '%s' никогда не закроется: «Решён, когда» пусто." % q.id)
