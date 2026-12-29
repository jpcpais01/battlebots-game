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


func recoil_trace(hz):
	var sim = Bout.new([KITS[0], KITS[1]], 11)
	var a = sim.fighters[0]
	a.transmitted = Vector3(5., -2., 3.)
	a.spin_vel = -3.
	var trace = []
	for frame in int(hz / 2.):
		sim.recoil_step(a, 1. / hz)
		if (frame + 1) * 30 % hz == 0:
			trace.append([a.impact, a.twist])
	return trace


func check_timing():
	var reference = recoil_trace(60)
	# Both peaks come after contact. The torso is still turning as
	# the faster, local deflection begins to settle.
	assert(reference[0][0].length() < reference[2][0].length())
	assert(reference[4][0].length() < reference[2][0].length())
	assert(reference[4][1] < reference[2][1])
	for hz in [30, 120]:
		var trace = recoil_trace(hz)
		for i in trace.size():
			assert(trace[i][0].distance_to(reference[i][0]) < .00001)
			assert(absf(trace[i][1] - reference[i][1]) < .00001)
	return true


func check_leverage():
	# Change the point of application independently of the sweep.
	# Keep the normal speed and chassis masses identical.
	var centered = 0.
	for offset in [0., -.28, .28]:
		var sim = Bout.new([KITS[0], KITS[1]], 11)
		var a = sim.fighters[0]
		var b = sim.fighters[1]
		sim.attack(0, "Cross")
		a.clock = a.entry + a.exit * .65
		var center = b.vol[0][2] + Rig.mass_offset(b, b.vol)
		var point = center + Vector3(-.31, .48, offset)
		sim.impact(0, [1, point, Vector3.RIGHT, 8., 1, 16, .5], DT)
		assert((a.vel * a.mass + b.vel * b.mass).length() < .001)
		assert(a.transmitted.x < 0. and b.transmitted.x > 0.)
		if offset == 0.:
			centered = b.vel.length()
			assert(centered > 0. and absf(b.spin_vel) < .001)
		else:
			assert(b.vel.length() < centered)
			assert(b.spin_vel * offset > 0. and a.spin_vel * offset < 0.)
	return true


func check_bracing():
	var sim = Bout.new([KITS[0], KITS[1]], 17)
	var a = sim.fighters[0]
	var center = a.vol[0][2] + Rig.mass_offset(a, a.vol)
	var force = (a.feet[0] - a.feet[1]).normalized()
	var solid = sim.brace_at(a, center, force)
	a.step = 0
	var lifting = sim.brace_at(a, center, force)
	assert(solid > lifting + .4)
	assert(sim.brace_at(a, center, -force) > lifting + .4)
	a.broken[5] = 1
	assert(sim.brace_at(a, center, force) == 0.)
	return true


func check_release():
	var sim = Bout.new([KITS[1], KITS[2]], 11)
	var a = sim.fighters[0]
	var b = sim.fighters[1]
	a.pos.x = -.56
	b.pos.x = .56
	sim.clearance = b.pos.x - a.pos.x
	var old = a.pos
	sim.constrain(DT)
	assert(a.pos == old and a.vel.x < 0. and b.vel.x > 0.)
	assert((a.vel * a.mass + b.vel * b.mass).length() < .001)
	assert(a.vel.length() > b.vel.length() and a.vel.length() < .25)
	return true


func check_lane():
	var sim = Bout.new([KITS[1], KITS[0]], 11)
	var a = sim.fighters[0]
	var b = sim.fighters[1]
	var front = Vector3.RIGHT
	var toe = Bout.BodyContact.stance(a, front)
	var outside = Bout.BodyContact.stance(a, front.rotated(Vector3.UP, .62))
	assert(absf(toe - outside) > .023)
	var gap = minf(1.598, toe + Bout.BodyContact.stance(b, -front)) + .07
	for i in 2:
		var actor = sim.fighters[i]
		var shift = front * (gap * (i - .5) - actor.pos.x)
		actor.pos += shift
		for j in actor.vol[0].size():
			actor.vol[0][j] += shift
		actor.vel = Vector3(1.24 * (1 - 2 * i), 0., i - .5)
	var total = a.mass * a.vel + b.mass * b.vel
	sim.constrain(DT)
	assert(is_equal_approx(gap, a.pos.distance_to(b.pos)))
	assert(a.vel.x > 0. and a.vel.x < 1.24 and b.vel.x > -1.24 and b.vel.x < 0.)
	assert(a.vel.z == -.5 and b.vel.z == .5)
	assert((total - a.mass * a.vel - b.mass * b.vel).length() < .0001)
	return true


func check_tread(kit, j, dt):
	var sim = Bout.new([kit, KITS[1]], 91)
	var a = sim.fighters[0]
	var mark = a.feet[j]
	var anchor = a.feet[1 - j]
	var side = j * 2 - 1
	var sweep = Basis(Vector3.UP, a.yaw).x * side
	var origin = a.vol[0][j * 9 + 11]
	# Same cross-mat impulse. The downward load pins the tread.
	Rig.buckle(a, j, origin, a.mass * (sweep - 2. * Vector3.UP), false)
	assert(a.step < 0 and a.body.scuff == Vector3.ZERO)
	# A leg is never knocked free if it would leave no support.
	a.broken[5] = 1 - j
	Rig.buckle(a, j, origin, a.mass * sweep, false)
	assert(a.step < 0)
	a.broken[5] = -1
	Rig.buckle(a, j, origin, a.mass * sweep, true)
	assert(a.step < 0)
	Rig.buckle(a, j, origin, a.mass * sweep, false)
	assert(a.step == j and a.body.scuff.dot(sweep) > .5 and a.feet[j] == mark)
	var lift = 0.
	var across = 0.
	var duration = a.step_time
	for tick in ceili(duration / dt) + 1:
		Rig.plant(a, dt)
		a.pose = sim.sample(a, dt)
		assert(a.feet[1 - j].distance_to(anchor) < .001)
		var line = a.feet[j] - mark
		lift = maxf(lift, line.y)
		across = maxf(across, line.dot(sweep))
		var toe = a.pose[6 + j * 8] + Basis.from_euler(a.pose[7 + j * 8]) * Vector3(
			0., -.123, Rig.TOE[kit[5]])
		assert(toe.y >= -.001)
		if a.step < 0:
			break
	assert(a.body.scuff == Vector3.ZERO and a.step == -1)
	assert(absf(a.feet[j].y - mark.y) < .001 and lift > .06 and across > .058)
	return true


func _initialize():
	for kit in KITS:
		for j in 2:
			for fps in [30., 60., 120.]:
				if !check_tread(kit, j, 1. / fps):
					quit(1)
					return
	print("PASS tread release, pinned and missing supports, clearance and landing at 30/60/120 Hz")
	if !(check_support() and check_commit() and check_openings() and check_suspension()
		and check_timing() and check_leverage() and check_bracing() and check_release() and check_lane()):
		quit(1)
		return
	print("PASS support, inertia, catch steps, suspension, committed strike line and independent approaches")
	print("PASS directional bracing, paired recoil, leverage, release and response at 30/60/120 Hz")
	quit()
