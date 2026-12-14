extends RefCounted
# Optional rule set. All decisions, drives and collision sweeps run on
# Bout's fixed clock. Renderers only consume snapshots of this state.
const Rig = preload("res://rig.gd")
const Y = Vector3.UP
const WING = 0
const POD = 1
const SHIFT = 2
const TINT = ["56eaff", "ff9945", "ae97ff"]
const COST = [22., 15., 11.]
const COOL = [6.8, 5.3, 3.8]
const RADIUS = 8.3
var rng = RandomNumberGenerator.new()
var shots = []
var serial = 0
var boost: Array


func _init(seed_value, focus):
	rng.seed = seed_value ^ 0x54a75
	boost = [focus, rng.randi_range(0, 2)]


func equip(a, i):
	a.pos.x = 3.48 * (i * 2 - 1)
	a.sky = {
		"boost": boost[i], "ready": [0., 0., 0.], "next": rng.randf_range(.15, .41),
		"power": 0., "charge": 0., "blur": 0., "lift": 0., "vy": 0.,
		"fly": false, "strafe": Vector3.ZERO, "side": 1, "bank": 0.,
		"read": -1, "dive": false, "sent": false,
		"burn": 0., "bank_goal": 0., "airtime": 0.
	}


func available(a, kind, now):
	if a.sky.ready[kind] > now or a.energy < COST[kind] + 4. or a.shock > .1:
		return false
	if kind == SHIFT:
		return a.broken[5] < 0 and a.parts[5] > 0.
	if kind == POD:
		return a.parts[1] > 0. and a.broken[3] < 0
	return a.parts[2] > 0. and a.balance > .25


func fire_drive(sim, i, kind, dir, gap):
	var a = sim.fighters[i]
	var s = a.sky
	s.ready[kind] = sim.clock + COOL[kind] * (.64 if kind == s.boost else 1.)
	a.energy -= COST[kind]
	s.next = sim.clock + .56
	a.chain = 0
	a.is_counter = false
	var side = dir.cross(Y)
	var bias = side.dot(a.pos)
	s.side = -signf(bias) if absf(bias) > 1.65 else (-1 if rng.randf() < .5 else 1)
	s.bank_goal = s.side
	if kind == WING:
		s.fly = true
		s.airtime = 0.
		s.vy = 0.
		s.sent = false
		s.dive = gap > 3.8 or a.pos.length() > 4.6 or rng.randf() < .36
		s.strafe = side * s.side
		s.burn = rng.randf_range(.39, .55) + (.105 if kind == s.boost else 0.)
		# Only landing, a hit or the descent strike releases flight.
		sim.transition(a, "Launch", 2.5)
	elif kind == POD:
		s.sent = false
		sim.transition(a, "Volley", .68)
	else:
		# Commit to a free flank. A burst near the rim bends back in.
		var retreat = -.86 if gap < 2.64 else .23
		s.strafe = (side * s.side + dir * retreat - a.pos * .083).normalized()
		sim.transition(a, "Veer", .43)
	sim.events.append(["sky", i, kind, a.pos + Y * 1.28])


func think(sim, i, gap):
	var a = sim.fighters[i]
	var b = sim.fighters[1-i]
	var s = a.sky
	if sim.count or sim.finishing or sim.grip >= 0 or sim.result >= 0 or a.rest > 0. or b.rest > 0.:
		return false
	if a.stun > 0. or a.down > 0. or b.down > 0. or s.fly or a.held:
		return false
	var dir = (b.pos - a.pos).normalized()
	var active = i == 0 and sim.seconds < sim.until
	var offense = 1.2 if active and sim.advice == "Attack" else 1.
	var defense = 1.18 if active and sim.advice == "Defend" else 1.
	# Recognize the flash after a sensor delay. One read per launch,
	# and only a free bot can commit to the escape.
	for bolt in shots:
		if bolt.owner == i or s.read == bolt.id or bolt.age < [.103, .075, .144, .095][a.kit[0]]:
			continue
		s.read = bolt.id
		if (bolt.pos-a.pos).dot(bolt.velocity) > 0.:
			continue
		var roll = rng.randf()
		if available(a, SHIFT, sim.clock) and roll < .48 * defense:
			fire_drive(sim, i, SHIFT, dir, gap)
			return true
		if roll < .84 * defense:
			sim.transition(a, "Block", .46)
			return true
	# Leave time to resolve a shot or land under gravity before the bell.
	if sim.seconds > 88.25 or sim.clock < s.next or a.chain in [1, 2]:
		return false
	s.next = sim.clock + rng.randf_range(.19, .37)
	var pursuit = b.sky.fly and b.sky.airtime > .19
	var incoming = b.state in sim.MOVES and b.clock < b.entry and gap < 2.62
	if incoming and b.clock > .074 and available(a, SHIFT, sim.clock) and rng.randf() < .38 * defense:
		fire_drive(sim, i, SHIFT, dir, gap)
	elif gap > 2.76 and available(a, POD, sim.clock) and rng.randf() < (.84 if pursuit else .48) * offense:
		fire_drive(sim, i, POD, dir, gap)
	elif sim.seconds < 87.5 and !b.sky.fly and available(a, WING, sim.clock) and rng.randf() < (.49 if gap > 3.1 else .27 if gap < 2.24 else .14):
		fire_drive(sim, i, WING, dir, gap)
	elif gap < 2.3 and a.energy > 32. and available(a, SHIFT, sim.clock) and rng.randf() < .19 * defense:
		fire_drive(sim, i, SHIFT, dir, gap)
	elif pursuit and b.air > 1.05:
		sim.transition(a, "Angle", .24)
	else:
		return false
	return true


