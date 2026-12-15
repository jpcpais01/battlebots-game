extends SceneTree
const Kits = preload("res://tests/footwork.gd").KITS
const Show = preload("res://walkout.gd")
var game
var drift = 0.
var gap = 0.
var sweep = 0.


func _initialize():
	if !OS.get_environment("XDG_DATA_HOME").begins_with("/tmp/bb-test-"):
		quit(2)
		return
	test.call_deferred()


func measure(b, hz):
	var sim = b.sim
	var rng = sim.rand.state
	var previous = {}
	var contact = false
	var before = sim.frame().duplicate(true)
	while b.entrance:
		game._process(1./hz)
		assert(b.history.is_empty() and sim.clock == 0. and sim.seconds == 0.)
		assert(sim.rand.state == rng and sim.frame() == before)
		if !b.entrance:
			break
		var t = b.entrance.time
		var tips = []
		for i in 2:
			var bot = b.bots[i]
			var fist = bot.limbs[i][2]
			tips.append(fist.to_global(Vector3.BACK*bot.knuckles[i].get_aabb().end.z))
			for j in 2:
				var foot = bot.limbs[j][5]
				var pos = foot.global_position
				var planted = foot.position.y < .12501
				if previous.has(foot):
					var delta = previous[foot][0].distance_to(pos)
					if planted and previous[foot][1]:
						drift = maxf(drift,delta)
					sweep = maxf(sweep,delta*hz)
				previous[foot] = [pos,planted]
		if t >= Show.TOUCH and t <= Show.TOUCH+.18:
			gap = maxf(gap,tips[0].distance_to(tips[1]))
			contact = true
	assert(contact and b.delay == 0. and b.referee.visible)
	for i in 2:
		assert(b.bots[i].position == sim.fighters[i].pos and b.poses[i] == sim.fighters[i].pose)
	game._process(.05)
	assert(sim.clock > 0. and b.history.size() == 3)


func check_aerial_pan(b):
	# A sustained climb should show the same side of both bots on a
	# 30 Hz phone and a 120 Hz display at the same instant.
	b.delay = 0.
	b.bots[0].position.y += 2.
	b.suit.cinema = .72
	var pans = []
	for hz in [30, 60, 120]:
		b.cut = 5.
		b.angle = 0.
		for frame in hz / 2:
			b.camera(1. / hz)
		var back = b.cam.global_basis.z
		pans.append(atan2(back.x, back.z))
		assert(absf(angle_difference(pans[0], pans.back())) < .001)


func test():
	root.size = Vector2i(1280,720)
	game = preload("res://main.tscn").instantiate()
	root.add_child(game)
	game.set_process(false)
	game.beach = false
	game.go("home")
	game.audio.enabled = false
	var sets = Kits + [[2,2,2,1,4,2],[3,3,3,3,3,3],[1,1,1,1,1,1],[5,5,5,5,5,5],[6,6,6,6,6,6],[5,6,2,1,5,6]]
	for n in sets.size():
		if n == 4:
			game.action("quality")
		game.parts = sets[n].duplicate()
		seed(78+n)
		game.start("cup" if n%2 else "quick")
		measure(game.bout,[30,60,120][n%3])
		await process_frame
	print("Peak glove gap ",gap," planted movement ",drift," swing speed ",sweep)
	assert(gap < .012 and drift < .003)
	game.start("quick")
	var b = game.bout
	game._process(.1)
	game.back()
	var moment = b.entrance.time
	game._process(.1)
	assert(b.entrance.time == moment)
	game.back()
	game.action("skip")
	assert(!b.entrance and !b.delay and !b.sim.clock)
	assert(!game.arena.people.get_shader_parameter("tunnels"))
	assert(game.arena.surface.get_shader_parameter("procession") == Vector2.ZERO)
	game.start("sky")
	assert(!game.bout.entrance and game.bout.delay == game.bout.WALKOUT)
	check_aerial_pan(game.bout)
	game.start("quick",true)
	assert(!game.bout.entrance and game.bout.tracked_camera)
	game.go("home")
	game.queue_free()
	await process_frame
	print("PASS entrances, glove contact, foot plants, AI isolation, pause, skip, Skybreak and AR")
	quit()
