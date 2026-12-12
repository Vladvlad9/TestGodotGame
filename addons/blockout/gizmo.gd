@tool
extends EditorNode3DGizmoPlugin

const Box = preload("res://addons/blockout/blockout_box.gd")
var initial: Dictionary


func _init() -> void:
	create_handle_material("face")


func _has_gizmo(node: Node3D) -> bool:
	return node is Box


func _get_gizmo_name() -> String:
	return "BlockoutBox"


func _redraw(gizmo: EditorNode3DGizmo) -> void:
	gizmo.clear()
	var block := gizmo.get_node_3d() as Box
	var points := PackedVector3Array()
	for i in 6:
		points.append(Box.AXES[i % 3] * block.size[i % 3] * (0.5 if i < 3 else -0.5))
	gizmo.add_handles(points, get_material("face", gizmo), PackedInt32Array([0,1,2,3,4,5]))
	var mesh := BoxMesh.new()
	mesh.size = block.size
	gizmo.add_collision_triangles(mesh.generate_triangle_mesh())


func _get_handle_name(_gizmo: EditorNode3DGizmo, id: int, _secondary: bool) -> String:
	return "Размер " + ["X", "Y", "Z"][id % 3]


func _get_handle_value(gizmo: EditorNode3DGizmo, _id: int, _secondary: bool) -> Variant:
	var block := gizmo.get_node_3d() as Box
	return {"size": block.size, "center": block.position}


func _begin_handle_action(gizmo: EditorNode3DGizmo, id: int, secondary: bool) -> void:
	initial = _get_handle_value(gizmo, id, secondary)


func _set_handle(gizmo: EditorNode3DGizmo, id: int, _secondary: bool, camera: Camera3D, screen_pos: Vector2) -> void:
	var block := gizmo.get_node_3d() as Box
	var start := block.transform
	start.origin = initial.center
	var parent := block.get_parent_node_3d()
	if parent and not block.top_level:
		start = parent.global_transform * start
	var inv := start.affine_inverse()
	var ray := inv * camera.project_ray_origin(screen_pos)
	var direction := (inv.basis * camera.project_ray_normal(screen_pos)).normalized()
	var axis: Vector3 = Box.AXES[id % 3] * (1 if id < 3 else -1)
	var tangent := axis.slide(direction)
	if tangent.length_squared() < 0.0001:
		return
	var distance := ray.dot(tangent) / tangent.length_squared()
	block.resize_face(id, initial.size, initial.center, distance - initial.size[id % 3] * 0.5)


func _commit_handle(gizmo: EditorNode3DGizmo, _id: int, _secondary: bool, restore: Variant, cancel: bool) -> void:
	var block := gizmo.get_node_3d() as Box
	if cancel:
		block.apply_dimensions(restore.size, restore.center)
		return
	var history := EditorInterface.get_editor_undo_redo()
	history.create_action("Размер блока")
	history.add_do_method(block, "apply_dimensions", block.size, block.position)
	history.add_undo_method(block, "apply_dimensions", restore.size, restore.center)
	history.commit_action(false)
