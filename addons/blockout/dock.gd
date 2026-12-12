@tool
extends EditorDock

const Builder = preload("res://addons/blockout/builder.gd")
const Box = preload("res://addons/blockout/blockout_box.gd")
const COLORS := ["8795a7", "5088b5", "f59138", "40b790", "db525d", "f2cc52"]
var controls := {}
var texture_picker := EditorResourcePicker.new()
var picker := ColorPickerButton.new()
var body: VBoxContainer
var status := Label.new()
var section: VBoxContainer


func _init() -> void:
	title = "Blockout"
	layout_key = "BlockoutTools"
	default_slot = DOCK_SLOT_RIGHT_UL
	icon_name = "BoxMesh"
	custom_minimum_size.x = 234 * EditorInterface.get_editor_scale()
	var layout := VBoxContainer.new()
	add_child(layout)
	tabs.size_flags_vertical = Control.SIZE_EXPAND_FILL
	layout.add_child(tabs)
	tabs.get_tab_bar().add_theme_font_size_override("font_size", roundi(12 * EditorInterface.get_editor_scale()))
	_page("Стройка")
	_heading("Блоки")
	var grid := GridContainer.new()
	grid.columns = 2
	body.add_child(grid)
	for kind in ["Cube", "Wall", "Floor", "Column"]:
		var names := {"Cube":"Куб", "Wall":"Стена", "Floor":"Пол", "Column":"Колонна"}
		var button := _button(grid, names[kind], create.bind(kind))
		var size: Vector3 = Builder.PRESETS[kind]
		button.tooltip_text = "%s × %s × %s м" % [size.x,size.y,size.z]
	_button(body,"Создать лестницу",create.bind("Stairs"))
	_button(body,"Создать комнату",create.bind("Room"))
	status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	status.text = "Точка создания — центр основания. Пол строится под ней."
	layout.add_child(status)
	_fold("Цвет и разметка", false)
	var colors := HBoxContainer.new()
	section.add_child(colors)
	for code in COLORS:
		var swatch := Button.new()
		swatch.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		swatch.custom_minimum_size = Vector2(18,26)
		var style := StyleBoxFlat.new()
		style.bg_color = Color(code)
		style.set_corner_radius_all(4)
		swatch.add_theme_stylebox_override("normal",style)
		swatch.pressed.connect(picker.set_pick_color.bind(Color(code)))
		colors.add_child(swatch)
	picker.edit_alpha = false
	picker.color = Color(COLORS[0])
	section.add_child(picker)
	_number("grid_size","Сетка",1,0.01,10,0.01)
	_number("snap_step","Шаг",0.1,0.01,2,0.01)
	_check("snap_to_grid","Привязка",true)
	_check("show_grid","Показать сетку",true)
	_check("show_numbers","Размеры на гранях",true)
	_check("collision","Коллизия",true)
	_button(section,"Применить к блокам",apply_selected).tooltip_text = "Изменить цвет, разметку и коллизию выделенных BlockoutBox"
	_fold("Точка создания")
	_number("x","X",0,-10000,10000,0.01)
	_number("y","Y",0,-10000,10000,0.01)
	_number("z","Z",0,-10000,10000,0.01)
	_button(section,"Из центра вида",from_view).tooltip_text = "Пересечение луча из центра 3D-вида с плоскостью на высоте Y"
	_fold("Размеры комнаты")
	_number("width","Ширина",10,2,100,0.1)
	_number("depth","Глубина",10,2,100,0.1)
	_number("height","Высота",3,2.4,20,0.1)
	_check("door","Проём 1,2 × 2,2 м",true)
	_check("ceiling","Потолок",false)
	_fold("Лестница · вдоль −Z")
	_number("count","Ступени",5,1,64,1)
	_number("stairs_width","Ширина",2,0.3,20,0.1)
	_number("rise","Подъём",0.2,0.01,1,0.01)
	_number("tread","Глубина",0.3,0.01,2,0.01)
	_materials()
	_page("Объекты")
	var objects := preload("res://addons/blockout/objects.gd").new()
	objects.name = "Library"
	objects.point = _creation_point
	objects.message.connect(func(text): status.text = text)
	body.add_child(objects)
	_display()
	body = tabs.get_child(0).get_child(0)


const Library = preload("res://addons/blockout/library.gd")
var face := OptionButton.new()
var gallery := ItemList.new()
var tabs := TabContainer.new()
var info := Label.new()


func _page(caption: String) -> void:
	var scroll := ScrollContainer.new()
	scroll.name = caption
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	tabs.add_child(scroll)
	body = VBoxContainer.new()
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 6)
	scroll.add_child(body)
	section = body


