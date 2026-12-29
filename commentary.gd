extends RefCounted
# One booth per game. Read combat events once on the fixed clock, speak on
# the presentation clock. Highlights reuse footage, never count a hit twice.
const LEAD = 0
const ANALYST = 1
const ROBOT = 2
const HISTORY = 38
const LATE_RISE = 16
const EXCLAMATIONS = ["pop0", "pop1", "pop2", "pop3", "pop4", "pop5", "pop6", "pop7",
	"oh0", "oh1", "oh2", "oh3", "oh4", "oh5"]
const SHOCK = ["shock0", "shock1", "shock2", "shock3"]
const REPLAYS = ["slow", "slow1", "slow2", "slow3"]
const REWINDS = ["replay", "replay1"]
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
var prior_down = [0., 0., 0., 0.]
var bouts = 0
var opener = ""
var finisher = ""
var hits = 0
var blocks = 0
var broken = 0
var streak = 0
var last_blocker = -1
var behind = [false, false]
var next_stat = 0.
var next_exchange = 0.
var next_drive = 0.
var count_live = false
# Replies refer to the specific contact the audience just heard.
const READS = {
	"drive0": ["range0"], "drive1": ["arc"], "drive3": ["range0"],
	"drive6": ["stomp"], "drive8": ["burn"], "drive10": ["lift"],
	"drive12": ["axe"], "swing0": ["turn0", "turn1"],
	"swing1": ["turn1", "turn0"], "swing2": ["turn0", "turn1"],
	"throw0": ["throw3"], "throw1": ["throw3"], "throw2": ["throw3"]
}
var next_swing = 0.
var last_reaction = -10.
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
	last_blocker = -1
	behind.fill(false)
	next_stat = 0.
	next_exchange = 0.
	next_drive = 0.
	count_live = false
	next_swing = 0.
	last_reaction = -10.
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
func offer(keys, role, rank, lifetime = 1.24, delay = .14, count_call = false):
	# Urgent calls may use the breathing room after a read, never the read itself.
	if role == ROBOT and time < next_stat and !terminal:
		return
	var ready = free_at
	if rank >= 10 or count_call:
		ready = minf(ready, speaking_to + .1)
	elif rank == 9:
		ready = minf(ready, speaking_to + .84)
	if maxf(time + delay, ready) > time + lifetime:
		return
	var priority = rank
	if role == last_role and rank < 9:
		priority -= 1 if role == LEAD else 3
	if turns[role] == 0 and rank < 9:
		priority = mini(8, priority + 2)
	if role == ANALYST and last_role == LEAD and rank < 8:
		priority = mini(8, priority + 3)
	if !pending.is_empty() and pending.until >= time and priority < pending.priority:
		return
	var start = random.randi_range(0, keys.size() - 1)
	for i in keys.size():
		var key = keys[(i + start) % keys.size()]
		if !voices.has(key) or used.has(key) or key in recent or key == opener or (key == finisher and keys.size() > 1):
			continue
		pending = {
			"key": key, "role": role, "priority": priority, "count_call": count_call,
			"until": time + lifetime, "at": maxf(time + delay, ready)
		}
		return


func watch_count(beat):
	# A rise event fires when the fighter is upright. A recovery roll
	# alone isn't enough to call it, especially on the last beat.
	if beat >= 8:
		offer(["last" + str(beat)], LEAD, LATE_RISE + 1, 1.2, .06, true)
		offer(["rise0", "rise1", "rise2"], LEAD, LATE_RISE, 1.2, .06, true)
		offer(["late0", "late1", "late2"], ANALYST, 15, 1.2, .08, true)
	elif beat > 1 or random.randf() < .4:
		offer(["rise0", "rise1", "rise2"], LEAD, 10, .9, .09, true)
		offer(["recovery", "recover1", "recover2"], ANALYST, 9, .9, .14, true)


