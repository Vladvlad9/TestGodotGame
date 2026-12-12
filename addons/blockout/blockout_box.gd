@tool
class_name BlockoutBox
extends StaticBody3D

## Размер в метрах. Для изменения габаритов используйте Size или ручки граней.
@export_custom(PROPERTY_HINT_NONE, "suffix:m") var size := Vector3.ONE:
	set(value):
		size = value.max(Vector3.ONE * 0.01)
		_refresh()
@export_color_no_alpha var color := Color("8795a7"):
	set(value):
		color = value
		_refresh()
@export var collision := true:
	set(value):
		collision = value
		_refresh()

@export_group("Текстура")
## Изображение для всех граней. Очистите поле, чтобы вернуть цвет блока.
@export var texture: Texture2D:
	set(value):
		texture = value
		texture_maps = Library.maps(value)
		_refresh()
# Keep dependencies in packed scenes, including exports with selected resources.
@export_storage var texture_maps := {}:
	set(value):
		texture_maps = value
		_refresh()
## Ширина одного повтора в метрах. Высота определяется пропорциями картинки.
@export_range(0.01, 20, 0.01, "or_greater", "suffix:m") var tile_width := 1.0:
	set(value):
		tile_width = maxf(0.01, value)
		_refresh()
@export var guides_on_texture := false:
	set(value):
		guides_on_texture = value
		_refresh()

@export_range(-360, 360, 1, "degrees") var tile_angle := 0.0:
	set(value):
		tile_angle = value
		_refresh()
@export_storage var faces := {}:
	set(value):
		faces = value
		_refresh()

const Library = preload("res://addons/blockout/library.gd")
static var preview_plain := false
static var preview_collision := false
static var preview_numbers := true
var _visual: MeshInstance3D

@export_group("Разметка")
@export_range(0.01, 10.0, 0.01, "or_greater", "suffix:m") var grid_size := 1.0:
	set(value):
		grid_size = maxf(0.01, value)
		_refresh()
@export var show_grid := true:
	set(value):
		show_grid = value
		_refresh()
## Размеры каждой грани в метрах.
@export var show_numbers := true:
	set(value):
		show_numbers = value
		_refresh()

@export_group("Привязка в редакторе")
@export var snap_to_grid := true
@export_range(0.01, 2.0, 0.01, "or_greater", "suffix:m") var snap_step := 0.1

const AXES := [Vector3.RIGHT, Vector3.UP, Vector3.BACK]
var _box := BoxMesh.new()
var _shape := BoxShape3D.new()
var _material := ShaderMaterial.new()
var _collider: CollisionShape3D
var _labels: Array[Label3D] = []
var _last_position: Vector3
var _resizing := false


func _ready() -> void:
	if Engine.is_editor_hint():
		add_to_group("_blockout_boxes")
	# Generated children have no owner and are rebuilt from the saved properties.
	_material.shader = preload("res://addons/blockout/grid.gdshader")
	_box.material = _material
	_visual = MeshInstance3D.new()
	_visual.name = "Geometry"
	_visual.mesh = _box
	add_child(_visual)
	_collider = CollisionShape3D.new()
	_collider.name = "Solid"
	_collider.shape = _shape
	add_child(_collider)
	_last_position = position
	set_notify_local_transform(Engine.is_editor_hint())
	_refresh()


func _notification(what: int) -> void:
	if what != NOTIFICATION_LOCAL_TRANSFORM_CHANGED or not is_node_ready() or _resizing:
		return
	if snap_to_grid and not position.is_equal_approx(_last_position):
		var aligned := position.snapped(Vector3.ONE * snap_step)
		if not aligned.is_equal_approx(position):
			_last_position = aligned
			position = aligned
	_last_position = position
	update_configuration_warnings()


func _get_configuration_warnings() -> PackedStringArray:
	if not scale.is_equal_approx(Vector3.ONE):
		return ["Для точной разметки оставьте Scale равным (1, 1, 1). Меняйте Size."]
	return []


func _configure(mat: ShaderMaterial, image: Texture2D, width: float, angle: float, guides: bool, maps: Dictionary) -> void:
	mat.shader = _material.shader
	mat.set_shader_parameter("base_color", color)
	mat.set_shader_parameter("dimensions", size)
	mat.set_shader_parameter("cell", grid_size)
	mat.set_shader_parameter("show_grid", show_grid and guides)
	mat.set_shader_parameter("has_texture", image != null)
	mat.set_shader_parameter("surface_map", image)
	var aspect := float(image.get_height()) / maxi(1, image.get_width()) if image else 1.0
	mat.set_shader_parameter("tile_size", Vector2(width, maxf(0.0001, width * aspect)))
	mat.set_shader_parameter("angle", deg_to_rad(angle))
	for key in ["normal","ao","spec","height"]:
		mat.set_shader_parameter(key + "_tex", maps.get(key))
	mat.set_shader_parameter("rough_tex", maps.get("rough", maps.get("gloss")))
	mat.set_shader_parameter("gloss", maps.has("gloss") and not maps.has("rough"))
	mat.set_shader_parameter("use_normal", maps.has("normal"))
	mat.set_shader_parameter("height_scale", 0.015 if maps.has("height") else 0.0)


