extends Node3D

const Visual = preload("res://player/item_visual.gd")
@export_range(0.025, 1.0, 0.025) var grid_step := 0.1
@export var reach := 3.5
@onready var camera: Camera3D = get_parent()
@onready var grab = $"../GrabComponent"
var ghost: Node3D
var body: RigidBody3D
var valid := false
var snap := false
var yaw := 0.0
var confirm := false
var cancel := false
var tint := StandardMaterial3D.new()
var _moving := false
var _previous: Transform3D
var _layer: int
var _mask: int


func begin() -> void:
	if ghost or not grab.held:
		return
	body = grab.held
	yaw = camera.get_parent().global_rotation.y
	confirm = false
	cancel = false
	valid = false
	tint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	tint.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	ghost = Visual.copy(body, tint)
	add_child(ghost)
	ghost.top_level = true
	_moving = not grab.in_hand
	if _moving:
		_previous = body.global_transform
		_layer = body.collision_layer
		_mask = body.collision_mask
		body.freeze = true
		body.collision_layer = 0
		body.collision_mask = 0
	body.hide()
	grab.placing = true
	grab.mouse_drag = false
	grab._turning = false
	update_preview()


func _input(event: InputEvent) -> void:
	if not ghost or event is InputEventMouseMotion:
		return
	if event is InputEventMouseButton and event.pressed:
		match event.button_index:
			MOUSE_BUTTON_RIGHT: cancel = true
			MOUSE_BUTTON_LEFT: confirm = true
			MOUSE_BUTTON_WHEEL_UP: yaw += PI / 12
			MOUSE_BUTTON_WHEEL_DOWN: yaw -= PI / 12
	if event is InputEventKey and event.pressed and not event.echo:
		match event.physical_keycode:
			KEY_ESCAPE, KEY_Q: cancel = true
			KEY_E, KEY_ENTER: confirm = true
			KEY_G: snap = not snap
	get_viewport().set_input_as_handled()


func _physics_process(_delta: float) -> void:
	if not ghost:
		return
	if cancel:
		finish(false)
		return
	update_preview()
	if confirm and valid:
		finish(true)
	confirm = false


func update_preview() -> void:
	var space := get_world_3d().direct_space_state
	var start := camera.global_position
	var end := start - camera.global_basis.z * reach
	var ray := PhysicsRayQueryParameters3D.create(start, end)
	ray.exclude = [body.get_rid(), camera.get_parent().get_rid()]
	var hit := space.intersect_ray(ray)
	var point: Vector3 = hit.get("position", end)
	if snap:
		point.x = snappedf(point.x, grid_step)
		point.z = snappedf(point.z, grid_step)
	var shape: BoxShape3D = body.get_node("Shape").shape
	var half := shape.size * 0.5
	var basis_y := Basis(Vector3.UP, yaw)
	ghost.global_transform = Transform3D(basis_y, point + Vector3.UP * (half.y + 0.004))
	valid = not hit.is_empty() and hit.normal.y > 0.995
	if valid:
		var query := PhysicsShapeQueryParameters3D.new()
		query.shape = shape
		query.transform = ghost.global_transform
		query.exclude = [body.get_rid()]
		valid = space.intersect_shape(query, 1).is_empty()
	# Reject unsupported edges, including when snapping beyond the hit surface.
	if valid:
		for corner in [Vector2.ZERO, Vector2.ONE, -Vector2.ONE, Vector2(1,-1), Vector2(-1,1)]:
			var sample := point + basis_y * Vector3(corner.x * half.x, 0, corner.y * half.z) * 0.94
			ray.from = sample + Vector3.UP * 0.018
			ray.to = sample - Vector3.UP * 0.018
			var support := space.intersect_ray(ray)
			if support.is_empty() or support.normal.y < 0.995 or absf(support.position.y - point.y) > 0.006:
				valid = false
				break
	tint.albedo_color = Color(0.13, 1, 0.58, 0.55) if valid else Color(1, 0.16, 0.12, 0.56)


func finish(place: bool) -> void:
	if not ghost or (place and not valid):
		return
	if _moving:
		# The player may have walked far from the original point during preview.
		if not place and not grab.place(body):
			body.global_transform = _previous
		body.linear_velocity = Vector3.ZERO
		body.angular_velocity = Vector3.ZERO
		body.collision_layer = _layer
		body.collision_mask = _mask
		body.freeze = false
	body.show()
	grab.placing = false
	if place:
		var target := ghost.global_transform
		var slot: int = grab.hand_slot
		grab.clear_hand()
		if slot >= 0:
			$"../Interaction".pack.take(slot)
			body.get_node("Actions").restore()
		body.global_transform = target
		body.linear_velocity = Vector3.ZERO
		body.angular_velocity = Vector3.ZERO
		body.sleeping = false
		body.get_node("Actions").released()
	ghost.hide()
	ghost.queue_free()
	ghost = null
	body = null
	valid = false
