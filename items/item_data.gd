@tool
class_name ItemData
extends Resource

## Уникальный код типа предмета. У замка Required ID должен совпасть с кодом ключа.
@export var item_id := ""
@export var item_name := "Предмет"
@export_multiline var description := "Обычный предмет."
@export var icon: Texture2D
@export_range(0.01, 1000, 0.01, "or_greater", "suffix:kg") var weight_kg := 1.0:
	set(value):
		weight_kg = maxf(value, 0.01)
		emit_changed()
@export_range(0, 100000, 1, "or_greater") var price := 0
@export_flags("Взять в руку", "Открыть", "Перемещать", "Включить", "Использовать", "Прочитать", "Осмотреть", "Подобрать", "Употребить", "Сесть", "Установить", "Наполнить", "Поговорить")
var actions: int = 1

@export_group("Свойства")
@export_enum("Прочее", "Посуда", "Ключи", "Мебель", "Электроника", "Документы", "Еда", "Инструменты", "Ресурсы") var category: String = "Прочее"
@export_enum("Обычный", "Необычный", "Редкий", "Эпический", "Легендарный") var rarity: String = "Обычный"
## Предел одинаковых предметов в одной ячейке инвентаря.
@export_range(1, 999) var max_stack := 1
## Ноль отключает износ. Текущая прочность своя у каждого экземпляра.
@export_range(0, 10000) var max_durability := 0
@export var can_sell := true
## Запрещает бросок и выбрасывание из инвентаря. Поставить на место можно всегда.
@export var can_drop := true

@export_group("Контейнер")
## Добавляет открытие хранилища. Для замка отметьте «Установить» и задайте Required ID.
@export var is_container := false
@export_range(1, 36) var container_slots := 18
@export_range(0.1, 500, 0.1, "or_greater", "suffix:kg") var container_max_weight := 50.0

@export_group("Звуки")
@export var pickup_sound: AudioStream
@export var drop_sound: AudioStream
@export var use_sound: AudioStream

@export_group("Модель")
@export var model: PackedScene:
	set(value):
		model = value
		emit_changed()
## Самая длинная сторона модели в метрах.
@export_range(0.05, 2.0, 0.01, "or_greater", "suffix:m") var model_size := 0.4:
	set(value):
		model_size = maxf(0.05, value)
		emit_changed()
## Цвет и текстура куба при отсутствии модели.
@export var color := Color("ef6441"):
	set(value):
		color = value
		emit_changed()
@export var texture: Texture2D:
	set(value):
		texture = value
		emit_changed()

@export_group("Действия")
@export_multiline var written_text := "Здесь пока ничего нет."
@export_multiline var dialogue := "Привет!"
@export var required_id := ""
@export var seat_height := 0.95
@export_range(1, 10000, 1, "or_greater", "suffix:ml") var capacity_ml := 300
## Необязательная поверхность жидкости в координатах предмета.
@export var liquid_mesh: Mesh
@export var liquid_offset := Vector3.ZERO