func _surfaces() -> Array:
	var plain := Engine.is_editor_hint() and preview_plain
	var guides := plain or texture == null or guides_on_texture
	_configure(_material, null if plain else texture, tile_width, tile_angle, guides, texture_maps)
	var marked := []
	marked.resize(6)
	marked.fill(guides)
	if plain or faces.is_empty():
		_visual.mesh = _box
		return marked
	# Keep BoxMesh normals, UVs and tangents. Split only painted blocks.
	var arrays := _box.get_mesh_arrays()
	var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var mesh := ArrayMesh.new()
	for i in 6:
		var normal: Vector3 = AXES[i % 3] * (1 if i < 3 else -1)
		var subset := PackedInt32Array()
		for index in indices:
			if arrays[Mesh.ARRAY_NORMAL][index].dot(normal) > 0.99:
				subset.append(index)
		arrays[Mesh.ARRAY_INDEX] = subset
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		var mat := _material
		if faces.has(i):
			var data: Dictionary = faces[i]
			marked[i] = data.texture == null or data.guides_on_texture
			mat = ShaderMaterial.new()
			_configure(mat, data.texture, data.tile_width, data.tile_angle, marked[i], data.get("texture_maps", {}))
		mesh.surface_set_material(i, mat)
	_visual.mesh = mesh
	return marked


func _preview_shape(shape: CollisionShape3D) -> void:
	var wire := shape.get_node_or_null("BlockoutWire") as MeshInstance3D
	if not preview_collision or shape.disabled:
		if wire:
			wire.free()
		return
	if not wire:
		wire = MeshInstance3D.new()
		wire.name = "BlockoutWire"
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.no_depth_test = true
		mat.albedo_color = Color.CYAN
		wire.material_override = mat
		shape.add_child(wire)
	wire.mesh = shape.shape.get_debug_mesh()


func _refresh() -> void:
	if not _collider:
		return
	_box.size = size
	_shape.size = size
	_collider.disabled = not collision
	var marked := _surfaces()
	var numbers := show_numbers and (not Engine.is_editor_hint() or preview_numbers)
	if Engine.is_editor_hint():
		_preview_shape(_collider)
		if name == &"Step01" and get_parent().has_node("WalkableSlope"):
			_preview_shape(get_parent().get_node("WalkableSlope"))
	if marked.has(true) and numbers and _labels.is_empty():
		for i in 6:
			var label := Label3D.new()
			label.font_size = 48
			label.outline_size = 10
			label.outline_modulate = Color("172431")
			label.double_sided = false
			label.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(label)
			_labels.append(label)
	for i in _labels.size():
		var label := _labels[i]
		label.visible = marked[i] and numbers
		if not label.visible:
			continue
		var axis := i % 3
		var normal: Vector3 = AXES[axis] * (1 if i < 3 else -1)
		var up := Vector3.UP if axis != 1 else Vector3.FORWARD
		var right := up.cross(normal)
		var width := size.dot(right.abs())
		var height := size.dot(up.abs())
		label.transform = Transform3D(Basis(right, up, normal), normal * (size[axis] * 0.5 + 0.002))
		label.text = "%s × %s м" % [String.num(width, 3), String.num(height, 3)]
		label.pixel_size = minf(0.004, minf(height / 130.0, width / (42.0 * label.text.length())))
	if Engine.is_editor_hint():
		update_gizmos()


func apply_dimensions(new_size: Vector3, center: Vector3) -> void:
	_resizing = true
	position = center
	_last_position = center
	size = new_size
	_resizing = false


func resize_face(handle: int, initial: Vector3, center: Vector3, travel: float) -> void:
	var axis := handle % 3
	var result := initial
	var step := snap_step if snap_to_grid else 0.0
	var length := initial[axis] + travel
	if step > 0.0:
		length = snappedf(length, step)
	result[axis] = maxf(maxf(step, 0.01), length)
	var direction: Vector3 = AXES[axis] * (1 if handle < 3 else -1)
	apply_dimensions(result, center + basis * direction * (result[axis] - initial[axis]) * 0.5)
