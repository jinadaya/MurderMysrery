class_name Services
extends RefCounted
## Доступ к автозагрузкам без прямого упоминания их имён.
##
## Зачем: скрипты, которые могут загружаться вне запущенной игры (@tool
## в редакторе, тесты, генераторы через `godot -s`), не компилируются,
## если пишут EventBus/GameState напрямую — в этих режимах автозагрузок нет.
## Обычный игровой код (экраны интерфейса) может писать EventBus напрямую.


static func _root() -> Node:
	var tree := Engine.get_main_loop() as SceneTree
	return tree.root if tree else null


## EventBus или null, если игра не запущена.
static func bus() -> Node:
	var r := _root()
	return r.get_node_or_null(^"EventBus") if r else null


## GameState или null.
static func game() -> Node:
	var r := _root()
	return r.get_node_or_null(^"GameState") if r else null


## Текущее дело или null.
static func runtime() -> CaseRuntime:
	var g := game()
	return g.runtime if g else null
