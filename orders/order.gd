class_name WorkOrder
extends Resource

const Task = preload("res://orders/task.gd")

@export var title := ""
@export var customer := ""
@export_multiline var description := ""
@export_range(0, 1000000, 1, "or_greater") var reward := 0
## Задания можно создать здесь или перетащить из orders/tasks.
@export var tasks: Array[Task] = []
