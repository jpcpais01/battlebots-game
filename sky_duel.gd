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
const COOL = [8.6, 6.7, 4.2]
const RADIUS = 8.3
var rng = RandomNumberGenerator.new()
var shots = []
var serial = 0
var wakes = []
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
		"burn": 0., "airtime": 0., "pitch": 0., "land": 0.,
		"commit": false, "attack": "", "salvo": 0., "read_dive": false,
		"arc": 0., "skim": 0., "wake": [PackedVector3Array(),PackedVector3Array()], "thrust": Vector3.ZERO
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
	if kind == WING:
		s.fly = true
		s.airtime = 0.
		s.vy = 0.
		s.sent = false
		s.dive = a.energy > 14. and (gap > 4.4 or a.pos.length() > 4.6 or rng.randf() < .67)
		s.commit = false
		s.attack = ""
		s.arc = rng.randf_range(.8, 1.18)
		sim.fighters[1-i].sky.read_dive = false
		s.strafe = side * s.side
		s.burn = rng.randf_range(.43, .56) + (.055 if kind == s.boost else 0.)
		# Only landing, a hit or the descent strike releases flight.
		sim.transition(a, "Launch", 3.2)
	elif kind == POD:
		s.sent = false
		sim.transition(a, "Volley", .84)
	else:
		# Commit to a free flank. A burst near the rim bends back in.
		var retreat = -.71 if gap < 2.64 else .12
		s.strafe = (side * s.side + dir * retreat - a.pos * .083).normalized()
		sim.transition(a, "Veer", .51)
	sim.events.append(["sky", i, kind, a.pos + Y * 1.28])


func think(sim, i, gap):
	var a = sim.fighters[i]
	var b = sim.fighters[1-i]
	var s = a.sky
	if sim.count or sim.finishing or sim.grip >= 0 or sim.result >= 0 or a.rest > 0. or b.rest > 0.:
		return false
	if s.land > .14 or a.stun > 0. or a.down > 0. or b.down > 0. or s.fly or a.held:
		return false
	var dir = (b.pos - a.pos).normalized()
	var active = i == 0 and sim.seconds < sim.until
	var offense = 1.2 if active and sim.advice == "Attack" else 1.
	var defense = 1.18 if active and sim.advice == "Defend" else 1.
	# Recognize the flash after a sensor delay. One read per launch,
	# and only a free bot can commit to the escape.
	for bolt in shots:
		if bolt.owner == i or s.read >= bolt.id or bolt.age < [.103, .075, .144, .095, 0., .112, .081][a.kit[0]]:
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
	if b.sky.fly and b.sky.commit and !s.read_dive and b.air < 2.8 and b.sky.vy < -1.5:
		s.read_dive = true
		var react = rng.randf()
		if react < .31 * defense and available(a, SHIFT, sim.clock):
			fire_drive(sim, i, SHIFT, dir, gap)
			return true
		if react < .67 * defense:
			sim.transition(a,"Block",.49)
			return true
	if b.sky.fly and b.air > 1.16 and a.clock >= a.duration and sim.clock < s.next:
		# Keep tracking a target above punching range between decisions.
		sim.transition(a,"Angle",.19)
		return true
	if sim.seconds > 88. or sim.clock < s.next or a.chain in [1, 2]:
		return false
	s.next = sim.clock + rng.randf_range(.19, .37)
	var pursuit = b.sky.fly and b.sky.airtime > .19
	var incoming = b.state in sim.MOVES and b.clock < b.entry and gap < 2.62
	if incoming and b.clock > .074 and available(a, SHIFT, sim.clock) and rng.randf() < .38 * defense:
		fire_drive(sim, i, SHIFT, dir, gap)
	elif gap > 3.28 and available(a, POD, sim.clock) and rng.randf() < (.73 if pursuit else .36) * offense:
		fire_drive(sim, i, POD, dir, gap)
	elif pursuit and sim.seconds < 86.8 and b.sky.airtime < .81 and a.energy > 45. and available(a,WING,sim.clock) and (s.boost == WING or !available(a,POD,sim.clock)) and rng.randf() < .32*defense:
		# Counter-launch on the opposite bank, fire across the gap, then
		# descend outside the diving lane instead of mirroring the attack.
		fire_drive(sim,i,WING,dir,gap)
		s.dive = false
		s.side = b.sky.side
		s.burn = minf(.482,s.burn)
	elif sim.seconds < 86.8 and !b.sky.fly and available(a, WING, sim.clock) and rng.randf() < (.49 if gap > 3.1 else .27 if gap < 2.24 else .14):
		fire_drive(sim, i, WING, dir, gap)
	elif gap < 2.3 and a.energy > 32. and available(a, SHIFT, sim.clock) and rng.randf() < .19 * defense:
		fire_drive(sim, i, SHIFT, dir, gap)
	elif pursuit and b.air > .82:
		sim.transition(a, "Angle", .24)
	else:
		return false
	return true


