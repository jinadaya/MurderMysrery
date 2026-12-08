extends "res://tools/case_builder.gd"
## Генератор «Дело 1. Кен Ситхи» (смерть в раздевалке склада).
## Сюжет, улики, допросы и версии — из документа дела (шаги 0–6).
##
## ВНИМАНИЕ: запуск ПЕРЕЗАПИСЫВАЕТ файлы в res://content/cases/ken/.
## Запуск:  godot --headless -s res://tools/generate_ken_case.gd
##
## Номера в комментариях (У1, П6, К1…) — как в документе дела.

const WHERE := "Где вы были около 19:40?"
const DOING := "Что вы делали сегодня вечером?"
const SAW := "Видели Кена сегодня?"


func _initialize() -> void:
	case_root = "res://content/cases/ken/"
	make_dirs()
	_make_cards()
	var insp := _make_inspectables()
	var sus := _make_suspects()
	var scenes := _make_dioramas(insp, sus)
	var locs := _make_locations(insp, scenes, sus)
	_make_case(locs, sus)
	print("Дело Кена сгенерировано в ", case_root)
	quit()


# ------------------------------------------------------------------ cards

func _make_cards() -> void:
	# Действия
	card("act_search", "Обыскать", CT.ACTION, "Заглянуть внутрь: ящики, карманы, сумки, тайники.", ["обыск"])
	card("act_examine", "Изучить следы", CT.ACTION, "Рассмотреть поверхность: пятна, следы, раны, отпечатки.", ["осмотр"])
	card("act_force", "Вскрыть", CT.ACTION, "Открыть то, что заперто.", ["вскрыть"])
	card("act_sniff", "Понюхать", CT.ACTION, "Запахи многое выдают.", ["запах"])
	# Предметы и знания для колоды
	card("item_lamp", "Фонарик", CT.ITEM, "Светит туда, где темно.", ["свет"], 3)
	card("item_magnifier", "Лупа", CT.ITEM, "Мелкие детали становятся крупными.", ["увеличение"], 3)
	card("item_lockpick", "Отмычка", CT.ITEM, "Один хороший замок — одна отмычка.", ["замок"], 1)
	card("know_medicine", "Медицина", CT.KNOWLEDGE, "Болезни, лекарства, причины смерти.", ["медицина"])
	card("know_chemistry", "Химия", CT.KNOWLEDGE, "Вещества, запахи, следы.", ["химия"])
	card("know_gossip", "Слухи склада", CT.KNOWLEDGE, "Кто с кем ругался и кто кому должен.", ["сплетни"])
	# Найденное в деле
	card("item_safe_key", "Ключ от сейфа", CT.ITEM, "Маленький ключ на гвоздике за ящиками. От **сейфа**?", ["ключ"], 1)
	card("know_customs", "Таможенные пометки", CT.KNOWLEDGE, "Ива объяснила: **синяя** пометка — по документам, **красная** — мимо таможни.", ["таможня"])
	# Улики
	card("ev_heart", "Сердечный приступ, а не удар", CT.EVIDENCE, "Губы синие, рука прижата к груди. Кен умер от **сердца**, а рана на голове — от падения.", ["сердце"])  # У1
	card("ev_bench_blood", "Кровь на углу скамейки", CT.EVIDENCE, "Падая, Кен ударился головой о **скамейку**.", ["скамейка"])  # У2
	card("ev_bottle_ring", "Липкий круг от бутылки", CT.EVIDENCE, "На столе липкий **круг** от бутылки. Самой бутылки нет — кто-то её **убрал**.", ["бутылка"])  # У3
	card("ev_blister", "Блистер: две таблетки разом", CT.EVIDENCE, "Таблетки от **давления**. Две выдавлены разом — Кен спешил.", ["таблетки"])  # У4
	card("ev_leaflet_ken", "Вкладыш: нельзя с грейпфрутом", CT.EVIDENCE, "«Не запивать **грейпфрутовым** соком: действие усиливается в 2–3 раза». Реакция наступает примерно через **час** после приёма.", ["таблетки", "грейпфрут"])  # У4б
	card("ev_tax_letter", "Недописанное письмо в налоговую", CT.EVIDENCE, "«Начальник склада Вискози ввозит товар по **двойным накладным**…» Письмо обрывается.", ["налоги", "кен"])  # У5
	card("ev_milk_sink", "Молочный налёт в раковине", CT.EVIDENCE, "Кто-то недавно вылил в раковину **молоко**. Целую бутылку.", ["молоко"])  # У6
	card("ev_fridge_shelves", "Подписанные полки холодильника", CT.EVIDENCE, "Полки подписаны: Кен, Барбара, Шонни. На полке **Кена** — липкие капли **сока**. На полке **Барбары** нет её пакета.", ["сок", "полки"])  # У13
	card("ev_forged_log", "Подделанная запись в журнале", CT.EVIDENCE, "Запись «**18:00** — обход, всё спокойно» сделана **другими чернилами**, позже остальных.", ["журнал", "шонни"])  # У7
	card("ev_marking", "Маркировка не сходится с накладной", CT.EVIDENCE, "Красные **пометки**: товар прошёл мимо таможни, а по накладной он чистый.", ["налоги"])  # У8
	card("ev_juice_bottle", "Грейпфрутовый сок в бутылке Кена", CT.EVIDENCE, "В бутылке из-под **молока** — **грейпфрутовый сок**.", ["сок", "бутылка"])  # У10
	card("ev_juice_pack", "Пустой пакет от сока у начальника", CT.EVIDENCE, "Пустой пакет **грейпфрутового сока** в корзине Деви. На пакете подпись: «**Барбара**».", ["сок", "деви"])  # У11
	card("ev_leaflet_devi", "Вкладыш с подчёркнутой строкой", CT.EVIDENCE, "Такой же вкладыш, как у Кена. Строка про **грейпфрут** **подчёркнута**. Лежал в столе Деви.", ["таблетки", "деви"])  # У12
	card("ev_double_invoices", "Двойные накладные", CT.EVIDENCE, "Две пачки накладных на один товар: для **таможни** и настоящая. Подписи — **Ива Росс**.", ["налоги", "деви"])  # У14
	card("ev_fire_order", "Приказ об увольнении от вчерашнего числа", CT.EVIDENCE, "Приказ об увольнении Кена напечатан **вчера** — ещё до ссоры.", ["деви", "увольнение"])  # У15
	# Показания
	card("t_barbara_bottle", "«Бутылку Кена я унесла помыть»", CT.TESTIMONY, "Барбара убрала **бутылку** со стола к себе в **подсобку**.", ["бутылка", "барбара"])  # П2
	card("t_barbara_juice", "«Мой пакет сока пропал»", CT.TESTIMONY, "Барбара: у Кена всегда **молоко**, а её пакет **грейпфрутового сока** пропал с полки.", ["сок", "барбара"])  # П3
	card("t_shonny_post", "«Весь вечер был на посту»", CT.TESTIMONY, "Шонни про свой вечер.", ["шонни"])  # П4
	card("t_shonny_rich", "«Кен хвастался, что разбогатеет»", CT.TESTIMONY, "Шонни: Кен говорил, что скоро **разбогатеет**.", ["кен"])  # П5
	card("t_shonny_saw_devi", "«В шесть Деви выходил из раздевалки»", CT.TESTIMONY, "Шонни видел **Деви** у **раздевалки** около **18:00**.", ["деви", "раздевалка", "деви_в_шесть"])  # П6
	card("t_iva_docs", "«У нас всё строго по документам»", CT.TESTIMONY, "Ива про **накладные**.", ["налоги"])  # П7
	card("t_iva_ken_asked", "«Кен расспрашивал про накладные»", CT.TESTIMONY, "Ива: Кен узнал про **двойные накладные**.", ["налоги", "кен"])  # П8
	card("t_iva_pills", "«Деви спрашивал, чем лечится Кен»", CT.TESTIMONY, "Ива: накануне Деви расспрашивал про **таблетки** Кена.", ["таблетки", "деви"])  # П9
	card("t_devi_not_locker", "«В раздевалку я не заходил»", CT.TESTIMONY, "Слова Деви.", ["деви"])  # П10
	card("t_devi_raise", "«Уволил его за жадность»", CT.TESTIMONY, "Деви: Кен требовал **надбавку**.", ["деви"])  # П11
	card("t_iva_saw_devi", "«Около шести Деви шёл от раздевалки с пакетом»", CT.TESTIMONY, "Ива видела **Деви** с **пакетом** у **раздевалки** около **18:00**.", ["деви", "раздевалка", "деви_в_шесть"])  # П13
	card("t_devi_office", "«В 19:40 Деви сидел в кабинете»", CT.TESTIMONY, "Ива: после ссоры Деви не выходил из **кабинета**.", ["деви", "кабинет"])
	# Противоречия
	card("c_devi_locker", "Деви был у раздевалки в 18:00", CT.CONTRADICTION, "Деви соврал: в **шесть** он был у **раздевалки**.", ["деви", "раздевалка", "деви_в_шесть"])  # К1
	card("c_shonny_left", "Шонни уходил с поста", CT.CONTRADICTION, "Запись в журнале подделана: в **18:00** Шонни на посту не было.", ["шонни"])  # К2
	card("c_iva_invoices", "Ива подписывает двойные накладные", CT.CONTRADICTION, "«Строго по документам» — неправда: Ива подписывает **двойные накладные**.", ["налоги"])  # К3
	# Выводы (доска выводов): их собирает сам игрок, связывая две карты.
	card("ded_juice_poison", "Кена убил сок, а не сердце", CT.DEDUCTION, "Кен запил таблетки от давления **грейпфрутовым соком**, который ему налили вместо молока. Приступ — через **час**.", ["сок", "таблетки", "вывод"])
	card("ded_motive", "Кен собирался донести на Деви", CT.DEDUCTION, "Кен узнал про **двойные накладные** и писал в налоговую. Деви это грозило тюрьмой.", ["налоги", "деви", "вывод"])
	card("ded_swap_time", "Сок подменили в шесть", CT.DEDUCTION, "Таблетки Кен запил после ссоры, и через **час** сердце не выдержало. Но сок в его бутылку налили раньше: в **18:00** Деви видели у раздевалки с пакетом.", ["деви", "раздевалка", "вывод"])
	# Время: в пункт «Время» вашей версии кладётся только карта времени.
	# Карты приходят вместе с уликами и показаниями, где названо время.
	# Верное — 18:00 (когда Деви подменил сок). 18:30 и 19:40 — ловушки:
	# ссора и смерть Кена.
	time_card("18:00", "Деви видели у раздевалки с пакетом. Шонни в это время ушёл с поста.")
	time_card("18:30", "Ссора Кена и Деви. Кена уволили.")
	time_card("19:40", "Кену стало плохо, он умер. Деви в это время сидел в кабинете.")
	for id in ["t_shonny_saw_devi", "t_iva_saw_devi", "c_devi_locker", "ev_forged_log", "c_shonny_left", "ded_swap_time"]:
		reveals(id, ["time_1800"])
	for id in ["t_devi_raise", "t_devi_not_locker"]:
		reveals(id, ["time_1830"])
	for id in ["ev_heart", "ev_bench_blood", "t_devi_office"]:
		reveals(id, ["time_1940"])
	# Персоны и места
	card("p_barbara", "Барбара", CT.PERSON, "Уборщица.", ["барбара"])
	card("p_shonny", "Шонни Ди", CT.PERSON, "Сменщик Кена.", ["шонни"])
	card("p_iva", "Ива Росс", CT.PERSON, "Кладовщица.", ["ива"])
	card("p_devi", "Демитрий «Деви» Вискози", CT.PERSON, "Начальник склада.", ["деви"])
	card("pl_locker_room", "Раздевалка", CT.PLACE, "Здесь умер Кен.", ["раздевалка"])
	card("pl_warehouse", "Склад", CT.PLACE, "Стеллажи, ящики, пост охраны.", ["склад"])
	card("pl_office", "Кабинет Деви", CT.PLACE, "Кабинет начальника склада.", ["кабинет"])


