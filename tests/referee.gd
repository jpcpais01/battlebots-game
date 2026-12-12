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
	seed(78)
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
	for i in 2000:
		game._process(1. / 30.)
		assert(ref.transform.is_finite())
		if b.delay > 0:
			var pixel = game.cam.unproject_position(ref.global_position)
			assert(absf(pixel.x - root.get_visible_rect().size.x * .5) < 1.)
			continue
		if b.exiting > 0:
			escorted = escorted or b.exiting > 1.3 and ref.visor.get_shader_parameter("smile") > .9
			if game.page == "result":
				break
			continue
		if b.history.is_empty():
			continue
		var point = ref.position.slide(Vector3.UP)
		assert(point.length() <= 4.231)
		var right = (b.bots[1].position - b.bots[0].position).slide(Vector3.UP).normalized()
		var mid = (b.bots[0].position + b.bots[1].position) * .5
		var side = right.dot(point - mid)
		min_side = minf(side, min_side)
		max_side = maxf(side, max_side)
		assert(right.cross(Vector3.UP).dot(point - mid) < -.65)
		saw_flinch = saw_flinch or ref.flinch > .8
		saw_check = saw_check or ref.checking > .74
		if b.slow >= 0:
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
	game.queue_free()
	await process_frame
	quit()
