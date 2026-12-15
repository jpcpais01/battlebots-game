extends SceneTree
# Drive the Android-only controls without network access or launching a real installer.
class Bridge:
	var value := "idle||0|0"
	var installs := 0
	var checks := 0

	func status():
		return value

	func check():
		checks += 1
		value = "checking||0|0"

	func download():
		value = "downloading|1.2.0|65600000|24000000"

	func install():
		installs += 1

	func cancel():
		value = "idle||0|0"


var game
var hud
var bridge := Bridge.new()


func _initialize():
	if (DisplayServer.get_name() == "headless"
			or !OS.get_environment("XDG_DATA_HOME").begins_with("/tmp/bb-test-")):
		quit(2)
		return
	test.call_deferred()


func paint():
	game.fade = 0.
	game._process(.11)
	hud.queue_redraw()
	await process_frame
	await RenderingServer.frame_post_draw
	for id in hud.regions:
		var r = hud.regions[id]
		assert(root.get_visible_rect().encloses(r) and r.size.x >= 52 and r.size.y >= 52, id)
		for other in hud.regions:
			assert(other == id or !r.intersects(hud.regions[other]), id)
	var folder = OS.get_environment("UPDATE_SHOTS")
	if folder:
		var label = bridge.value.get_slice("|", 0) if game.page == "updates" else game.page
		root.get_texture().get_image().save_png(folder.path_join(label + ".png"))


func tap(id):
	assert(hud.regions.has(id), id)
	for down in [true, false]:
		var click = InputEventMouseButton.new()
		click.position = hud.regions[id].get_center()
		click.button_index = MOUSE_BUTTON_LEFT
		click.pressed = down
		hud._input(click)
	await paint()


func test():
	game = preload("res://main.tscn").instantiate()
	root.add_child(game)
	game.set_process(false)
	hud = game.hud
	game.go("settings")
	await paint()
	assert(!hud.regions.has("updates"))
	game.updater = bridge
	await paint()
	assert(bridge.checks == 0)
	await tap("updates")
	assert(bridge.checks == 1 and game.page == "updates")
	bridge.value = "current||0|0"
	await paint()
	await tap("leave_updates")
	assert(game.page == "settings")
	await tap("updates")
	for failure in ["pending", "limited", "invalid", "error", "installer", "storage"]:
		bridge.value = failure + "||0|0"
		await paint()
		assert(!hud.regions.has("update_install"))
		await tap("update_retry")
		assert(bridge.value.begins_with("checking"))
	for i in 2:
		bridge.value = "offer|1.2.0|65600000|0"
		await paint()
		await tap("update_download")
		assert(!hud.regions.has("update_install") and bridge.installs == 0)
		if i == 0:
			await tap("back")
			assert(bridge.value.begins_with("idle") and game.page == "settings")
			await tap("updates")
	bridge.value = "verifying|1.2.0|65600000|65600000"
	await paint()
	assert(!hud.regions.has("update_install"))
	for state in ["permission", "ready"]:
		bridge.value = state + "|1.2.0|65600000|65600000"
		await paint()
		await tap("update_install")
	assert(bridge.installs == 2)
	await tap("leave_updates")
	assert(game.page == "settings")
	game.queue_free()
	await process_frame
	await create_timer(.4).timeout
	print("PASS manual update, progress, failure, retry, cancellation, permission and install at ", root.size)
	quit()