func advance(sim, dt):
	for i in 2:
		var a = sim.fighters[i]
		var b = sim.fighters[1-i]
		var s = a.sky
		var gap = a.pos.distance_to(b.pos)
		if a.state in ["Idle","Step","Circle","Retreat","Angle","Hold"] and a.clock < a.duration:
			think(sim, i, gap)
		var pulse = 0.
		var charge = 0.
		var blur = 0.
		if a.state == "Veer" and !sim.count:
			blur = sin(PI * clampf(a.clock/.43,0.,1.))
			var surge = 7.6 if s.boost == SHIFT else 6.7
			a.vel = a.vel.move_toward(s.strafe * surge * blur, dt * 48.)
			a.counter = .39
		if a.state == "Volley" and (a.parts[1] <= 0. or a.broken[3] >= 0):
			# A broken mount during wind-up cancels the pending launch.
			sim.transition(a, "Stagger", .24)
		if a.state == "Volley":
			charge = 1. - smoothstep(.29,.48,a.clock)
			if a.clock >= .27 and !s.sent and !sim.count and !sim.finishing:
				launch(sim, i)
		if s.fly:
			s.airtime += dt
			var t = s.airtime
			var powered = a.state == "Launch" and !sim.count and !sim.finishing and a.parts[2] > 0. and sim.result < 0
			var dir = (b.pos-a.pos).normalized()
			if powered and t > .12 and t < s.burn:
				pulse = 1.
				var accel = 34. if t < .32 else 10.1
				s.vy += accel * dt * clampf(135. / a.mass, .86, 1.14)
			if t > .12 or !powered:
				s.vy -= 9.81 * dt
				a.air = maxf(0., a.air + s.vy * dt)
			if powered and a.air > 0.:
				var dive = t > s.burn or s.dive
				var closing = clampf((gap - 1.85)*3., -2., 6.4) if dive else -3.4
				var wish = dir * closing + s.strafe * (1.13 if dive else 3.68)
				if a.pos.length() > 4.9:
					wish -= a.pos.normalized() * 3.1
				a.vel = a.vel.move_toward(wish, dt * 19.)
				a.turn_rate = lerpf(a.turn_rate, clampf(angle_difference(a.yaw,atan2(dir.x,dir.z))*8.,-3.,3.),.19)
				if t > .32 and !s.sent and gap > 2.32 and available(a,POD,sim.clock):
					charge = 1.
					if t > .54:
						s.ready[POD] = sim.clock + COOL[POD] * (.64 if s.boost == POD else 1.)
						a.energy -= COST[POD]
						launch(sim,i)
				# Read the remaining drop time once on descent. A
				# committed glove must still intersect a live plate.
				if s.vy < -1. and a.energy > 13. and !b.sky.fly and !b.held and b.rest <= 0.:
					var remaining = (s.vy + sqrt(s.vy*s.vy + 19.62*a.air))/9.81
					var projected = gap + (b.vel-a.vel).dot(dir)*remaining
					if remaining < .30 and projected < 2.28 and gap < 2.92:
						var move = "Hook" if gap < 1.94 and b.guard > .43 else "Cross"
						if sim.can_execute(a,move):
							sim.attack(i,move,true)
			if a.air <= 0. and (t > .12 or !powered):
				s.fly = false
				a.sink_speed = minf(3.2, absf(s.vy)*.47)
				a.balance = maxf(.18, a.balance - .09)
				if a.state == "Launch":
					sim.transition(a, "Hold", .116)
					if powered and gap < 2.37:
						a.counter = .39
				sim.events.append(["sky", i, 3, a.pos])
		s.power = move_toward(s.power,maxf(pulse, .5*s.lift),dt*6.8)
		s.charge = move_toward(s.charge,charge,dt*6.)
		s.blur = blur
		s.lift = smoothstep(0.,.75,a.air) if s.fly else 0.
		s.bank = lerpf(s.bank, s.bank_goal*(blur + s.lift*.63), 1.-exp(-dt*12.))


