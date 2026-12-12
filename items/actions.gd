extends Node

signal used

enum {
	HAND = 1, OPEN = 2, MOVE = 4, POWER = 8, USE = 16, READ = 32,
	INSPECT = 64, COLLECT = 128, CONSUME = 256, SIT = 512,
	INSTALL = 1024, FILL = 2048, TALK = 4096
}

const Definition = preload("res://items/item_data.gd")
const Inventory = preload("res://player/inventory.gd")
var storage: Inventory
var data: Definition
var item: RigidBody3D
var full := false
var installed := false
var light: OmniLight3D
var liquid: MeshInstance3D
var line := 0
var durability := 0
var _impact_armed := false
var _saved_layer: int
var _saved_mask: int
var _saved_freeze: bool


func setup(body: RigidBody3D) -> void:
	item = body
	data = body.item_data
	durability = data.max_durability
	if data.drop_sound:
		body.max_contacts_reported = 4
		body.contact_monitor = true
		body.body_entered.connect(_on_impact)
	var flags: int = data.actions
	if data.is_container:
		storage = Inventory.new()
		storage.name = "Storage"
		storage.capacity = data.container_slots
		storage.max_weight = data.container_max_weight
		add_child(storage)
	if flags & HAND:
		item.add_to_group("hand_item")
	if flags & MOVE:
		item.add_to_group("grabbable")
	if (flags & (HAND | MOVE)) == 0:
		item.freeze_mode = RigidBody3D.FREEZE_MODE_KINEMATIC
		item.freeze = true
	if flags & POWER:
		light = OmniLight3D.new()
		light.visible = false
		light.light_color = Color("ffcb83")
		light.light_energy = 5
		light.omni_range = 3.5
		item.add_child(light)
	if flags & FILL:
		liquid = item.find_child("Liquid", true, false)
		if not liquid and data.liquid_mesh:
			liquid = MeshInstance3D.new()
			liquid.name = "Liquid"
			liquid.mesh = data.liquid_mesh
			liquid.position = data.liquid_offset
			item.add_child(liquid)
		if liquid:
			liquid.hide()


func play_sound(stream: AudioStream) -> void:
	if not stream:
		return
	var sound := AudioStreamPlayer3D.new()
	item.get_tree().root.add_child(sound)
	sound.global_position = item.global_position
	sound.stream = stream
	sound.finished.connect(sound.queue_free)
	sound.play()


func released() -> void:
	_impact_armed = true


func _on_impact(_body: Node) -> void:
	if _impact_armed:
		_impact_armed = false
		play_sound(data.drop_sound)


func store() -> void:
	_impact_armed = false
	_saved_layer = item.collision_layer
	_saved_mask = item.collision_mask
	_saved_freeze = item.freeze
	item.freeze = true
	item.collision_layer = 0
	item.collision_mask = 0
	item.hide()


func restore() -> void:
	item.collision_layer = _saved_layer
	item.collision_mask = _saved_mask
	item.freeze = _saved_freeze
	item.linear_velocity = Vector3.ZERO
	item.angular_velocity = Vector3.ZERO
	item.sleeping = false
	item.show()
	released()


func broken() -> bool:
	return data.max_durability > 0 and durability == 0


func choices(busy: bool, held: bool) -> Dictionary:
	var flags: int = data.actions
	if broken():
		flags &= HAND | MOVE | COLLECT | INSPECT | READ | TALK
	if storage:
		# Stored items must remain accessible even after the lid wears out.
		flags |= OPEN
		if data.actions & INSTALL:
			flags |= INSTALL
	var result := {}
	if not busy and not held:
		if flags & HAND: result[HAND] = "Взять в руку"
		if flags & MOVE: result[MOVE] = "Перемещать"
	if not held and flags & OPEN and ((flags & INSTALL) == 0 or installed):
		result[OPEN] = "Закрыть" if item.get_node("Opening").opened else "Открыть"
	if flags & INSTALL and not installed and not held:
		result[INSTALL] = "Вставить ключ" if flags & OPEN else "Установить"
	if storage and installed and flags & INSTALL and not held:
		result[INSTALL] = "Запереть ключом"
	if flags & FILL and not full: result[FILL] = "Наполнить"
	if flags & CONSUME and ((flags & FILL) == 0 or full):
		result[CONSUME] = "Выпить" if flags & FILL else "Употребить"
	if flags & POWER: result[POWER] = "Выключить" if light.visible else "Включить"
	if flags & USE: result[USE] = "Использовать"
	if flags & READ: result[READ] = "Прочитать"
	if flags & TALK: result[TALK] = "Поговорить"
	if flags & SIT and not held: result[SIT] = "Сесть"
	if flags & COLLECT: result[COLLECT] = "Подобрать"
	if flags & INSPECT: result[INSPECT] = "Осмотреть"
	return result


