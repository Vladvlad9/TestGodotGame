extends CanvasLayer

const Slot = preload("res://ui/inventory_slot.gd")
const Actions = preload("res://items/actions.gd")
const TEXT := Color("f0f6f7")
const MUTED := Color("9eb5c3")
const MINT := Color("66e5c4")
const PANEL := Vector2(1100, 496)
@onready var surface: Control = $Surface
@onready var menu: PopupMenu = $Menu
@onready var pack = $"../Inventory"
@onready var interaction = $"../Camera3D/Interaction"
var slots: Array[Control] = []
var container: Actions
var opened := false
var selected := 0
var origin := Vector2.ZERO
var status := ""
var commands: Array[String] = []
var description := Label.new()


func _ready() -> void:
	for i in pack.capacity:
		_add_slot()
	surface.add_child(description)
	description.mouse_filter = Control.MOUSE_FILTER_IGNORE
	description.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	description.add_theme_color_override("font_color", MUTED)
	description.size = Vector2(274, 84)
	description.clip_text = true
	description.max_lines_visible = 4
	surface.draw.connect(_paint)
	surface.resized.connect(_layout)
	pack.changed.connect(refresh)
	menu.id_pressed.connect(_menu_clicked)
	_layout()


func _add_slot() -> void:
	var slot := Slot.new()
	slot.index = slots.size()
	slot.ui = self
	slots.append(slot)
	surface.add_child(slot)


func stack_at(index: int):
	if index < pack.capacity:
		return pack.at(index)
	return container.storage.at(index - pack.capacity) if container else null


func open_storage(state: Actions) -> void:
	if opened or not state.storage:
		return
	container = state
	container.storage.changed.connect(refresh)
	container.tree_exiting.connect(_close_storage)
	var lid = state.item.get_node("Opening")
	if not lid.opened:
		lid.toggle()
	state.play_sound(state.data.use_sound)
	for i in state.storage.capacity:
		_add_slot()
	set_open(true)


func _close_storage() -> void:
	set_open(false, true)


func _detach_storage(exiting: bool) -> void:
	container.storage.changed.disconnect(refresh)
	container.tree_exiting.disconnect(_close_storage)
	if not exiting and not container.item.is_queued_for_deletion() and container.item.is_inside_tree():
		var lid = container.item.get_node("Opening")
		if lid.opened:
			lid.toggle()
		container.play_sound(container.data.use_sound)
	while slots.size() > pack.capacity:
		var slot: Control = slots.pop_back()
		slot.hide()
		slot.queue_free()
	container = null
	selected = 0


func move_slot(source: int, dest: int) -> void:
	if not opened or not stack_at(source) or dest < 0 or dest >= slots.size():
		return
	var from_pack: bool = source < pack.capacity
	var to_pack: bool = dest < pack.capacity
	if from_pack == to_pack:
		if from_pack:
			pack.move(source, dest)
		else:
			container.storage.move(source - pack.capacity, dest - pack.capacity)
		select(dest)
	else:
		_transfer(source, dest)


func _transfer(index: int, dest := -1, single := false) -> void:
	var from_pack: bool = index < pack.capacity
	var source = pack if from_pack else container.storage
	var target = container.storage if from_pack else pack
	var local_index: int = index if from_pack else index - pack.capacity
	var target_index: int = dest - pack.capacity if from_pack and dest >= 0 else dest
	var error: String = source.transfer(local_index, target, target_index, single)
	if not error.is_empty():
		message(error)
	else:
		select(dest if dest >= 0 else index)


func _input(event: InputEvent) -> void:
	if $"../ActionMenu".visible or $"../Inspect".visible or $"../Camera3D/Placement".ghost:
		return
	if not event is InputEventKey or not event.pressed or event.echo or menu.visible:
		return
	var code: int = event.physical_keycode
	if code == KEY_I or (opened and code == KEY_ESCAPE):
		set_open(not opened)
	elif code >= KEY_1 and code <= KEY_9:
		select(code - KEY_1)
		if not container:
			execute("select")
	elif opened:
		match code:
			KEY_Q: execute("single" if container else "drop")
			KEY_E, KEY_ENTER: execute("quick")
			KEY_RIGHT: select((selected + 1) % slots.size())
			KEY_LEFT: select(posmod(selected - 1, slots.size()))
			KEY_UP: select(posmod(selected - 9, slots.size()))
			KEY_DOWN: select((selected + 9) % slots.size())
			_: return
	else:
		return
	get_viewport().set_input_as_handled()


