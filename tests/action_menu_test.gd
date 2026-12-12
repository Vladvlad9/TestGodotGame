extends SceneTree

var actor
var menu


func _initialize() -> void:
	run.call_deferred()


func show_options() -> void:
	actor._menu_requested = true
	actor._interact(false)
	actor._menu_requested = false
	assert(menu.visible)


func run() -> void:
	var scene = load("res://main.tscn").instantiate()
	root.add_child(scene)
	var camera = scene.get_node("Player/Camera3D")
	actor = camera.get_node("Interaction")
	menu = scene.get_node("Player/ActionMenu")
	var mug = scene.get_node("BlueCube")
	var chest = scene.get_node("Chest")
	for i in 35:
		await physics_frame
	actor.set_physics_process(false)
	camera.look_at(mug.global_position)
	var prompt = actor._interact(false)
	assert("Взять в руку" in prompt and "ПКМ" in prompt and "[F]" not in prompt)
	show_options()
	await process_frame
	await process_frame
	print(menu.scroll.size, " ", menu.list.size)
	assert(menu.scroll.size.y > 200 and menu.buttons.size() == 4)
	assert("Наполнить" in menu.buttons[1].text)
	var key := InputEventKey.new()
	key.physical_keycode = KEY_2
	key.pressed = true
	actor.inventory_ui._input(key)
	assert(actor._pending_slot == -1)
	menu._input(key)
	assert(not menu.visible)
	actor._interact(false)
	actor._chosen_id = ""
	assert(mug.get_node("Actions").full)
	actor._interact(true)
	assert(actor.grab.held == mug)
	camera.look_at(chest.global_position)
	show_options()
	await process_frame
	assert("Вставить ключ" in menu.buttons[0].text)
	assert("Выпить" in menu.buttons[2].text)
	menu.buttons[2].pressed.emit()
	actor._interact(false)
	actor._chosen_id = ""
	assert(not mug.get_node("Actions").full)
	show_options()
	menu.buttons[0].pressed.emit()
	camera.look_at(scene.get_node("Lamp").global_position + Vector3.UP)
	actor._interact(false)
	assert(not scene.get_node("Lamp/Light").visible)
	actor._chosen_id = ""
	show_options()
	var cancel := InputEventMouseButton.new()
	cancel.button_index = MOUSE_BUTTON_RIGHT
	cancel.pressed = true
	menu._input(cancel)
	assert(not menu.visible and actor._chosen_id.is_empty())
	for i in 25:
		await physics_frame
	print("PASS: direct action, numbered options, held and world sections, stale selection and cancel")
	quit()
