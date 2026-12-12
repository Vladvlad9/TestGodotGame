@tool
extends VBoxContainer

signal message(text: String)
const TEMPLATES := "res://objects/templates"
const NAMES := {
	"mug":"Кружка", "table":"Стол", "stool":"Табурет", "lamp":"Лампа",
	"chest":"Сундук", "key":"Ключ", "book":"Книга", "button":"Кнопка",
	"robot":"Робот", "cube":"Куб", "platform":"Платформа", "blockout_box":"Блок"
}
const GROUPS := ["Все объекты","Мебель","Освещение","Предметы","Архитектура","Модели","Шаблоны"]

class Tiles extends ItemList:
	func file_data(id: int) -> Dictionary:
		return {"type":"files", "files":PackedStringArray([get_item_metadata(id)]), "from":self}

	func _get_drag_data(pos: Vector2) -> Variant:
		var id := get_item_at_position(pos, true)
		if id < 0:
			return null
		select(id)
		var label := Label.new()
		label.text = get_item_text(id)
		set_drag_preview(label)
		return file_data(id)

var tiles := Tiles.new()
var category := OptionButton.new()
var search := LineEdit.new()
var title := LineEdit.new()
var empty := Label.new()
var paths: Array[String] = []
var point: Callable


func _init() -> void:
	search.placeholder_text = "Поиск по названию"
	search.clear_button_enabled = true
	add_child(search)
	search.text_changed.connect(func(_text): refresh())
	for group in GROUPS:
		category.add_item(group)
	category.item_selected.connect(func(_id): refresh())
	add_child(category)
	tiles.custom_minimum_size.y = 230 * EditorInterface.get_editor_scale()
	tiles.icon_mode = ItemList.ICON_MODE_TOP
	tiles.fixed_icon_size = Vector2i(68,68) * EditorInterface.get_editor_scale()
	tiles.fixed_column_width = int(96 * EditorInterface.get_editor_scale())
	tiles.max_columns = 0
	tiles.item_activated.connect(insert)
	add_child(tiles)
	empty.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	add_child(empty)
	var hint := Label.new()
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hint.text = "Перетащите объект в 3D или дважды нажмите для вставки в точку создания."
	add_child(hint)
	_button("Вставить в точку",_insert_selected)
	_button("Обновить библиотеку",scan)
	add_child(HSeparator.new())
	title.placeholder_text = "Название шаблона"
	add_child(title)
	_button("Сохранить выделение",save_template)


func _button(caption: String, action: Callable) -> void:
	var button := Button.new()
	button.text = caption
	button.pressed.connect(action)
	add_child(button)


func _ready() -> void:
	EditorInterface.get_resource_filesystem().filesystem_changed.connect(scan)
	scan()


func scan() -> void:
	paths.clear()
	var fs := EditorInterface.get_resource_filesystem()
	for folder in ["models","items","world","objects"]:
		var dir := fs.get_filesystem_path("res://" + folder)
		if dir:
			_collect(dir)
	paths.sort()
	refresh()


func _collect(dir: EditorFileSystemDirectory) -> void:
	for i in dir.get_file_count():
		var path := dir.get_file_path(i)
		if path == "res://world/blockout/demo.tscn":
			continue
		var type := dir.get_file_type(i)
		if type == "PackedScene" or ClassDB.is_parent_class(type,"Mesh"):
			paths.append(path)
	for i in dir.get_subdir_count():
		_collect(dir.get_subdir(i))


func _group(path: String) -> int:
	if path.begins_with(TEMPLATES + "/"):
		return 6
	var key := path.get_file().get_basename().to_lower()
	if key in ["table","stool","chair","bed"] or "/furniture/" in path:
		return 1
	if key == "lamp" or "/lighting/" in path:
		return 2
	if path.begins_with("res://world/") or "/architecture/" in path:
		return 4
	return 5 if path.begins_with("res://models/") else 3