func pose(a,p):
	var s = a.sky
	p.load = p.get("load",0.) - .023*s.blur + .05*s.charge
	if s.fly:
		p.load += .165 * sin(PI*minf(1.,s.airtime/.18))
		p.guard = maxf(p.guard,.42*s.lift)
	p.lean.x += s.bank*.14
	p.lean.z += s.lift*(.11 if s.dive else -.08)
	p.twist += s.bank*.37 + s.side*s.charge*.19


func tuck(a, pose):
	var s = a.sky
	if s.lift <= 0. and s.blur <= 0.:
		return
	for j in 2:
		var k = 4 + 8*j
		var side = j*2-1
		var lead = side == s.side
		var target = pose[k] + Vector3(side*.24,-.58 if lead else -.81,.25 if lead else -.42)
		var end = pose[k+2].lerp(target,s.lift)
		if s.blur > 0.:
			var drift = Basis(Y,-a.yaw)*s.strafe
			var hover = pose[k] + Vector3(.195*side,-.84 if lead else -.92,.18*side) - drift*.26
			end = end.lerp(hover,s.blur)
		pose[k+1] = Rig.joint(pose[k], end, Vector3(side*.32,0.,1.), .595 * Rig.Spec.leg_scale[a.kit[5]])
		pose[k+2] = end
		pose[k+3].x += s.lift * (.39 if lead else .78) + .19*s.blur


func launch(sim,i):
	var a = sim.fighters[i]
	var b = sim.fighters[1-i]
	var s = a.sky
	s.sent = true
	serial += 1
	a.strikes += 1
	var root = Transform3D(Basis(Y,a.yaw),a.pos+Y*a.air)
	var local = a.pose.hip * a.pose.chest * Vector3(.43*s.side,.57,-.16)
	var start = root * (local*a.height)
	var goal = b.vol[0][1] + b.vel.limit_length(2.6) * .19
	goal.y += rng.randf_range(-.21,.28)
	var span = clampf(start.distance_to(goal) / 11.6, .32, .91)
	var loft = Y * rng.randf_range(.38,.86) + Basis(Y,a.yaw).x * s.side * .42
	var bolt = {"owner":i, "age":0., "id":serial, "pos":start, "velocity":Vector3.ZERO,
		"from":start, "to":goal, "arc":loft, "span":span, "trace":PackedVector3Array([start])}
	shots.append(bolt)
	a.vel -= (goal-start).normalized().slide(Y)*.49
	sim.events.append(["sky", i, 4, start])


func sweep(sim,dt):
	for index in range(shots.size()-1,-1,-1):
		var shot = shots[index]
		if sim.count or sim.finishing or sim.result >= 0 or sim.grip >= 0:
			shots.remove_at(index)
			continue
		var i = shot.owner
		var b = sim.fighters[1-i]
		var old = shot.pos
		shot.age += dt
		var u = shot.age/shot.span
		shot.pos = shot.from.lerp(shot.to,u) + shot.arc*(4.*u*(1.-u))
		var step = shot.pos-old
		shot.velocity = step/dt
		shot.trace.append(shot.pos)
		if shot.trace.size() > 15:
			shot.trace.remove_at(0)
		var best = INF
		var hit = []
		for j in b.vol[1].size():
			if b.vol[1][j] <= 0.:
				continue
			var delta = b.vol[0][j]-b.prev[0][j]
			var off = b.prev[0][j]-old
			var relative = step-delta
			var t = Rig.sweep(off,-relative,b.vol[1][j]+.093)
			if t >= best:
				continue
			var n = (off-relative*t).normalized()
			var point = b.prev[0][j]+delta*t-n*b.vol[1][j]
			best = t
			hit = [b.vol[2][j],point,n,clampf(relative.dot(n)/dt,5.,12.),j,1,t]
		if hit:
			sim.impact(i,hit,dt,false,shot.velocity)
			shots.remove_at(index)
		elif shot.pos.y <= .04 or u > 1.46:
			sim.events.append(["sky",i,5,shot.pos])
			shots.remove_at(index)


func snapshot(sim):
	var data = []
	for a in sim.fighters:
		var s = a.sky
		data.append(Vector4(s.power,s.charge,s.blur,s.lift))
	for shot in shots:
		data.append([shot.id,shot.owner,shot.trace.duplicate()])
	return data
