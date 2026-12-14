extends SceneTree
# Seeded cross-corner and simultaneous-contact regression checks.
const Bout = preload("res://bout.gd")
const STEP = 1. / 60.
var covers = 0
var interceptions = 0
var saves = 0
var combinations = 0
var trades = 0
var overlap = 0
var decisions = 0
var sweeps = 0


func build(n):
	seed(43 + n)
	var kits = [[0,1,1,3,4,0],Bout.Spec.random_kit(),Bout.Spec.random_kit(),Bout.Spec.random_kit()]
	var sim = Bout.new(kits, 43 + n)
	if n % 2:
		sim.fence_radius = Bout.Spec.ROOM_FENCE
	return sim


func cadence(hz):
	var sim = build(1)
	var trace = []
	var credit = 0.
	for frame in 8 * hz:
		credit += 1. / hz
		while credit + .0000001 >= STEP:
			credit -= STEP
			sim.tick(STEP)
			for e in sim.events:
				trace.append([sim.clock, e[0], e[1], e[2]])
	return [trace, sim.targets, sim.fighters.map(func(a): return [a.pos, a.energy, a.hp])]


func intervention():
	var sim = build(0)
	var bots = sim.fighters
	# A fresh partner is facing the other opponent. A nearby clinch
	# should draw its attention, then a solid check should release the hold.
	bots[0].pos = Vector3.ZERO
	bots[1].pos = Vector3(1.,0.,0.)
	bots[2].pos = Vector3(.3,0.,1.65)
	bots[3].pos = Vector3(2.1,0.,1.65)
	sim.attack(1, "Clinch")
	sim.catch_grip(1, 0)
	sim.team.scan[2] = 0.
	sim.team.think(sim, STEP)
	assert(sim.targets[2] == 1 and sim.team.aid[2])
	sim.events.append(["hit"])
	sim.team.contact(sim, 2, 1, 8., false, true)
	assert(sim.grip == -1 and !bots[0].held and !bots[1].grabbed)
	assert(bots[1].state == "Stagger" and sim.events.back().back() == "SAVE")


func decision():
	# Blue's lead bot is ahead individually, but orange's partner
	# reverses that margin at the time limit.
	var sim = build(1)
	sim.seconds = 89.99
	sim.fighters[0].score = 14.
	sim.fighters[1].score = 9.
	sim.fighters[3].score = 8.
	sim.tick(STEP)
	assert(sim.result == 1 and sim.cause == "DECISION")


func match_at(n):
	var sim = build(n)
	var contacts = {}
	var switches = 0
	var shared = 0
	var split = 0
	var prior = sim.targets.duplicate()
	var start = Time.get_ticks_usec()
	for tick in 6300:
		sim.tick(STEP)
		assert(!sim.sky and !sim.finishing)
		if sim.targets != prior:
			switches += 1
			prior = sim.targets.duplicate()
		if tick % 10 == 0:
			for i in 4:
				var bot = sim.fighters[i]
				assert(bot.pos.is_finite() and bot.vel.is_finite())
				assert(i % 2 != sim.targets[i] % 2)
				for k in 8:
					var normal = Vector3(sin(k*PI*.25), 0, cos(k*PI*.25))
					assert(bot.pos.dot(normal) <= sim.fence_radius - Bout.Spec.APRON + .001)
		var counting = sim.team.counts.filter(func(c): return c != null).size()
		if counting > 1:
			overlap += 1
		if !counting and !sim.team.out.has(true):
			if sim.targets[0] == sim.targets[2] or sim.targets[1] == sim.targets[3]:
				shared += 1
			else:
				split += 1
		for e in sim.events:
			if e[0] != "hit":
				continue
			var i = e[1]
			var j = e[15]
			assert(i % 2 != j % 2 and !sim.team.out[j] and !sim.team.out[i])
			contacts[4*i+j] = true
			interceptions += int(j != sim.targets[i])
			covers += int(sim.team.aid[i])
			trades += int(sim.count != null and j != sim.count.target and i != sim.count.target)
			if e.size() > 16:
				saves += int(e[16] == "SAVE")
				combinations += int(e[16] == "TEAM COMBO")
		if sim.result >= 0:
			break
	assert(sim.result in [0,1])
	assert(contacts.size() >= 6 and switches > 4 and shared > 60 and split > 60)
	if sim.cause == "DECISION":
		decisions += 1
		var margin = sim.team.totals(sim,0,"score") - sim.team.totals(sim,1,"score")
		assert(is_zero_approx(margin) or sim.result == int(margin < 0.))
	else:
		sweeps += 1
		var lost = 1 - sim.result
		assert(sim.team.out[lost] and sim.team.out[lost+2])
		assert(!sim.team.out[sim.result] or !sim.team.out[sim.result+2])
	print(n," ",sim.cause," ",contacts.size()," routes, ",switches," switches, ",shared," shared / ",split," split, ",int((Time.get_ticks_usec()-start)/(60.*sim.clock)), " us per tick")


func _init():
	intervention()
	decision()
	var base = cadence(60)
	assert(cadence(30) == base and cadence(120) == base)
	print("PASS rescue and 30/60/120 Hz")
	for n in 8:
		match_at(n)
	print("Cover hits ", covers, " intercepts ",interceptions," saves ",saves," combos ",combinations," live trades ",trades," parallel count ticks ",overlap)
	assert(covers > 0 and interceptions > 0 and combinations > 0 and trades > 0 and overlap > 0)
	assert(decisions + sweeps == 8 and sweeps > 0)
	print("PASS arena and room team fights")
	quit()
