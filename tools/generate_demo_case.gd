extends "res://tools/case_builder.gd"
## Генератор обучающего дела «Обучение. Нож в золе» (заглушки).
##
## ВНИМАНИЕ: запуск ПЕРЕЗАПИСЫВАЕТ файлы в res://content/cases/fireplace/.
## Дела можно собирать и в редакторе (см. docs) — скрипт оставлен как
## пример того, как ресурсы связаны между собой, и чтобы демо можно было
## пересобрать после изменения классов.
##
## Запуск:  godot --headless -s res://tools/generate_demo_case.gd


func _initialize() -> void:
	case_root = "res://content/cases/fireplace/"
	make_dirs()
	_make_cards()
	var insp := _make_inspectables()
	var sus := _make_suspects()
	var scenes := _make_dioramas(insp, sus)
	var locs := _make_locations(insp, scenes, sus)
	_make_case(locs, sus)
	print("Обучающее дело сгенерировано в ", case_root)
	quit()


# ------------------------------------------------------------------ cards

func _make_cards() -> void:
	# Действия (отдельный пул мини-игры со слотами)
	card("act_search", "Обыскать", CT.ACTION, "Заглянуть внутрь: ящики, карманы, сумки, тайники.", ["обыск"])
	card("act_examine", "Изучить следы", CT.ACTION, "Рассмотреть поверхность: пятна, следы, раны, отпечатки.", ["осмотр"])
	card("act_force", "Вскрыть", CT.ACTION, "Открыть то, что заперто.", ["вскрыть"])
	card("act_sniff", "Понюхать", CT.ACTION, "Запахи многое выдают.", ["запах"])
	# Предметы
	card("item_lamp", "Фонарик", CT.ITEM, "Светит туда, где темно. В доме нет электричества.", ["свет"], 3)
	card("item_shovel", "Лопатка", CT.ITEM, "Садовая лопатка. Копать, ворошить.", ["копать"], 2)
	card("item_magnifier", "Лупа", CT.ITEM, "Мелкие детали становятся крупными.", ["увеличение"], 3)
	card("item_lockpick", "Отмычка", CT.ITEM, "Один хороший замок — одна отмычка.", ["замок"], 1)
	# Знания
	card("know_medicine", "Медицина", CT.KNOWLEDGE, "Раны, яды, время смерти.", ["медицина", "кровь"])
	card("know_chemistry", "Химия", CT.KNOWLEDGE, "Вещества и их следы.", ["химия", "яд"])
	card("know_gossip", "Местные сплетни", CT.KNOWLEDGE, "Кто кому должен и кто с кем в ссоре.", ["сплетни", "долги"])
	# Улики. **Жирные слова** в описаниях — подсказки игроку.
	card("ev_footprint", "След 42 размера у камина", CT.EVIDENCE, "Чёрный от сажи след ботинка **42 размера** прямо у камина.", ["след", "обувь"])
	card("ev_ash_knife", "Нож из золы", CT.EVIDENCE, "**Кухонный нож**, спрятанный в золе камина.", ["нож", "кухня", "кровь"])
	card("ev_wound", "Колотая рана", CT.EVIDENCE, "Узкий клинок, удар снизу. Хозяин не упал — его **ударили**.", ["нож", "кровь"])
	card("ev_debt_letter", "Письмо о долгах", CT.EVIDENCE, "Хозяин требует вернуть **долг** до пятницы. Подпись неразборчива.", ["долги", "деньги"])
	card("ev_receipt", "Расписка повара", CT.EVIDENCE, "**Повар** обязуется вернуть хозяину **300 фунтов**.", ["долги", "повар"])
	card("ev_garden_soil", "Земля из сада на ботинках", CT.EVIDENCE, "Ботинки **повара** в свежей **садовой** земле. 42 размер.", ["сад", "обувь", "повар"])
	card("ev_empty_slot", "Пустое место в подставке", CT.EVIDENCE, "Одного **ножа** в подставке на кухне не хватает.", ["нож", "кухня"])
	# Показания
	card("t_cook_kitchen", "«В восемь я мыл посуду на кухне»", CT.TESTIMONY, "Слова повара о том, где он был в **восемь**.", ["кухня", "вечер"])
	card("t_knife_missing", "«Нож пропал с кухни вечером»", CT.TESTIMONY, "Повар признаёт, что **нож** пропал.", ["нож", "кухня"])
	card("t_cook_debt", "«Я должен хозяину»", CT.TESTIMONY, "Повар признаёт **долг**.", ["долги", "повар"])
	card("t_cook_dinner", "«В половине восьмого подал ужин»", CT.TESTIMONY, "Повар: в **19:30** хозяин был жив.", ["вечер", "ужин"])
	card("t_gardener_saw", "«Видел повара у сарая около восьми»", CT.TESTIMONY, "Садовник видел **повара** в саду в **20:00**.", ["сад", "повар", "вечер"])
	card("t_gardener_alibi", "«Я был в оранжерее с горничной»", CT.TESTIMONY, "Алиби садовника.", ["оранжерея", "вечер"])
	# Противоречие
	card("c_cook_lied", "Повар солгал про кухню", CT.CONTRADICTION, "В **восемь** он был не на кухне, а в **саду**.", ["ложь", "повар"])
	# Персоны и места
	# Время: карты приходят вместе с уликами и показаниями, где названо время.
	time_card("19:30", "Повар подал ужин. Хозяин был жив.")
	time_card("20:00", "Повара видели у сарая, хотя он говорил, что мыл посуду.")
	time_card("21:00", "Около девяти хозяина нашли мёртвым.")
	reveals("t_cook_dinner", ["time_1930"])
	reveals("t_cook_kitchen", ["time_2000"])
	reveals("t_gardener_saw", ["time_2000"])
	reveals("c_cook_lied", ["time_2000"])
	reveals("ev_wound", ["time_2100"])
	card("p_cook", "Повар", CT.PERSON, "Мистер Гровс, повар.", ["повар"])
	card("p_gardener", "Садовник", CT.PERSON, "Старый Том, садовник.", ["садовник", "сад"])
	card("pl_living_room", "Гостиная у камина", CT.PLACE, "Здесь нашли тело.", ["гостиная", "камин"])
	card("pl_shed", "Сарай", CT.PLACE, "Инструменты и старые ботинки.", ["сарай", "сад"])
	card("pl_kitchen", "Кухня", CT.PLACE, "Царство повара.", ["кухня"])
	# Нити Таро (сквозной сюжет, docs/campaign.md). Для раскрытия дела не
	# нужны: их можно пропустить, и дело всё равно решается.
	thread_card("tarot_tower", "Карта Таро в золе", CT.TAROT,
		"Обгоревшая карта Таро: **Башня**, в которую бьёт молния. На обороте выведено: «Ход за вами, детектив». Кто-то оставил её здесь нарочно.",
		["таро"], &"tower")
	thread_card("ev_taro_bookmark", "Закладка с буквой «Т.»", CT.EVIDENCE,
		"В книге о займах — закладка-список должников хозяина. Против фамилии **повара** приписано чужой рукой: «созрел. — Т.»",
		["таро", "долги"], &"ledger")


