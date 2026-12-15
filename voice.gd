extends Node
# Speaker-dependent keyword matching. Store normalized spectral features only.
signal recognized(index)
signal learned
const RATE = 8000
const WINDOW = 160
const CENTERS = [150, 240, 330, 450, 570, 730, 930, 1160, 1460, 1840, 2120, 2650, 3070, 3500]
const FILE = "user://calls.cfg"
const PROMPTS = ["Attack", "Defend", "Go for the head"]
var templates = [[], [], []]
var enabled = false
var input
var capture
var listening = false
var pending = false
var training = -1
var waiting = 0.
var cool = 0.
var buf = PackedFloat32Array()
var frames = []
var silence = 0
var ambient = .003
var source_rate = 44100.
var phase = 0.
var sum = 0.
var count = 0
var initialize_time = .0
var weights = []
var window = []
var hint = ""
var bus = -1


func _ready():
	for hz in CENTERS:
		weights.append(2. * cos(TAU * hz / RATE))
	for i in WINDOW:
		window.append(.5 - .5 * cos(TAU * i / (WINDOW - 1)))
	var cfg = ConfigFile.new()
	if cfg.load(FILE) == OK:
		var stored = cfg.get_value("mic", "features", templates)
		if stored is Array and stored.size() == PROMPTS.size():
			for i in PROMPTS.size():
				if valid_call(stored[i]):
					templates[i] = stored[i]
		var active = cfg.get_value("mic", "enabled", false)
		enabled = active is bool and active and complete()
	set_process(false)


static func valid_call(sample):
	if !(sample is Array) or sample.size() < 8 or sample.size() >= 90:
		return false
	for frame in sample:
		if !(frame is PackedFloat32Array) or frame.size() != CENTERS.size():
			return false
		for band in frame:
			if !is_finite(band) or absf(band) > 1.001:
				return false
	return true


func save():
	var cfg = ConfigFile.new()
	cfg.set_value("mic", "features", templates)
	cfg.set_value("mic", "enabled", enabled)
	if cfg.save(FILE) != OK:
		hint = "Unable to save voice settings. Check storage."


func complete():
	for sample in templates:
		if sample.is_empty():
			return false
	return true


func allowed():
	return !OS.has_feature("android") or "android.permission.RECORD_AUDIO" in OS.get_granted_permissions()


func begin(index):
	stop()
	training = index
	set_process(true)
	if !allowed():
		if index < 0:
			stop()
			return
		pending = true
		waiting = 0.
		hint = "Allow the microphone to train a call."
		OS.request_permission("RECORD_AUDIO")
	else:
		start_input()


func start_input():
	pending = false
	if !capture:
		bus = AudioServer.bus_count
		AudioServer.add_bus()
		AudioServer.set_bus_name(bus, "Voice input")
		AudioServer.set_bus_mute(bus, true)
		capture = AudioEffectCapture.new()
		capture.buffer_length = .32
		AudioServer.add_bus_effect(bus, capture)
		input = AudioStreamPlayer.new()
		input.bus = AudioServer.get_bus_name(bus)
		input.stream = AudioStreamMicrophone.new()
		add_child(input)
	source_rate = AudioServer.get_mix_rate()
	capture.clear_buffer()
	input.play()
	listening = true
	initialize_time = .42
	waiting = 0.
	hint = "Listening to room noise…"
	ambient = .003


func stop():
	if input:
		input.stop()
		capture.clear_buffer()
	listening = false
	pending = false
	training = -1
	phase = 0.
	count = 0
	sum = 0.
	buf.clear()
	frames.clear()
	silence = 0
	cool = 0.
	set_process(false)


func remove():
	stop()
	templates = [[], [], []]
	enabled = false
	hint = "Voice samples cleared"
	save()


func _exit_tree():
	stop()
	if input:
		var slot = AudioServer.get_bus_index(input.bus)
		if slot > 0 and AudioServer.get_bus_effect_count(slot) and AudioServer.get_bus_effect(slot, 0) == capture:
			AudioServer.remove_bus(slot)


