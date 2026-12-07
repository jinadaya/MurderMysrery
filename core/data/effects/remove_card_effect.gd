@tool
class_name RemoveCardEffect
extends EffectData
## Забрать карту у игрока.

@export var card: CardData


func _apply(runtime: CaseRuntime) -> void:
	if card != null:
		runtime.remove_card(card.id)


func describe() -> String:
	return "Забрать карту «%s»" % (card.title if card else "?")
