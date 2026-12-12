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


func follow(pair, hz):
	seed(78)
	game.parts = pair[0].duplicate()
	game.cup = pair[1]
	game.round_no = 2
	game.start("cup")
	var b = game.bout
	b.sim = b.Bout.new([game.parts, b.bots[1].parts], pair[2])
	var height = root.get_visible_rect().size.y
	var shot = -1
	var last := Vector2.ZERO
	for t in 110 * hz:
		game._process(1. / hz)
		if b.exiting > 0 or game.page != "fight":
			break
		if b.delay > 0:
			continue
		if b.slow >= 0:
			replays += 1
		if shot == b.previous_shot:
			peak_step = maxf(peak_step, last.distance_to(b.framing))
		shot = b.previous_shot
		last = b.framing
		assert(game.cam.transform.is_finite())
		for bot in b.bots:
			check_bot(bot, height)
		frames += 1
	assert(b.exiting > 0)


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
	assert(peak_step < .20)
	print("PASS live and replay framing on factory sets and hybrids")
	quit()
