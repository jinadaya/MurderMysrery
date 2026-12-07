extends SceneTree
## Генератор обучающего дела «Нож в золе» (заглушки).
##
## ВНИМАНИЕ: запуск ПЕРЕЗАПИСЫВАЕТ файлы в res://content/cases/fireplace/.
## Это не способ делать дела — дела собираются в редакторе (см. docs).
## Скрипт оставлен как пример того, как ресурсы связаны между собой,
## и чтобы демо можно было пересобрать после изменения классов.
##
## Запуск:  godot --headless -s res://tools/generate_demo_case.gd

const ROOT := "res://content/cases/fireplace/"
const CT := GameTypes.CardType
const L := GameTypes.ChainLink
const SK := GameTypes.SlotKind
const M := SlotCondition.Mode

var cards := {}


func _initialize() -> void:
	for d in ["cards", "inspectables", "locations", "suspects", "dioramas"]:
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(ROOT + d))
	_make_cards()
	var insp := _make_inspectables()
	var sus := _make_suspects()
	var scenes := _make_dioramas(insp, sus)
	var locs := _make_locations(insp, scenes, sus)
	_make_case(locs, sus)
	print("Демо-дело сгенерировано в ", ROOT)
	quit()


# ---------------------------------------------------------------- helpers

func _save(res: Resource, path: String) -> Resource:
	var err := ResourceSaver.save(res, path)
	if err != OK:
		push_error("Не удалось сохранить %s: %s" % [path, err])
	# Перечитываем с диска: у ресурса появится resource_path, и другие
	# ресурсы будут ссылаться на этот файл, а не копировать его внутрь себя.
	return ResourceLoader.load(path, "", ResourceLoader.CACHE_MODE_REPLACE)


func card(id: String, title: String, type: CT, desc: String, tags: Array, roles: Array = [], charges := -1, vague := "") -> CardData:
	var c := CardData.new()
	c.id = StringName(id)
	c.title = title
	c.type = type
	c.description = desc
	c.description_vague = vague
	for t in tags:
		c.tags.append(StringName(t))
	for r in roles:
		c.chain_roles.append(r)
	c.charges = charges
	cards[id] = _save(c, ROOT + "cards/%s.tres" % id)
	return cards[id]


func give(id: String) -> GiveCardEffect:
	var e := GiveCardEffect.new()
	e.card = cards[id]
	return e


func say(text: String, vague := "") -> ShowTextEffect:
	var e := ShowTextEffect.new()
	e.text = text
	e.text_vague = vague
	return e


func cond(id_or_mode) -> SlotCondition:
	if id_or_mode is String:
		return SlotCondition.specific(cards[id_or_mode])
	return SlotCondition.make(id_or_mode)


func recipe(id: String, slots: Array, effects: Array, partial := false) -> RecipeData:
	var r := RecipeData.new()
	r.id = StringName(id)
	for s in slots:
		r.slots.append(cond(s))
	r.effects.assign(effects)
	r.partial = partial
	return r


func inspectable(id: String, title: String, desc: String, vague: String, slots: Array, recipes: Array, fallback := "Ничего нового.", hidden := false) -> InspectableData:
	var i := InspectableData.new()
	i.id = StringName(id)
	i.title = title
	i.description = desc
	i.description_vague = vague
	for s in slots:
		i.slots.append(SlotDefinition.make(s))
	i.recipes.assign(recipes)
	i.fallback_text = fallback
	i.starts_hidden = hidden
	return _save(i, ROOT + "inspectables/%s.tres" % id)


# ------------------------------------------------------------------ cards

