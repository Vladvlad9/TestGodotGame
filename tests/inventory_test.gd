extends SceneTree

const Item = preload("res://items/cube/cube.tscn")


func _initialize() -> void:
	run.call_deferred()


func run() -> void:
	var scene = load("res://main.tscn").instantiate()
	# Keep the pickup fixture independent of the model configured in the editor.
	var cube = scene.get_node("RedCube")
	cube.item_data = cube.item_data.duplicate()
	cube.item_data.actions = 196
	root.add_child(scene)
	var ui = scene.get_node("Player/InventoryUI")
	var camera = scene.get_node("Player/Camera3D")
	assert(camera.inventory_ui == ui)
	var motion := InputEventMouseMotion.new()
	motion.screen_relative = Vector2(30, 20)
	camera._unhandled_input(InputEventMouseMotion.new())
	var pack = scene.get_node("Player/Inventory")
	var actor = scene.get_node("Player/Camera3D/Interaction")
	var mug = scene.get_node("BlueCube")
	var key = scene.get_node("Key")
	await physics_frame
	camera.look_at(cube.global_position)
	actor._pickup = true
	actor._interact(false)
	actor._pickup = false
	assert(pack.at(0).items.front() == cube)
	pack.take(0).get_node("Actions").restore()
	ui.set_open(true)
	var initial_view = camera.global_transform
	camera._unhandled_input(motion)
	assert(camera.global_transform.is_equal_approx(initial_view))
	await process_frame
	assert(ui.slots.size() == 27 and ui.slots[26].visible)
	assert(actor.collect(mug) and actor.collect(key) and actor.collect(cube))
	ui.select(0)
	await process_frame
	assert(ui.description.visible)
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	for i in [0,8]:
		click.pressed = true
		ui.slots[i]._gui_input(click)
		click.pressed = false
		ui.slots[i]._gui_input(click)
		await physics_frame
		await physics_frame
		assert(ui.opened and actor.active_slot == i)
		assert(mug.visible == (i == 0))
		assert(pack.at(0).items.size() == 1)
	assert(is_equal_approx(pack.weight(),1.35))
	pack.max_weight = 1.4
	actor._inventory_action(0,"use")
	assert(not mug.get_node("Actions").full)
	pack.max_weight = 12.0
	actor._inventory_action(0,"use")
	assert(mug.get_node("Actions").full and is_equal_approx(pack.weight(),1.65))
	await process_frame
	ui.slots[15]._drop_data(Vector2.ZERO,0)
	assert(not pack.at(0) and pack.at(15).items.front() == mug)
	ui.slots[1]._drop_data(Vector2.ZERO,15)
	assert(pack.at(15).items.front() == key and pack.at(1).items.front() == mug)
	ui.context(1)
	assert(ui.commands.has("equip") and ui.commands.has("use/256"))
	ui.menu.hide()
	ui.set_open(false)
	assert(not ui.slots[26].visible)
	var press := InputEventKey.new()
	press.physical_keycode = KEY_2
	press.pressed = true
	ui._input(press)
	await physics_frame
	await physics_frame
	assert(actor.grab.held == mug and pack.at(1).items.front() == mug and mug.visible)
	ui._input(press)
	await physics_frame
	await physics_frame
	assert(actor.grab.held == mug and is_equal_approx(pack.weight(),1.65))
	press.physical_keycode = KEY_9
	ui._input(press)
	await physics_frame
	await physics_frame
	assert(not actor.grab.held and not mug.visible and pack.at(1).items.front() == mug)
	assert(mug.get_node("Actions").full)
	var wheel := InputEventMouseButton.new()
	wheel.pressed = true
	wheel.button_index = MOUSE_BUTTON_WHEEL_DOWN
	assert(actor._scroll_hotbar(wheel))
	assert(actor._pending_slot == 0)
	assert(actor._scroll_hotbar(wheel))
	await physics_frame
	await physics_frame
	assert(actor.active_slot == 1 and actor.grab.held == mug)
	wheel.button_index = MOUSE_BUTTON_WHEEL_UP
	assert(actor._scroll_hotbar(wheel))
	assert(actor._scroll_hotbar(wheel))
	await physics_frame
	await physics_frame
	assert(actor.active_slot == 8 and not actor.grab.held)
	ui.set_open(true)
	assert(not actor._scroll_hotbar(wheel))
	ui.set_open(false)
	for i in 3:
		var extra = Item.instantiate()
		extra.item_data = cube.item_data
		scene.add_child(extra)
		assert(actor.collect(extra))
	assert(pack.at(2).items.size() == 4)
	assert(pack.split(2) and pack.at(0).items.size() == 2)
	pack.move(0,2)
	assert(not pack.at(0) and pack.at(2).items.size() == 4)
	pack.max_weight = pack.weight()
	var other = Item.instantiate()
	other.item_data = cube.item_data
	scene.add_child(other)
	assert(not actor.collect(other) and other.visible and not other.freeze)
	pack.max_weight = 100
	for i in 24:
		var extra = Item.instantiate()
		extra.item_data = mug.item_data
		scene.add_child(extra)
		assert(actor.collect(extra))
	assert(pack.free_slot() == -1 and not pack.split(2))
	assert(actor.collect(other))
	actor._inventory_action(1,"equip")
	assert(actor.grab.held == mug)
	actor._inventory_action(15,"equip")
	assert(actor.grab.held == key and pack.at(1).items.back() == mug)
	actor._inventory_action(15,"quick")
	assert(actor.grab.held == key and not mug.visible)
	assert(actor.install("brass") and pack.free_slot() == 15 and not actor.grab.held)
	ui.set_open(true)
	ui.select(2)
	await process_frame
	for i in 40:
		await physics_frame
	print("PASS: grid, hotbar, swapping, merging, splitting, state, capacity and weight")
	quit()
