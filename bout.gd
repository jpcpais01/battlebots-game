extends RefCounted
const Spec = preload("res://spec.gd")
const Rig = preload("res://rig.gd")
const Y = Vector3.UP
# Load, drive, recover, energy cost, desired engagement range, effective
# striking mass fraction, arc width and vertical dip. Range guides footwork only.
const MOVES = {
	"Jab": [.117, .141, .233, 6, 1.81, .074, .05, 0.],
	"Cross": [.223, .159, .323, 11, 1.83, .116, .08, .04],
	"Hook": [.247, .201, .328, 13, 1.61, .14, .67, .042],
	"Uppercut": [.276, .19, .39, 15, 1.58, .15, .197, .61],
	"Low kick": [.246, .212, .348, 13, 1.77, .16, .51, 0.],
	"High kick": [.354, .238, .468, 19, 1.69, .2, .748, 0.],
	"Clinch": [.217, .241, .614, 13, 1.32, .08, 0., 0.],
	"Throw": [.303, .237, .716, 21, 1.34, .173, 0., 0.],
	"Piston Punch": [.295, .166, .437, 21, 2.14, .186, .035, 0.],
	"Arc Flash": [.188, .141, .339, 17, 1.83, .1, .326, .128],
	"Pile Driver": [.398, .252, .513, 24, 1.62, .24, .31, -.42],
	"Lance Strike": [.245, .149, .397, 18, 2.27, .125, 0., 0.],
	"Rocket Knee": [.284, .221, .436, 20, 1.43, .217, .09, 0.],
	"Cyclone Kick": [.325, .241, .389, 17, 1.8, .167, .943, 0.],
	"Quake Stomp": [.363, .237, .437, 21, 1.75, .244, .09, 0.],
	"Comet Heel": [.345, .194, .471, 19, 1.94, .188, .18, 0.]
}
const KICKS = ["Low kick", "High kick", "Rocket Knee", "Cyclone Kick", "Quake Stomp", "Comet Heel"]
const GRABS = ["Clinch", "Throw"]
var fighters = []
var seconds = 0.
var result = -1
var cause = ""
var events = []
var advice = ""
var until = 0.
var rand = RandomNumberGenerator.new()
var clock = 0.


func _init(pair, game_seed):
	rand.seed = game_seed
	for i in 2:
		var kit = pair[i]
		var stats = Spec.stats(kit)
		var hp = []
		for j in 6:
			hp.append(Spec.part_health(j, kit[j]))
		var a = {
			"kit": kit.duplicate(),
			"stats": stats,
			"mass": float(stats[4]),
			"height": stats[5] / 192.,
			"pos": Vector3(-1.75 if !i else 1.75, 0, 0),
			"vel": Vector3.ZERO,
			"yaw": PI * .5 if !i else -PI * .5,
			"spin_vel": 0.,
			"turn_rate": 0.,
			"drive": Vector3.ZERO,
			"twist": 0.,
			"air": 0.,
			"vy": 0.,
			"balance": 1.,
			"hp": 155.,
			"energy": 100.,
			"parts": hp,
			"durability": hp.duplicate(),
			"state": "Step",
			"clock": 0.,
			"duration": rand.randf_range(.43, .64),
			"side": -1,
			"zone": 0,
			"connected": false,
			"strike_stop": 1.,
			"aim": Vector3.ZERO,
			"stun": 0.,
			"down": 0.,
			"guard": 0.,
			"slip": 0.,
			"chain": 0,
			"momentum": 0.,
			"knocks": 0,
			"hits": 0,
			"last": -1,
			"counter": 0.,
			"orbit": 1. if i else -1.,
			"strikes": 0,
			"impact": 0.,
			"rest": 0.,
			"throws": 0.,
			"held": 0.,
			"feet": [],
			"step": -1,
			"phase": 0.,
			"pose": {},
			"vol": [],
			"prev": [],
			"cool": [rand.randf_range(1.3, 3.8), rand.randf_range(1.7, 4.4)],
			"last_move": "",
			"effect": -1,
			"shock": 0.,
			"seen": 0,
			"blend_from": {},
			"blend_time": 0.,
			"blend_kick": false,
			"fall_speed": 0.,
			"down_time": 0.,
			"grabbed": false,
			"is_counter": false,
			"broken": [-1, -1, -1, -1, -1, -1],
			"entry": 0.,
			"exit": 0.,
			"recover": 0.
		}
		fighters.append(a)
		Rig.plant(a, 0.)
		a.pose = sample(a)
		a.vol = Rig.shapes(a)
		a.prev = a.vol


