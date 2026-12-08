class_name TestFixtures
extends RefCounted
## Маленькое дело «Камин», собранное кодом, для тестов правил.
## (Для настоящего контента используйте .tres в редакторе.)

var search: CardData
var inspect: CardData
var lamp: CardData
var shovel: CardData
var medicine: CardData
var footprint: CardData
var knife: CardData
var prints_text_only: CardData
var testimony_kitchen: CardData
var testimony_library: CardData
var contradiction: CardData
var garden_soil: CardData
var person_cook: CardData
var place_hall: CardData
var letter: CardData
## Карты времени: «20:00» (верно) приходит со следом и землёй, «19:30» — с показанием.
var time_eight: CardData
var time_dinner: CardData
## Запасная карта на орудие: засчитывается, если ножа нет.
var wound: CardData

var fireplace: InspectableData
var shed_box: InspectableData
var hall: LocationData
var shed: LocationData
var cook: SuspectData
var gardener: SuspectData
var case_data: CaseData
var normal: ModeSettings
var sherlock: ModeSettings


static func card(id: String, type: GameTypes.CardType, tags: Array = [], charges := -1) -> CardData:
	var c := CardData.new()
	c.id = StringName(id)
	c.title = id
	c.type = type
	for t in tags:
		c.tags.append(StringName(t))
	c.charges = charges
	return c


static func give(c: CardData) -> GiveCardEffect:
	var e := GiveCardEffect.new()
	e.card = c
	return e


static func text(t: String) -> ShowTextEffect:
	var e := ShowTextEffect.new()
	e.text = t
	return e


static func recipe(id: String, conds: Array, effects: Array, partial := false) -> RecipeData:
	var r := RecipeData.new()
	r.id = StringName(id)
	r.slots.assign(conds)
	r.effects.assign(effects)
	r.partial = partial
	return r


