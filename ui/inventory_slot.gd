extends Control

var ui
var index: int
var highlight := false


func _ready() -> void:
	mouse_entered.connect(_hover.bind(true))
	mouse_exited.connect(_hover.bind(false))


func _hover(value: bool) -> void:
	highlight = value
	queue_redraw()


func _draw() -> void:
	var stack = ui.stack_at(index)
	var selected: bool = ui.selected == index if ui.opened else ui.interaction.active_slot == index
	var border := Color("58debd") if selected else Color("506876") if highlight else Color("334656")
	var fill := Color("1b4545") if selected else Color("263c4b") if highlight else Color("152533ef")
	draw_style_box(ui.box(fill, border, 9, 2 if selected else 1), Rect2(Vector2.ZERO, size))
	if index < 9:
		draw_string(ThemeDB.fallback_font, Vector2(7, 16), str(index+1), 0, -1, 12, Color("a9c5d0"))
	if not stack:
		return
	var body = stack.items.back()
	var data = body.item_data
	var side := size.x * 0.62
	var center := size / 2
	if data.icon:
		draw_texture_rect(data.icon, Rect2(center - Vector2.ONE * side/2, Vector2.ONE * side), false)
	else:
		draw_set_transform(center, 0, Vector2.ONE * side / 48)
		_symbol(data)
		draw_set_transform(Vector2.ZERO)
	if stack.items.size() > 1:
		draw_string(ThemeDB.fallback_font, Vector2(0,size.y-9), str(stack.items.size()), HORIZONTAL_ALIGNMENT_RIGHT, size.x-7, 15)
	if data.max_durability:
		var ratio: float = float(body.get_node("Actions").durability) / data.max_durability
		draw_rect(Rect2(7,size.y-6,size.x-14,3), Color("452f38"))
		draw_rect(Rect2(7,size.y-6,(size.x-14)*ratio,3), Color("64dfbd") if ratio > 0.25 else Color("ff8663"))


func _symbol(data) -> void:
	match data.item_id:
		"coffee_mug":
			draw_arc(Vector2(11,0), 10, -PI/2, PI/2, 24, Color("51bcb6"), 5, true)
			draw_style_box(ui.box(Color("2aa6a6"), Color("51bcb6"), 5, 1), Rect2(-20,-14,32,32))
			draw_rect(Rect2(-19,-13,30,4), Color("ffe6bc"))
			draw_rect(Rect2(-16,-6,3,15), Color("78dfce"))
		"brass":
			var gold := Color("ffc35a")
			draw_arc(Vector2(-11,-9), 9, 0, TAU, 30, gold, 5, true)
			draw_line(Vector2(-5,-3),Vector2(17,19),gold,6,true)
			for k in [7,14]:
				draw_line(Vector2(k,k+2),Vector2(k+7,k-5),gold,5,true)
		"red_cube":
			for face in [[-19,-9,0,0,0,21,-19,11], [0,0,19,-9,19,11,0,21], [-19,-9,0,-18,19,-9,0,0]]:
				var points := PackedVector2Array()
				for j in range(0,8,2):
					points.append(Vector2(face[j],face[j+1]))
				draw_colored_polygon(points, data.color.lightened(0.3) if face[1] == -9 and face[3] == -18 else data.color.darkened(0.27) if face[0] == 0 else data.color)
		_:
			draw_circle(Vector2.ZERO,20,data.color.darkened(0.35))
			draw_string(ThemeDB.fallback_font,Vector2(-20,7),data.item_name.left(1),HORIZONTAL_ALIGNMENT_CENTER,40,21)


var _select_on_release := false


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if not event.pressed:
			if _select_on_release and Rect2(Vector2.ZERO, size).has_point(event.position):
				ui.execute("select")
			_select_on_release = false
			return
		_select_on_release = not ui.container and index < 9 and not event.double_click
	if event is InputEventMouseButton and event.pressed:
		ui.select(index)
		if event.button_index == MOUSE_BUTTON_RIGHT:
			ui.context(index)
		elif event.double_click and event.button_index == MOUSE_BUTTON_LEFT:
			ui.execute("quick")
		accept_event()


func _get_drag_data(_pos: Vector2) -> Variant:
	_select_on_release = false
	if not ui.stack_at(index):
		return null
	var preview := Label.new()
	preview.text = ui.stack_at(index).label()
	preview.add_theme_stylebox_override("normal",ui.box(Color("162332"),Color("58debd"),6,1))
	set_drag_preview(preview)
	return index


func _can_drop_data(_pos: Vector2, data: Variant) -> bool:
	return data is int and data != index and ui.stack_at(data) != null


func _drop_data(_pos: Vector2, data: Variant) -> void:
	ui.move_slot(data,index)
