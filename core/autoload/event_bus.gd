extends Node
## EventBus — шина событий (автозагрузка). Единственное место, через которое
## логика сообщает миру «что-то произошло», а интерфейс/3D/звук подписываются.
##
## Правило низкой связности: системы ИСПУСКАЮТ сигналы, но не знают, кто их
## слушает; интерфейс СЛУШАЕТ сигналы и вызывает методы GameState, но не
## лезет внутрь логики.
##
## Пример подписки:
##     EventBus.card_gained.connect(_on_card_gained)
##
## Скрипт без class_name, чтобы имя EventBus было занято автозагрузкой.
## В тестах создаём отдельный экземпляр: load("res://core/autoload/event_bus.gd").new()

# --- Карты ---------------------------------------------------------------
signal card_gained(card: CardData)
signal card_removed(card: CardData)
signal card_charges_changed(card: CardData, charges_left: int)

# --- Сюжет ---------------------------------------------------------------
signal flag_changed(flag: StringName, value: bool)
signal counter_changed(counter: StringName, value: int)
## Сработал триггер дела (TriggerData) — для звука, отладки, аналитики.
signal trigger_fired(trigger_id: StringName)

# --- Доска выводов, блокнот, Ватсон --------------------------------------
signal deduction_made(deduction: DeductionData)
signal question_opened(question: QuestionData)
signal question_answered(question: QuestionData)
signal watson_advised(text: String)
## Показать текст игроку (результат осмотра, реплика рассказчика).
signal text_shown(text: String)
## Произвольное событие из EmitEventEffect: анимации, звуки, катсцены.
signal custom_event(event_name: StringName, payload: Dictionary)

# --- Таро (сквозной сюжет) -----------------------------------------------
## В деле найдена нить кампании (карта с пометкой campaign_thread).
signal taro_thread_found(thread_id: StringName, card: CardData)
## Игрок вытянул подсказку Таро (text — загадка в текущем режиме).
signal taro_hint_drawn(hint: TaroHintData, text: String)
## Изменилось состояние кампании: дело записано, письмо прочитано,
## откровение раскрыто. Меню и доска Таро перерисовываются.
signal campaign_changed()
signal revelation_found(revelation: RevelationData)

# --- Объекты и локации ----------------------------------------------------
signal inspectable_unlocked(inspectable_id: StringName)
signal inspectable_locked(inspectable_id: StringName)
signal inspectable_reopened(inspectable_id: StringName)
## Новая карта вернула открытому объекту потраченные попытки.
signal inspectable_attempts_restored(inspectable_id: StringName)
signal inspect_resolved(inspectable: InspectableData, result: InspectResult)
signal location_unlocked(location_id: StringName)
signal location_visited(location_id: StringName)

# --- Допрос и финал -------------------------------------------------------
signal suspect_met(suspect_id: StringName)
signal suspect_card_revealed(suspect_id: StringName, card_id: StringName)
signal suspect_card_added(suspect_id: StringName, card_id: StringName)
signal suspect_tension_changed(suspect_id: StringName, tension: int, max_tension: int)
signal suspect_silenced(suspect_id: StringName)
signal suspect_talks_again(suspect_id: StringName)
signal contradiction_found(suspect_id: StringName, card: CardData)
## Реплика персонажа (DialogueLine) прозвучала.
signal line_spoken(speaker_id: StringName, text: String)
## Финал: звено версии обвиняемого сломано.
signal statement_broken(suspect_id: StringName, statement_id: StringName)
## Финал: смена фазы (&"version" — защита рухнула, излагаем свою версию).
signal accusation_phase_changed(phase: StringName)
signal accusation_finished(result: Dictionary)
## Подсказка обучения (HintData) должна появиться на экране.
signal hint_shown(hint: HintData)

# --- Дело ----------------------------------------------------------------
signal case_started(case_data: CaseData)
signal case_loaded(case_data: CaseData)
## Дело проиграно (reason — CaseState.fail_reason).
signal case_lost(reason: String)

# --- Интерфейс и диорама (не логика, а «просьбы» между экранами) ----------
## Курсор/палец над объектом диорамы (null = ни над чем).
signal interactable_hovered(inspectable: InspectableData)
## Игрок выбрал объект диорамы — интерфейс откроет поле слотов.
signal interactable_activated(inspectable: InspectableData)
## Игрок кликнул по персонажу в диораме — начать разговор.
signal character_activated(suspect: SuspectData)
## Диорама повернулась: шаг 0..3 (по 90°).
signal diorama_rotated(step: int)
## Попросить главную сцену показать экран: &"menu", &"deck", &"map",
## &"diorama", &"interrogation", &"accusation". params — что угодно.
signal screen_requested(screen: StringName, params: Dictionary)