func _materials() -> void:
	_page("Материалы")
	_heading("Библиотека · res://textures")
	gallery.custom_minimum_size.y = 145
	gallery.icon_mode = ItemList.ICON_MODE_TOP
	gallery.fixed_icon_size = Vector2i(74,74)
	gallery.fixed_column_width = 100
	gallery.max_columns = 0
	gallery.item_selected.connect(_choose)
	body.add_child(gallery)
	_button(body,"Обновить библиотеку",_scan)
	texture_picker.base_type = "Texture2D"
	texture_picker.tooltip_text = "Перетащите изображение из файловой системы Godot"
	body.add_child(texture_picker)
	info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.add_child(info)
	texture_picker.resource_changed.connect(_describe)
	for caption in ["Весь объект","Справа (+X)","Сверху (+Y)","Спереди (+Z)","Слева (−X)","Снизу (−Y)","Сзади (−Z)"]:
		face.add_item(caption)
	body.add_child(face)
	_number("tile_width","Повтор",1,0.01,20,0.01)
	_number("tile_angle","Поворот",0,-360,360,1)
	controls.tile_angle.suffix = "°"
	_check("guides_on_texture","Разметка поверх",false)
	_button(body,"Применить материал",apply_texture)
	_button(body,"Убрать материал",clear_texture)
	_scan()


func _scan() -> void:
	gallery.clear()
	var paths := []
	Library.collect("res://textures", paths)
	for path in paths:
		var id := gallery.add_item(path.get_file().get_basename().split("_")[0])
		gallery.set_item_metadata(id,path)
		gallery.set_item_tooltip(id,path)
		EditorInterface.get_resource_previewer().queue_resource_preview(path,self,"_preview",id)
	if paths.is_empty():
		info.text = "Добавьте изображения в res://textures и обновите библиотеку."


func _preview(path: String, preview: Texture2D, _small: Texture2D, id: int) -> void:
	if id < gallery.item_count and gallery.get_item_metadata(id) == path:
		gallery.set_item_icon(id,preview)


func _choose(id: int) -> void:
	texture_picker.edited_resource = load(gallery.get_item_metadata(id))
	_describe(texture_picker.edited_resource)


func _describe(image: Resource) -> void:
	info.text = ""
	if image:
		var maps := Library.maps(image)
		info.text = "Цвет"
		var names := {"normal":"рельеф","height":"высота","ao":"AO","gloss":"глянец","spec":"отражение","rough":"шероховатость"}
		for key in maps:
			info.text += " · " + names[key]


func _display() -> void:
	_page("Вид")
	_heading("Отображение в редакторе")
	_check("plain","Режим Blockout",false)
	_check("numbers","Показывать размеры",true)
	_check("wires","Показать коллизии",false)
	for key in ["plain","numbers","wires"]:
		controls[key].toggled.connect(_view)
	var hint := Label.new()
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hint.text = "Отключите режим Blockout, чтобы увидеть материалы. Размеры учитывают настройки разметки блока. Голубые линии показывают форму коллизий."
	body.add_child(hint)


func _view(_enabled := false) -> void:
	Box.preview_plain = controls.plain.button_pressed
	Box.preview_numbers = controls.numbers.button_pressed
	Box.preview_collision = controls.wires.button_pressed
	for block in get_tree().get_nodes_in_group("_blockout_boxes"):
		block._refresh()


func _exit_tree() -> void:
	Box.preview_plain = false
	Box.preview_numbers = true
	Box.preview_collision = false
	for block in get_tree().get_nodes_in_group("_blockout_boxes"):
		block._refresh()


func _collect(node: Node, result: Array) -> void:
	if node is Box:
		if not result.has(node):
			result.append(node)
		return
	for child in node.get_children():
		if child.owner == EditorInterface.get_edited_scene_root():
			_collect(child,result)


func _fold(caption: String, collapsed := true) -> void:
	var fold := FoldableContainer.new()
	fold.title = caption
	fold.folded = collapsed
	body.add_child(fold)
	section = VBoxContainer.new()
	fold.add_child(section)


func _heading(text: String) -> void:
	body.add_child(HSeparator.new())
	var label := Label.new()
	label.text = text
	label.add_theme_color_override("font_color", EditorInterface.get_editor_settings().get_setting("interface/theme/accent_color"))
	body.add_child(label)


func _button(parent: Control, text: String, callback: Callable) -> Button:
	var button := Button.new()
	button.text = text
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.pressed.connect(callback)
	parent.add_child(button)
	return button


func _number(key: String, title_text: String, value: float, minimum: float, maximum: float, step: float) -> void:
	var line := HBoxContainer.new()
	section.add_child(line)
	var label := Label.new()
	label.text = title_text
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	line.add_child(label)
	var number := SpinBox.new()
	number.min_value = minimum
	number.max_value = maximum
	number.step = step
	number.value = value
	if key != "count":
		number.suffix = "м"
	line.add_child(number)
	controls[key] = number


func _check(key: String, caption: String, checked: bool) -> void:
	var check := CheckBox.new()
	check.text = caption
	check.button_pressed = checked
	section.add_child(check)
	controls[key] = check