func call_coach(text):
	advice = text
	until = seconds + 5.


func pick(actions):
	var sum = 0.
	for key in actions:
		sum += actions[key]
	var roll = rand.randf() * sum
	for key in actions:
		roll -= actions[key]
		if roll < 0.:
			return key
	return "Jab"


func transition(a, name1, length):
	# Keep the interrupted pose as the start of the flinch. The collision
	# volumes and replay use the same blended frame as the renderer.
	a.blend_kick = false
	if MOVES.has(a.state) and a.clock < a.duration and name1 in ["Stagger", "Down"]:
		a.blend_from = a.pose
		a.blend_kick = a.state in KICKS and a.clock > a.entry and name1 == "Stagger"
		if a.blend_kick:
			var j = 0 if a.side > 0 else 1
			a.blend_pivot = angle_difference(a.foot_yaw[j], a.yaw + a.pose[j * 8 + 7].y)
		a.blend_time = .15
	else:
		a.blend_from = {}
		a.blend_time = 0.
	a.clock = 0.
	a.state = name1
	a.duration = length
	a.connected = false
	a.strike_stop = 1.
	a.effect = -1
	a.grabbed = false


func arm_range(a, distance):
	# A compact arm needs room to close. Cap any extra standoff at the
	# actual length gained across both links, even for long-range moves.
	var scale = Spec.arm_scale[a.kit[3]]
	return minf(distance * a.height * scale, (distance + scale - 1.) * a.height)


func choose(i, d):
	var a = fighters[i]
	var b = fighters[1 - i]
	var s = a.stats
	var active = i == 0 and seconds < until
	var aggression = 1.22 if active and advice == "Attack" else 1.
	var defense = 1.28 if active and advice == "Defend" else 1.
	var threat = MOVES.has(b.state) and !b.connected and b.clock < b.entry + b.exit
	var danger = .114 + (.38 if threat else 0.) + (.115 if a.hp < 42 else 0.) + .19 * (1. - a.balance)
	var answer = a.counter > 0
	var follow = a.chain in [1, 2] and a.energy > 16
	var pressure = aggression + a.momentum * .132 + (.118 if b.energy < 20 else 0.)
	var option = "Step"
	var length = rand.randf_range(.19, .41)
	var range1 = arm_range(a, 1.96)
	var advantage = range1 - arm_range(b, 1.96)
	if rand.randf() < .27:
		a.orbit *= -1
	if b.down > .1 or b.rest > 0:
		option = "Circle"
	elif (
		d < 2.41
		and (
			a.energy < 11
			or a.shock > .32
			or (!answer and !follow and rand.randf() < danger * defense / pressure)
		)
	):
		option = pick(
			{
				"Block": s[2] * (1.1 if b.last == 0 else .7),
				"Slip": s[1] * .72,
				"Retreat": 96 if a.energy < 23 else 23
			}
		)
		if a.pos.length() > 2.72 and option == "Retreat":
			option = "Circle"
		length = rand.randf_range(.355, .652)
		if option == "Slip":
			a.side = 1 if rand.randf() < .5 else -1
	elif d < maxf(2.15, range1 + .14) and (answer or follow or rand.randf() < .83 * pressure):
		var close = d < 1.891
		var fast = s[1] / 68.
		var strength = s[0] / 75.
		var mobility = 0. if a.parts[5] <= 0 else 1.
		var pool = {
			"Jab": 18 * fast,
			"Cross": (15 + 9 * a.chain) * strength,
			"Hook": 19 * strength if close else 4.,
			"Uppercut": 13 * strength if close else 1.,
			"Low kick": 12 * mobility,
			"High kick": (7 if close else 13) * mobility,
			"Clinch": 10 if close else 0,
			"Throw": 10 * a.mass / 130. if close else 0
		}
		# Use straight shots to exploit an open lane at the edge of reach.
		if d > 1.90 and advantage > .17:
			pool["Jab"] *= 1.72
			pool["Cross"] *= 1.63
		if b.guard > .32:
			pool["Low kick"] *= 1.83
			pool["Throw"] *= 1.54
		if b.last == 0:
			pool["Low kick"] *= 1.24
		if b.balance < .5:
			pool["Low kick"] *= 1.65
		if abs(b.slip) > .3:
			pool["Hook"] *= 1.7
		if a.last_move == "Jab" and follow:
			pool["Cross"] *= 2.6
		if a.last_move == "Cross" and follow:
			pool["Hook"] *= 2.45
		if a.last_move == "Clinch" and follow:
			pool["Throw"] *= 4.
		if a.last_move in pool:
			pool[a.last_move] *= .38
		if a.parts[3] <= 0 or a.parts[4] <= 0:
			pool["Throw"] = 0.
			pool["Clinch"] = 0.
		for j in 2:
			var slot = j + 4
			var special = Spec.models[slot][a.kit[slot]]
			if (
				a.cool[j] <= 0
				and a.parts[slot] > 0
				and a.energy >= MOVES[special][3]
				and d < MOVES[special][4] + .51
			):
				pool[special] = (61. if !follow else 74.) * (1.15 if b.energy < 28 else 1.)
		option = pick(pool)
		if MOVES[option][3] > a.energy:
			option = "Jab"
		attack(i, option, active and advice == "Head")
		return
	elif d < range1 and rand.randf() < .56:
		option = "Circle" if d > 1.55 else "Retreat"
	a.chain = 0
	transition(a, option, length)


