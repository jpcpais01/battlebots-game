extends RefCounted

enum {LEAD = 1, LEVEL, REAR}

# A moving estimate of who can take the next patch of floor. Plans are
# observations about this exchange, never a permanent fighting style.
# Keep decisions off the simulation's hit/damage random stream.
var rng := RandomNumberGenerator.new()
var plan := 0.
var time := 0.
var angle := 0.
var breath := 0.
var away := 0.
var at_fence := 0.
var pinned := 0.
var urgency := 0.
var closing := 0.
var angle_time := 0.
var measure := 0.
var check_lead := 0.
var show_side := 1
var throw_time := 0.
var return_fire := 0.
var last := -1
var drawing := 0.
var reach := 0.
var pressure := 0.
var ready := false
var bait := 0.
var tell := 0.
var mode := 0
var initial_guard := 0.
var initial_head := Vector3.ZERO
var initial_d := 0.
var opening := 0
var sell := .38
var effort := 1.


func _init(key: int):
	rng.seed = key ^ 0x3c54546


func reset():
	time = 0.
	angle_time = 0.
	check_lead = 0.
	measure = 0.
	plan = 0.
	angle = 0.
	return_fire = 0.
	drawing = 0.
	closing = 0.
	last = -1
	bait = 0.
	tell = 0.
	pressure = 0.
	at_fence = 0.
	pinned = 0.
	breath = 0.
	ready = false


func observe(sim, a, b, d: float, toward: Vector3, dt: float):
	var mind = a.mind
	if !ready:
		ready = true
		reach = sim.arm_range(a, 1.96) - sim.arm_range(b, 1.96)
		# Separate bearings before the first step. A corner that
		# steps in late can still intercept a hard rush.
		plan = rng.randf_range(-.43, .43) + .43 * (a.advance - .83)
		time = rng.randf_range(.31, .69)
		angle = a.orbit * rng.randf_range(.19, .71)
		angle_time = rng.randf_range(.41, .96)
		throw_time = rng.randf_range(.11, .38)
	var flank := toward.cross(Vector3.UP)
	# Measure the real nearest octagon wall along the escape route.
	# There may be a lot of room to the side of a cornered fighter.
	var edge: float = sim.fence_radius - sim.Spec.APRON
	away = a.pos.dot(flank)
	at_fence = smoothstep(edge - 1.27, edge - .19, wall(a.pos))
	pinned = smoothstep(edge - 1.35, edge - .37, wall(b.pos))
	if a.state == "Feint":
		reaction(a, b, d)
	urgency = smoothstep(59., 88., sim.seconds) * smoothstep(0., 29., b.score - a.score)
	closing = lerpf(closing, (a.vel - b.vel).dot(toward), 1. - exp(-10. * dt))
	angle_time -= dt
	time -= dt
	breath = maxf(0., breath - dt)
	bait = maxf(0., bait - dt)
	drawing = maxf(0., drawing - dt)
	return_fire = maxf(0., return_fire - dt)
	check_lead = maxf(0., check_lead - dt)
	if d < 2.67:
		measure += dt
	elif d > 2.8:
		measure = 0.
	# The second beat belongs to whoever can *use* an opening.
	# See an extended attacking limb, then wait for the return. Don't
	# respond to the start of a strike before the ordinary cue delay.
	if mind.warning and last != b.strikes:
		last = b.strikes
		return_fire = mind.incoming + rng.randf_range(.198, .46)
	if mind.warning:
		check_lead = maxf(check_lead, mind.incoming + .035)
	if time <= 0.:
		var margin: float = .37 * (a.balance - b.balance) + .28 * (b.strain - a.strain)
		var fresh: float = smoothstep(9., 53., a.energy)
		var open := .41 * float(b.stun > 0.) + .42 * smoothstep(.16, .69, b.strain)
		var pressing: float = .43 * mind.challenge + .33 * mind.initiative + margin
		var distance := smoothstep(1.87, 2.7, d)
		# A shorter reach makes a deep entry attractive. Long arms
		# invite a stop hit on the way in, with room to drop back.
		pressing += .42 * urgency + .23 * pinned - reach * .64 * distance
		pressing += .41 * smoothstep(.74, 1.98, mind.quiet) + open
		pressing -= .59 * (1. - fresh) + .44 * a.load_error + .28 * at_fence
		var aim := clampf(pressing + rng.randf_range(-.39, .39), -1., 1.)
		plan = lerpf(plan, aim, .82)
		time = rng.randf_range(.365, .84) + .22 * absf(plan)
		if d < 2.51 and (plan < -.17 or mind.rush > .78) and a.guard < .64:
			# Wait a fraction to draw the lead. A rushing defender can
			# make that choice expensive. No guaranteed counter.
			drawing = rng.randf_range(.13, .394) * (1. - urgency)
		if at_fence > .46 or absf(mind.drift) > .67:
			angle_time = minf(angle_time, .121)
	pressure = clampf(plan + .29 * urgency + .26 * float(bait > 0.), -1., 1.)
	if angle_time <= 0.:
		var lane := angle
		if at_fence > .14 and absf(away) > .29:
			lane = -signf(away) * (1. + at_fence * .47)
		elif pressure > .12 and absf(mind.drift) > .31:
			# Beat the opponent to the open side. Close the arc sooner
			# near the rail and turn them back toward the fence.
			lane = clampf(mind.drift * (1.32 + .57 * pinned), -1.32, 1.32)
		else:
			if rng.randf() < .28 + .24 * float(pressure < 0.):
				lane = -lane
			lane = signf(lane) * rng.randf_range(.32, 1.14)
		angle = lane
		angle_time = rng.randf_range(.47, 1.29) - .22 * at_fence
	if absf(away) > .57 and at_fence > .6:
		angle = -signf(away) * maxf(1., absf(angle))