## Карта — нить кампании (CardData.campaign_thread).
func thread_card(id: String, title: String, type: CT, desc: String, tags: Array, thread: StringName) -> CardData:
	var c := CardData.new()
	c.id = StringName(id)
	c.title = title
	c.type = type
	c.description = desc
	for t in tags:
		c.tags.append(StringName(t))
	c.campaign_thread = thread
	cards[id] = _save(c, case_root + "cards/%s.tres" % id)
	return cards[id]


func taro_hint(id: String, arcana: String, text: String, needs_card := "") -> TaroHintData:
	var h := TaroHintData.new()
	h.id = StringName(id)
	h.arcana = arcana
	h.text = text
	if needs_card != "":
		h.conditions.append(has_card(needs_card))
	return h


# ------------------------------------------------------------ inspectables

func _make_inspectables() -> Dictionary:
	var d := {}
	d.fireplace = inspectable("fireplace", "Камин",
		"Зола ещё тёплая, в ней что-то тяжёлое. Внутри темно — без света не разглядеть.",
		"Камин. Тёплый.",
		[SK.ACTION, SK.TOOL],
		[
			recipe("search_lamp", ["act_search", "item_lamp"],
				[give("ev_footprint"), say("Внутри кто-то копался: кругом чёрные отпечатки, а в саже чёткий след ботинка **42 размера**.")]),
			recipe("search_empty", ["act_search", M.EMPTY],
				[say("Кругом чёрные отпечатки, но в темноте толком ничего не видно.")], true),
			recipe("search_shovel", ["act_search", "item_shovel"],
				[give("ev_ash_knife"), add_question("cook", "q_knife"),
				say("Вы ворошите золу — и лопатка цепляет **кухонный нож**! О нём стоит спросить повара.")]),
			# Нить Таро: необязательная находка для внимательных.
			recipe("examine_magnifier", ["act_examine", "item_magnifier"],
				[give("tarot_tower"), say("С лупой в золе видно край картона: обгоревшая **карта Таро**. Её оставили здесь нарочно.")]),
		],
		"Ничего нового. Может, золу стоит разворошить чем-то?")
	d.body = inspectable("body", "Тело хозяина",
		"Хозяин лежит у камина. На жилете кровь. Карман оттопырен.",
		"Тело.",
		[SK.ACTION, SK.KNOWLEDGE],
		[
			recipe("examine_medicine", ["act_examine", "know_medicine"],
				[give("ev_wound"), say("Колотая рана: узкий клинок, удар снизу. Кухонный нож подошёл бы.")]),
			recipe("search_pocket", ["act_search", M.IGNORE],
				[give("ev_debt_letter"), say("В кармане — письмо: хозяин требует вернуть долг до пятницы.")]),
			recipe("examine_empty", ["act_examine", M.EMPTY],
				[say("Крови немного. Чтобы понять рану, нужны медицинские знания.")], true),
			recipe("sniff_chem", ["act_sniff", "know_chemistry"],
				[say("Ни миндаля, ни горечи. Это не яд.")], true),
		])
	d.bookshelf = inspectable("bookshelf", "Книжный шкаф",
		"Книги о долговых делах стоят не по пыли — их недавно трогали. Об этом шептались в деревне.",
		"Шкаф с книгами.",
		[SK.ACTION, SK.ANY],
		[
			recipe("examine_gossip", ["act_examine", "know_gossip"],
				[say("Вы вспоминаете сплетни о долгах хозяина и находите за книгами тайник!"),
				_unlock("secret_safe"), _flag("found_safe")]),
			recipe("search_empty", ["act_search", M.EMPTY],
				[say("Пыльно. Книги о долгах и займах стоят криво.")], true),
			# Карта Таро как ключ: на обороте Башни — номер полки.
			recipe("examine_tarot", ["act_examine", "tarot_tower"],
				[give("ev_taro_bookmark"), say("На обороте Башни — карандашом «III-7». Третья полка, седьмая книга: внутри **закладка** со списком должников.")]),
		])
	d.secret_safe = inspectable("secret_safe", "Тайник",
		"Маленький сейф за книгами. Замок простой, но крепкий.",
		"Сейф.",
		[SK.ACTION, SK.TOOL],
		[
			recipe("force_lockpick", ["act_force", "item_lockpick"],
				[give("ev_receipt"), say("Щелчок. Внутри — расписка повара на 300 фунтов.")]),
		], "Замок не поддаётся.", true)
	d.window = inspectable("window", "Окно",
		"На раме царапины. Окно выходит в сад.",
		"Окно.",
		[SK.ACTION, SK.TOOL],
		[
			recipe("examine_magnifier", ["act_examine", "item_magnifier"],
				[say("Царапины старые, их закрасили. Через окно никто не лез — ложный след.")], true),
		])
	d.toolbox = inspectable("toolbox", "Ящик с инструментами",
		"Старый ящик садовника. Крышка приоткрыта.",
		"Ящик.",
		[SK.ACTION],
		[recipe("search", ["act_search"], [give("item_shovel"), say("Среди инструментов — садовая лопатка. Пригодится.")])])
	d.boots = inspectable("boots", "Ботинки у стены",
		"Пара ботинок 42 размера. Подошвы в чём-то тёмном.",
		"Ботинки.",
		[SK.ACTION, SK.TOOL],
		[
			recipe("examine_magnifier", ["act_examine", "item_magnifier"],
				[give("ev_garden_soil"), say("Свежая **садовая земля**. Внутри метка: «Гровс» — это ботинки **повара**.")]),
			recipe("examine_empty", ["act_examine", M.EMPTY],
				[say("Подошвы грязные. Чтобы понять, чем, нужно рассмотреть поближе.")], true),
		])
	d.knife_block = inspectable("knife_block", "Подставка для ножей",
		"Деревянная подставка на столешнице.",
		"Подставка.",
		[SK.ACTION],
		[recipe("examine", ["act_examine"], [give("ev_empty_slot"), say("Одного ножа не хватает — самого узкого.")])])
	return d