func advance(sim, dt):
	for k in range(wakes.size()-1,-1,-1):
		if sim.clock - wakes[k][0] > .72:
			wakes.remove_at(k)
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
			# First compress, then fire hard and coast into the exit stance.
			blur = smoothstep(.015,.112,a.clock)*(1.-smoothstep(.24,.51,a.clock))
			var surge = 8.6 if s.boost == SHIFT else 7.3
			a.vel = a.vel.move_toward(s.strafe * surge * blur, dt * (69. if a.clock < .2 else 31.))
			a.counter = .39
		if a.state == "Volley" and (a.parts[1] <= 0. or a.broken[3] >= 0):
			# A broken mount during wind-up cancels the pending launch.
			sim.transition(a, "Stagger", .24)
		if a.state == "Volley":
			charge = smoothstep(0.,.26,a.clock) * (1.-smoothstep(.37,.59,a.clock))
			if a.clock >= .32 and !s.sent and !sim.count and !sim.finishing:
				launch(sim, i)
		if s.salvo > 0.:
			s.salvo -= dt
			if a.state not in ["Volley","Launch"] or sim.count or sim.finishing or sim.result >= 0 or a.parts[1] <= 0. or a.broken[3] >= 0:
				s.salvo = 0.
			elif s.salvo <= 0.:
				launch(sim, i, true)
		# On the deck, recover grip progressively. The boots and chassis
		# skid together until the tread can safely take a planted step.
		if a.down == 0. and !s.fly and (s.land > 0. or (a.state != "Veer" and a.vel.length_squared() > 10.89)):
			var over = maxf(0.,a.vel.length()-1.85)
			a.vel = a.vel.move_toward(Vector3.ZERO,minf(over,dt*18.6*clampf(135./a.mass,.82,1.14)))
			pulse = minf(.64,over*.18) if s.land > 0. else 0.
		s.land = maxf(0.,s.land-dt)
		var prev = a.vel
		if s.fly:
			pulse = fly(sim,i,a,b,s,dt,gap)
			if s.fly and !s.sent and s.airtime > .34 and a.state == "Launch" and available(a,POD,sim.clock):
				if b.sky.fly or !s.dive or (gap > 4.2 and a.energy > 36. and s.boost == POD):
					charge = 1.
					if s.airtime > .62 and gap > 2.72:
						s.ready[POD] = sim.clock + COOL[POD] * (.64 if s.boost == POD else 1.)
						a.energy -= COST[POD]
						launch(sim,i)
		s.power = move_toward(s.power,pulse,dt*9.)
		s.charge = move_toward(s.charge,charge,dt*7.)
		s.blur = blur
		s.lift = smoothstep(.015,.91,a.air) if s.fly else 0.
		var local = Basis(Y,-a.yaw)*a.vel
		var lean = clampf(local.z*.103,-.42,.84)*s.lift + .23*blur
		s.pitch = lerpf(s.pitch,lean,1.-exp(-dt*12.))
		s.bank = lerpf(s.bank, clampf(local.x*.115,-.59,.59)*(blur+s.lift),1.-exp(-dt*13.))
		var thrust = (a.vel-prev).limit_length(dt*22.) / dt
		s.thrust = s.thrust.lerp(thrust/25.,1.-exp(-dt*15.))


