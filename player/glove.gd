extends Marker3D

@export var left := false
var grip := 0.0
var palm := Node3D.new()
var fingers: Array[Node3D] = []
var thumb := Node3D.new()
var sleeve := StandardMaterial3D.new()
var leather := StandardMaterial3D.new()
var trim := StandardMaterial3D.new()
var grab
var side := 1.0


func _ready() -> void:
	side = -1.0 if left else 1.0
	grab = get_parent().get_node("LeftGrab" if left else "GrabComponent")
	sleeve.albedo_color = Color("294153")
	leather.albedo_color = Color("936144")
	trim.albedo_color = Color("e9ab51")
	add_child(palm)
	_part(palm, Vector3(0,0,0), Vector3(0.054,0.024,0.062), leather)
	_part(palm, Vector3(0.024*side,-0.066,0.093),Vector3(0.051,0.05,0.112),sleeve).rotation.x = 0.65
	_part(palm, Vector3(0.009*side,-0.024,0.047),Vector3(0.05,0.042,0.023),trim).rotation.x = 0.65
	for i in 4:
		var finger := Node3D.new()
		palm.add_child(finger)
		fingers.append(finger)
		finger.position = Vector3((i-1.5)*0.022*side, 0, -0.035)
		var length := [0.038,0.042,0.039,0.031][i] as float
		_part(finger, Vector3(0,0,-length*0.5),Vector3(0.011,0.012,length*0.7),leather)
		_part(finger, Vector3(0,0.009,-length-0.009),Vector3(0.0105,0.011,0.021),leather).rotation.x = 0.75
	palm.add_child(thumb)
	thumb.position = Vector3(-0.035*side,0,0.018)
	_part(thumb,Vector3(-0.012*side,0.016,-0.01),Vector3(0.016,0.03,0.016),leather).rotation.z = 0.55*side
	_part(thumb,Vector3(-0.023*side,0.036,-0.026),Vector3(0.014,0.016,0.023),leather).rotation.x = 0.3


func _part(parent: Node3D, at: Vector3, radii: Vector3, mat: Material) -> MeshInstance3D:
	var mesh := SphereMesh.new()
	mesh.radial_segments = 12
	mesh.rings = 7
	mesh.radius = 1.0
	mesh.height = 2.0
	var piece := MeshInstance3D.new()
	piece.mesh = mesh
	piece.material_override = mat
	piece.position = at
	piece.scale = radii
	piece.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(piece)
	return piece


func _process(delta: float) -> void:
	var holding: bool = grab.in_hand and grab.held != null and not grab.placing
	grip = lerpf(grip, 1.0 if holding else 0.0, 1.0-exp(-14.0*delta))
	var height: float = grab.held.get_node("Shape").shape.size.y if holding else 0.08
	var rest := Vector3(0.06*side,-0.14 if grab.active else -0.18,0.016)
	palm.position = palm.position.lerp(rest.lerp(Vector3(0,-height*0.5-0.016,0),grip), 1.0-exp(-20.0*delta))
	palm.rotation.z = side * (0.32 - 0.26*grip)
	for finger in fingers:
		finger.rotation.x = lerpf(0.45,0.13,grip)
	thumb.rotation.x = 0.35*grip
