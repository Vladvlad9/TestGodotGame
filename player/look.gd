extends Camera3D

@export var mouse_sensitivity := 0.0025
@onready var body: CharacterBody3D = get_parent()
@onready var inventory_ui = $"../InventoryUI"


func _ready() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _unhandled_input(event: InputEvent) -> void:
	if inventory_ui.opened or $"../ActionMenu".visible:
		return
	if event.is_action_pressed("ui_cancel"):
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	elif event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		body.rotate_y(-event.screen_relative.x * mouse_sensitivity)
		rotation.x = clampf(rotation.x - event.screen_relative.y * mouse_sensitivity,
				deg_to_rad(-89), deg_to_rad(89))