# Climb on a bank, then either break away to fire or roll into one
# committed intercept. Only the initial run can steer toward the opponent.
func fly(sim,i,a,b,s,dt,gap):
	s.airtime += dt
	var t = s.airtime
	var powered = a.state == "Launch" and !sim.count and !sim.finishing and a.parts[2] > 0. and sim.result < 0 and t < 2.79
	var pulse = 0.
	var dir = (b.pos-a.pos).normalized()
	var weight = clampf(135./a.mass,.89,1.1)
	if t < .18 and powered:
		return smoothstep(.09,.18,t)*.72
	if powered and t < s.burn:
		var thrust = 35.5 if t < .385 else 12.6
		s.vy += thrust * dt * weight
		pulse = 1.
	s.vy -= 9.81 * dt
	if powered and !s.commit:
		var turn = angle_difference(a.yaw,atan2(dir.x,dir.z))
		a.turn_rate = move_toward(a.turn_rate,clampf(turn*10.,-5.,5.),dt*34.)
		# Open a runway at close range. At distance carry the pilot
		# across the sightline instead of hovering directly above a guard.
		var tangent = dir.cross(Y) * s.side
		var rim = minf(4.6, sim.fence_radius - sim.Spec.APRON - .84)
		var spacing = minf(5.6 if s.dive else 6.65, rim * 1.72)
		var lateral = (3.15 if s.dive else 5.25)*s.arc
		var wish = dir*clampf((gap-spacing)*2.1,-4.75,4.2) + tangent*lateral
		if a.pos.length() > rim:
			wish -= a.pos.normalized()*clampf((a.pos.length()-rim)*4.,0.,6.)
		a.vel = a.vel.move_toward(wish,dt*20.*weight)
		if t > s.burn:
			pulse = .37
		if s.vy < 1.5 and t > s.burn and s.dive and !b.held and b.rest <= 0.:
			s.commit = true
			var coast = (s.vy + sqrt(s.vy*s.vy + 27.*a.air))/13.5
			var lead = (b.pos-a.pos + b.vel.limit_length(2.7)*coast*.69).slide(Y)
			var run = clampf((lead.length()-1.36)/maxf(.23,coast-.11),3.4,10.6)
			s.strafe = lead.normalized()*run
			sim.events.append(["sky",i,6,a.pos+Y*(1.3+a.air)])
	if s.commit and (powered or (a.state == s.attack and !a.connected)):
		# Lock the lane, including when a late dodge takes the target out of it.
		a.vel = a.vel.move_toward(s.strafe,dt*39.*weight)
		a.turn_rate = move_toward(a.turn_rate,clampf(angle_difference(a.yaw,atan2(s.strafe.x,s.strafe.z))*11.,-5.,5.),dt*44.)
		s.vy -= dt*3.69
		pulse = .89
		var left = (s.vy + sqrt(s.vy*s.vy + 27.*a.air))/13.5
		if powered and left < .405 and a.energy >= 11. and gap < 6.3 and b.air < 1.3:
			var kick = a.energy > 19. and sim.can_execute(a,"High kick") and rng.randf() < .32
			s.attack = "High kick" if kick else "Cross"
			sim.attack(i,s.attack,true)
			# Align the contact window to the fall. The sweep itself
			# decides whether anything actually intersects.
			a.entry = maxf(.115,left-.18)
			a.exit = .201
			a.duration = a.entry + a.exit + a.recover
			a.zone = 0 if b.guard < .64 else 1
			a.aim = sim.aim_at(a,b)
	elif powered and s.vy < -2. and !s.dive:
		# Brake a ranged pass, trading height for a gentle return to the deck.
		s.vy += dt * 4.6
		pulse = .65
	elif !powered:
		a.turn_rate = move_toward(a.turn_rate,0.,dt*11.)
	if s.vy < -3. and a.air < 1.03 and a.parts[2] > 0.:
		s.vy += dt * 20.
		# Vector the exhaust forward on a missed pass. Preserve the
		# incoming velocity through the active contact window.
		if a.state != s.attack or a.connected or a.clock >= a.entry+a.exit:
			a.vel = a.vel.move_toward(Vector3.ZERO,dt*15.3*weight)
		pulse = 1.
	a.air = maxf(0.,a.air + s.vy*dt)
	if a.air <= 0.:
		s.fly = false
		s.land = .43
		a.sink_speed = minf(3.2,absf(s.vy)*.57)
		a.balance = maxf(.18,a.balance-.09)
		if a.state == "Launch":
			sim.transition(a,"Hold",.22)
		sim.events.append(["sky",i,3,a.pos])
		burst(sim,a.pos+Y*.05,Y,0)
		return 0.
	return pulse


