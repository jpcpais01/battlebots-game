extends SceneTree
# Compare the actual sockets in two simulations. Both settle into the same
# stance, then one receives a known oblique impulse at a particular plate.
const Bout = preload("res://bout.gd")
const KITS = preload("res://tests/footwork.gd").KITS
const DT = 1. / 60.


func recoil(slot: int, state: String, speed: float, impact: Vector3, releases := false) -> float:
	var response = 0.
	for struck in [false, true]:
		var sim = Bout.new([KITS[0], KITS[1]], 22)
		var a = sim.fighters[0]
		var b = sim.fighters[1]
		for j in 2:
			var bot = sim.fighters[j]
			bot.pos.x = (j - .5) * 3.
			bot.feet.clear()
			sim.transition(bot, "Hold", 3.)
		b.side = -1
		sim.transition(b, state, .596 if state == "Check" else 3.)
		for tick in 13:
			sim.tick(DT)
		var axis = impact.normalized()
		var leg = slot in [8, 9, 10, 11]
		sim.attack(0, "Low kick" if leg else "Cross")
		a.clock = a.entry + a.exit * .65
		var point = b.vol[0][slot] - axis * b.vol[1][slot]
		var shape = [b.vol[2][slot], point, axis, speed, slot, 20 if leg else 16, .5]
		if struck:
			var start = b.vol[0][slot]
			sim.impact(0, shape, DT)
			assert(b.vol[0][slot] == start and b.down <= 0.)
		sim.transition(a, "Hold", 2.)
		var mark = b.feet[0]
		var support = b.feet[1]
		for tick in 5:
			sim.tick(DT)
			if leg and state == "Hold":
				var boot = b.pos + Basis(Vector3.UP, b.yaw) * b.pose[6] * b.height
				if struck and releases:
					assert(b.step == 0 and b.feet[1].distance_to(support) < .001)
					assert(boot.y > mark.y and (boot - mark).dot(axis) > .005)
				else:
					assert(boot.distance_to(mark) < .001)
		response += b.vol[0][slot].dot(axis) * (1. if struck else -1.)
		if struck and slot in [9, 10]:
			var drive = b.body
			assert(drive.loaded == 4)
			for tick in 80:
				drive.release(DT)
			assert(drive.loaded == 0 and drive.flex[2] == Vector3.ZERO)
			drive.absorb(b, slot, point, axis * b.mass, .5, false, false)
			assert(drive.loaded == 4)
			drive.reset()
			assert(drive.loaded == 0 and drive.kickback[2] == Vector3.ZERO)
	return response


func test_yoke():
	var sim = Bout.new([KITS[0], KITS[1]], 19)
	var a = sim.fighters[0]
	var arm = a.body
	var frame = Basis(Vector3.UP, a.yaw)
	for j in 2:
		var slot = 7 + 9 * j
		var mark = a.vol[0][slot]
		var push = -frame.z * a.mass * .94
		var reference = Vector3.ZERO
		for hz in [60, 30, 120]:
			arm.reset()
			arm.absorb(a, slot, mark, push, .35, false, false)
			assert(arm.deflection == Vector3.ZERO)
			for tick in int(hz / 10.):
				arm.release(1. / hz)
			var turn = arm.deflection
			# Whichever shoulder is driven back, lean away from
			# the shot. Twist changes sign when the glove changes.
			assert(turn.x < -.052 and turn.y * (2 * j - 1) > .022)
			if hz == 60:
				reference = turn
			else:
				assert(turn.distance_to(reference) < .00001)
			for tick in 2 * hz:
				arm.release(1. / hz)
			assert(arm.deflection == Vector3.ZERO and arm.torsion == Vector3.ZERO)
		arm.absorb(a, slot, mark, push, 1., false, false)
		for tick in 6:
			arm.release(DT)
		assert(arm.deflection.length() < reference.length())
		arm.reset()
		assert(arm.deflection == Vector3.ZERO and arm.torsion == Vector3.ZERO)
	return true


func _init():
	if !test_yoke():
		quit(1)
		return
	var axis = Vector3(1., .04, 1.63)
	var knee = recoil(9, "Hold", 7., axis, true)
	var check = recoil(9, "Check", 7., axis)
	var shin = recoil(10, "Hold", 7., axis, true)
	print("Response over five ticks (m), swept knee ", knee, " raised knee ", check, " shin ", shin)
	assert(knee > .045 and knee < .15)
	assert(check > .038 and check < .15)
	assert(shin > .023 and shin < knee)
	assert(recoil(9, "Hold", 3., axis) < knee)
	var stamp = Vector3(1., -1.6, 1.63)
	var planted = recoil(9, "Hold", 7., stamp)
	var pinned = recoil(10, "Hold", 7., stamp)
	assert(planted > .045 and planted < knee)
	assert(pinned > .023 and pinned < planted)
	var elbow = recoil(5, "Hold", 7., axis)
	var glove = recoil(7, "Block", 7., axis)
	var helmet = recoil(0, "Hold", 7., axis)
	var belt = recoil(2, "Hold", 7., axis)
	print("Elbow ", elbow, " blocked glove ", glove, " head ", helmet, " belt ", belt)
	assert(elbow > glove and elbow < .39 and glove > .03)
	assert(helmet > belt and belt > .025)
	print("PASS local compliance, boot lock, head and guard response, decay and reset")
	quit()
