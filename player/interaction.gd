extends RayCast3D

signal icon_changed(icon: Texture2D)
signal prompt_changed(text: String)

const Actions = preload("res://items/actions.gd")
const GrabComponent = preload("res://player/grab_component.gd")

@onready var grab: GrabComponent = $"../GrabComponent"
var _requested := false
var _drag_requested := false
var _put_down := false
var _pickup := false
var _prompt := ""
var _focused: Object
@onready var action_menu = $"../../ActionMenu"
var _menu_requested := false
var _chosen_id := ""
var _panel := ""
var _seat: Node3D
var _standing_position: Vector3
var _notice := ""
var _timer := 0.0
const Pack = preload("res://player/inventory.gd")
@onready var pack: Pack = $"../../Inventory"
@onready var inventory_ui = $"../../InventoryUI"
var _pending_slot := -1
var _pending_action := ""
var active_slot := -1
@onready var placement = $"../Placement"
@onready var inspect_view = $"../../Inspect"
@onready var camera: Camera3D = get_parent()


func _ready() -> void:
	add_exception(owner)
	pack.changed.connect(_sync_slot)
	action_menu.chosen.connect(_queue_choice)


func _queue_choice(id: String) -> void:
	_chosen_id = id


func _sync_slot() -> void:
	if grab.hand_slot < 0:
		return
	var stack := pack.at(grab.hand_slot)
	if not stack or stack.items.back() != grab.held:
		grab.clear_hand()
		active_slot = -1


func _select_slot(index: int) -> void:
	if placement.ghost:
		return
	if grab.hand_slot == index and grab.held:
		return
	if grab.hand_slot >= 0:
		grab.clear_hand()
	elif grab.held:
		if grab.held.get("item_data") and grab.held.item_data.actions & Actions.COLLECT:
			# Don't fill the empty slot the player just chose.
			var preferred := -1
			for i in pack.capacity:
				if i != index and not pack.at(i):
					preferred = i
					break
			if preferred == -1 and not pack.at(index):
				grab.release()
			elif not collect(grab.held, preferred):
				return
		else:
			grab.release()
		if grab.held:
			notify_player("Нет места для предмета")
			return
	active_slot = index
	var stack := pack.at(index)
	if stack:
		grab.take(stack.items.back(), false, false, index)
	inventory_ui.refresh()


func _scroll_hotbar(event: InputEventMouseButton) -> bool:
	if not event.pressed or event.button_index not in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
		return false
	if inventory_ui.opened or action_menu.visible or placement.ghost or inspect_view.visible or not _panel.is_empty():
		return false
	if grab.held and not grab.in_hand:
		return false
	# Multiple wheel ticks can arrive before the next physics frame.
	var current := _pending_slot if _pending_action == "select" and _pending_slot >= 0 else active_slot
	var step := 1 if event.button_index == MOUSE_BUTTON_WHEEL_DOWN else -1
	if current < 0 or current >= 9:
		current = -1 if step > 0 else 0
	var index := posmod(current + step, 9)
	inventory_ui.select(index)
	request_slot(index, "select")
	return true


func _unhandled_input(event: InputEvent) -> void:
	if placement.ghost or inspect_view.visible:
		return
	if Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		return
	if event is InputEventMouseButton and _scroll_hotbar(event):
		get_viewport().set_input_as_handled()
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_RIGHT:
		_menu_requested = event.pressed
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		_drag_requested = event.pressed and not grab.held
	if event is InputEventKey and event.pressed and not event.echo:
		if event.physical_keycode == KEY_E:
			_requested = true
		if event.physical_keycode == KEY_G:
			_pickup = true
		if event.physical_keycode == KEY_Q:
			_put_down = true


func _physics_process(delta: float) -> void:
	if not grab.held:
		grab.hand_slot = -1
	_timer -= delta
	if _pending_slot >= 0:
		_inventory_action(_pending_slot, _pending_action)
		_pending_slot = -1
	var text := ""
	if placement.ghost:
		_focus(null)
		text = "Можно поставить" if placement.valid else "Нет опоры или место занято"
		text += "    [G] Сетка " + ("вкл" if placement.snap else "выкл")
		text += "\nКолесо   Вращать     ЛКМ   Поставить     ПКМ   Отмена"
	elif Input.mouse_mode == Input.MOUSE_MODE_CAPTURED and not inspect_view.visible:
		text = _interact(_requested)
		if _timer > 0 and _panel.is_empty():
			text = _notice + "\n" + text
	else:
		_focus(null)
	_menu_requested = false
	_chosen_id = ""
	_requested = false
	_drag_requested = false
	_put_down = false
	_pickup = false
	if text != _prompt:
		_prompt = text
		prompt_changed.emit(text)