func attack(i, option, head_call = false):
	var a = fighters[i]
	var b = fighters[1 - i]
	var m = MOVES[option]
	var is_kick = option in KICKS
	var pace = clampf(1.326 - a.stats[1] * .0043, .83, 1.13)
	if a.kit[3] == 1 and !is_kick:
		pace *= .926
	a.is_counter = a.counter > 0
	if a.is_counter:
		pace *= .857
	transition(a, option, (m[0] + m[1] + m[2]) * pace)
	a.entry = m[0] * pace
	a.exit = m[1] * pace
	a.recover = m[2] * pace
	a.side = -a.side if option != "Jab" else -1
	for slot in [5] if is_kick else [3, 4]:
		if a.broken[slot] >= 0:
			a.side = 1 - a.broken[slot] * 2
	# A stripped gauntlet leaves a usable wrist. Strike with the
	# remaining arm even when it has lost its knuckle assembly.
	if !is_kick and a.broken[3] >= 0:
		a.side = 1 - a.broken[3] * 2
	var weights = {0: 41. if head_call else 28., 1: 23., 2: 16.}
	for j in 3:
		if b.parts[j] < 23:
			weights[j] *= 1.44
	a.zone = pick(weights)
	if option in ["Low kick", "Quake Stomp"]:
		a.zone = 5
	if option in ["High kick", "Uppercut", "Cyclone Kick", "Pile Driver", "Hook"]:
		a.zone = 0
	if option == "Rocket Knee":
		a.zone = 2
	if option == "Comet Heel" or option in GRABS:
		a.zone = 1
	a.last = a.zone
	a.last_move = option
	a.strikes += 1
	a.energy = maxf(0., a.energy - m[3])
	for j in 2:
		if option == Spec.models[4 + j][a.kit[4 + j]]:
			a.effect = j * 4 + a.kit[j + 4]
			a.cool[j] = [7., 6., 8., 5.3][a.kit[2]]
	a.aim = aim_at(a, b)
	events.append(["wind", i, option, a.effect])


func aim_at(a, b):
	var idx = [0, 1, 2, 4, 7, 9][a.zone]
	if a.zone == 5 and b.broken[5] == 0:
		idx = 18
	var point = b.vol[0][idx]
	# Lead the target while winding up, then commit to the line of attack.
	var prediction = [.063, .09, .032, .115][a.kit[0]]
	return point + b.vel.limit_length(1.8) * prediction