func _make_dioramas(insp: Dictionary, sus: Dictionary) -> Dictionary:
	var out := {}
	# --- Гостиная 6x6 ---
	var r := _room("LivingRoom", Vector3(6, 3, 6), Color(0.42, 0.28, 0.2), Color(0.55, 0.5, 0.62))
	var w: Dictionary = r.walls
	# Северная стена: камин и картина (прикреплены к стене — исчезают вместе с ней).
	_interactable(w.north, "Fireplace", insp.fireplace, Vector3(1.8, 1.4, 0.7), Vector3(0, 0, -0.45), Color(0.35, 0.33, 0.33))
	_box(w.north, "Painting", Vector3(1.2, 0.8, 0.05), Vector3(-1.8, 1.9, -0.13), Color(0.7, 0.55, 0.2))
	# Восточная стена: книжный шкаф и тайник (скрыт до рецепта).
	_interactable(w.east, "Bookshelf", insp.bookshelf, Vector3(1.6, 2.2, 0.5), Vector3(-0.8, 0, -0.35), Color(0.36, 0.22, 0.12))
	_interactable(w.east, "SecretSafe", insp.secret_safe, Vector3(0.5, 0.5, 0.3), Vector3(1.4, 1.0, -0.25), Color(0.25, 0.27, 0.3))
	# Южная стена: окно. Западная: часы.
	_interactable(w.south, "Window", insp.window, Vector3(1.4, 1.2, 0.1), Vector3(0.6, 0.9, -0.12), Color(0.55, 0.75, 0.9))
	_box(w.west, "Clock", Vector3(0.5, 1.9, 0.4), Vector3(1.5, 0.95, -0.3), Color(0.3, 0.18, 0.1))
	# На полу: тело, ковёр, стол, кресло (к стенам не прикреплены).
	_box(r.room, "Rug", Vector3(3, 0.03, 2), Vector3(0, 0.015, -0.4), Color(0.55, 0.12, 0.12))
	_interactable(r.room, "Body", insp.body, Vector3(1.7, 0.35, 0.6), Vector3(0.2, 0.03, -1.3), Color(0.2, 0.22, 0.35))
	_box(r.room, "Table", Vector3(1.2, 0.75, 0.8), Vector3(-1.4, 0.375, 1.3), Color(0.45, 0.3, 0.18))
	_box(r.room, "Armchair", Vector3(0.9, 0.9, 0.9), Vector3(1.6, 0.45, 1.2), Color(0.3, 0.45, 0.3))
	_character(r.room, "Cook", sus.cook, Vector3(-0.4, 0, 1.4))
	out.living_room = _pack(r.room, case_root + "dioramas/living_room.tscn")

	# --- Сарай 4x4 ---
	r = _room("Shed", Vector3(4, 2.6, 4), Color(0.35, 0.3, 0.22), Color(0.45, 0.35, 0.25))
	w = r.walls
	_interactable(w.north, "Boots", insp.boots, Vector3(0.6, 0.35, 0.35), Vector3(-0.8, 0, -0.3), Color(0.2, 0.15, 0.1))
	_box(w.north, "Shelf", Vector3(1.6, 0.08, 0.4), Vector3(0.6, 1.5, -0.3), Color(0.4, 0.28, 0.15))
	_box(w.west, "Rake", Vector3(0.08, 1.6, 0.08), Vector3(0.5, 0.8, -0.2), Color(0.5, 0.4, 0.3))
	_interactable(r.room, "Toolbox", insp.toolbox, Vector3(0.9, 0.45, 0.5), Vector3(0.6, 0, 0.2), Color(0.6, 0.15, 0.1))
	_character(r.room, "Gardener", sus.gardener, Vector3(-0.7, 0, 0.6))
	out.shed = _pack(r.room, case_root + "dioramas/shed.tscn")

	# --- Кухня 5x4 ---
	r = _room("Kitchen", Vector3(5, 2.8, 4), Color(0.6, 0.6, 0.58), Color(0.75, 0.72, 0.6))
	w = r.walls
	_box(w.north, "Counter", Vector3(3, 0.9, 0.6), Vector3(0, 0.45, -0.4), Color(0.5, 0.35, 0.2))
	_interactable(w.north, "KnifeBlock", insp.knife_block, Vector3(0.35, 0.4, 0.25), Vector3(0.8, 0.9, -0.4), Color(0.3, 0.2, 0.1))
	_box(w.east, "Stove", Vector3(1, 1, 0.7), Vector3(0, 0.5, -0.45), Color(0.15, 0.15, 0.17))
	_box(r.room, "KitchenTable", Vector3(1.4, 0.8, 0.9), Vector3(0, 0.4, 0.6), Color(0.55, 0.4, 0.25))
	out.kitchen = _pack(r.room, case_root + "dioramas/kitchen.tscn")
	return out