static func wall(pos: Vector3) -> float:
	var x := absf(pos.x)
	var z := absf(pos.z)
	return maxf(maxf(x, z), (x + z) * .70710678)


func attack_bias(a, b) -> float:
	var fast: float = float(b.stun > 0. or bait > 0.)
	var spring := 1. if check_lead == 0. and return_fire > 0. else 0.
	var room := .51 * fast + .34 * spring
	# A settled lead or a correctly timed intercept can fire early.
	var load: float = (1. - a.phase) if a.step >= 0 else 0.
	var ready_foot := 1. - .32 * smoothstep(.27, .93, load)
	var intercept := smoothstep(.65, 1.69, closing) * smoothstep(.17, .67, pressure)
	var advance := .43 * pressure + .28 * intercept + room
	var restraint := .27 * float(measure < throw_time) + .25 * float(drawing > 0.)
	restraint += .25 * float(breath > 0.) + .25 * float(check_lead > 0.)
	return (advance - restraint * (1. - fast)) * ready_foot


# Take a diagonal line into range. Track the lateral route between steps
# even as the lead hand loads. A stiff backpedal directly along the
# opponent's ray makes every exchange return to the same place.
func lateral(a, drift: float, stride: float) -> float:
	var route: float = angle * (.72 + .33 * a.lateral)
	if pressure > .18 and drift * angle > 0.:
		route = lerpf(route, 1.36 * drift, .37)
	if drawing > 0.:
		route *= 1.34
	return clampf(route, -1.65, 1.65) * (.54 + .46 * stride)


func keep_punching(a, b, gap: float) -> bool:
	if a.counter > 0. and a.balance > .42:
		return true
	var cover: float = clampf(b.guard + .5 * b.stance.cover.length(), 0., 1.)
	var chance: float = .85 + .25 * pressure + .16 * (a.balance - b.balance)
	chance += .19 * float(b.stun > 0.) - .28 * a.load_error
	chance -= .28 * cover + .21 * (a.chain - 1) + .27 * smoothstep(2.07, 2.41, gap)
	if a.mind.warning:
		chance -= .47 if a.mind.heavy else .32
	# A fast return needs a free side and weight over the other leg.
	if a.mind.shell_time > .04 or a.broken[3] >= 0:
		chance -= .23
	if rng.randf() < clampf(chance, .12, .98):
		return true
	breath = rng.randf_range(.203, .47)
	return false


# Three kinds of false preparation. The defender only gets to see the
# resulting movement. A fooled guard has to *move* before it can be read.
func show(a, b) -> float:
	show_side = 1 - 2 * a.stance.front
	var bluff := rng.randf()
	var hole: float = .28 + .36 * a.mind.shell_habit
	mode = LEVEL if bluff < hole else (REAR if bluff > .74 else LEAD)
	sell = rng.randf_range(.33, .495)
	effort = rng.randf_range(.76, 1.12)
	tell = 0.
	bait = 0.
	opening = 0
	initial_guard = b.guard
	initial_head = b.vol[0][0] - b.pos
	initial_d = a.pos.distance_to(b.pos)
	return rng.randf_range(.355, .448) + .038 * float(mode == LEVEL)


