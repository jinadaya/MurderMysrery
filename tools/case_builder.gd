extends SceneTree
## Общие помощники генераторов дел (tools/generate_*.gd).
##
## Генератор — это просто способ собрать .tres-файлы дела кодом: удобно для
## примеров и заглушек. Настоящие дела можно собирать и в редакторе Godot
## (см. docs/authoring_cases.md) — результат одинаковый.
##
## Свой генератор:  extends "res://tools/case_builder.gd", в _initialize()
## задайте case_root и вызывайте card(), inspectable(), qa(), stmt() и т.д.

const CT := GameTypes.CardType
const L := GameTypes.ChainLink
const SK := GameTypes.SlotKind
const M := SlotCondition.Mode
const SK2 := GameTypes.SuspectCardKind

## Папка дела: "res://content/cases/<id>/".
var case_root := ""
## id -> CardData (уже сохранённая).
var cards := {}


func make_dirs() -> void:
	for d in ["cards", "inspectables", "locations", "suspects", "dioramas"]:
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(case_root + d))



func _save(res: Resource, path: String) -> Resource:
	var err := ResourceSaver.save(res, path)
	if err != OK:
		push_error("Не удалось сохранить %s: %s" % [path, err])
	# Перечитываем с диска: у ресурса появится resource_path, и другие
	# ресурсы будут ссылаться на этот файл, а не копировать его внутрь себя.
	return ResourceLoader.load(path, "", ResourceLoader.CACHE_MODE_REPLACE)


func card(id: String, title: String, type: CT, desc: String, tags: Array, charges := -1, vague := "") -> CardData:
	var c := CardData.new()
	c.id = StringName(id)
	c.title = title
	c.type = type
	c.description = desc
	c.description_vague = vague
	for t in tags:
		c.tags.append(StringName(t))
	c.charges = charges
	cards[id] = _save(c, case_root + "cards/%s.tres" % id)
	return cards[id]


## Карта времени («18:00»): только её можно положить в пункт «Время».
func time_card(time: String, desc: String) -> CardData:
	return card("time_" + time.replace(":", ""), time, CT.TIME, desc, ["время"])


## Карта id приносит с собой эти карты (обычно карты времени).
## Вызывайте после того, как созданы и та, и другие.
func reveals(id: String, ids: Array) -> void:
	var c: CardData = cards[id]
	c.reveals.clear()
	for x in ids:
		c.reveals.append(cards[x])
	cards[id] = _save(c, c.resource_path)


## Ответ для орудия: main — сам предмет, fallback — карты, которые
## засчитываются, если предмет не найден («Колотая рана»).
func weapon_answer(main: Array, fallback: Array) -> ChainLinkAnswer:
	var a := answer(L.WEAPON, main)
	for id in fallback:
		a.fallback_cards.append(cards[id])
	return a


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
	return _save(i, case_root + "inspectables/%s.tres" % id)


func _unlock(id: String) -> UnlockInspectableEffect:
	var e := UnlockInspectableEffect.new()
	e.inspectable_id = StringName(id)
	return e


func _flag(f: String) -> SetFlagEffect:
	var e := SetFlagEffect.new()
	e.flag = StringName(f)
	return e


# --------------------------------------------------------------- dioramas

func _box(parent: Node, n: String, size: Vector3, pos: Vector3, color: Color) -> MeshInstance3D:
	return DioramaBuilder.box(parent, n, size, pos, color)


func _interactable(parent: Node, n: String, data: InspectableData, size: Vector3, pos: Vector3, color: Color) -> Interactable3D:
	return DioramaBuilder.interactable(parent, n, data, size, pos, color)


func _room(n: String, size: Vector3, floor_color: Color, wall_color: Color) -> Dictionary:
	return DioramaBuilder.room(n, size, floor_color, wall_color)


func _pack(room: Node, path: String) -> PackedScene:
	return _save(DioramaBuilder.pack(room), path)


func _character(parent: Node, n: String, sus: SuspectData, pos: Vector3) -> Character3D:
	return DioramaBuilder.character(parent, n, sus, pos)


func _location(id: String, title: String, desc: String, scene: PackedScene, insps: Array, place: String, pos: Vector2, locked := false, suspects: Array = []) -> LocationData:
	var l := LocationData.new()
	l.id = StringName(id)
	l.title = title
	l.description = desc
	l.diorama_scene = scene
	l.inspectables.assign(insps)
	l.place_card = cards[place] if place != "" else null
	l.map_position = pos
	l.starts_locked = locked
	l.suspects.assign(suspects)
	return _save(l, case_root + "locations/%s.tres" % id)



# ------------------------------------------------------------- допрос и финал

