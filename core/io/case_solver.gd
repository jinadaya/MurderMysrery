class_name CaseSolver
extends RefCounted
## Проверка «дело решаемо»: робот-сыщик проходит дело на НАСТОЯЩЕМ движке
## игры (CaseRuntime, допросы), как очень дотошный игрок:
##
##   1. берёт колоду из deck_pool (сначала всю, потом ищет минимальную);
##   2. ходит по всем открытым локациям и пробует все рецепты, для которых у
##      него есть карты (только верные комбинации — ошибок не делает);
##   3. допрашивает всех: задаёт вопросы, жмёт жирные слова, оспаривает ложь
##      картами, которые её накрывают;
##   4. повторяет, пока появляется что-то новое;
##   5. проверяет финал: каждая ложь в версии убийцы (и её запасные версии)
##      ломается какой-то полученной картой, а на мотив, место, время и
##      орудие есть верные карты.
##
## Запускается для каждого режима (Нормальный, Шерлок): в Шерлоке другое
## число мест в колоде и зарядов у предметов.
##
##   var r := CaseSolver.solve(case_data, load("res://content/modes/sherlock.tres"))
##   print(r.report())

const LINK_NAMES := {
	GameTypes.ChainLink.MOTIVE: "мотив",
	GameTypes.ChainLink.PLACE: "место",
	GameTypes.ChainLink.TIME: "время",
	GameTypes.ChainLink.WEAPON: "орудие",
}

var mode_name := ""
var solvable := false
## Что мешает решить дело (пусто, если решаемо).
var problems: PackedStringArray = []
## Подсказки автору: недостижимые карты, ответы, одна-единственная улика...
var notes: PackedStringArray = []
## Колода, с которой дело решается (минимальная найденная).
var deck: Array[CardData] = []
## Полученные карты (id), открытые ответы ("suspect/answer").
var obtained := {}
var revealed := {}
var steps := 0


static func solve(c: CaseData, mode: ModeSettings) -> CaseSolver:
	var out := CaseSolver.new()
	out.mode_name = mode.display_name if mode.display_name != "" else String(mode.id)
	var pool: Array[CardData] = []
	for card in c.deck_pool:
		if card != null:
			pool.append(card)
	# Заметки (недостижимые карты, единственные улики) — по прогону со всей
	# колодой: так видно, что в деле в принципе нельзя получить.
	var full := _run(c, mode, pool)
	out._collect(full, c)
	if not full.ok:
		out.problems = full.problems
		return out
	# Ищем колоду поменьше: выкидываем карты, без которых дело всё ещё решается.
	var need: Array[CardData] = pool.duplicate()
	for card in pool:
		var trial: Array[CardData] = need.duplicate()
		trial.erase(card)
		if _run(c, mode, trial).ok:
			need = trial
	out.deck = need
	out.solvable = true
	if need.size() > mode.deck_slots:
		out.solvable = false
		out.problems.append("Нужно минимум %d карт в колоде (%s), а мест в ней %d." % [
			need.size(), ", ".join(need.map(func(x): return x.title)), mode.deck_slots])
	return out


func report() -> String:
	var lines: PackedStringArray = []
	if solvable:
		lines.append("✔ %s: дело решаемо. Нужная колода: %s." % [mode_name,
			", ".join(deck.map(func(x): return x.title)) if not deck.is_empty() else "ничего не нужно"])
	else:
		lines.append("✘ %s: дело НЕ решается." % mode_name)
	for p in problems:
		lines.append("   ✘ " + p)
	for n in notes:
		lines.append("   • " + n)
	return "\n".join(lines)


