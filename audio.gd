extends Node
# All sample rendering and room reflections are baked by tools/make_audio.py.
# One bounded pool feeds three pan positions through a common safety limiter.
const VOICES = 16
const MIX = "Battle mix"
const SIDES = ["Ring left", "Ring right"]
const LOOPS = ["hangar", "crowd"]
var clips = {}
var players = []
var beds = []
var priorities = PackedInt32Array()
var serials = PackedInt64Array()
var serial = 0
var variants = {}
var noise = RandomNumberGenerator.new()
var location = ""
var startup = .35
var paused = false
var replay = false
var excitement = 0.
var cheer_wait = 0.
var enabled = true:
	set(value):
		enabled = value
		if !enabled:
			for player in players + beds:
				player.stop()


func read_bank():
	var file = FileAccess.open("res://sound.bank", FileAccess.READ)
	if !file or file.get_buffer(4).get_string_from_ascii() != "BOT1":
		push_error("Missing or incompatible sound bank")
		return
	var rate = file.get_32()
	var count = file.get_32()
	for i in count:
		var key = file.get_buffer(16).get_string_from_ascii()
		var channels = file.get_32()
		var looped = file.get_32()
		var bytes = file.get_32()
		var clip = AudioStreamWAV.new()
		clip.format = AudioStreamWAV.FORMAT_16_BITS
		clip.mix_rate = rate
		clip.stereo = channels == 2
		clip.data = file.get_buffer(bytes)
		if looped:
			clip.loop_mode = AudioStreamWAV.LOOP_FORWARD
			clip.loop_end = int(bytes / (2 * channels))
		clips[key] = clip


func add_bus(label, target, effect):
	var slot = AudioServer.bus_count
	AudioServer.add_bus()
	AudioServer.set_bus_name(slot, label)
	AudioServer.set_bus_send(slot, target)
	AudioServer.add_bus_effect(slot, effect)


func _ready():
	noise.randomize()
	read_bank()
	var limit = AudioEffectHardLimiter.new()
	limit.ceiling_db = -1.5
	limit.release = .084
	add_bus(MIX, "Master", limit)
	for i in 2:
		var pan = AudioEffectPanner.new()
		pan.pan = -.47 if i == 0 else .47
		add_bus(SIDES[i], MIX, pan)
	priorities.resize(VOICES)
	serials.resize(VOICES)
	for i in VOICES + LOOPS.size():
		var player = AudioStreamPlayer.new()
		player.bus = MIX
		add_child(player)
		if i < VOICES:
			players.append(player)
		else:
			player.stream = clips.get(LOOPS[i - VOICES])
			player.volume_db = -60.
			beds.append(player)


func scene(page):
	location = "crowd" if page == "fight" else "" if page in ["voice", "result"] else "hangar"
	excitement = 0.
	cheer_wait = 0.
	replay = false
	paused = false
	if page in ["fight", "voice", "result"] or beds[1].playing:
		stop_effects()
	if page == "voice":
		# Do not leave a loop running under microphone calibration.
		for bed in beds:
			bed.stop()


func stop_effects():
	for player in players:
		player.stop()


func pause_match(value):
	paused = value
	if paused:
		stop_effects()


func _process(dt):
	if !enabled:
		return
	startup = maxf(0., startup - minf(dt, .1))
	cheer_wait = maxf(0., cheer_wait - dt)
	excitement = move_toward(excitement, 0., dt * .48)
	for i in beds.size():
		var bed = beds[i]
		var active = location == LOOPS[i] and !paused and (i == 1 or startup <= 0.)
		if active and !bed.playing and bed.stream:
			bed.play()
		if bed.playing:
			var gain = -31. if i == 0 else (-26. if replay else -19. + excitement * 6.)
			bed.volume_db = move_toward(
				bed.volume_db, gain if active else -60., dt * (74. if active else 154.)
			)
			if !active and bed.volume_db <= -60.:
				bed.stop()


func variant(group, count = 4):
	# Vary the performance itself, and never play the same take twice in a row.
	var last = variants.get(group, -1)
	var next = noise.randi_range(0, count - 1 if last < 0 else count - 2)
	if last >= 0 and next >= last:
		next += 1
	variants[group] = next
	return group + str(next)


func play(kind, gain = -10., pitch = 1., pan = 0., priority = 1):
	if !enabled:
		return
	if !clips.has(kind):
		push_error("Missing sound: " + kind)
		return
	var slot = 0
	for i in players.size():
		if !players[i].playing:
			slot = i
			break
		if (
			priorities[i] < priorities[slot]
			or (priorities[i] == priorities[slot] and serials[i] < serials[slot])
		):
			slot = i
	if players[slot].playing and priorities[slot] > priority:
		return
	var p = players[slot]
	serial += 1
	serials[slot] = serial
	priorities[slot] = priority
	p.stream = clips[kind]
	p.bus = MIX if absf(pan) < .18 else SIDES[int(pan > 0)]
	p.volume_db = gain
	p.pitch_scale = clampf(pitch, .45, 1.52)
	p.play()


func reaction(strength):
	if !enabled:
		return
	excitement = maxf(excitement, strength)
	if cheer_wait <= 0. and strength >= .66:
		play(variant("cheer", 3), -10. + strength * 5., noise.randf_range(.92, 1.056), 0., 1)
		cheer_wait = 2.35


func preview(maker):
	play("drive" + str(maker), -14., .94)


func interface(action):
	match action:
		"back", "home":
			play("back", -16.)
		"slot", "venue", "preview", "sets", "garage", "shop", "world", "findpart":
			play("select", -17., noise.randf_range(.92, 1.04))
		"paint":
			play("spray", -16.)
		"fight", "cup", "again", "equip", "fitset", "buy", "setpreview", "coach", "train", "sound", "skip":
			pass
		_:
			play("tap", -17., noise.randf_range(.96, 1.04))


func _exit_tree():
	stop_effects()
	for bed in beds:
		bed.stop()
	for label in [SIDES[1], SIDES[0], MIX]:
		var slot = AudioServer.get_bus_index(label)
		if slot > 0:
			AudioServer.remove_bus(slot)
