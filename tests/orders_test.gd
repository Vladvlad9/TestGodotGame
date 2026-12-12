extends SceneTree

const Actions = preload("res://items/actions.gd")

func _initialize() -> void:
	run.call_deferred()


func run() -> void:
	var scene = load("res://main.tscn").instantiate()
	var journal = scene.get_node("Orders")
	var first = journal.orders[0]
	journal.orders.append(first)
	# Avoid starting audio playback during a headless test.
	for path in ["Key","BlueCube","Chest"]:
		var body = scene.get_node(path)
		body.item_data = body.item_data.duplicate()
		body.item_data.pickup_sound = null
		body.item_data.use_sound = null
	root.add_child(scene)
	await process_frame
	await process_frame
	assert(journal._panel.size.y < 500 and journal._body.size.y >= journal._body.get_content_height())
	journal.toggle_journal()
	await process_frame
	await process_frame
	assert(not journal._body.visible and journal._panel.size.y < 100)
	journal.toggle_journal()
	var player = scene.get_node("Player/Camera3D/Interaction")
	var chest = scene.get_node("Chest/Actions")
	var pack = player.pack
	var storage = chest.storage
	assert(journal.counts == [0,0,0])
	journal.submit()
	assert(journal.balance == 0 and journal.index == 0)
	assert(player.collect(scene.get_node("Key")))
	assert(player.collect(scene.get_node("BlueCube")))
	chest.perform(Actions.INSTALL,player)
	assert(chest.installed and journal.counts == [1,0,0])
	assert(pack.transfer(1,storage) == "")
	assert(journal.ready_to_submit and journal.payout == 350)
	assert(storage.transfer(0,pack) == "")
	assert(not journal.ready_to_submit)
	assert(pack.transfer(1,storage) == "")
	var book = scene.get_node("Book/Actions")
	book.perform(Actions.READ,player)
	book.perform(Actions.READ,player)
	assert(journal._seen[2].size() == 1 and journal.payout == 450)
	journal.submit()
	assert(journal.balance == 450 and journal.index == 1)
	assert(journal.counts == [1,1,0] and journal.payout == 350)
	journal.submit()
	journal.submit()
	assert(journal.balance == 800 and not journal.active)
	scene.free()
	await process_frame
	print("PASS: orders, storage, distinct reads, optional bonus, next order and final payout")
	quit()