func _make_cards() -> void:
	# Действия (отдельный пул мини-игры со слотами)
	card("act_search", "Обыскать", CT.ACTION, "Перерыть всё внутри.", ["обыск"])
	card("act_examine", "Осмотреть", CT.ACTION, "Внимательно рассмотреть.", ["осмотр"])
	card("act_force", "Вскрыть", CT.ACTION, "Открыть то, что заперто.", ["вскрыть"])
	card("act_sniff", "Понюхать", CT.ACTION, "Запахи многое выдают.", ["запах"])
	# Предметы
	card("item_lamp", "Фонарик", CT.ITEM, "Светит туда, где темно. В доме нет электричества.", ["свет"], [], 3)
	card("item_shovel", "Лопатка", CT.ITEM, "Садовая лопатка. Копать, ворошить.", ["копать"], [], 2)
	card("item_magnifier", "Лупа", CT.ITEM, "Мелкие детали становятся крупными.", ["увеличение"], [], 3)
	card("item_lockpick", "Отмычка", CT.ITEM, "Один хороший замок — одна отмычка.", ["замок"], [], 1)
	# Знания
	card("know_medicine", "Медицина", CT.KNOWLEDGE, "Раны, яды, время смерти.", ["медицина", "кровь"])
	card("know_chemistry", "Химия", CT.KNOWLEDGE, "Вещества и их следы.", ["химия", "яд"])
	card("know_gossip", "Местные сплетни", CT.KNOWLEDGE, "Кто кому должен и кто с кем в ссоре.", ["сплетни", "долги"])
	# Улики
	card("ev_footprint", "След 42 размера", CT.EVIDENCE, "Чёрный от сажи след ботинка 42 размера.", ["след", "обувь", "сад"], [L.PROOF])
	card("ev_ash_knife", "Нож из золы", CT.EVIDENCE, "Кухонный нож, спрятанный в золе камина.", ["нож", "кухня", "кровь"], [L.WEAPON, L.PROOF])
	card("ev_wound", "Колотая рана", CT.EVIDENCE, "Узкий клинок, удар снизу.", ["нож", "кровь"], [L.PROOF])
	card("ev_debt_letter", "Письмо о долгах", CT.EVIDENCE, "Хозяин требует вернуть долг до пятницы. Подпись неразборчива.", ["долги", "деньги"], [L.MOTIVE])
	card("ev_receipt", "Расписка повара", CT.EVIDENCE, "Повар обязуется вернуть хозяину 300 фунтов.", ["долги", "повар"], [L.MOTIVE, L.PROOF])
	card("ev_garden_soil", "Земля из сада на ботинках", CT.EVIDENCE, "Ботинки повара в свежей садовой земле.", ["сад", "обувь", "повар"], [L.PROOF])
	card("ev_empty_slot", "Пустое место в подставке", CT.EVIDENCE, "Одного ножа в подставке не хватает.", ["нож", "кухня"], [L.WEAPON])
	# Показания
	card("t_library", "«Я весь вечер был в библиотеке»", CT.TESTIMONY, "Слова повара.", ["библиотека", "вечер"])
	card("t_knife_missing", "«Нож пропал с кухни вечером»", CT.TESTIMONY, "Повар признаёт, что нож пропал.", ["нож", "кухня"], [L.PROOF])
	card("t_cook_debt", "«Я должен хозяину»", CT.TESTIMONY, "Повар признаёт долг.", ["долги", "повар"], [L.MOTIVE])
	card("t_cook_dinner", "«В девять я подавал ужин»", CT.TESTIMONY, "Повар про своё время.", ["вечер", "ужин"])
	card("t_gardener_saw", "«Видел повара у сарая около девяти»", CT.TESTIMONY, "Слова садовника.", ["сад", "повар", "вечер"], [L.PROOF])
	card("t_gardener_alibi", "«Я был в оранжерее с горничной»", CT.TESTIMONY, "Алиби садовника.", ["оранжерея", "вечер"])
	# Противоречие
	card("c_cook_library", "Повар солгал про библиотеку", CT.CONTRADICTION, "Ботинки в садовой земле: он был в саду, а не в библиотеке.", ["ложь", "библиотека", "повар"])
	# Персоны и места
	card("p_cook", "Повар", CT.PERSON, "Мистер Гровс, повар.", ["повар"])
	card("p_gardener", "Садовник", CT.PERSON, "Старый Том, садовник.", ["садовник", "сад"])
	card("pl_living_room", "Гостиная у камина", CT.PLACE, "Здесь нашли тело.", ["гостиная", "камин"])
	card("pl_shed", "Сарай", CT.PLACE, "Инструменты и старые ботинки.", ["сарай", "сад"])
	card("pl_kitchen", "Кухня", CT.PLACE, "Царство повара.", ["кухня"])


