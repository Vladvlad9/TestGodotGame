extends RefCounted

# Copy geometry only, without item scripts, physics or interaction state.
static func copy(body: Node3D, override: Material = null) -> Node3D:
	var result := Node3D.new()
	for part in body.find_children("*", "MeshInstance3D", true, false):
		if not part.mesh or not part.is_visible_in_tree():
			continue
		var mesh := MeshInstance3D.new()
		mesh.mesh = part.mesh
		mesh.transform = body.global_transform.affine_inverse() * part.global_transform
		mesh.material_override = override if override else part.material_override
		mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if not override:
			for i in part.get_surface_override_material_count():
				mesh.set_surface_override_material(i, part.get_surface_override_material(i))
		result.add_child(mesh)
	return result
