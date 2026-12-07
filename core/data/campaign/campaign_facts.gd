class_name CampaignFacts
extends RefCounted
## Словарь «фактов кампании». Факт — строка, которая либо есть, либо нет.
## Кампания и дела обмениваются только фактами, поэтому они не знают
## друг о друге ничего, кроме этих строк (низкая связность).
##
##   won:<id дела>       дело раскрыто (исход «won»)
##   done:<id дела>      дело завершено с любым исходом
##   thread:<id нити>    найдена нить Таро (карта с пометкой «нить кампании»)
##   revelation:<id>     раскрыто откровение на доске Таро
##   letter:<id>         прочитано письмо Таро
##   taro_leads          Таро впереди по счёту партии (вычисляется)
##   <любое слово>       факт, записанный делом (SetCampaignFactEffect)

const WON := "won:"
const DONE := "done:"
const THREAD := "thread:"
const REVELATION := "revelation:"
const LETTER := "letter:"
const TARO_LEADS := "taro_leads"

const PREFIXES := [WON, DONE, THREAD, REVELATION, LETTER]


static func won(case_id) -> String:
	return WON + String(case_id)


static func done(case_id) -> String:
	return DONE + String(case_id)


static func thread(thread_id) -> String:
	return THREAD + String(thread_id)


static func revelation(rev_id) -> String:
	return REVELATION + String(rev_id)


static func letter(letter_id) -> String:
	return LETTER + String(letter_id)


## Сколько фактов с приставкой (например, сколько нитей найдено).
static func count(facts: Dictionary, prefix: String) -> int:
	var n := 0
	for k in facts:
		if String(k).begins_with(prefix):
			n += 1
	return n


## Факт со служебной приставкой (won:, thread:...) или вычисляемый.
static func is_builtin(fact: String) -> bool:
	if fact == TARO_LEADS:
		return true
	for p in PREFIXES:
		if fact.begins_with(p):
			return true
	return false
