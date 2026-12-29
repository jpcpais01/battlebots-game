extends RefCounted

# Short-lived reads of one opponent. Each fighter gets a separate stream
# of decisions. Observe both corners before either one acts this tick.
# Nothing here advances while a replay is being shown.
const DELAY := [.13, .086, .163, .109, 0., .12, .096]
const MOBILE := ["Step", "Circle", "Angle", "Retreat", "Feint"]
const EVASIVE := ["Slip", "Roll", "Pull"]
const Exchange = preload("res://exchange.gd")
var intent: Exchange
var rng := RandomNumberGenerator.new()
var opponent := -1
var observed := -1
var delay := 0.
var warning := false
var react := false
var flinch := false
var abort := false
var shell_time := 0.
var shell_arm := -1
var fold := 0.
var evade := 0.
var fake := 0.
var label := ""
var incoming := 0.
var high := false
var heavy := false
var outside := 1
var parry := 0
var protect := 0.
var response := .35
# Evidence decays. A string of high attacks can sell a level change.
var head_habit := .45
var shell_habit := .2
var rush := 0.
var drift := 0.
var fooled := 0.
var confidence := 0.
var quiet := 0.
var pause := 0.
var challenge := 0.
var appetite := 0.
var measure := 0.
var shift := 0.
var range_goal := 0.
var initiative := 0.
var set_time := 0.
var lead_time := 0.
var settling := false
var exchange := 0
var lanes := [Vector2.ONE, Vector2.ONE, Vector2.ONE]
var opening := Vector3.ONE
var right := Vector3.RIGHT


func _init(seed_value: int):
	intent = Exchange.new(seed_value)
	rng.seed = seed_value
	reassess()


func reassess():
	# Don't change the desired distance every time a foot lands.
	# Stay with an idea long enough to act on it, or until checked.
	measure = rng.randf_range(.66, 1.65)
	appetite = rng.randf_range(-.42, .42)
	shift = rng.randf_range(-.11, .33)
	lead_time = rng.randf_range(.033, .322)


func observe(sim, i: int, dt: float):
	var a = sim.fighters[i]
	var current: int = sim.targets[i]
	var b = sim.fighters[current]
	if current != opponent:
		intent.reset()
		opponent = current
		head_habit = .45
		shell_habit = .2
		rush = 0.
		drift = 0.
		observed = -1
		fake = 0.
		fooled = 0.
		shell_time = 0.
	react = false
	flinch = false
	abort = false
	shell_time = maxf(0., shell_time - dt)
	warning = false
	label = ""
	if sim.result != -1 or sim.finishing or sim.count or a.down > 0. or b.down > 0. or a.held or a.grabbed:
		if intent.ready:
			intent.reset()
		quiet = 0.
		pause = 0.
		exchange = 0
		shell_time = 0.
		return
	var delta: Vector3 = b.pos - a.pos
	var d := delta.length()
	var dir := delta / maxf(.01, d)
	drift = lerpf(drift, b.vel.dot(dir.cross(Vector3.UP)), 1. - exp(-dt * 3.8))
	rush = lerpf(rush, -b.vel.dot(dir), 1. - exp(-dt * 6.))
	shell_habit = lerpf(shell_habit, b.guard, 1. - exp(-dt * 1.63))
	confidence = move_toward(confidence, 0., dt * .162)
	fooled = move_toward(fooled, 0., dt * .08)
	pause = maxf(0., pause - dt)
	quiet += dt
	measure -= dt
	if measure <= 0.:
		reassess()
	var freshness: float = clampf((a.energy - b.energy) / 85., -.46, .52)
	challenge = appetite + confidence + .5 * freshness + .23 * (b.strain - a.strain)
	challenge += .42 * smoothstep(1.01, 2.26, quiet)
	# Who is taking ground? Both fighters can decide to lead, but a
	# retreat under pressure generally favours drawing a counter. Carry
	# this judgement through footfalls instead of changing it per frame.
	var pressing: float = (a.vel + b.vel).dot(dir) - .46 * (a.load_error - b.load_error)
	var balance: float = a.balance - b.balance
	var chase := clampf(.64 * pressing + .6 * balance, -1., 1.)
	initiative = lerpf(initiative, chase, 1. - exp(-dt * 4.7))
	challenge += .53 * initiative
	range_goal = clampf(shift - .33 * challenge, -.246, .517)
	if d < 2.409 * a.height:
		set_time += dt
		settling = true
	elif d > 2.604 * a.height and settling:
		# Don't lose the pressure read on the edge of reach. Reset
		# only when the corners have really broken contact.
		settling = false
		set_time = 0.
		lead_time = rng.randf_range(.043, .347)
	if sim.targets[current] == i and d <= 3.27:
		read_cue(sim, a, b, dir, d)
	intent.observe(sim, a, b, d, dir, dt)


