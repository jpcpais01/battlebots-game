extends RefCounted
# Combat advances at a fixed timestep, independently of display or replay rate.
const Spec = preload("res://spec.gd")
# preparation, extension, recovery, energy, range, base damage, lateral arc, dip
const MOVES = {
	"Jab": [.155, .118, .24, 7, 1.56, 6., 0., 0.],
	"Cross": [.27, .14, .33, 12, 1.66, 11., 0., .04],
	"Hook": [.29, .17, .34, 13, 1.42, 13., .58, 0.],
	"Uppercut": [.31, .16, .41, 16, 1.46, 16., .08, .56],
	"Low kick": [.26, .19, .38, 16, 1.72, 12., .35, 0.],
	"High kick": [.41, .226, .49, 23, 1.84, 20., .55, 0.],
	"Clinch": [.24, .21, .67, 19, 1.38, 5., 0., 0.],
	"Throw": [.37, .26, .56, 25, 1.34, 18., 0., 0.],
}
const TARGET_HEIGHT = [2.19, 1.76, 1.39, 1.72, 1.74, .61]
var fighters = []
var seconds = 0.
var result = -1
var cause = ""
var events = []
var advice = ""
var until = 0.
var knockouts = 0
var finish_at = 0.
var rand = RandomNumberGenerator.new()


func _init(pair, game_seed):
	rand.seed = game_seed
	for i in 2:
		var s = Spec.stats(pair[i])
		fighters.append(
			{
				"stats": s,
				"pos": Vector3(-1.61 if !i else 1.61, 0, 0),
				"yaw": PI * .5 if !i else -PI * .5,
				"hp": 155.,
				"energy": 100.,
				"parts": [64., 78., 56., 51., 45., 54.],
				"height": s[5] / 192.,
				"reach": [1., .96, 1.02, 1.12][pair[i][3]] * (1. + (s[3] - 65) * .0019),
				"state": "Step",
				"clock": .0,
				"duration": .4,
				"side": -1,
				"zone": 0,
				"connected": false,
				"stun": 0.,
				"down": 0.,
				"walk": .0,
				"guard": .0,
				"slip": .0,
				"chain": 0,
				"momentum": 0.,
				"knocks": 0,
				"hits": 0,
				"last": -1,
				"counter": 0.,
				"orbit": 1.,
				"strikes": 0,
				"impact": .0,
				"rest": 0.,
				"throws": 0.,
				"miss": false,
				"held": 0.
			}
		)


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
		if roll <= 0:
			return key
	return actions.keys().back()


func choice(i, d):
	var a = fighters[i]
	var b = fighters[1 - i]
	var s = a.stats
	var active = i == 0 and seconds < until
	var attack = 1.22 if active and advice == "Attack" else 1.
	var defense = 1.27 if active and advice == "Defend" else 1.
	var threat = MOVES.has(b.state) and !b.connected
	var pressure = a.momentum * .1 + (.1 if b.energy < 24 else 0.)
	var vulnerable = .07 if a.hp < 40 and b.hp > a.hp else 0.
	attack += pressure
	defense += vulnerable
	var chance = .15 + (.42 if threat else .0) + (.21 if a.energy < 23 else .0)
	var option = "Step"
	var length = rand.randf_range(.18, .44)
	if d < 2.1 and (a.energy < 10 or rand.randf() < chance * defense / attack and a.counter <= 0):
		option = pick({"Block": s[2] * .74, "Slip": s[1] * .61, "Retreat": 94 if a.energy < 30 else 24})
		length = rand.randf_range(.4, .69)
		if option == "Slip":
			a.side = rand.randi_range(0, 1) * 2 - 1
		a.chain = 0
	elif (
		d < maxf(1.63, 1.79 * a.height * a.reach)
		and b.down < .18
		and b.hp > 0
		and rand.randf() < (.81 + .09 * a.chain) * attack
	):
		var close = d < 1.66
		var fast = s[1] / 68.
		var strength = s[0] / 75.
		var mobility = 0. if a.parts[5] <= 0 else 1.
		var pool = {
			"Jab": 18 * fast,
			"Cross": (15 + 9 * a.chain) * strength,
			"Hook": 19 * strength if close else 4.,
			"Uppercut": 13 * strength if close else 1.,
			"Low kick": 12 * mobility,
			"High kick": (4 if close else 15) * mobility,
			"Clinch": 11 if close else 0,
			"Throw": 11 * s[4] / 130. if close else 0
		}
		if a.parts[3] <= 0 or a.parts[4] <= 0:
			pool["Clinch"] = 0
			pool["Throw"] = 0
		if b.guard > .3:
			pool["Low kick"] *= 1.47
			pool["Clinch"] *= 1.36
		if b.slip != 0:
			pool["Hook"] *= 1.4
		if b.last == 0:
			pool["Low kick"] *= 1.33
		option = pick(pool)
		if MOVES[option][3] > a.energy:
			option = "Jab"
		var move = MOVES[option]
		a.side = -a.side if a.parts[3] > 0 and a.parts[4] > 0 else 1
		if option.ends_with("kick") and a.parts[5] <= 0:
			a.side = 1
		var zones = [34., 27., 12., 11., 7., 9.]
		if active and advice == "Head":
			zones[0] *= 1.42
		var weights = {}
		for j in 6:
			weights[j] = zones[j] * (1.51 if b.parts[j] < 25 else 1.)
			if b.parts[j] <= 0:
				weights[j] = 0.
		a.zone = pick(weights)
		if option == "Low kick":
			a.zone = 5
		elif option in ["High kick", "Uppercut"]:
			a.zone = 0
		elif option in ["Throw", "Clinch"]:
			a.zone = 1
		elif a.zone == 5:
			a.zone = 2
		a.last = a.zone
		a.strikes += 1
		a.energy = maxf(0., a.energy - move[3])
		length = (move[0] + move[1] + move[2]) * clampf(1.34 - s[1] * .0045, .83, 1.13)
		if a.counter > 0:
			length *= .81
		events.append(["wind", i, option])
	else:
		a.chain = 0
		if d < 1.47:
			option = "Retreat"
		if rand.randf() < .31:
			a.orbit *= -1.
	a.clock = 0.
	a.state = option
	a.duration = length
	a.connected = false


