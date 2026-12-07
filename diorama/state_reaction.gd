@tool
class_name StateReaction
extends Node
## «Реакция без кода»: узел-помощник, который меняет мир, когда в логике
## что-то произошло. Кладите его дочерним к любому узлу (дверь, свет, NPC).
##
## Два способа срабатывания (можно оба):
##   • show_when — список условий. Цель видна, пока условия выполняются.
##     Пересчитывается при любом изменении флагов/карт/объектов.
##   • on_event — имя события из EmitEventEffect: выполнить действие.

enum Action { SHOW, HIDE, TOGGLE, PLAY_ANIMATION, CALL_METHOD }

## Цель. Пусто = родитель.
@export var target: NodePath
@export_group("По условиям")
@export var show_when: Array[ConditionData] = []
@export_group("По событию")
@export var on_event: StringName
@export var action: Action = Action.SHOW
## Для PLAY_ANIMATION: имя анимации у AnimationPlayer-цели.
## Для CALL_METHOD: имя метода цели (payload события передаётся аргументом).
@export var argument: StringName


func _ready() -> void:
	if Engine.is_editor_hint():
		return
	var bus := Services.bus()
	if bus == null:
		return
	bus.custom_event.connect(_on_event)
	if not show_when.is_empty():
		for sig in [bus.flag_changed, bus.card_gained, bus.inspectable_unlocked,
				bus.inspect_resolved, bus.case_started, bus.case_loaded]:
			sig.connect(_on_state_changed)
		_refresh.call_deferred()


func _on_state_changed(_a = null, _b = null) -> void:
	_refresh()


func _target() -> Node:
	return get_node_or_null(target) if target != NodePath("") else get_parent()


func _refresh() -> void:
	var t := _target()
	var rt := Services.runtime()
	if t == null or rt == null or not ("visible" in t):
		return
	t.visible = ConditionData.all_met(show_when, rt)


func _on_event(event_name: StringName, payload: Dictionary) -> void:
	if event_name != on_event:
		return
	var t := _target()
	if t == null:
		return
	match action:
		Action.SHOW: t.visible = true
		Action.HIDE: t.visible = false
		Action.TOGGLE: t.visible = not t.visible
		Action.PLAY_ANIMATION:
			if t is AnimationPlayer:
				t.play(argument)
		Action.CALL_METHOD:
			if t.has_method(argument):
				t.call(argument, payload)
