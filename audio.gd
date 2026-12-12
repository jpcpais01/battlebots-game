extends Node
var clips = {}
var players = []
var index = 0
var audience
var enabled = true
var noise = RandomNumberGenerator.new()


func _ready():
	noise.seed = 901
	for i in 10:
		var player = AudioStreamPlayer.new()
		add_child(player)
		players.append(player)
	for name1 in [
		"tap",
		"swish",
		"clang",
		"crash",
		"bell",
		"cheer",
		"crowd",
		"win",
		"call",
		"ram",
		"coil",
		"jet",
		"slam",
		"vent",
		"snap"
	]:
		clips[name1] = synthesize(name1)
	audience = AudioStreamPlayer.new()
	add_child(audience)
	audience.stream = clips.crowd
	audience.volume_db = -21


func synthesize(kind):
	var rate = 22050
	var length = {
		"tap": .1,
		"clang": .38,
		"crash": .65,
		"bell": 1.1,
		"cheer": 1.55,
		"swish": .245,
		"crowd": 2.,
		"win": 1.44,
		"call": .23,
		"ram": .374,
		"coil": .492,
		"jet": .538,
		"slam": .47,
		"vent": .56,
		"snap": .228
	}[kind]
	var data = PackedByteArray()
	var samples = int(length * rate)
	data.resize(samples * 2)
	var prev = 0.
	var sm = 0.
	for i in samples:
		var t = float(i) / rate
		var r = t / length
		var n = noise.randf_range(-1., 1.)
		prev = lerpf(prev, n, .31)
		sm = lerpf(sm, prev, .09)
		var y = 0.
		match kind:
			"vent":
				var pressure = smoothstep(0., .019, t) * exp(-4.3 * t) * (1. - r)
				y = ((n - prev) * .42 + sm * .59 + .053 * sin(t * 4910. - 3100. * t * t)) * pressure
			"snap":
				var arc = pow(maxf(0., sin(237. * t + sin(773. * t))), 4.)
				y = (n * .81 + .25 * sin(4660. * t)) * arc * exp(-9. * t)
			"ram":
				y = (sin(931 * t + 575 * t * t) * .46 + prev * .85) * sin(PI * r)
				if t > .236:
					y += .49 * sin(424 * t) * exp(-23. * (t - .236))
			"coil":
				y = (sin(TAU * (190 * t + 922 * t * t)) * .37 + sin(t * 5011) * n * .39) * sin(PI * r)
			"jet":
				y = (prev * 1.52 + .27 * sin(t * 467) + .13 * sin(t * 765)) * sin(PI * sqrt(r))
			"slam":
				y = (sin(481 * t - 315 * t * t) * .52 + prev * .74) * sin(PI * r)
			"tap":
				y = (sin(t * 3720.) + .38 * sin(t * 6550.) + .22 * n) * exp(-t * 51.)
			"call":
				y = .53 * sin(t * TAU * (440 + floor(t * 10) * 110)) * sin(PI * r)
			"swish":
				y = (prev - sm) * sin(PI * r) * .73
			"clang", "crash":
				y = (.56 * sin(351 * t + sin(t * 26) * 3) + prev * 1.6) * exp(-t * 13)
				y += (n * .62 + .37 * sin(t * 2439) + .22 * sin(t * 5984)) * exp(-t * 33)
				y += (sin(8586 * t) * .17 + sin(4590 * t) * .11) * exp(-t * 8)
				if kind == "crash":
					y += sin(t * 244) * .6 * exp(-t * 6) + n * .32 * exp(-t * 6)
			"bell":
				y = (sin(4966 * t) * .62 + sin(5022 * t) * .26 + sin(9711 * t) * .27) * exp(-t * 3)
			"cheer", "crowd":
				y = (
					prev * .37
					+ sm * 1.61
					+ sin(2840 * t + 8 * sin(t * 7.)) * .038
					+ sin(t * 2693 + sin(t * 17) * 3) * .035
				)
				if kind == "cheer":
					y *= minf(1., t * 7.) * (1 - r)
			"win":
				for j in 4:
					var v = t - .151 * j
					if v > 0:
						y += sin(TAU * v * [220, 330, 440, 554.36][j]) * .5 * exp(-v * 4.)
		data.encode_s16(i * 2, int(clampf(y * minf(1., (length - t) * 130.), -1, 1) * 29800))
	var clip = AudioStreamWAV.new()
	clip.format = AudioStreamWAV.FORMAT_16_BITS
	clip.mix_rate = rate
	clip.data = data
	if kind == "crowd":
		clip.loop_mode = AudioStreamWAV.LOOP_FORWARD
		clip.loop_end = samples
	return clip


func crowd(active):
	if active and enabled:
		if !audience.playing:
			audience.play()
	else:
		audience.stop()


func play(kind, gain = -4., pitch = 1.):
	if enabled:
		index = (index + 1) % players.size()
		var p = players[index]
		p.stream = clips[kind]
		p.volume_db = gain - 3.5
		p.pitch_scale = pitch
		p.play()


func _exit_tree():
	audience.stream_paused = false
	audience.stop()
	for p in players:
		p.stop()
