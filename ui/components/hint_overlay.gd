class_name HintOverlay
extends CanvasLayer
## Подсказки обучения поверх всех экранов. Переводит события EventBus в
## «поводы» (см. HintData) и показывает подсказки дела по очереди.
## Подсказка — карточка по центру экрана поверх затемнения; игра ждёт,
## пока игрок нажмёт «Понятно» (так подсказку невозможно пропустить).

var _queue: Array[HintData] = []
var _panel: PanelContainer
var _dim: ColorRect
var _title: Label
var _text: Label


func _ready() -> void:
	layer = 10
	var root := Control.new()
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(UI.full_rect(root))
	_dim = ColorRect.new()
	_dim.color = Color(0, 0, 0, 0.45)
	_dim.mouse_filter = Control.MOUSE_FILTER_STOP
	_dim.visible = false
	root.add_child(UI.full_rect(_dim))
	var center := CenterContainer.new()
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(UI.full_rect(center))
	_panel = UI.panel(Color(0.16, 0.13, 0.06, 0.97), 12)
	_panel.custom_minimum_size = Vector2(520, 0)
	_panel.visible = false
	center.add_child(_panel)
	var v := UI.vbox(8)
	_panel.add_child(v)
	_title = UI.label("", 20)
	_title.add_theme_color_override("font_color", Color(1, 0.85, 0.4))
	_text = UI.label("", 16, true)
	v.add_child(_title)
	v.add_child(_text)
	var ok := UI.button("Понятно", _next, 140)
	ok.size_flags_horizontal = Control.SIZE_SHRINK_END
	v.add_child(ok)

	EventBus.hint_shown.connect(_on_hint)
	EventBus.case_started.connect(func(_c): _t("case_started"))
	EventBus.screen_requested.connect(_on_screen)
	EventBus.location_visited.connect(func(id): _t("location_entered:%s" % id))
	EventBus.diorama_rotated.connect(func(_s): _t("rotated"))
	EventBus.interactable_activated.connect(func(i): _t("inspect_opened:%s" % i.id))
	EventBus.inspect_resolved.connect(_on_inspect)
	EventBus.inspectable_locked.connect(func(id): _t("object_locked:%s" % id))
	EventBus.inspectable_reopened.connect(func(id): _t("object_reopened:%s" % id))
	EventBus.inspectable_unlocked.connect(func(id): _t("object_unlocked:%s" % id))
	EventBus.card_gained.connect(_on_card)
	EventBus.card_charges_changed.connect(_on_charges)
	EventBus.character_activated.connect(func(s): _t("talk_started:%s" % s.id))
	EventBus.suspect_card_revealed.connect(_on_revealed)
	EventBus.suspect_tension_changed.connect(func(_s, _t2, _m): _t("suspect_miss"))
	EventBus.suspect_silenced.connect(func(_s): _t("suspect_silenced"))
	EventBus.contradiction_found.connect(func(_s, _c): _t("contradiction"))
	EventBus.location_unlocked.connect(func(id): _t("location_unlocked:%s" % id))
	EventBus.suspect_card_added.connect(func(s, _c): _t("suspect_card_added:%s" % s))
	EventBus.statement_broken.connect(func(_s, _st): _t("statement_broken"))
	EventBus.accusation_phase_changed.connect(func(ph): _t("accusation_%s" % ph))


## Отправить повод в текущее дело (если оно есть).
func _t(trigger: String) -> void:
	if GameState.runtime != null:
		GameState.runtime.trigger_hint(StringName(trigger))


func _on_screen(screen: StringName, params: Dictionary) -> void:
	# Новый экран — старые подсказки уже не к месту.
	_queue.clear()
	_panel.visible = false
	_dim.visible = false
	var scr := String(screen)
	if screen == &"accusation" and params.get("judge", false):
		scr = "judge"
	# После смены экрана, чтобы подсказка легла поверх нового.
	_t.call_deferred("screen:" + scr)
	if screen == &"accusation":
		_t.call_deferred("judge_started" if scr == "judge" else "accusation_started")


func _on_revealed(suspect_id: StringName, card_id: StringName) -> void:
	# Вступительное заявление открывается само — это ещё не заслуга игрока.
	var rt := GameState.runtime
	var s := rt.case_data.find_suspect(suspect_id) if rt else null
	var sc := s.find_card(card_id) if s else null
	if sc != null and not sc.is_opening():
		_t("suspect_revealed")


func _on_charges(_c: CardData, n: int) -> void:
	if n == 0:
		_t("charges_empty")


func _on_inspect(_insp: InspectableData, res: InspectResult) -> void:
	_t("inspect_" + String(InspectResult.Outcome.keys()[res.outcome]).to_lower())


func _on_card(card: CardData) -> void:
	_t("card_gained:%s" % card.id)
	_t("card_gained:%s" % String(GameTypes.CardType.keys()[card.type]).to_lower())


func _on_hint(h: HintData) -> void:
	_queue.append(h)
	if not _panel.visible:
		_show_next()


func _show_next() -> void:
	if _queue.is_empty():
		_panel.visible = false
		_dim.visible = false
		return
	var h: HintData = _queue.pop_front()
	_title.text = h.title if h.title != "" else "Подсказка"
	_text.text = h.text
	_panel.visible = true
	_dim.visible = true


func _next() -> void:
	_show_next()


## Закрыть все подсказки (для тестов).
func dismiss_all() -> void:
	_queue.clear()
	_panel.visible = false
	_dim.visible = false


## Для тестов и отладки: открыта ли сейчас подсказка.
func current_text() -> String:
	return _text.text if _panel.visible else ""
