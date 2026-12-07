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

var fireplace: InspectableData
var shed_box: InspectableData
var hall: LocationData
var shed: LocationData
var cook: SuspectData
var gardener: SuspectData
var case_data: CaseData
var normal: ModeSettings
var sherlock: ModeSettings


static func card(id: String, type: GameTypes.CardType, tags: Array = [], charges := -1, roles: Array = []) -> CardData:
	var c := CardData.new()
	c.id = StringName(id)
	c.title = id
	c.type = type
	for t in tags:
		c.tags.append(StringName(t))
	c.charges = charges
	for r in roles:
		c.chain_roles.append(r)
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
	var L := GameTypes.ChainLink
	search = card("search", CT.ACTION)
	inspect = card("inspect", CT.ACTION)
	lamp = card("lamp", CT.ITEM, ["свет"], 3)
	shovel = card("shovel", CT.ITEM, ["копать"], 2)
	medicine = card("medicine", CT.KNOWLEDGE, ["медицина"])
	footprint = card("footprint", CT.EVIDENCE, ["след", "сад"], -1, [L.PROOF])
	knife = card("knife", CT.EVIDENCE, ["нож", "кухня"], -1, [L.WEAPON])
	garden_soil = card("garden_soil", CT.EVIDENCE, ["сад"], -1, [L.PROOF])
	letter = card("letter", CT.EVIDENCE, ["долги"], -1, [L.MOTIVE])
	testimony_kitchen = card("t_kitchen", CT.TESTIMONY, ["кухня", "нож"], -1, [L.PROOF])
	testimony_library = card("t_library", CT.TESTIMONY, ["библиотека"])
	contradiction = card("contra_cook", CT.CONTRADICTION, ["ложь", "библиотека"])
	person_cook = card("person_cook", CT.PERSON, ["повар"])
	place_hall = card("place_hall", CT.PLACE, ["гостиная"])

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
	var lie := SuspectCardData.new()
	lie.id = &"lie_library"
	lie.kind = GameTypes.SuspectCardKind.LIE
	lie.is_opening_statement = true
	lie.tags.assign([&"библиотека"])
	lie.reveals_testimony = testimony_library
	lie.contradicted_by_tags.assign([&"сад"])
	lie.contradiction_card = contradiction
	var fact := SuspectCardData.new()
	fact.id = &"fact_knife"
	fact.kind = GameTypes.SuspectCardKind.FACT
	fact.tags.assign([&"кухня"])
	fact.reveals_testimony = testimony_kitchen
	var alibi := SuspectCardData.new()
	alibi.id = &"alibi"
	alibi.kind = GameTypes.SuspectCardKind.ALIBI
	alibi.tags.assign([&"вечер"])

	var ref_weapon := RefutationData.new()
	ref_weapon.id = &"r_weapon"
	ref_weapon.link = L.WEAPON
	ref_weapon.countered_by_tags.assign([&"кухня"])
	var ref_killer := RefutationData.new()
	ref_killer.id = &"r_killer"
	ref_killer.link = L.KILLER
	ref_killer.based_on_lie = true

	cook = SuspectData.new()
	cook.id = &"cook"
	cook.display_name = "Повар"
	cook.person_card = person_cook
	cook.hand.assign([lie, fact, alibi])
	cook.refutations.assign([ref_weapon, ref_killer])
	cook.composure = 4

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
	var a_motive := ChainLinkAnswer.new()
	a_motive.link = L.MOTIVE
	a_motive.accepted_cards.assign([letter])
	var a_weapon := ChainLinkAnswer.new()
	a_weapon.link = L.WEAPON
	a_weapon.accepted_cards.assign([knife])
	var a_place := ChainLinkAnswer.new()
	a_place.link = L.PLACE
	a_place.accepted_cards.assign([place_hall])
	var a_proof := ChainLinkAnswer.new()
	a_proof.link = L.PROOF
	a_proof.accepted_cards.assign([footprint, garden_soil])
	case_data.solution.assign([a_motive, a_weapon, a_place, a_proof])
	# Письмо нигде не выдаётся — кладём в стартовые карты.
	case_data.starting_cards.assign([letter])

	normal = load("res://content/modes/normal.tres")
	sherlock = load("res://content/modes/sherlock.tres")