func perform(action: int, player) -> void:
	if storage and action == OPEN and data.actions & INSTALL and not installed:
		player.notify_player("Сначала откройте замок ключом")
		return
	if broken() and not (storage and action in [OPEN, INSTALL]) and action & (OPEN | POWER | USE | CONSUME | SIT | INSTALL | FILL):
		player.notify_player("Предмет сломан")
		return
	var wear := false
	match action:
		HAND, MOVE:
			player.grab.take(item, false, action == MOVE)
		OPEN:
			if storage:
				player.inventory_ui.open_storage(self)
				_report(action)
				return
			item.get_node("Opening").toggle()
			wear = not item.get_node("Opening").opened
		POWER:
			light.visible = not light.visible
			wear = not light.visible
		USE:
			wear = true
			var target := item.get_node_or_null(item.use_target)
			if target and target.has_method("interact"):
				target.interact()
			used.emit()
			player.notify_player("Активировано")
		READ:
			player.show_text(data.item_name, data.written_text)
		INSPECT:
			var info: String = data.description
			info += "\n%s   •   %s" % [data.category, data.rarity]
			info += "\nВес %.2f кг" % item.mass
			if data.price > 0:
				info += "   •   Цена %d" % data.price
			if data.max_durability:
				info += "\nПрочность %d/%d" % [durability, data.max_durability]
				if broken(): info += "   •   Сломан"
			if not data.can_sell: info += "\nНе продаётся"
			if not data.can_drop: info += "\nНельзя выбросить"
			if data.actions & FILL:
				info += "\nВода %d / %d мл" % [data.capacity_ml if full else 0, data.capacity_ml]
			player.show_text(data.item_name, info)
			player.inspect_view.present(item, player._panel)
		TALK:
			var lines: PackedStringArray = data.dialogue.split("\n")
			player.show_text(data.item_name, lines[line % lines.size()])
			line += 1
		COLLECT:
			player.collect(item)
		CONSUME:
			if data.actions & FILL:
				wear = true
				set_full(false)
				player.notify_player("Вы выпили воду")
			else:
				player.remove_item(item)
				player.notify_player("Предмет употреблён")
		SIT:
			player.sit(item)
		INSTALL:
			if storage:
				if not player.has_key(data.required_id):
					player.notify_player("Нужен подходящий ключ")
					return
				installed = not installed
				player.notify_player("Замок открыт" if installed else "Сундук заперт")
				used.emit()
			elif player.install(data.required_id):
				installed = true
				used.emit()
				player.notify_player("Замок открыт" if data.actions & OPEN else "Установлено")
			else:
				player.notify_player("Нужен ключ" if data.actions & OPEN else "Нужен подходящий предмет")
				return
		FILL:
			set_full(true)
			player.notify_player("Налито %d мл воды" % data.capacity_ml)

	if action in [READ, INSPECT, USE] or (action == OPEN and not wear):
		_report(action)
	if action & (USE | POWER | OPEN | FILL | CONSUME | INSTALL | SIT):
		play_sound(data.use_sound)
	if wear and durability > 0:
		durability -= 1
		if broken():
			player.notify_player(data.item_name + " — прочность исчерпана")


func _report(action: int) -> void:
	get_tree().call_group("order_journals", "record_action", item, action)


func set_full(value: bool) -> void:
	full = value
	item.mass = data.weight_kg + (data.capacity_ml / 1000.0 if full else 0.0)
	if liquid:
		liquid.visible = value
