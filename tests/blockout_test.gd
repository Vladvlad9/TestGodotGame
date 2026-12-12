extends SceneTree

const Block = preload("res://addons/blockout/blockout_box.gd")


func _initialize() -> void:
	run.call_deferred()


func check_builder() -> void:
	var builder = preload("res://addons/blockout/builder.gd").new()
	builder.style = {"show_numbers": false, "grid_size": 0.25, "color": Color.CORAL}
	var floor_box = builder.primitive("Floor")
	assert(is_zero_approx(floor_box.position.y + floor_box.size.y / 2))
	assert(floor_box.color == Color.CORAL and not floor_box.show_numbers)
	floor_box.free()
	var room = builder.room(8, 6, 3.2, true, true)
	assert(room.get_node("Ceiling").size.is_equal_approx(Vector3(8.4,0.2,6.4)))
	assert(room.get_node("Lintel").size.is_equal_approx(Vector3(1.2,1.0,0.2)))
	assert(room.get_node("West").grid_size == 0.25)
	room.free()
	var steps = builder.stairs(7, 2, 0.2, 0.3)
	assert(steps.has_node("WalkableSlope") and not steps.get_node("Step07").collision)
	assert(is_equal_approx(steps.get_node("Step07").size.y, 1.4))
	steps.free()
	builder.solid = false
	var visual = builder.stairs(2, 1, 0.2, 0.3)
	assert(visual.get_child_count() == 2 and not visual.has_node("WalkableSlope"))
	visual.free()


func run() -> void:
	check_builder()
	var box := Block.new()
	root.add_child(box)
	var initial := Vector3(3, 2, 0.2)
	box.size = initial
	box.rotation.y = 0.37
	var opposite := box.to_global(Vector3.LEFT * 1.5)
	box.resize_face(0, initial, Vector3.ZERO, 0.37)
	assert(is_equal_approx(box.size.x, 3.4))
	assert(box.to_global(Vector3.LEFT * 1.7).is_equal_approx(opposite))
	box.snap_to_grid = false
	box.resize_face(5, initial, Vector3.ZERO, 0.073)
	assert(is_equal_approx(box.size.z, 0.273))
	box.grid_size = 0.25
	var mesh = box.get_node("Geometry").mesh
	assert(mesh.size == box.size and box.get_node("Solid").shape.size == box.size)
	assert(mesh.material.get_shader_parameter("cell") == 0.25)
	assert(box._labels.size() == 6 and "0.273" in box._labels[0].text)
	var image := GradientTexture2D.new()
	box.faces = {1: {"texture":image, "tile_width":2.0, "tile_angle":90.0, "guides_on_texture":false}}
	var painted := box.get_node("Geometry").mesh as ArrayMesh
	assert(painted.get_surface_count() == 6)
	var top := painted.surface_get_material(1) as ShaderMaterial
	assert(top.get_shader_parameter("surface_map") == image)
	assert(is_equal_approx(top.get_shader_parameter("angle"), PI/2))
	assert(not box._labels[1].visible and box._labels[0].visible)
	assert(box.get_node("Solid").shape.size == box.size)
	box.faces = {}
	assert(box.get_node("Geometry").mesh == mesh)
	box.show_numbers = false
	box.show_grid = false
	assert(not box._labels[0].visible and not mesh.material.get_shader_parameter("show_grid"))
	box.collision = false
	assert(box.get_node("Solid").disabled)
	box.queue_free()
	await physics_frame
	var demo = load("res://world/blockout/demo.tscn").instantiate()
	root.add_child(demo)
	var player = demo.get_node("Player")
	player.set_physics_process(false)
	var wall = demo.get_node("DoorLeft")
	assert(wall.get_node("Solid").shape != demo.get_node("DoorRight/Solid").shape)
	for i in 145:
		await physics_frame
		player.velocity = Vector3(0, -0.5, -3.0)
		player.move_and_slide()
	print("Landing ", player.global_position)
	assert(player.global_position.y > 0.97 and player.global_position.z < -2.0)
	player.position = Vector3(1.7,0.02,2.4)
	for i in 60:
		await physics_frame
		player.velocity = Vector3(0, -0.5, -3.0)
		player.move_and_slide()
	assert(player.global_position.z > 1.1)
	print("PASS: independent boxes, handles, grid, labels, door, stairs and collisions")
	quit()
