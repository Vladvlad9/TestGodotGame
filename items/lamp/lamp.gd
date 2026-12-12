extends StaticBody3D

@export var lit_material: StandardMaterial3D


func interaction_prompt() -> String:
	return "Выключить лампу" if $Light.visible else "Включить лампу"


func interact() -> void:
	$Light.visible = not $Light.visible
	$Diffuser.material_override = lit_material if $Light.visible else null


var outline := ShaderMaterial.new()


func set_focused(active: bool) -> void:
	outline.shader = preload("res://items/outline.gdshader")
	for mesh in find_children("*", "MeshInstance3D"):
		mesh.material_overlay = outline if active else null
