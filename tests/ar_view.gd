extends SceneTree
# Synthetic camera transforms exercise game integration without requesting a camera.
const Main = preload("res://main.tscn")
const Spec = preload("res://spec.gd")
const WIDTHS = [45, 90, 300]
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


func needs_distance(cam, bots):
	var view = cam.get_viewport().get_visible_rect()
	var safe = view.grow_individual(-.035 * view.size.x, -.115 * view.size.y,
			-.035 * view.size.x, -.135 * view.size.y)
	for bot in bots:
		var head = bot.head.global_position
		if cam.is_position_behind(head) or !safe.has_point(cam.unproject_position(head)):
			return true
	return false


func sample_frame(state):
	pose[0] = state
	staged.apply_frame(game.cam, pose, root.get_visible_rect().size, .033)
	if staged.ready_to_place():
		assert(staged.guidance().is_empty())
	elif state == AR.State.LOST:
		assert(!staged.guidance().is_empty())


func far_view():
	seed(78)
	game.action("fight")
	game.action("augmented")
	staged = game.ar
	var saved = pose.duplicate()
	pose.append_array(PackedFloat32Array([1, -.59,.8,.13, 5.,3.55,2.1, .77,.91,1.12,
		.12,.06,-.09, .28,.33,.41, -.18,-.11,-.03]))
	pose[25] = 0.
	pose[26] = 0.
	pose[27] = 0.
	game.action("size/2")
	game.action("height/1")
	game.action("size/3")
	game.action("height/1")
	game.action("distance/1")
	game.action("retry")
	staged = game.ar
	assert(staged.size_index == AR.FAR and staged.height_index == 3 and staged.distance_index == 4)
	assert(AR.LOCAL_CM[staged.local_index] == 100)
	game.action("height/-1")
	game.action("distance/-1")
	assert(staged.diameter_cm() == 0)
	sample_frame(AR.State.FAR_PREVIEW)
	game._process(.05)
	var cam = game.cam
	var b = game.bout
	var aim = root.get_visible_rect().size * Vector2(.5, AR.AIM_Y)
	assert(b.visible and b.elapsed == 0. and !game.arena.visible)
	assert(cam.unproject_position(Vector3.ZERO).distance_to(aim) < .1)
	assert(is_equal_approx(cam.position.length(), 25. * 2.4 / 4.))
	assert(cam.position.y > 0. and !needs_distance(cam, b.bots))
	await snap("far")
	if !OS.get_environment("AR_SHOTS").is_empty():
		for control in ["distance/-1", "distance/1", "height/-1", "height/1", "place", "size/3"]:
			assert(game.hud.regions.has(control))
	game.action("place")
	game.action("height/1")
	assert(!staged.place and !staged.ready_to_place())
	for i in 12:
		game.action("distance/1")
	sample_frame(AR.State.FAR_PREVIEW)
	assert(is_equal_approx(cam.position.length(), 100. * 2.4 / 5.))
	assert(cam.is_position_in_frustum(Vector3.ZERO))
	await snap("long")
	for i in 7:
		game.action("distance/-1")
	game.action("size/1")
	assert(!staged.ready_to_place())
	game.action("size/3")
	sample_frame(AR.State.FAR_PREVIEW)
	var target = staged.far_target
	var preview = cam.transform
	game.action("place")
	assert(staged.place)
	sample_frame(AR.State.LOCKED)
	game._process(.05)
	assert(staged.started and preview == cam.transform)
	game.action("height/1")
	assert(AR.HEIGHTS[staged.height_index] == 5)
	for i in 110:
		sample_frame(AR.State.LOCKED)
		game._process(1. / 30.)
	assert(staged.illumination.weight == 1.)
	var shadow_axis = game.lighting.slope
	await snap("far-live")
	sample_frame(AR.State.LOST)
	var elapsed = b.elapsed
	game._process(.05)
	assert(!b.visible and elapsed == b.elapsed and game.audio.paused)
	# Translate the eye by 50 cm, pan and roll it. The fight must stay
	# level at the original aim point, even when tracking resumes.
	pose[25] = .5
	var turned = Basis.from_euler(Vector3(-.4, .16, .08))
	for i in 3:
		for j in 3:
			pose[13 + 4*i + j] = turned[i][j]
	sample_frame(AR.State.LOCKED)
	game._process(.05)
	assert(b.visible and b.elapsed > elapsed and !game.audio.paused)
	assert(staged.far_target == target and target.basis.y.is_equal_approx(Vector3.UP))
	assert(game.lighting.slope.distance_to(shadow_axis) < .001)
	assert(is_equal_approx(cam.position.distance_to(preview.origin), .5 * 2.4 / 5.))
	assert(cam.unproject_position(Vector3.ZERO).distance_to(aim) > 30.)
	await snap("far-pan")
	game.action("arena")
	assert(game.arena.visible and !game.ar and game.bout == b)
	game.action("home")
	await process_frame
	pose = saved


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
	await process_frame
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
		assert(is_equal_approx(game.cam.position.z, .38 * 900 / WIDTHS[i]))
		var projection = game.cam.get_camera_projection()
		assert(is_equal_approx(projection.z.x, .04) and is_equal_approx(projection.z.y, -.03))
		game._process(.05)
		assert(b.visible and game.lighting.visible and b.elapsed == 0.)
	assert(needs_distance(game.cam, b.bots))
	await snap("close")
	# Quick picks set the reference height. Every local mode can then
	# cover the whole range without silently switching to FAR.
	for preset in 3:
		game.action("size/" + str(preset))
		assert(staged.diameter_cm() == WIDTHS[preset])
		for step in AR.LOCAL_CM.size():
			game.action("height/-1")
		assert(staged.diameter_cm() == 30)
		for height in AR.LOCAL_CM:
			sample_frame(AR.State.ASSISTED)
			assert(staged.size_index == preset and staged.needs_confirmation())
			assert(absf(staged.diameter_cm() / 3.75 - height) < .15)
			assert(is_equal_approx(game.cam.position.z, .38 * 900. / staged.diameter_cm()))
			game.action("place")
			game.action("height/1")
			assert(!staged.place and !staged.ready_to_place() and staged.coverage == 0)
		assert(staged.diameter_cm() == 3000)
	assert(AR.length_label(125) == "1.25 M" and AR.length_label(80) == "80 CM")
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
		assert(is_equal_approx(game.cam.position.y, pose[26]*900./WIDTHS[i]))
		assert(staged.coverage == (0x80ffffc0 if i != 2 else 0))
		assert(!needs_distance(game.cam, b.bots))
		await snap("assisted%d" % i)
		if !OS.get_environment("AR_SHOTS").is_empty():
			assert(game.hud.regions.has("place"))
		game.action("place")
		assert(staged.place)
	# A target on a measured floor extension uses the local metre scale.
	# Its range is horizontal and the stored FAR settings are irrelevant.
	pose[25] = 0.
	pose[26] = 1.4
	pose[27] = 5.
	pose[29] = 0
	pose[30] = 0
	var tilt = Basis(Vector3.RIGHT, atan(.135) - atan(1.4 / 5.))
	for i in 3:
		for j in 3:
			pose[13 + 4*i + j] = tilt[i][j]
	sample_frame(AR.State.EXTENDED)
	game._process(.033)
	assert(staged.needs_confirmation() and staged.ready_to_place() and b.visible)
	assert(staged.coverage == 0 and b.elapsed == 0. and !staged.started)
	assert(is_equal_approx(game.cam.position.z, 15.))
	assert(!needs_distance(game.cam, b.bots))
	await snap("ground5")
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
	var frozen = game.cam.transform
	var malformed = pose.duplicate()
	malformed[7] = 0.
	staged.apply_frame(game.cam, malformed, root.get_visible_rect().size, .03)
	game._process(.05)
	assert(game.cam.transform == frozen and !b.visible and !game.ar_tracking)
	game.action("arena")
	assert(!game.ar and game.bout == b and game.paused and game.audio.paused and game.arena.visible)
	game.action("back")
	assert(!game.paused and !game.audio.paused)
	assert(game.cam.projection == Camera3D.PROJECTION_PERSPECTIVE and b.referee.visible)
	game._process(.05)
	await snap("normal")
	game.action("home")
	await process_frame
	await far_view()
	# Once confirmed, only the camera moves. Test a two-metre sidestep
	# and tracking recovery while a 10 m placement remains in world space.
	game.action("fight")
	game.action("augmented")
	staged = game.ar
	game.action("size/2")
	var saved = pose.duplicate()
	pose[26] = 1.4
	pose[27] = 10.
	pose[29] = 0
	pose[30] = 0
	tilt = Basis(Vector3.RIGHT, atan(.135) - atan(.14))
	for i in 3:
		for j in 3:
			pose[13 + 4*i + j] = tilt[i][j]
	sample_frame(AR.State.EXTENDED)
	game._process(.033)
	assert(staged.needs_confirmation() and is_equal_approx(game.cam.position.z, 30.))
	await snap("ground10")
	game.action("height/1")
	game.action("height/1")
	sample_frame(AR.State.EXTENDED)
	game._process(.033)
	assert(staged.diameter_cm() == 469)
	if !OS.get_environment("AR_SHOTS").is_empty():
		await snap("custom")
		assert(game.hud.regions.has("height/1") and game.hud.regions.has("height/-1"))
		assert(!game.hud.regions.has("distance/1"))
	var initial = game.cam.transform
	game.action("place")
	sample_frame(AR.State.LOCKED)
	game._process(.033)
	assert(staged.started and game.cam.transform == initial)
	assert(game.bout.sim.fence_radius == Spec.ROOM_FENCE)
	assert(game.bout.wear.fence_radius == Spec.ROOM_FENCE)
	sample_frame(AR.State.LOST)
	game._process(.033)
	pose[25] = 2.
	sample_frame(AR.State.LOCKED)
	game._process(.033)
	game.action("height/1")
	assert(staged.diameter_cm() == 469 and staged.state == AR.State.LOCKED)
	assert(game.cam.position.is_equal_approx(initial.origin + Vector3.RIGHT * (1800. / 469.)))
	assert(game.bout.visible and !game.audio.paused)
	game.action("arena")
	game.action("home")
	await process_frame
	pose = saved
	print("PASS extended preview, 5 and 10 m placement without banners, local lock, sidestep and tracking recovery")
	game.action("quality")
	await process_frame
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
	print("PASS guided scans, partial table and 3 m, FAR range, scale, reticle, parallax, tracking hold, same-fight fallback and Eco AR replay through result")
	# Switch back mid-salute after tracking drops. The load must stay on
	# the same clock, with no second payout or stale view of the drone.
	game.action("home")
	await process_frame
	game.action("quality")
	await process_frame
	seed(78)
	game.action("fight")
	game.action("augmented")
	staged = game.ar
	sample_frame(AR.State.LOCKED)
	b = game.bout
	for i in 2100:
		game._process(.06)
		if b.exiting > 1.65:
			break
	assert(b.stretch and !b.referee.visible and game.cam.transform == eye)
	# Loose parts remain on the floor when the carrier rises. Verify the
	# original carrier budget separately from their cast/contact shadows.
	var total = game.lighting.used
	game.lighting.redraw(game.cam, b.bots, false, false, null, staged.illumination, b.stretch)
	var hull = game.lighting.used
	assert(hull > 0 and hull <= 6)
	var links = 0
	for item in b.wear.debris:
		if item.node.visible:
			links += item.body.patches.size()
	assert(total >= hull + links and total <= hull + 2 * links)
	game.lighting.redraw(game.cam, b.bots, false, false, null, staged.illumination, b.stretch, b.wear.debris)
	assert(game.lighting.used == total)
	var carried = b.stretch.global_transform
	var elapsed = b.exiting
	await snap("carry")
	staged.state = AR.State.LOST
	game._process(.1)
	assert(!b.visible and b.exiting == elapsed)
	game.action("back")
	assert(!game.ar and !game.paused and b.visible and b.referee.visible and !b.tracked_camera)
	assert(b.stretch.global_transform == carried and game.cam.transform != eye)
	assert(b.sim.fence_radius == Spec.FENCE and b.wear.fence_radius == Spec.FENCE)
	for item in b.wear.debris:
		assert(item.body.fence_radius == Spec.FENCE)
	var escort = b.referee.global_position
	game._process(.01)
	assert(escort.distance_to(b.referee.global_position) < .05)
	for i in 60:
		game._process(.06)
		if game.page == "result":
			break
	assert(game.page == "result" and game.fights == 2)
	print("PASS tracking loss and return to the arena during evacuation")
	game.queue_free()
	await process_frame
	quit()