# -------------------------------------------------------------- locations

func _make_locations(insp: Dictionary, scenes: Dictionary, sus: Dictionary) -> Dictionary:
	var out := {}
	out.living_room = _location("living_room", "Особняк: гостиная", "Здесь нашли тело хозяина.",
		scenes.living_room, [insp.fireplace, insp.body, insp.bookshelf, insp.secret_safe, insp.window],
		"pl_living_room", Vector2(0.35, 0.4), false, [sus.cook])
	out.shed = _location("shed", "Сарай садовника", "Инструменты, мешки, старые ботинки.",
		scenes.shed, [insp.toolbox, insp.boots], "pl_shed", Vector2(0.72, 0.62), false, [sus.gardener])
	out.kitchen = _location("kitchen", "Кухня", "Царство повара.",
		scenes.kitchen, [insp.knife_block], "pl_kitchen", Vector2(0.3, 0.72), true)
	return out



# --------------------------------------------------------------- suspects

func _make_suspects() -> Dictionary:
	# --- Повар (убийца) ---
	# Допрос: «Что вам нужно?» и базовые вопросы. **Жирные слова** в ответах —
	# уточнения (если к ним есть ответ) или подсказки, какую улику положить.
	var cook_hand := [
		qa("where", "Где вы были в восемь вечера?", "На **кухне**, мыл посуду после ужина.", {
			kind = SK2.LIE, testimony = "t_cook_kitchen",
			lie_by = ["ev_garden_soil", "t_gardener_saw"], contra = "c_cook_lied"}),
		qa("where_truth", "", "Ладно… я выходил в **сад**. Подышать. Это не преступление.", {
			parent = "where", by_contra = true}),
		qa("doing", "Что вы делали весь вечер?", "В семь готовил, в половине восьмого **подал ужин** хозяину, потом мыл посуду.", {
			defense = "Спросите кого угодно — я от плиты не отходил."}),
		qa("doing_dinner", "", "Хозяин ел в гостиной, у камина. Ворчал, как всегда, о **деньгах**.", {
			parent = "doing", keyword = "подал ужин", testimony = "t_cook_dinner"}),
		qa("doing_money", "", "Да, я ему **должен**. Но это не преступление!", {
			parent = "doing_dinner", keyword = "деньгах", by_cards = ["ev_receipt", "ev_debt_letter"], testimony = "t_cook_debt"}),
		qa("saw", "Когда вы последний раз видели хозяина?", "За ужином, в **половине восьмого**. Он был жив и здоров."),
		# Скрытый вопрос: появляется, когда игрок нашёл нож в золе.
		qa("q_knife", "Узнаёте этот нож?", "Наш, **кухонный**… Вечером он **пропал**. Я думал, его взяла горничная.", {
			hidden = true, testimony = "t_knife_missing", effects = [unlock_location("kitchen")]}),
	]
	# Финал: его версия вечера. Ложь — 20:00; сломана — он отступает.
	var cook_story := [
		stmt("s19", "19:00", "Готовил ужин на **кухне**.", {defense = "Спросите кого угодно — я от плиты не отходил."}),
		stmt("s1930", "19:30", "Подал **ужин** хозяину.", {defense = "Он ел. Я видел его живым — и вы это знаете."}),
		stmt("s20", "20:00", "Вернулся на **кухню** мыть посуду.", {
			lie = true, by = ["t_gardener_saw", "ev_garden_soil"],
			defense = "Посуда сама себя не помоет!",
			broken_line = "Ладно! Я выходил в сад… Подышать.",
			hint = "Кто видел его в восемь?",
			fallback = stmt("s20b", "20:00", "Я был в **саду** и к дому не подходил.", {
				lie = true, by = ["ev_footprint"], own_contra = false,
				defense = "Сад большой. Ищите там.",
				broken_line = "…Это мои ботинки. Да. Я заходил в гостиную.",
				hint = "Чей след у камина?"})}),
		stmt("s21", "21:00", "Ушёл к себе спать.", {irrelevant = true}),
	]
	var cook := suspect("cook", "Повар Гровс", "Нервный, всё время вытирает руки о фартук.", "p_cook", Color(0.88, 0.88, 0.82),
		cook_hand, cook_story, {
			greeting = "Что вам нужно? Я уже всё рассказал.",
			miss = "Не понимаю, о чём вы.",
			repeat = "Мы это уже обсуждали.",
			silent = "Я больше ничего не скажу без новых доказательств.",
			contradiction = "Ладно, ладно…",
			accused = "Это абсурд! Я весь вечер работал!",
			deflect = "Это правда, и вы это знаете.",
			holds = "Вы путаетесь. Я ничего не скажу.",
			confess = "Он разорил бы меня… Да. Это я.",
			acquitted = "Вы ничего не доказали.",
		})

	# --- Садовник (ложный след: невиновен, его версия — правда) ---
	var gardener := suspect("gardener", "Садовник Том", "Молчаливый старик с землёй под ногтями.", "p_gardener", Color(0.35, 0.5, 0.28), [
		qa("where", "Где вы были в восемь вечера?", "В **оранжерее**, с горничной. Весь вечер.", {
			kind = SK2.ALIBI, testimony = "t_gardener_alibi", defense = "Спросите горничную."}),
		qa("doing", "Видели что-нибудь странное?", "Около **восьми** видел **повара** у сарая. Чего он там забыл?", {
			testimony = "t_gardener_saw"}),
		qa("saw", "Когда вы последний раз видели хозяина?", "Днём. Ругался с кем-то из-за **долгов**."),
	], [
		stmt("s19", "вечер", "Весь вечер я был в **оранжерее**.", {defense = "Горничная подтвердит."}),
		stmt("s20", "20:00", "Видел повара у сарая.", {defense = "Что видел, то и говорю."}),
	], {
		greeting = "Хм. Спрашивайте, только быстро — розы ждут.",
		miss = "Не моё это дело.",
		silent = "…",
		accused = "Я? Да я из оранжереи не выходил!",
		deflect = "Горничная подтвердит.",
		acquitted = "Я же говорил.",
	})

	# --- Судья: если закрыть дело без обвиняемого ---
	# Убийца в деле есть, поэтому официальная версия суда — «несчастный
	# случай». Сломаете её — суд вернёт дело на дорасследование.
	var judge := suspect("judge", "Судья Хэллоуэй", "Суду нужна версия, а не догадки.", "", Color(0.12, 0.12, 0.15), [], [
		stmt("j1", "", "Хозяин оступился и упал у **камина**.", {
			lie = true, by = ["ev_wound", "ev_ash_knife"], defense = "Старики падают, такое бывает."}),
	], {
		accused = "Суд слушает. Вы утверждаете, что это несчастный случай?",
		returned = "Это не несчастный случай. Возвращайтесь к расследованию.",
		confess = "Что ж, суд принимает вашу версию.",
		acquitted = "Несчастный случай. Дело закрыто.",
		deflect = "Это ничего не меняет.",
	})
	return {cook = cook, gardener = gardener, judge = judge}