func set_open(value: bool, exiting := false) -> void:
	if opened == value:
		return
	opened = value
	if not opened and container:
		_detach_storage(exiting)
	menu.hide()
	status = ""
	interaction._panel = ""
	interaction._requested = false
	interaction._drag_requested = false
	interaction._put_down = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if value else Input.MOUSE_MODE_CAPTURED
	surface.mouse_filter = Control.MOUSE_FILTER_STOP if value else Control.MOUSE_FILTER_IGNORE
	if value and not pack.at(selected) and not pack.stacks.is_empty():
		selected = pack.stacks.front().slot
	_layout()


func _layout() -> void:
	origin = ((surface.size - PANEL) / 2).floor()
	for i in slots.size():
		var slot := slots[i]
		slot.visible = opened or i < 9
		slot.mouse_filter = Control.MOUSE_FILTER_STOP if opened else Control.MOUSE_FILTER_IGNORE
		slot.size = Vector2.ONE * (72 if opened else 54)
		var row := floori(i / 9.0)
		if container:
			var local_index: int = i if i < pack.capacity else i - pack.capacity
			slot.size = Vector2(50,50)
			slot.position = origin + Vector2((30 if i < pack.capacity else 572) + (local_index % 9)*56, 144 + floori(local_index / 9.0)*56)
		elif opened:
			slot.position = origin + Vector2(30 + (i % 9)*79, [132, 249, 328][row])
		else:
			slot.position = Vector2(surface.size.x/2 - 267 + i*60, surface.size.y-74)
	description.position = origin + Vector2(788, 196)
	refresh()


func refresh() -> void:
	var stack = stack_at(selected)
	description.visible = opened and not container and stack != null
	if stack:
		description.text = stack.items.back().item_data.description
	for slot in slots:
		slot.queue_redraw()
	surface.queue_redraw()


func select(index: int) -> void:
	selected = index
	status = ""
	refresh()


func message(text: String) -> void:
	status = text
	surface.queue_redraw()


func execute(command: String) -> void:
	if container:
		if command == "split":
			var source = pack if selected < pack.capacity else container.storage
			var index: int = selected if selected < pack.capacity else selected - pack.capacity
			if not source.split(index):
				message("Нужна свободная ячейка")
		else:
			_transfer(selected, -1, command == "single")
		return
	interaction.request_slot(selected, command)


func _option(title: String, command: String) -> void:
	menu.add_item(title,commands.size())
	commands.append(command)


func context(index: int) -> void:
	var stack = stack_at(index)
	if not stack:
		return
	select(index)
	menu.clear()
	commands.clear()
	if container:
		_option("Переложить", "quick")
		if stack.items.size() > 1:
			_option("Переложить один", "single")
			_option("Разделить пополам", "split")
	else:
		var body = stack.items.back()
		var state = body.get_node("Actions")
		var choices: Dictionary = state.choices(false,false)
		if choices.has(Actions.HAND) or choices.has(Actions.MOVE):
			_option("Взять в руку" if choices.has(Actions.HAND) else "Перемещать", "equip")
		for kind in [Actions.CONSUME, Actions.FILL, Actions.USE, Actions.READ, Actions.POWER]:
			if choices.has(kind):
				_option(choices[kind],"use/" + str(kind))
		if stack.items.size() > 1:
			_option("Разделить пополам", "split")
		if body.item_data.can_drop:
			_option("Выбросить один", "drop")
	if not commands.is_empty():
		if menu.is_embedded():
			menu.position = Vector2i(get_viewport().get_mouse_position())
		else:
			menu.position = DisplayServer.mouse_get_position()
		menu.reset_size()
		menu.popup()


func _menu_clicked(id: int) -> void:
	execute(commands[id])


func box(fill: Color, edge: Color, radius: int, width: int) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.border_color = edge
	style.set_border_width_all(width)
	style.set_corner_radius_all(radius)
	return style