func read_cue(sim, a, b, dir: Vector3, d: float):
	# Delay starts at a visible preparation, not at a hidden choice in
	# the other fighter's decision function. Shock and fatigue can delay
	# recognition. A feint is allowed to draw a response on this channel.
	var fatigue := 1. - smoothstep(10., 49., a.energy)
	if b.state == "Feint":
		if b.feint_at != fake:
			fake = b.feint_at
			delay = DELAY[a.kit[0]] + rng.randf_range(.021, .055) + .043 * fatigue
		if a.seen_feint != fake and b.clock >= delay:
			a.seen_feint = fake
			if d < 2.29 and a.state in MOBILE and rng.randf() < .39 + .27 * head_habit - .28 * fooled:
				flinch = true
				var duck: float = b.pose.hip.origin.y - a.pose.hip.origin.y
				protect = rng.randf_range(.51, .93) if rng.randf() < .22 - 1.93 * duck else 0.
				parry = 0 if protect > 0. or rng.randf() < .53 else -1
				if parry == -1 and a.broken[3] == 0:
					parry = 1
				fooled = minf(1., fooled + .63)
		return
	if !sim.MOVES.has(b.state) or b.connected or b.clock > b.entry + b.exit:
		return
	if observed != b.strikes:
		observed = b.strikes
		var error: float = .058 * fatigue + .114 * a.shock + .037 * a.strain
		delay = clampf(DELAY[a.kit[0]] + error + rng.randf_range(-.01, .042), .078, .304)
	if b.clock < delay:
		return
	var reach: float = sim.MOVES[b.state][4] * b.height + .56
	if d - clampf((a.vel - b.vel).dot(dir) * .17, -.22, .39) > reach:
		return
	warning = true
	label = b.state
	incoming = maxf(0., b.entry + .66 * b.exit - b.clock)
	if a.seen == observed:
		return
	a.seen = observed
	# Infer the lane. In particular a jab or cross can always go to
	# the body. Never inspect the attacker's selected target or aim.
	var upper := label in ["Overhand", "Hook", "Uppercut", "High kick", "Head ram", "Elbow", "Pile Driver", "Cyclone Kick"]
	var low := label in ["Body hook", "Body kick", "Push kick", "Low kick", "Quake Stomp", "Reap Kick", "Rocket Knee"]
	var chance := .13 + .78 * head_habit
	if upper or low:
		chance = lerpf(chance, float(upper), .77 - .29 * fatigue)
	high = rng.randf() < chance
	heavy = sim.MOVES[label][5] >= .14
	var sweep: bool = sim.MOVES[label][6] > .3
	outside = b.side if sweep else -b.side
	if rng.randf() < .16 + .14 * fatigue:
		outside *= -1
	if a.state in sim.MOVES:
		read_return(sim, a, fatigue)
		return
	if a.state not in MOBILE or b.clock >= b.entry + .32 * b.exit:
		return
	var notice := .849 - .21 * maxf(0., challenge) - .16 * fatigue
	react = rng.randf() < notice


