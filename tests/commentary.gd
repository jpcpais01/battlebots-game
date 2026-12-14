extends SceneTree
# Exercise real compressed takes in the game and use their actual durations
# to check scheduling across complete bouts without waiting for wall time.
const Main = preload("res://main.tscn")
const AR = preload("res://ar_view.gd")
const Bout = preload("res://bout.gd")
const Spec = preload("res://spec.gd")


class ClockPlayer:
	var playing = false
	var stream

	func play():
		pass


func _initialize():
	if !OS.get_environment("XDG_DATA_HOME").begins_with("/tmp/bb-test-") or OS.has_feature("android"):
		quit(2)
		return
	test.call_deferred()


func test():
	var game = Main.instantiate()
	root.add_child(game)
	game.set_process(false)
	var mix = game.audio
	mix.set_process(false)
	var desk = mix.booth
	desk.random.seed = 83
	if desk.voices.size() != 181:
		printerr("Incomplete voice bank: ", desk.voices.size())
		quit(1)
		return
	var roles = JSON.parse_string(FileAccess.get_file_as_string("res://tools/commentary.json"))
	assert(roles.size() == desk.voices.size())
	for key in roles:
		assert(desk.voices.has(key))
		var stream = desk.voices[key]
		assert(stream is AudioStreamMP3 and !stream.loop)
		assert(stream.get_length() > .15 and stream.get_length() < 5.)
	check_controls(game)
	check_priority(desk)
	check_reactions(desk)
	check_count(desk)
	check_specials(desk)
	check_matches(desk, roles)
	mix.enabled = false
	await process_frame
	await create_timer(.15).timeout
	game.queue_free()
	await create_timer(.1).timeout
	print("PASS commentary bank, AR loss, pause, coach, stale reads, replay, outro and 12 seeded bouts")
	quit()


func check_controls(game):
	var mix = game.audio
	var desk = mix.booth
	game.start("quick", true)
	assert(!mix.can_comment())
	game.ar.state = AR.State.LOCKED
	game._process(.03)
	assert(mix.can_comment())
	for i in 5:
		desk.offer(["drive" + str(i)], desk.LEAD, 8)
		mix._process(.16)
		assert(mix.speaker.playing and mix.duck > 0.)
		match i:
			0:
				game.ar.state = AR.State.LOST
				game._process(.05)
				assert(mix.paused and !mix.speaker.playing)
				game.ar.state = AR.State.LOCKED
				game._process(.05)
			1:
				game.back()
				assert(game.paused and !mix.speaker.playing)
				game.back()
			2:
				mix.coach_listening = true
				assert(!mix.speaker.playing)
				mix.coach_listening = false
			3:
				mix.commentary_enabled = false
				assert(!mix.speaker.playing and mix.enabled)
				mix.commentary_enabled = true
			4:
				mix.enabled = false
				assert(!mix.speaker.playing)
				mix.enabled = true
		mix._process(.38)
		assert(mix.can_comment() and desk.pending.is_empty())
		assert(!mix.speaker.playing and mix.duck == 0.)
	game.go("home")
	assert(!mix.can_comment())


func check_priority(desk):
	desk.reset()
	var player = ClockPlayer.new()
	desk.offer(["distance"], desk.ANALYST, 2)
	desk.offer(["down0"], desk.LEAD, 10)
	desk.advance(.16, player)
	assert(desk.last_line == "down0")
	desk.advance(6., player)
	desk.offer(["pressure"], desk.ANALYST, 4, .45)
	desk.advance(.52, player)
	assert(desk.last_line == "down0" and desk.pending.is_empty())
	desk.highlight()
	desk.resume_live()
	assert(desk.pending.is_empty())
	var sim = Bout.new([Spec.standard, Spec.standard], 37)
	sim.result = 1
	sim.cause = "KNOCKOUT"
	desk.observe(sim, true)
	desk.highlight()
	desk.advance(.19, player)
	assert(desk.last_line.begins_with("ko"))
	var close = desk.last_line
	desk.advance(5., player)
	assert(desk.last_line == close)
	desk.evacuate()
	desk.advance(.01, player)
	desk.advance(.22, player)
	assert(desk.last_line == "flawless")


