extends SceneTree
# Synthetic camera transforms exercise game integration without requesting a camera.
const Main = preload("res://main.tscn")
const AR = preload("res://ar_view.gd")
var game
var staged
# Track loss is injected between two render frames.
var pose = PackedFloat32Array([
	3, 0,1, 1,1, 0,0, 2.0, .04,-.03, .8,.96,1.1,
	1,0,0,0, 0,.92388,-.382683,0, 0,.382683,.92388,0, 0,.21,.38,1, 65535,65535
])


func _initialize():
	if !OS.get_environment("XDG_DATA_HOME").begins_with("/tmp/bb-test-") or OS.has_feature("android"):
		quit(2)
		return
	test.call_deferred()


func snap(label):
	if OS.get_environment("AR_SHOTS").is_empty():
		return
	game.hud.queue_redraw()
	await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(OS.get_environment("AR_SHOTS") + "/" + label + ".png")


func sample_frame(state):
	pose[0] = state
	staged.apply_frame(game.cam, pose, root.get_visible_rect().size, .033)


func test():
	game = Main.instantiate()
	root.add_child(game)
	game.set_process(false)
	game.audio.enabled = false
	for i in 16:
		game._process(.05)
	game.action("fight")
	assert(game.choosing == "quick" and !game.bout)
	await snap("choose")
	game.action("back")
	assert(!game.choosing and game.page == "home")
	game.action("world")
	game.action("cup")
	game.action("augmented")
	game._process(.1)
	assert(game.ar.state == -1 and !game.ar.started and game.bout.elapsed == 0.)
	game.action("back")
	assert(game.page == "world" and !game.ar and !game.bout and game.fights == 0)
	game.action("home")
	seed(78)
	game.action("fight")
	game.action("augmented")
	staged = game.ar
	var b = game.bout
	assert(!game.arena.visible and !b.referee.visible and !game.garage.visible)
	for i in 5:
		game._process(.1)
	await snap("unavailable")
	# The GLES desktop renderer aliases the Android external sampler to a
	# standard sampler. Check all four projected corners and foreground depth.
	if !OS.get_environment("AR_SHOTS").is_empty():
		var marker = Image.create(2, 2, false, Image.FORMAT_RGBA8)
		marker.set_pixel(0, 0, Color.RED)
		marker.set_pixel(1, 0, Color.GREEN)
		marker.set_pixel(0, 1, Color.BLUE)
		marker.set_pixel(1, 1, Color.YELLOW)
		staged.make_screen(ImageTexture.create_from_image(marker))
		game.hud.visible = false
		sample_frame(AR.State.SCAN)
		await snap("corners")
		var image = root.get_texture().get_image()
		assert(image.get_pixel(30, 30).b > .9 and image.get_pixel(image.get_width()-30, 30).r > .9)
		assert(image.get_pixel(30, image.get_height()-40).r > .9 and image.get_pixel(image.get_width()-30, image.get_height()-40).g > .9)
		staged.screen.queue_free()
		staged.screen = null
		game.hud.visible = true
	for reason in [AR.State.DARK, AR.State.FAST, AR.State.FEATURES, AR.State.STEADY]:
		sample_frame(reason)
		game._process(.05)
		assert(staged.guidance() != "" and !staged.ready_to_place() and !b.visible)
		game.action("place")
		assert(!staged.place)
	await snap("level")
	sample_frame(AR.State.SMALL)
	game._process(.1)
	assert(!b.visible and !game.lighting.visible)
	for i in 3:
		game.action("size/" + str(i))
		sample_frame(AR.State.PREVIEW)
		assert(is_equal_approx(game.cam.position.z, .38 * 900 / AR.WIDTHS[i]))
		var projection = game.cam.get_camera_projection()
		assert(is_equal_approx(projection.z.x, .04) and is_equal_approx(projection.z.y, -.03))
		game._process(.05)
		assert(b.visible and game.lighting.visible and b.elapsed == 0.)
	assert(staged.needs_distance(game.cam, b.bots))
	await snap("close")
	# A partly mapped table and a small section of floor should both
	# preview at true size, with the fight frozen until confirmation.
	var original = pose.duplicate()
	for i in 3:
		game.action("size/" + str(i))
		assert(!staged.place and !staged.ready_to_place())
		pose[25] = .02
		pose[26] = [.37,.65,1.42][i]
		pose[27] = [.68,1.15,2.52][i]
		pose[29] = 0xffc0 if i != 2 else 0
		pose[30] = 0x80ff if i != 2 else 0
		sample_frame(AR.State.ASSISTED)
		game._process(.033)
		assert(b.visible and game.lighting.visible and !staged.started and b.elapsed == 0.)
		assert(is_equal_approx(game.cam.position.y, pose[26]*900./AR.WIDTHS[i]))
		assert(staged.coverage == (0x80ffffc0 if i != 2 else 0))
		assert(!staged.needs_distance(game.cam, b.bots))
		await snap("assisted%d" % i)
		if !OS.get_environment("AR_SHOTS").is_empty():
			assert(game.hud.regions.has("place"))
		game.action("place")
		assert(staged.place)
	pose = original
	game.action("size/0")
	sample_frame(AR.State.PREVIEW)
	game._process(.05)
	assert(staged.coverage == 0xffffffff)
	await snap("preview")
	game.action("place")
	assert(staged.place)
	sample_frame(AR.State.LOCKED)
	game._process(.03)
	assert(staged.started and !game.audio.paused)
	var eye = game.cam.transform
	for i in 130:
		game._process(1. / 30.)
		assert(game.cam.transform == eye)
	game.action("coach/0")
	assert(b.sim.advice == "Attack")
	await snap("live")
	var before = b.elapsed
	staged.state = AR.State.LOST
	game._process(.1)
	assert(!b.visible and b.elapsed == before and game.audio.paused)
	await snap("lost")
	sample_frame(AR.State.LOCKED)
	game._process(.1)
	assert(b.visible and b.elapsed > before and !game.audio.paused)
	game.action("back")
	game.action("arena")
	assert(!game.ar and game.bout == b and !game.paused and game.arena.visible)
	assert(game.cam.projection == Camera3D.PROJECTION_PERSPECTIVE and b.referee.visible)
	game._process(.05)
	await snap("normal")
	game.action("home")
	game.action("quality")
	seed(78)
	game.action("fight")
	game.action("augmented")
	staged = game.ar
	sample_frame(AR.State.LOCKED)
	var replay = false
	for i in 2100:
		game._process(.06)
		if game.page == "result":
			break
		assert(!game.arena.visible and !game.bout.referee.visible)
		assert(game.cam.transform == eye)
		replay = replay or game.bout.slow >= 0
	assert(replay and game.page == "result" and game.fights == 1 and !game.ar)
	assert(game.cam.projection == Camera3D.PROJECTION_PERSPECTIVE)
	print("PASS guided scans, partial table and 3 m placement, coverage, view choice, unsupported device, scales, frustum, placement, tracking hold, same-fight fallback and Eco AR replay through result")
	game.queue_free()
	await process_frame
	quit()
