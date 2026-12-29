extends SceneTree
# Measure final world-space joints after the sweep and contact response.
# The same seeds also exercise early links, interruptions and knockdowns.
const Bout = preload("res://bout.gd")
const KITS = preload("res://tests/footwork.gd").KITS
const DT = 1. / 60.


func check_transport():
	var body = Bout.Articulation.new()
	var pose = {}
	var last = Vector3.ZERO
	var last_cuff = Basis.IDENTITY
	for tick in 61:
		var y = Vector3.RIGHT.rotated(Vector3.BACK, (tick - 30) * .03)
		# An elbow plane reversal must not invert the glove or change
		# the center line of its extending ram.
		pose[3] = Vector3(.012 * tick, -.005 * tick, PI if tick > 22 else 0.)
		pose[11] = Vector3.ZERO
		var line = Basis.from_euler(pose[3]).z
		for k in body.LINKS:
			pose[k] = -k * y
			pose[k + 1] = -(k + 1) * y
		body.orient(pose, DT)
		var x = pose[16]
		var cuff = Basis.from_euler(pose[3])
		assert(absf(x.dot(y)) < .00001 and x.is_normalized())
		assert(cuff.z.distance_to(line) < .00001)
		if tick:
			assert(last.angle_to(x) < .1)
			assert(last_cuff.x.angle_to(cuff.x) < .18)
		last_cuff = cuff
		last = x
	return true


func check_transfer():
	var sim = Bout.new([KITS[0], KITS[1]], 12)
	var a = sim.fighters[0]
	sim.attack(0, "Cross")
	for tick in 14:
		sim.tick(DT)
	var velocity = a.body.belt.velocity
	assert(velocity.length() > .1)
	var old = a.pose.duplicate()
	sim.transition(a, "Stagger", .32)
	assert(a.body.belt.velocity == velocity)
	sim.tick(DT)
	assert(a.body.belt.velocity.distance_to(velocity) <= 184. * a.body.response * DT + .001)
	# Replay sampling must leave the live drives and stored axes untouched.
	var v = a.body.belt.velocity
	var sample = old.duplicate()
	Bout.Rig.mix_pose(sample, a.pose, .5)
	assert(v == a.body.belt.velocity and sample[16] != old[16])
	return true


func _init():
	if !check_transport() or !check_transfer():
		quit(1)
		return
	var spikes = [0, 0, 0, 0]
	var samples = 0
	var elapsed = Time.get_ticks_usec()
	var ticks = 0
	for n in 12:
		@warning_ignore("integer_division")
		var pair = [KITS[n % 6], KITS[(n + 1 + n / 6) % 6]]
		var sim = Bout.new(pair, 711 + n)
		var previous = [{}, {}]
		for tick in 720:
			sim.tick(DT)
			ticks += 1
			for i in 2:
				var a = sim.fighters[i]
				for index in 8:
					var slot = [5, 7, 9, 11, 14, 16, 18, 20][index]
					var velocity = (a.vol[0][slot] - a.prev[0][slot]) * 60.
					assert(velocity.is_finite())
					if tick and !a.down and !a.held:
						samples += 1
						if velocity.distance_to(previous[i][slot]) > 5.:
							spikes[index % 4] += 1
					previous[i][slot] = velocity
			if sim.result >= 0:
				break
	print("Ticks ", ticks, " samples ", samples, " velocity changes >5 per tick ", spikes,
		" microseconds per tick including probes ", (Time.get_ticks_usec() - elapsed) / float(ticks))
	# Keep real impacts. Bound the total rate instead of clamping the strike.
	if samples < 80000 or spikes[0] + spikes[1] + spikes[2] + spikes[3] > samples * .0075:
		quit(1)
		return
	print("PASS shaft roll, velocity handoff, replay and joint continuity")
	quit()
