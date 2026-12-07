@tool
class_name GiveCardEffect
extends EffectData
## Дать игроку карту (улику, показание, предмет...).

@export var card: CardData


func _apply(runtime: CaseRuntime) -> void:
	if card != null:
		runtime.give_card(card)


func describe() -> String:
	return "Дать карту «%s»" % (card.title if card else "?")