func _process(dt):
	waiting += dt
	if pending:
		if allowed():
			start_input()
		elif waiting > 12:
			hint = "Microphone unavailable. Tap a call to retry."
			stop()
		return
	if training >= 0 and waiting > 7.:
		hint = "No clear call heard. Tap a call to retry."
		stop()
		return
	if capture.get_frames_available() == 0:
		return
	var samples = capture.get_buffer(mini(capture.get_frames_available(), int(source_rate * .16)))
	for pair in samples:
		sum += pair.x
		count += 1
		phase += RATE
		if phase >= source_rate:
			phase -= source_rate
			buf.append(sum / count)
			count = 0
			sum = 0.
			if buf.size() == WINDOW:
				analyze(buf)
				buf.clear()
				if !listening:
					break


func analyze(pcm):
	var energy = 0.
	for x in pcm:
		energy += x * x
	energy = sqrt(energy / WINDOW)
	if initialize_time > 0.:
		initialize_time -= .02
		ambient = lerpf(ambient, minf(energy, .05), .22)
		if initialize_time <= 0 and training >= 0:
			hint = "Say “" + PROMPTS[training] + "” now"
		return
	if cool > 0.:
		cool -= .02
		return
	var loud = energy > maxf(.009, ambient * 2.85)
	if !loud and frames.is_empty():
		ambient = lerpf(ambient, energy, .044)
		return
	frames.append(features(pcm))
	silence = 0 if loud else silence + 1
	if silence >= 11 or frames.size() >= 90:
		frames.resize(frames.size() - silence)
		if frames.size() >= 8 and frames.size() < 90:
			match_call(frames.duplicate())
		frames.clear()
		cool = .34
		silence = 0


func features(pcm):
	var f = PackedFloat32Array()
	var mean = 0.
	var norm = 0.
	var tapered = PackedFloat32Array()
	tapered.resize(WINDOW)
	for j in WINDOW:
		tapered[j] = pcm[j] * window[j]
	for c in weights:
		var a = 0.
		var b = 0.
		for x in tapered:
			var u = x + c * a - b
			b = a
			a = u
		var value = log(.00001 + maxf(0, a * a + b * b - c * a * b))
		f.append(value)
		mean += value
	mean /= f.size()
	for i in f.size():
		f[i] -= mean
		norm += f[i] * f[i]
	norm = sqrt(maxf(norm, .00001))
	for i in f.size():
		f[i] /= norm
	return f


# Banded dynamic time warping accommodates changes in speaking tempo.
func distance(a, b):
	var n = a.size()
	var m = b.size()
	if m > n * 2 or n > m * 2 or !m:
		return INF
	var prev = PackedFloat32Array()
	prev.resize(m + 1)
	prev.fill(100.)
	prev[0] = 0.
	for i in range(1, n + 1):
		var row = PackedFloat32Array()
		row.resize(m + 1)
		row.fill(100.)
		var center = roundi(i * float(m) / n)
		for j in range(maxi(1, center - 8), mini(m, center + 8) + 1):
			var cost = 1.
			var x = a[i - 1]
			var y = b[j - 1]
			for k in x.size():
				cost -= x[k] * y[k]
			row[j] = cost + minf(prev[j - 1], minf(row[j - 1], prev[j]) + .046)
		prev = row
	return prev[m] / maxi(n, m)


func match_call(sample):
	if training >= 0:
		templates[training] = sample
		hint = "Saved “" + PROMPTS[training] + "”"
		stop()
		enabled = complete()
		if enabled:
			hint = "Ready. Speak during a bout to coach your bot."
		save()
		learned.emit()
	else:
		var best = INF
		var second = INF
		var idx = -1
		for j in 3:
			var score = distance(sample, templates[j])
			if score < best:
				second = best
				best = score
				idx = j
			else:
				second = minf(second, score)
		if best < .57 and second - best > .043:
			recognized.emit(idx)
			cool = 1.2
