extends SceneTree
# Integration checks use a private save folder and the normal audio graph.
const Main = preload("res://main.tscn")


func _initialize():
	if not OS.get_environment("XDG_DATA_HOME").begins_with("/tmp/bb-test-"):
		printerr("Please run using XDG_DATA_HOME=$(mktemp -d /tmp/bb-test-XXXXXX)")
		quit(2)
		return
	test.call_deferred()


func test():
	var bus_count = AudioServer.bus_count
	var game = Main.instantiate()
	root.add_child(game)
	game.set_process(false)
	var mix = game.audio
	mix.noise.seed = 49
	assert(mix.clips.size() == 128 and "flare" in mix.clips and mix.players.size() == 16)
	assert(AudioServer.bus_count == bus_count + 3)
	for name1 in mix.clips:
		var s = mix.clips[name1]
		assert(s.get_length() > .08 and s.mix_rate == 32000)
		if name1 in mix.LOOPS:
			assert(s.loop_mode == AudioStreamWAV.LOOP_FORWARD)
			assert(s.stereo == (name1 == "crowd"))
			assert(is_equal_approx(s.get_length(), 11. if s.stereo else 8.))
			assert(s.loop_end == s.data.size() / (4 if s.stereo else 2))
		else:
			assert(s.loop_mode == AudioStreamWAV.LOOP_DISABLED)
	for group in ["strike", "heavy", "kick", "fist", "land", "step", "block"]:
		var last = ""
		for i in 12:
			var key = mix.variant(group)
			assert(key != last and key in mix.clips)
			last = key
	for i in 13:
		assert(("drive" + str(i)) in mix.clips)
		assert(("release" + str(i)) in mix.clips)
	for key in ["reveal", "swatch"]:
		assert(key in mix.clips)
	for i in 6:
		mix._process(.1)
	assert(mix.beds[0].playing)
	game.action("voice")
	assert(!mix.beds[0].playing)
	for i in 16:
		mix.play("bell", -45., 1., 0., 3)
	var before = mix.serial
	mix.play("step0", -45., 1., 0., 0)
	assert(mix.serial == before)
	game.action("sound")
	for p in mix.players + mix.beds:
		assert(!p.playing)
	game.action("sound")
	game.start("quick")
	mix._process(.1)
	assert(mix.beds[1].playing)
	check_pip(mix)
	game.back()
	mix._process(.5)
	assert(!mix.beds[1].playing)
	game.back()
	var bout = game.bout
	var ring = bout.foley
	var fighter = bout.sim.fighters[0]
	fighter.down = 1.
	fighter.air = .33
	ring.motion(bout.sim)
	assert(ring.take() == null)
	fighter.air = 0.
	for i in 20:
		ring.motion(bout.sim)
	var fall = ring.take()
	assert(fall.size() == 1 and fall[0][0].begins_with("land"))
	fighter.kit = [0, 1, 2, 3, 1, 0]
	var hit = ["hit", 1, "BLOCK", 3, 2., false, Vector3.ZERO, -1, 88., "Cross"]
	ring.impact(hit, fighter, false)
	var cues = ring.take()
	assert(cues.size() == 2 and cues[0][0].begins_with("block") and cues[1][0] == "shell3")
	hit[2] = "CROSS"
	hit[7] = 1
	ring.impact(hit, fighter, true)
	cues = ring.take()
	assert(cues.size() == 4 and cues[2][0] == "release1" and cues[3][0].begins_with("tear"))
	mix.stop_effects()
	ring.replay_frame(cues)
	for i in cues.size():
		var p = mix.players[i]
		assert(p.stream == mix.clips[cues[i][0]])
		assert(is_equal_approx(p.pitch_scale, cues[i][3] * .63))
	hit[2] = "CLASH"
	hit[7] = -1
	ring.impact(hit, fighter, false)
	assert(ring.take()[0][0].begins_with("clash"))
	hit[2] = "CROSS"
	hit.append_array([5, Vector3.RIGHT, Vector3(1., 6., 0.)])
	ring.impact(hit, fighter, false)
	var glance = ring.take()[0]
	assert(glance[0].begins_with("skim"))
	hit[12] = Vector3(9., 0., 0.)
	hit[8] = 252.
	ring.impact(hit, fighter, false)
	var direct = ring.take()[0]
	assert(direct[0].begins_with("heavy") and direct[2] > glance[2])
	for i in 13:
		hit[7] = i
		ring.impact(hit, fighter, false)
		assert(ring.take()[2][0] == "release" + str(i))
	if !throw_replay(game):
		quit(1)
		return
	mix.enabled = false
	# Let the audio thread retire queued playbacks before freeing the buses.
	await process_frame
	await create_timer(.42).timeout
	game.queue_free()
	await create_timer(.2).timeout
	assert(AudioServer.bus_count == bus_count)
	print(
		"PASS 128 cues, loops, pool priority, mute, pause, voice isolation, single landing, recovery steps, hit layers and replay"
	)
	quit()