func refresh() -> void:
	tiles.clear()
	var query := search.text.strip_edges()
	var root := EditorInterface.get_edited_scene_root()
	for path in paths:
		if root and root.scene_file_path == path:
			continue
		if category.selected > 0 and category.selected != _group(path):
			continue
		var key := path.get_file().get_basename()
		var caption: String = NAMES.get(key.to_lower(),key) if _group(path) != 6 else key
		if not query.is_empty() and (caption + " " + path).findn(query) < 0:
			continue
		var id := tiles.add_item(caption,get_theme_icon("PackedScene","EditorIcons"))
		tiles.set_item_metadata(id,path)
		tiles.set_item_tooltip(id,path)
		EditorInterface.get_resource_previewer().queue_resource_preview(path,self,"_preview",id)
	empty.visible = tiles.item_count == 0
	tiles.visible = not empty.visible
	empty.text = "Ничего не найдено. Измените запрос или категорию."
	if category.selected == 6 and query.is_empty():
		empty.text = "Выделите объекты в сцене и сохраните первый шаблон ниже."
	elif paths.is_empty():
		empty.text = "Добавьте модели в res://models или сцены в res://objects."


func _preview(path: String, image: Texture2D, _small: Texture2D, id: int) -> void:
	if image and id < tiles.item_count and tiles.get_item_metadata(id) == path:
		tiles.set_item_icon(id,image)


func _insert_selected() -> void:
	if tiles.get_selected_items().is_empty():
		message.emit("Сначала выберите объект.")
		return
	insert(tiles.get_selected_items()[0])


func insert(id: int) -> void:
	var root := EditorInterface.get_edited_scene_root() as Node3D
	var path: String = tiles.get_item_metadata(id)
	if not root or root.scene_file_path == path:
		message.emit("Откройте другую 3D-сцену для вставки.")
		return
	var asset := load(path)
	var node: Node
	if asset is PackedScene:
		node = asset.instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE)
	elif asset is Mesh:
		node = MeshInstance3D.new()
		node.mesh = asset
		node.name = path.get_file().get_basename()
	if not node is Node3D:
		if node:
			node.free()
		message.emit("Нужна модель или сцена с корнем Node3D.")
		return
	node.position = point.call()
	var undo := EditorInterface.get_editor_undo_redo()
	undo.create_action("Вставить " + node.name, UndoRedo.MERGE_DISABLE, root)
	undo.add_do_method(root,"add_child",node,true)
	undo.add_do_method(node,"set_owner",root)
	undo.add_do_reference(node)
	undo.add_undo_method(root,"remove_child",node)
	undo.commit_action()
	var selection := EditorInterface.get_selection()
	selection.clear()
	selection.add_node(node)
	message.emit("Добавлен объект «%s»." % node.name)


func save_template() -> void:
	var key := title.text.strip_edges()
	if not key.is_valid_filename() or key.begins_with("."):
		message.emit("Введите имя шаблона без расширения и специальных символов.")
		return
	var path := TEMPLATES.path_join(key + ".tscn")
	if FileAccess.file_exists(path):
		message.emit("Такой шаблон уже существует. Выберите другое имя.")
		return
	var root := EditorInterface.get_edited_scene_root()
	var selected := EditorInterface.get_selection().get_selected_nodes()
	var nodes := selected.filter(func(node):
		for other in selected:
			if other.is_ancestor_of(node):
				return false
		return true
	)
	if nodes.is_empty():
		message.emit("Выделите один или несколько объектов в дереве сцены.")
		return
	for node in nodes:
		if not node is Node3D or node == root or node.owner != root:
			message.emit("Выделите 3D-объекты текущей сцены без её корня.")
			return
	var group := Node3D.new()
	group.name = "Template"
	var origin: Vector3 = nodes[0].global_position
	for node in nodes:
		var copy: Node3D = node.duplicate()
		group.add_child(copy,true)
		copy.transform = node.global_transform
		copy.position -= origin
		copy.owner = group
		_set_owners(node,copy,root,group)
	var scene := PackedScene.new()
	var error := scene.pack(group)
	group.free()
	if error == OK:
		error = DirAccess.make_dir_recursive_absolute(TEMPLATES)
	if error == OK:
		error = ResourceSaver.save(scene,path)
	if error != OK:
		message.emit("Ошибка сохранения — " + error_string(error))
		return
	title.clear()
	search.clear()
	category.select(6)
	EditorInterface.get_resource_filesystem().scan()
	message.emit("Шаблон сохранён в " + path)


func _set_owners(source: Node, copy: Node, root: Node, group: Node) -> void:
	for child in source.get_children():
		if child.owner == root:
			var clone := copy.get_node_or_null(NodePath(child.name))
			if clone:
				clone.owner = group
				_set_owners(child,clone,root,group)
