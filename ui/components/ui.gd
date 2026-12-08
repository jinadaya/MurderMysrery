class_name UI
extends RefCounted
## Мелкие помощники для сборки интерфейса кодом. Экраны-прототипы собраны
## кодом, чтобы их было легко менять; для финальной графики заменяйте их
## сценами, а внешний вид настраивайте через тему ui/theme/main_theme.tres.

const TYPE_COLORS := {
	GameTypes.CardType.ACTION: Color("#5b6b8c"),
	GameTypes.CardType.ITEM: Color("#7a6a3a"),
	GameTypes.CardType.KNOWLEDGE: Color("#3d6b5a"),
	GameTypes.CardType.EVIDENCE: Color("#8a3b3b"),
	GameTypes.CardType.TESTIMONY: Color("#6b4a7a"),
	GameTypes.CardType.CONTRADICTION: Color("#b0502a"),
	GameTypes.CardType.PERSON: Color("#44617a"),
	GameTypes.CardType.PLACE: Color("#4f6b35"),
	GameTypes.CardType.DEDUCTION: Color("#2f7d86"),
	GameTypes.CardType.TAROT: Color("#5a2a6e"),
	GameTypes.CardType.TIME: Color("#3a4f7a"),
}


static func label(text: String, size := 18, wrap := false) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	if wrap:
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return l


## Цвет **ключевых слов** в текстах на тёмном фоне.
const KEYWORD_COLOR := "#ffcf6e"
## То же на светлом фоне (бумага, карточки ответов): тёмно-красный,
## чтобы жёлтое не сливалось с жёлтым.
const KEYWORD_COLOR_LIGHT := "#9c2a10"
## Цвет ссылок-уточнений: на тёмном фоне и на светлом.
const LINK_COLOR := "#8fd0ff"
const LINK_COLOR_LIGHT := "#1b4f9c"

static var _bold_re: RegEx


## Текст автора -> BBCode: **слово** становится жирным и цветным.
## Так игрок видит подсказки, какие слова важны.
## light = текст на светлом фоне (другой, тёмный цвет ключевых слов).
static func markup(text: String, light := false) -> String:
	if _bold_re == null:
		_bold_re = RegEx.create_from_string("\\*\\*(.+?)\\*\\*")
	return _bold_re.sub(text, "[b][color=%s]$1[/color][/b]" % (KEYWORD_COLOR_LIGHT if light else KEYWORD_COLOR), true)


## Как markup(), но **слова** из links (слово в нижнем регистре -> id)
## становятся ссылками [url=id]: по нажатию RichTextLabel шлёт meta_clicked(id).
static func markup_links(text: String, links: Dictionary, light := false) -> String:
	if _bold_re == null:
		markup("")
	var out := ""
	var pos := 0
	for m in _bold_re.search_all(text):
		out += text.substr(pos, m.get_start() - pos)
		var word := m.get_string(1)
		var key := word.to_lower()
		if links.has(key):
			out += "[url=%s][b][color=%s][u]%s[/u][/color][/b][/url]" % [links[key], LINK_COLOR_LIGHT if light else LINK_COLOR, word]
		else:
			out += "[b][color=%s]%s[/color][/b]" % [KEYWORD_COLOR_LIGHT if light else KEYWORD_COLOR, word]
		pos = m.get_end()
	return out + text.substr(pos)


## Текст автора без разметки — для обычных Label и всплывающих подсказок.
static func plain(text: String) -> String:
	return text.replace("**", "")


static func rich(text: String = "") -> RichTextLabel:
	var r := RichTextLabel.new()
	r.bbcode_enabled = true
	r.fit_content = true
	r.scroll_active = false
	r.text = text
	return r


## Кнопка с минимальным размером под палец (48 px).
static func button(text: String, on_pressed: Callable = Callable(), min_w := 0) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(min_w, 48)
	if on_pressed.is_valid():
		b.pressed.connect(on_pressed)
	return b


static func vbox(sep := 8) -> VBoxContainer:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", sep)
	return v


static func hbox(sep := 8) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", sep)
	return h


static func margin(m := 16) -> MarginContainer:
	var c := MarginContainer.new()
	for side in ["left", "right", "top", "bottom"]:
		c.add_theme_constant_override("margin_" + side, m)
	return c


static func panel(color := Color(0.1, 0.09, 0.12, 0.92), radius := 10) -> PanelContainer:
	var p := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = color
	sb.set_corner_radius_all(radius)
	sb.set_content_margin_all(12)
	p.add_theme_stylebox_override("panel", sb)
	return p


static func full_rect(c: Control) -> Control:
	c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	return c


static func clear(node: Node) -> void:
	for c in node.get_children():
		c.queue_free()


static func type_color(t: int) -> Color:
	return TYPE_COLORS.get(t, Color(0.3, 0.3, 0.3))