# ------------------------------------------------------------ inspectables

func _make_inspectables() -> Dictionary:
	var d := {}
	# --- Раздевалка ---
	d.body = inspectable("body", "Тело Кена",
		"Кен лежит у **скамейки**, рука прижата к **груди**. На виске ссадина.", "Тело.",
		[SK.ACTION, SK.ANY], [
			recipe("examine_medicine", ["act_examine", "know_medicine"],
				[give("ev_heart"), say("Губы синие, рука у груди. Это **сердце**, а не удар: рана на голове — от падения.")]),
			recipe("examine_magnifier", ["act_examine", "item_magnifier"],
				[give("ev_bench_blood"), say("На углу **скамейки** — кровь и волосы. Кен ударился, когда падал.")]),
			recipe("examine_empty", ["act_examine", M.EMPTY],
				[say("Рана на голове, но крови мало. Чтобы понять, от чего он умер, нужны медицинские знания.")], true),
		])
	d.table = inspectable("table", "Стол",
		"На столе пусто, но клеёнка **липкая**.", "Стол.",
		[SK.ACTION, SK.TOOL], [
			recipe("examine_lamp", ["act_examine", "item_lamp"],
				[give("ev_bottle_ring"), say("В свете фонарика видно: липкий **круг** от бутылки. Самой бутылки нет — кто-то её **убрал** до приезда милиции.")]),
			recipe("examine_empty", ["act_examine", M.EMPTY],
				[say("Клеёнка липкая. Посветить бы сбоку, чтобы разглядеть след.")], true),
		])
	d.ken_locker = inspectable("ken_locker", "Шкафчик Кена",
		"Полусобранная **сумка**, куртка, **таблетки**. Внизу запертый **ящичек**.", "Шкафчик.",
		[SK.ACTION, SK.ANY], [
			recipe("search_lockpick", ["act_search", "item_lockpick"],
				[give("ev_blister"), give("ev_tax_letter"),
				say("В ящичке — недописанное **письмо в налоговую**. Рядом блистер: две таблетки выдавлены разом.")]),
			recipe("search", ["act_search", M.IGNORE],
				[give("ev_blister"), say("Блистер таблеток от **давления**: две выдавлены разом. Ящичек внизу заперт.")]),
			recipe("examine_medicine", ["act_examine", "know_medicine"],
				[give("ev_leaflet_ken"), say("Вкладыш к таблеткам: «Не запивать **грейпфрутовым** соком». Реакция — примерно через **час** после приёма.")]),
		])
	d.sink = inspectable("sink", "Раковина",
		"Обычная раковина. Пахнет чем-то **кислым**.", "Раковина.",
		[SK.ACTION, SK.TOOL], [
			recipe("examine_lamp", ["act_examine", "item_lamp"],
				[give("ev_milk_sink"), say("Белый налёт: кто-то вылил сюда **молоко**. Целую бутылку.")]),
			recipe("sniff", ["act_sniff", M.IGNORE],
				[give("ev_milk_sink"), say("Кислое **молоко**. Его вылили сюда недавно.")]),
		])
	d.fridge = inspectable("fridge", "Холодильник",
		"Холодильник с подписанными **полками**. Лампочка внутри **не горит**.", "Холодильник.",
		[SK.ACTION, SK.TOOL], [
			recipe("search_lamp", ["act_search", "item_lamp"],
				[give("ev_fridge_shelves"), say("Полки: Кен, Барбара, Шонни. На полке **Кена** — липкие капли **сока**. На полке **Барбары** пусто.")]),
			recipe("search_empty", ["act_search", M.EMPTY],
				[say("Внутри темно, ничего не разобрать.")], true),
		])
	d.window = inspectable("window", "Окно",
		"Распахнуто настежь, будто кому-то не хватало **воздуха**.", "Окно.",
		[SK.ACTION], [
			recipe("examine", ["act_examine"], [say("Кен открыл окно сам — ему не хватало воздуха. Через окно никто не лез.")], true),
		])
	# --- Склад ---
	d.post_log = inspectable("post_log", "Журнал поста",
		"Журнал обходов. Записи каждые полчаса, ровным почерком.", "Журнал.",
		[SK.ACTION, SK.TOOL], [
			recipe("examine_magnifier", ["act_examine", "item_magnifier"],
				[give("ev_forged_log"), say("Запись в **18:00** сделана **другими чернилами** — её вписали позже.")]),
			recipe("examine_empty", ["act_examine", M.EMPTY],
				[say("Запись в **18:00** какая-то не такая. Рассмотреть бы поближе.")], true),
		])
	d.racks = inspectable("racks", "Стеллаж с ящиками",
		"Ящики с импортным товаром. На боках **цветные пометки**. За ящиками темно.", "Стеллаж.",
		[SK.ACTION, SK.ANY], [
			recipe("examine_customs", ["act_examine", "know_customs"],
				[give("ev_marking"), say("Красные **пометки**: этот товар прошёл мимо таможни. А в накладной он чистый.")]),
			recipe("search_lamp", ["act_search", "item_lamp"],
				[give("item_safe_key"), say("В тёмном углу за ящиками — **ключ** на гвоздике. Похоже, от сейфа.")]),
			recipe("examine_empty", ["act_examine", M.EMPTY],
				[say("Пометки что-то значат, но без знающего человека не понять.")], true),
			recipe("search_empty", ["act_search", M.EMPTY],
				[say("За ящиками темно — без света там ничего не найти.")], true),
		])
	d.storeroom = inspectable("storeroom", "Подсобка Барбары",
		"Тесная подсобка: швабры, вёдра. На полке — **бутылка Кена**.", "Подсобка.",
		[SK.ACTION, SK.KNOWLEDGE], [
			recipe("sniff_chemistry", ["act_sniff", "know_chemistry"],
				[give("ev_juice_bottle"), say("В бутылке из-под молока — **грейпфрутовый сок**.")]),
			recipe("sniff_empty", ["act_sniff", M.EMPTY],
				[say("Пахнет не молоком, а горьким **цитрусом**.")], true),
		], "Ничего нового.", true)
	# --- Офис ---
	d.basket = inspectable("basket", "Корзина",
		"Корзина для бумаг у стола начальника.", "Корзина.",
		[SK.ACTION], [
			recipe("search", ["act_search"],
				[give("ev_juice_pack"), say("Под бумагами — пустой пакет **грейпфрутового сока**. На нём подпись: «**Барбара**».")]),
		])
	d.devi_desk = inspectable("devi_desk", "Стол Деви",
		"Бумаги, приказы, **таблетки** от головы. Даты мелким шрифтом.", "Стол.",
		[SK.ACTION, SK.TOOL], [
			recipe("search", ["act_search", M.IGNORE],
				[give("ev_leaflet_devi"), say("В ящике — вкладыш от таблеток, как у Кена. Строка про **грейпфрут** **подчёркнута**.")]),
			recipe("examine_magnifier", ["act_examine", "item_magnifier"],
				[give("ev_fire_order"), say("Приказ об увольнении Кена датирован **вчерашним** числом — до ссоры.")]),
			recipe("examine_empty", ["act_examine", M.EMPTY],
				[say("Приказы, накладные. Даты мелким шрифтом — без лупы не разобрать.")], true),
		])
	d.safe = inspectable("safe", "Сейф",
		"Маленький сейф в стене. Замок крепкий.", "Сейф.",
		[SK.ACTION, SK.TOOL], [
			recipe("force_key", ["act_force", "item_safe_key"],
				[give("ev_double_invoices"), say("Ключ подошёл. Внутри — **двойные накладные** на один и тот же товар.")]),
			recipe("force_lockpick", ["act_force", "item_lockpick"],
				[give("ev_double_invoices"), say("Щелчок. Внутри — **двойные накладные** на один и тот же товар.")]),
		], "Замок крепкий. Нужен ключ или отмычка.")
	return d


