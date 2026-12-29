extends SceneTree
# Test actual observations and poses. A feint is a physical load and a
# possible read, never a hit, a forced reaction or an automatic follow-up.
const Bout = preload("res://bout.gd")
const Exchange = preload("res://exchange.gd")
const KITS = preload("res://tests/footwork.gd").KITS
const DT = 1. / 60.


func pair(n: int):
	var sim = Bout.new([KITS[n], KITS[(n + 4) % 6]], 843 + n)
	for i in 2:
		var a = sim.fighters[i]
		a.pos.x = 1.04 if i else -1.04
		a.feet.clear()
		sim.transition(a, "Hold", 2.)
	sim.tick(DT)
	return sim


func gestures():
	var reactions := 0
	var peak := 0.
	for n in 6:
		for fake in [Exchange.LEAD, Exchange.REAR, Exchange.LEVEL]:
			var sim = pair(n)
			var a = sim.fighters[0]
			var b = sim.fighters[1]
			var mind = a.mind.intent
			var start = a.pose
			sim.transition(a, "Feint", mind.show(a, b))
			mind.mode = fake
			a.feint_at = 3.
			var reach := 0.
			var dip := 0.
			for tick in 20:
				if tick == 8 and n % 2:
					# An actual late guard. There is no cue for the
					# feinting bot until the opponent's hands come up.
					sim.transition(b, "Block", .46)
					b.mind.protect = 1. if n == 3 else 0.
				sim.tick(DT)
				assert(a.state == "Feint" and !a.connected and a.strikes == 0)
				assert(sim.events.is_empty())
				var k := 10 if fake == Exchange.REAR else 2
				reach = maxf(reach, a.pose[k].z - start[k].z)
				dip = maxf(dip, start.hip.origin.y - a.pose.hip.origin.y)
				var j := 16 if k == 10 else 7
				peak = maxf(peak, a.vol[0][j].distance_to(a.prev[0][j]))
				if tick < 10:
					assert(mind.bait == 0.)
			if fake == Exchange.LEVEL:
				assert(dip > .105)
			else:
				assert(reach > .094)
			if n % 2:
				reactions += int(mind.bait > 0. and mind.opening != 0)
			sim.transition(a, "Hold", 2.)
			for tick in 34:
				sim.tick(DT)
			assert(mind.bait == 0.)
	assert(reactions >= 7 and peak < .151)
	print("Late covers read ", reactions, " peak travel ", peak)


func movement():
	for n in 6:
		var sim = pair(n)
		var a = sim.fighters[0]
		var b = sim.fighters[1]
		var mind = a.mind.intent
		# No world-axis bias at a straight wall or a diagonal one.
		for k in 8:
			var face = Basis(Vector3.UP, PI * .25 * k)
			var far = sim.fence_radius - Bout.Spec.APRON - .14
			a.pos = face.x * far
			var tangent = face.z
			b.pos = a.pos + tangent * 1.73 - face.x * .64
			var line = b.pos - a.pos
			mind.angle_time = 0.
			mind.observe(sim, a, b, line.length(), line.normalized(), DT)
			assert(mind.at_fence > .83 and absf(Exchange.wall(a.pos) - far) < .001)
			assert(mind.angle * a.pos.dot(line.cross(Vector3.UP)) < 0.)
		mind.pressure = -.5
		mind.return_fire = 0.
		var old = mind.attack_bias(a, b)
		mind.pressure = .46
		mind.return_fire = .3
		assert(mind.attack_bias(a, b) > old + .42)
		mind.check_lead = .2
		assert(mind.attack_bias(a, b) < old + .41)
		mind.reset()
		assert(!mind.ready and mind.check_lead == 0. and mind.return_fire == 0.)


func _init():
	gestures()
	movement()
	print("PASS level changes, lead and rear feints, counter windows and eight escape angles")
	quit()