func _interact(requested: bool) -> String:
	if not _panel.is_empty():
		if requested:
			_panel = ""
			return ""
		return _panel + "\n[E] Закрыть"
	if _seat:
		camera.global_position = _seat.global_position + Vector3.UP * _seat.item_data.seat_height
		if requested:
			camera.position = _standing_position
			owner.seated = false
			_seat = null
			return ""
		return "[E] Встать"
	if _pickup and grab.held and grab.held.get("item_data") and grab.held.item_data.actions & Actions.COLLECT:
		collect(grab.held, grab.hand_slot)
		return ""
	if grab.held and _put_down:
		_focus(null)
		placement.begin()
		return ""
	if grab.held and not grab.in_hand:
		if requested:
			grab.release()
			return ""
		return _move_prompt()

	force_raycast_update()
	var target := get_collider() as Node
	var options: Array[Dictionary] = []
	var actions := target.get_node_or_null("Actions") as Actions if target else null
	var can_drag: bool = target and target.is_in_group("grabbable") and not grab.held
	var can_collect: bool = not grab.held and actions and (actions.data.actions & Actions.COLLECT) != 0
	if _pickup and can_collect:
		_focus(null)
		collect(target)
		return ""
	if can_drag and _drag_requested:
		_focus(null)
		grab.take(target, true)
		return _move_prompt()
	if actions:
		_append_options(options, actions, false)
	elif target and target.has_method("interaction_prompt") and target.has_method("interact"):
		options.append({"id": str(target.get_instance_id()) + "/interact", "label": target.interaction_prompt(), "run": target.interact})
	elif can_drag:
		options.append({"id": str(target.get_instance_id()) + "/move", "label": "Перемещать", "run": grab.take.bind(target)})
	var world_count := options.size()
	_focus(target if world_count else null)
	var hand_title := "Предмет"
	if grab.held:
		var hand_actions := grab.held.get_node_or_null("Actions") as Actions
		if hand_actions:
			hand_title = hand_actions.data.item_name
			_append_options(options, hand_actions, true)
		options.append({"id": str(grab.held.get_instance_id()) + "/put", "label": "Разместить", "run": placement.begin})
	# Rebuild choices on the physics tick so a stale click cannot affect a different item.
	if not _chosen_id.is_empty():
		for option in options:
			if option.id == _chosen_id:
				_focus(null)
				option.run.call()
				return ""
		notify_player("Действие больше недоступно")
		return ""
	if options.is_empty():
		return ""
	if _menu_requested:
		var title: String = actions.data.item_name if actions else "Действия"
		action_menu.present(options, world_count, title, hand_title)
		return ""
	if requested:
		_focus(null)
		options[0].run.call()
		return ""
	var text: String = "[E] " + options[0].label
	if options.size() > 1:
		text += "    [ПКМ] Все действия"
	if can_collect:
		text += "\n[G] В рюкзак"
	if can_drag:
		text += "   [ЛКМ] Тащить"
	if grab.held:
		text += "\n[Q] Разместить"
	return text


func _append_options(options: Array[Dictionary], actions: Actions, held: bool) -> void:
	var choices := actions.choices(grab.held != null, held)
	for action in choices:
		var id := "%d/%d/%d" % [actions.get_instance_id(), action, int(held)]
		var run := actions.perform.bind(action, self)
		if held and grab.hand_slot >= 0:
			if action == Actions.COLLECT:
				choices[action] = "Убрать"
			elif action in [Actions.CONSUME, Actions.FILL, Actions.USE, Actions.READ, Actions.POWER]:
				run = _inventory_action.bind(grab.hand_slot, "use/" + str(action))
		options.append({"id": id, "label": choices[action], "run": run})


func notify_player(message: String) -> void:
	if inventory_ui and inventory_ui.opened:
		inventory_ui.message(message)
	_notice = message
	_timer = 1.8


func show_text(title: String, message: String) -> void:
	_panel = title + "\n" + message


