extends CanvasLayer

signal chosen(id: String)

@onready var scroll: ScrollContainer = $Backdrop/Center/Frame/Scroll
@onready var list: VBoxContainer = $Backdrop/Center/Frame/Scroll/List
var buttons: Array[Button] = []


func _ready() -> void:
	$Backdrop.gui_input.connect(_outside)


func present(options: Array[Dictionary], world_count: int, title: String, hand: String) -> void:
	buttons.clear()
	for child in list.get_children():
		list.remove_child(child)
		child.queue_free()
	for i in options.size():
		if i == 0 or i == world_count:
			var heading := Label.new()
			heading.text = title if i < world_count else "В руке · " + hand
			heading.add_theme_color_override("font_color", Color("66e5c4"))
			heading.custom_minimum_size.y = 34
			heading.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			heading.clip_text = true
			list.add_child(heading)
		var button := Button.new()
		button.text = "  " + (str(i+1) if i < 9 else " ") + "    " + options[i].label
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		button.custom_minimum_size.y = 40
		button.clip_text = true
		button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		button.pressed.connect(_choose.bind(options[i].id))
		button.mouse_entered.connect(button.grab_focus)
		list.add_child(button)
		buttons.append(button)
	var hint := Label.new()
	hint.text = "ПКМ или Esc — закрыть"
	hint.add_theme_font_size_override("font_size", 14)
	hint.add_theme_color_override("font_color", Color("9eb5c3"))
	list.add_child(hint)
	scroll.custom_minimum_size = Vector2(350, minf(550, list.get_combined_minimum_size().y + 4))
	scroll.scroll_vertical = 0
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	show()
	buttons.front().grab_focus()


func dismiss() -> void:
	hide()
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _choose(id: String) -> void:
	if visible:
		dismiss()
		chosen.emit(id)


func _outside(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		get_viewport().set_input_as_handled()
		dismiss()


func _input(event: InputEvent) -> void:
	if not visible:
		return
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_RIGHT:
		dismiss()
	elif event is InputEventKey and event.pressed and not event.echo:
		var code: int = event.physical_keycode
		if event.is_action_pressed("ui_cancel") or code == KEY_I:
			dismiss()
		elif code >= KEY_1 and code <= KEY_9:
			var index := code - KEY_1
			if index < buttons.size():
				buttons[index].pressed.emit()
		elif code == KEY_E:
			var focused := get_viewport().gui_get_focus_owner()
			if focused in buttons:
				focused.pressed.emit()
		else:
			return
	else:
		return
	get_viewport().set_input_as_handled()
