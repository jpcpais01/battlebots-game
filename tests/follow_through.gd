extends SceneTree

const Bout = preload("res://bout.gd")
const Rig = Bout.Rig
const PAIR = [[0, 0, 0, 0, 0, 0], [1, 2, 3, 0, 2, 1]]
const DT = 1. / 60.


func setup(game_seed, gap, guard):
	var sim = Bout.new(PAIR, game_seed)
	for j in 2:
		var actor = sim.fighters[j]
		actor.pos.x = (j - .5) * gap
		actor.feet.clear()
		sim.transition(actor, "Block" if guard and j else "Hold", 2.)
	sim.tick(DT)
	return sim


func aim_trace(game_seed, worn):
	var sim = setup(game_seed, 1.99, false)
	var a = sim.fighters[0]
	if worn:
		a.energy = 17.
		a.balance = .33
	sim.attack(0, "Cross")
	var bias = a.bias
	var track = []
	for i in 12:
		sim.tick(DT)
		assert(a.bias == bias)
		track.append(a.vol[0][sim.striking_slot(a)])
	return [track, bias, a.exit]


func tracking():
	# Same readings and execution seed give exactly the same motion.
	var reference = aim_trace(94, false)
	assert(reference == aim_trace(94, false))
	assert(reference[0] != aim_trace(93, false)[0])
	var tired = aim_trace(94, true)
	assert(tired[1].length() > reference[1].length() and tired[2] > reference[2])
	var sim = setup(15, 2.1, false)
	var a = sim.fighters[0]
	var b = sim.fighters[1]
	sim.attack(0, "High kick")
	var start = a.aim
	# A helmet travelling sideways relative to its own chassis leads
	# the aim. This isolates articulation from the base's velocity.
	var index = 0
	b.prev = b.vol.duplicate(true)
	var centers = b.vol[0].duplicate()
	centers[index].z += .06
	b.vol[0] = centers
	var lead = sim.aim_at(a, b, DT)
	assert(lead.z > start.z + .06 and lead.z < start.z + .2)
	return true


func contact(move, guard, body_jab := false):
	var sim = setup(93, 1.77, guard)
	var a = sim.fighters[0]
	var b = sim.fighters[1]
	sim.attack(0, move)
	if move == "Jab":
		# Compare the same shot to a raised guard. A body jab can
		# still pass underneath it and land directly on the ribs.
		a.zone = 1 if body_jab else 0
		a.aim = sim.aim_at(a, b)
	var hit = 0
	var slot = -1
	var target = -1
	var direction = Vector3.ZERO
	var origin = Vector3.ZERO
	var forward = 0.
	var penetration = 0.
	var span = 0.
	for tick in 46:
		sim.tick(DT)
		if a.state != move:
			break
		for e in sim.events:
			if e[0] == "hit" and e[1] == 0:
				assert(hit == 0)
				hit = tick
				slot = a.follow.source
				target = e[10]
				span = a.follow.span
				direction = -e[11]
				origin = a.vol[0][slot]
				assert(a.connected and e[9] == move)
				if body_jab:
					assert(b.guard > .91 and e[2] == "JAB" and target == 1)
				elif guard:
					assert(e[2] == "BLOCK")
		if hit and tick - hit <= 5:
			var point = a.vol[0][slot]
			assert(Rig.shapes(a)[0][slot] == point)
			forward = maxf(forward, (point - origin).dot(direction))
			var radii = a.vol[1][slot] + b.vol[1][target]
			penetration = maxf(penetration, radii - point.distance_to(b.vol[0][target]))
	assert(hit > 0 and penetration < .03)
	if !guard:
		assert(forward > .07)
	return [span, forward]


func miss():
	var sim = setup(61, 5., false)
	var a = sim.fighters[0]
	var b = sim.fighters[1]
	sim.attack(0, "High kick")
	var risk = 0.
	var step = 0.
	var counterweight = 0.
	for i in 54:
		sim.tick(DT)
		assert(!a.connected and b.hp == Bout.Integrity.CAPACITY)
		risk = maxf(risk, a.load_error)
		step = maxf(step, a.catch_step.length())
		counterweight = maxf(counterweight, a.reach_back.length())
	assert(risk > .4 and step > .1 and counterweight > .14)
	assert(a.balance < .85 and a.follow.is_empty())
	return true


func exchanges():
	if !contact("Jab", true, true):
		return false
	for move in ["Jab", "Cross", "Hook", "Low kick", "High kick"]:
		var clean = contact(move, false)
		if !clean:
			return false
		if move in ["Jab", "Cross"]:
			var block = contact(move, true)
			assert(block and clean[0] > block[0] and clean[1] > block[1])
	return true


func _init():
	if !tracking() or !miss() or !exchanges():
		quit(1)
		return
	print("PASS moving targets, repeatable execution, loaded misses, clean carry and braced contact")
	quit()
