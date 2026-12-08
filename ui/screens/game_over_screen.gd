extends Control
## Экран проигрыша: дело провалено. Показываем причину, но НЕ разгадку
## (кто убийца, что было на самом деле) — чтобы дело можно было перепройти.

func enter(_params: Dictionary) -> void:
	var rt := GameState.runtime
	var bg := ColorRect.new()
	bg.color = Color(0.07, 0.03, 0.04)
	add_child(UI.full_rect(bg))
	var center := CenterContainer.new()
	add_child(UI.full_rect(center))
	var p := UI.panel(Color(0.14, 0.08, 0.09, 0.96), 12)
	p.custom_minimum_size = Vector2(640, 0)
	center.add_child(p)
	var v := UI.vbox(16)
	p.add_child(v)
	var title := UI.label("Дело провалено", 34)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_color_override("font_color", Color(0.95, 0.55, 0.5))
	v.add_child(title)
	v.add_child(_centered(UI.label("«%s»" % rt.case_data.title, 18)))
	var reason := UI.label(CaseRuntime.fail_reason_text(rt.state.fail_reason), 18, true)
	reason.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(reason)
	var tip := UI.label("Разгадку мы не раскрываем — попробуйте ещё раз. Можно взять другую колоду и пойти другим путём.", 15, true)
	tip.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tip.modulate.a = 0.7
	v.add_child(tip)
	var row := UI.hbox(12)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_child(UI.button("Начать дело заново", _restart, 260))
	row.add_child(UI.button("В меню", func(): EventBus.screen_requested.emit(&"menu", {}), 160))
	v.add_child(row)


static func _centered(l: Label) -> Label:
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return l


## То же дело с нуля: снова выбор колоды.
func _restart() -> void:
	GameState.select_case(GameState.runtime.case_data)
	EventBus.screen_requested.emit(&"deck", {})
