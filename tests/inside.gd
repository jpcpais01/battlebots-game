extends SceneTree

const Bout = preload("res://bout.gd")
const Rig = preload("res://rig.gd")
const DT = 1. / 60.
const PAIR = [[3, 0, 1, 2, 1, 2], [1, 2, 3, 0, 2, 1]]


func exchange(move, side, gap, defend):
	var sim = Bout.new(PAIR, 16)
	var a = sim.fighters[0]
	var b = sim.fighters[1]
	for i in 2:
		var actor = sim.fighters[i]
		actor.pos.x = (.5 if i else -.5) * gap
		actor.feet.clear()
		sim.transition(actor, "Block" if defend and i else "Hold", 2.)
	if defend and move == "Shoulder drive":
		# Meet the charge at chest height. A high cover can let an
		# inside shoulder under the glove even at full guard.
		b.mind.protect = .58
	sim.tick(DT)
	var cool = a.cool.duplicate()
	sim.attack(0, move)
	a.side = side
	assert(a.effect == -1 and a.cool == cool and a.inside_at > sim.seconds)
	var slot = {"Elbow": 5, "Head ram": 0, "Shoulder drive": 4}[move]
	if side == 1 and slot:
		slot += 9
	assert(sim.striking_slot(a) == slot)
	var hits = 0
	for tick in 60:
		sim.tick(DT)
		if a.state != move:
			break
		for e in sim.events:
			if e[0] != "hit" or e[1] != 0:
				continue
			hits += 1
			assert(e[9] == move and e[7] == -1 and e[8] > 0. and e[4] > 0.)
			assert(a.strike_stop < 1. and a.connected)
			var rendered = Rig.shapes(a)
			assert(rendered[0][slot] == a.vol[0][slot])
			var error = absf(rendered[0][slot].distance_to(e[6]) - rendered[1][slot])
			assert(error < .03)
			assert((e[2] == "BLOCK") == defend)
			if e[2] == "BLOCK":
				assert(defend and b.counter > 0. and e[3] in [3, 4])
	assert(hits == int(gap < 2.))
	return true


func choices():
	var sim = Bout.new(PAIR, 17)
	var a = sim.fighters[0]
	var b = sim.fighters[1]
	var pool = {}
	sim.inside_options(pool, a, b, 1.61, false)
	assert(pool.size() == 3)
	var before = pool.duplicate()
	a.parts[0] *= .2
	b.guard = 1.
	sim.inside_options(pool, a, b, 1.61, true)
	assert(pool["Head ram"] < before["Head ram"])
	assert(pool["Shoulder drive"] > before["Shoulder drive"])
	assert(pool.Elbow > before.Elbow)
	pool.clear()
	sim.inside_options(pool, a, b, 3.5, false)
	assert(pool.is_empty())
	a.parts[0] = 0.
	a.broken[3] = 1
	a.mounts[1] = 0.
	sim.inside_options(pool, a, b, 1.61, false)
	assert(pool.size() == 2 and !pool.has("Head ram"))
	sim.attack(0, "Elbow")
	assert(a.side == -1)
	pool.clear()
	sim.inside_options(pool, a, b, 1.61, false)
	assert(pool.is_empty())
	return true


func probes():
	var guarded = 0
	var ignored = 0
	for n in 180:
		var sim = Bout.new(PAIR, n)
		var a = sim.fighters[0]
		var b = sim.fighters[1]
		for i in 2:
			var actor = sim.fighters[i]
			actor.pos.x = .94 if i else -.94
			actor.feet.clear()
			sim.transition(actor, "Circle", 2.)
		sim.tick(DT)
		sim.choose(0, a.pos.distance_to(b.pos))
		if a.state != "Feint":
			continue
		assert(a.energy < 100. and a.feint_at > sim.seconds)
		for tick in 20:
			sim.tick(DT)
			assert(sim.events.is_empty() and !a.strikes and a.state == "Feint")
			if tick < 4:
				assert(b.state == "Circle")
		assert(b.seen_feint == a.feint_at)
		if b.state == "Block":
			guarded += 1
		else:
			ignored += 1
	assert(guarded > 0 and ignored > 0)
	return true


func _init():
	if !choices() or !probes():
		quit(1)
		return
	for move in Bout.INSIDE:
		for side in [-1, 1]:
			for guard in [false, true]:
				if !exchange(move, side, 1.66, guard) or !exchange(move, side, 4.8, guard):
					quit(1)
					return
	print("PASS inside entries, feints, counter windows, guards, swept links and misses")
	quit()