func sample(a):
	var inv = Basis(Y, -a.yaw)
	var p = {
		"deep_guard": a.kit[1] == 3,
		"support": 1. - 2. * maxi(0, a.broken[5]),
		"side": a.side,
		"guard": a.guard,
		"down": a.down,
		"slip": a.slip,
		"twist": a.twist,
		"recoil": a.impact,
		"limp": float(a.parts[5] <= 0),
		"stride": minf(1., a.vel.length()),
		"transfer": a.transfer,
		"missing": a.broken[5],
		"rise": sin(PI * a.down) if a.rest <= .39 else 0.,
		"toss": a.throws * sin(PI * minf(1., a.down_time / .62))
	}
	for j in 2:
		p[j] = inv * (a.feet[j] - a.pos) / a.height
		p[2 + j] = Vector3(a.roll if j == a.step else 0., angle_difference(a.yaw, a.foot_yaw[j]), 0.)
	if MOVES.has(a.state):
		var m = MOVES[a.state]
		var t = a.clock
		var drive = clampf((t - a.entry) / a.exit, 0., 1.)
		var release = smoothstep(a.entry + a.exit, a.duration - .025, t)
		var reach = minf(smoothstep(0, 1, drive), a.strike_stop) * (1. - release)
		p.wind = smoothstep(0., a.entry, t) * (1. - smoothstep(0., .71, drive))
		p.move = a.state
		p.target = inv * (a.aim - a.pos) / a.height
		p.target.z += .064
		p.effect = a.effect
		p.charge = smoothstep(0., a.entry, t) * (1. - release)
		if a.state in GRABS:
			p.grab = reach
			p.haul = sin(PI * release) if a.grabbed else 0.
		elif a.state in KICKS:
			p.kick = reach
			p.sweep = m[6]
			p.high = 1. if a.state in ["High kick", "Cyclone Kick"] else 0.
			if a.state == "Rocket Knee":
				p.knee = reach
				p.kick = reach * .87
			if a.state == "Quake Stomp":
				p.target.y -= .162
				p.sweep = .066
			if a.state == "Cyclone Kick":
				p.spin = -a.side * 1.14 * reach
		else:
			p.hit = reach
			# Leave room for the lead arm to accelerate at short range.
			if a.state in ["Jab", "Cross", "Lance Strike"]:
				p.draw_back = clampf((arm_range(a, 1.96) - p.target.z * a.height) * .68, 0., .39) * p.wind
			p.arc = m[6]
			p.dip = m[7]
			if a.effect in [0, 3]:
				p.ram = (.24 if a.effect == 0 else .385) * smoothstep(.19, .89, reach)
	if a.blend_kick and a.clock < a.blend_time:
		p.pivot = a.blend_pivot * (1. - smoothstep(0., a.blend_time, a.clock))
	var pose = Rig.solve(a.kit, p, clock)
	if !a.blend_from.is_empty():
		if a.clock >= a.blend_time:
			a.blend_from = {}
		else:
			var free_leg = int(a.side > 0) if a.blend_kick else -1
			var blend = 1. - smoothstep(0., a.blend_time, a.clock)
			Rig.mix_pose(pose, a.blend_from, blend, a.state == "Stagger", free_leg)
	return pose


