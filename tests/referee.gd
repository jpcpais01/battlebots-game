extends SceneTree
# Replay and pause must leave the live patrol and the combat RNG alone.
const Bout = preload("res://bout.gd")


func _initialize():
	if not OS.get_environment("XDG_DATA_HOME").begins_with("/tmp/bb-test-"):
		printerr("Please run using XDG_DATA_HOME=$(mktemp -d /tmp/bb-test-XXXXXX)")
		quit(2)
		return
	test.call_deferred()


func test():
	var game = preload("res://main.tscn").instantiate()
	root.add_child(game)
	game.set_process(false)
	game.audio.enabled = false
	# Three knockdowns and a KO. Seed 78 now reaches the bell and has no terminal hit to replay.
	seed(79)
	game.cup = 3
	game.round_no = 2
	game.start("cup")
	var b = game.bout
	var ref = b.referee
	var baseline = Bout.new([b.bots[0].parts, b.bots[1].parts], game.rng_seed)
	assert(ref.fans.size() == 2 and ref.get_child_count() == 4)
	assert("pip_ready" in game.audio.clips and "pip_salute" in game.audio.clips)
	var replay_frames = 0
	var min_side = 0.
	var max_side = 0.
	var saw_flinch = false
	var saw_check = false
	var replay_light = false
	var replay_cheer = false
	var escorted = false
	var final_replay = false
	# Allow a full round, the last count and replay breaks.
	for i in 4500:
		game._process(1. / 30.)
		assert(ref.transform.is_finite())
		if b.delay > 0:
			assert(ref.visible == (b.entrance.time >= b.entrance.WIDE))
			if ref.visible:
				var pixel = game.cam.unproject_position(ref.global_position)
				assert(absf(pixel.x - root.get_visible_rect().size.x * .5) < root.get_visible_rect().size.x * .12)
			continue
		if b.exiting > 0:
			assert(final_replay and b.previous_shot == 4)
			escorted = escorted or b.exiting > 1.3 and ref.visor.get_shader_parameter("smile") > .9
			if game.page == "result":
				break
			continue
		if b.history.is_empty():
			continue
		var point = ref.position.slide(Vector3.UP)
		assert(point.length() <= b.sim.fence_radius - .619)
		var right = (b.bots[1].position - b.bots[0].position).slide(Vector3.UP).normalized()
		var mid = (b.bots[0].position + b.bots[1].position) * .5
		var side = right.dot(point - mid)
		min_side = minf(side, min_side)
		max_side = maxf(side, max_side)
		assert(right.cross(Vector3.UP).dot(point - mid) < -.65)
		saw_flinch = saw_flinch or ref.flinch > .8
		saw_check = saw_check or ref.checking > .74
		if b.history.size()>1:
			assert(absf(b.history[-1][4]-b.history[-2][4])<.144)
		assert(is_equal_approx(b.history.back()[1], b.WALKOUT + b.sim.clock))
		if b.slow >= 0:
			final_replay = final_replay or b.sim.result >= 0
			if replay_frames == 0:
				var paused = ref.transform
				game.back()
				game._process(.1)
				assert(ref.transform == paused)
				game.back()
			var k = int(b.slow)
			var first = b.highlight[k][3][0]
			var next = b.highlight[mini(k + 1, b.highlight.size() - 1)][3][0]
			assert(ref.position.is_equal_approx(first.lerp(next, fmod(b.slow, 1.))))
			var frame = b.highlight[k]
			var following = b.highlight[mini(k + 1, b.highlight.size() - 1)]
			var response = lerpf(frame[4], following[4], fmod(b.slow, 1.))
			assert(is_equal_approx(game.arena.people.get_shader_parameter("cheer"), response))
			var light = b.Forge.alloy.get_shader_parameter("flash")
			assert(light.w <= frame[5].w + .0001)
			replay_light = replay_light or light.w > .01
			replay_cheer = replay_cheer or response > .1
			replay_frames += 1
	assert(replay_light and replay_cheer)
	assert(saw_flinch and saw_check and escorted and replay_frames > 20)
	assert(min_side < -1.6 and max_side > 1.6)
	while baseline.result == -1:
		baseline.tick(1. / 60.)
	assert(baseline.result == b.sim.result and baseline.seconds == b.sim.seconds)
	for i in 2:
		assert(baseline.fighters[i].parts == b.sim.fighters[i].parts)
	print(
		"PASS referee entrance, patrol, flinch, knockdown, pause, replay, escort and unchanged fight outcome"
	)
	for maker in 4:
		var low = extraction(game, maker, 30)
		for hz in [60, 120]:
			var high = extraction(game, maker, hz)
			assert(high.size() == low.size())
			for i in low.size():
				assert(low[i].distance_to(high[i]) < .0001)
		await process_frame
	print("PASS terminal replay cut, wrist, cuff, visor clearance and extraction at 30/60/120 Hz")
	game.queue_free()
	await process_frame
	quit()


# Compare the same extraction at three refresh rates, including a lost
# arm, a missing glove and a close pickup at the rail.
func extraction(game, maker, hz):
	game.parts = [maker, maker, maker, maker, maker, maker]
	game.start("quick")
	var b = game.bout
	game.action("skip")
	b.sim.result = 1
	var bot = b.bots[0]
	var a = b.sim.fighters[0]
	a.pos = Vector3(3.43, 0, -.54)
	a.yaw = 1.48
	a.pose = bot.Rig.solve(bot.parts, {"down": 1., "fall_side": -.54}, 0.)
	if maker == 1:
		a.broken[3] = 1
	if maker == 2:
		a.broken[4] = 1
	if maker == 3:
		a.broken[3] = 0
		a.broken[4] = 1
	b.apply(b.sim.frame(), 0.)
	var side = bot.salute_side()
	assert(side == (0 if maker in [1, 2] else 1))
	var hand = bot.limbs[side][2]
	var path = PackedVector3Array()
	var last = hand.basis.z
	var swings = 0
	var direction = 0
	var height = root.get_visible_rect().size.y
	for i in 4 * hz:
		b.update(1. / hz)
		assert(b.stretch.position.is_equal_approx(bot.position - Vector3.UP * .128 * bot.scale.y))
		# Deployment should not override the solved wrist on a single frame.
		if b.exiting > .75:
			assert(hand.basis.z.angle_to(last) < 11. / hz)
		last = hand.basis.z
		if b.exiting > 1.5:
			var elbow = bot.limbs[side][1]
			var arm = hand.position - elbow.position
			assert(absf(arm.length() - elbow.scale.y * .5) < .0001)
			assert(arm.angle_to(hand.basis.z) < .35)
			if absf(arm.z) > .12 and signf(arm.z) != direction:
				direction = signf(arm.z)
				swings += 1
			var sign_pos = game.cam.unproject_position(hand.global_position)
			var pip = game.cam.unproject_position(b.referee.global_position)
			assert(sign_pos.y / height > .055)
			assert(absf(pip.x - sign_pos.x) / height > .35)
		if (i + 1) % (hz / 30) == 0 or b.completed:
			path.append(bot.position)
			path.append(hand.global_position)
		if b.completed:
			break
	assert(swings == 4)
	assert(b.completed and bot.position.length() < 3.)
	return path
