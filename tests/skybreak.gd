extends SceneTree
# Fixed-step checks deliberately use a mix of stock and cross-maker kits.
const Bout = preload("res://bout.gd")
const Duel = preload("res://sky_duel.gd")
const KITS = preload("res://tests/footwork.gd").KITS
const DT = 1. / 60.


func drills():
	var classic = Bout.new([KITS[0], KITS[1]], 147)
	assert(!classic.sky and !classic.fighters[0].has("sky"))
	for kind in 3:
		var sim = Bout.new([KITS[0], KITS[1]], 147, kind)
		var a = sim.fighters[0]
		var b = sim.fighters[1]
		var gap = a.pos.distance_to(b.pos)
		var dir = (b.pos - a.pos).normalized()
		sim.sky.fire_drive(sim, 0, kind, dir, gap)
		assert(a.energy == 100. - Duel.COST[kind])
		assert(is_equal_approx(a.sky.ready[kind], Duel.COOL[kind] * .64))
		assert(!sim.sky.available(a, kind, sim.clock))
		a.parts[[2,1,5][kind]] = 0.
		assert(!sim.sky.available(a, kind, 100.))
		if kind == Duel.POD:
			a.clock = .28
			sim.sky.advance(sim, DT)
			assert(sim.sky.shots.is_empty() and a.state == "Stagger")
	# A swept hit can only score once. The same committed trajectory
	# misses if the target steps clear after the launch.
	for dodge in [true, false]:
		var sim = Bout.new([KITS[0], KITS[1]], 942, 1)
		var b = sim.fighters[1]
		sim.sky.launch(sim, 0)
		var copy = sim.sky.snapshot(sim)
		if dodge:
			b.pos.z += 2.4
			b.vol = Bout.Rig.shapes(b)
			b.prev = b.vol
		for i in 64:
			sim.sky.sweep(sim,DT)
		assert(copy[2][2].size() == 1 and sim.sky.shots.is_empty())
		assert(sim.fighters[0].hits == int(!dodge))
		assert((b.hp == 155.) == dodge)
	# Paired shots must retain distinct traces even when the owner
	# transitions to a new action while they are in flight.
	var pair = Bout.new([KITS[0], KITS[1]], 23, 1)
	pair.sky.fire_drive(pair,0,Duel.POD,Vector3.RIGHT,6.96)
	pair.fighters[1].sky.next = 2.
	for j in 33:
		pair.tick(DT)
	assert(pair.sky.shots.size() == 2)
	var clip = pair.sky.snapshot(pair)
	assert(clip[2][1] != clip[3][1] and clip[2][2][0] != clip[3][2][0])
	var stamp = clip[2][2][-1]
	for j in 60:
		pair.tick(DT)
	assert(pair.sky.shots.is_empty() and clip[2][2][-1] == stamp)
	print("PASS module costs, cooldown, wear, committed hit, dodge and snapshot isolation")


func bout(n, hz, limit):
	var sim = Bout.new([KITS[n], KITS[(n+1)%6]], 147+n, n%3)
	var counts = [0,0,0,0,0,0,0,0,0,0]
	var dual = 0
	var peak = 0.
	var elapsed = 0
	var ticks = 0
	var trace = []
	while ticks < limit and sim.result < 0:
		elapsed += 60
		while elapsed >= hz and ticks < limit and sim.result < 0:
			elapsed -= hz
			sim.tick(DT)
			ticks += 1
			for a in sim.fighters:
				assert(a.pos.is_finite() and a.air >= 0. and a.air < 6.)
				assert(a.energy >= 0. and a.energy <= 100.)
				peak = maxf(peak, a.air)
				if a.down == 0. and a.state != "Down" and a.broken[5] < 0:
					for foot in a.feet:
						assert(foot.distance_to(a.pos) < 1.46)
				if ticks%13 == 0:
					for k in 8:
						var normal = Vector3(sin(k*PI*.25),0,cos(k*PI*.25))
						assert(a.pos.dot(normal) <= sim.fence_radius - Bout.Spec.APRON + .001)
			for e in sim.events:
				if e[0] == "sky":
					counts[e[2]] += 1
				elif e[0] == "hit":
					counts[8+int(e[9] == "Comet")] += 1
				trace.append([ticks, e[0], e[1], e[2]])
			assert(sim.sky.shots.size() <= 4)
			var slots = {}
			for bolt in sim.sky.shots:
				assert(!slots.has(bolt.slot) and bolt.trace.size() <= 24)
				slots[bolt.slot] = true
			if sim.fighters[0].sky.fly and sim.fighters[1].sky.fly:
				dual += 1
	if limit > 6000:
		assert(sim.result >= 0)
		if sim.cause == "DECISION":
			assert(!sim.fighters[0].sky.fly and !sim.fighters[1].sky.fly)
			assert(sim.sky.shots.is_empty())
		print("SKY ", n, " ", counts, " peak ", peak, " s ", sim.seconds, " ", sim.cause, " shared airtime ticks ", dual)
		assert(peak > .7 and counts[4] > 0 and counts[6] > 0 and counts[8] > 0)
	return [trace, sim.frame()[0][0], sim.fighters[1].hp]


func _init():
	drills()
	var base = bout(0, 60, 480)
	for hz in [30, 120]:
		assert(bout(0, hz, 480) == base)
	print("PASS fixed step at 30, 60 and 120 Hz")
	for n in 6:
		bout(n, 60, 6100)
	print("PASS six complete Skybreak fights")
	quit()
