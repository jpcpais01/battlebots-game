extends SceneTree
const Bout = preload("res://bout.gd")
const Rig = Bout.Rig
const KITS = preload("res://tests/footwork.gd").KITS
const DT = 1. / 60.


func check_support():
	var sim = Bout.new([KITS[0], KITS[0]], 17)
	var a = sim.fighters[0]
	var b = sim.fighters[1]
	# Same mass and intent, opposite support legs relative to travel.
	for f in [a, b]:
		f.step = 0
		f.phase = .5
		for i in 8:
			sim.traction(f, Vector3.RIGHT * 3., false, DT)
	assert(a.vel.x > b.vel.x and b.vel.x > 0.)
	var carry = a.vel
	a.broken[5] = 1
	sim.traction(a, Vector3.LEFT, false, DT)
	assert(a.vel == carry and a.drive == Vector3.ZERO)
	Rig.balance(a, DT)
	assert(a.lag.x < 0.)
	# An impulse coasts while the chassis loads its brake.
	a.broken[5] = -1
	a.step = -1
	sim.traction(a, Vector3.LEFT, false, DT)
	assert(a.vel.x > 0. and a.vel.x < carry.x)
	return true


func check_commit():
	var sim = Bout.new([KITS[0], KITS[2]], 42)
	var a = sim.fighters[0]
	var b = sim.fighters[1]
	sim.transition(b, "Block", 2.)
	sim.attack(0, "Cross")
	for tick in 32:
		sim.tick(DT)
		if a.stroke != Vector3.ZERO:
			break
	assert(a.stroke.length() > 1. and !a.motor.is_empty())
	var line = a.stroke
	var hand = a.motor.pos
	b.vel = Vector3.BACK * 2.
	for i in 6:
		sim.tick(DT)
		assert(a.stroke == line and absf(a.launch.z) < .001)
		assert(a.motor.velocity.length() <= 14.001)
		assert(Rig.shapes(a)[0] == a.vol[0])
	assert(b.pos.z > .1 and a.motor.pos.distance_to(hand) > .25)
	assert(!a.connected)
	return true


func check_openings():
	var together = 0
	for n in 24:
		@warning_ignore("integer_division")
		var pair = [KITS[n % 6], KITS[(n + 1 + n / 6) % 6]]
		var sim = Bout.new(pair, 711 + n)
		for tick in 20:
			sim.tick(DT)
		together += int(sim.fighters[0].vel.z * sim.fighters[1].vel.z > 0.)
	assert(together > 3 and together < 21)
	print("Same lateral direction at 1/3 second ", together, "/24")
	return true


# Hold the opponent still after delivering an identical off-axis impulse.
# A light check should load the knees without a step. A heavy one should
# displace the stance without teleporting either knee or boot.
func check_reaction(kit, speed, direction):
	var sim = Bout.new([KITS[2], kit], 21)
	var a = sim.fighters[0]
	var b = sim.fighters[1]
	sim.attack(0, "Cross")
	a.clock = a.entry + a.exit * .6
	sim.transition(b, "Block", 2.)
	var normal = Vector3(1., 0., direction * .7).normalized()
	var contact = b.vol[0][1] - normal * b.vol[1][1]
	var before = a.mass * a.vel + b.mass * b.vel
	sim.impact(0, [1, contact, normal, speed, 1, 16, .5], DT)
	assert((a.mass * a.vel + b.mass * b.vel).distance_to(before) < .001)
	sim.transition(a, "Block", 2.)
	var previous = b.vol[0]
	var stepped = false
	var flex = 0.
	for tick in 30:
		sim.tick(DT)
		stepped = stepped or b.step >= 0
		flex = maxf(flex, b.sink)
		for slot in [9, 11, 18, 20]:
			assert(b.vol[0][slot].distance_to(previous[slot]) < .12)
		previous = b.vol[0]
	assert(b.reach_back.length() < .015)
	if speed < 3.:
		assert(!stepped and flex > 0. and flex < .015)
	else:
		assert(stepped and flex > .025 and flex < .1)
	return true


func sag(kit, hz):
	var a = Bout.new([kit, KITS[0]], 21).fighters[0]
	a.sink_speed = 2.8
	for i in int(hz * .2):
		Rig.balance(a, 1. / hz)
	return a.sink


func check_suspension():
	for kit in KITS:
		var reference = sag(kit, 60)
		for hz in [30, 120]:
			assert(absf(sag(kit, hz) - reference) < .00001)
		for speed in [2., 11.]:
			for direction in [-1, 1]:
				if !check_reaction(kit, speed, direction):
					return false
	assert(sag(KITS[2], 60) > sag(KITS[1], 60))
	return true


func _initialize():
	if !(check_support() and check_commit() and check_openings() and check_suspension()):
		quit(1)
		return
	print("PASS support, inertia, catch steps, suspension, committed strike line and independent approaches")
	quit()
