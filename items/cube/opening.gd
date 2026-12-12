extends Node

var opened := false
var _moving: Node3D
var _closed: Transform3D
var _hinge := Vector3.ZERO
var _axis := Vector3.RIGHT
var _angle := 0.0
var _motion: Tween


func setup(body: RigidBody3D, lid: Node3D, width: float) -> void:
	# A model with a Lid pivot opens upwards. A single mesh swings like a door.
	if not lid and body.item_data.is_container:
		return
	_moving = lid if lid else body
	_closed = _moving.transform
	if not lid:
		_hinge = Vector3.LEFT * width * 0.5
		_axis = Vector3.UP


func toggle() -> void:
	opened = not opened
	if not _moving:
		return
	if _motion:
		_motion.kill()
	var goal := -PI * 0.5 if opened else 0.0
	_motion = create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	_motion.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_motion.tween_method(_rotate, _angle, goal, 0.35)


func _rotate(angle: float) -> void:
	_angle = angle
	var turn := Basis(_axis, angle)
	_moving.transform = _closed * Transform3D(turn, _hinge - turn * _hinge)