func pose(a,p):
	var s = a.sky
	var spring = sin(PI*clampf(1.-s.land/.43,0.,1.))
	p.load = p.get("load",0.) + .135*spring + .083*s.charge + .106*s.blur
	if s.fly:
		p.load += .222*sin(PI*minf(1.,s.airtime/.18))
		p.guard = maxf(p.guard,.27*s.lift)
	p.lean.x += s.bank*.73
	p.lean.z += s.pitch*.93+.17*spring
	p.twist += s.bank*.55 + s.side*s.charge*.29


func tuck(a, pose):
	var s = a.sky
	var lift = s.lift
	if lift <= 0. and s.blur <= 0.:
		return
	var arm = Rig.Spec.arm_scale[a.kit[3]]*.499
	var drift = Basis(Y,-a.yaw)*a.vel
	var dive = smoothstep(.09,.67,s.pitch)*lift
	var folded = lift * (1.-.53*dive)
	var sway = clampf(drift.x*.075,-.48,.48)
	for j in 2:
		var k = 8*j
		var side = j*2-1
		var lead = side == s.side
		# Open the non-striking arm for balance. Keep the attacking
		# chain on its regular motor and swept collision path.
		if a.state == "Launch" or a.state == "Veer":
			var sail = Vector3(side*(.35+.32*absf(sway)), -.48 if lead else -.24, .36 if lead else -.39)
			sail.z -= dive*.43 + s.blur*.34
			var hand = pose[k+2].lerp(pose[k]+sail.limit_length(arm*1.95),maxf(lift,s.blur))
			pose[k+1] = Rig.joint(pose[k],hand,Vector3(side*.66,-.67,-.39),arm)
			pose[k+2] = hand
			pose[k+3] = Rig.seat_wrist(pose[k+1],hand,pose[k+3],.28)
		if a.state == "High kick" and side == a.side:
			continue
		k += 4
		var reach = Rig.Spec.leg_scale[a.kit[5]]*.595
		var leg = Vector3(side*.18-sway,-.46 if lead else -.83,.23 if lead else -.57)
		leg = leg.lerp(Vector3(side*.16,-.37 if lead else -.54,-.54 if lead else -.98),dive)
		if s.blur > 0.:
			leg = Vector3(.21*side,-.63 if lead else -.75,.19*side) - drift*.061
		var end = pose[k+2].lerp(pose[k]+leg.limit_length(reach*1.96),maxf(lift,s.blur))
		pose[k+1] = Rig.joint(pose[k],end,Vector3(side*.31,0.,1.),reach)
		pose[k+2] = end
		pose[k+3].x += folded*(.39 if lead else .79)+dive*.66+.31*s.blur


# Immutable burst data is shared across the short replay history.
func burst(sim,point,normal,kind,trace=PackedVector3Array()):
	wakes.append([sim.clock,point,normal,kind,trace])


