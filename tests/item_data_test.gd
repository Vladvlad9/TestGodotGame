extends SceneTree

const Actions = preload("res://items/actions.gd")
const Item = preload("res://items/cube/cube.tscn")


func _initialize() -> void:
	run.call_deferred()


func run() -> void:
	var scene := load("res://main.tscn").instantiate() as Node
	root.add_child(scene)
	var ids := {}
	for file in DirAccess.get_files_at("res://items/data"):
		if file.ends_with(".tres"):
			var data = load("res://items/data/" + file)
			assert(not data.item_id.is_empty() and not ids.has(data.item_id))
			ids[data.item_id] = data
	var player = scene.get_node("Player/Camera3D/Interaction")
	var mug = scene.get_node("BlueCube")
	var copy = Item.instantiate()
	copy.item_data = ids.coffee_mug
	copy.position = Vector3(3, 1, 0)
	scene.add_child(copy)
	assert(copy.item_data == mug.item_data)
	assert(copy.get_node("Liquid") != mug.get_node("Liquid"))
	assert(not copy.get_node("Mesh").visible)
	var actions = mug.get_node("Actions")
	actions.perform(Actions.FILL, player)
	assert(mug.get_node("Liquid").visible and not copy.get_node("Liquid").visible)
	assert(is_equal_approx(mug.mass, 0.6) and is_equal_approx(copy.mass, 0.3))
	actions.perform(Actions.INSPECT, player)
	assert("300 / 300" in player._panel and "15" in player._panel)
	actions.perform(Actions.CONSUME, player)
	assert(is_equal_approx(mug.mass, 0.3))
	var chest = scene.get_node("Chest/Actions")
	assert(not chest.choices(false, false).has(Actions.OPEN))
	scene.get_node("Key/Actions").perform(Actions.COLLECT, player)
	assert(player.pack.stacks.front().items.front().item_data == ids.brass)
	player._inventory_action(0, "drop")
	assert("нельзя выбросить" in player._notice)
	assert(player.pack.stacks.size() == 1 and not ids.brass.can_sell)
	chest.perform(Actions.INSTALL, player)
	assert(player.has_key("brass") and chest.choices(false, false).has(Actions.OPEN))
	scene.get_node("Button/Actions").perform(Actions.USE, player)
	assert(scene.get_node("Lamp/Light").visible)
	var cube = scene.get_node("RedCube")
	assert(cube.is_in_group("grabbable"))
	var custom = ids.red_cube.duplicate()
	custom.item_id = "custom"
	custom.icon = GradientTexture1D.new()
	var extra = Item.instantiate()
	extra.item_data = custom
	scene.add_child(extra)
	player._focus(extra)
	assert(scene.get_node("Player/HUD/ItemIcon").texture == custom.icon)
	custom.color = Color.GREEN
	assert(extra.material.albedo_color == Color.GREEN and cube.material.albedo_color != Color.GREEN)
	assert(actions.durability == 49 and copy.get_node("Actions").durability == 50)
	actions.durability = 1
	actions.perform(Actions.FILL, player)
	actions.perform(Actions.CONSUME, player)
	assert(actions.broken() and not actions.choices(false, false).has(Actions.FILL))
	assert(copy.get_node("Actions").choices(false, false).has(Actions.FILL))
	custom.max_stack = 2
	for i in 3:
		var block = Item.instantiate()
		block.item_data = custom
		scene.add_child(block)
		player.collect(block)
	assert(player.pack.stacks.size() == 3 and player.pack.at(1).items.size() == 2)
	assert("2/2" in player.pack.at(1).label())
	var dropped = player.pack.at(1).items.back()
	player._inventory_action(1, "drop")
	assert(dropped.visible and not dropped.freeze and dropped.collision_layer == 1)
	assert(player.pack.at(1).items.size() == 1 and player.has_key("brass"))
	player.grab.take(copy)
	player.collect(copy)
	assert(not player.grab.held and not copy.visible)
	assert(ids.coffee_mug.pickup_sound and ids.coffee_mug.drop_sound and ids.coffee_mug.use_sound)
	for i in 80:
		await physics_frame
	assert(not dropped.get_node("Actions")._impact_armed)
	print("PASS: durability, stack limits, protected key, drop and impact")
	print("PASS: ", ids.size(), " item definitions, independent state, inventory, lock, button, icon")
	quit()
