extends SceneTree
const Bout = preload("res://bout.gd")
const KITS = preload("res://tests/footwork.gd").KITS
const DT = 1. / 60.
var peak_step = 0.
var peak_head = 0.
var two_hands = 0
var scored = 0
var landings = 0
var peak_intrusion = 0.
var joint_error = 0.


func setup(x, y, move):
	var sim = Bout.new([KITS[x], KITS[y]], 900 + x * 6 + y)
	for i in 2:
		var actor = sim.fighters[i]
		actor.pos.x = .72 * (2 * i - 1)
		actor.feet.clear()
		sim.transition(actor, "Block", 3.)
	sim.tick(DT)
	sim.attack(0, move)
	return sim


func check_pair(x, y, move):
	var sim = setup(x, y, move)
	var a = sim.fighters[0]
	var b = sim.fighters[1]
	var caught = -1
	var released = -1
	var landed = false
	var launch = 0.
	var release_pos = Vector3.ZERO
	var tangent = Vector3.ZERO
	for tick in 235:
		var pos = a.pos
		var other = b.pos
		sim.tick(DT)
		var travel = maxf(a.pos.distance_to(pos), b.pos.distance_to(other))
		peak_step = maxf(peak_step, travel)
		if sim.grip >= 0 and released < 0:
			if caught < 0:
				caught = tick
			assert(b.held and a.grabbed and !a.connected)
			assert(b.hp == 155. and b.air == 0. and b.down == 0.)
			# The hand reaching for the collar and the arm resisting
			# underneath it must both stay at full mechanical length.
			for actor in [a, b]:
				var arm = .499 * Bout.Spec.arm_scale[actor.kit[3]]
				for k in [0, 1, 8, 9]:
					var length = actor.pose[k].distance_to(actor.pose[k + 1])
					joint_error = maxf(joint_error, absf(length - arm))
			if tick - caught > 11:
				for hand in [7, 16]:
					for plate in [0, 1, 2, 3, 12]:
						var r = b.vol[1][hand] + a.vol[1][plate]
						var d = b.vol[0][hand].distance_to(a.vol[0][plate])
						peak_intrusion = maxf(peak_intrusion, r - d)
		for e in sim.events:
			if e[0] != "hit" or e[9] != move:
				continue
			assert(released < 0 and caught >= 0 and tick - caught >= 16)
			assert(!b.held and !a.grabbed and a.connected)
			released = tick
			launch = b.vy
			release_pos = b.pos
			tangent = (b.pos - a.pos).normalized().cross(Vector3.UP) * -a.side
			scored += 1
			# Compare the final pose with the opponent's actual shoulder
			# surfaces after the elbow reach limits have been applied.
			var touching = 0
			for j in 2:
				var k = 7 + j * 9
				var slot = 4 + (1 - j) * 9
				var span = a.vol[0][k].distance_to(b.vol[0][slot])
				var gap = span - a.vol[1][k] - b.vol[1][slot]
				touching += int(absf(gap) <= .042)
				assert(Bout.Rig.shapes(a)[0][k].is_equal_approx(a.vol[0][k]))
			assert(touching >= (2 if move == "Throw" else 1))
			two_hands += int(touching == 2)
			assert(absf(e[6].distance_to(b.vol[0][e[10]]) - b.vol[1][e[10]]) < .0001)
		if released < 0:
			if tick > 68:
				return !b.held and sim.grip < 0
			continue
		var age = tick - released
		if move == "Clinch":
			assert(b.air == 0.)
			if age >= 30:
				return true
			continue
		var t = age * DT
		assert(launch > 0.)
		assert(absf(b.air - maxf(0., t * (launch - 4.905 * t))) < .0001)
		assert(b.down < 1. or b.air == 0.)
		if b.state == "Down":
			peak_head = maxf(peak_head, b.vol[0][0].distance_to(b.prev[0][0]))
			for j in 2:
				var k = 4 + j * 8
				var reach = b.pose[k].distance_to(b.pose[k + 2])
				assert(reach < 1.215 * Bout.Spec.leg_scale[b.kit[5]])
		if b.down == 1. and !landed:
			assert(t >= b.fall_span and t < b.fall_span + DT)
			# With open mat behind the defender the release must
			# continue around the pivot and carry past the thrower.
			var carry = b.pos - release_pos
			assert(carry.length() > 1.05 and carry.dot(tangent) > .25)
			landings += 1
			landed = true
		# The press starts after landing. A longer arc must never
		# shorten it. Require a timely handoff to a real live action.
		var ready = b.fall.wake + b.fall.rise_span
		assert(b.fall.rise_span >= .94 and ready < 2.71)
		if t + .00001 < ready:
			assert(b.state == "Down" and (age == 0 or b.down > 0.))
		if t >= ready + .05:
			return landed and b.down == 0. and b.state != "Down"
	return false


