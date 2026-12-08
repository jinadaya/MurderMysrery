@tool
class_name CaseData
extends Resource
## Дело целиком: брифинг, локации, подозреваемые, карты, верный ответ.
## Это «точка входа» сценария: GameState.start_case(case, mode, deck).

@export var id: StringName
@export var title: String = ""
@export_multiline var briefing: String = ""
@export_multiline var briefing_vague: String = ""

@export_group("Мир")
@export var locations: Array[LocationData] = []
@export var suspects: Array[SuspectData] = []
## Картинка карты местности. Пусто — заглушка.
@export var map_texture: Texture2D

@export_group("Карты")
## Пул действий для мини-игры со слотами (Обыскать, Изучить следы...).
## В колоду не входят и всегда доступны.
@export var action_cards: Array[CardData] = []
## Предметы и знания, из которых игрок собирает колоду перед делом.
@export var deck_pool: Array[CardData] = []
## Карты, которые игрок получает в начале дела без выбора.
@export var starting_cards: Array[CardData] = []
## Флаги, установленные в начале дела.
@export var starting_flags: Array[StringName] = []

@export_group("Финал")
## Кто убийца. Пусто = убийцы нет (несчастный случай, самоубийство):
## тогда верный финал — закрыть дело без обвиняемого и переспорить судью.
@export var culprit: SuspectData
## Судья — соперник, если игрок закрывает дело без обвиняемого. Его
## story — официальная версия («Это убийство»), которую игрок ломает;
## dialogue — реплики (поводы accused / confess / acquitted / deflect).
## Пусто — судья по умолчанию.
@export var judge: SuspectData
## Верные карты для пунктов вашей версии: мотив, место, время, орудие
## (по правилу «двух путей» — минимум по 2 карты на пункт, кроме места).
@export var solution: Array[ChainLinkAnswer] = []

@export_group("Сюжет")
## Триггеры: «когда случилось событие и выполнены условия — выполнить
## эффекты». Сюжетные повороты без кода (см. TriggerData).
@export var triggers: Array[TriggerData] = []
## Доска выводов: какие пары карт рождают карту-вывод (см. DeductionData).
@export var deductions: Array[DeductionData] = []
## Своя сцена доски выводов (корень — CardTable, места — узлы CardSpot).
## Пусто — res://ui/table/default_board.tscn.
@export var board_scene: PackedScene
## Блокнот: вопросы, которые появляются и закрываются по ходу дела.
@export var questions: Array[QuestionData] = []

@export_group("Таро")
## Подсказки Таро: игрок «тянет карту», злодей отвечает загадкой
## (см. TaroHintData). Пусто — кнопки «Карта Таро» в деле нет.
## Сами карты-арканы, которые Таро оставил на месте, — обычные карты
## типа «Аркан» с пометкой «нить кампании».
@export var taro_hints: Array[TaroHintData] = []

@export_group("Обучение")
## Отметка «это обучающее дело» (меню показывает его первым).
@export var is_tutorial: bool = false
## Подсказки, всплывающие по ходу дела (см. HintData).
@export var hints: Array[HintData] = []

## Кэш id -> CardData. Строится лениво в get_card().
var _card_index: Dictionary = {}


func get_briefing(mode: ModeSettings) -> String:
	return mode.pick_text(briefing, briefing_vague) if mode else briefing


func find_location(loc_id: StringName) -> LocationData:
	for l in locations:
		if l != null and l.id == loc_id:
			return l
	return null


func find_suspect(s_id: StringName) -> SuspectData:
	for s in suspects:
		if s != null and s.id == s_id:
			return s
	return null


func find_inspectable(i_id: StringName) -> InspectableData:
	for l in locations:
		if l == null:
			continue
		for i in l.inspectables:
			if i != null and i.id == i_id:
				return i
	return null


func find_taro_hint(h_id: StringName) -> TaroHintData:
	for h in taro_hints:
		if h != null and h.id == h_id:
			return h
	return null


## Карты дела, помеченные как нити кампании.
func campaign_thread_cards() -> Array[CardData]:
	var out: Array[CardData] = []
	for c in all_cards():
		if c.is_campaign_thread():
			out.append(c)
	return out


func answer_for(link: GameTypes.ChainLink) -> ChainLinkAnswer:
	for a in solution:
		if a != null and a.link == link:
			return a
	return null


## Найти карту по id среди ВСЕХ карт дела, где бы они ни были упомянуты
## (в эффектах рецептов, в руках подозреваемых, в пуле...).
func get_card(card_id: StringName) -> CardData:
	if _card_index.is_empty():
		rebuild_card_index()
	return _card_index.get(card_id)


func all_cards() -> Array[CardData]:
	if _card_index.is_empty():
		rebuild_card_index()
	var out: Array[CardData] = []
	for c in _card_index.values():
		out.append(c)
	return out


## Обходит граф ресурсов дела и собирает все CardData. Благодаря этому
## не нужно вручную регистрировать каждую карту: достаточно, чтобы она
## где-то упоминалась.
func rebuild_card_index() -> void:
	_card_index.clear()
	var seen := {}
	_collect(self, seen)


func _collect(res: Resource, seen: Dictionary) -> void:
	if res == null or seen.has(res):
		return
	seen[res] = true
	if res is CardData:
		var c := res as CardData
		if c.id != &"":
			if _card_index.has(c.id) and _card_index[c.id] != c:
				push_warning("CaseData: две разные карты с одинаковым id '%s'" % c.id)
			_card_index[c.id] = c
		# Карты, которые приходят вместе с этой (карты времени), — тоже карты дела.
		for extra in c.reveals:
			_collect(extra, seen)
		return
	if res is PackedScene or res is Texture or res is Script:
		return
	for p in res.get_property_list():
		if not (p.usage & PROPERTY_USAGE_STORAGE):
			continue
		var v = res.get(p.name)
		if v is Resource:
			_collect(v, seen)
		elif v is Array:
			for item in v:
				if item is Resource:
					_collect(item, seen)