func observe(sim, enabled):
	if terminal or voices.is_empty():
		return
	var a = sim.fighters[0]
	var b = sim.fighters[1]
	count_live = sim.count != null
	if sim.result != -1:
		terminal = true
		pending = {}
		if !enabled:
			return
		# The lead can come in right after the last word of the prior call.
		free_at = maxf(time, speaking_to + .12)
		if sim.finished_by >= 0:
			offer(["finish0"], LEAD, 21, 3.7, .14)
		if sim.cause == "DECISION":
			offer(["decision"], LEAD, 20, 3.7)
		else:
			offer(["ko0", "ko1", "ko2", "ko3", "ko4", "ko5", "ko6", "ko7"], LEAD, 20, 3.7, .68 if sim.count else .14)
		if !sim.team and sim.fighters[sim.result].hp == 155.:
			outro = "flawless"
		elif sim.seconds < 15.:
			outro = "short"
		elif turns[ROBOT] < 2:
			outro = ["end", "end1", "end2"][random.randi_range(0, 2)]
		return
	# Some bouts open on the bell alone so a fast first hit can be called.
	if enabled and sim.clock <= .02 and bouts % 3 != 0:
		offer(["open0", "open1", "open2", "open3", "open4"], LEAD, 2, .5, .04)
	for event in sim.events:
		if event[0] == "hit":
			contact(sim, event, enabled)
		elif event[0] == "up":
			prior_down[event[1]] = 0.
			if enabled:
				watch_count(event[2])
		elif event[0] == "count":
			# Pip owns the count. Don't queue a new voice over the next number.
			pending = {}
	if sim.count or sim.team:
		# A two-corner comparison of individual health, weight or energy
		# would be misleading in doubles. Keep live contact and rise calls.
		return
	for i in 2:
		var down = sim.fighters[i].down
		if enabled and prior_down[i] >= .05 and down < .05:
			offer(["rise0", "rise1", "rise2"], LEAD, 6, .62)
			offer(["recovery", "recover1", "recover2"], ANALYST, 6, .67)
		prior_down[i] = down
		var gap = sim.fighters[i].hp - sim.fighters[1 - i].hp
		if gap <= -14.:
			behind[i] = true
		elif gap > 0. and behind[i]:
			behind[i] = false
			if enabled and time >= next_swing:
				offer(["swing0", "swing1", "swing2"], LEAD, 9, 1.16)
	if !enabled or time < next_read or time < free_at - .46:
		return
	next_read = time + random.randf_range(3.2, 5.4)
	if maxf(a.down, b.down) > .05:
		return
	# Re-check gauges and positions just before a read. These windows are
	# deliberately shorter than calls about durable milestones.
	var low = minf(a.hp, b.hp)
	if sim.seconds > 76. and absf(a.hp - b.hp) < 7.:
		offer(["close0", "close1"], LEAD, 7, .6)
	if low < 31.:
		if !used.has("critical") and !used.has("critical1"):
			offer(["critical", "critical1"], ROBOT, 6, .6)
		offer(["danger0", "danger1", "danger2"], LEAD, 5, .6)
	elif maxf(a.hp, b.hp) < 77.5:
		offer(["both"], ROBOT, 6, .6)
	elif low < 77.5 and !used.has("half") and !used.has("half1"):
		offer(["half", "half1"], ROBOT, 5, .6)
	elif low < 130. and absf(a.hp - b.hp) < 5.:
		offer(["close"], ROBOT, 4, .45)
	if minf(a.energy, b.energy) < 21.:
		offer(["low_power"], ANALYST, 5, .42)
	if maxf(a.pos.length(), b.pos.length()) >= sim.fence_radius - sim.Spec.APRON - .75:
		offer(["pressure", "pressure1"], ANALYST, 4, .46)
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
	var victim = e[15] if e.size() > 15 else 1 - e[1]
	var target = sim.fighters[victim]
	var previous = broken
	broken = 0
	for bot in sim.fighters:
		for j in [0, 1, 3, 4, 5]:
			broken += int(bot.broken[j] >= 0)
	var separated = broken > previous
	if separated and enabled:
		if broken == 1:
			offer(["part", "part1"], ROBOT, 7, 1.45)
		elif broken == 2:
			offer(["parts"], ROBOT, 7, 1.45)
		var specific = ["", "", "", "arm", "fist", "leg"][zone]
		if specific and random.randf() < .62:
			offer([specific, specific + "1"], LEAD, 12, 1.44, .09)
		offer(["broken0", "broken1", "broken2", "broken3"], LEAD, 11, 1.35, .09)
		if zone == 5:
			offer(["leg2"], ANALYST, 7, 1.6)
	if tag in ["BLOCK", "CHECK"]:
		blocks += 1
		var defender = victim
		streak = streak + 1 if last_blocker == defender else 1
		last_blocker = defender
		if enabled:
			if streak >= 2:
				offer(["block_run", "block2"], ANALYST, 6, .83)
			elif random.randf() < .43:
				offer(["guard0", "guard1", "guard2", "guard3"], ANALYST, 4, .71)
			if blocks == 3:
				offer(["blocks", "blocks1"], ROBOT, 8, 1.5)
			if move == "Arc Flash":
				offer(["arc"], ANALYST, 7)
			elif move == "Crosscut":
				offer(["pry"], ANALYST, 7)
		return
	var breakthrough = streak >= 2 and last_blocker == victim
	streak = 0
	if tag == "CLASH":
		if enabled:
			offer(["clash", "clash1"], LEAD, 6, .63, .08)
		return
	if move not in sim.GRABS:
		hits += 1
		if enabled and hits in [5, 10, 20]:
			var keys = {5: ["five", "five1"], 10: ["ten", "ten1"], 20: ["twenty"]}[hits]
			offer(keys, ROBOT, 8, 1.2)
	if !enabled:
		return
	if move == "Clinch":
		offer(["grip", "grip1"], ANALYST, 6, .72)
	elif move == "Throw":
		offer(["throw0", "throw1", "throw2"], LEAD, 10, 1.08, .08)
		offer(["throw3"], ANALYST, 7, 1.35)
	elif e[5]:
		offer(["down0", "down1", "down2", "down3", "down4", "down5"], LEAD, 10, 1.23, .07)
	elif e[7] >= 0:
		if time >= next_drive and e[4] >= 4.:
			offer(["drive" + str(e[7])], LEAD, 9, .88, .08)
		if move == "Reap Kick" and zone == 5:
			offer(["reap"], ANALYST, 7, .88)
	elif tag == "COUNTER":
		offer(["counter0", "counter1", "counter3", "counter4"], LEAD, 7, .74, .08)
		offer(["counter2", "counter5"], ANALYST, 5, .93)
	elif move == "Low kick":
		offer(["low", "low1"], ANALYST, 5, .94)
	elif move == "High kick":
		offer(["kick0", "kick1"], LEAD, 6, .75, .08)
		offer(["kick"], ANALYST, 5)
	elif zone == 0 and e[4] >= 9.:
		offer(["head0", "head1", "head3", "head4"], LEAD, 7, .72, .08)
		offer(["head2"], ANALYST, 5, .84)
	elif zone in [1, 2] and e[4] >= 8.:
		offer(["body0", "body1", "body2"], LEAD, 6, .7, .08)
		offer(["body3", "body4"] if zone == 1 else ["body3"], ANALYST, 5, .93)
	if e[5]:
		if target.knocks == 2:
			offer(["second"], ROBOT, 11, 1.38)
		offer(["ground0"], ANALYST, 6, .86)
	if striker.chain >= 2 and move in sim.PUNCHES:
		offer(["chain0", "chain1", "chain2", "chain3", "chain4"], LEAD, 7, .78, .09)
	if move == "Arc Flash":
		offer(["arc"], ANALYST, 7)
	if move == "Quake Stomp":
		offer(["stomp"], ANALYST, 7)
	if move == "Rocket Knee":
		offer(["kick2", "kick3"], LEAD, 8, .83)
	var remaining = e[14] if e.size() > 14 else target.parts[zone]
	if remaining > 0. and remaining < target.durability[zone] * .33:
		offer(["split", "split1"], ANALYST, 5, .88)
	if hits == 1 and move not in sim.GRABS:
		offer(["first0", "first1", "first2"], LEAD, 5, .56)
		if sim.seconds < 2. and contacts == 1:
			offer(["fast", "fast1"], ROBOT, 5, .98)
	# Short spontaneous calls expire almost immediately. Never shout about
	# a routine jab, a blocked hit, or an impact from several beats ago.
	if !e[5] and !separated and e[7] < 0 and move not in sim.GRABS and time - last_reaction > 8.:
		if (breakthrough and e[4] >= 10.) or (e[4] >= 16. and random.randf() < .48):
			offer(SHOCK, LEAD, 9, .42, .055)
		elif e[4] >= 12. and random.randf() < .34:
			offer(EXCLAMATIONS, LEAD, 9, .35, .055)