func motion(i, dt):
	var a = fighters[i]
	var b = fighters[1 - i]
	var delta = b.pos - a.pos
	var d = delta.length()
	var dir = delta.normalized()
	a.clock += dt
	a.counter = maxf(0, a.counter - dt)
	a.stun = maxf(0, a.stun - dt)
	a.held = maxf(0, a.held - dt)
	a.rest = maxf(0, a.rest - dt)
	a.shock = maxf(0, a.shock - dt)
	a.momentum = maxf(0, a.momentum - dt * .17)
	a.impact = move_toward(a.impact, 0, dt * 3.54)
	a.spin_vel += (-62. * a.twist - 11. * a.spin_vel) * dt
	a.twist = clampf(a.twist + a.spin_vel * dt, -.65, .65)
	for j in 2:
		a.cool[j] -= dt
	if a.rest > .39:
		a.down_time += dt
		a.fall_speed += dt * 10.4
		a.down = minf(1., a.down + a.fall_speed * dt)
	elif a.down > 0:
		a.down = move_toward(a.down, 0, dt * 1.56)
		a.balance = maxf(a.balance, .67)
	if a.air > 0 or a.vy > 0:
		a.vy -= 9.81 * dt
		a.air = maxf(0., a.air + a.vy * dt)
		if a.air <= 0:
			a.vy = 0
	var busy = a.stun > 0 or a.held > 0 or a.down > 0 or result != -1
	var moving = MOVES.has(a.state)
	if !busy:
		var regen = (4.4 if moving else 14.6) * (1. if a.parts[2] > 0 else .68)
		a.energy = minf(100., a.energy + dt * regen * (1.25 if a.kit[2] == 1 else 1.))
		a.balance = minf(1., a.balance + dt * (.174 if moving else .39))
		# Read a windup once, with a sensor delay. Committed attacks cannot
		# be cancelled into a perfect block after the fact.
		if a.state in ["Step", "Circle"] and b.strikes > a.seen and MOVES.has(b.state) and d < 2.35:
			if b.clock >= [.136, .084, .173, .108][a.kit[0]]:
				a.seen = b.strikes
				if b.clock < b.entry and rand.randf() < .62:
					a.duration = a.clock
		if (
			a.clock >= a.duration
			or (
				moving and a.connected and a.chain in [1, 2] and a.energy > 18 and a.clock > a.duration * .862
			)
		):
			if moving and !a.connected:
				b.counter = .426
				a.chain = 0
			choose(i, d)
			moving = MOVES.has(a.state)
	var walk = 0.
	var circle = 0.
	var tracking = false
	if !busy:
		if moving:
			var m = MOVES[a.state]
			if a.clock <= a.entry:
				a.aim = aim_at(a, b)
				var reach = m[4] * a.height
				if a.state == "Rocket Knee":
					reach -= .41
				if a.state == "Quake Stomp":
					reach -= .283
				if a.state not in KICKS and a.state not in GRABS:
					reach = arm_range(a, m[4])
				walk = clampf((d - reach + .045) * 5.5, -.51, 2.67)
			elif a.clock < a.entry + a.exit and !a.connected:
				walk = .48
				if a.state in ["Lance Strike", "Rocket Knee", "Comet Heel"]:
					walk = 2.53
			elif a.connected and a.state == "Rocket Knee":
				walk = -1.52
			elif (
				a.connected
				and a.state in ["Jab", "Cross", "Lance Strike"]
				and arm_range(a, 1.96) > arm_range(b, 1.96) + .17
			):
				# Angle off after landing a straight to preserve the reach advantage.
				walk = clampf((d - 1.96 * a.height) * 3., -1.64, 0.)
				circle = .92 * a.orbit
			if a.grabbed and a.state == "Throw":
				circle = a.side * 1.6
		elif a.state == "Step":
			var pocket = arm_range(a, 1.715)
			walk = clampf((d - pocket) * 4.3, -1.62, 2.25)
			circle = .71 * a.orbit
		elif a.state == "Circle":
			walk = clampf((d - 2.21) * 2.5, -1.21, .68)
			circle = 1.38 * a.orbit
		elif a.state == "Retreat":
			walk = -1.52 if d < 2.41 else 0.
			circle = .87 * a.orbit
		elif a.state == "Slip":
			circle = .91 * a.side
		if !moving or a.clock < a.entry or a.clock > a.entry + a.exit:
			tracking = true
	# A torque-limited turn settles onto the line to the opponent. Keep
	# the existing commitment window during the actual strike.
	var error = angle_difference(a.yaw, atan2(dir.x, dir.z))
	var turn = clampf(error * 13., -4.85, 4.85)
	a.turn_rate = move_toward(a.turn_rate, turn, dt * 42. * 135. / a.mass) if tracking else 0.
	a.yaw += a.turn_rate * dt
	var desired = (
		(dir * walk + dir.cross(Y) * circle) * (.55 + a.stats[1] * .006) * (1. if a.parts[5] > 0 else .57)
	)
	# Brake before the octagon edge and keep the tangential component.
	# External impulses still resolve against the physical wall in constrain().
	if a.pos.length_squared() > 2.7 * 2.7:
		for j in 8:
			var angle = j * PI * .25
			var normal = Vector3(sin(angle), 0, cos(angle))
			var approach = smoothstep(2.81, 3.31, a.pos.dot(normal))
			desired -= normal * maxf(0., desired.dot(normal)) * approach
	var accel = (6.1 if busy else 16.8) * (135. / a.mass)
	if a.air == 0:
		var force = ((desired - a.vel) * 14.).limit_length(accel)
		a.drive = a.drive.move_toward(force, dt * accel * 14.)
		a.vel += a.drive * dt
	else:
		a.drive = Vector3.ZERO
	a.pos += a.vel * dt
	a.guard = move_toward(a.guard, 1. if !busy and a.state == "Block" else 0., dt * 6.86)
	a.slip = move_toward(
		a.slip, a.side if !busy and a.state == "Slip" else 0., dt * (6.9 if a.kit[1] == 1 else 5.77)
	)


