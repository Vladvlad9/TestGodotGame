class_name OrderTask
extends Resource

const Definition = preload("res://items/item_data.gd")

enum Kind { INVENTORY, PACK, READ, OPEN, INSPECT, USE }

@export var title := ""
## Для первых двух типов учитывается текущее содержимое. Для действий — разные экземпляры.
@export_enum("В инвентаре", "В контейнере", "Прочитать", "Открыть", "Осмотреть", "Использовать")
var kind: int = Kind.INVENTORY
## Перетащите ресурс из items/data. Сравнение по Item ID.
@export var item: Definition
@export_range(1, 999) var quantity := 1
## Только для «В контейнере». Путь от корня уровня до предмета, например Chest.
@export var container_path: NodePath
@export var optional := false
## Доплата за выполненное необязательное задание.
@export_range(0, 1000000, 1, "or_greater") var bonus := 0
