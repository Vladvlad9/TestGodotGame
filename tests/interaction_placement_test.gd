extends SceneTree

const Actions = preload("res://items/actions.gd")


func _initialize() -> void:
	run.call_deferred()


func wait_frames(n: int) -> void:
	for i in n:
		await physics_frame


func run() -> void:
	var scene = load("res://main.tscn").instantiate()
	root.add_child(scene)
	var cam = scene.get_node("Player/Camera3D")
	var actor = cam.get_node("Interaction")
	var placement = actor.placement
	var mug = scene.get_node("BlueCube")
	var key = scene.get_node("Key")
	var cube = scene.get_node("RedCube")
	await wait_frames(35)
	actor._focus(mug)
	assert(mug._overlays.keys()[0].material_overlay)
	actor._focus(null)
	var before = mug.global_transform
	mug.get_node("Actions").perform(Actions.INSPECT, actor)
	var viewer = actor.inspect_view
	assert(viewer.visible and viewer.model.get_child_count() > 0)
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	viewer._input(click)
	var motion := InputEventMouseMotion.new()
	motion.relative = Vector2(30,10)
	var rotation = viewer.model.rotation
	viewer._input(motion)
	click.button_index = MOUSE_BUTTON_WHEEL_UP
	viewer._input(click)
	assert(viewer.zoom > 1 and viewer.model.rotation != rotation)
	assert(before.is_equal_approx(mug.global_transform))
	viewer.close()
	assert(not cam.has_node("LeftHand") and not cam.has_node("LeftGrab"))
	assert(cam.get_node("Hand").get_child_count() == 0)
	actor.grab.take(key)
	actor._inventory_action(8, "quick")
	assert(not actor.grab.held and not actor.pack.at(8))
	assert(actor.collect(mug))
	actor._inventory_action(1,"quick")
	assert(actor.has_key("brass"))
	assert(mug.global_transform.is_equal_approx(before))
	await wait_frames(22)
	assert(mug.global_position.distance_to(cam.get_node("Hand").global_position) < 0.002)
	assert(not key.visible and actor.pack.at(1).items.back() == mug)
	cam.look_at(Vector3(-0.74,0.96,-1.88))
	placement.begin()
	assert(placement.valid and placement.ghost.get_child_count() > 0)
	placement.snap = true
	placement._input(click)
	placement.update_preview()
	assert(is_equal_approx(placement.ghost.global_position.x,-0.7))
	assert(is_equal_approx(placement.ghost.global_position.z,-1.9))
	var angle = placement.yaw
	assert(is_equal_approx(angle,PI/12))
	placement.snap = false
	cam.look_at(Vector3(-0.232,0.96,-1.7))
	placement.update_preview()
	assert(not placement.valid and placement.ghost.global_position.y < 1.1)
	placement.snap = true
	cam.look_at(Vector3(-1.19,0.96,-1.8))
	placement.update_preview()
	assert(not placement.valid)
	placement.finish(true)
	assert(placement.ghost and actor.grab.held == mug)
	placement.finish(false)
	assert(mug.visible and actor.grab.held == mug)
	cam.look_at(cube.global_position + Vector3.UP*0.2)
	placement.begin()
	assert(placement.valid)
	placement.finish(true)
	assert(not actor.grab.held and not mug.freeze and not placement.ghost)
	assert(mug.visible and mug.collision_layer == 1 and not actor.pack.at(1))
	await wait_frames(20)
	assert(mug.global_position.y > 1.37)
	actor.grab.take(cube,false,true)
	cam.look_at(Vector3(0,0,1.8))
	placement.begin()
	assert(placement.valid)
	click.button_index = MOUSE_BUTTON_RIGHT
	placement._input(click)
	await wait_frames(3)
	assert(not placement.ghost and actor.grab.held == cube and not cube.freeze)
	assert(cube.global_position.z > 0)
	placement.begin()
	click.button_index = MOUSE_BUTTON_LEFT
	placement._input(click)
	await wait_frames(20)
	assert(absf(cube.position.y - 0.2) < 0.02 and not cube.freeze)
	print("PASS: inspect, slot selection, rotation, grid, invalid edge, cancellation, stacking and floor")
	quit()
