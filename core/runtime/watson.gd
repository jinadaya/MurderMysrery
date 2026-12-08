class_name Watson
extends RefCounted
## «Спросить Ватсона»: подсказка о следующем шаге расследования.
##
## Ватсон смотрит на ТЕКУЩЕЕ состояние дела теми же глазами, что и робот-
## сыщик CaseSolver (проверка решаемости в редакторе): какие локации не
## посещены, какие рецепты можно собрать из карт на руках, какие вопросы
## не заданы, какие карты связываются на доске. Поэтому подсказка всегда
## указывает на шаг, который действительно можно сделать прямо сейчас.
##
## Ватсон ничего не меняет в деле — только читает состояние.
##
## Подсказка бывает двух уровней: text — куда смотреть («В раздевалке
## есть что изучить»), detailed — что сделать («Шкафчик: Обыскать +
## Фонарик»). CaseRuntime.ask_watson отдаёт detailed, если игрок спросил
## про тот же шаг второй раз подряд.
##
## Порядок шагов: новая локация → объект → вопрос на допросе → доска
## выводов → возражение картой → финал. Возражения — в конце, чтобы
## Противоречия оставались редкой находкой игрока, а не подсказкой.

class Advice:
	## Ключ шага: одинаковый ключ два раза подряд = подсказка подробнее.
	var key := ""
	var text := ""
	var detailed := ""

	func _init(k := "", t := "", d := "") -> void:
		key = k
		text = t
		detailed = d


static func advise(rt: CaseRuntime) -> Advice:
	var c := rt.case_data
	for step in [_new_location, _object, _question, _deduction, _challenge]:
		var a: Advice = step.call(rt, c)
		if a != null:
			return a
	return _finale(rt, c)


static func _new_location(rt: CaseRuntime, c: CaseData) -> Advice:
	for loc in c.locations:
		if loc != null and rt.is_location_available(loc.id) and not rt.state.visited_locations.has(String(loc.id)):
			return Advice.new("loc:%s" % loc.id,
				"Мы ещё не были в локации «%s». Загляните туда." % loc.title, "")
	return null


static func _object(rt: CaseRuntime, c: CaseData) -> Advice:
	# Сначала настоящие секреты, потом частичные рецепты (они тоже бывают
	# нужны: «почти верная» комбинация может что-то дать).
	var a := _object_pass(rt, c, false)
	return a if a != null else _object_pass(rt, c, true)


static func _object_pass(rt: CaseRuntime, c: CaseData, partial: bool) -> Advice:
	for loc in c.locations:
		if loc == null or not rt.is_location_available(loc.id):
			continue
		for insp in loc.inspectables:
			if insp == null or not rt.is_inspectable_available(insp) or rt.is_inspectable_locked(insp):
				continue
			var done: Array = rt.state.get_inspectable(insp.id).completed
			for r in insp.recipes:
				if r == null or r.partial != partial or r.counts_as_wrong_attempt or done.has(String(r.id)):
					continue
				if not ConditionData.all_met(r.requirements, rt):
					continue
				var combo := CaseSolver._find_combo(rt, insp, r)
				if combo.is_empty():
					continue
				var names: PackedStringArray = []
				for card in combo:
					if card != null:
						names.append("«%s»" % card.title)
				return Advice.new("insp:%s:%s" % [insp.id, r.id],
					"В локации «%s» стоит ещё раз изучить «%s»." % [loc.title, insp.title],
					"«%s»: попробуйте %s." % [insp.title, " + ".join(names)])
	return null


## Персонажи, до которых игрок может дойти (стоят в открытых локациях).
static func _reachable_suspects(rt: CaseRuntime, c: CaseData) -> Array:
	var out := []
	var seen := {}
	for loc in c.locations:
		if loc == null or not rt.is_location_available(loc.id):
			continue
		for s in loc.suspects:
			if s != null and not seen.has(s):
				seen[s] = true
				out.append([s, loc])
	return out


static func _question(rt: CaseRuntime, c: CaseData) -> Advice:
	for pair in _reachable_suspects(rt, c):
		var s: SuspectData = pair[0]
		var loc: LocationData = pair[1]
		var sess := InterrogationSession.new(rt, s)
		if sess.is_silent():
			continue
		var qs := sess.questions()
		if not qs.is_empty():
			return Advice.new("ask:%s:%s" % [s.id, qs[0].id],
				"Поговорите с персонажем %s (%s): есть о чём спросить." % [s.display_name, loc.title],
				"Спросите персонажа %s: «%s»" % [s.display_name, _plain(qs[0].question)] if qs[0].question != "" else "")
		for a in sess.answers():
			var fu := sess.follow_ups(a)
			if not fu.is_empty():
				return Advice.new("kw:%s:%s" % [s.id, fu[0].id],
					"%s сказал(а) кое-что, за что стоит зацепиться." % s.display_name,
					"Нажмите в ответе персонажа %s на слово «%s»." % [s.display_name, fu[0].keyword])
	return null


static func _deduction(rt: CaseRuntime, c: CaseData) -> Advice:
	var cards := rt.get_board_cards()
	for d in c.deductions:
		if d == null or rt.is_deduction_done(d) or not ConditionData.all_met(d.conditions, rt):
			continue
		for i in cards.size():
			for j in range(i + 1, cards.size()):
				if d.matches(cards[i], cards[j]):
					return Advice.new("ded:%s" % d.id,
						"Загляните на доску выводов: две ваши карты связаны.",
						"На доске свяжите «%s» и «%s»." % [cards[i].title, cards[j].title])
	return null


static func _challenge(rt: CaseRuntime, c: CaseData) -> Advice:
	for pair in _reachable_suspects(rt, c):
		var s: SuspectData = pair[0]
		var sess := InterrogationSession.new(rt, s)
		if sess.is_silent():
			continue
		for a in sess.answers():
			for card in sess.challenge_cards():
				if sess.was_tried(a, card):
					continue
				var useful := not sess.is_contradicted(a) and a.can_be_contradicted_by(card)
				if not useful:
					for child in sess.present_cards():
						if child.parent == a.id and child.is_opened_by_card(card) \
								and not sess.is_revealed(child) and sess.is_available(child):
							useful = true
				if useful:
					return Advice.new("ch:%s:%s" % [s.id, a.id],
						"Перечитайте, что говорил(а) %s, и сравните со своими картами." % s.display_name,
						"Покажите персонажу %s карту «%s» в ответ на «%s»." % [s.display_name, card.title, _plain(a.text).left(50)])
	return null


static func _finale(rt: CaseRuntime, c: CaseData) -> Advice:
	var res := {problems = PackedStringArray(), notes = PackedStringArray()}
	CaseSolver._check_finale(c, rt, res)
	if res.problems.is_empty():
		return Advice.new("finale",
			"Кажется, всё сходится. Пора закрыть дело: «⚖ Закрыть дело…» на карте.",
			"Подумайте, кому выгодно, где и когда это случилось и чем. Карты у вас есть.")
	return Advice.new("stuck",
		"Я тоже в тупике. Вспомните про закрытые объекты: новая карта может снова их открыть. И не забудьте про доску выводов.",
		"")


static func _plain(t: String) -> String:
	return t.replace("**", "")
