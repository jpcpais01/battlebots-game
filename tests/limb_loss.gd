extends SceneTree
# Missing pieces keep array indices for replay, but contribute neither a
# contact nor a lever arm. Exercise each side and a mixed set of sockets.
const Bout = preload("res://bout.gd")
const Rig = Bout.Rig
const Integrity = Bout.Integrity
const DT = 1. / 60.
const KITS = preload("res://tests/footwork.gd").KITS


func lose(a, zone, side):
	Integrity.wear_part(a, zone, side, 30., true)
	a.vol = Rig.shapes(a)


func empty_space(kit, side):
	var sim = Bout.new([KITS[0], kit], 245)
	var a = sim.fighters[0]
	var b = sim.fighters[1]
	var k = side * 9
	var old = sim.frame()[1]
	var knee = b.vol[0][9+k]
	var axis = Basis(Vector3.UP, b.yaw).z
	var probe = {"prev": [[knee + axis * .48]], "vol": [[knee - axis * .48], [.061]]}
	assert(Rig.contact(probe, b, [0], DT)[0] == 5)
	var elbow = b.vol[0][5+k]
	var outside = Basis(Vector3.UP, b.yaw).x * (2 * side - 1)
	var cross = {"prev": [[elbow + outside * .46]], "vol": [[elbow], [.03]]}
	var hit = Rig.contact(cross, b, [0], DT)
	assert(hit and hit[0] in [3, 4])
	lose(b, 5, side)
	lose(b, 3, side)
	assert(Rig.contact(probe, b, [0], DT).is_empty())
	assert(Rig.contact(cross, b, [0], DT).is_empty())
	assert(sim.can_execute(b, "Piston Punch", 1-side))
	assert(!sim.can_execute(b, "Piston Punch", side))
	for slot in range(4, 12):
		assert(b.vol[1][k+slot] == 0.)
		assert(b.vol[1][9-k+slot] > 0.)
	for zone in [3, 4, 5]:
		assert(sim.target_slot(b, zone) == [4, 7, 9][zone-3] + 9-k)
		assert(Integrity.condition(b, zone, side) == 0.)
	# An old prediction cannot damage or push a fighter after separation.
	sim.attack(0, "Low kick")
	sim.impact(0, [5, knee, axis, 9., 9+k, 20, .5], DT)
	assert(!a.connected and b.hp == 155. and b.vel == Vector3.ZERO)
	var offset = Rig.mass_offset(b, b.vol)
	for slot in range(4, 12):
		b.vol[0][k+slot] += Vector3(3., 9., 0.)
	assert(Rig.mass_offset(b, b.vol) == offset)
	assert(old[4][3] < 0 and old[4][5] < 0 and old[8][side+4] == 1.)
	lose(b, 4, 1-side)
	assert(!sim.working_fist(b) and sim.target_slot(b, 4) == 2)
	assert(b.vol[2][16-k] == 3 and b.vol[1][16-k] < .06)
	for move in Bout.KICKS + Bout.GRABS + ["Solar Flare", "Piston Punch"]:
		sim.attack(1, move)
		assert(b.strikes == 0)
	sim.attack(1, "Jab")
	assert(int(b.side > 0) != side and sim.can_execute(b, "Jab", 1-side))


func gait(kit, side):
	var sim = Bout.new([kit, KITS[0]], 78)
	var a = sim.fighters[0]
	lose(a, 5, side)
	var boot = 1 - side
	var hops = 0
	var landings = 0
	var peak = 0.
	var max_span = 0.
	for i in 145:
		var old = a.feet[boot]
		var step = a.step
		var carry = a.vel
		var goal = Vector3.RIGHT if i < 54 else Vector3.LEFT if i < 99 else Vector3.ZERO
		sim.traction(a, goal, false, DT)
		if step == boot:
			assert(a.vel == carry and a.drive == Vector3.ZERO)
		a.pos += a.vel * DT
		a.limp = minf(1., a.limp + DT * 5.2)
		Rig.plant(a, DT)
		a.pose = sim.sample(a, DT)
		a.vol = Rig.shapes(a)
		assert(a.step != side)
		var k = boot * 8
		var ankle = a.pos + Basis(Vector3.UP, a.yaw) * a.pose[k+6] * a.height
		max_span = maxf(max_span, a.pose[k+4].distance_to(a.pose[k+6]) / Bout.Spec.leg_scale[kit[5]])
		assert(ankle.distance_to(a.feet[boot]) < .001)
		if step < 0:
			assert(ankle.distance_to(old) < .001)
			hops += int(a.step >= 0)
		elif a.step < 0:
			assert(a.sink_speed > 0. and is_equal_approx(a.feet[boot].y, .125*a.height))
			landings += 1
		else:
			peak = maxf(peak, a.transfer.y * a.height)
			var x = a.phase
			assert(absf(a.transfer.y*a.height - 4.905*a.step_time*a.step_time*x*(1.-x)) < .0001)
	assert(hops >= 3 and landings >= 3 and peak > .019 and max_span < 1.195)
	assert(a.step < 0 and a.vel.length() < .1)


