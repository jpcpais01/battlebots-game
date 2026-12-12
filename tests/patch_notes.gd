extends SceneTree
# Run with the graphical renderer and a fresh profile.
var game
var hud


func _initialize():
	if DisplayServer.get_name() == "headless" or !OS.get_environment("XDG_DATA_HOME").begins_with("/tmp/bb-test-"):
		quit(2)
		return
	test.call_deferred()


func paint(label):
	hud.queue_redraw()
	await process_frame
	await RenderingServer.frame_post_draw
	var folder = OS.get_environment("NOTES_SHOTS")
	if folder:
		root.get_texture().get_image().save_png(folder.path_join(label + ".png"))


func button(at, down, index = MOUSE_BUTTON_LEFT):
	var e = InputEventMouseButton.new()
	e.position = at
	e.button_index = index
	e.pressed = down
	hud._input(e)


func drag(start, end):
	button(start, true)
	var e = InputEventMouseMotion.new()
	e.position = end
	e.relative = end - start
	e.button_mask = MOUSE_BUTTON_MASK_LEFT
	hud._input(e)
	button(end, false)


func test():
	game = preload("res://main.tscn").instantiate()
	root.add_child(game)
	game.set_process(false)
	game.audio.enabled = false
	game.fade = 0.
	game._process(.05)
	hud = game.hud
	await paint("home")
	var area = hud.regions.notes
	assert(root.get_visible_rect().encloses(area) and area.size.y >= 52.)
	var at = area.position + Vector2(30, 28)
	button(at, true)
	button(at, false)
	await paint("latest")
	var feed = hud.notes
	assert(feed and feed.scroll == 0 and feed.limit > feed.size.y)
	assert(hud.regions.size() == 1 and hud.regions.has("back"))
	assert(feed.RELEASES[-1][0] == "0.1.0")
	var versions = {}
	for row in feed.RELEASES:
		assert(!versions.has(row[0]) and row[1] and row[2])
		versions[row[0]] = true
	if FileAccess.file_exists("res://export_presets.cfg"):
		var cfg = ConfigFile.new()
		assert(cfg.load("res://export_presets.cfg") == OK)
		assert(cfg.get_value("preset.0.options", "version/name") == feed.RELEASES[0][0])
		assert(cfg.get_value("preset.0.options", "version/code") == versions.size())
	var center = feed.position + feed.size * .5
	var rotation = game.rotation_target
	drag(center, center + Vector2(80, -178))
	assert(feed.scroll == 178 and game.rotation_target == rotation)
	button(center, true, MOUSE_BUTTON_WHEEL_DOWN)
	assert(feed.scroll > 178.)
	await paint("middle")
	var rail = feed.position + Vector2(feed.size.x - 12, 4)
	drag(rail, rail + Vector2.DOWN * feed.size.y)
	assert(feed.scroll == feed.limit)
	await paint("first")
	var key = InputEventKey.new()
	key.pressed = true
	key.keycode = KEY_HOME
	hud._input(key)
	assert(feed.scroll == 0.)
	key.keycode = KEY_PAGEDOWN
	hud._input(key)
	assert(feed.scroll > 0. and feed.scroll < feed.size.y)
	var back = hud.regions.back.get_center()
	button(back, true)
	button(back, false)
	await paint("closed")
	assert(!hud.notes and game.page == "home")
	at = area.get_center()
	button(at, true)
	button(at, false)
	await paint("reopened")
	assert(hud.notes and hud.notes.scroll == 0.)
	game.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	assert(!hud.notes and game.page == "home")
	print("PASS ", versions.size(), " releases, touch, wheel, scrollbar, modal isolation and Back at ", root.size)
	game.queue_free()
	await process_frame
	quit()
