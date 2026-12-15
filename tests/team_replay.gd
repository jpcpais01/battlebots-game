extends SceneTree
# Run a whole seeded elimination, including the ten count. No forced result.


func _initialize():
	if !OS.get_environment("XDG_DATA_HOME").begins_with("/tmp/bb-test-"):
		quit(2)
		return
	test.call_deferred()


# Project the drawn helmet corners and soles independently of the
# camera fit. During a replay only the decisive pair has to fit.
func check_frame(b):
	var h = b.cam.get_viewport().get_visible_rect().size.y
	for i in 4:
		if b.display[i][9] < 0 or !b.director.featured(i):
			continue
		var bot = b.bots[i]
		if bot.shields[0].visible:
			for corner in 8:
				var p = bot.head.to_global(b.helmets[i].get_endpoint(corner))
				assert(b.cam.unproject_position(p).y > h * .135)
		for limb in bot.limbs:
			if limb[5].visible:
				for z in [-.145, .27]:
					var sole = limb[5].to_global(Vector3(0., -.124, z))
					assert(b.cam.unproject_position(sole).y < h * .865)


func test():
	var game = preload("res://main.tscn").instantiate()
	root.add_child(game)
	game.set_process(false)
	# With the current weights seed 43 reaches the decisive ten count.
	seed(43)
	var kits = [[0,1,1,3,4,0],game.Spec.random_kit(),game.Spec.random_kit(),game.Spec.random_kit()]
	var b = game.Broadcast.new(game.cam, game.audio, game.arena, kits, [0,4,1,2], 43, false)
	game.bout = b
	game.add_child(b)
	game.match_type = "team"
	game.roster = [0,1,2,3]
	game.go("fight")
	b.update(0.)
	b.delay = 0.
	var shorthanded = false
	var final_replay = false
	var stamp = -1.
	for frame in 1950:
		var bearing = b.director.bearing
		var replay = b.director.replay
		b.update(.08)
		check_frame(b)
		if replay == b.director.replay:
			assert(absf(angle_difference(bearing, b.director.bearing)) < .055)
		elif !b.director.replay:
			assert(is_equal_approx(b.director.bearing, b.director.live_angle))
		assert(b.exiting == 0.)
		if b.sim.result < 0:
			if b.sim.team.out.has(true):
				shorthanded = true
				assert(game.audio.bell_in <= 0. and !b.completed)
		elif b.slow >= 0.:
			if !final_replay:
				stamp = b.sim.clock
				assert(stamp - b.render_time > 9.)
				assert(b.highlight[0][0].size() == 4)
				var pair = b.director.focus_mask
				assert((pair & 5) and (pair & 10))
				final_replay = true
			assert(stamp == b.sim.clock)
		if b.completed:
			break
	assert(shorthanded and final_replay and b.completed)
	var total := Vector2.ZERO
	for point in b.damage_chart:
		total += point
	assert(total.x > 0 and total.y > 0 and b.damage_chart.size() <= 90)
	assert(b.slow < 0. and !game.audio.replay and b.sim.cause == "KNOCKOUT")
	assert(is_equal_approx(b.render_time, b.sim.clock))
	print("PASS first elimination, short-handed play, decisive impact replay and live restoration")
	game.queue_free()
	await process_frame
	quit()
