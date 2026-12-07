@tool
class_name HasCardCondition
extends ConditionData
## У игрока есть карта (конкретная или любая с тегом).

@export var card: CardData
## Если card пусто — достаточно любой карты с этим тегом.
@export var tag: StringName


func _check(runtime: CaseRuntime) -> bool:
	if card != null:
		return runtime.has_card(card.id)
	if tag != &"":
		for c in runtime.get_hand():
			if c.has_tag(tag):
				return true
	return false