func constrain():
	var a = fighters[0]
	var b = fighters[1]
	var delta = b.pos - a.pos
	var d = delta.length()
	var dir = delta.normalized() if d > .0001 else Vector3.RIGHT
	var grapple = a.state in GRABS or b.state in GRABS
	var min_gap = 1.207 if grapple else 1.598
	for actor in fighters:
		if actor.state == "Rocket Knee":
			var entry = smoothstep(.03, actor.entry, actor.clock)
			var release = smoothstep(actor.entry + actor.exit, actor.duration, actor.clock)
			min_gap = minf(min_gap, 1.598 - .52 * entry * (1. - release))
	# A clinch pulls both centers of mass together until the grip releases.
	if (
		(a.grabbed and b.held > 0 and a.state == "Clinch")
		or (b.grabbed and a.held > 0 and b.state == "Clinch")
	):
		var pull = maxf(0., d - 1.23) * .24 * dir / (a.mass + b.mass)
		a.pos += pull * b.mass
		b.pos -= pull * a.mass
	var inv_mass = 1. / a.mass + 1. / b.mass
	if d < min_gap:
		var c = dir * (min_gap - d) / inv_mass
		a.pos -= c / a.mass
		b.pos += c / b.mass
		var impulse = maxf(0., (a.vel - b.vel).dot(dir)) / inv_mass
		a.vel -= dir * impulse / a.mass
		b.vel += dir * impulse / b.mass
	for body in fighters:
		for j in 8:
			var angle = j * PI * .25
			var normal = Vector3(sin(angle), 0, cos(angle))
			var depth = body.pos.dot(normal) - 3.36
			if depth > 0:
				body.pos -= depth * normal
				body.vel -= 1.23 * maxf(0., body.vel.dot(normal)) * normal


func collision(i, dt):
	var a = fighters[i]
	var b = fighters[1 - i]
	if !MOVES.has(a.state) or a.connected or a.held > 0 or b.down > .175 or b.air > .04:
		return []
	if a.clock < a.entry or a.clock > a.entry + a.exit + .001:
		return []
	var k = 9 if a.side == 1 else 0
	var indices = [k + 7]
	if a.state in GRABS:
		indices = [7, 16]
	elif a.state == "Rocket Knee":
		indices = [k + 9]
	elif a.state in KICKS:
		indices = [k + 11, k + 10]
	return Rig.contact(a, b, indices, dt)


