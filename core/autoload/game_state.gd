extends Node
## GameState — автозагрузка. Хранит текущее дело (CaseRuntime) и выбранный
## режим, умеет начинать дело, сохранять и загружать.
##
## Интерфейс обращается к логике так:
##     GameState.runtime.try_inspect(inspectable, cards)
##     GameState.runtime.get_hand()
## и слушает EventBus.

const SAVE_PATH := "user://save_slot_1.json"
## Кампания (сквозной сюжет с Таро): данные и сохранение. Нет файла
## кампании — игра работает как набор отдельных дел.
const CAMPAIGN_PATH := CampaignData.DEFAULT_PATH
const CAMPAIGN_SAVE_PATH := "user://campaign.json"

## Папка с делами: каждое дело — подпапка с файлом case.tres.
const CASES_DIR := "res://content/cases/"

const MODE_PRESETS := {
	&"normal": "res://content/modes/normal.tres",
	&"sherlock": "res://content/modes/sherlock.tres",
}

var runtime: CaseRuntime
## Выбранный режим (до начала дела).
var mode: ModeSettings
## Текущее дело (до начала дела — для подготовки колоды).
var case_data: CaseData
## Текущая локация (для экрана диорамы и допросов).
var current_location: LocationData
## Кампания: null, если файла кампании нет.
var campaign: CampaignRuntime
## Куда сохранять кампанию (тесты подменяют, чтобы не трогать прогресс игрока).
var campaign_save_path := CAMPAIGN_SAVE_PATH


func _ready() -> void:
	mode = load(MODE_PRESETS[&"normal"])
	load_campaign()
	EventBus.accusation_finished.connect(_on_case_finished)
	# Тупик проигрывает дело без финала — кампания тоже должна это узнать.
	EventBus.case_lost.connect(func(_reason): _on_case_finished({}))


# --- Кампания -------------------------------------------------------------

## Загрузить кампанию и её сохранение (если есть).
func load_campaign(data_path: String = CAMPAIGN_PATH, save_path: String = CAMPAIGN_SAVE_PATH) -> void:
	campaign = null
	campaign_save_path = save_path
	if not ResourceLoader.exists(data_path):
		return
	var data := load(data_path) as CampaignData
	if data == null:
		return
	var st := CampaignRuntime.load_state(save_path)
	if st != null and st.campaign_id != "" and st.campaign_id != String(data.id):
		st = null # сохранение от другой кампании
	campaign = CampaignRuntime.new(data, EventBus, st)


func save_campaign() -> void:
	if campaign != null:
		campaign.save(campaign_save_path)


## Открыто ли дело в меню (главы кампании). Без кампании — всегда.
func is_case_unlocked(c: CaseData) -> bool:
	return campaign == null or c == null or campaign.is_case_unlocked(c.id)


## Дело получило исход — кампания забирает находки и сохраняется.
func _on_case_finished(_result: Dictionary) -> void:
	if campaign == null or runtime == null or runtime.state.case_outcome == "":
		return
	campaign.record_case(runtime.state)
	save_campaign()


## Все дела из CASES_DIR (папка с case.tres или case.json): сначала
## обучающие, потом по названию.
## Новое дело появится в меню само — достаточно положить его папку.
func list_cases() -> Array[CaseData]:
	var out: Array[CaseData] = []
	for d in DirAccess.get_directories_at(CASES_DIR):
		var path := CASES_DIR.path_join(d).path_join("case.tres")
		var json_path := CASES_DIR.path_join(d).path_join("case.json")
		if ResourceLoader.exists(path):
			var c := load(path) as CaseData
			if c != null:
				out.append(c)
		elif FileAccess.file_exists(json_path):
			var c := _load_json_case(json_path)
			if c != null:
				out.append(c)
	out.sort_custom(func(a, b):
		if a.is_tutorial != b.is_tutorial:
			return a.is_tutorial
		return a.title < b.title)
	return out


## Дело из case.json (формат редактора дел, core/io/case_json.gd).
## Кодек загружается по пути, чтобы игра собиралась и без него.
func _load_json_case(path: String) -> CaseData:
	const CODEC := "res://core/io/case_json.gd"
	if not ResourceLoader.exists(CODEC):
		push_warning("Нашлось %s, но нет загрузчика JSON (%s)." % [path, CODEC])
		return null
	var r = load(CODEC).load_file(path)
	if r.ok():
		return r.case_data
	push_error(r.report())
	return null


func has_case() -> bool:
	return runtime != null


func select_mode(mode_id: StringName) -> void:
	mode = load(MODE_PRESETS[mode_id])


func select_case(p_case: CaseData) -> void:
	case_data = p_case


## Начать дело с выбранной колодой.
func start_case(deck: Array[CardData]) -> void:
	runtime = CaseRuntime.new(case_data, mode, EventBus)
	runtime.start_new(deck, campaign.facts_snapshot() if campaign != null else {})


func save_game(path: String = SAVE_PATH) -> bool:
	if runtime == null:
		return false
	var data := {
		# Дело из case.json не имеет resource_path — берём путь к файлу,
		# который CaseJson.load_file кладёт в meta source_path.
		"case_path": case_data.resource_path if case_data.resource_path != "" else str(case_data.get_meta(&"source_path", "")),
		"mode_path": mode.resource_path,
		"state": runtime.state.to_dict(),
	}
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		push_error("Не удалось сохранить: %s" % FileAccess.get_open_error())
		return false
	f.store_string(JSON.stringify(data, "\t"))
	return true


func has_save(path: String = SAVE_PATH) -> bool:
	return FileAccess.file_exists(path)


func load_game(path: String = SAVE_PATH) -> bool:
	if not FileAccess.file_exists(path):
		return false
	var parsed = JSON.parse_string(FileAccess.get_file_as_string(path))
	if typeof(parsed) != TYPE_DICTIONARY:
		return false
	var case_path: String = parsed.get("case_path", "")
	case_data = _load_json_case(case_path) if case_path.ends_with(".json") else load(case_path) as CaseData
	if case_data == null:
		push_error("Не удалось загрузить дело сохранения: %s" % case_path)
		return false
	mode = load(parsed["mode_path"])
	runtime = CaseRuntime.new(case_data, mode, EventBus, CaseState.from_dict(parsed["state"]))
	EventBus.case_loaded.emit(case_data)
	return true
