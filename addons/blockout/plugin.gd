@tool
extends EditorPlugin

var dock: EditorDock
var button: Button
var gizmos: EditorNode3DGizmoPlugin


func _enter_tree() -> void:
	gizmos = preload("res://addons/blockout/gizmo.gd").new()
	add_node_3d_gizmo_plugin(gizmos)
	dock = preload("res://addons/blockout/dock.gd").new()
	add_dock(dock)
	button = Button.new()
	button.text = "Blockout"
	button.flat = true
	button.tooltip_text = "Открыть Blockout (Ctrl/Cmd + Shift + B)"
	button.pressed.connect(_show_panel)
	add_tool_menu_item("Blockout", _show_panel)
	add_control_to_container(CONTAINER_SPATIAL_EDITOR_MENU, button)


func _show_panel() -> void:
	EditorInterface.set_main_screen_editor("3D")
	dock.make_visible()


func _shortcut_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.physical_keycode == KEY_B and event.shift_pressed and event.is_command_or_control_pressed():
			get_viewport().set_input_as_handled()
			_show_panel()


func _exit_tree() -> void:
	remove_tool_menu_item("Blockout")
	remove_control_from_container(CONTAINER_SPATIAL_EDITOR_MENU, button)
	button.queue_free()
	remove_dock(dock)
	dock.queue_free()
	remove_node_3d_gizmo_plugin(gizmos)
	gizmos = null