func _collect(r: Dictionary, c: CaseData) -> void:
	obtained = r.cards
	revealed = r.revealed
	steps = r.steps
	notes.append_array(r.notes)
	# Что в деле есть, но получить нельзя.
	var unreachable: PackedStringArray = []
	for card in c.all_cards():
		if card.type in [GameTypes.CardType.EVIDENCE, GameTypes.CardType.TESTIMONY, GameTypes.CardType.CONTRADICTION, GameTypes.CardType.DEDUCTION, GameTypes.CardType.TAROT, GameTypes.CardType.TIME] \
				and not obtained.has(String(card.id)):
			unreachable.append("%s (%s)" % [card.title, card.id])
	if not unreachable.is_empty():
		notes.append("Эти карты не удалось получить: " + ", ".join(unreachable))
	var hidden_answers: PackedStringArray = []
	for s in c.suspects:
		if s == null:
			continue
		for sc in s.hand:
			if sc != null and not revealed.has("%s/%s" % [s.id, sc.id]):
				hidden_answers.append("%s/%s" % [s.id, sc.id])
	if not hidden_answers.is_empty():
		notes.append("Эти ответы на допросах так и не прозвучали: " + ", ".join(hidden_answers))
	# Нити Таро: робот проходит дело с ПУСТОЙ кампанией, как новичок.
	var threads := c.campaign_thread_cards()
	if not threads.is_empty():
		var got := threads.filter(func(x): return obtained.has(String(x.id)))
		notes.append("Нити Таро: найдено %d из %d (дело проверено без кампании)." % [got.size(), threads.size()])


# ------------------------------------------------------------------ прогон

static func _run(c: CaseData, mode: ModeSettings, deck_cards: Array[CardData]) -> Dictionary:
	var bus: Node = load("res://core/autoload/event_bus.gd").new()
	var rt := CaseRuntime.new(c, mode, bus)
	rt.start_new(deck_cards)
	var steps := 0
	var progress := true
	var use_partial := false
	while progress and steps < 500:
		steps += 1
		var before := _fingerprint(rt)
		for loc in c.locations:
			if loc == null or not rt.is_location_available(loc.id):
				continue
			rt.visit_location(loc.id)
			for insp in loc.inspectables:
				if insp != null:
					_try_recipes(rt, insp, use_partial)
			for s in loc.suspects:
				if s != null:
					_interrogate(rt, s)
		_try_deductions(rt)
		progress = _fingerprint(rt) != before
		if not progress and not use_partial:
			use_partial = true # тупик — попробуем частичные рецепты
			progress = true
		elif progress:
			use_partial = false
	var res := {cards = {}, revealed = {}, steps = steps, notes = PackedStringArray(), problems = PackedStringArray()}
	for id in rt.state.hand:
		res.cards[String(id)] = true
	for s in c.suspects:
		if s == null:
			continue
		var st := rt.state.get_suspect(s.id)
		for a in st.revealed:
			res.revealed["%s/%s" % [s.id, a]] = true
	_check_finale(c, rt, res)
	res.ok = res.problems.is_empty()
	bus.free()
	return res


static func _fingerprint(rt: CaseRuntime) -> String:
	var parts: Array = [rt.state.hand.size(), rt.state.flags.size(), rt.state.unlocked_locations.size()]
	for s in rt.case_data.suspects:
		if s != null:
			var st := rt.state.get_suspect(s.id)
			parts.append(st.revealed.size())
			parts.append(st.contradicted.size())
	for loc in rt.case_data.locations:
		if loc == null:
			continue
		for i in loc.inspectables:
			if i != null:
				var s := rt.state.get_inspectable(i.id)
				parts.append(s.completed.size())
				parts.append(1 if s.unlocked else 0)
	return str(parts)


static func _try_recipes(rt: CaseRuntime, insp: InspectableData, use_partial: bool) -> void:
	if not rt.is_inspectable_available(insp) or rt.is_inspectable_locked(insp):
		return
	var done: Array = rt.state.get_inspectable(insp.id).completed
	for r in insp.recipes:
		if r == null or done.has(String(r.id)) or r.counts_as_wrong_attempt:
			continue
		if r.partial and not use_partial:
			continue
		if not ConditionData.all_met(r.requirements, rt):
			continue
		var combo := _find_combo(rt, insp, r)
		if combo.is_empty():
			continue
		rt.try_inspect(insp, combo)