func launch(sim,i,second=false):
	var a = sim.fighters[i]
	var b = sim.fighters[1-i]
	var s = a.sky
	s.sent = true
	serial += 1
	a.strikes += 1
	var side = -s.side if second else s.side
	var root = Transform3D(Basis(Y,a.yaw),a.pos+Y*a.air)
	var local = a.pose.hip * a.pose.chest * Vector3(.43*side,.61,.126)
	var start = root * (local*a.height)
	var gap = start.distance_to(b.vol[0][1])
	var pair = !second and a.energy > 13. and (s.boost == POD or (gap > 5.2 and rng.randf() < .46))
	if pair:
		s.salvo = .158
		a.energy -= 7.
	var span = clampf(.13+gap/13.8,.43,.98)
	# Paint the plate at release. The second pod gets its own reading.
	# There is no target reference on the projectile after this tick.
	var goal = b.vol[0][1] + b.vel.limit_length(2.6)*span*(.46 if !second else .7)
	if b.sky.fly:
		goal.y += maxf(-b.air,clampf(b.sky.vy*span-4.9*span*span,-2.5,1.8))
	goal.y += rng.randf_range(-.23,.23)
	var lateral = Basis(Y,a.yaw).x*side
	var loft = rng.randf_range(.62,1.21) if !second else .32
	var arc = Y*loft + lateral*(1.12 if second or pair else .65)
	var bolt = {"owner":i, "age":0., "id":serial, "pos":start, "velocity":Vector3.ZERO,
		"slot":i+int(second)*2, "from":start, "to":goal, "arc":arc,
		"span":span, "trace":PackedVector3Array([start])}
	shots.append(bolt)
	a.vel -= (goal-start).normalized().slide(Y)*.48
	sim.events.append(["sky",i,4,start])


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
		# Separate the two luminous paths before they converge. Preserve
		# the exit tangent on misses and let the tracer leave the deck.
		if u <= 1.:
			var travel = u*(.61+.39*u)
			shot.pos = shot.from.lerp(shot.to,travel) + shot.arc*(4.*u*(1.-u))
		else:
			shot.pos += (shot.velocity-Y*9.81*dt)*dt
		if shot.pos.y < .045:
			shot.pos = old.lerp(shot.pos,(old.y-.045)/(old.y-shot.pos.y))
		var step = shot.pos-old
		shot.velocity = step/dt
		shot.trace.append(shot.pos)
		if shot.trace.size() > 24:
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
			shot.trace[-1] = hit[1]
			burst(sim,hit[1],-hit[2],1,shot.trace)
			sim.impact(i,hit,dt,false,shot.velocity)
			shots.remove_at(index)
		elif shot.pos.y <= .046 or u > 1.75:
			if shot.pos.y <= .046 and shot.pos.length() < sim.fence_radius:
				burst(sim,shot.pos,Y,2,shot.trace)
				sim.events.append(["sky",i,7,shot.pos])
			else:
				burst(sim,shot.pos,Y,3,shot.trace)
			sim.events.append(["sky",i,5,shot.pos])
			shots.remove_at(index)


func snapshot(sim):
	var data = []
	for a in sim.fighters:
		var s = a.sky
		data.append(Vector4(s.power,s.charge,s.blur,s.lift))
	for shot in shots:
		data.append([shot.id,shot.slot,shot.trace.duplicate()])
	return data

func atmosphere(sim):
	var data = [wakes.duplicate()]
	for a in sim.fighters:
		var s = a.sky
		# Follow the exact exhaust sockets in the recorded rig. Reprojecting
		# a single centerline after a turn detached both trails from the bot.
		var root = Transform3D(Basis(Y,a.yaw).scaled(Vector3.ONE*a.height),a.pos+Y*a.air)
		var chest = root*a.pose.hip*a.pose.chest
		for j in 2:
			var trail = s.wake[j]
			if s.fly and a.air > .06:
				trail.append(chest*Vector3((2*j-1)*.233,0.,-.416))
			elif s.blur > 0.:
				trail.append(root*a.pose[6+8*j])
			elif !trail.is_empty():
				trail.remove_at(0)
			if trail.size() > 13:
				trail.remove_at(0)
			s.wake[j] = trail
		data.append([[s.wake[0].duplicate(),s.wake[1].duplicate()],s.thrust,s.pitch,s.bank])
	return data
