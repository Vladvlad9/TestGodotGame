extends Node

@export var throw_speed := 9.0
@onready var camera: Camera3D = get_parent()

@onready var hand: Marker3D = camera.get_node("Hand")
var placing := false
var hand_slot := -1
var _start: Transform3D
var _elapsed := 0.0
var held: RigidBody3D
var in_hand := false
var mouse_drag := false
var _layer: int
var _mask: int
var distance := 1.65
var _turning := false


func take(body: RigidBody3D, dragging := false, move_mode := false, slot := -1) -> void:
	hand_slot = slot
	var actions = body.get_node_or_null("Actions")
	if actions:
		actions.play_sound(actions.data.pickup_sound)
	mouse_drag = dragging
	in_hand = slot >= 0 or (not move_mode and not dragging and body.is_in_group("hand_item"))
	if in_hand:
		_layer = body.collision_layer
		_mask = body.collision_mask
		body.freeze = true
		body.collision_layer = 0
		body.collision_mask = 0
		_start = body.global_transform
		_elapsed = 0.0
		if slot >= 0:
			body.show()
		if slot >= 0 or _start.origin.distance_to(hand.global_position) > 3.0:
			_start = hand.global_transform.translated_local(Vector3(0,-0.26,0))
	held = body
	held.sleeping = false
	distance = 1.65


func _process(delta: float) -> void:
	if held and in_hand:
		_elapsed = minf(_elapsed + delta, 0.26)
		var t := smoothstep(0.0, 0.26, _elapsed)
		var target := hand.global_transform
		var extent: Vector3 = held.get_node("Shape").shape.size
		var depth := maxf(0.0, extent[extent.max_axis_index()] - 0.18)
		target = target.translated_local(Vector3(0.48, -0.32, -1.05) * depth)
		var pose := _start.interpolate_with(target, t)
		pose.origin.y += sin(t*PI)*0.07
		held.global_transform = pose


func clear_hand() -> void:
	if hand_slot >= 0:
		# The inventory still owns this body and its original collision settings.
		held.hide()
	elif in_hand:
		held.collision_layer = _layer
		held.collision_mask = _mask
		held.freeze = false
		held.sleeping = false
	hand_slot = -1
	in_hand = false
	mouse_drag = false
	held = null
	_turning = false


func release(throw_item := false) -> void:
	if throw_item and held.get("item_data") and not held.item_data.can_drop:
		return
	if in_hand and not place(held):
		return
	var body := held
	clear_hand()
	var actions = body.get_node_or_null("Actions")
	if actions:
		actions.released()
	body.angular_velocity = Vector3.ZERO
	body.linear_velocity = -camera.global_basis.z * throw_speed if throw_item else Vector3.ZERO


func _unhandled_input(event: InputEvent) -> void:
	if placing or not held or in_hand or Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		return
	_handle_control(event)


func _handle_control(event: InputEvent) -> void:
	if mouse_drag and event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if not event.pressed:
			release()
		return
	if event is InputEventKey and event.physical_keycode == KEY_R:
		_turning = event.pressed
	if event is InputEventMouseButton and event.pressed:
		match event.button_index:
			MOUSE_BUTTON_LEFT:
				release(true)
			MOUSE_BUTTON_WHEEL_UP:
				distance = maxf(0.85, distance - 0.15)
			MOUSE_BUTTON_WHEEL_DOWN:
				distance = minf(2.2, distance + 0.15)


func _physics_process(delta: float) -> void:
	if placing or not held or in_hand:
		return
	if Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		_turning = false
		if mouse_drag:
			release()
			return
	_follow(delta)


func _follow(delta: float) -> void:
	var offset := -camera.global_basis.z * distance
	# Keep the block outside the player's capsule when looking straight down.
	var forward: Vector3 = -camera.get_parent().global_basis.z
	if offset.dot(forward) < 0.7:
		offset += forward * (0.7 - offset.dot(forward))
	var error := camera.global_position + offset - held.global_position
	if held.global_position.distance_to(camera.global_position) > 3.25:
		release()
		return
	# Follow with velocity so contacts with the table and walls still resolve.
	held.linear_velocity = (error * 16.0).limit_length(10.0) - held.get_gravity() * delta
	held.angular_velocity = Vector3.UP * 2.5 if _turning else Vector3.ZERO


func place(body: RigidBody3D) -> bool:
	# Find free space before the first obstruction along the sight line.
	var space := camera.get_world_3d().direct_space_state
	var start := camera.global_position
	var direction := -camera.global_basis.z
	var ray := PhysicsRayQueryParameters3D.create(start, start + direction * 1.8)
	ray.exclude = [camera.get_parent().get_rid(), body.get_rid()]
	var hit := space.intersect_ray(ray)
	var reach := start.distance_to(hit.position) if hit else 1.2
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = body.get_node("Shape").shape
	query.exclude = [body.get_rid()]
	query.margin = 0.01
	while reach > 0.3:
		query.transform = Transform3D(camera.get_parent().global_basis, start + direction * reach)
		if space.intersect_shape(query, 1).is_empty():
			body.global_transform = query.transform
			return true
		reach -= 0.05
	return false