func highlight():
	if terminal or count_live or pending.get("count_call", false):
		return
	if !pending.is_empty() and pending.priority < 8:
		pending = {}
	if random.randf() < .24:
		offer(REWINDS, ROBOT, 3, 1., .32)
	else:
		offer(REPLAYS, ANALYST, 3, 1., .33)


func resume_live():
	var key = pending.get("key", "")
	if key in REPLAYS or key in REWINDS:
		pending = {}


func evacuate():
	# Pip and the carrier have 3.37 seconds before the results page. Leave
	# room for the end of the KO call and the last word of the stats read.
	exit_deadline = time + 3.19


func advance(dt, player, referee_speaking = false):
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
	if time < pending.at or player.playing or referee_speaking:
		return
	var key = pending.key
	if exit_deadline and time + voices[key].get_length() > exit_deadline:
		pending = {}
		return
	if key.begins_with("open"):
		opener = key
	if key.begins_with("drive"):
		next_drive = time + 7.5
	if key.begins_with("swing"):
		next_swing = time + 10.
	if key.begins_with("ko"):
		finisher = key
	last_role = pending.role
	turns[last_role] += 1
	if last_role == ROBOT:
		next_stat = time + 18.
	last_line = key
	used[key] = true
	recent.append(key)
	if recent.size() > HISTORY:
		recent.pop_front()
	var count_call = pending.get("count_call", false)
	var comeback = count_call and pending.priority >= LATE_RISE
	pending = {}
	player.stream = voices[key]
	player.play()
	speaking_to = time + player.stream.get_length()
	free_at = speaking_to + random.randf_range(2.15, 3.65)
	if terminal:
		free_at = speaking_to + .55
		return
	if comeback:
		reply(["late0", "late1", "late2"], true)
		return
	var reaction = key in EXCLAMATIONS or key in SHOCK
	if reaction:
		last_reaction = time
	if count_live or count_call or time < next_exchange:
		return
	if reaction and random.randf() < .31:
		reply(["react0", "react1", "react2", "react3"])
	elif READS.has(key) and random.randf() < .48:
		reply(READS[key])


func reply(keys, comeback = false):
	# Allow a natural handoff without shortening the regular cooldown
	# when no fresh answer is available. Big events can replace the reply.
	var wait = speaking_to - time + random.randf_range(.21, .43)
	var resume = free_at
	free_at = time + wait
	offer(keys, ANALYST, 7, wait + .24, wait, comeback)
	free_at = resume
	if !pending.is_empty():
		next_exchange = time + 12.
