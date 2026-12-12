extends SceneTree

const Actions = preload("res://items/actions.gd")
const Item = preload("res://items/cube/cube.tscn")


func _initialize() -> void:
	run.call_deferred()


func run() -> void:
	var scene = load("res://main.tscn").instantiate()
	root.add_child(scene)
	var ui = scene.get_node("Player/InventoryUI")
	var player = scene.get_node("Player/Camera3D/Interaction")
	var pack = player.pack
	var chest = scene.get_node("Chest/Actions")
	var storage = chest.storage
	var mug = scene.get_node("BlueCube")
	var block = scene.get_node("RedCube")
	var other = Item.instantiate()
	other.item_data = chest.data
	scene.add_child(other)
	assert(storage != other.get_node("Actions").storage)
	assert(storage.capacity == 18 and storage.max_weight == 50)
	chest.perform(Actions.INSTALL, player)
	chest.perform(Actions.OPEN, player)
	assert(not ui.opened and not chest.installed)
	assert(player.collect(scene.get_node("Key")))
	chest.perform(Actions.INSTALL, player)
	assert(chest.installed and player.has_key("brass"))
	mug.get_node("Actions").set_full(true)
	assert(player.collect(mug) and player.collect(block))
	var second = Item.instantiate()
	second.item_data = block.item_data
	scene.add_child(second)
	assert(player.collect(second))
	player._inventory_action(1, "quick")
	assert(player.grab.held == mug and pack.at(1))
	chest.perform(Actions.OPEN, player)
	await process_frame
	assert(ui.opened and ui.slots.size() == 45 and ui.container == chest)
	assert(scene.get_node("Chest/Opening").opened)
	storage.max_weight = 0.4
	ui.slots[27]._drop_data(Vector2.ZERO,1)
	assert(storage.stacks.is_empty() and pack.at(1) and "веса" in ui.status)
	storage.max_weight = 50
	ui.slots[27]._drop_data(Vector2.ZERO,1)
	assert(storage.at(0).items.front() == mug and not pack.at(1))
	assert(not player.grab.held and not mug.visible)
	ui.move_slot(2,27)
	assert(pack.at(2).items.size() == 2 and storage.at(0).items.front() == mug)
	ui.select(2)
	ui.execute("single")
	assert(pack.at(2).items.size() == 1 and storage.at(1).items.size() == 1)
	ui.execute("quick")
	assert(not pack.at(2) and storage.at(1).items.size() == 2)
	ui.move_slot(28,44)
	assert(storage.at(17).items.size() == 2)
	ui.set_open(false)
	assert(not scene.get_node("Chest/Opening").opened and ui.slots.size() == 27)
	chest.perform(Actions.INSTALL, player)
	assert(not chest.installed and not chest.choices(false,false).has(Actions.OPEN))
	chest.perform(Actions.INSTALL, player)
	chest.perform(Actions.OPEN, player)
	await process_frame
	assert(storage.at(0).items.front().get_node("Actions").full)
	assert(other.get_node("Actions").storage.stacks.is_empty())
	pack.max_weight = 0.3
	ui.move_slot(27,8)
	assert(not pack.at(8) and storage.at(0))
	pack.max_weight = 12
	ui.move_slot(27,8)
	assert(pack.at(8).items.front() == mug and not storage.at(0))
	ui.select(44)
	ui.execute("quick")
	assert(storage.stacks.is_empty() and pack.at(1).items.size() == 2)
	ui.set_open(false)
	var box = Item.instantiate()
	box.item_data = block.item_data.duplicate()
	box.item_data.is_container = true
	box.item_data.container_slots = 1
	box.item_data.actions = 0
	box.position = Vector3(3,1,1)
	scene.add_child(box)
	var plain = box.get_node("Actions")
	assert(plain.choices(false,false).has(Actions.OPEN))
	plain.perform(Actions.OPEN, player)
	assert(ui.slots.size() == 28 and ui.opened)
	ui.move_slot(8,27)
	ui.select(1)
	ui.execute("quick")
	assert("ячеек" in ui.status and pack.at(1).items.size() == 2)
	assert(not player.collect(box))
	ui.set_open(false)
	assert(plain.storage.at(0).items[0] == mug)
	plain.perform(Actions.OPEN, player)
	box.queue_free()
	await process_frame
	assert(not ui.opened and ui.slots.size() == 27)
	for i in 35:
		await physics_frame
	print("PASS: locking, transfer, limits, state, stacking, independent containers")
	quit()
