extends SceneTree
# Run with an empty disposable profile. Optionally capture the menus with GRAPHICS_SHOTS.
const Main = preload("res://main.tscn")
var game


func _initialize():
	if !OS.get_environment("XDG_DATA_HOME").begins_with("/tmp/bb-test-"):
		quit(2)
		return
	test.call_deferred()


func open():
	game = Main.instantiate()
	root.add_child(game)
	game.set_process(false)
	game.audio.enabled = false


func snap(label):
	game.fade = 0.
	game.hud.queue_redraw()
	await process_frame
	await RenderingServer.frame_post_draw
	var folder = OS.get_environment("GRAPHICS_SHOTS")
	if folder:
		root.get_texture().get_image().save_png(folder.path_join(label + ".png"))


func test():
	open()
	assert(game.graphics_preset() == "Full")
	var cfg = ConfigFile.new()
	cfg.set_value("pilot", "scale_3d", .77)
	cfg.set_value("pilot", "wins", 43)
	assert(cfg.save(game.SAVE) == OK)
	game.free()
	open()
	assert(game.wins == 43 and game.graphics_preset() == "Eco")
	game.action("settings")
	game.action("graphics")
	assert(game.page == "graphics")
	game.action("preset/0")
	await snap("graphics")
	var full = game.hero
	game.action("resolution/1")
	assert(game.hero == full and game.hero.fine and game.smoothing)
	assert(is_equal_approx(root.scaling_3d_scale, .77) and root.msaa_3d == Viewport.MSAA_2X)
	assert(game.ar_light == game.LightMode.FULL and game.graphics_preset() == "Custom")
	game.action("ar_light/2")
	await snap("adaptive")
	game.action("resolution/0")
	game.action("detail/1")
	assert(!game.hero.fine and root.scaling_3d_scale == 1.)
	game.action("back")
	assert(game.page == "settings")
	await snap("settings")
	game.free()
	open()
	assert(game.wins == 43 and game.ar_light == game.LightMode.ADAPTIVE)
	assert(game.smoothing and !game.full_detail and game.scale_3d == 1.)
	game.start("quick", true)
	assert(game.ar.illumination.mode == game.LightMode.ADAPTIVE)
	assert(!game.bout.bots[0].fine and game.bout.impacts.eco)
	game.action("retry")
	assert(game.ar.illumination.mode == game.LightMode.ADAPTIVE)
	game.ar.state = game.AR.State.LOCKED
	game.ar.started = true
	game.ar.illumination.key_power = .6
	game.ar.illumination.reduced = true
	game.paused = true
	await snap("pause")
	game.action("home")
	game.action("preset/1")
	game.action("smoothing/0")
	assert(!game.full_detail and game.ar_light == game.LightMode.SOFT)
	assert(root.msaa_3d == Viewport.MSAA_2X and is_equal_approx(root.scaling_3d_scale, .77))
	game.action("preset/0")
	assert(game.graphics_preset() == "Full")
	print("PASS graphics migration, custom save, independent controls, AR retry and fight detail")
	quit()