func impact(i, hit):
	var a = fighters[i]
	var b = fighters[1 - i]
	var m = MOVES[a.state]
	var zone = hit[0]
	var p = hit[1]
	var n = hit[2]
	var speed = minf(13., hit[3])
	var grab = a.state in GRABS
	var block = zone in [3, 4] and b.guard > .37 and !grab
	a.connected = true
	a.strike_stop = smoothstep(a.entry, a.entry + a.exit, a.clock) if !grab else 1.
	# Normal impulse of two masses with small restitution. Support, arm
	# leverage and the active assembly determine effective striking mass.
	var drive = a.mass * m[5] * (.59 + a.stats[0] * .0055)
	drive *= 1.16 if a.effect >= 0 and a.kit[2] == 0 else 1.
	drive *= 1.1 if a.kit[3] == 0 and a.state == "Hook" else 1.
	if a.kit[1] == 0 and a.state in ["Hook", "Cross", "Uppercut"]:
		drive *= 1.09
	if a.broken[4] >= 0 and hit[5] == 7 + 9 * a.broken[4]:
		drive *= .64
	drive *= .75 + .25 * a.balance
	var impulse = (1. + .13) * speed / (1. / drive + 1. / b.mass)
	var push = (n + (b.pos - a.pos).normalized() * .51).slide(Y).normalized()
	var absorb = .25 if block else 1.
	if block and b.kit[3] == 2:
		absorb = .14
	if block and a.state == "Pile Driver":
		absorb = .91
	var damage = clampf(.012 * impulse * sqrt(speed) * 2.31, 1., 27.) * (1.31 - b.stats[2] * .0044)
	if a.is_counter:
		damage *= 1.18
	if a.state == "Arc Flash":
		b.energy = maxf(0., b.energy - (12. if block else 27.))
		b.shock = .56
	if a.state == "Quake Stomp":
		b.balance = maxf(0., b.balance - .48)
	if grab:
		a.grabbed = true
		b.held = .403
		b.energy = maxf(0., b.energy - 13)
		damage = 5. if a.state == "Clinch" else 13. * a.mass / b.mass
		impulse = 58. if a.state == "Clinch" else 144.
	if block:
		b.energy = maxf(0., b.energy - 6.)
		b.counter = .51
	if zone in [3, 4] and !block:
		damage *= .775
	if b.parts[zone] <= 0:
		damage *= 1.22
	damage *= absorb * .84
	if b.kit[2] == 2:
		impulse *= .9
	if a.state == "Comet Heel":
		impulse *= 1.24
	var recoil = minf(3.47, impulse / b.mass) * (.38 if block else 1.)
	b.vel += push * recoil
	a.vel -= push * minf(1., impulse * .27 / a.mass)
	var arm = p - b.pos - Y * 1.13
	b.spin_vel += clampf(arm.cross(n * impulse).y / (b.mass * .15), -5., 5.)
	b.balance = maxf(
		0., b.balance - recoil * (.115 + .122 * absf(arm.y)) * (1.52 if b.state in KICKS else 1.)
	)
	a.hits += int(!block)
	a.chain = mini(3, a.chain + 1)
	b.parts[zone] -= damage * (1.32 if zone in [3, 4] else 1.61)
	if b.parts[zone] <= 0 and b.broken[zone] < 0:
		b.broken[zone] = maxi(0, b.vol[3][hit[4]])
	b.hp = maxf(0., b.hp - damage * (1.21 if zone == 0 else .964))
	a.momentum = minf(1., a.momentum + .23)
	b.momentum = maxf(0., b.momentum - .46)
	b.impact = minf(1., damage * .055)
	var knocked = a.state == "Throw" or b.hp <= 0 or (b.balance < .11 and !block and damage > 5.5)
	if knocked:
		b.knocks += 1
		b.rest = 1.47
		b.down_time = 0.
		b.fall_speed = .78 + recoil * .35
		b.throws = float(a.state == "Throw")
		b.vy = 2.98 if b.throws else 0.
		b.stun = 1.746
		transition(b, "Down", 1.77)
		b.energy = minf(100., b.energy + 21.)
	elif !block and (grab or damage > 12.):
		b.stun = .16
		transition(b, "Stagger", .233)
	var label = (
		"BLOCK"
		if block
		else (
			"THROW"
			if a.state == "Throw"
			else "KNOCKDOWN" if knocked else "COUNTER" if a.is_counter else a.state.to_upper()
		)
	)
	events.append(["hit", i, label, zone, damage, knocked, p, a.effect, impulse, a.state, hit[4], -n])
	if b.hp <= 0:
		result = i
		cause = "KNOCKOUT"


func tick(dt):
	events.clear()
	clock += dt
	if result == -1:
		seconds += dt
	for i in 2:
		motion(i, dt)
	constrain()
	for a in fighters:
		Rig.plant(a, dt, a.state in KICKS)
		a.prev = a.vol
		a.pose = sample(a)
		a.vol = Rig.shapes(a)
	if result != -1:
		return
	# Test both swings against the same snapshot. Within a tick the
	# earlier contact can interrupt the later one. Only true ties use a draw.
	var hits = [collision(0, dt), collision(1, dt)]
	if hits[0].is_empty() and hits[1].is_empty():
		pass
	elif hits[0].is_empty():
		impact(1, hits[1])
	elif hits[1].is_empty():
		impact(0, hits[0])
	else:
		var first = rand.randi() % 2 if hits[0][6] == hits[1][6] else int(hits[1][6] < hits[0][6])
		impact(first, hits[first])
		if result == -1 and MOVES.has(fighters[1 - first].state):
			impact(1 - first, hits[1 - first])
	if seconds >= 90:
		result = 0 if fighters[0].hp > fighters[1].hp else 1
		cause = "DECISION"


func frame():
	var out = []
	for a in fighters:
		out.append(
			[
				a.pos + Y * a.air,
				a.yaw,
				a.pose,
				a.parts.duplicate(),
				a.broken.duplicate(),
				clock,
				a.hp,
				a.energy
			]
		)
	return out
