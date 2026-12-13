extends SceneTree
# Same cross on a hurt chassis. Only the match seed and display cadence
# vary. Exercise the actual broadcast, HUD, audio, pause and replay paths.
const Main = preload("res://main.tscn")
const Bout = preload("res://bout.gd")
const PAIR = [[0, 0, 0, 0, 0, 0], [1, 3, 0, 1, 2, 1]]
const DT = 1. / 60.
var game
var shots = OS.get_environment("COUNT_SHOTS")


func _initialize():
	if !OS.get_environment("XDG_DATA_HOME").begins_with("/tmp/bb-test-"):
		quit(2)
		return
	test.call_deferred()


func paint(label):
	if shots.is_empty():
		return
	game.hud.queue_redraw()
	await process_frame
	await RenderingServer.frame_post_draw
	assert(!game.hud.regions.has("coach/0") and game.hud.regions.has("back"))
	root.get_texture().get_image().save_png(shots + "/" + label + ".png")


func start_case(match_seed):
	if game.bout:
		game.bout.visible = false
		game.bout.queue_free()
	var b = game.Broadcast.new(game.cam, game.audio, game.arena, PAIR, [0, 1], match_seed)
	game.bout = b
	game.add_child(b)
	game.go("fight")
	game.fade = 0.
	b.update(0.)
	b.delay = 0.
	b.replay_cooldown = 0.
	var sim = b.sim
	var a = sim.fighters[0]
	var target = sim.fighters[1]
	a.pos.x = -.99
	target.pos.x = .99
	target.hp = 155. * .35
	sim.attack(0, "Cross")
	a.clock = a.entry + a.exit * .6
	var point = target.pos + Vector3(-.42, 1.97, .16)
	sim.impact(0, [0, point, Vector3.RIGHT, 13., 0, 16, .5], DT)
	assert(sim.count and sim.result < 0 and sim.events.back()[2] == "KNOCKDOWN")
	b.react(sim.events.back())
	return b


func run_case(match_seed, expected, hz):
	var b = start_case(match_seed)
	var sim = b.sim
	var count = sim.count
	var target = sim.fighters[1]
	var healthy = Bout.new(PAIR, match_seed).fighters[1]
	healthy.knocks = 1
	var mild = Bout.StandingCount.new(1, healthy, "Cross", 1, .32, false)
	assert(count.chance(2) < mild.chance(2) and count.chance(1) < count.chance(9))
	assert(count.chance(9) > 0. and count.chance(10) == 0.)
	var rng = RandomNumberGenerator.new()
	rng.state = sim.recovery_rng.state
	var prior = 0
	var braced = false
	var paused = false
	var ten = false
	var picture = false
	for i in hz * 14:
		game._process(1. / hz)
		if b.slow >= 0.:
			break
		if count.number != prior:
			assert(count.number == prior + 1)
			prior = count.number
			assert(game.audio.caller.stream == game.audio.clips["pip" + str(prior)])
			assert(is_equal_approx(game.audio.suspense, count.tension()))
			if prior < 10:
				rng.randf()
			assert(absf(count.elapsed - prior) < .06)
		assert(rng.state == sim.recovery_rng.state)
		if !count.rising and target.fall.rise_time > .14:
			braced = true
		if prior == 2 and !paused:
			paused = true
			var elapsed = count.elapsed
			game.back()
			game._process(.11)
			assert(count.elapsed == elapsed and game.paused)
			game.back()
		if prior == 3 and count.elapsed > 3.32 and !picture:
			picture = true
			await paint("beat" + str(match_seed))
		if prior == 10 and !ten:
			ten = true
			await paint("out")
		if count.rising and target.fall.rise_time > .41 and target.fall.rise_time < .46:
			await paint("rise" + str(match_seed))
	assert(prior == expected and ten == (expected == 10))
	assert(b.slow >= 0 and b.highlight.back()[0][0][5] < 1.35)
	assert(sim.recovery_rng.state == rng.state)
	var before = sim.clock
	game._process(.1)
	assert(sim.clock == before and rng.state == sim.recovery_rng.state)
	b.end_replay()
	if ten:
		assert(sim.result == 0 and sim.cause == "KNOCKOUT" and target.down == 1.)
	else:
		assert(sim.result < 0 and !sim.count and target.down == 0.)
	print("Seed ", match_seed, " at ", hz, " Hz, count ", prior, " braced ", braced)
	return braced


func test():
	game = Main.instantiate()
	root.add_child(game)
	game.set_process(false)
	game.parts = PAIR[0].duplicate()
	game.start("quick")
	var effort = false
	for data in [[181, 1, 30], [161, 4, 60], [162, 9, 30], [151, 10, 60]]:
		var tried = await run_case(data[0], data[1], data[2])
		effort = effort or tried
	assert(effort)
	# A last-second count must finish before the decision.
	for match_seed in [151, 162]:
		var sim = start_case(match_seed).sim
		sim.seconds = 89.96
		for i in 650:
			sim.tick(DT)
			if sim.result >= 0:
				break
		assert(sim.seconds == 90. and sim.clock > 9.)
		assert(sim.cause == ("KNOCKOUT" if match_seed == 151 else "DECISION"))
	# Retire pending voices on the audio thread before removing the buses.
	game.audio.enabled = false
	await process_frame
	await create_timer(.42).timeout
	game.queue_free()
	await create_timer(.2).timeout
	print("PASS count cadence, condition, pause, recovery, ten, impact replay and final bell")
	quit()