func _init() -> void:
	var CT := GameTypes.CardType
	search = card("search", CT.ACTION)
	inspect = card("inspect", CT.ACTION)
	lamp = card("lamp", CT.ITEM, ["свет"], 3)
	shovel = card("shovel", CT.ITEM, ["копать"], 2)
	medicine = card("medicine", CT.KNOWLEDGE, ["медицина"])
	footprint = card("footprint", CT.EVIDENCE, ["след", "сад"])
	knife = card("knife", CT.EVIDENCE, ["нож", "кухня"])
	garden_soil = card("garden_soil", CT.EVIDENCE, ["сад"])
	letter = card("letter", CT.EVIDENCE, ["долги"])
	testimony_kitchen = card("t_kitchen", CT.TESTIMONY, ["кухня", "нож"])
	testimony_library = card("t_library", CT.TESTIMONY, ["библиотека"])
	contradiction = card("contra_cook", CT.CONTRADICTION, ["ложь", "библиотека"])
	person_cook = card("person_cook", CT.PERSON, ["повар"])
	place_hall = card("place_hall", CT.PLACE, ["гостиная"])
	time_eight = card("time_2000", CT.TIME, ["время"])
	time_dinner = card("time_1930", CT.TIME, ["время"])
	wound = card("wound", CT.EVIDENCE, ["нож", "рана"])
	footprint.reveals.assign([time_eight])
	garden_soil.reveals.assign([time_eight])
	testimony_kitchen.reveals.assign([time_dinner])

	fireplace = InspectableData.new()
	fireplace.id = &"fireplace"
	fireplace.slots.assign([SlotDefinition.make(GameTypes.SlotKind.ACTION), SlotDefinition.make(GameTypes.SlotKind.TOOL)])
	fireplace.recipes.assign([
		recipe("search_lamp", [SlotCondition.specific(search), SlotCondition.specific(lamp)],
			[give(footprint), text("Чёрные отпечатки и след 42 размера.")]),
		recipe("search_empty", [SlotCondition.specific(search), SlotCondition.make(SlotCondition.Mode.EMPTY)],
			[text("Чёрные отпечатки.")], true),
		recipe("search_shovel", [SlotCondition.specific(search), SlotCondition.specific(shovel)],
			[give(knife), text("Нож в золе!")]),
	])

	shed_box = InspectableData.new()
	shed_box.id = &"shed_box"
	shed_box.slots.assign([SlotDefinition.make(GameTypes.SlotKind.ACTION)])
	shed_box.recipes.assign([recipe("open", [SlotCondition.specific(search)], [give(shovel), give(garden_soil)])])

	hall = LocationData.new()
	hall.id = &"hall"
	hall.inspectables.assign([fireplace])
	hall.place_card = place_hall
	shed = LocationData.new()
	shed.id = &"shed"
	shed.inspectables.assign([shed_box])

	# --- Повар ---
	# Вступление (ложь), вопрос (факт) с уточнением по слову и по карте.
	var lie := SuspectCardData.new()
	lie.id = &"lie_library"
	lie.kind = GameTypes.SuspectCardKind.LIE
	lie.text = "Я весь вечер был в **библиотеке**."
	lie.reveals_testimony = testimony_library
	lie.contradicted_by_tags.assign([&"сад"])
	lie.contradiction_card = contradiction
	var truth := SuspectCardData.new()
	truth.id = &"truth_garden"
	truth.parent = &"lie_library"
	truth.opened_by_contradiction = true
	truth.text = "Ладно, я выходил в **сад**."
	var fact := SuspectCardData.new()
	fact.id = &"fact_kitchen"
	fact.question = "Что вы делали?"
	fact.text = "Мыл посуду на **кухне**."
	fact.defense = "Спросите горничную."
	var knife_q := SuspectCardData.new()
	knife_q.id = &"fu_knife"
	knife_q.parent = &"fact_kitchen"
	knife_q.keyword = "кухне"
	knife_q.opened_by_cards.assign([knife])
	knife_q.text = "Нож пропал с кухни."
	knife_q.reveals_testimony = testimony_kitchen
	var alibi := SuspectCardData.new()
	alibi.id = &"alibi"
	alibi.kind = GameTypes.SuspectCardKind.ALIBI
	alibi.question = "Где вы были в девять?"
	alibi.text = "Подавал ужин."

	# Версия в финале: правда, ложь с отступлением, к делу не относится.
	var st_dinner := StoryStatementData.new()
	st_dinner.id = &"dinner"
	st_dinner.time = "19:30"
	st_dinner.text = "Подал ужин."
	st_dinner.defense = "Все видели."
	var st_retreat := StoryStatementData.new()
	st_retreat.id = &"garden"
	st_retreat.time = "20:00"
	st_retreat.text = "Ну, выходил в сад, в дом не заходил."
	st_retreat.is_lie = true
	st_retreat.broken_by.assign([footprint])
	var st_lie := StoryStatementData.new()
	st_lie.id = &"library"
	st_lie.time = "20:00"
	st_lie.text = "Сидел в библиотеке."
	st_lie.is_lie = true
	st_lie.broken_by.assign([garden_soil])
	st_lie.fallback = st_retreat
	var st_home := StoryStatementData.new()
	st_home.id = &"home"
	st_home.time = "21:00"
	st_home.text = "Ушёл домой."
	st_home.irrelevant = true

	cook = SuspectData.new()
	cook.id = &"cook"
	cook.display_name = "Повар"
	cook.person_card = person_cook
	cook.hand.assign([lie, truth, fact, knife_q, alibi])
	cook.story.assign([st_dinner, st_lie, st_home])

	gardener = SuspectData.new()
	gardener.id = &"gardener"
	gardener.person_card = card("person_gardener", CT.PERSON, ["садовник"])

	case_data = CaseData.new()
	case_data.id = &"test_case"
	case_data.locations.assign([hall, shed])
	case_data.suspects.assign([cook, gardener])
	case_data.action_cards.assign([search, inspect])
	case_data.deck_pool.assign([lamp, medicine])
	case_data.culprit = cook
	var L := GameTypes.ChainLink
	var a_motive := ChainLinkAnswer.new()
	a_motive.link = L.MOTIVE
	a_motive.accepted_cards.assign([letter])
	var a_weapon := ChainLinkAnswer.new()
	a_weapon.link = L.WEAPON
	a_weapon.accepted_cards.assign([knife])
	a_weapon.fallback_cards.assign([wound])
	var a_place := ChainLinkAnswer.new()
	a_place.link = L.PLACE
	a_place.accepted_cards.assign([place_hall])
	var a_time := ChainLinkAnswer.new()
	a_time.link = L.TIME
	a_time.accepted_cards.assign([time_eight])
	case_data.solution.assign([a_motive, a_weapon, a_place, a_time])
	# Письмо нигде не выдаётся — кладём в стартовые карты.
	case_data.starting_cards.assign([letter])

	normal = load("res://content/modes/normal.tres")
	sherlock = load("res://content/modes/sherlock.tres")
