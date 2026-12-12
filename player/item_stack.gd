extends RefCounted

var slot := -1
var items: Array[RigidBody3D] = []


func accepts(body: RigidBody3D) -> bool:
	var first := items.front() as RigidBody3D
	if first.item_data != body.item_data or items.size() >= body.item_data.max_stack:
		return false
	var a = first.get_node("Actions")
	var b = body.get_node("Actions")
	return a.durability == b.durability and a.full == b.full and a.installed == b.installed


func label() -> String:
	var body := items.front() as RigidBody3D
	var text: String = body.item_data.item_name
	if body.item_data.max_stack > 1:
		text += " ×%d/%d" % [items.size(), body.item_data.max_stack]
	if body.item_data.max_durability:
		text += "   %d/%d" % [body.get_node("Actions").durability, body.item_data.max_durability]
	return text