## Подобрать карты под рецепт так, чтобы сработал именно он.
static func _find_combo(rt: CaseRuntime, insp: InspectableData, r: RecipeData) -> Array:
	var options: Array = []
	for i in insp.slots.size():
		var cond: SlotCondition = r.slots[i] if i < r.slots.size() else null
		var opts: Array = []
		if cond == null or cond.mode in [SlotCondition.Mode.EMPTY, SlotCondition.Mode.IGNORE]:
			opts.append(null)
		else:
			for card in rt.get_cards_for_slot(insp.slots[i]):
				if cond.matches(card) and rt.is_card_usable(card):
					opts.append(card)
		if opts.is_empty():
			return []
		options.append(opts)
	# Перебор комбинаций (их обычно единицы).
	var combos: Array = [[]]
	for opts in options:
		var next: Array = []
		for base in combos:
			for o in opts:
				if next.size() > 200:
					break
				next.append(base + [o])
		combos = next
	for combo in combos:
		var any := false
		for x in combo:
			if x != null:
				any = true
		if any and RecipeResolver.resolve(insp, combo, rt) == r \
				and not rt.state.get_inspectable(insp.id).tried.has(RecipeResolver.signature(combo)):
			return combo
	return []


## Доска выводов: связать все пары карт, которые дают ещё не сделанный вывод.
static func _try_deductions(rt: CaseRuntime) -> void:
	for d in rt.case_data.deductions:
		if d == null or rt.is_deduction_done(d) or not ConditionData.all_met(d.conditions, rt):
			continue
		var cards := rt.get_board_cards()
		var done := false
		for i in cards.size():
			for j in range(i + 1, cards.size()):
				if not done and d.matches(cards[i], cards[j]):
					rt.try_deduce(cards[i], cards[j])
					done = true


static func _interrogate(rt: CaseRuntime, s: SuspectData) -> void:
	var sess := rt.start_interrogation(s)
	sess.begin()
	# Повторяем, пока что-то меняется (ответы, противоречия).
	var guard := 0
	while guard < 50:
		guard += 1
		var before := "%d/%d" % [sess.st().revealed.size(), sess.st().contradicted.size()]
		for q in sess.questions():
			sess.ask(q)
		for a in sess.answers():
			for f in sess.follow_ups(a):
				sess.ask(f)
			if sess.is_silent():
				continue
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
					sess.challenge(a, card)
		if "%d/%d" % [sess.st().revealed.size(), sess.st().contradicted.size()] == before:
			break


static func _check_finale(c: CaseData, rt: CaseRuntime, res: Dictionary) -> void:
	var hand := rt.get_hand()
	var accused: SuspectData = c.culprit if c.culprit != null else c.judge
	var who := ("убийцы «%s»" % c.culprit.display_name) if c.culprit != null else "суда (дело без убийцы)"
	if accused != null:
		var contradictions := accused.contradiction_ids()
		var owned_contra: Array = []
		for id in contradictions:
			if rt.has_card(id):
				owned_contra.append(id)
		for st in accused.story:
			var cur: StoryStatementData = st
			while cur != null:
				if cur.is_lie and not cur.irrelevant:
					var breakers: Array = []
					for card in hand:
						if cur.is_broken_by(card, owned_contra):
							breakers.append(card.title)
					if breakers.is_empty():
						res.problems.append("Версия %s: звено %s «%s» нечем сломать." % [who, cur.time, _plain(cur.text)])
					elif breakers.size() == 1:
						res.notes.append("Звено %s «%s» ломается только одной картой (%s) — в Шерлоке это риск." % [cur.time, _plain(cur.text), breakers[0]])
				cur = cur.fallback
	for link in LINK_NAMES:
		var ans := c.answer_for(link)
		if ans == null:
			continue
		var ok: Array = []
		for card in hand:
			if ans.accepts(card, hand):
				ok.append(card.title)
		if ok.is_empty():
			res.problems.append("Нет ни одной полученной карты на «%s»." % LINK_NAMES[link])
		elif ok.size() == 1 and link != GameTypes.ChainLink.PLACE and link != GameTypes.ChainLink.TIME and not ans.has_fallback():
			# Место и время — один точный ответ; у орудия с запасными картами
			# одна карта — это и есть найденный предмет.
			res.notes.append("На «%s» есть только одна карта (%s)." % [LINK_NAMES[link], ok[0]])


static func _plain(t: String) -> String:
	return t.replace("**", "").left(60)
