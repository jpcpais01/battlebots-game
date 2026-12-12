extends RefCounted
# One booth per game. Read combat events once on the fixed clock, speak on
# the presentation clock. Highlights reuse footage, never count a hit twice.
const LEAD = 0
const ANALYST = 1
const ROBOT = 2
const HISTORY = 12
var voices = {}
var random = RandomNumberGenerator.new()
var recent = []
var used = {}
var turns = [0, 0, 0]
var last_role = -1
var pending = {}
var time = 0.
var free_at = 0.
var speaking_to = 0.
var next_read = 0.
var contacts = 0
var prior_down = [0., 0.]
var bouts = 0
var opener = ""
var finisher = ""
var hits = 0
var blocks = 0
var broken = 0
var streak = 0
var terminal = false
var outro = ""
var exit_deadline = 0.
var last_line = ""


func load_bank(path = "res://voice.bank"):
	random.randomize()
	if !FileAccess.file_exists(path):
		return
	var file = FileAccess.open(path, FileAccess.READ)
	if !file or file.get_buffer(4).get_string_from_ascii() != "VOX1":
		push_error("Unsupported commentary bank")
		return
	# MP3 remains compressed until its turn. All voices share one decoder.
	for i in file.get_32():
		var key = file.get_buffer(24).get_string_from_ascii()
		var size = file.get_32()
		if size < 64 or size > file.get_length() - file.get_position() or voices.has(key):
			push_error("Invalid commentary entry " + key)
			return
		var stream = AudioStreamMP3.load_from_buffer(file.get_buffer(size))
		if stream:
			voices[key] = stream


func reset():
	bouts += 1
	contacts = 0
	prior_down.fill(0.)
	hits = 0
	blocks = 0
	broken = 0
	streak = 0
	terminal = false
	exit_deadline = 0.
	outro = ""
	used.clear()
	turns.fill(0)
	last_role = -1
	last_line = ""
	time = 0.
	next_read = random.randf_range(2.2, 3.4)
	silence()


func silence():
	pending = {}
	free_at = time
	speaking_to = time
	outro = ""


# A single expiring slot keeps descriptions tied to the action. The best
# candidate can displace an unsaid line, never overlap or cut off speech.
func offer(keys, role, rank, lifetime = 1.24, delay = .14):
	if maxf(time + delay, free_at) > time + lifetime:
		return
	var priority = rank
	if role == last_role and rank < 10:
		priority -= 3
	if turns[role] == 0 and rank < 10:
		priority += 2
	if !pending.is_empty() and pending.until >= time and priority < pending.priority:
		return
	var start = random.randi_range(0, keys.size() - 1)
	for i in keys.size():
		var key = keys[(i + start) % keys.size()]
		if !voices.has(key) or used.has(key) or key in recent or key == opener or key == finisher:
			continue
		pending = {"key": key, "role": role, "priority": priority, "until": time + lifetime, "at": time + delay}
		return


func observe(sim, enabled):
	if terminal or voices.is_empty():
		return
	var a = sim.fighters[0]
	var b = sim.fighters[1]
	if sim.result != -1:
		terminal = true
		pending = {}
		if !enabled:
			return
		# The lead can come in right after the last word of the prior call.
		free_at = maxf(time, speaking_to + .12)
		if sim.cause == "DECISION":
			offer(["decision"], LEAD, 20, 3.7)
		else:
			offer(["ko0", "ko1", "ko2", "ko3"], LEAD, 20, 3.7)
		if sim.fighters[sim.result].hp == 155.:
			outro = "flawless"
		elif sim.seconds < 15.:
			outro = "short"
		elif turns[ROBOT] < 2:
			outro = "end"
		return
	# Some bouts open on the bell alone so a fast first hit can be called.
	if enabled and sim.clock <= .02 and bouts % 3 != 0:
		offer(["open0", "open1", "open2", "open3"], LEAD, 2, .5, .04)
	for event in sim.events:
		if event[0] == "hit":
			contact(sim, event, enabled)
	for i in 2:
		var down = sim.fighters[i].down
		if enabled and prior_down[i] >= .05 and down < .05:
			offer(["recovery"], ANALYST, 5, .67)
		prior_down[i] = down
	if !enabled or time < next_read or time < free_at - .46:
		return
	next_read = time + random.randf_range(1.7, 2.7)
	if maxf(a.down, b.down) > .05:
		return
	# Re-check gauges and positions just before a read. These windows are
	# deliberately shorter than calls about durable milestones.
	var low = minf(a.hp, b.hp)
	if low < 31.:
		offer(["critical"], ROBOT, 6, .6)
	elif maxf(a.hp, b.hp) < 77.5:
		offer(["both"], ROBOT, 6, .6)
	elif low < 77.5:
		offer(["half"], ROBOT, 5, .6)
	elif low < 130. and absf(a.hp - b.hp) < 5.:
		offer(["close"], ROBOT, 4, .45)
	if minf(a.energy, b.energy) < 21.:
		offer(["low_power"], ANALYST, 5, .42)
	if maxf(a.pos.length(), b.pos.length()) >= 3.:
		offer(["pressure"], ANALYST, 4, .46)
	if sim.seconds < 10.:
		if a.mass == b.mass:
			offer(["equal"], ROBOT, 3, 1.)
		elif absf(a.mass - b.mass) >= 16.:
			offer(["mass"], ANALYST, 3, 1.)
		if absf(a.stats[3] - b.stats[3]) >= 12:
			offer(["distance"], ANALYST, 3, 1.)
	if (a.broken[3] >= 0 and a.broken[5] < 0) or (b.broken[3] >= 0 and b.broken[5] < 0):
		offer(["arm_lost"], ANALYST, 4, .92)


