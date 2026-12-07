@tool
class_name SuspectData
extends Resource
## Подозреваемый: соперник в допросе и, возможно, в финале.

@export var id: StringName
@export var display_name: String = ""
@export_multiline var description: String = ""
## Портрет за столом допроса. Пусто — берётся sprite или заглушка.
@export var portrait: Texture2D
## 2D-спрайт персонажа в диораме (во весь рост). Пусто — заглушка-силуэт.
@export var sprite: Texture2D
## Цвет заглушки-силуэта, пока нет спрайта.
@export var placeholder_color: Color = Color(0.45, 0.45, 0.55)
## Карта «Персона», выдаётся при знакомстве (первом допросе).
@export var person_card: CardData

@export_group("Допрос")
## Вопросы и ответы (см. SuspectCardData). Обычно базовые: где был,
## что делал, видел ли погибшего — плюс скрытые, которые появляются
## по ходу дела.
@export var hand: Array[SuspectCardData] = []
## Максимум напряжения. -1 = из настроек режима.
@export var max_tension: int = -1
## Реплики (приветствие, реакция на молчание и т.д.).
@export var dialogue: DialogueData

@export_group("Финал")
## Версия событий, которую он отстаивает в финале (по порядку времени).
## У невиновного вся версия — правда. Пусто — движок соберёт версию-заглушку.
@export var story: Array[StoryStatementData] = []


func find_card(card_id: StringName) -> SuspectCardData:
	for c in hand:
		if c != null and c.id == card_id:
			return c
	return null


## id карт Противоречий, которые игрок может получить на его допросе.
func contradiction_ids() -> Array[StringName]:
	var out: Array[StringName] = []
	for c in hand:
		if c != null and c.is_lie() and c.contradiction_card != null:
			out.append(c.contradiction_card.id)
	return out


func has_lies_in_story() -> bool:
	for st in story:
		if st != null and st.is_lie:
			return true
	return false
