# Как расширять фреймворк

## Новый эффект

Эффект — класс-наследник `EffectData` с методом `_apply`. Пример: «потратить
заряд предмета».

```gdscript
# core/data/effects/drain_charge_effect.gd
@tool
class_name DrainChargeEffect
extends EffectData
## Потратить заряд предмета (например, фонарик сел).

@export var card: CardData


func _apply(runtime: CaseRuntime) -> void:
    var left := runtime.get_charges(card.id)
    if left > 0:
        runtime.state.charges[String(card.id)] = left - 1
        runtime.bus.card_charges_changed.emit(card, left - 1)


func describe() -> String:
    return "Потратить заряд «%s»" % card.title
```

Всё. В инспекторе в списке эффектов рецепта появится `DrainChargeEffect`.

Правила для эффектов:

* Меняйте состояние **только через `runtime`** (его методы или `runtime.state` + сигнал).
* Не трогайте интерфейс и сцены. Нужна реакция мира — пошлите сигнал (`runtime.bus...`).
* Ссылки на объекты/локации/подозреваемых — по id, чтобы не было циклов между файлами.
  Если добавили такую ссылку — добавьте её проверку в `CaseValidator._walk_effects_and_conditions`.

## Новое условие

Наследник `ConditionData` с методом `_check(runtime) -> bool`:

```gdscript
@tool
class_name TensionAtLeastCondition
extends ConditionData

@export var suspect_id: StringName
@export var value: int = 2


func _check(runtime: CaseRuntime) -> bool:
    return runtime.state.get_suspect(suspect_id).tension >= value
```

## Новый режим сложности

Скопируйте `content/modes/normal.tres`, поменяйте значения и `id`, добавьте
путь в `MODE_PRESETS` в `core/autoload/game_state.gd`. Меню покажет его само.

## Новое поле режима

1. Добавьте `@export var ...` в `core/data/modes/mode_settings.gd`.
2. Прочитайте его в нужной системе: `runtime.mode.<поле>`.
3. Пропишите значения в `normal.tres` и `sherlock.tres`.

## Новый сигнал

Добавьте `signal` в `core/autoload/event_bus.gd` и испускайте его из `CaseRuntime`
или сессии. Интерфейс подписывается сам.

## Новый экран

Скрипт с `extends Control` и методом `enter(params: Dictionary)`, строка в
`SCREENS` в `ui/screens/main.gd`. Переход: `EventBus.screen_requested.emit(&"имя", {...})`.

## Новые правила мини-игры, допроса, финала

| Что | Где |
| --- | --- |
| Выбор рецепта | `core/runtime/recipe_resolver.gd` |
| Попытки, идемпотентность, заряды, повторное открытие | `CaseRuntime.try_inspect`, `CaseRuntime._check_reopen` |
| Вопросы, уточнения, оспаривание ответа | `InterrogationSession.ask / challenge / follow_ups` |
| Молчание и пробуждение | `CaseRuntime._check_unsilence` |
| Версия обвиняемого, отступления, суд | `AccusationSession.attack`, `DuelRules.breaks_statement` |
| Ваша версия: 4 из 4, 3 из 4 | `AccusationSession.present`, `DuelRules.count_correct` |
| Какие карты подходят к пункту версии | `DuelRules.link_accepts_type` |

Меняя правила, сначала поправьте или добавьте тест.

## Тесты

Свой мини-фреймворк без плагинов: `tests/test_case.gd`.

```bash
godot --headless -s res://tests/run_tests.gd
```

* Новый файл `tests/test_<что-то>.gd`, `extends TestCase`, методы `test_*`.
* `before_each()` — подготовка перед каждым тестом.
* `check(условие, "сообщение")`, `check_eq(факт, ожидание, "сообщение")`.
* `TestFixtures` (`tests/fixtures.gd`) — маленькое дело «Камин», собранное кодом.
* `tests/test_demo_case.gd` и `tests/test_ken_case.gd` — проверяют дела
  валидатором и проходят их целиком до признания. Сделайте такой же тест для
  каждого настоящего дела: так поломка в правилах сразу покажет, какое дело
  стало нерешаемым.

Дымовой тест всех экранов:

```bash
godot --headless res://tests/smoke.tscn
# со скриншотами в user://smoke/ (нужен экран)
godot res://tests/smoke.tscn -- --shots
```

## Сохранения

`GameState.save_game()` пишет в `user://save_slot_1.json`: путь к делу, путь к
режиму и `CaseState.to_dict()`. Если меняете состав `CaseState`, увеличьте
`CaseState.VERSION` и обработайте старые сохранения в `from_dict`.

Кампания (сквозной сюжет с Таро) сохраняется отдельно: `GameState.save_campaign()`
пишет `CampaignState` в `user://campaign.json` после каждого завершённого дела.
Дымовой тест пишет её в `user://smoke/campaign.json`, чтобы не трогать прогресс.

## Генераторы дел

`tools/generate_demo_case.gd` (обучение) и `tools/generate_ken_case.gd` (дело
Кена) собирают дела кодом и **перезаписывают** свои папки в `content/cases/`.
Общие помощники — `tools/case_builder.gd`: `card()`, `inspectable()`,
`recipe()`, `qa()` (вопрос/ответ), `stmt()` (звено версии), `suspect()`,
`answer()`. Комнаты-заглушки строит `DioramaBuilder` (`diorama/diorama_builder.gd`) —
им же пользуется загрузчик дел из JSON.

```bash
godot --headless -s res://tools/generate_demo_case.gd
godot --headless -s res://tools/generate_ken_case.gd
```

## Почему так, а не иначе

| Решение | Почему |
| --- | --- |
| Эффекты и условия — маленькие ресурсы | Рецепт может сделать несколько вещей сразу, новый вид добавляется одним классом. |
| Состояние отдельно от данных | Godot делит один `.tres` между всеми, менять его в игре нельзя. |
| Сигналы через EventBus | Логика не знает об интерфейсе, интерфейс можно заменить целиком. |
| Ссылки «вбок» по id | Godot плохо загружает файлы, ссылающиеся друг на друга по кругу. |
| `Services` вместо прямого `EventBus` в @tool-скриптах | В редакторе и в `godot -s` автозагрузок нет, скрипт не скомпилируется. |
| Свой тест-раннер, а не GUT | Без зависимостей; при желании тесты легко перенести в GUT/gdUnit4. |
