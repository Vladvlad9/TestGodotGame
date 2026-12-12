@tool
extends RefCounted

const Box = preload("res://addons/blockout/blockout_box.gd")
const PRESETS := {
	"Cube": Vector3.ONE,
	"Wall": Vector3(5, 3, 0.2),
	"Floor": Vector3(10, 0.2, 10),
	"Column": Vector3(0.5, 3, 0.5)
}

var style := {}
var solid := true


func block(title: String, dimensions: Vector3, center: Vector3) -> Box:
	var node := Box.new()
	node.name = title
	node.position = center
	node.size = dimensions
	node.collision = solid
	for key in style:
		node.set(key, style[key])
	return node


func primitive(kind: String) -> Box:
	var dimensions: Vector3 = PRESETS[kind]
	var sign_y := -1.0 if kind == "Floor" else 1.0
	return block(kind, dimensions, Vector3.UP * dimensions.y * sign_y * 0.5)


func room(width: float, depth: float, height: float, door: bool, ceiling: bool) -> Node3D:
	var group := Node3D.new()
	group.name = "Room"
	const T := 0.2
	var wall_x := (width + T) * 0.5
	var wall_z := (depth + T) * 0.5
	var slab := Vector3(width + 2*T, T, depth + 2*T)
	group.add_child(block("Floor", slab, Vector3(0, -T/2, 0)))
	if ceiling:
		group.add_child(block("Ceiling", slab, Vector3(0, height + T/2, 0)))
	for side in [-1, 1]:
		var title := "West" if side < 0 else "East"
		group.add_child(block(title, Vector3(T, height, depth), Vector3(wall_x*side, height/2, 0)))
	var span := width + T*2
	group.add_child(block("North", Vector3(span, height, T), Vector3(0, height/2, -wall_z)))
	if not door:
		group.add_child(block("South", Vector3(span, height, T), Vector3(0, height/2, wall_z)))
	else:
		const OPENING := 1.2
		const CLEARANCE := 2.2
		var length := (span - OPENING) / 2
		var offset := (OPENING + length) / 2
		group.add_child(block("DoorLeft", Vector3(length,height,T), Vector3(-offset,height/2,wall_z)))
		group.add_child(block("DoorRight", Vector3(length,height,T), Vector3(offset,height/2,wall_z)))
		group.add_child(block("Lintel", Vector3(OPENING,height-CLEARANCE,T), Vector3(0,(height+CLEARANCE)/2,wall_z)))
	return group


func stairs(count: int, width: float, rise: float, tread: float) -> Node3D:
	var group := StaticBody3D.new()
	group.name = "Stairs"
	for i in count:
		var h := (i+1) * rise
		var step := block("Step%02d" % (i+1), Vector3(width,h,tread), Vector3(0,h/2,-(i+0.5)*tread))
		step.collision = false
		group.add_child(step)
	if solid:
		# A single walkable slope keeps the first-person controller from catching on risers.
		var points := PackedVector3Array()
		for x in [-width/2, width/2]:
			points.append(Vector3(x,0,tread))
			points.append(Vector3(x,0,-count*tread))
			points.append(Vector3(x,count*rise,-count*tread))
		var shape := ConvexPolygonShape3D.new()
		shape.points = points
		var collider := CollisionShape3D.new()
		collider.name = "WalkableSlope"
		collider.shape = shape
		group.add_child(collider)
	return group
