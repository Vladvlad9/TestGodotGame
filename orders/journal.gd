extends CanvasLayer

const Order = preload("res://orders/order.gd")
const Task = preload("res://orders/task.gd")
const Actions = preload("res://items/actions.gd")
const EVENTS := {Task.Kind.READ: Actions.READ, Task.Kind.OPEN: Actions.OPEN,
	Task.Kind.INSPECT: Actions.INSPECT, Task.Kind.USE: Actions.USE}

signal completed(order: Order, payout: int)

## Заказы уровня в порядке прохождения. Первый активен сразу.
@export var orders: Array[Order] = []
@export var inventory_path := NodePath("../Player/Inventory")
var balance := 0
var index := 0
var active: Order
var counts: Array[int] = []
var ready_to_submit := false
var payout := 0
var _seen := {}
var _sources := {}
var _expanded := true
var _error := ""
var _receipt := ""
var _panel := PanelContainer.new()
var _header := Label.new()
var _body := RichTextLabel.new()
var _footer := Label.new()


func _ready() -> void:
	add_to_group("order_journals")
	_build_ui()
	_start()


func _start() -> void:
	for source in _sources.values():
		if is_instance_valid(source) and source.changed.is_connected(_refresh):
			source.changed.disconnect(_refresh)
	_sources.clear()
	_seen.clear()
	counts.clear()
	_error = ""
	ready_to_submit = false
	active = orders[index] if index < orders.size() else null
	if index < orders.size() and (not active or active.tasks.is_empty()):
		_error = "У заказа нет заданий."
	elif active:
		for i in active.tasks.size():
			var task := active.tasks[i]
			if not task or not task.item or task.item.item_id.is_empty() or task.quantity < 1:
				_error = "Проверьте предмет и количество в задании %d." % (i + 1)
				break
			if EVENTS.has(task.kind):
				_seen[i] = {}
				continue
			var source := get_node_or_null(inventory_path)
			if task.kind == Task.Kind.PACK:
				var target := get_parent().get_node_or_null(task.container_path)
				source = target.get_node_or_null("Actions/Storage") if target else null
			if not source or not source.has_method("transfer"):
				_error = "Не найден инвентарь или контейнер для задания %d." % (i + 1)
				break
			_sources[i] = source
			if not source.changed.is_connected(_refresh):
				source.changed.connect(_refresh)
	if not _error.is_empty():
		push_warning(_error)
	_refresh()


func record_action(item: RigidBody3D, action: int) -> void:
	if not active or not _error.is_empty() or not get_parent().is_ancestor_of(item):
		return
	for i in _seen:
		var task := active.tasks[i]
		if EVENTS[task.kind] == action and item.item_data.item_id == task.item.item_id:
			_seen[i][item.get_instance_id()] = true
	_refresh()


func _refresh() -> void:
	payout = 0
	if not active or not _error.is_empty():
		_draw_order()
		return
	payout = active.reward
	ready_to_submit = true
	counts.resize(active.tasks.size())
	for i in active.tasks.size():
		var task := active.tasks[i]
		var count := 0
		if _seen.has(i):
			count = _seen[i].size()
		elif is_instance_valid(_sources[i]):
			for stack in _sources[i].stacks:
				for body in stack.items:
					if body.item_data.item_id == task.item.item_id:
						count += 1
		counts[i] = mini(count,task.quantity)
		if task.optional:
			if count >= task.quantity:
				payout += task.bonus
		elif count < task.quantity:
			ready_to_submit = false
	_draw_order()


func submit() -> void:
	_refresh()
	if not active or not ready_to_submit:
		return
	var finished := active
	var earned := payout
	balance += earned
	_receipt = "%s  ·  +%d ₽" % [finished.title,earned]
	index += 1
	_start()
	completed.emit(finished,earned)


func toggle_journal() -> void:
	_expanded = not _expanded
	_draw_order()


func _unhandled_input(event: InputEvent) -> void:
	if not event is InputEventKey or not event.pressed or event.echo or Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		return
	match event.physical_keycode:
		KEY_J:
			toggle_journal()
		KEY_K:
			if _expanded and ready_to_submit:
				submit()
		KEY_PAGEUP, KEY_PAGEDOWN:
			_body.get_v_scroll_bar().value += 120 if event.physical_keycode == KEY_PAGEDOWN else -120
		_:
			return
	get_viewport().set_input_as_handled()


func _build_ui() -> void:
	var anchor := VBoxContainer.new()
	add_child(anchor)
	anchor.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	anchor.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	anchor.offset_right = -20
	anchor.offset_left = -378
	anchor.offset_top = 20
	anchor.mouse_filter = Control.MOUSE_FILTER_IGNORE
	anchor.add_child(_panel)
	_panel.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	_body.size.x = 328
	_header.size.x = 328
	_footer.size.x = 328
	var style := StyleBoxFlat.new()
	style.bg_color = Color("101c29ed")
	style.set_corner_radius_all(10)
	style.set_content_margin_all(15)
	_panel.add_theme_stylebox_override("panel",style)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation",9)
	_panel.add_child(column)
	column.add_child(_header)
	_header.add_theme_color_override("font_color",Color("fac577"))
	_header.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(_body)
	_body.add_theme_font_size_override("normal_font_size",15)
	column.add_child(_footer)
	_footer.add_theme_color_override("font_color",Color("81ead2"))
	_footer.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	for control in [_panel,column,_header,_body,_footer]:
		control.mouse_filter = Control.MOUSE_FILTER_IGNORE


func _draw_order() -> void:
	_panel.visible = not orders.is_empty()
	_body.visible = _expanded
	_footer.visible = _expanded
	_header.text = "ЗАКАЗ %02d    ·    %d ₽    [J]" % [index + 1,balance] if active else "ИТОГО    ·    %d ₽    [J]" % balance
	_body.clear()
	_footer.text = ""
	if not _error.is_empty():
		_body.add_text(_error)
	elif not active:
		_body.add_text(_receipt)
		_footer.text = "Все заказы выполнены"
	else:
		_body.add_text("%s   ·   %d ₽\n%s\n%s\n" % [active.title,active.reward,active.customer,active.description])
		for i in active.tasks.size():
			var task := active.tasks[i]
			var done := counts[i] == task.quantity
			_body.push_color(Color("81ead2") if done else Color("f1f5fa"))
			var suffix := "  ·  бонус +%d ₽" % task.bonus if task.optional else ""
			_body.add_text("\n%d/%d   %s%s" % [counts[i],task.quantity,task.title,suffix])
			_body.pop()
		_footer.text = "[K] Сдать заказ  ·  %d ₽" % payout if ready_to_submit else "Выполните обязательные задания"
	_body.custom_minimum_size = Vector2(328,mini(390,_body.get_content_height()+8))
	if _body.get_content_height() > 390:
		_footer.text += "   PgUp / PgDn"