func _text(x: float, y: float, value: String, size := 16, color := TEXT, width := -1) -> void:
	surface.draw_string(ThemeDB.fallback_font, origin + Vector2(x,y), value, HORIZONTAL_ALIGNMENT_LEFT, width, size, color)


func _paint() -> void:
	if not opened:
		return
	surface.draw_rect(Rect2(Vector2.ZERO,surface.size), Color("06101bbc"))
	surface.draw_style_box(box(Color("0e1b28"),Color("354a59"),18,1),Rect2(origin,PANEL))
	if container:
		_paint_storage()
		return
	surface.draw_style_box(box(Color("152736"),Color("324855"),12,1),Rect2(origin+Vector2(764,24),Vector2(312,384)))
	_text(30,57,"Инвентарь",31)
	_text(248,54,"%d / %d ячеек" % [pack.stacks.size(),pack.capacity],16,MUTED)
	var ratio: float = pack.weight()/pack.max_weight
	_text(501,43,"Вес   %.2f / %.2f кг" % [pack.weight(),pack.max_weight],16)
	surface.draw_rect(Rect2(origin+Vector2(501,56),Vector2(233,5)),Color("314955"))
	surface.draw_rect(Rect2(origin+Vector2(501,56),Vector2(233*minf(1,ratio),5)),MINT if ratio < 0.9 else Color("ffaa5c"))
	_text(30,116,"БЫСТРЫЙ ДОСТУП    /    1–9",14,MINT)
	_text(30,236,"РЮКЗАК",14,MUTED)
	var stack = stack_at(selected)
	if stack:
		var body = stack.items.back()
		var data = body.item_data
		var state = body.get_node("Actions")
		_text(788,62,data.category.to_upper(),14,MINT,266)
		_text(788,103,data.item_name,26,TEXT,266)
		_text(788,134,data.rarity,16,MUTED)
		_text(788,169,"%.2f кг   •   %d шт." % [body.mass * stack.items.size(),stack.items.size()],17)
		if data.max_durability:
			_text(788,306,"Прочность   %d / %d" % [state.durability,data.max_durability])
		if data.actions & Actions.FILL:
			_text(788,334,"Вода   %d / %d мл" % [data.capacity_ml if state.full else 0,data.capacity_ml])
		_text(788,381,"Цена   %d" % data.price if data.can_sell else "Не продаётся",16,MINT)
	else:
		_text(788,68,"Свободная ячейка",20)
		_text(788,105,"Перетащите сюда предмет",16,MUTED)
	_text(30,441,status if status else "ЛКМ   Выбрать и перетащить        ПКМ   Действия        Q   Выбросить",16,MINT if status else TEXT)
	_text(30,472,"E   Взять или использовать",15,MUTED)
	_text(904,468,"I / Esc   Закрыть",16,MUTED)


func _paint_storage() -> void:
	_paint_side(pack, 30, "Рюкзак", MINT)
	_paint_side(container.storage, 572, container.data.item_name, Color("f7bd78"))
	surface.draw_line(origin + Vector2(550,31), origin + Vector2(550,367), Color("334656"), 1)
	var stack = stack_at(selected)
	if stack:
		var body = stack.items.back()
		_text(30,405,stack.label() + "     •     %.2f кг" % (body.mass * stack.items.size()),18,TEXT,1030)
	else:
		_text(30,405,"Перетащите предмет в свободную ячейку",17,MUTED)
	_text(30,441,status if status else "E или двойной щелчок   Переложить     •     Q   По одному     •     ПКМ   Действия",16,MINT if status else TEXT)
	_text(30,472,"Первая строка рюкзака — быстрый доступ",15,MUTED)
	_text(904,468,"I / Esc   Закрыть",16,MUTED)


func _paint_side(bag, x: int, title: String, accent: Color) -> void:
	_text(x,58,title,28,accent,335)
	_text(x+356,55,"%d / %d ячеек" % [bag.stacks.size(),bag.capacity],16,MUTED)
	_text(x,93,"%.2f / %.2f кг" % [bag.weight(),bag.max_weight],16)
	var ratio := clampf(bag.weight()/bag.max_weight,0,1)
	surface.draw_rect(Rect2(origin+Vector2(x,111),Vector2(498,5)),Color("314955"))
	surface.draw_rect(Rect2(origin+Vector2(x,111),Vector2(498*ratio,5)),accent)