# --------------------------------------------------------------- suspects

func _make_suspects() -> Dictionary:
	# --- Барбара, уборщица (ложный след, лжи нет) ---
	var barbara := suspect("barbara", "Барбара", "Уборщица. Первой прибежала на крик.", "p_barbara", Color(0.75, 0.55, 0.7), [
		qa("where", WHERE, "Мыла **коридор** у раздевалки, оттуда и услышала крик."),
		qa("where_corridor", "", "Весь вечер со шваброй ходила, а в **шесть** мыла склад — Ива ещё ругалась, что натоптала.", {
			parent = "where", keyword = "коридор"}),
		qa("doing", DOING, "Прибежала — он уже лежал. Сразу позвонила вам. Ну и **прибрала** там немного, по привычке.", {
			defense = "Я ничего такого не делала!"}),
		qa("doing_bottle", "", "Бутылку Кена со стола убрала. Она у меня в **подсобке**, хотела помыть.", {
			parent = "doing", keyword = "прибрала", by_cards = ["ev_bottle_ring"],
			testimony = "t_barbara_bottle", effects = [_unlock("storeroom")]}),
		qa("saw", SAW, "Днём. Он брал **молоко** со своей полки."),
		qa("saw_juice", "", "У Кена там всегда молоко. А мой пакет **грейпфрутового сока** с полки куда-то пропал.", {
			parent = "saw", keyword = "молоко", by_cards = ["ev_juice_bottle", "ev_fridge_shelves"], testimony = "t_barbara_juice"}),
	], [
		stmt("b18", "18:00", "Я мыла пол на **складе**.", {defense = "Спросите Иву, она ругалась, что я натоптала у стеллажей."}),
		stmt("b1942a", "19:42", "Я прибежала на крик — он уже лежал.", {defense = "Я была в коридоре со шваброй и через минуту звонила вам."}),
		stmt("b1942b", "19:42", "**Бутылку** Кена я унесла помыть — думала, там молоко.", {defense = "Я её не нюхала и не пробовала. Убрала, как всё убираю."}),
		stmt("b_juice", "—", "**Сок** был мой, но в бутылку Кена я его не наливала.", {defense = "Мой пакет просто пропал. Как он попал к начальнику, я не знаю."}),
	], {
		greeting = "Я уже всё сказала. Можно мне домой?",
		miss = "Не знаю я ничего про это.",
		repeat = "Я же уже говорила.",
		silent = "Я устала. Отпустите меня.",
		accused = "Я?! Да я только бутылку унесла!",
		deflect = "Это правда, честное слово.",
		acquitted = "Я же говорила.",
	})

	# --- Шонни Ди, сменщик (свидетель, лжёт про пост) ---
	var shonny := suspect("shonny", "Шонни Ди", "Сменщик Кена. Нервно поглядывает на журнал.", "p_shonny", Color(0.4, 0.5, 0.75), [
		qa("where", WHERE, "Весь вечер на **посту**, гляньте **журнал**.", {
			kind = SK2.LIE, testimony = "t_shonny_post", lie_by = ["ev_forged_log"], contra = "c_shonny_left",
			defense = "Журнал не врёт."}),
		qa("where_truth", "", "Ладно, в шесть отошёл **покурить**. Начальству не говорите.", {
			parent = "where", by_contra = true}),
		qa("where_smoke", "", "Шёл мимо раздевалки — оттуда выходил **Деви**. Быстро так, по сторонам глядел.", {
			parent = "where_truth", keyword = "покурить", testimony = "t_shonny_saw_devi"}),
		qa("doing", DOING, "Обходы, журнал. Кен ушёл раньше, после **ссоры** с начальником."),
		qa("doing_fight", "", "В **половине седьмого** орали так, что на складе было слышно.", {parent = "doing", keyword = "ссоры", effects = [give("time_1830")]}),
		qa("saw", SAW, "Он в последнее время хвастался, что скоро **разбогатеет**.", {testimony = "t_shonny_rich"}),
		qa("saw_rich", "", "Говорил, что знает про начальника **кое-что**. Что — не сказал.", {parent = "saw", keyword = "разбогатеет"}),
	], [
		stmt("s18", "18:00", "Я ушёл с поста покурить к воротам и по дороге видел, как **Деви** выходит из раздевалки.", {
			defense = "Да, про пост я соврал. Но курил я у ворот, а в раздевалку не заходил."}),
		stmt("s_rest", "18:15–19:40", "Остаток вечера я был на **посту**.", {defense = "Ива проходила мимо поста, она видела."}),
		stmt("s_money", "—", "Смены Кена мне ни к чему.", {defense = "Я и так работаю за двоих. Денег от этого больше не станет."}),
	], {
		greeting = "Мне с поста отходить нельзя.",
		miss = "Ну и что?",
		repeat = "Я уже ответил.",
		silent = "Мне работать надо.",
		contradiction = "Ну… ладно.",
		accused = "Вы что, я тут ни при чём!",
		deflect = "Это правда.",
		acquitted = "Так я и знал.",
	})

	# --- Ива Росс, кладовщица (свидетель, лжёт про накладные) ---
	var iva := suspect("iva", "Ива Росс", "Кладовщица. Прижимает к груди папку с накладными.", "p_iva", Color(0.8, 0.7, 0.35), [
		qa("where", WHERE, "В **приёмной** у кабинета Деви, весь вечер."),
		qa("where_office", "", "После ссоры Деви не выходил. Дверь его кабинета — напротив моего стола.", {
			parent = "where", keyword = "приёмной", testimony = "t_devi_office"}),
		# Появляется, только когда игрок знает, что Деви был у раздевалки.
		qa("where_six", "", "В шесть? Я ходила на склад ругаться с уборщицей. Когда возвращалась, Деви шёл со стороны **раздевалки** и нёс какой-то **пакет**.", {
			parent = "where", keyword = "шесть часов", testimony = "t_iva_saw_devi",
			conditions = [any_of([has_card("c_devi_locker"), has_card("t_shonny_saw_devi")])]}),
		qa("doing", DOING, "Сверяла **накладные**. У нас всё строго по документам.", {
			kind = SK2.LIE, testimony = "t_iva_docs", lie_by = ["ev_tax_letter", "ev_double_invoices"], contra = "c_iva_invoices",
			defense = "Я свою работу знаю."}),
		qa("doing_truth", "", "Да, подписывала двойные. Деви велел, я боялась. Кен расспрашивал меня про них… и про **пометки** на ящиках.", {
			parent = "doing", by_contra = true, testimony = "t_iva_ken_asked"}),
		qa("doing_marks", "", "Синяя пометка — по документам. Красная — мимо таможни. Вот, смотрите, как их читать.", {
			parent = "doing_truth", keyword = "пометки", effects = [give("know_customs")]}),
		qa("saw", SAW, "Слышала, как они с Деви **ругались**."),
		qa("saw_fight", "", "В **18:30**. Деви кричал, что Кен лезет не в своё дело.", {parent = "saw", keyword = "ругались", effects = [give("time_1830")]}),
		qa("saw_pills", "", "Таблетки… Вчера Деви спрашивал меня, чем **лечится** Кен. Я и сказала — от давления.", {
			parent = "saw", by_cards = ["ev_blister", "ev_leaflet_devi", "ev_leaflet_ken"], testimony = "t_iva_pills"}),
	], [
		stmt("i1830", "18:30", "Я слышала ссору из **приёмной**.", {defense = "Кричали так, что дрожало стекло."}),
		stmt("i_evening", "18:45–19:40", "Весь вечер я сидела в приёмной, Деви не выходил.", {defense = "Дверь кабинета напротив моего стола, я бы увидела."}),
		stmt("i_docs", "—", "**Накладные** я подписывала, потому что велел Деви.", {defense = "Да, подписывала и боялась. Но к Кену в раздевалку я не ходила."}),
	], {
		greeting = "У меня приёмка, давайте быстрее.",
		miss = "Не понимаю, при чём тут это.",
		repeat = "Я уже сказала.",
		silent = "Мне нужно работать. Всё.",
		contradiction = "Ладно… Только не говорите Деви, что это я сказала.",
		accused = "Я?! Я весь вечер сидела у себя!",
		deflect = "Это правда.",
		acquitted = "Я же говорила.",
	})

	# --- Деви, начальник склада (убийца) ---
	var devi := suspect("devi", "Демитрий «Деви» Вискози", "Начальник склада. Спокоен, даже слишком.", "p_devi", Color(0.3, 0.3, 0.35), [
		qa("where", WHERE, "В **кабинете**. После разговора с Кеном не выходил. Ива подтвердит.", {
			kind = SK2.ALIBI, defense = "Спросите Иву."}),
		qa("doing", DOING, "Бумаги. И уволил Кена: он всё время требовал **надбавку**.", {testimony = "t_devi_raise"}),
		qa("doing_raise", "", "Жадность, ничего личного.", {parent = "doing", keyword = "надбавку"}),
		qa("doing_letter", "", "Мало ли что пишет обиженный охранник.", {parent = "doing", by_cards = ["ev_tax_letter"]}),
		qa("saw", SAW, "Только на разговоре в 18:30. В **раздевалку** я сегодня не заходил.", {
			kind = SK2.LIE, testimony = "t_devi_not_locker", lie_by = ["t_shonny_saw_devi", "t_iva_saw_devi"], contra = "c_devi_locker",
			defense = "Я начальник, у меня нет времени ходить по раздевалкам."}),
		qa("saw_truth", "", "…Ну, заглянул. Проверить порядок. Я здесь начальник.", {parent = "saw", by_contra = true}),
	], [
		stmt("d_day", "Днём", "Весь день разбирал **почту** в кабинете.", {defense = "Это правда. Спросите кого угодно."}),
		stmt("d18", "18:00", "В шесть я тоже сидел у себя.", {
			lie = true, by = ["t_shonny_saw_devi", "t_iva_saw_devi"],
			defense = "Шонни сам бросил пост. Вы верите прогульщику?",
			broken_line = "Ну хорошо, хорошо…",
			hint = "Кто видел его около шести?",
			fallback = stmt("d18b", "18:00", "Ну, заглянул в **раздевалку** проверить порядок.", {
				lie = true, by = ["ev_juice_pack", "ev_milk_sink", "t_barbara_juice"], own_contra = false,
				defense = "И что? Я начальник, хожу где хочу.",
				broken_line = "Пакет? Не знаю, откуда он в моей корзине.",
				hint = "Что пропало из холодильника и где оно нашлось?"})}),
		stmt("d1830", "18:30", "Уволил Кена за **жадность**.", {
			lie = true, by = ["ev_tax_letter", "ev_double_invoices", "t_iva_ken_asked"],
			defense = "Жадных увольняют каждый день.",
			broken_line = "Ладно. Он лез, куда не следует.",
			hint = "Что на самом деле узнал Кен?",
			fallback = stmt("d1830b", "18:30", "Он лез в **бумаги**, я уволил его сгоряча.", {
				lie = true, by = ["ev_fire_order", "t_iva_pills"], own_contra = false,
				defense = "Сгоряча — не преступление.",
				broken_line = "…",
				hint = "Было ли это решение принято сгоряча?"})}),
		stmt("d1940", "19:40", "Когда ему стало плохо, я сидел в **кабинете**.", {defense = "Позовите Иву, она скажет то же."}),
		stmt("d21", "21:00", "Собирался домой, когда приехала милиция.", {irrelevant = true}),
	], {
		greeting = "Ужасная история. Спрашивайте, у меня много работы.",
		miss = "Это ничего не доказывает.",
		repeat = "Мы это уже обсуждали.",
		silent = "Все вопросы — через моего адвоката.",
		contradiction = "Хм.",
		accused = "Вы с ума сошли. Я весь вечер был в кабинете.",
		deflect = "Это правда.",
		holds = "Вы путаетесь в собственной версии.",
		confess = "Я хотел только уложить его в больницу, пока вывезу бумаги. Я не хотел убивать.",
		acquitted = "Я же говорил: ничего вы не докажете.",
	})

	# --- Судья: официальная версия — несчастный случай ---
	var judge := suspect("judge", "Судья", "Суду нужны факты.", "", Color(0.12, 0.12, 0.15), [], [
		stmt("j_self", "", "Кен сам налил себе **сок**.", {
			lie = true, by = ["ev_fridge_shelves", "t_barbara_juice", "ev_milk_sink"], defense = "Мало ли что он пил."}),
		stmt("j_noone", "", "Никто не знал, что это **опасно**.", {
			lie = true, by = ["ev_leaflet_devi", "t_iva_pills"], defense = "Инструкции никто не читает."}),
		stmt("j_alone", "", "Рядом с бутылкой никого не было.", {
			lie = true, by = ["t_shonny_saw_devi", "c_devi_locker", "t_iva_saw_devi"], defense = "Раздевалка — не проходной двор."}),
	], {
		accused = "Сердечник запил таблетки чужим соком. Несчастный случай — так?",
		returned = "Кто-то помог этому случаю. Дело возвращается на дорасследование.",
		acquitted = "Несчастный случай. Дело закрыто.",
		deflect = "Это ничего не меняет.",
	})
	return {barbara = barbara, shonny = shonny, iva = iva, devi = devi, judge = judge}


