extends SceneTree
const Bout = preload("res://bout.gd")
const Rig = preload("res://rig.gd")
const Spec = preload("res://spec.gd")
const DT = 1. / 60.


func _init():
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