# ------------------------------------------------------------------ hints

## Обучение: по подсказке на каждую механику. Порядок важен только для
## подсказок с одинаковым поводом — показывается первая непоказанная.
func _make_hints() -> Array[HintData]:
	var out: Array[HintData] = [
		hint("map", "case_started", "Карта местности",
			"Отсюда вы идёте на места происшествий. Справа — журнал находок и все ваши карты. Когда будете готовы, нажмите «Закрыть дело». Начните с гостиной."),
		hint("diorama", "location_entered:living_room", "Диорама",
			"Это место преступления. Крутите комнату клавишами Q и E или кнопками внизу. Стены, оказавшиеся спереди, прячутся вместе со всем, что на них висит, — осмотрите комнату со всех сторон."),
		hint("rotate", "rotated", "Смотрите со всех сторон",
			"Камин исчез вместе с северной стеной, зато открылось окно. Наведите курсор на предмет — он подсветится. Клик открывает крупный план. Клик по человеку — разговор."),
		hint("slots", "inspect_opened", "Крупный план",
			"Тап по месту на коврике — внизу откроется колода нужного типа: действия, предметы или знания. Положите карты и нажмите на стрелку. Жирные слова в описании — подсказки: «внутри темно» — значит, нужен свет."),
		hint("partial", "inspect_partial", "Почти",
			"Частичный результат: вы на верном пути, но чего-то не хватает. Попытка не потрачена."),
		hint("wrong", "inspect_wrong", "Мимо",
			"Неверная комбинация тратит попытку. Повтор уже проверенной комбинации — бесплатно. Кончатся попытки — предмет закроется."),
		hint("locked", "object_locked", "Предмет закрыт",
			"Здесь пока ничего не найти. Как только у вас появится карта, подходящая к этому предмету, он снова откроется — над ним загорится «!»."),
		hint("reopened", "object_reopened", "Снова доступно",
			"У вас появилась карта, которая подходит к закрытому раньше предмету. Вернитесь к нему."),
		hint("evidence", "card_gained:evidence", "Улика",
			"Улики кладут на ответы подозреваемых, чтобы поймать их на лжи, и выкладывают в финале. Все ваши карты видны на карте местности."),
		hint("item_found", "card_gained:item", "Находка",
			"Предметы можно найти прямо на месте. Заряды тратятся, только когда комбинация сработала."),
		hint("charges", "charges_empty", "Заряды кончились",
			"Этим предметом больше не воспользоваться. Выбирайте, на что тратить заряды."),
		hint("hidden", "object_unlocked", "Тайник!",
			"Находка изменила мир: появился новый предмет. Рецепты могут открывать тайники, локации и новые вопросы к подозреваемым."),
		hint("place", "card_gained:place", "Карта места",
			"Каждое посещённое место — карта. Её кладут в пункт «Место» вашей версии в финале."),
		hint("talk", "screen:interrogation", "Разговор",
			"Задавайте вопросы кнопками сверху — это бесплатно. Подчёркнутые слова в ответах — уточнения: нажмите, чтобы спросить подробнее. Жирные слова — зацепки: подумайте, какая улика к ним относится."),
		hint("challenge", "suspect_revealed", "Оспорить ответ",
			"Не верите ответу? Нажмите на него и положите карту, которая его опровергает. Ложь, пойманная уликой, даёт Противоречие. Промах — напряжение растёт; на максимуме собеседник замолчит."),
		hint("testimony", "card_gained:testimony", "Показание",
			"Слова собеседника стали картой. Показания одного человека опровергают ложь другого."),
		hint("contradiction", "contradiction", "Противоречие!",
			"Вы поймали его на лжи. Противоречие — самая сильная карта финала: оно ломает его версию вечера."),
		hint("silent", "suspect_silenced", "Молчит",
			"Собеседник замолчал. Найдите новую улику — и он снова заговорит."),
		hint("new_question", "suspect_card_added", "Новый вопрос",
			"Находка дала повод для нового вопроса. Поговорите с подозреваемым ещё раз."),
		hint("new_location", "location_unlocked", "Новое место",
			"Разговор открыл новую локацию. Она появилась на карте местности."),
		hint("accusation", "accusation_started", "Финал: его версия",
			"Обвиняемый выкладывает свою версию вечера по времени. Найдите ложь: выберите звено и положите карту, которая его опровергает. Правду не сломать — ошибка стоит убедительности. Звенья «к делу не относится» не трогайте."),
		hint("retreat", "statement_broken", "Он отступает",
			"Звено сломано! Иногда обвиняемый отступает на новую версию — сломайте и её."),
		hint("version", "accusation_version", "Финал: ваша версия",
			"Его защита рухнула. Выложите мотив, место, время и орудие и предъявите обвинение. Время — это карта с точным временем: её приносят улики и показания. Орудие — сам предмет, а если его не нашли — улика, которая на него указывает. 4 из 4 — признание. 3 из 4 — он может расколоться сам, а может упереться: тогда замените одну карту."),
		hint("judge", "judge_started", "Суд",
			"Если вы считаете, что убийства не было, закройте дело без обвиняемого. Суд изложит официальную версию. Согласитесь — дело закроют. Опровергнете — суд вернёт дело на дорасследование."),
	]
	return out