## Ответ на допросе. q — вопрос (пусто — вступление или уточнение).
## opts: kind, testimony, parent, keyword, by_cards (открыть картой),
## by_contra (открывается Противоречием), lie_by (карты, накрывающие ложь),
## contra (карта Противоречия), defense, hidden, effects, conditions.
func qa(id: String, q: String, text: String, opts := {}) -> SuspectCardData:
	var s := SuspectCardData.new()
	s.id = StringName(id)
	s.question = q
	s.text = text
	s.kind = opts.get("kind", SK2.FACT)
	if opts.has("testimony"):
		s.reveals_testimony = cards[opts.testimony]
	s.parent = StringName(opts.get("parent", ""))
	s.keyword = opts.get("keyword", "")
	for c in opts.get("by_cards", []):
		s.opened_by_cards.append(cards[c])
	s.opened_by_contradiction = opts.get("by_contra", false)
	for c in opts.get("lie_by", []):
		s.contradicted_by.append(cards[c])
	if opts.has("contra"):
		s.contradiction_card = cards[opts.contra]
	s.defense = opts.get("defense", "")
	s.starts_hidden = opts.get("hidden", false)
	s.on_reveal_effects.assign(opts.get("effects", []))
	s.conditions.assign(opts.get("conditions", []))
	return s


## Звено версии в финале. opts: lie, by (карты), irrelevant, defense,
## broken_line, hint, fallback (StoryStatementData), own_contra (bool).
func stmt(id: String, time: String, text: String, opts := {}) -> StoryStatementData:
	var s := StoryStatementData.new()
	s.id = StringName(id)
	s.time = time
	s.text = text
	s.is_lie = opts.get("lie", false)
	s.irrelevant = opts.get("irrelevant", false)
	for c in opts.get("by", []):
		s.broken_by.append(cards[c])
	s.broken_by_his_contradictions = opts.get("own_contra", true)
	s.defense = opts.get("defense", "")
	s.broken_line = opts.get("broken_line", "")
	s.hint = opts.get("hint", "")
	s.fallback = opts.get("fallback")
	return s


func line(trigger: String, text: String) -> DialogueLine:
	var l := DialogueLine.new()
	l.trigger = StringName(trigger)
	l.text = text
	return l


func dialogue(lines: Dictionary) -> DialogueData:
	var d := DialogueData.new()
	for k in lines:
		d.lines.append(line(k, lines[k]))
	return d


func suspect(id: String, display: String, desc: String, person: String, color: Color, hand: Array, story: Array, lines: Dictionary) -> SuspectData:
	var s := SuspectData.new()
	s.id = StringName(id)
	s.display_name = display
	s.description = desc
	if person != "":
		s.person_card = cards[person]
	s.placeholder_color = color
	s.hand.assign(hand)
	s.story.assign(story)
	s.dialogue = dialogue(lines)
	_save(s, case_root + "suspects/%s.tres" % id)
	return load(case_root + "suspects/%s.tres" % id)


func has_card(id: String) -> HasCardCondition:
	var c := HasCardCondition.new()
	c.card = cards[id]
	return c


func any_of(conds: Array) -> AnyOfCondition:
	var c := AnyOfCondition.new()
	c.conditions.assign(conds)
	return c


func unlock_location(id: String) -> UnlockLocationEffect:
	var e := UnlockLocationEffect.new()
	e.location_id = StringName(id)
	return e


func add_question(suspect_id: String, card_id: String) -> AddSuspectCardEffect:
	var e := AddSuspectCardEffect.new()
	e.suspect_id = StringName(suspect_id)
	e.suspect_card_id = StringName(card_id)
	return e


func hint(id: String, trigger: String, title: String, text: String) -> HintData:
	var h := HintData.new()
	h.id = StringName(id)
	h.trigger = StringName(trigger)
	h.title = title
	h.text = text
	return h


func answer(link: L, ids: Array) -> ChainLinkAnswer:
	var a := ChainLinkAnswer.new()
	a.link = link
	for id in ids:
		a.accepted_cards.append(cards[id])
	return a


## Вывод на доске: пара карт (id карты или ["#метка"]) → карта-вывод.
func deduction(id: String, a: String, b: String, result_id: String, text: String, vague := "") -> DeductionData:
	var d := DeductionData.new()
	d.id = StringName(id)
	d.first = _pair_part(a)
	d.second = _pair_part(b)
	d.result_card = cards[result_id]
	d.text = text
	d.text_vague = vague
	return d


## "ev_letter" — конкретная карта, "#сад" — любая карта с меткой.
func _pair_part(s: String) -> SlotCondition:
	if s.begins_with("#"):
		var c := SlotCondition.make(M.HAS_TAG)
		c.tag = StringName(s.substr(1))
		return c
	return cond(s)


## Вопрос блокнота: появляется, когда выполнены opens, решён — answered.
func question(id: String, text: String, opens: Array, answered: Array, answer_text: String) -> QuestionData:
	var q := QuestionData.new()
	q.id = StringName(id)
	q.text = text
	q.opens_when.assign(opens)
	q.answered_when.assign(answered)
	q.answer = answer_text
	return q