func low_kick(condition: float):
	var sim = Bout.new([[0, 2, 0, 3, 2, 0], KITS[1]], 1)
	for i in 2:
		var actor = sim.fighters[i]
		actor.pos.x = (i - .5) * 1.85
		actor.feet.clear()
		sim.transition(actor, "Block", .8)
	sim.tick(DT)
	var b = sim.fighters[1]
	# Repeat a clean contact with the same fall and rupture rolls
	# (.892, .015). Only the worn joint should shear.
	sim.outcomes.seed = 23
	b.mounts[4] = condition
	b.mounts[5] = condition
	b.parts[5] = b.durability[5] * condition
	sim.attack(0, "Low kick")
	for i in 45:
		sim.tick(DT)
		for event in sim.events:
			if event[0] == "hit" and event[1] == 0:
				assert(event[3] == 5 and event[9] == "Low kick")
				return sim
	assert(false, "Missed the stationary shin")


func live_loss():
	# The bot must still be able to defend, recover its footing and
	# attack with the surviving arm after an actual low kick.
	var sound = low_kick(1.).fighters[1]
	assert(sound.broken[5] < 0 and sound.parts[5] < sound.durability[5])
	var mass = sound.mass
	var sim = low_kick(.025)
	var b = sim.fighters[1]
	assert(b.broken[5] == 0 and b.vol[1][9] == 0.)
	var attacked = false
	var airborne = false
	for i in 420:
		sim.tick(DT)
		assert(b.mass == mass - Bout.Spec.MASS[5][b.kit[5]] * .5 and b.broken[5] == 0)
		for slot in [8, 9, 10, 11]:
			assert(b.vol[1][slot] == 0.)
		assert(b.state not in Bout.KICKS and b.state not in Bout.GRABS)
		airborne = airborne or b.step == 1
		# Allow the fighter to step out and return with the fitted
		# gauntlet as well as an ordinary punch. Check the real link.
		if b.state in Bout.PUNCHES or b.state == "Arc Flash":
			assert(sim.striking_slot(b) == 7 + 9 * int(b.side > 0))
			if b.clock >= b.entry and b.clock - DT < b.entry:
				attacked = b.step < 0 and b.preload_time <= 0.
		if attacked and airborne:
			break
	assert(attacked and airborne)


func one_leg_returns():
	# Check actual extension in live exchanges. The bot can start a load
	# in the last part of a descent but needs support to drive the hand.
	var builds = preload("res://tests/guard_clearance.gd").KITS
	var trials = 0
	var returned = 0
	var strokes = 0
	var posts = 0
	for n in builds.size() * 2:
		var sim = Bout.new([builds[(n * 5 + 4) % builds.size()], builds[n % builds.size()]], 665 + n)
		var b = sim.fighters[1]
		var side = n / builds.size()
		for i in 2:
			var actor = sim.fighters[i]
			actor.pos.x = (i - .5) * 1.85
			actor.feet.clear()
			sim.transition(actor, "Hold", .36)
		sim.tick(DT)
		lose(b, 5, side)
		b.balance = .69
		b.unsteady = 1.
		b.hop_wait = 0.
		b.step = -1
		b.sink_speed += 1.2
		b.mass_offset = Rig.mass_offset(b, b.vol)
		b.mass_rate = Vector3.ZERO
		sim.transition(b, "Stagger", .32)
		var answered = false
		for tick in 365:
			sim.tick(DT)
			if b.down > 0. or sim.result >= 0:
				break
			if b.state not in Bout.MOVES:
				continue
			assert(b.state not in Bout.KICKS and b.state not in Bout.GRABS)
			if b.clock >= b.entry and b.clock - DT < b.entry:
				assert(b.step < 0 and b.preload_time <= 0.)
				assert(b.pose[6 + 8 * (1 - side)].y < .14)
				if b.zone == 4:
					assert(b.state == "Jab" and b.aim_side in [0, 1])
					posts += 1
				strokes += 1
				answered = true
		returned += int(answered)
		trials += 1
	print(returned, "/", trials, " returned fire, ", strokes, " grounded strokes, ", posts, " hand checks")
	assert(returned >= 15 and strokes >= 28 and posts > 0)


func check_mass():
	# Every arm can take every glove. A glove that broke first must
	# never leave the frame a second time with its parent arm.
	for arm in Bout.Spec.FACTORIES:
		for fist in Bout.Spec.GLOVES:
			var kit = [0, 3, 5, arm, fist, 1]
			var sim = Bout.new([kit, kit], 90)
			var a = sim.fighters[0]
			var b = sim.fighters[1]
			var start = a.mass
			lose(a, 3, 0)
			lose(b, 4, 1)
			lose(b, 3, 1)
			assert(a.mass == b.mass and a.mass < start)
			assert((start - a.mass) * 2. == Bout.Spec.MASS[3][arm] + Bout.Spec.MASS[4][fist])
	print("PASS all 42 arm and glove weights, simultaneous and sequential loss")


func _init():
	check_mass()
	live_loss()
	one_leg_returns()
	for kit in KITS:
		for side in 2:
			empty_space(kit, side)
			gait(kit, side)
	print("PASS 12 mirrored kits, open strike lanes, target selection, bare cuffs, planted boot, ballistic hops and braking")
	quit()
