extends SceneTree
# Run a whole seeded elimination, including the ten count. No forced result.


func _initialize():
	if !OS.get_environment("XDG_DATA_HOME").begins_with("/tmp/bb-test-"):
		quit(2)
		return
	test.call_deferred()


func test():
	var game = preload("res://main.tscn").instantiate()
	root.add_child(game)
	game.set_process(false)
	# Seed 43 reaches the bell after the new mat contacts. Seed 45 ends in a live KO.
	seed(45)
	var kits = [[0,1,1,3,4,0],game.Spec.random_kit(),game.Spec.random_kit(),game.Spec.random_kit()]
	var b = game.Broadcast.new(game.cam, game.audio, game.arena, kits, [0,4,1,2], 45, false)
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
		b.update(.08)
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
