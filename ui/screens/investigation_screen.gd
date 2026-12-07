extends Control
## Расследование локации: диорама (уровень 2) + крупный план объекта
## (уровень 3). Связывает их через EventBus — сами они друг о друге не знают.

const DIORAMA := preload("res://diorama/diorama_view.tscn")

var _diorama: DioramaView
var _panel: InspectPanel


func enter(params: Dictionary) -> void:
	var loc: LocationData = params.location
	GameState.current_location = loc
	_diorama = DIORAMA.instantiate()
	add_child(_diorama)
	_panel = InspectPanel.new()
	add_child(_panel)
	_diorama.back_pressed.connect(func(): EventBus.screen_requested.emit(&"map", {}))
	_panel.closed.connect(_on_panel_closed)
	EventBus.interactable_activated.connect(_on_activated)
	_diorama.show_location(loc)
	GameState.runtime.visit_location(loc.id)


func _on_activated(insp: InspectableData) -> void:
	_diorama.input_locked = true
	_diorama.focus_inspectable(insp)
	_panel.open(insp)


func _on_panel_closed() -> void:
	_diorama.input_locked = false
	_diorama.reset_focus()


func _unhandled_input(event: InputEvent) -> void:
	if not _panel.visible and event.is_action_pressed(&"back"):
		EventBus.screen_requested.emit(&"map", {})
		get_viewport().set_input_as_handled()