# ------------------------------------------------------------------- case

func _make_case(locs: Dictionary, sus: Dictionary) -> void:
	var c := CaseData.new()
	c.id = &"fireplace"
	c.title = "Обучение. Нож в золе"
	c.briefing = "Обучающее дело: здесь вы попробуете все механики. Особняк Эшфордов, поздний вечер. Хозяин найден мёртвым у **камина** в гостиной около девяти. В доме нет электричества — гроза оборвала провода. По деревне ходят слухи, что хозяин многим давал в **долг**."
	c.briefing_vague = "Особняк Эшфордов. Хозяин мёртв. Остальное — ваше дело."
	c.locations.assign([locs.living_room, locs.shed, locs.kitchen])
	c.suspects.assign([sus.cook, sus.gardener])
	c.action_cards.assign([cards["act_search"], cards["act_examine"], cards["act_force"], cards["act_sniff"]])
	c.deck_pool.assign([cards["item_lamp"], cards["item_magnifier"], cards["item_lockpick"],
		cards["know_medicine"], cards["know_chemistry"], cards["know_gossip"]])
	c.culprit = sus.cook
	c.judge = sus.judge
	c.is_tutorial = true
	c.hints.assign(_make_hints())
	# Подсказки Таро: загадки вместо прямых советов Ватсона.
	c.taro_hints.assign([
		taro_hint("hermit", "IX · Отшельник", "Отшельник несёт фонарь туда, где темно. Тёплая **зола** помнит больше, чем вам кажется."),
		taro_hint("wheel", "X · Колесо Фортуны", "Колесо повернулось: у ножа был **дом**, и теперь в нём пустое место.", "ev_ash_knife"),
		taro_hint("moon", "XVIII · Луна", "Луна светит на того, кто был не там, где говорит. Спросите **садовника**, кого он видел в восемь.", "t_cook_kitchen"),
		taro_hint("tower", "XVI · Башня", "Башня падает. Долг, нож и ложь сходятся на одном человеке. Не забудьте, где **он** прятал расписку.", "c_cook_lied"),
	])
	c.solution.assign([
		answer(L.MOTIVE, ["ev_debt_letter", "ev_receipt", "t_cook_debt"]),
		answer(L.PLACE, ["pl_living_room"]),
		answer(L.TIME, ["time_2000"]),
		# Нож нашли — кладите нож. Не нашли — подойдёт рана или пустая подставка.
		weapon_answer(["ev_ash_knife"], ["ev_wound", "ev_empty_slot", "t_knife_missing"]),
	])
	_save(c, case_root + "case.tres")