func check_reactions(desk):
	var player = ClockPlayer.new()
	desk.reset()
	desk.recent.clear()
	var sim = Bout.new([Spec.standard, Spec.standard], 37)
	sim.clock = 4.
	var block = ["hit", 0, "BLOCK", 3, 1., false, Vector3.ZERO, -1, 0., "Jab"]
	var cross = ["hit", 0, "CROSS", 1, 12., false, Vector3.ZERO, -1, 0., "Cross"]
	desk.contact(sim, block, true)
	desk.contact(sim, block, true)
	desk.contact(sim, cross, true)
	assert(desk.pending.key in desk.SHOCK)
	desk.advance(.45, player)
	assert(desk.last_line == "" and desk.pending.is_empty())
	# A fresh call can slip in just after a completed sentence. Neither
	# the live clock nor a stalled decoder can cause two voices to overlap.
	desk.offer(["guard0"], desk.ANALYST, 4)
	desk.advance(.16, player)
	desk.advance(player.stream.get_length() - .08, player)
	desk.offer(["down2"], desk.LEAD, 10)
	desk.advance(.09, player)
	assert(desk.last_line == "guard0")
	player.playing = true
	desk.advance(.1, player)
	assert(desk.last_line == "guard0")
	player.playing = false
	desk.advance(.02, player)
	assert(desk.last_line == "down2")
	desk.advance(6., player)
	sim.fighters[0].hp = 100.
	desk.observe(sim, true)
	sim.fighters[1].hp = 90.
	desk.observe(sim, true)
	assert(desk.pending.key.begins_with("swing"))
	desk.advance(.16, player)
	assert(desk.last_line.begins_with("swing"))
	desk.advance(5., player)
	desk.offer(["five"], desk.ROBOT, 8)
	desk.advance(.18, player)
	desk.advance(4., player)
	desk.offer(["ten"], desk.ROBOT, 8)
	assert(desk.pending.is_empty())
	# Exercise the expiring two-mic exchange independently of the bout RNG.
	var answered = false
	for i in 12:
		desk.reset()
		desk.recent.clear()
		desk.offer(["pop0"], desk.LEAD, 9)
		desk.advance(.16, player)
		if desk.pending.is_empty():
			continue
		desk.advance(player.stream.get_length(), player)
		assert(desk.last_line == "pop0")
		desk.advance(.44, player)
		assert(desk.last_role == desk.ANALYST and desk.last_line.begins_with("react"))
		answered = true
		break
	assert(answered)


func check_specials(desk):
	var sim = Bout.new([Spec.standard, Spec.standard], 37)
	var player = ClockPlayer.new()
	for i in Spec.FX_OWNER.size():
		desk.reset()
		desk.recent.clear()
		var slot = 4 if i in Spec.HAND_FX else 5
		var move = Spec.models[slot][Spec.FX_OWNER[i]]
		desk.contact(sim, ["hit", 0, "CLEAN", 1, 13., false, Vector3.ZERO, i, 0., move], true)
		desk.advance(.1, player)
		assert(desk.last_line == "drive" + str(i))
		desk.advance(4., player)
		desk.contact(sim, ["hit", 0, "CLEAN", 1, 13., false, Vector3.ZERO, (i+1)%13, 0., move], true)
		assert(!desk.pending.get("key", "").begins_with("drive"))


func check_matches(desk, roles):
	desk.bouts = 0
	desk.recent.clear()
	seed(2938)
	desk.random.seed = 79
	var player = ClockPlayer.new()
	var counts = [0, 0, 0]
	var unique = {}
	var full = 0
	for run in 12:
		var sim = Bout.new([Spec.random_kit(), Spec.random_kit()], run)
		desk.reset()
		var said = {}
		for i in 5900:
			sim.tick(1. / 60.)
			desk.observe(sim, true)
			if sim.result != -1 and sim.clock - sim.seconds > 3.8 and !desk.exit_deadline:
				desk.evacuate()
			var last = desk.last_line
			var previous_end = desk.speaking_to
			desk.advance(1. / 60., player)
			var key = desk.last_line
			if key != last:
				assert(desk.time >= previous_end and !said.has(key))
				assert(roles[key][0] == ["lead", "analyst", "robot"][desk.last_role])
				said[key] = true
				counts[desk.last_role] += 1
				unique[key] = true
			if desk.exit_deadline and desk.time > desk.exit_deadline:
				break
		assert(sim.result >= 0 and desk.terminal)
		full += int(!desk.turns.has(0))
	print("Commentary calls ", counts, " unique ", unique.size(), " all three voices ", full, "/12")
	assert(full >= 8 and unique.size() >= 55)
	assert(counts[0] > counts[1] + counts[2] and counts[1] >= 10 and counts[2] >= 8)


func check_count(desk):
	var player = ClockPlayer.new()
	for stood in [true, false]:
		desk.reset()
		desk.recent.clear()
		var sim = Bout.new([Spec.standard, Spec.standard], 37)
		sim.clock = 30.
		var bot = sim.fighters[1]
		bot.knocks = 1
		bot.down = 1.
		sim.count = Bout.StandingCount.new(1, bot, "Cross", 0, 1., true)
		for beat in range(1, 10):
			sim.count.rising = stood and beat == 9
			sim.events.assign([["count", 1, beat]])
			desk.observe(sim, true)
			for i in 60:
				desk.advance(1. / 60., player)
			assert(!desk.last_line.begins_with("rise") and !desk.last_line.begins_with("ko"))
		assert(desk.used.is_empty() and desk.pending.is_empty())
		if stood:
			bot.down = 0.
			sim.count = null
			sim.events.assign([["up", 1, 9]])
			desk.observe(sim, true)
			desk.advance(.12, player)
			assert(desk.last_line == "last9")
			desk.highlight()
			desk.advance(player.stream.get_length() + .44, player)
			assert(desk.last_role == desk.ANALYST and desk.last_line.begins_with("late"))
		else:
			sim.result = 0
			sim.cause = "KNOCKOUT"
			sim.events.assign([["count", 1, 10]])
			desk.observe(sim, true)
			desk.advance(.55, player)
			assert(!desk.last_line.begins_with("ko"))
			desk.advance(.16, player, true)
			assert(desk.last_line.is_empty())
			desk.advance(.02, player)
			assert(desk.last_line.begins_with("ko"))