func check_misses():
	var sim = setup(0, 1, "Throw")
	sim.fighters[0].broken[4] = 1
	for tick in 68:
		sim.tick(DT)
		assert(sim.grip < 0 and sim.fighters[1].hp == 155.)
	# Force separation just before release. The first catch alone must
	# never cause a throw, a damage event or an airborne defender.
	sim = setup(0, 1, "Throw")
	for tick in 68:
		sim.tick(DT)
		if sim.grip >= 0 and sim.grip_time + DT >= sim.grip_span:
			var b = sim.fighters[1]
			b.pos += (b.pos - sim.fighters[0].pos).normalized()
			sim.tick(DT)
			assert(sim.grip < 0 and b.hp == 155. and b.vy == 0. and b.counter > 0.)
			for j in 10:
				sim.tick(DT)
				assert(b.down == 0. and b.air == 0.)
			return b.hoist == Vector2.ZERO
	return false


func check_leverage():
	# The very same shoulder catch should turn both ways under opposite
	# crossing momentum. Loading, heel roll and launch all precede flight.
	for side in [-1, 1]:
		var sim = setup(0, 0, "Throw")
		var a = sim.fighters[0]
		var b = sim.fighters[1]
		var across = Vector3.UP.cross((b.pos - a.pos).normalized()) * side
		b.vel = across * 1.53
		sim.catch_grip(0, 1)
		assert(a.side == side)
		var low = a.pose.hip.origin.y
		var crossed = false
		var rising = false
		var lifting = false
		for i in 45:
			sim.tick(DT)
			low = minf(low, a.pose.hip.origin.y)
			if b.held:
				crossed = crossed or (b.vel - a.vel).dot(across) > 1.6
				rising = rising or (a.pose.hip.origin.y > low + .18 and b.hoist.length() > .052)
				lifting = lifting or maxf(b.heel.x, b.heel.y) > .27
			else:
				assert(crossed and rising and lifting)
				assert(a.connected and b.vel.dot(across) > .74 and b.vy > 0.)
				break
		assert(sim.grip < 0)


func _init():
	if !check_misses():
		quit(1)
		return
	check_leverage()
	for move in Bout.GRABS:
		scored = 0
		two_hands = 0
		for x in KITS.size():
			for y in KITS.size():
				if !check_pair(x, y, move):
					printerr(move, " failed for ", x, " against ", y)
					quit(1)
					return
		print(move, " scored ", scored, "/36 with both hands in contact ", two_hands)
		assert(scored >= 30 and two_hands >= 30)
		if move == "Throw":
			assert(landings == scored)
	print("Peak root step ", peak_step, " peak head travel during throws ", peak_head)
	print("Maximum link error ", joint_error, " bracing hand overlap ", peak_intrusion)
	assert(joint_error < .001 and peak_intrusion < .05)
	assert(peak_step < .09 and peak_head < .23)
	print("PASS grappling, broken grips, release, gravity, landing and recovery")
	quit()