func _style() -> Dictionary:
	return {
		"color": picker.color,
		"grid_size": controls.grid_size.value,
		"snap_step": controls.snap_step.value,
		"show_grid": controls.show_grid.button_pressed,
		"show_numbers": controls.show_numbers.button_pressed,
		"snap_to_grid": controls.snap_to_grid.button_pressed
	}


func from_view() -> void:
	var viewport := EditorInterface.get_editor_viewport_3d(0)
	var camera := viewport.get_camera_3d()
	var center := viewport.get_visible_rect().size * 0.5
	var root := EditorInterface.get_edited_scene_root() as Node3D
	if not root:
		status.text = "Откройте 3D-сцену."
		return
	var inv := root.global_transform.affine_inverse()
	var origin := inv * camera.project_ray_origin(center)
	var direction := inv.basis * camera.project_ray_normal(center)
	var hit = Plane(Vector3.UP, controls.y.value).intersects_ray(origin, direction)
	if hit == null:
		status.text = "Направьте камеру на плоскость Y."
		return
	controls.x.value = hit.x
	controls.z.value = hit.z
	status.text = "Точка создания обновлена."


func _creation_point() -> Vector3:
	var point := Vector3(controls.x.value,controls.y.value,controls.z.value)
	if controls.snap_to_grid.button_pressed:
		point = point.snapped(Vector3.ONE * controls.snap_step.value)
	return point


func create(kind: String) -> void:
	var root := EditorInterface.get_edited_scene_root() as Node3D
	if not root:
		status.text = "Сначала откройте сцену с корнем Node3D."
		return
	var builder := Builder.new()
	builder.style = _style()
	if face.selected == 0:
		builder.style.merge(_texture_style())
	builder.solid = controls.collision.button_pressed
	var node: Node3D
	match kind:
		"Room":
			node = builder.room(controls.width.value,controls.depth.value,controls.height.value,controls.door.button_pressed,controls.ceiling.button_pressed)
		"Stairs":
			node = builder.stairs(int(controls.count.value),controls.stairs_width.value,controls.rise.value,controls.tread.value)
		_:
			node = builder.primitive(kind)
	node.position += _creation_point()
	var history := EditorInterface.get_editor_undo_redo()
	history.create_action("Blockout · " + kind, UndoRedo.MERGE_DISABLE, root)
	history.add_do_method(root,"add_child",node,true)
	history.add_do_method(node,"set_owner",root)
	for child in node.get_children():
		history.add_do_method(child,"set_owner",root)
	history.add_do_reference(node)
	history.add_undo_method(root,"remove_child",node)
	history.commit_action()
	var selection := EditorInterface.get_selection()
	selection.clear()
	selection.add_node(node)
	status.text = "Создан %s. W — перемещение." % node.name
	if kind == "Stairs" and controls.rise.value * controls.count.value >= (controls.count.value + 1) * controls.tread.value:
		status.text += " Уклон от 45° — игрок может не подняться."


func _texture_style() -> Dictionary:
	return {
		"texture": texture_picker.edited_resource,
		"tile_angle": controls.tile_angle.value,
		"tile_width": controls.tile_width.value,
		"guides_on_texture": controls.guides_on_texture.button_pressed
	}


func apply_texture() -> void:
	if not texture_picker.edited_resource:
		status.text = "Перетащите изображение в поле текстуры."
		return
	_apply(_texture_style(), "Текстура блоков")


func clear_texture() -> void:
	texture_picker.edited_resource = null
	gallery.deselect_all()
	_describe(null)
	_apply(_texture_style(), "Убрать текстуру")


func apply_selected() -> void:
	var values := _style()
	values.collision = controls.collision.button_pressed
	_apply(values, "Оформление блоков")


func _apply(values: Dictionary, action: String) -> void:
	var blocks := []
	for node in EditorInterface.get_selection().get_selected_nodes():
		if values.has("texture"):
			_collect(node,blocks)
		elif node is Box:
			blocks.append(node)
	if blocks.is_empty():
		status.text = "Выделите один или несколько блоков."
		return
	var history := EditorInterface.get_editor_undo_redo()
	history.create_action(action, UndoRedo.MERGE_DISABLE, blocks[0])
	for block in blocks:
		var changes := values
		if values.has("texture"):
			changes = values.duplicate()
			changes.faces = {}
			if face.selected > 0:
				var overrides: Dictionary = block.faces.duplicate()
				var paint := values.duplicate()
				paint.texture_maps = Library.maps(values.texture)
				overrides[face.selected - 1] = paint
				changes = {"faces": overrides}
		for key in changes:
			history.add_do_property(block,key,changes[key])
			history.add_undo_property(block,key,block.get(key))
	history.commit_action()
	status.text = "Обновлено блоков — %d" % blocks.size()