# ------------------------------------------------------------ inspectables

func _make_inspectables() -> Dictionary:
	var d := {}
	d.fireplace = inspectable("fireplace", "Камин",
		"Зола ещё тёплая, в ней что-то тяжёлое. Внутри темно — без света не разглядеть.",
		"Камин. Тёплый.",
		[SK.ACTION, SK.TOOL],
		[
			recipe("search_lamp", ["act_search", "item_lamp"],
				[give("ev_footprint"), say("Внутри кто-то копался: кругом чёрные отпечатки, а в саже чёткий след ботинка 42 размера.")]),
			recipe("search_empty", ["act_search", M.EMPTY],
				[say("Кругом чёрные отпечатки, но в темноте толком ничего не видно.")], true),
			recipe("search_shovel", ["act_search", "item_shovel"],
				[give("ev_ash_knife"), say("Вы ворошите золу — и лопатка цепляет кухонный нож!")]),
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
				[give("ev_garden_soil"), say("Свежая садовая земля. Внутри метка: «Гровс» — это ботинки повара.")]),
			recipe("examine_empty", ["act_examine", M.EMPTY],
				[say("Подошвы грязные. Чтобы понять, чем, нужно рассмотреть поближе.")], true),
		])
	d.knife_block = inspectable("knife_block", "Подставка для ножей",
		"Деревянная подставка на столешнице.",
		"Подставка.",
		[SK.ACTION],
		[recipe("examine", ["act_examine"], [give("ev_empty_slot"), say("Одного ножа не хватает — самого узкого.")])])
	return d


func _unlock(id: String) -> UnlockInspectableEffect:
	var e := UnlockInspectableEffect.new()
	e.inspectable_id = StringName(id)
	return e


func _flag(f: String) -> SetFlagEffect:
	var e := SetFlagEffect.new()
	e.flag = StringName(f)
	return e


# --------------------------------------------------------------- dioramas

