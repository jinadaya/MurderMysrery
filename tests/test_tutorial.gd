extends TestCase
## Подсказки обучения (HintData) и обучающее дело.

var c: CaseData
var rt: CaseRuntime


func before_each() -> void:
	c = load("res://content/cases/fireplace/case.tres")
	rt = CaseRuntime.new(c, load("res://content/modes/normal.tres"), new_bus())
	rt.start_new([])


func test_fireplace_is_tutorial_with_hints() -> void:
	check(c.is_tutorial)
	check(c.hints.size() >= 15, "подсказки на все механики")
	check(c.judge != null, "у дела есть судья")


func test_hint_shown_once_and_prefix_matches() -> void:
	var h := rt.trigger_hint(&"inspect_opened:fireplace")
	check(h != null and h.id == &"slots", "повод с аргументом подходит подсказке без аргумента")
	check(rt.trigger_hint(&"inspect_opened:body") == null, "одна подсказка — один раз")
	check(rt.state.shown_hints.has("slots"))


func test_hints_hidden_in_vague_mode() -> void:
	var rt2 := CaseRuntime.new(c, load("res://content/modes/sherlock.tres"), new_bus())
	rt2.start_new([])
	check(rt2.trigger_hint(&"case_started") == null, "в Шерлоке обучение молчит")


func test_every_suspect_has_character_in_diorama() -> void:
	for l in c.locations:
		if l.suspects.is_empty():
			continue
		var room: DioramaRoom = l.diorama_scene.instantiate()
		for s in l.suspects:
			check(room.find_character(s.id) != null, "%s стоит в %s" % [s.id, l.id])
		room.free()