func reaction(a, b, d: float):
	if a.clock < .188 or tell > 0. or bait > 0.:
		return
	var rise: float = b.guard - initial_guard
	var head: Vector3 = b.vol[0][0] - b.pos - initial_head
	if rise > .266:
		# The cover actually went low. An apparent opening can still
		# vanish between this observation and the eventual strike.
		opening = 1 if b.stance.rib_cover > .26 else -1
		tell = rise
	elif d - initial_d > .218:
		# Don't throw a short hook into a retreat.
		opening = 2
		tell = .6
	elif head.length_squared() > .0289:
		opening = 3
		tell = .52
	else:
		return
	bait = rng.randf_range(.27, .437)
	drawing = 0.


func pose(p: Dictionary, beat: float):
	var peak := smoothstep(.015, sell, beat)
	var fade := 1. - smoothstep(sell + .04, .953, beat)
	var twitch := effort * peak * fade
	var turn := smoothstep(.025, sell * .79, beat) * (1. - smoothstep(sell, .892, beat))
	match mode:
		LEVEL:
			p.hip_turn = -.14 * turn
			p.chest_turn = .31 * twitch
			p.feint_lean = .19 * twitch
			p.feint_hand = -1
			p.feint = Vector3(.087, -.124, .205) * twitch
			p.load = .189 * turn
		REAR:
			p.hip_turn = -.281 * turn
			p.chest_turn = -.417 * twitch
			p.feint_lean = .104 * twitch
			p.feint_hand = 1
			p.feint = Vector3(-.129, .097, .244) * twitch
			p.load = .062 * turn
		_:
			p.hip_turn = .102 * turn
			p.chest_turn = .184 * twitch
			p.feint_hand = -1
			p.feint = Vector3(.119, .128, .368) * twitch
			p.load = .046 * turn
	# Commit to the hand that actually showed the fake. A step
	# finishing under the shoulders mustn't switch hands halfway.
	p.hip_turn *= show_side
	p.chest_turn *= show_side
	p.feint_hand *= show_side
	p.feint.x *= show_side


func weigh(pool: Dictionary, a, b, gap: float):
	# A flank and a change of level give the next shot meaning.
	# Pick again from every viable weapon, including the equipped
	# drives. A visible tell only changes the odds.
	if bait > 0.:
		match opening:
			1:
				pool["Overhand"] *= 2.92
				pool["Cross"] *= 2.43
				pool["High kick"] *= 1.65
			-1:
				pool["Body hook"] *= 3.38
				pool["Body kick"] *= 2.29
				pool["Low kick"] *= 1.62
				pool["Throw"] *= 1.89
			2:
				pool["Jab"] *= 2.4
				pool["Push kick"] *= 1.42
				pool["Hook"] *= .24
			3:
				pool["Uppercut"] *= 2.17
				pool["Hook"] *= 1.88
	var rushed := smoothstep(.44, 1.54, a.mind.rush)
	var held := smoothstep(.19, .84, a.mind.shell_habit)
	var long := smoothstep(1.63, 2.11, gap)
	pool["Push kick"] *= .86 + .94 * rushed
	pool["Jab"] *= 1. + rushed * .47 * long
	if return_fire > 0. and check_lead <= 0.:
		# A waiting defender has time for a short return. Loading
		# another heavy lever can mean missing that window entirely.
		pool["Cross"] *= 1.64
		pool["Hook"] *= 1.76
		pool["Body hook"] *= 1.34
		pool["Uppercut"] *= 1.28
		pool["High kick"] *= .49
	if a.chain > 0:
		pool["Jab"] *= .61
		pool["Body hook"] *= 1.48 + held
		pool["Uppercut"] *= 1.24
		pool["Cross"] *= 1.18
		pool["Hook"] *= 1.32
	elif pressure < 0. and b.stun <= 0.:
		pool["Jab"] *= 1. + .71 * long
		pool["Clinch"] *= 1. + .66 * at_fence