# --------------------------------------------------------------- dioramas

func _make_dioramas(insp: Dictionary, sus: Dictionary) -> Dictionary:
	var out := {}
	# --- Раздевалка 6x5 ---
	var r := _room("LockerRoom", Vector3(6, 2.8, 5), Color(0.45, 0.47, 0.5), Color(0.55, 0.62, 0.6))
	var w: Dictionary = r.walls
	# Северная стена: шкафчики (шкафчик Кена — объект) и холодильник.
	_box(w.north, "Lockers", Vector3(2.4, 1.9, 0.5), Vector3(-1.4, 0.95, -0.3), Color(0.35, 0.45, 0.55))
	_interactable(w.north, "KenLocker", insp.ken_locker, Vector3(0.7, 1.9, 0.5), Vector3(0.2, 0, -0.3), Color(0.55, 0.35, 0.25))
	_interactable(w.north, "Fridge", insp.fridge, Vector3(0.9, 1.7, 0.7), Vector3(1.9, 0, -0.4), Color(0.85, 0.85, 0.82))
	# Западная стена: раковина. Южная: окно. Восточная: дверь.
	_interactable(w.west, "Sink", insp.sink, Vector3(0.9, 0.9, 0.5), Vector3(0.6, 0, -0.3), Color(0.75, 0.78, 0.8))
	_interactable(w.south, "Window", insp.window, Vector3(1.3, 1.1, 0.1), Vector3(-0.8, 1.0, -0.12), Color(0.55, 0.75, 0.9))
	_box(w.east, "Door", Vector3(1.0, 2.0, 0.08), Vector3(0.8, 1.0, -0.12), Color(0.4, 0.3, 0.2))
	# На полу: стол, скамейка, тело.
	_interactable(r.room, "Table", insp.table, Vector3(1.2, 0.75, 0.8), Vector3(-1.3, 0, 0.6), Color(0.5, 0.4, 0.3))
	_box(r.room, "Bench", Vector3(2.0, 0.45, 0.4), Vector3(0.6, 0.225, -0.9), Color(0.45, 0.3, 0.18))
	_interactable(r.room, "Body", insp.body, Vector3(1.7, 0.3, 0.6), Vector3(0.6, 0.0, -0.1), Color(0.2, 0.25, 0.35))
	_character(r.room, "Barbara", sus.barbara, Vector3(2.2, 0, 1.4))
	out.locker_room = _pack(r.room, case_root + "dioramas/locker_room.tscn")

	# --- Склад 8x6 ---
	r = _room("Warehouse", Vector3(8, 3.2, 6), Color(0.4, 0.38, 0.33), Color(0.5, 0.48, 0.42))
	w = r.walls
	_interactable(w.east, "Racks", insp.racks, Vector3(4.0, 2.4, 0.9), Vector3(0, 0, -0.55), Color(0.55, 0.42, 0.25))
	_interactable(w.west, "Storeroom", insp.storeroom, Vector3(1.2, 2.1, 0.12), Vector3(-1.2, 0, -0.12), Color(0.5, 0.35, 0.3))
	_box(w.south, "PostDesk", Vector3(1.6, 1.0, 0.7), Vector3(1.8, 0.5, -0.45), Color(0.35, 0.3, 0.28))
	_interactable(w.south, "PostLog", insp.post_log, Vector3(0.5, 0.08, 0.35), Vector3(1.8, 1.0, -0.45), Color(0.8, 0.75, 0.6))
	_box(r.room, "Crates", Vector3(1.2, 1.0, 1.2), Vector3(-1.0, 0.5, -0.8), Color(0.55, 0.42, 0.25))
	_box(r.room, "Crates2", Vector3(0.9, 0.7, 0.9), Vector3(0.4, 0.35, -1.6), Color(0.6, 0.46, 0.28))
	_character(r.room, "Shonny", sus.shonny, Vector3(-1.9, 0, 1.9))
	_character(r.room, "Iva", sus.iva, Vector3(2.4, 0, -0.6))
	out.warehouse = _pack(r.room, case_root + "dioramas/warehouse.tscn")

	# --- Кабинет 5x4 ---
	r = _room("Office", Vector3(5, 2.8, 4), Color(0.4, 0.28, 0.2), Color(0.62, 0.55, 0.45))
	w = r.walls
	_interactable(w.north, "Safe", insp.safe, Vector3(0.6, 0.6, 0.35), Vector3(1.4, 1.1, -0.25), Color(0.3, 0.32, 0.35))
	_box(w.west, "Shelf", Vector3(1.6, 2.0, 0.4), Vector3(0, 1.0, -0.25), Color(0.4, 0.28, 0.16))
	_interactable(r.room, "DeviDesk", insp.devi_desk, Vector3(1.6, 0.8, 0.8), Vector3(0, 0, -0.2), Color(0.45, 0.3, 0.18))
	_interactable(r.room, "Basket", insp.basket, Vector3(0.35, 0.4, 0.35), Vector3(1.2, 0, 0.3), Color(0.6, 0.55, 0.4))
	_character(r.room, "Devi", sus.devi, Vector3(-0.2, 0, -1.2))
	out.office = _pack(r.room, case_root + "dioramas/office.tscn")
	return out