func impact(i, d, axis):
	var a = fighters[i]
	var b = fighters[1 - i]
	var move = MOVES[a.state]
	var grab = a.state in ["Clinch", "Throw"]
	var zone = a.zone
	var reach = move[4] * a.height * (1. if a.state.ends_with("kick") else a.reach)
	if b.down > .21 or b.hp <= 0 or d > reach + .17 or (abs(b.slip) > .43 and zone == 0 and !grab):
		b.counter = .54
		a.chain = 0
		return
	var block = b.guard > .46 and !grab and zone != 5
	if block:
		zone = 4 if rand.randf() > .5 else 3
		b.energy = maxf(0, b.energy - 5.)
		b.counter = .51
	var damage = move[5] * (.64 + a.stats[0] * .005) * rand.randf_range(.84, 1.18)
	damage *= 1.33 - b.stats[2] * .0045
	if a.counter > 0:
		damage *= 1.25
	if a.parts[5] <= 0:
		damage *= .81
	damage *= 1. + a.momentum * .12
	damage *= 1.13 if b.parts[zone] <= 0 else 1.
	if block:
		damage *= .25
	a.hits += int(!block)
	a.chain = mini(3, a.chain + 1)
	b.parts[zone] -= damage * (1.9 if zone > 2 else 1.62)
	b.hp = maxf(0., b.hp - damage * (1.17 if zone == 0 else .92))
	a.momentum = clampf(a.momentum + .23, 0, 1)
	b.momentum = maxf(0, b.momentum - .46)
	b.impact = minf(1., damage * .075)
	var knocked = (
		a.state == "Throw"
		or (damage > 13 and rand.randf() < .19 + (.21 if b.energy < 20 else 0.))
		or b.hp == 0
	)
	if a.state == "Clinch":
		b.held = .5
		b.energy = maxf(0, b.energy - 14)
	if knocked:
		b.knocks += 1
		b.rest = 1.49
		b.throws = 1. if a.state == "Throw" else 0.
		b.stun = 1.78
		b.state = "Down"
		b.clock = 0.
		b.duration = 1.77
		b.energy += 21.
		knockouts += 1
	elif !block and (grab or rand.randf() < damage * .039):
		b.stun = .19
		b.state = "Stagger"
		b.clock = .0
		b.duration = .22
	if !grab or knocked:
		b.pos = (b.pos + axis * minf(.224, damage * .014)).limit_length(3.21)
	var label = (
		"BLOCK"
		if block
		else (
			"THROW"
			if a.state == "Throw"
			else "KNOCKDOWN" if knocked else "COUNTER" if a.counter > 0 else a.state.to_upper()
		)
	)
	events.append(["hit", i, label, zone, damage, knocked])
	if b.hp <= 0:
		result = i
		cause = "KNOCKOUT"


