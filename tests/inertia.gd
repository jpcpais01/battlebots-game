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


func _initialize():
	if !(check_support() and check_commit() and check_openings()):
		quit(1)
		return
	print("PASS support, inertia, committed strike line and independent approaches")
	quit()
