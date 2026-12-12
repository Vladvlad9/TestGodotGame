extends CanvasLayer


func _process(_delta: float) -> void:
	visible = Input.mouse_mode == Input.MOUSE_MODE_CAPTURED


func show_prompt(text: String) -> void:
	$Prompt.text = text


func _unhandled_key_input(event: InputEvent) -> void:
	if not event.pressed or event.echo or event.keycode != KEY_F11:
		return
	var window := get_window()
	if window.mode == Window.MODE_FULLSCREEN:
		window.mode = Window.MODE_MAXIMIZED
	else:
		window.mode = Window.MODE_FULLSCREEN
	get_viewport().set_input_as_handled()


func show_item_icon(icon: Texture2D) -> void:
	$ItemIcon.texture = icon
