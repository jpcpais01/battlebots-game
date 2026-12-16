extends SceneTree
# Needs actual CanvasItem draws. Use an empty disposable save directory.
var game
var hud
var clicks = 0


func _initialize():
	if (
		DisplayServer.get_name() == "headless"
		or !OS.get_environment("XDG_DATA_HOME").begins_with("/tmp/bb-test-")
	):
		quit(2)
		return
	test.call_deferred()


func paint():
	game.fade = 0.
	hud.queue_redraw()
	await process_frame
	await RenderingServer.frame_post_draw
	var view = root.get_visible_rect()
	for id in hud.regions:
		var area = hud.regions[id]
		assert(view.encloses(area), str(id, " clipped ", area, " at ", view))
		assert(area.size.x >= 52 and area.size.y >= 52, id)
		if !id.begins_with("pin/"):
			assert(hud.under(area.get_center()) == id, id + " obscured")


func tap(id):
	assert(hud.regions.has(id), str(id, " missing from ", hud.regions.keys()))
	var center = hud.regions[id].get_center()
	assert(hud.under(center) == id)
	for down in [true, false]:
		var click = InputEventMouseButton.new()
		click.position = center
		click.button_index = MOUSE_BUTTON_LEFT
		click.pressed = down
		hud._input(click)
	clicks += 1
	await paint()


func test():
	game = preload("res://main.tscn").instantiate()
	root.add_child(game)
	game.set_process(false)
	game.audio.enabled = false
	hud = game.hud
	for codepoint in "ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789 &".to_utf32_buffer().to_int32_array():
		assert(hud.DISPLAY.has_char(codepoint), "Missing interface glyph")
	game.coins = 123456
	game.bot_name = 7
	game.rebuild()
	game._process(.05)
	await paint()
	assert(hud.comma(1234567) == "1,234,567")
	# An OS-canceled touch or a focus loss must not activate a stale button.
	var event = InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.position = hud.regions["settings"].get_center()
	for cancel in [true, false]:
		event.pressed = true
		hud._input(event)
		if !cancel:
			hud.notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
		event.pressed = false
		event.canceled = cancel
		hud._input(event)
		assert(game.page == "home" and hud.pressed.is_empty())
	for id in [
		"profile",
		"name",
		"back",
		"background",
		"background",
		"skins",
		"swatch/20",
		"swatch/12",
		"case",
		"back",
		"case",
		"claim",
		"back",
		"back",
		"back",
		"garage",
		"slot/4",
		"paint/3",
		"equip/1",
		"buy",
		"back",
		"sets",
		"setpreview/3",
		"findpart",
		"back",
		"back"
	]:
		await tap(id)
		if id == "swatch/12" or id == "claim":
			var book = game.skins
			var coat = book.coating(book.selected)
			var panels = 0
			for mesh in game.hero.find_children("*", "MeshInstance3D", true, false):
				if mesh.material_override == game.hero.finish_material:
					assert(mesh.material_override.get_shader_parameter("wrap_tile") == coat)
					panels += 1
			assert(panels > 0)
	assert(game.page == "home" and game.paint == 3 and game.parts[4] == 1)
	assert(game.skins.remaining() == 19 and game.skins.equipped == 0)
	for id in ["settings", "commentary", "sound", "graphics", "preset/1", "resolution/0",
			"detail/0", "smoothing/0", "ar_light/2", "ar_light/1", "preset/0", "preset/1", "back", "unlock", "voice", "back", "back", "world"]:
		await tap(id)
	assert(game.page == "world" and game.unlock and !game.commentary)
	for i in 35:
		game._process(.05)
	await paint()
	assert(hud.regions.has("pin/0"))
	await tap("venue/2")
	await tap("pin/0")
	assert(game.cup == 0)
	await tap("cup")
	assert(hud.regions.size() == 4 and !hud.regions.has("venue/0"))
	await tap("venues")
	await tap("back")
	assert(game.choosing == "cup" and game.location_id == 0)
	await tap("venues")
	await tap("stage/1")
	assert(game.choosing == "cup" and game.location_id == 1)
	await tap("back")
	await tap("back")
	seed(78)
	await tap("play")
	assert(game.call_time >= 0. and hud.regions.size() == 1)
	await tap("answer")
	await tap("venues")
	await tap("stage/2")
	await tap("team")
	await tap("venues")
	await tap("stage/3")
	assert(game.choosing == "team" and game.location_id == 3)
	await tap("back")
	await tap("duel")
	await tap("join")
	assert(!hud.regions.has("erase") and !hud.regions.has("connect"))
	for digit in "01234567":
		await tap("digit/" + digit)
	assert(hud.regions.has("connect") and !hud.regions.has("digit/0"))
	await tap("erase")
	assert(!hud.regions.has("connect") and hud.regions.has("digit/0"))
	for id in ["clear_pin","back","back"]:
		await tap(id)
	assert(game.digits.is_empty() and !game.room)
	seed(78)
	await tap("normal")
	await tap("skip")
	for i in 110:
		game._process(1. / 30.)
	await paint()
	# Keep the middle of the action clear and the smaller buttons easy to tap.
	for id in ["coach/0", "coach/1", "coach/2", "back", "inspect/0", "inspect/1"]:
		var area = hud.regions[id]
		assert(area.size.x >= 68 and area.size.y >= 68)
		assert(area.end.y < hud.h * .2 or area.position.y > hud.h * .85)
		for other in hud.regions:
			assert(other == id or !area.intersects(hud.regions[other]))
	for i in 2:
		var ratios = hud.part_ratios(i)
		await tap("inspect/" + str(i))
		assert(game.paused and ratios == hud.part_ratios(i))
		assert(!hud.regions.has("inspect/0") and !hud.regions.has("inspect/1"))
		await tap("back")
	await tap("coach/1")
	assert(game.bout.sim.advice == "Defend")
	await tap("back")
	assert(game.paused and !hud.regions.has("coach/1"))
	await tap("back")
	assert(!game.paused)
	var skipped = false
	for i in 2600:
		game._process(.05)
		if game.page == "result":
			break
		if !skipped and game.bout.slow >= 0.:
			await paint()
			assert(!hud.regions.has("coach/0"))
			await tap("skip")
			assert(game.bout.slow < 0.)
			skipped = true
	assert(skipped)
	await paint()
	assert(game.page == "result")
	await tap("again")
	await tap("back")
	await tap("back")
	assert(game.page == "home")
	print(
		"PASS ",
		clicks,
		" touch targets at ",
		root.size,
		" including skin cases, shop, world pins, coaching, pause and rematch"
	)
	game.queue_free()
	await process_frame
	quit()
