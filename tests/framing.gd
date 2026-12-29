extends SceneTree
# Project the rendered assemblies independently of the camera's plane math.
# Test live exchanges and actual 0.4x highlights, including lost armor.
const CASES = [
	[[0, 0, 0, 0, 0, 0], 3, 0],
	[[2, 2, 2, 2, 2, 2], 1, 0],
	[[1, 2, 3, 0, 2, 1], 3, 0],
	[[3, 3, 3, 3, 3, 3], 2, 25],
	[[3, 1, 3, 0, 1, 3], 3, 22],
	[[1, 1, 1, 1, 1, 1], 1, 48],
]
var game
var highest := 1.
var lowest := 0.
var frames := 0
var replays := 0
var peak_step := 0.
var close_passes := 0
var visor_top := 1.
var trails := 0
var waves := 0
var arcs := {}
var powered := {}


func _initialize():
	if !OS.get_environment("XDG_DATA_HOME").begins_with("/tmp/bb-test-"):
		printerr("Run with XDG_DATA_HOME=$(mktemp -d /tmp/bb-test-XXXXXX)")
		quit(2)
		return
	run.call_deferred()


func check_bot(bot, height):
	var cam = game.cam
	var helmet = bot.shields[0] if bot.shields[0].visible else bot.head.get_child(0)
	var box = helmet.get_aabb()
	if bot.crest and bot.shields[0].visible:
		for corner in 8:
			var tip = bot.crest.to_global(bot.crest.get_aabb().get_endpoint(corner))
			highest = minf(highest, cam.unproject_position(tip).y / height)
	for i in 8:
		var corner = helmet.to_global(box.get_endpoint(i))
		highest = minf(highest, cam.unproject_position(corner).y / height)
	if bot.parts[0] == 3 and bot.shields[0].visible:
		var center = bot.panels[3][0].global_position
		for i in 24:
			var a = i * TAU / 24.
			var p = center + bot.head.global_basis * Vector3(cos(a), sin(a), 0.) * .324
			highest = minf(highest, cam.unproject_position(p).y / height)
	if bot.parts[1] == 1 and bot.shields[1].visible:
		for panel in bot.panels[1]:
			var tip = panel.to_global(Vector3(.59 * signf(panel.position.x), .619, -.44))
			highest = minf(highest, cam.unproject_position(tip).y / height)
	for limb in bot.limbs:
		if limb[5].visible:
			for z in [-.115, .24]:
				var p = limb[5].to_global(Vector3(0, -.12, z))
				lowest = maxf(lowest, cam.unproject_position(p).y / height)


# Compare the visor centre with actual head pivots in screen space.
# This proximity estimate includes passes behind a helmet.
func check_sightlines(b, height):
	var cam = game.cam
	var visor = cam.unproject_position(b.referee.global_position) / height
	visor_top = minf(visor_top, visor.y)
	for bot in b.bots:
		var head = cam.unproject_position(bot.head.global_position) / height
		if visor.distance_to(head) < .058:
			close_passes += 1
			break


func check_drives(b):
	for i in 2:
		var drive = b.fx[i]
		var sample = drive.sample
		if b.slow >= 0.:
			assert(sample == b.highlight[int(b.slow)][7 + i])
		if !sample:
			assert(!drive.halo.visible)
			continue
		if sample[2]:
			var age = b.render_time - sample[2][0]
			assert(age >= -.00001 and age <= drive.PULSE + 1. / 60.)
			waves += 1
		if sample[0] < 0:
			assert(!drive.halo.visible)
			continue
		var path = sample[1]
		assert(path.size() in range(1, drive.TRAIL + 2))
		assert(drive.halo.visible)
		# Compare the reconstructed simulation socket with the independent
		# animated mesh at every exact key. Between keys the wrist rotates.
		if drive.blend < .00001:
			assert(path[0].distance_to(drive.halo.position) < .002)
		trails += 1


func follow(pair, hz):
	seed(78)
	game.skins.equipped = [20, 19, 16, 0, 17, 18][CASES.find(pair)]
	game.parts = pair[0].duplicate()
	game.cup = pair[1]
	game.round_no = 2
	game.start("cup")
	var b = game.bout
	b.sim = b.Bout.new([game.parts, b.bots[1].parts], pair[2])
	var height = root.get_visible_rect().size.y
	var shot = -1
	var last := Vector2.ZERO
	var recorded = {}
	var last_tick = 0
	var before := frames
	var replay_start := replays
	# Allow up to seven 0.4x highlights in addition to the live budget.
	# A final count can run past the bell. Check live time separately.
	for t in (110 + 7 * 6 + ceili(b.delay)) * hz:
		game._process(1. / hz)
		if b.exiting > 0 or game.page != "fight":
			break
		if b.delay > 0:
			continue
		if b.slow >= 0:
			arcs[b.replay_side] = true
			replays += 1
		elif shot >= 0 and shot != 4 and shot != b.previous_shot:
			assert(b.can_cut())
		if !b.history.is_empty():
			check_sightlines(b, height)
			check_drives(b)
			# One hybrid is run at two refresh rates. Capture the full
			# fixed-tick trail and pulse even when rendering skips ticks.
			if pair == CASES[4] and b.slow < 0.:
				var count = roundi(b.sim.clock * 60.)
				for offset in range(count - last_tick):
					var tick = b.history[-1 - offset]
					if tick[7] or tick[8]:
						recorded[count - offset] = [tick[7], tick[8], tick[5]]
				last_tick = count
		if shot == b.previous_shot:
			peak_step = maxf(peak_step, last.distance_to(b.framing))
		shot = b.previous_shot
		last = b.framing
		assert(game.cam.transform.is_finite())
		for bot in b.bots:
			check_bot(bot, height)
		frames += 1
	assert(b.exiting > 0)
	assert(frames - before - (replays - replay_start) <= 110 * hz)
	if pair == CASES[4]:
		if hz == 30:
			powered = recorded
		else:
			assert(powered.size() > 100)
			assert(recorded == powered)
			print("Matching 30/120 Hz effect ticks ", powered.size())


func run():
	root.size = Vector2i(1280, 720)
	game = preload("res://main.tscn").instantiate()
	root.add_child(game)
	game.set_process(false)
	game.audio.enabled = false
	for pair in CASES:
		follow(pair, 30)
		await process_frame
	# Replay the tallest mixed kit at a high refresh rate in Eco.
	game.action("quality")
	follow(CASES[4], 120)
	print("Frames ", frames, " replay ", replays, " vertical bounds ", highest, "–", lowest,
			" peak in-shot correction ", peak_step)
	assert(replays > 0 and frames > 6000)
	assert(highest >= .135 and lowest <= .87)
	print("Close visor passes ", close_passes, " highest visor ", visor_top,
			" powered sockets ", trails, " shock samples ", waves, " arcs ", arcs.size())
	assert(close_passes < frames * .05 and visor_top >= .125)
	assert(trails > 200 and waves > 100 and arcs.size() == 2)
	assert(peak_step < .20)
	print("PASS live and replay framing on factory sets and hybrids")
	quit()