func throw_replay(game):
	# Record a real throw in the opening exchange and check the cues in
	# the same frame history that slow motion plays back.
	seed(78)
	game.cup = 3
	game.round_no = 2
	game.start("cup")
	game.action("skip")
	var bout = game.bout
	bout.sim = bout.Bout.new([game.parts, bout.bots[1].parts], 16)
	# Isolate this throw from the AI's choice of opening and from other
	# replay-worthy impacts. Resolve the real grip, flight and touchdown.
	for i in 2:
		var actor = bout.sim.fighters[i]
		actor.pos.x = .72 * (2 * i - 1)
		actor.feet.clear()
		bout.sim.transition(actor, "Block", 3.)
	bout.sim.tick(1. / 60.)
	bout.sim.attack(0, "Throw")
	bout.replay_cooldown = 0.
	for i in 200:
		game._process(1. / 30.)
		if bout.slow >= 0.:
			break
	if bout.slow < 0.:
		return false
	var grip = -1
	var landing = -1
	for k in bout.highlight.size():
		var frame = bout.highlight[k]
		if !frame[2]:
			continue
		for cue in frame[2]:
			if cue[0] == "grip":
				assert(grip < 0)
				grip = k
			if cue[0].begins_with("land"):
				assert(landing < 0 and k > 0)
				assert(bout.highlight[k - 1][0][1][0].y > 0.)
				assert(frame[0][1][0].y == 0.)
				landing = k
	# A close throw should play side-on. Skipping at a high refresh rate
	# must hold the final recorded pose until another simulation tick.
	assert(bout.replay_width < .1)
	bout.end_replay()
	var resume = bout.render_time
	var ref = bout.referee.transform
	bout.accumulator = 0.
	bout.update(1. / 120.)
	assert(bout.render_time == resume and bout.referee.transform == ref)
	# After replay, the bracing foot and trailing foot each strike once
	# on the very frame that the boot seats on the canvas.
	var defender = bout.sim.fighters[1]
	var heard = []
	for i in 75:
		bout.update(1. / 60.)
		var j = defender.fall.footfall
		var frame = bout.history.back()
		if frame[2]:
			for cue in frame[2]:
				if cue[0].begins_with("step") and cue[1].distance_to(defender.pos) < .8:
					assert(j >= 0 and cue[1].is_equal_approx(defender.feet[j]))
					assert(cue[4] > 0)
					heard.append(j)
		if defender.down == 0.:
			break
	assert(heard == [0, 1])
	return grip >= 0 and landing > grip and landing < bout.highlight.size() - 1

func check_pip(mix):
	mix.commentary_enabled = false
	for beat in range(1, 11):
		mix.call_number(beat)
		assert(mix.caller.playing and mix.caller.stream == mix.clips["pip" + str(beat)])
		assert(mix.caller.stream.get_length() < .8)
	assert(mix.bell_in > 0.)
	var before = mix.serial
	mix.pause_match(true)
	mix._process(.8)
	assert(mix.serial == before and mix.bell_in > 0.)
	mix.pause_match(false)
	mix._process(.4)
	assert(mix.serial == before)
	mix._process(.2)
	assert(mix.serial == before + 1 and mix.bell_in <= 0.)
	mix.pause_match(true)
	assert(!mix.caller.playing)
	mix.pause_match(false)
	mix.replay = true
	mix.call_number(9)
	assert(!mix.caller.playing)
	mix.replay = false
	mix.call_number(9)
	mix.enabled = false
	assert(!mix.caller.playing)
	mix.enabled = true
	mix.cheer_wait = 2.
	mix.comeback(9)
	assert(mix.players[0].stream == mix.clips.miracle and mix.players[0].playing)
	mix.stop_effects()
	mix.commentary_enabled = true