# -------------------------------------------------------------- locations

func _make_locations(insp: Dictionary, scenes: Dictionary, sus: Dictionary) -> Dictionary:
	var out := {}
	out.locker_room = _location("locker_room", "Раздевалка охраны", "Здесь умер Кен.",
		scenes.locker_room, [insp.body, insp.table, insp.ken_locker, insp.sink, insp.fridge, insp.window],
		"pl_locker_room", Vector2(0.3, 0.45), false, [sus.barbara])
	out.warehouse = _location("warehouse", "Склад", "Стеллажи, ящики, пост охраны.",
		scenes.warehouse, [insp.post_log, insp.racks, insp.storeroom],
		"pl_warehouse", Vector2(0.62, 0.62), false, [sus.shonny, sus.iva])
	out.office = _location("office", "Кабинет начальника", "Кабинет Деви и приёмная Ивы.",
		scenes.office, [insp.devi_desk, insp.basket, insp.safe],
		"pl_office", Vector2(0.7, 0.28), false, [sus.devi])
	return out


# ------------------------------------------------------------------- case

func _make_case(locs: Dictionary, sus: Dictionary) -> void:
	var c := CaseData.new()
	c.id = &"ken"
	c.title = "Дело 1. Кен Ситхи"
	c.briefing = "Склад компании «Логистица», вечер. В раздевалке охраны нашли мёртвым охранника **Кена Ситхи**. Уборщица Барбара вызвала милицию в **19:42**. Сегодня Кена уволили. Вы приехали в 20:10.\n\nВ финале время выкладывается точной картой времени: их приносят улики и показания. Важно не когда Кен умер, а когда убийца сделал своё дело."
	c.briefing_vague = "Склад «Логистица». Мёртвый охранник. Остальное — ваше дело."
	c.locations.assign([locs.locker_room, locs.warehouse, locs.office])
	c.suspects.assign([sus.barbara, sus.shonny, sus.iva, sus.devi])
	c.action_cards.assign([cards["act_search"], cards["act_examine"], cards["act_force"], cards["act_sniff"]])
	c.deck_pool.assign([cards["item_lamp"], cards["item_magnifier"], cards["item_lockpick"],
		cards["know_medicine"], cards["know_chemistry"], cards["know_gossip"]])
	c.culprit = sus.devi
	c.judge = sus.judge
	c.deductions.assign(_make_deductions())
	c.questions.assign(_make_questions())
	c.solution.assign([
		answer(L.MOTIVE, ["ev_double_invoices", "ev_tax_letter", "t_iva_ken_asked", "ded_motive"]),
		answer(L.PLACE, ["pl_locker_room", "c_devi_locker"]),
		# Время — точно: сок подменили в 18:00. 18:30 (ссора) и 19:40 (смерть) — ловушки.
		answer(L.TIME, ["time_1800"]),
		# Орудие — бутылка с соком. Не нашли бутылку (подсобка Барбары) —
		# подойдёт любая карта, которая указывает на сок.
		weapon_answer(["ev_juice_bottle"], ["ev_juice_pack", "t_barbara_juice", "ev_fridge_shelves", "ded_juice_poison"]),
	])
	_save(c, case_root + "case.tres")


