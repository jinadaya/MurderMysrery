class_name DeductionResult
extends RefCounted
## Результат попытки связать две карты на доске выводов (CaseRuntime.try_deduce).

enum Outcome {
	SUCCESS, ## Вывод сделан, получена карта-вывод.
	REPEAT,  ## Эту пару уже связывали (или вывод уже сделан) — ничего не тратится.
	CLOSE,   ## Мимо, но одна из карт участвует в несделанном выводе (только в режимах с подсказками).
	WRONG,   ## Карты не связаны.
	INVALID, ## Не те карты (одна и та же, нет в руке, действие…).
}

var outcome: Outcome = Outcome.WRONG
var deduction: DeductionData
var texts: Array[String] = []
var gained: Array[CardData] = []


func is_success() -> bool:
	return outcome == Outcome.SUCCESS