func _mat(color: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = 0.9
	return m


func _box(parent: Node, n: String, size: Vector3, pos: Vector3, color: Color) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = n
	var mesh := BoxMesh.new()
	mesh.size = size
	mesh.material = _mat(color)
	mi.mesh = mesh
	mi.position = pos
	parent.add_child(mi)
	return mi


## Interactable3D с одной коробкой-заглушкой и формой для клика.
func _interactable(parent: Node, n: String, data: InspectableData, size: Vector3, pos: Vector3, color: Color) -> Interactable3D:
	var a := Interactable3D.new()
	a.name = n
	a.inspectable = data
	a.position = pos
	parent.add_child(a)
	_box(a, "Mesh", size, Vector3(0, size.y / 2.0, 0), color)
	var cs := CollisionShape3D.new()
	cs.name = "Shape"
	var shape := BoxShape3D.new()
	shape.size = size + Vector3(0.1, 0.1, 0.1)
	cs.shape = shape
	cs.position = Vector3(0, size.y / 2.0, 0)
	a.add_child(cs)
	return a


## Стена: узел DioramaWall на краю комнаты, +Z смотрит наружу.
func _wall(room: Node, n: String, length: float, height: float, pos: Vector3, yaw_deg: float, color: Color) -> DioramaWall:
	var w := DioramaWall.new()
	w.name = n
	w.position = pos
	w.rotation_degrees = Vector3(0, yaw_deg, 0)
	room.add_child(w)
	# Стены не отбрасывают тень, иначе пол комнаты будет в тени от них.
	_box(w, "WallMesh", Vector3(length, height, 0.2), Vector3(0, height / 2.0, 0), color).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_box(w, "Baseboard", Vector3(length, 0.15, 0.06), Vector3(0, 0.075, -0.12), color.darkened(0.4)).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return w


func _room(n: String, size: Vector3, floor_color: Color, wall_color: Color) -> Dictionary:
	var room := DioramaRoom.new()
	room.name = n
	room.room_size = size
	_box(room, "Floor", Vector3(size.x, 0.2, size.z), Vector3(0, -0.1, 0), floor_color).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var hx := size.x / 2.0
	var hz := size.z / 2.0
	var walls := {
		north = _wall(room, "WallNorth", size.x, size.y, Vector3(0, 0, -hz), 180, wall_color),
		south = _wall(room, "WallSouth", size.x, size.y, Vector3(0, 0, hz), 0, wall_color),
		east = _wall(room, "WallEast", size.z, size.y, Vector3(hx, 0, 0), 90, wall_color.darkened(0.08)),
		west = _wall(room, "WallWest", size.z, size.y, Vector3(-hx, 0, 0), -90, wall_color.darkened(0.08)),
	}
	return {room = room, walls = walls}


func _pack(room: Node, path: String) -> PackedScene:
	_set_owner(room, room)
	var ps := PackedScene.new()
	var err := ps.pack(room)
	if err != OK:
		push_error("pack %s: %s" % [path, err])
	room.free()
	return _save(ps, path)


func _set_owner(node: Node, owner_node: Node) -> void:
	for c in node.get_children():
		c.owner = owner_node
		_set_owner(c, owner_node)


## Персонаж — 2D-спрайт в диораме (заглушка-силуэт, пока нет арта).
func _character(parent: Node, n: String, suspect: SuspectData, pos: Vector3) -> Character3D:
	var c := Character3D.new()
	c.name = n
	c.suspect = suspect
	c.position = pos
	parent.add_child(c)
	return c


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
	out.living_room = _pack(r.room, ROOT + "dioramas/living_room.tscn")

	# --- Сарай 4x4 ---
	r = _room("Shed", Vector3(4, 2.6, 4), Color(0.35, 0.3, 0.22), Color(0.45, 0.35, 0.25))
	w = r.walls
	_interactable(w.north, "Boots", insp.boots, Vector3(0.6, 0.35, 0.35), Vector3(-0.8, 0, -0.3), Color(0.2, 0.15, 0.1))
	_box(w.north, "Shelf", Vector3(1.6, 0.08, 0.4), Vector3(0.6, 1.5, -0.3), Color(0.4, 0.28, 0.15))
	_box(w.west, "Rake", Vector3(0.08, 1.6, 0.08), Vector3(0.5, 0.8, -0.2), Color(0.5, 0.4, 0.3))
	_interactable(r.room, "Toolbox", insp.toolbox, Vector3(0.9, 0.45, 0.5), Vector3(0.6, 0, 0.2), Color(0.6, 0.15, 0.1))
	_character(r.room, "Gardener", sus.gardener, Vector3(-0.7, 0, 0.6))
	out.shed = _pack(r.room, ROOT + "dioramas/shed.tscn")

	# --- Кухня 5x4 ---
	r = _room("Kitchen", Vector3(5, 2.8, 4), Color(0.6, 0.6, 0.58), Color(0.75, 0.72, 0.6))
	w = r.walls
	_box(w.north, "Counter", Vector3(3, 0.9, 0.6), Vector3(0, 0.45, -0.4), Color(0.5, 0.35, 0.2))
	_interactable(w.north, "KnifeBlock", insp.knife_block, Vector3(0.35, 0.4, 0.25), Vector3(0.8, 0.9, -0.4), Color(0.3, 0.2, 0.1))
	_box(w.east, "Stove", Vector3(1, 1, 0.7), Vector3(0, 0.5, -0.45), Color(0.15, 0.15, 0.17))
	_box(r.room, "KitchenTable", Vector3(1.4, 0.8, 0.9), Vector3(0, 0.4, 0.6), Color(0.55, 0.4, 0.25))
	out.kitchen = _pack(r.room, ROOT + "dioramas/kitchen.tscn")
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


func _location(id: String, title: String, desc: String, scene: PackedScene, insps: Array, place: String, pos: Vector2, locked := false, suspects: Array = []) -> LocationData:
	var l := LocationData.new()
	l.id = StringName(id)
	l.title = title
	l.description = desc
	l.diorama_scene = scene
	l.inspectables.assign(insps)
	l.place_card = cards[place]
	l.map_position = pos
	l.starts_locked = locked
	l.suspects.assign(suspects)
	return _save(l, ROOT + "locations/%s.tres" % id)


# --------------------------------------------------------------- suspects

func _scard(id: String, kind: GameTypes.SuspectCardKind, text: String, tags: Array, testimony: String = "") -> SuspectCardData:
	var s := SuspectCardData.new()
	s.id = StringName(id)
	s.kind = kind
	s.text = text
	for t in tags:
		s.tags.append(StringName(t))
	if testimony != "":
		s.reveals_testimony = cards[testimony]
	return s


func _line(trigger: String, text: String) -> DialogueLine:
	var l := DialogueLine.new()
	l.trigger = StringName(trigger)
	l.text = text
	return l


func _refutation(id: String, link: L, text: String, by_cards: Array = [], by_tags: Array = [], lie := false, unbeatable := false, hint := "") -> RefutationData:
	var r := RefutationData.new()
	r.id = StringName(id)
	r.link = link
	r.text = text
	for c in by_cards:
		r.countered_by.append(cards[c])
	for t in by_tags:
		r.countered_by_tags.append(StringName(t))
	r.based_on_lie = lie
	r.unbeatable = unbeatable
	r.hint = hint
	return r


func _make_suspects() -> Dictionary:
	var SK2 := GameTypes.SuspectCardKind
	# --- Повар (убийца) ---
	var cook := SuspectData.new()
	cook.id = &"cook"
	cook.display_name = "Повар Гровс"
	cook.description = "Нервный, всё время вытирает руки о фартук."
	cook.person_card = cards["p_cook"]
	cook.placeholder_color = Color(0.88, 0.88, 0.82)
	var lie := _scard("lie_library", SK2.LIE, "Я весь вечер был в библиотеке!", ["библиотека"], "t_library")
	lie.is_opening_statement = true
	lie.contradicted_by.assign([cards["ev_garden_soil"], cards["t_gardener_saw"]])
	lie.contradiction_card = cards["c_cook_library"]
	var fact_knife := _scard("fact_knife", SK2.FACT, "Ну… нож пропал с кухни вечером. Я думал, его взяла горничная.", ["кухня", "нож"], "t_knife_missing")
	var unlock_kitchen := UnlockLocationEffect.new()
	unlock_kitchen.location_id = &"kitchen"
	fact_knife.on_reveal_effects.assign([unlock_kitchen])
	var fact_debt := _scard("fact_debt", SK2.FACT, "Да, я должен хозяину. Но это не преступление!", ["долги", "деньги"], "t_cook_debt")
	var alibi := _scard("alibi_dinner", SK2.ALIBI, "В девять я подавал ужин, все видели.", ["ужин", "вечер"], "t_cook_dinner")
	cook.hand.assign([lie, fact_knife, fact_debt, alibi])
	cook.refutations.assign([
		_refutation("ref_weapon", L.WEAPON, "Нож мог взять кто угодно!", ["t_knife_missing", "ev_empty_slot", "ev_wound"], [], false, false, "Кто признал, что нож пропал?"),
		_refutation("ref_killer", L.KILLER, "Я был в библиотеке, спросите кого угодно!", [], [], true, false, "Его рассказ о вечере — правда?"),
		_refutation("ref_proof", L.PROOF, "Это не мои следы.", [], ["обувь"], false, false, "Чьи ботинки 42 размера?"),
	])
	cook.composure = 4
	var dlg := DialogueData.new()
	dlg.lines.assign([
		_line("greeting", "Опять вы? Я уже всё рассказал."),
		_line("miss", "Не понимаю, о чём вы."),
		_line("repeat", "Мы это уже обсуждали."),
		_line("silent", "Я больше ничего не скажу без новых доказательств."),
		_line("contradiction", "Ладно… я не был в библиотеке. Я выходил в сад."),
		_line("accused", "Это абсурд! Я требую доказательств!"),
		_line("confess", "Он разорил бы меня… Да. Это я."),
		_line("acquitted", "Вы ничего не доказали."),
	])
	cook.dialogue = dlg
	_save(cook, ROOT + "suspects/cook.tres")

	# --- Садовник (ложный след) ---
	var gardener := SuspectData.new()
	gardener.id = &"gardener"
	gardener.display_name = "Садовник Том"
	gardener.description = "Молчаливый старик с землёй под ногтями."
	gardener.person_card = cards["p_gardener"]
	gardener.placeholder_color = Color(0.35, 0.5, 0.28)
	var g_saw := _scard("fact_saw_cook", SK2.FACT, "Около девяти видел повара у сарая. Чего он там забыл?", ["сад", "сарай", "повар"], "t_gardener_saw")
	var g_alibi := _scard("alibi_greenhouse", SK2.ALIBI, "Весь вечер я был в оранжерее с горничной.", ["вечер", "оранжерея"], "t_gardener_alibi")
	gardener.hand.assign([g_saw, g_alibi])
	gardener.refutations.assign([
		_refutation("ref_alibi", L.KILLER, "Горничная подтвердит: я был в оранжерее.", [], [], false, true),
	])
	var gdlg := DialogueData.new()
	gdlg.lines.assign([
		_line("greeting", "Хм. Спрашивайте, только быстро — розы ждут."),
		_line("miss", "Не моё это дело."),
		_line("silent", "…"),
	])
	gardener.dialogue = gdlg
	_save(gardener, ROOT + "suspects/gardener.tres")

	# --- Судья: соперник, если закрыть дело без обвиняемого ---
	var judge := SuspectData.new()
	judge.id = &"judge"
	judge.display_name = "Судья Хэллоуэй"
	judge.description = "Суду нужна версия, а не догадки."
	judge.placeholder_color = Color(0.12, 0.12, 0.15)
	judge.composure = 3
	var jdlg := DialogueData.new()
	jdlg.lines.assign([
		_line("accused", "Суд слушает. Вы утверждаете, что убийства не было?"),
		_line("confess", "Что ж, суд принимает вашу версию."),
		_line("acquitted", "Суд не убеждён. Дело остаётся открытым."),
	])
	judge.dialogue = jdlg
	_save(judge, ROOT + "suspects/judge.tres")
	return {
		cook = load(ROOT + "suspects/cook.tres"),
		gardener = load(ROOT + "suspects/gardener.tres"),
		judge = load(ROOT + "suspects/judge.tres"),
	}


# ------------------------------------------------------------------ hints

func _hint(id: String, trigger: String, title: String, text: String) -> HintData:
	var h := HintData.new()
	h.id = StringName(id)
	h.trigger = StringName(trigger)
	h.title = title
	h.text = text
	return h


## Обучение: по подсказке на каждую механику. Порядок важен только для
## подсказок с одинаковым поводом — показывается первая непоказанная.
func _make_hints() -> Array[HintData]:
	var out: Array[HintData] = [
		_hint("map", "case_started", "Карта местности",
			"Отсюда вы идёте на места происшествий. Справа — журнал находок и все ваши карты. Когда будете готовы, нажмите «Закрыть дело». Начните с гостиной."),
		_hint("diorama", "location_entered:living_room", "Диорама",
			"Это место преступления. Крутите комнату клавишами Q и E или кнопками внизу. Стены, оказавшиеся спереди, прячутся вместе со всем, что на них висит, — осмотрите комнату со всех сторон."),
		_hint("rotate", "rotated", "Смотрите со всех сторон",
			"Камин исчез вместе с северной стеной, зато открылось окно. Наведите курсор на предмет — он подсветится. Клик открывает крупный план. Клик по человеку — разговор."),
		_hint("slots", "inspect_opened", "Крупный план",
			"Нажмите на слот — снизу откроется колода нужного типа: действия, предметы или знания. Положите карты и нажмите «Применить». Описание предмета подсказывает, что нужно: «внутри темно» — значит, нужен свет."),
		_hint("partial", "inspect_partial", "Почти",
			"Частичный результат: вы на верном пути, но чего-то не хватает. Попытка не потрачена."),
		_hint("wrong", "inspect_wrong", "Мимо",
			"Неверная комбинация тратит попытку. Повтор уже проверенной комбинации — бесплатно. Кончатся попытки — предмет закроется."),
		_hint("locked", "object_locked", "Предмет закрыт",
			"Здесь пока ничего не найти. Как только у вас появится карта, подходящая к этому предмету, он снова откроется — над ним загорится «!»."),
		_hint("reopened", "object_reopened", "Снова доступно",
			"У вас появилась карта, которая подходит к закрытому раньше предмету. Вернитесь к нему."),
		_hint("evidence", "card_gained:evidence", "Улика",
			"Улики показывают на допросах и выкладывают в финальной цепочке обвинения. Все ваши карты видны на карте местности."),
		_hint("item_found", "card_gained:item", "Находка",
			"Предметы можно найти прямо на месте. Заряды тратятся, только когда комбинация сработала."),
		_hint("charges", "charges_empty", "Заряды кончились",
			"Этим предметом больше не воспользоваться. Выбирайте, на что тратить заряды."),
		_hint("hidden", "object_unlocked", "Тайник!",
			"Находка изменила мир: появился новый предмет. Рецепты могут открывать тайники и целые локации."),
		_hint("place", "card_gained:place", "Карта места",
			"Каждое посещённое место — карта. Её кладут в звено «Место» финальной цепочки."),
		_hint("talk", "screen:interrogation", "Разговор",
			"Разговор — это партия. Слева переписка: кто что сказал. Справа — карты собеседника. Покажите карту по теме его закрытой карты, и он раскроется. Не по теме — растёт напряжение; на максимуме он замолчит."),
		_hint("revealed", "suspect_revealed", "Показание",
			"Собеседник раскрылся, и вы получили Показание. Его можно показать другим и выложить в финале."),
		_hint("contradiction", "contradiction", "Противоречие!",
			"Улика опровергла его слова. Противоречие — самая сильная карта финала: оно бьёт возражения, построенные на лжи."),
		_hint("silent", "suspect_silenced", "Молчит",
			"Собеседник замолчал. Найдите новую улику — и он снова заговорит."),
		_hint("new_location", "location_unlocked", "Новое место",
			"Разговор открыл новую локацию. Она появилась на карте местности."),
		_hint("accusation", "accusation_started", "Финал",
			"Выкладывайте цепочку: мотив, орудие, место, убийца, доказательство. На звено обвиняемый может возразить — ответьте картой, которая его опровергает. Самообладание на нуле — признание."),
		_hint("judge", "judge_started", "Суд",
			"Если вы уверены, что убийства не было (несчастный случай, самоубийство), закройте дело без обвиняемого и убедите судью. Но если убийца есть — суд вам не поверит."),
	]
	return out


# ------------------------------------------------------------------- case

func _answer(link: L, ids: Array) -> ChainLinkAnswer:
	var a := ChainLinkAnswer.new()
	a.link = link
	for id in ids:
		a.accepted_cards.append(cards[id])
	return a


func _make_case(locs: Dictionary, sus: Dictionary) -> void:
	var c := CaseData.new()
	c.id = &"fireplace"
	c.title = "Нож в золе"
	c.briefing = "Обучающее дело. Особняк Эшфордов, поздний вечер. Хозяин найден мёртвым у камина в гостиной. В доме нет электричества — гроза оборвала провода. По деревне ходят слухи, что хозяин многим давал в долг."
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
	c.solution.assign([
		_answer(L.MOTIVE, ["ev_debt_letter", "ev_receipt", "t_cook_debt"]),
		_answer(L.WEAPON, ["ev_ash_knife", "ev_empty_slot"]),
		_answer(L.PLACE, ["pl_living_room"]),
		_answer(L.PROOF, ["ev_footprint", "ev_garden_soil", "t_gardener_saw"]),
	])
	_save(c, ROOT + "case.tres")
