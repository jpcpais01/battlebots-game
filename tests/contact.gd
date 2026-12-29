extends SceneTree
const Bout = preload("res://bout.gd")
const Rig = preload("res://rig.gd")
const Spec = preload("res://spec.gd")
const DT = 1. / 60.


func _init():
	assert(check_late_contact())
	for maker in Spec.FACTORIES:
		for side in 2:
			check_fitted_housing(maker, side)
	# One frame of motion crosses both a raised forearm and a head.
	# The forearm must intercept it, regardless of iteration order.
	assert(is_equal_approx(Rig.sweep(Vector3(2, 0, 0), Vector3(-4, 0, 0), .5), .375))
	assert(is_inf(Rig.sweep(Vector3(2, .51, 0), Vector3(-4, 0, 0), .5)))
	assert(is_inf(Rig.sweep(Vector3(.45, 0, 0), Vector3(1, 0, 0), .5)))
	var fist = {"prev": [[Vector3.ZERO]], "vol": [[Vector3(4, 0, 0)], [.25]]}
	var target = {
		"prev": [[Vector3(3, 0, 0), Vector3(2, 0, 0)]],
		"vol": [[Vector3(3, 0, 0), Vector3(1, 0, 0)], [.25, .25], [0, 3]]
	}
	var hit = Rig.contact(fist, target, [0], DT)
	assert(hit[0] == 3 and is_equal_approx(hit[6], .3))
	assert(is_equal_approx(hit[1].x, 1.45) and is_equal_approx(hit[3], 300.))
	target.vol[1][1] = 0.
	assert(Rig.contact(fist, target, [0], DT)[0] == 0)
	target.vol[0][0] = Vector3(8, 0, 0)
	assert(Rig.contact(fist, target, [0], DT).is_empty())

	var match1 = Bout.new([Spec.standard, Spec.standard], 42)
	var a = match1.fighters[0]
	var b = match1.fighters[1]
	var feet = a.feet.duplicate()
	a.pos.x += .04
	Rig.plant(a, DT)
	assert(a.feet == feet)
	# Lock both roots apart to check that timing alone cannot cause a hit.
	match1.attack(0, "Piston Punch")
	for t in 36:
		a.clock = t * DT
		a.prev = a.vol
		a.pose = match1.sample(a)
		a.vol = Rig.shapes(a)
		assert(match1.collision(0, DT).is_empty())
	assert(b.hp == 155. and !a.connected)
	a.broken[3] = 0
	a.broken[5] = 1
	var radii = Rig.shapes(a)[1]
	for index in [4, 5, 6, 7, 18, 19, 20]:
		assert(radii[index] == 0.)
	for index in [9, 10, 11, 13, 14, 15, 16]:
		assert(radii[index] > 0.)
	# Bodies separate in inverse mass proportion without changing their net momentum.
	a.pos = Vector3.ZERO
	b.pos = Vector3.RIGHT
	a.mass = 130.
	b.mass = 100.
	a.vel = Vector3.RIGHT
	b.vel = Vector3.LEFT
	match1.constrain()
	assert(a.pos.distance_to(b.pos) > 1.59)
	assert(is_equal_approx((a.mass * a.vel + b.mass * b.vel).x, 30.))
	assert(a.vel.is_equal_approx(b.vel))
	for index in 13:
		if index == Spec.FLARE_FX:
			continue  # tests/solar_flare.gd covers the flame volume.
		check_special(index)
	print("Swept contact, misses, planted feet, detached limbs, momentum and all 12 melee drives passed.")
	quit()


func check_late_contact():
	# Swing time is the end of the command, and the actual metal can
	# keep travelling. A late graze requires outbound momentum. A
	# retracting glove can't score even when the target moves onto it.
	for moving in [true, false]:
		var sim = Bout.new([[0, 0, 1, 0, 5, 0], Spec.standard], 37)
		var a = sim.fighters[0]
		var b = sim.fighters[1]
		sim.attack(0, "Crosscut")
		a.launch = Vector3.RIGHT
		a.clock = a.entry + a.exit + .013
		var k = sim.striking_slot(a)
		var radius = a.vol[1][k] + b.vol[1][0]
		var at = b.vol[0][0] - a.launch * radius
		# Isolate the helmet. Use fresh arrays to leave the cached
		# layout and previous frame intact.
		b.vol = b.vol.duplicate(true)
		b.prev = b.prev.duplicate(true)
		for slot in range(1, 21):
			b.vol[1][slot] = 0.
		a.vol = a.vol.duplicate(true)
		a.vol[0][k] = at + a.launch * .024
		a.prev[0][k] = at - a.launch * (.049 if moving else -.059)
		if !moving:
			b.prev[0][0] += a.launch * .111
		sim.coast(a, b, DT)
		var hit = sim.collision(0, DT)
		assert(moving == !hit.is_empty())
		assert((a.coast > 0.) == moving)
		if moving:
			assert(hit[4] == 0 and hit[5] == k and hit[6] > .5)
			sim.transition(a, "Hold", .3)
			assert(a.coast == 0.)
	return true


func check_fitted_housing(maker, side):
	var kit = [maker, 1, 0, maker, 3, 5]
	var sim = Bout.new([kit, Spec.standard], 37)
	var a = sim.fighters[0]
	var length = .499 * Spec.arm_scale[maker]
	var k = side * 8
	sim.attack(0, "Lance Strike")
	a.side = side * 2 - 1
	for extension in [0., .34, .57, .81, 1.]:
		a.clock = a.entry + a.exit * extension
		a.pose = sim.sample(a)
		var p = a.pose
		var tip = p[k + 2] + Basis.from_euler(p[k + 3]).z * (.063 + p.ram)
		var elbow = p[k + 1]
		# A grazing target moves inward and across the striking line.
		var target = p[k] + (tip - p[k]).rotated(Vector3.UP, .073 * a.side) * .918
		Rig.seat_contact(a, side, target)
		var plate = Rig.shapes(a)[0][7 + 9 * side]
		var world = a.pos + Basis(Vector3.UP, a.yaw) * target * a.height
		assert(world.distance_to(plate) < .001)
		assert(absf(p[k + 1].distance_to(p[k]) - length) < .0001)
		assert(absf(p[k + 2].distance_to(p[k + 1]) - length) < .0001)
		assert(p[k + 1].distance_to(elbow) < .28)


func check_special(index):
	var j = Spec.FX_OWNER[index]
	var slot = 4 if index in Spec.HAND_FX else 5
	var sim = Bout.new([[j, j, j, j, j, j], [0, 2, 2, 1, 0, 2]], 1)
	for i in 2:
		var actor = sim.fighters[i]
		actor.pos.x = -.83 if !i else .83
		actor.feet.clear()
		sim.transition(actor, "Block", 2.)
	sim.tick(DT)
	var move = Spec.models[slot][j]
	sim.attack(0, move)
	var attacker = sim.fighters[0]
	assert(attacker.effect == index and attacker.cool[slot - 4] > 4.)
	var count = 0
	for tick in 78:
		sim.tick(DT)
		for event in sim.events:
			if event[0] != "hit" or event[1] != 0 or event[9] != move:
				continue
			assert(event[6].is_finite() and event[8] > 0. and event[7] == index)
			count += 1
	assert(count == 1, move + " expected exactly one physical contact, got " + str(count))
