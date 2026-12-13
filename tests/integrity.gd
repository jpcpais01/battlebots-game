extends SceneTree

const Bout = preload("res://bout.gd")
const Integrity = Bout.Integrity
const DT = 1. / 60.
const PAIR = [[0, 0, 0, 0, 0, 0], [1, 3, 0, 1, 2, 1]]


func _init():
	if !check_risk() or !check_contact() or !check_sides() or !check_decision():
		quit(1)
		return
	var reference = sequence(1)
	if !reference or reference != sequence(4):
		quit(1)
		return
	print(
		"PASS impact risk, recovery, local damage, guard, decisions and seeded frame independence"
	)
	quit()


func check_risk():
	var torso = Integrity.knockout(1, .8 * 155., 0., 1., 0.)
	var head = Integrity.knockout(0, .35 * 155., 0., 1., 0.)
	assert(torso > 0. and torso < .01 and head > .2 and head < .5)
	assert(Integrity.topple(1, .8, 1., 0., .8 * 155.) > torso)
	assert(Integrity.topple(5, .05, .8, 0., 155.) > Integrity.topple(5, .8, .8, 0., 155.))
	assert(Integrity.knockout(0, .35 * 155., .6, 1., .4) > head)
	assert(Integrity.knockout(0, .35 * 155., 0., .4, 0.) < head)
	assert(Integrity.knockout(1, .35 * 155., 0., 1., 0.) < head)
	assert(Integrity.knockout(0, 1., 1., 0., 1.) == 0.)
	for zone in [3, 4, 5]:
		assert(Integrity.knockout(zone, 1., 1., 1., 1.) == 0.)
	assert(Integrity.rupture(.25, 1.) == 0. and Integrity.rupture(.99, 0.) == 0.)
	assert(Integrity.rupture(.89, .7) > Integrity.rupture(.89, .2))
	assert(Integrity.rupture(.89, .7) > Integrity.rupture(.6, .7))
	var value = 155.
	for i in 20:
		value = Integrity.remaining(value, 12., 155.)
	assert(value > 0. and is_equal_approx(value, Integrity.remaining(155., 240., 155.)))
	print("Full-force critical hit risk, fresh plating. Chest at 80% ", torso, ", head at 35% ", head)
	return true


func strike(sim, slot, speed, guard = false):
	var a = sim.fighters[0]
	var b = sim.fighters[1]
	sim.attack(0, "Cross")
	a.clock = a.entry + a.exit * .6
	b.guard = float(guard)
	b.prev_guard = b.guard
	var p = b.pos + Vector3(-.42, 1.97, .16)
	sim.impact(0, [b.vol[2][slot], p, Vector3.RIGHT, speed, slot, 16, .5], DT)
	return sim.events.back()


func check_contact():
	var kos = 0
	var falls = 0
	for i in 80:
		var sim = Bout.new(PAIR, 150 + i)
		var b = sim.fighters[1]
		b.hp = .35 * 155.
		b.balance = 1.
		var e = strike(sim, 0, 13.)
		assert(e[3] == 0 and b.hp > 0. and b.hp < .35 * 155.)
		assert(sim.result == -1)
		if e[5]:
			assert(e[2] == "KNOCKDOWN" and b.knocks == 1 and sim.count)
			var health = b.hp
			var number = 0
			var last = b.fall_span
			for tick in 650:
				sim.tick(DT)
				assert(b.hp == health)
				for event in sim.events:
					assert(event[0] != "hit")
					if event[0] == "count":
						number += 1
						assert(event[2] == number and event[1] == 1)
						assert(absf(b.down_time - last - 1.) <= DT + .00001)
						last = b.down_time
				if !sim.count or sim.result >= 0:
					break
			if sim.result == 0:
				assert(sim.cause == "KNOCKOUT" and number == 10 and b.down == 1.)
				assert(sim.finish_move == "Cross" and sim.finish_zone == 0)
				kos += 1
			else:
				assert(!sim.count and number in range(1, 10) and b.down == 0.)
				falls += 1
	print(
		"80 identical contacts, varied seeds. KO ",
		kos,
		", recovered falls ",
		falls,
		", standing ",
		80 - kos - falls
	)
	assert(kos > 0 and falls > 0 and kos + falls < 80)
	for slot in [0, 5]:
		var sim = Bout.new(PAIR, 9)
		var b = sim.fighters[1]
		b.hp = .1
		b.balance = 0.
		var e = strike(sim, slot, 13. if slot else .1, slot == 5)
		assert(b.hp > 0. and b.hp < .1 and sim.result < 0 and !e[5])
		if slot:
			assert(e[2] == "BLOCK" and sim.fighters[0].score == 0.)
	var recovery = Bout.new(PAIR, 13)
	var hurt = recovery.fighters[1]
	hurt.strain = .5
	for i in 100:
		recovery.motion(1, DT)
	assert(hurt.strain == 0.)
	return true


func check_sides():
	var sim = Bout.new(PAIR, 238)
	var b = sim.fighters[1]
	var fresh = sim.frame()[1]
	Integrity.wear_part(b, 3, 1, 180., false)
	var worn = sim.frame()[1]
	assert(worn[8][1] < .05 and worn[8][0] == 1. and fresh[8][1] == 1.)
	var contact = strike(sim, 5, 13.)
	assert(b.broken[3] == -1 and contact[14] > b.parts[3])
	var e = strike(sim, 14, 13.)
	assert(b.broken[3] == 1 and b.parts[3] == 0. and e[14] == 0.)
	assert(b.vol[1][14] == 0. and b.vol[1][5] > 0.)
	assert(worn[8][1] > 0. and worn[4][3] < 0 and sim.frame()[1][8][1] == 0.)
	return true


func check_decision():
	var sim = Bout.new(PAIR, 100)
	sim.seconds = 90. - DT
	sim.fighters[0].score = 60.
	sim.fighters[0].hp = 20.
	sim.fighters[1].score = 55.
	sim.tick(DT)
	assert(sim.result == 0 and sim.cause == "DECISION" and sim.finish_zone < 0)
	return true


# Reading frames at different frequencies must never resample a hit.
func sequence(stride):
	var sim = Bout.new(PAIR, 116)
	var result = []
	for i in 6050:
		sim.tick(DT)
		if i % stride == 0:
			sim.frame()
		for event in sim.events:
			if event[0] == "hit":
				var b = sim.fighters[1 - event[1]]
				result.append(
					[i, event[2], event[3], b.hp, b.broken.duplicate(), b.mounts.duplicate()]
				)
		if sim.result >= 0:
			break
	assert(sim.result >= 0)
	result.append([sim.result, sim.cause])
	return result