func contact(sim, e, enabled):
	contacts += 1
	var tag = e[2]
	var zone = e[3]
	var move = e[9]
	var striker = sim.fighters[e[1]]
	var target = sim.fighters[1 - e[1]]
	var previous = broken
	broken = 0
	for bot in sim.fighters:
		for j in [0, 1, 3, 4, 5]:
			broken += int(bot.broken[j] >= 0)
	var separated = broken > previous
	if separated and enabled:
		if broken == 1:
			offer(["part"], ROBOT, 7, 1.45)
		elif broken == 2:
			offer(["parts"], ROBOT, 7, 1.45)
		var specific = ["", "", "", "arm", "fist", "leg"][zone]
		if specific:
			offer([specific], LEAD, 9, 1.44)
		offer(["broken0", "broken1"], LEAD, 7, 1.35)
	if tag == "BLOCK":
		blocks += 1
		streak += 1
		if enabled:
			offer(["guard0", "guard1"], ANALYST, 4)
			if streak >= 2:
				offer(["block_run"], ANALYST, 6)
			if blocks == 3:
				offer(["blocks"], ROBOT, 8, 1.7)
			if move == "Arc Flash":
				offer(["arc"], ANALYST, 7)
		return
	streak = 0
	if tag == "CLASH":
		if enabled:
			offer(["clash"], LEAD, 5, .83)
		return
	if move not in sim.GRABS:
		hits += 1
		if enabled and hits in [5, 10, 20]:
			var key = {5: "five", 10: "ten", 20: "twenty"}[hits]
			offer([key], ROBOT, 8, 1.2)
	if !enabled:
		return
	if move == "Clinch":
		offer(["grip"], ANALYST, 6, .72)
	elif move == "Throw":
		offer(["throw0", "throw1"], LEAD, 10, 1.08)
	elif e[5]:
		offer(["down0", "down1", "down2"], LEAD, 10, 1.46)
	elif e[7] >= 0:
		offer(["drive" + str(e[7])], LEAD, 8, 1.)
	elif tag == "COUNTER":
		offer(["counter0", "counter1"], LEAD, 5)
		offer(["counter2"], ANALYST, 5)
	elif move in sim.KICKS:
		offer(["low" if move == "Low kick" else "kick"], ANALYST, 5)
	elif zone == 0 and e[4] >= 10.:
		offer(["head0", "head1"], LEAD, 6)
		offer(["head2"], ANALYST, 5)
	if e[5] and target.knocks == 2:
		offer(["second"], ROBOT, 12, 1.6)
	if striker.chain == 2 and move in sim.PUNCHES:
		offer(["chain0", "chain1"], LEAD, 6)
	if move == "Arc Flash":
		offer(["arc"], ANALYST, 7)
	if move == "Quake Stomp":
		offer(["stomp"], ANALYST, 7)
	if target.parts[zone] > 0. and target.parts[zone] < target.durability[zone] * .33:
		offer(["split"], ANALYST, 5, .88)
	if hits == 1 and move not in sim.GRABS:
		offer(["first0", "first1", "first2"], LEAD, 4, .7)
		if sim.seconds < 2. and contacts == 1:
			offer(["fast"], ROBOT, 5, .98)


func highlight():
	if terminal:
		return
	if !pending.is_empty() and pending.priority < 8:
		pending = {}
	if random.randf() < .5:
		offer(["replay"], ROBOT, 3, 1., .32)
	else:
		offer(["slow"], ANALYST, 3, 1., .33)


func resume_live():
	if pending.get("key", "") in ["replay", "slow"]:
		pending = {}


func evacuate():
	# Pip and the carrier have 3.37 seconds before the results page. Leave
	# room for the end of the KO call and the last word of the stats read.
	exit_deadline = time + 3.19


func advance(dt, player):
	time += dt
	if terminal and exit_deadline and outro and pending.is_empty() and time >= free_at:
		if voices.has(outro) and time + .18 + voices[outro].get_length() < exit_deadline:
			offer([outro], ROBOT, 10, .45, .18)
		outro = ""
	if pending.is_empty():
		return
	if time > pending.until:
		pending = {}
		return
	if time < maxf(free_at, pending.at) or player.playing:
		return
	var key = pending.key
	if exit_deadline and time + voices[key].get_length() > exit_deadline:
		pending = {}
		return
	if key.begins_with("open"):
		opener = key
	if key.begins_with("ko"):
		finisher = key
	last_role = pending.role
	turns[last_role] += 1
	last_line = key
	used[key] = true
	recent.append(key)
	if recent.size() > HISTORY:
		recent.pop_front()
	pending = {}
	player.stream = voices[key]
	player.play()
	speaking_to = time + player.stream.get_length()
	free_at = speaking_to + random.randf_range(.62, 1.31)