# Both robots can be throwing at the same time. A visible return can
# check a preparation, but it can't reverse a glove already in flight.
# A committed fighter has to cover with the OTHER arm and move its head.
func read_return(sim, a, fatigue: float):
	if a.stun > 0. or a.state in sim.GRABS or label in sim.GRABS or incoming < .036:
		return
	var punch: bool = a.state in sim.PUNCHES
	var kick: bool = a.state in sim.KICKS
	var available: float = a.balance * (1. - .41 * fatigue) * (1. - .42 * a.strain)
	var home: bool = a.connected or a.clock >= a.entry + a.exit
	if rng.randf() > .31 + .57 * available + .18 * float(home):
		return
	var late: float = a.entry + .59 * a.exit - a.clock - incoming
	if punch and !home and a.clock < .64 * a.entry and late > .063:
		var danger := .33 + .23 * float(heavy) + .32 * smoothstep(.06, .25, late)
		abort = rng.randf() < danger - .25 * maxf(0., challenge)
		if abort:
			protect = 0. if high else rng.randf_range(.62, .96)
			parry = 0
			response = clampf(incoming + .173, .265, .479)
			return
	var free_arm: int = int(a.side < 0)
	if kick or a.state == "Head ram":
		# The swinging leg draws one arm back as a counterweight.
		if !kick or a.broken[3] == free_arm or home:
			free_arm = int(outside > 0)
			if free_arm == a.broken[3]:
				free_arm = 1 - free_arm
	shell_arm = -1 if a.broken[3] == free_arm else free_arm
	shell_time = clampf(incoming + rng.randf_range(.061, .128), .12, .53)
	fold = 0. if high else rng.randf_range(.54, 1.)
	var room := .41 if kick or a.broken[5] >= 0 else 1.
	evade = outside * room * available * rng.randf_range(.55, 1.)


func engage(a, b, pressure: float, advantage: float, distance: float) -> bool:
	var urgency := smoothstep(.91, 1.89, quiet)
	var reach := clampf(advantage * smoothstep(1.59, 2.28, distance), -.274, .274)
	var attack := .586 * pressure + .17 * initiative + .49 * reach + urgency * .348
	attack += .278 * float(b.stun > 0.) - .298 * a.load_error
	if a.state == "Feint":
		attack += .259
	# Set the lead foot or intercept on entry. A quick fighter can
	# time a rush before the opponent has established their base.
	if set_time < lead_time and urgency < .88:
		var timing := .5 + .31 * initiative + .35 * reach
		attack *= clampf(timing, .24, .93)
	if intent.ready:
		attack += intent.attack_bias(a, b)
	if warning:
		attack *= .41
	return rng.randf() < clampf(attack, .07, .992)


# A short or injured fighter can still clear an outstretched glove
# without lunging all the way to the helmet. Judge the visible gap
# between the shoulder and the nearest live guard, leaving room for
# the forearm to fold. A hand that has withdrawn can make this miss.
func exposed_hand(sim, a, b, gap: float, reach: float, pressure: float) -> int:
	if warning or a.chain != 0 or a.balance < .33 or a.energy < 13. or a.shock > .2:
		return -1
	if gap < reach - .078 or gap > reach + .38 or a.load_error > .44:
		return -1
	if a.last_move == "Jab" and quiet < .84:
		return -1
	var available: float = .998 * sim.Spec.arm_scale[a.kit[3]] + .063 + sim.Spec.glove_size[a.kit[4]]
	var nearest := -.013
	var best := -1
	for hand in 2:
		var tip := 7 + hand * 9
		if b.vol[1][tip] <= 0. or b.vol[2][tip] != 4:
			continue
		var point: Vector3 = b.vol[0][tip]
		if point.y < b.vol[0][2].y or point.distance_squared_to(a.pos) > b.vol[0][1].distance_squared_to(a.pos):
			continue
		for side in 2:
			if !sim.Integrity.attached(a.broken, 4, side):
				continue
			var room: float = available * a.height + b.vol[1][tip] - point.distance_to(a.vol[0][4 + 9 * side])
			if room > nearest:
				best = hand
				nearest = room
	if best >= 0:
		var rate := .42 + .28 * smoothstep(.02, .19, nearest) + .24 * smoothstep(.12, 1., rush)
		if rng.randf() < minf(.95, rate * pressure):
			return best
	return -1


