@tool
extends RigidBody3D

const Actions = preload("res://items/actions.gd")

const Definition = preload("res://items/item_data.gd")

@export var item_data: Definition = Definition.new():
	set(value):
		if item_data and item_data.changed.is_connected(_refresh):
			item_data.changed.disconnect(_refresh)
		item_data = value if value else Definition.new()
		if is_node_ready():
			item_data.changed.connect(_refresh)
			_refresh()

## Ссылка на конкретный объект в этой сцене, например лампу.
@export var use_target: NodePath

var material := StandardMaterial3D.new()
var _visual: Node3D
var _bounds: AABB
var _highlight := ShaderMaterial.new()
var _overlays: Dictionary = {}


func _ready() -> void:
	# BoxMesh lays out its six faces in a 3 by 2 UV atlas.
	material.uv1_scale = Vector3(3, 2, 1)
	material.texture_repeat = true
	material.emission_energy_multiplier = 0.55
	$Mesh.material_override = material
	_highlight.shader = preload("res://items/outline.gdshader")
	if not item_data.changed.is_connected(_refresh):
		item_data.changed.connect(_refresh)
	_refresh()
	if not Engine.is_editor_hint():
		$Actions.setup(self)
		if item_data.is_container or item_data.actions & Actions.OPEN:
			var lid := _visual.find_child("Lid", true, false) if _visual else null
			$Opening.setup(self, lid, $Shape.shape.size.x)


func _refresh() -> void:
	mass = item_data.weight_kg
	_rebuild_model()
	_update_material()


func _update_material() -> void:
	var color := item_data.color
	var texture := item_data.texture
	if not is_inside_tree() or not material:
		return
	material.albedo_texture = texture
	material.albedo_color = Color.WHITE if texture else color
	material.emission_texture = texture
	material.emission = material.albedo_color


func set_focused(active: bool) -> void:
	$Mesh.material_overlay = _highlight if active else null
	material.emission_enabled = active
	for mesh in _overlays:
		mesh.material_overlay = _highlight if active else _overlays[mesh]


func _rebuild_model() -> void:
	_overlays.clear()
	if _visual:
		remove_child(_visual)
		_visual.queue_free()
		_visual = null
	$Mesh.visible = true
	_set_box(Vector3.ONE * 0.4)
	var model := item_data.model
	if not model:
		return
	if model.resource_path == scene_file_path or not model.can_instantiate():
		push_warning("Выберите отдельную 3D-модель.")
		return

	var root := model.instantiate()
	if not root is Node3D or root is CollisionObject3D or not root.find_children("*", "CollisionObject3D", true, false).is_empty():
		root.free()
		push_warning("Нужна 3D-сцена с геометрией без встроенных физических тел.")
		return
	_collect_meshes(root, Transform3D.IDENTITY)
	if _overlays.is_empty() or _bounds.size.length_squared() < 0.000001:
		_overlays.clear()
		root.free()
		push_warning("У выбранной модели нет видимой геометрии.")
		return

	# Preview children have no scene owner. Only the model reference is saved.
	_visual = Node3D.new()
	_visual.name = "ModelPreview"
	_visual.add_child(root)
	add_child(_visual)
	$Mesh.visible = false
	_resize_model()
	set_focused(material.emission_enabled)


func _collect_meshes(node: Node, parent_transform: Transform3D) -> void:
	var local := parent_transform
	if node is Node3D:
		if not node.visible:
			return
		local = parent_transform * node.transform
	if node is MeshInstance3D and node.mesh:
		var box: AABB = local * node.get_aabb()
		_bounds = box if _overlays.is_empty() else _bounds.merge(box)
		_overlays[node] = node.material_overlay
	for child in node.get_children():
		_collect_meshes(child, local)


func _resize_model() -> void:
	if not _visual:
		return
	var factor := item_data.model_size / _bounds.size[_bounds.size.max_axis_index()]
	_visual.scale = Vector3.ONE * factor
	_visual.position = -_bounds.get_center() * factor
	_set_box((_bounds.size * factor).max(Vector3.ONE * 0.01))


func _set_box(size: Vector3) -> void:
	var box := BoxShape3D.new()
	box.size = size
	$Shape.shape = box
