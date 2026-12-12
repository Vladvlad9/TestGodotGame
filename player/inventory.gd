extends Node

signal changed
const Stack = preload("res://player/item_stack.gd")
var capacity := 27
@export_range(0.1, 200, 0.1, "suffix:kg") var max_weight := 12.0
var stacks: Array[Stack] = []


func at(index: int) -> Stack:
	for stack in stacks:
		if stack.slot == index:
			return stack
	return null


func weight() -> float:
	var total := 0.0
	for stack in stacks:
		for body in stack.items:
			total += body.mass
	return total


func free_slot() -> int:
	for i in capacity:
		if not at(i):
			return i
	return -1


func destination(body: RigidBody3D, preferred := -1) -> int:
	if weight() + body.mass > max_weight + 0.00001:
		return -2
	if preferred >= 0 and preferred < capacity and (not at(preferred) or at(preferred).accepts(body)):
		return preferred
	for stack in stacks:
		if stack.accepts(body):
			return stack.slot
	return free_slot()


func add(body: RigidBody3D, index: int) -> void:
	var stack := at(index)
	if not stack:
		stack = Stack.new()
		stack.slot = index
		stacks.append(stack)
	stack.items.append(body)
	changed.emit()


func take(index: int) -> RigidBody3D:
	var stack := at(index)
	var body: RigidBody3D = stack.items.pop_back()
	if stack.items.is_empty():
		stacks.erase(stack)
	changed.emit()
	return body


func move(source: int, dest: int) -> void:
	var a := at(source)
	if not a or source == dest or dest < 0 or dest >= capacity:
		return
	var b := at(dest)
	if b and b.accepts(a.items.back()):
		while not a.items.is_empty() and b.accepts(a.items.back()):
			b.items.append(a.items.pop_back())
		if a.items.is_empty():
			stacks.erase(a)
	else:
		a.slot = dest
		if b:
			b.slot = source
	changed.emit()


func split(source: int) -> bool:
	var a := at(source)
	var dest := free_slot()
	if not a or a.items.size() < 2 or dest < 0:
		return false
	var b := Stack.new()
	b.slot = dest
	for i in floori(a.items.size() / 2.0):
		b.items.append(a.items.pop_back())
	stacks.append(b)
	changed.emit()
	return true


# Validate the complete transfer before changing either inventory.
func transfer(source: int, other: Node, dest := -1, single := false) -> String:
	var stack := at(source)
	if not stack or other == self:
		return "Выберите предмет"
	var body: RigidBody3D = stack.items.back()
	if dest == -1:
		dest = other.destination(body)
	if dest == -2:
		return "Превышен лимит веса"
	if dest < 0 or dest >= other.capacity:
		return "Нет свободных ячеек"
	var target: Stack = other.at(dest)
	var count := 1 if single else stack.items.size()
	if target:
		if not target.accepts(body):
			return "Ячейка занята"
		count = mini(count, body.item_data.max_stack - target.items.size())
	var total: float = other.weight()
	for i in count:
		total += stack.items[-1-i].mass
	if total > other.max_weight + 0.00001:
		return "Превышен лимит веса"
	if not target:
		target = Stack.new()
		target.slot = dest
		other.stacks.append(target)
	for i in count:
		target.items.append(stack.items.pop_back())
	if stack.items.is_empty():
		stacks.erase(stack)
	changed.emit()
	other.changed.emit()
	return ""