# Pick a physical response to the last cue. The available time, open
# space, energy and ability to brace determine whether it can succeed.
func defend(sim, a, d: float) -> String:
	var free: bool = a.broken[5] < 0 and a.balance > .38
	var wall := smoothstep(sim.fence_radius - 2.25, sim.fence_radius - 1.29, a.pos.length())
	var mobile: float = (1. if free else .22) * (.53 + .47 * a.balance)
	var pull := (1. - wall) * smoothstep(1.43, 2., d) * mobile
	var kick: bool = label in sim.KICKS
	var tie: bool = label in sim.GRABS
	var line := label in ["Cross", "Jab", "Piston Punch", "Lance Strike", "Head ram", "Shoulder drive"]
	var tall := 1. if high else .24
	var speed := float(a.stats[1]) / 75.
	var landing: float = 0. if a.step < 0 else a.step_time * (1. - a.phase)
	var ready: bool = free and a.energy > 8. and landing < .107 and a.air <= 0. and incoming > .079 + landing
	var sweep := label in ["Low kick", "Reap Kick", "Quake Stomp"]
	var leg_guard := 0.
	if !high and ready and (sweep or label in ["Body kick", "Push kick"]):
		leg_guard = (203. if sweep else 72.) * mobile * (1. - .53 * a.strain)
	var option = sim.pick({
		"Block": (12. if tie else 33.) * (.48 + .52 * a.stats[2] / 71.),
		"Check": leg_guard,
		"Pull": (21. if line or high else 6.) * pull,
		"Roll": (23. if !line else 8.) * mobile * tall if !tie and label != "Uppercut" else 0.,
		"Slip": (31. if line else 9.) * mobile * tall * speed if !tie and !kick else 0.,
		"Retreat": (45. if tie or kick else 7.) * (1. - wall),
		"Angle": (26. if tie or !high else 5.) * mobile
	})
	parry = 0
	protect = 0.
	response = clampf(incoming + rng.randf_range(.125, .219), .242, .546)
	if option in EVASIVE:
		a.side = outside
		if option == "Roll":
			response = maxf(.388, response)
	elif option == "Check":
		# Present the shin on the incoming side. Against a sweeping
		# leg the advanced boot often has to clear the mat first.
		a.side = -1 if sweep and rng.randf() < .31 else -outside
		response = clampf(incoming + .251, .461 + .67 * landing, .658)
	elif option == "Block":
		# Protect the ribs or extend a single hand to deflect. A missing
		# forearm can never form a shield on the lost side.
		protect = 0. if high else rng.randf_range(.54, 1.)
		if !tie and (line or !high) and rng.randf() < .71:
			var side := -outside if !line else outside
			if a.broken[3] != int(side > 0):
				parry = side
	elif option == "Angle":
		if wall < .38:
			a.orbit = -outside
		response = maxf(.31, response)
	return option


func receive(zone: int, guarded: bool, force: float, caught: bool):
	if !guarded:
		head_habit = lerpf(head_habit, float(zone == 0), .26 if zone < 3 or zone == 5 else .084)
		confidence = maxf(-.66, confidence - .08 - .32 * force)
		if force > .44:
			measure = .19
			shift = maxf(shift, .16)
	else:
		confidence = minf(.63, confidence + .154)
	if caught or force > .68:
		exchange = 0
	quiet = 0.


func land(guarded: bool, force: float):
	confidence = clampf(confidence + (-.128 if guarded else .07 + .24 * force), -.66, .63)
	if quiet > 1.21:
		exchange = 0
	exchange += 1
	quiet = 0.
	if exchange >= 2 and rng.randf() < .13 + .21 * float(guarded) + .15 * (exchange - 2):
		pause = rng.randf_range(.52, 1.06)
		exchange = 0
		measure = pause
		shift = .37


