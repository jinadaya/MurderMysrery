@tool
class_name SlotDefinition
extends Resource
## Описание одного слота объекта: какую карту он ждёт и как подписан.

@export var kind: GameTypes.SlotKind = GameTypes.SlotKind.ACTION
## Подпись слота. Пусто — подставится название вида («Действие»...).
@export var label: String = ""


func get_label() -> String:
	return label if label != "" else GameTypes.slot_kind_name(kind)


func accepts(card: CardData) -> bool:
	return card != null and GameTypes.slot_accepts(kind, card.type)


static func make(k: GameTypes.SlotKind, l: String = "") -> SlotDefinition:
	var s := SlotDefinition.new()
	s.kind = k
	s.label = l
	return s