func collect(item, preferred := -1) -> bool:
	if grab.held == item and grab.hand_slot >= 0:
		grab.clear_hand()
		active_slot = -1
		inventory_ui.refresh()
		return true
	var storage = item.get_node("Actions").storage
	if storage and not storage.stacks.is_empty():
		notify_player("Сначала освободите контейнер")
		return false
	var dest := pack.destination(item, preferred)
	if dest < 0:
		notify_player("Превышен лимит веса" if dest == -2 else "Нет свободных ячеек")
		return false
	if grab.held == item:
		grab.clear_hand()
	var actions = item.get_node("Actions")
	actions.play_sound(item.item_data.pickup_sound)
	actions.store()
	pack.add(item, dest)
	notify_player("В инвентаре — " + item.item_data.item_name + "   [I]")
	return true


func request_slot(index: int, action: String) -> void:
	_pending_slot = index
	_pending_action = action


func _inventory_action(index: int, action: String) -> void:
	var stack := pack.at(index)
	if action in ["quick", "equip", "select"]:
		_select_slot(index)
		if action != "select":
			inventory_ui.set_open(false)
		return
	if not stack:
		notify_player("Ячейка пуста")
		return
	var body: RigidBody3D = stack.items.back()
	var state := body.get_node("Actions") as Actions
	var flags := state.data.actions
	var requested_kind := 0
	if action.begins_with("use/"):
		requested_kind = action.trim_prefix("use/").to_int()
		action = "use"
	match action:
		"split":
			if not pack.split(index):
				notify_player("Нужна свободная ячейка")
		"drop":
			if not state.data.can_drop:
				notify_player("Этот предмет нельзя выбросить")
			elif not grab.place(body):
				notify_player("Нет свободного места")
			else:
				pack.take(index)
				state.restore()
		"use":
			var choices := state.choices(true, true)
			for kind in [Actions.CONSUME, Actions.FILL, Actions.USE, Actions.READ, Actions.POWER]:
				if not choices.has(kind) or (requested_kind and requested_kind != kind):
					continue
				if kind == Actions.FILL and pack.weight() + state.data.capacity_ml / 1000.0 > pack.max_weight + 0.00001:
					notify_player("Превышен лимит веса")
					return
				if kind == Actions.CONSUME and (flags & Actions.FILL) == 0:
					pack.take(index)
				elif kind == Actions.READ:
					inventory_ui.set_open(false)
				elif stack.items.size() > 1:
					var dest := pack.free_slot()
					if dest < 0:
						notify_player("Нужна свободная ячейка")
						return
					pack.add(pack.take(index), dest)
				state.perform(kind, self)
				pack.changed.emit()
				return
			notify_player("Нет доступного действия")


func remove_item(item) -> void:
	if grab.held == item and grab.hand_slot >= 0:
		pack.take(grab.hand_slot)
	if grab.held == item:
		grab.clear_hand()
	item.queue_free()


func has_key(code: String) -> bool:
	if code.is_empty():
		return false
	if grab.held and grab.held.get("item_data") and grab.held.item_data.item_id == code:
		return true
	for stack in pack.stacks:
		if stack.items[0].item_data.item_id == code:
			return true
	return false


func install(code: String) -> bool:
	if code.is_empty():
		return false
	if grab.held and grab.held.get("item_data") and grab.held.item_data.item_id == code:
		remove_item(grab.held)
		return true
	for stack in pack.stacks:
		if stack.items[0].item_data.item_id == code:
			pack.take(stack.slot).queue_free()
			return true
	return false


func sit(item) -> void:
	_seat = item
	_standing_position = camera.position
	owner.seated = true
	camera.global_position = item.global_position + Vector3.UP * item.item_data.seat_height


func _move_prompt() -> String:
	var action := "Отпустите ЛКМ, чтобы положить" if grab.mouse_drag else "[E] Положить   [ЛКМ] Бросить"
	if grab.held.get("item_data") and not grab.held.item_data.can_drop:
		action = "[E] Положить"
	return action + "   [Q] Разместить\n[Колесо] Расстояние   [R] Вращать"


func _focus(target: Object) -> void:
	if _focused == target:
		return
	if is_instance_valid(_focused) and _focused.has_method("set_focused"):
		_focused.set_focused(false)
	_focused = target
	var actions := target.get_node_or_null("Actions") as Actions if target else null
	icon_changed.emit(actions.data.icon if actions else null)
	if target and target.has_method("set_focused"):
		target.set_focused(true)