# Once per offensive decision, sight two approaches to each of the
# helmet, sternum and core. Project the six visible forearm/glove
# volumes onto those lines. A wrist that's actually pulled back, busy
# attacking, or gone altogether should leave an opening.
func scan(a, b):
	var axis: Vector3 = (b.pos - a.pos).normalized()
	right = Vector3.UP.cross(axis)
	for z in 3:
		var exposure := Vector2.ZERO
		for j in 2:
			var source := 4 + 9 * j
			if a.vol[1][source] <= 0.:
				continue
			var start: Vector3 = a.vol[0][source].lerp(a.vol[0][source + 3], .37)
			var end: Vector3 = b.vol[0][z] + right * ((2 * j - 1) * b.vol[1][z] * .53)
			var path := end - start
			var length_sq := maxf(.001, path.length_squared())
			var free := 1.
			for k in [5, 6, 7, 14, 15, 16]:
				var r: float = b.vol[1][k]
				if r <= 0.:
					continue
				var delta: Vector3 = b.vol[0][k] - start
				var along := delta.dot(path) / length_sq
				if along < -.15 or along >= .98:
					continue
				var clearance := (delta - path * maxf(0., along)).length() - r
				free = minf(free, smoothstep(-.022, .226, clearance))
			exposure[j] = free
		lanes[z] = exposure
		opening[z] = maxf(exposure.x, exposure.y)


func weigh(pool: Dictionary, a, b, d: float):
	var crown := opening.x
	var body := opening.z
	var straight := maxf(opening.x, opening.y)
	var wrapped := 1. - lerpf(crown, straight, .27)
	var distance := smoothstep(1.48, 2.26, d)
	pool["Jab"] *= .54 + .64 * straight + .53 * float(rush > .66)
	pool["Cross"] *= .43 + .82 * maxf(straight, .84 * body)
	pool["Hook"] *= .81 + .81 * wrapped + .45 * minf(1., absf(drift))
	pool["Overhand"] *= .73 + 1.06 * wrapped + .34 * shell_habit
	pool["Uppercut"] *= .71 + .42 * crown + .69 * maxf(0., b.stance.duck)
	pool["Body hook"] *= .58 + .89 * body + .47 * wrapped
	pool["Body kick"] *= .56 + .75 * body + .68 * wrapped
	pool["High kick"] *= .7 + .57 * crown
	if a.last == 0:
		# A glove rising to cover the last high shot opens the body.
		pool["Body hook"] *= 1. + shell_habit
		pool["Body kick"] *= 1. + .73 * shell_habit
	# Don't throw a blind combination into the space just vacated by a
	# departing opponent. Save the heavy hand and re-establish distance.
	if rush < -.37 and distance > .43:
		pool["Hook"] *= .39
		pool["Body hook"] *= .28
		pool["Uppercut"] *= .32
		pool["Jab"] *= 1.46
	intent.weigh(pool, a, b, d)


func choose_hand(a, zone: int, move: String, preferred: int, chain: bool) -> int:
	# A straight rear hand uses the loaded shoulder. Let a gaping
	# opening override it occasionally, especially after a reset.
	if move == "Jab" or a.broken[3] >= 0 or a.broken[4] >= 0:
		return preferred
	var rear: int = 1 - 2 * a.stance.front
	var base := rear if !chain and move in ["Overhand", "Cross"] else preferred
	var pair: Vector2 = lanes[zone]
	var diff := pair.y - pair.x
	if absf(diff) > .27 and rng.randf() < absf(diff) * (.32 if chain else .84):
		return 1 if diff > 0. else -1
	return base


func aim_offset(a, b, zone: int) -> Vector3:
	var hand := int(a.side > 0)
	var pair: Vector2 = lanes[zone]
	var room := maxf(0., pair[hand] - pair[1 - hand])
	var low := .75 if zone != 0 else .44
	var offset: float = a.side * b.vol[1][zone] * (.16 + low * room)
	# Lead a persistent lateral exit, with an error when the defender
	# plants and reverses. This estimate freezes when the swing begins.
	return right * (offset - clampf(drift * .048, -.065, .065))
