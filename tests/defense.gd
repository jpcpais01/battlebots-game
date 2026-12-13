extends SceneTree
const Bout = preload("res://bout.gd")
const Rig = preload("res://rig.gd")
const KITS = preload("res://tests/footwork.gd").KITS
const DT = 1. / 60.


func check_window():
	# Intersection occurs at .375 of the tick. Exclude a late extension
	# and an overlap that has already passed before the drive begins.
	var a = {"prev": [[Vector3.ZERO]], "vol": [[Vector3(4, 0, 0)], [.25]]}
	var b = {"prev": [[Vector3(2, 0, 0)]], "vol": [[Vector3(2, 0, 0)], [.25], [0]]}
	assert(Rig.contact(a, b, [0], DT, 0., .3).is_empty())
	assert(Rig.contact(a, b, [0], DT, .7, 1.).is_empty())
	assert(is_equal_approx(Rig.contact(a, b, [0], DT, .2, .4)[6], .375))
	return true


func check_brace(slot, expect_block):
	# Isolate the response from the sweep so a shoulder and a forearm
	# receive the same impulse while both are in front of a raised guard.
	var sim = Bout.new([KITS[2], KITS[1]], 11)
	var a = sim.fighters[0]
	var b = sim.fighters[1]
	sim.attack(0, "Cross")
	a.clock = a.entry + a.exit * .6
	sim.transition(b, "Block", 1.)
	b.guard = 1.
	b.prev_guard = 1.
	b.pose = sim.sample(b)
	b.vol = Rig.shapes(b)
	var point = b.pos + Vector3(-.42, 1.97, .16)
	var hit = [b.vol[2][slot], point, Vector3.RIGHT, 7., slot, 16, .5]
	sim.impact(0, hit, DT)
	assert((sim.events[1][2] == "BLOCK") == expect_block)
	assert((a.vel * a.mass + b.vel * b.mass).length() < .0001)
	assert(a.vel.x < 0. and b.vel.x > 0.)
	assert(a.strike_stop < .6)
	if expect_block:
		assert(b.counter > 0. and a.chain == 0 and b.guard_side == 0)
		sim.motion(1, DT)
		assert(b.guard_flex.x > 0. and b.guard_flex.length() <= .169)
		sim.attack(1, "Jab")
		assert(b.is_counter and b.counter == 0.)
	else:
		assert(b.counter == 0. and b.guard_side == -1)
	return true


func check_clash():
	var sim = Bout.new([KITS[0], KITS[0]], 12)
	for i in 2:
		var a = sim.fighters[i]
		a.pos.x = .88 * (2 * i - 1)
		a.feet.clear()
	sim.tick(DT)
	for i in 2:
		sim.attack(i, "Cross")
		sim.fighters[i].side = 1 - 2 * i
		sim.fighters[i].zone = 0
	for tick in 28:
		sim.tick(DT)
		if !sim.events.is_empty():
			assert(sim.events.size() == 1 and sim.events[0][2] == "CLASH")
			for a in sim.fighters:
				assert(a.connected and a.chain == 0 and a.strike_stop < 1.)
			return true
	return false


func check_slip():
	var sim = Bout.new([KITS[0], KITS[3]], 12)
	var a = sim.fighters[0]
	var b = sim.fighters[1]
	a.pos.x = -1.16
	b.pos.x = 1.16
	a.feet.clear()
	b.feet.clear()
	sim.transition(b, "Slip", 1.)
	sim.tick(DT)
	sim.attack(0, "Jab")
	a.clock = a.entry + a.exit - DT * .5
	b.slip = b.side
	sim.tick(DT)
	assert(!a.connected and b.counter > 0. and b.duration - b.clock < .1)
	return true


func _init():
	if !(
		check_window()
		and check_brace(4, false)
		and check_brace(6, true)
		and check_clash()
		and check_slip()
	):
		quit(1)
		return
	var punches = 0
	var deep = 0
	var gaps = 0
	var distance = 0.
	var previous = -1
	var hard = 0
	var snaps = 0
	var travel = 0.
	for n in 24:
		@warning_ignore("integer_division")
		var pair = [KITS[n % 6], KITS[(n + 1 + n / 6) % 6]]
		var sim = Bout.new(pair, 711 + n)
		previous = -1
		for tick in 720:
			if sim.result >= 0:
				break
			sim.tick(DT)
			if previous >= 0:
				var target = sim.fighters[previous]
				var displacement = target.vol[0][0].distance_to(target.prev[0][0])
				hard += 1
				travel += displacement
				snaps += int(displacement > .15)
				previous = -1
			for e in sim.events:
				if e[0] != "hit" or e[9] in Bout.GRABS:
					continue
				var a = sim.fighters[e[1]]
				var b = sim.fighters[1 - e[1]]
				if e[2] == "BLOCK":
					assert(e[10] in [5, 6, 7, 14, 15, 16])
				if e[4] > 10. and !e[5]:
					previous = 1 - e[1]
				if e[9] in Bout.KICKS:
					continue
				# Check the recorded pose, including the piston, against
				# the touched part after all contacts have resolved.
				var j = e[10]
				var k = sim.striking_slot(a)
				var centers = a.vol[0][k].distance_to(b.vol[0][j])
				var depth = a.vol[1][k] + b.vol[1][j] - centers
				assert(Rig.shapes(a)[0][k].is_equal_approx(a.vol[0][k]))
				punches += 1
				deep += int(depth > .08)
				gaps += int(depth < -.08)
				distance += maxf(depth, 0.)
	print("Upper-body contacts ", punches, " mean overlap ", distance / punches, " deep ", deep, " gaps ", gaps)
	print("Next-tick head travel ", travel / hard, " over .15 ", snaps, "/", hard)
	if punches < 100 or deep + gaps > punches * .04 or hard < 30 or snaps > hard * .25:
		quit(1)
		return
	print("PASS contact windows, guard loading, momentum, shared collisions, slip and recovery")
	quit()