# ------------------------------------------------------- доска и блокнот

func _make_deductions() -> Array:
	return [
		# Вторая карта — любая про сок: бутылка, полки, пакет или слова Барбары.
		# Так вывод делается, даже если бутылку не нашли.
		deduction("d_juice_poison", "ev_leaflet_ken", "#сок", "ded_juice_poison",
			"Вот оно! «Не запивать **грейпфрутовым** соком» — а Кену вместо молока подсунули именно его. Кто-то знал про его **таблетки**.",
			"Таблетки и сок. Связь очевидна."),
		deduction("d_motive", "ev_tax_letter", "ev_double_invoices", "ded_motive",
			"Кен писал про **двойные накладные** — и вот они, с подписью. Если письмо дойдёт, начальнику склада конец.",
			"Письмо и накладные. Кому это выгодно?"),
		deduction("d_swap_time", "ded_juice_poison", "#деви_в_шесть", "ded_swap_time",
			"Кен запил таблетки после ссоры и через **час** умер. Но сок в бутылку налили раньше — в **18:00**, когда Деви видели у раздевалки с пакетом. Вот когда он сделал своё дело.",
			"Час до смерти. Кто был рядом?"),
	]


func _make_questions() -> Array:
	return [
		question("q_cause", "Отчего на самом деле умер **Кен**?", [],
			[has_card("ev_heart")], "Сердечный приступ. Рана на голове — от падения."),
		question("q_bottle", "Куда делась **бутылка** со стола?", [has_card("ev_bottle_ring")],
			[has_card("t_barbara_bottle")], "Барбара унесла её помыть к себе в подсобку."),
		question("q_heart", "Почему сердце Кена не выдержало?", [has_card("ev_heart")],
			[has_card("ded_juice_poison")], "Грейпфрутовый сок вместе с таблетками от давления."),
		question("q_juice", "Кто налил Кену **сок** вместо молока?", [any_of([has_card("ev_juice_bottle"), has_card("ded_juice_poison")])],
			[has_card("ev_juice_pack"), has_card("ev_leaflet_devi")], "Пакет сока и вкладыш с подчёркнутой строкой нашлись у Деви."),
		question("q_time", "**Когда** Кену подсунули сок?", [has_card("ded_juice_poison")],
			[has_card("ded_swap_time")], "В 18:00: Деви видели у раздевалки с пакетом. Не в 19:40 — тогда Кен уже умирал."),
		question("q_letter", "О чём Кен писал в **налоговую**?", [has_card("ev_tax_letter")],
			[has_card("ev_double_invoices")], "О двойных накладных, которые подписывает Ива по указке Деви."),
		question("q_log", "Кто подделал запись в **журнале** поста?", [has_card("ev_forged_log")],
			[has_card("c_shonny_left")], "Шонни: в шесть его на посту не было."),
	]
