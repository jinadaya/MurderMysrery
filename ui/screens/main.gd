extends Control
## Главная сцена: переключает экраны по запросу EventBus.screen_requested.
## Экраны не знают друг о друге — они только просят «покажи экран X».
##
## Добавить экран: создайте сцену/скрипт с методом enter(params: Dictionary)
## и впишите его в SCREENS.

const SCREENS := {
	&"menu": preload("res://ui/screens/menu_screen.gd"),
	&"deck": preload("res://ui/screens/deck_screen.gd"),
	&"map": preload("res://ui/screens/map_screen.gd"),
	&"board": preload("res://ui/screens/board_screen.gd"),
	&"game_over": preload("res://ui/screens/game_over_screen.gd"),
	&"taro": preload("res://ui/screens/taro_screen.gd"),
	&"diorama": preload("res://ui/screens/investigation_screen.gd"),
	&"interrogation": preload("res://ui/screens/duel_screen.gd"),
	&"accusation": preload("res://ui/screens/table_screen.gd"),
}

## Дело, выбранное в меню по умолчанию. Пусто — первое из GameState.list_cases().
@export var default_case: CaseData

var _current: Control


func _ready() -> void:
	UI.full_rect(self)
	# Корневые контролы не должны «съедать» клики: иначе они не дойдут до
	# _unhandled_input диорамы (клик по 3D-объекту).
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var bg := ColorRect.new()
	bg.color = Color(0.08, 0.07, 0.1)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(UI.full_rect(bg))
	if default_case == null:
		var cases := GameState.list_cases()
		default_case = cases[0] if not cases.is_empty() else null
	GameState.select_case(default_case)
	add_child(HintOverlay.new())
	EventBus.screen_requested.connect(show_screen)
	show_screen(&"menu", {})


func show_screen(screen: StringName, params: Dictionary = {}) -> void:
	if not SCREENS.has(screen):
		push_error("Неизвестный экран: %s" % screen)
		return
	if _current != null:
		_current.queue_free()
		remove_child(_current)
	var s: Control = SCREENS[screen].new()
	s.name = String(screen).capitalize()
	s.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(UI.full_rect(s))
	_current = s
	params["mode"] = screen
	s.enter(params)
