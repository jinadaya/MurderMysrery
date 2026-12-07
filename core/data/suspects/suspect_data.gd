@tool
class_name SuspectData
extends Resource
## Подозреваемый: соперник в допросе и, возможно, в финале.

@export var id: StringName
@export var display_name: String = ""
@export_multiline var description: String = ""
## 2D-спрайт за столом. Пусто — заглушка.
@export var portrait: Texture2D
## Карта «Персона», выдаётся при знакомстве (первом допросе).
@export var person_card: CardData

@export_group("Допрос")
## Рука подозреваемого: 4–6 карт Факт/Ложь/Алиби.
@export var hand: Array[SuspectCardData] = []
## Максимум напряжения. -1 = из настроек режима.
@export var max_tension: int = -1
## Реплики (приветствие, реакция на молчание и т.д.).
@export var dialogue: DialogueData

@export_group("Финал")
## Набор защит в финальной дуэли.
@export var refutations: Array[RefutationData] = []
## Самообладание в финале. -1 = из настроек режима.
@export var composure: int = -1


func find_card(card_id: StringName) -> SuspectCardData:
	for c in hand:
		if c != null and c.id == card_id:
			return c
	return null


func all_tags() -> Array[StringName]:
	var out: Array[StringName] = []
	for c in hand:
		if c == null:
			continue
		for t in c.tags:
			if not out.has(t):
				out.append(t)
	return out


func refutations_for(link: GameTypes.ChainLink) -> Array[RefutationData]:
	var out: Array[RefutationData] = []
	for r in refutations:
		if r != null and r.link == link:
			out.append(r)
	return out
