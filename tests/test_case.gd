class_name TestCase
extends RefCounted
## Минимальный базовый класс тестов (без сторонних плагинов).
## Каждый метод, начинающийся с test_, — отдельный тест.
## Запуск всех тестов:  godot --headless -s res://tests/run_tests.gd

var failures: Array[String] = []
var _current := ""
var _nodes: Array[Node] = []


func before_each() -> void:
	pass


func check(cond: bool, msg: String = "") -> void:
	if not cond:
		failures.append("%s: %s" % [_current, msg if msg != "" else "условие ложно"])


func check_eq(actual, expected, msg: String = "") -> void:
	if actual != expected:
		failures.append("%s: %s ожидалось <%s>, получено <%s>" % [_current, msg, str(expected), str(actual)])


## Новый экземпляр шины событий (не автозагрузка).
func new_bus() -> Node:
	var b: Node = load("res://core/autoload/event_bus.gd").new()
	_nodes.append(b)
	return b


func cleanup() -> void:
	for n in _nodes:
		n.free()
	_nodes.clear()
