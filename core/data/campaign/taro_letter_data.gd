@tool
class_name TaroLetterData
extends Resource
## Письмо-вызов от Таро между делами: насмешка, загадка, намёк на
## следующее дело. Приходит, когда выполнено условие (например, «дело Кена
## завершено»), и ждёт игрока в меню. Письма могут зависеть от находок:
## одно — если нить найдена («Вы заметили мою Башню…»), другое — если нет.

@export var id: StringName
@export var title: String = ""
## Аркан, вложенный в конверт: «0 · Шут».
@export var arcana: String = ""
@export_multiline var text: String = ""
## Когда письмо приходит. Пусто — сразу, в начале кампании.
@export var requires: CampaignRequirement
@export var art: Texture2D
