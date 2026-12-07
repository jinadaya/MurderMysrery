extends SceneTree
## Запуск: godot --headless -s res://tests/run_tests.gd
## Находит все tests/test_*.gd и выполняет методы test_*.

func _initialize() -> void:
	var total := 0
	var failed := 0
	var dir := DirAccess.open("res://tests")
	var files := Array(dir.get_files()).filter(func(f): return f.begins_with("test_") and f.ends_with(".gd") and f != "test_case.gd")
	files.sort()
	for f in files:
		var script: GDScript = load("res://tests/" + f)
		if script == null or not script.can_instantiate():
			# Файл с ошибкой компиляции — это тоже провал, а не «0 тестов».
			total += 1
			failed += 1
			printerr("  FAIL %s: не компилируется" % f)
			continue
		for m in script.get_script_method_list():
			if not String(m.name).begins_with("test_"):
				continue
			var t: TestCase = script.new()
			t._current = "%s::%s" % [f, m.name]
			t.before_each()
			t.call(m.name)
			t.cleanup()
			total += 1
			if t.failures.is_empty():
				print("  ok   ", t._current)
			else:
				failed += 1
				for msg in t.failures:
					printerr("  FAIL ", msg)
	print("\n%d тестов, упало: %d" % [total, failed])
	quit(1 if failed > 0 else 0)
