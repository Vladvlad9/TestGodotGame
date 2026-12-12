extends CanvasLayer

const Visual = preload("res://player/item_visual.gd")
var model: Node3D
var zoom := 1.0
var dragging := false
var view := SubViewport.new()
var details := Label.new()
var lens := Camera3D.new()
var previous_mouse: Input.MouseMode
@onready var actor = $"../Camera3D/Interaction"


func _ready() -> void:
	var bg := ColorRect.new()
	bg.color = Color("0d1926f5")
	add_child(bg)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var center := CenterContainer.new()
	bg.add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var row := HBoxContainer.new()
	center.add_child(row)
	row.add_theme_constant_override("separation",36)
	var display := SubViewportContainer.new()
	row.add_child(display)
	view.size = Vector2i(610,570)
	view.own_world_3d = true
	view.transparent_bg = true
	display.add_child(view)
	view.render_target_update_mode = SubViewport.UPDATE_DISABLED
	view.add_child(lens)
	lens.position.z = 2.2
	lens.fov = 40
	lens.environment = Environment.new()
	lens.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	lens.environment.ambient_light_color = Color.WHITE
	lens.environment.ambient_light_energy = 0.53
	for side in [-1,1]:
		var light := DirectionalLight3D.new()
		light.rotation_degrees = Vector3(-38,side*52,0)
		light.light_energy = 1.0 if side == -1 else 0.45
		view.add_child(light)
	var column := VBoxContainer.new()
	column.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	column.custom_minimum_size.x = 390
	column.add_theme_constant_override("separation",24)
	row.add_child(column)
	var heading := Label.new()
	heading.text = "ОСМОТР ПРЕДМЕТА"
	heading.add_theme_color_override("font_color",Color("66e5c4"))
	column.add_child(heading)
	details.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	details.add_theme_font_size_override("font_size",21)
	column.add_child(details)
	var hint := Label.new()
	hint.text = "ЛКМ + мышь   Вращать\nКолесо   Масштаб\nE / Esc   Закрыть"
	hint.add_theme_color_override("font_color",Color("a7bdc8"))
	column.add_child(hint)


func present(body: Node3D, text: String) -> void:
	actor._focus(null)
	model = Visual.copy(body)
	view.add_child(model)
	var extent: Vector3 = body.get_node("Shape").shape.size
	model.scale = Vector3.ONE * (1.05 / extent.length())
	model.rotation_degrees = Vector3(18,-24,0)
	details.text = text
	zoom = 1
	lens.position.z = 2.2
	previous_mouse = Input.mouse_mode
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	show()


func close() -> void:
	hide()
	dragging = false
	model.queue_free()
	model = null
	actor._panel = ""
	Input.mouse_mode = previous_mouse
	view.render_target_update_mode = SubViewport.UPDATE_DISABLED


func _input(event: InputEvent) -> void:
	if not visible:
		return
	if event is InputEventKey and event.pressed and event.physical_keycode in [KEY_E, KEY_ESCAPE]:
		close()
	elif event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_LEFT:
			dragging = event.pressed
		elif event.pressed and event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
			zoom = clampf(zoom + (0.12 if event.button_index == MOUSE_BUTTON_WHEEL_UP else -0.12),0.65,2.4)
			lens.position.z = 2.2 / zoom
	elif dragging and event is InputEventMouseMotion:
		model.rotate_y(event.relative.x * 0.011)
		model.rotate_x(event.relative.y * 0.011)
	get_viewport().set_input_as_handled()