func tick(dt):
	events.clear()
	if result != -1:
		return
	seconds += dt
	var delta = fighters[1].pos - fighters[0].pos
	var d = delta.length()
	var axis = delta.normalized()
	var first = rand.randi() % 2
	for turn in 2:
		var i = (first + turn) % 2
		var a = fighters[i]
		var b = fighters[1 - i]
		var dir = axis if !i else -axis
		a.yaw = atan2(dir.x, dir.z)
		a.clock += dt
		a.counter = maxf(0, a.counter - dt)
		a.stun = maxf(0, a.stun - dt)
		a.held = maxf(0, a.held - dt)
		a.rest = maxf(0, a.rest - dt)
		a.momentum = maxf(0, a.momentum - dt * .17)
		a.down = move_toward(a.down, 1 if a.rest > .39 else 0, dt * 2.85)
		a.impact = move_toward(a.impact, 0, dt * 3.1)
		if a.stun > 0 or a.held > 0:
			continue
		var attacking = MOVES.has(a.state)
		a.energy = minf(100., a.energy + dt * (4. if attacking else 13.5) * (1. if a.parts[2] > 0 else .71))
		if (
			a.clock >= a.duration
			or (
				attacking
				and a.connected
				and a.chain in [1, 2]
				and a.energy > 20
				and a.clock > a.duration * .74
				and rand.randf() < .1
			)
		):
			choice(i, d)
			attacking = MOVES.has(a.state)
		var walk = 0.
		var circle = 0.
		if attacking:
			var move = MOVES[a.state]
			var k = a.clock / a.duration
			var contact = (move[0] + move[1]) / (move[0] + move[1] + move[2])
			if k < contact:
				walk = clampf((d - move[4] + .072) * 5., 0., 1.42)
			elif !a.connected:
				a.connected = true
				impact(i, d, dir)
				if result != -1:
					return
		elif a.state == "Step":
			walk = clampf((d - (1.46 if b.down < .1 else 2.2)) * 3.9, -1.34, 2.01)
			circle = .92 * a.orbit
		elif a.state == "Retreat":
			walk = -.99 if d < 2.2 else 0.
			circle = .64 * a.orbit
		elif a.state == "Slip":
			circle = .64 * a.side
		var speed = (.58 + a.stats[1] * .006) * (1. if a.parts[5] > 0 else .7)
		a.pos = (a.pos + (dir * walk + dir.cross(Vector3.UP) * circle) * dt * speed).limit_length(3.23)
		var gap = 1.235 if a.state in ["Clinch", "Throw"] or b.state in ["Clinch", "Throw"] else 1.435
		if d < gap:
			a.pos = (a.pos - dir * (gap - d) * .53).limit_length(3.23)
		a.walk = move_toward(a.walk, minf(1, abs(walk) * .74 + abs(circle) * .39), dt * 6.)
		a.guard = move_toward(a.guard, 1 if a.state == "Block" else 0, dt * 6.)
		a.slip = move_toward(a.slip, a.side if a.state == "Slip" else 0, dt * 6.)
	if seconds >= 90:
		result = 0 if fighters[0].hp > fighters[1].hp else 1
		cause = "DECISION"


func frame():
	var out = []
	for i in 2:
		var a = fighters[i]
		var b = fighters[1 - i]
		var state = {
			"side": a.side,
			"guard": a.guard,
			"down": a.down,
			"slip": a.slip,
			"walk": a.walk,
			"recoil": a.impact,
			"limp": 1. if a.parts[5] <= 0 else 0.
		}
		var pos = a.pos
		state.toss = 0.
		if a.state == "Down" and a.throws > 0:
			state.toss = sin(minf(1, a.clock / .46) * PI)
			pos += Vector3.UP * state.toss * .59
		if MOVES.has(a.state):
			var move = MOVES[a.state]
			var t = a.clock / a.duration * (move[0] + move[1] + move[2])
			var contact = move[0] + move[1]
			state.wind = smoothstep(.0, move[0], t) * (1. - smoothstep(move[0], contact, t))
			var hit = smoothstep(move[0], contact, t) * (1. - smoothstep(contact, contact + move[2] * .87, t))
			if a.state in ["Throw", "Clinch"]:
				state.grab = (
					hit
					if a.state == "Throw"
					else (
						smoothstep(move[0], contact, t)
						* (1. - smoothstep(contact + .3, contact + move[2], t))
					)
				)
				state.haul = (
					sin(PI * smoothstep(contact - .1, contact + .31, t)) if a.state == "Throw" else 0.
				)
			elif a.state.ends_with("kick"):
				state.kick = hit
				state.high = 1. if a.state == "High kick" else 0.
			else:
				state.hit = hit
				state.arc = move[6]
				state.dip = move[7]
			state.target = (
				Vector3(
					a.side * .22 if a.zone >= 3 else 0,
					TARGET_HEIGHT[a.zone] * b.height,
					a.pos.distance_to(b.pos) - .263
				)
				/ a.height
			)
		out.append([pos, a.yaw, state, a.parts.duplicate()])
	return out
