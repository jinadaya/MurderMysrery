extends TestCase
## case.json: сохранение и загрузка дела без потерь.

const CASES := ["res://content/cases/fireplace/case.tres", "res://content/cases/ken/case.tres"]


func _roundtrip(path: String) -> Array:
	var orig: CaseData = load(path)
	var d1 := CaseJson.to_dict(orig)
	var r := CaseJson.parse(JSON.stringify(d1))
	check(r.ok(), "%s: %s" % [path, r.report()])
	var d2 := CaseJson.to_dict(r.case_data) if r.case_data else {}
	return [d1, d2, r]


func test_roundtrip_is_lossless() -> void:
	for path in CASES:
		var res := _roundtrip(path)
		var a := JSON.stringify(res[0], "", true)
		var b := JSON.stringify(res[1], "", true)
		if a != b:
			# Покажем первое различие, чтобы было понятно, что потерялось.
			var i := 0
			while i < min(a.length(), b.length()) and a[i] == b[i]:
				i += 1
			check(false, "%s: различие около «%s» / «%s»" % [path, a.substr(max(0, i - 80), 160), b.substr(max(0, i - 80), 160)])


func test_imported_cases_validate() -> void:
	for path in CASES:
		var r: CaseJson = _roundtrip(path)[2]
		if r.case_data == null:
			continue
		var v := CaseValidator.validate(r.case_data)
		check(v.is_ok(), "%s: %s" % [path, v.report()])


func test_ken_playthrough_from_json() -> void:
	var r: CaseJson = _roundtrip(CASES[1])[2]
	var ken = load("res://tests/test_ken_case.gd").new()
	ken.before_each()
	ken.c = r.case_data
	ken.rt = CaseRuntime.new(r.case_data, load("res://content/modes/normal.tres"), ken.new_bus())
	ken.test_full_playthrough()
	ken.cleanup()
	check(ken.failures.is_empty(), "\n".join(ken.failures))


func test_errors_are_readable() -> void:
	var r := CaseJson.from_dict({
		"case": {"id": "x", "culprit": "nobody", "locations": ["hall"]},
		"cards": [{"id": "ev_a", "type": "EVIDNCE", "tagz": ["a"]}],
		"locations": [{"id": "hall"}],
	})
	check(not r.ok())
	var rep := r.report()
	check(rep.contains("nobody"), rep)
	check(rep.contains("EVIDNCE"), rep)
	check(rep.contains("tagz"), rep)


func test_location_without_scene_gets_placeholder_room() -> void:
	var r := CaseJson.from_dict({
		"case": {"id": "x", "locations": ["hall"], "suspects": ["bob"]},
		"suspects": [{"id": "bob", "display_name": "Боб"}],
		"locations": [{"id": "hall", "suspects": ["bob"], "inspectables": [{"id": "desk", "title": "Стол"}]}],
	})
	check(r.ok(), r.report())
	var loc := r.case_data.find_location(&"hall")
	check(loc.diorama_scene != null, "комната собрана")
	var room := loc.diorama_scene.instantiate()
	check(room.find_children("*", "Interactable3D", true, false).size() == 1, "стол в комнате")
	check(room.find_children("*", "Character3D", true, false).size() == 1, "Боб в комнате")
	room.free()
