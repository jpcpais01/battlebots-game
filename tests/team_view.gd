extends SceneTree
# Run with GLES and a disposable profile for the picker and replay checks.
var game
var hud


func _initialize():
	if DisplayServer.get_name() == "headless" or !OS.get_environment("XDG_DATA_HOME").begins_with("/tmp/bb-test-"):
		quit(2)
		return
	test.call_deferred()


func paint():
	game.fade = 0.
	hud.queue_redraw()
	await process_frame
	await RenderingServer.frame_post_draw


func tap(id):
	var center = hud.regions[id].get_center()
	assert(hud.under(center) == id)
	for down in [true,false]:
		var click = InputEventMouseButton.new()
		click.position = center
		click.button_index = MOUSE_BUTTON_LEFT
		click.pressed = down
		hud._input(click)
	await paint()


func shot(label):
	await paint()
	if OS.get_environment("TEAM_SHOTS"):
		root.get_texture().get_image().save_png(OS.get_environment("TEAM_SHOTS") + "/" + label + ".png")


func test():
	game = preload("res://main.tscn").instantiate()
	root.add_child(game)
	hud = game.hud
	game.set_process(false)
	game.beach = false
	game.go("home")
	await paint()
	await tap("play")
	await shot("picker")
	await tap("team")
	await tap("shuffle")
	seed(331)
	game.draw_teams()
	await shot("lineup")
	assert(!hud.regions.has("sky") and game.lineup[0] == game.parts)
	await tap("normal")
	var b = game.bout
	assert(b.sim.team and !b.sim.sky and b.bots.size() == 4)
	print("Seed ",game.rng_seed," lineup ",game.lineup)
	game._process(.03)
	await shot("open")
	for i in 4:
		var id = "inspect/" + str(i)
		var area = hud.regions[id]
		assert(area.size.y >= 52 and root.get_visible_rect().encloses(area))
		for other in hud.regions:
			assert(other == id or !area.intersects(hud.regions[other]))
	b.delay = 0.
	for i in 200:
		game._process(.05)
		if i in [31,76,114,179]:
			await shot("action"+str(i))
			print("Team draws ", Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME), " primitives ", Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME))
		assert(b.display.size() == 4)
		if b.slow >= 0:
			b.end_replay()
	await tap("coach/0")
	assert(b.sim.advice == "Attack")
	await tap("inspect/2")
	assert(game.paused)
	await shot("reports")
	await tap("back")
	var t = b.sim.clock
	b.highlight = b.history.duplicate()
	b.slow = 0.
	b.update(.05)
	assert(b.sim.clock == t and b.display.size() == 4)
	for i in 4:
		assert(b.display[i][4] == b.highlight[1][0][i][4])
	b.end_replay()
	b.sim.seconds = 89.99
	for i in 130:
		game._process(.1)
		if game.page == "result":
			break
	assert(game.page == "result" and game.fights == 1)
	await shot("summary")
	var names = []
	for i in 4:
		names.append(hud.fighter_name(i))
	await tap("again")
	await tap("shuffle")
	await tap("back")
	await tap("back")
	assert(game.page == "result" and !game.choosing)
	for i in 4:
		assert(hud.fighter_name(i) == names[i])
	await tap("again")
	assert(game.choosing == "team")
	await tap("augmented")
	await check_room(true)
	game.go("home")
	await paint()
	await tap("play")
	await tap("sky")
	await tap("boost/1")
	await shot("boost")
	await tap("sky_ar")
	await check_room(false)
	print("PASS team controls, coaching, replay, decision, rematch, tracked modes and fallback")
	game.go("home")
	game.queue_free()
	await process_frame
	await create_timer(.25).timeout
	quit()


func check_room(team):
	var b = game.bout
	assert(game.ar and !game.arena.visible and b.tracked_camera)
	assert(b.sim.fence_radius == b.Spec.ROOM_FENCE and !b.referee.visible)
	assert(b.bots.size() == (4 if team else 2))
	if !team:
		assert(b.suit and !b.venue.visible and b.sim.sky.boost[0] == 1)
	# Inject tracked poses without an Android camera. The two modes must
	# freeze on lost tracking and never let replay move the phone.
	var ar = game.ar
	var packet = PackedFloat32Array([
		ar.State.PREVIEW, 0,1, 1,1, 0,0, 2.0, .04,-.03, .8,.96,1.1,
		1,0,0,0, 0,.92388,-.382683,0, 0,.382683,.92388,0, 0,.29,.48,1, 65535,65535
	])
	ar.apply_frame(game.cam,packet,root.size,.033)
	game._process(.05)
	assert(b.visible and b.sim.clock == 0. and !ar.started)
	packet[0] = ar.State.LOCKED
	ar.apply_frame(game.cam,packet,root.size,.033)
	var camera = game.cam.transform
	b.delay = 0.
	if !team:
		b.sim.sky.fire_drive(b.sim,0,b.sim.sky.WING,Vector3.RIGHT,3.5)
	var lift = 0.
	for i in 76:
		game._process(.05)
		lift = maxf(lift,b.bots[0].position.y)
		if i == 16:
			await shot("tracked_team" if team else "tracked_sky")
	assert(ar.started and b.sim.clock > 0. and game.cam.transform == camera)
	assert(team or lift > .7)
	var time = b.sim.clock
	packet[0] = ar.State.LOST
	ar.apply_frame(game.cam,packet,root.size,.033)
	game._process(.1)
	assert(!b.visible and b.sim.clock == time and game.audio.paused)
	packet[0] = ar.State.LOCKED
	packet[25] = .05
	ar.apply_frame(game.cam,packet,root.size,.033)
	game._process(.05)
	assert(b.visible and game.cam.transform != camera and !game.audio.paused)
	time = b.sim.clock
	game.switch_to_arena()
	assert(b.sim.clock == time and b.venue.visible and !game.ar)
	assert(game.arena.visible == team and !b.tracked_camera and b.referee.visible)
	assert(b.sim.fence_radius == (b.Spec.FENCE if team else b.sim.sky.RADIUS))
