extends SceneTree
const Bout = preload("res://bout.gd")
const KITS = preload("res://tests/footwork.gd").KITS
const DT = 1. / 60.


func setup(n: int):
	var sim = Bout.new([KITS[n % 6], KITS[(n + 4) % 6]], 103 + n)
	for i in 2:
		var a = sim.fighters[i]
		a.pos.x = .959 if i else -.959
		a.feet.clear()
		sim.transition(a, "Hold", 2.)
	sim.tick(DT)
	return sim


func sight():
	for n in 6:
		for i in 2:
			var sim = setup(n)
			var a = sim.fighters[1 - i]
			var b = sim.fighters[i]
			sim.attack(i, "Overhand")
			for tick in 17:
				var before = b.clock
				sim.tick(DT)
				if before < a.mind.delay:
					assert(!a.mind.warning)
				if a.mind.warning:
					assert(before >= .078 and a.state == "Hold")
					assert(!a.mind.react)
					break
			assert(a.mind.warning and a.seen == b.strikes)
		# Raise both gloves on the approach to the helmet, then disable
		# the two wrist volumes while leaving their old positions intact.
		var sim = setup(n)
		var a = sim.fighters[0]
		var b = sim.fighters[1]
		for k in [5, 6, 14, 15]:
			b.vol[1][k] = 0.
		var aim = b.vol[0][0]
		for j in 2:
			b.vol[0][7 + 9 * j] = aim.lerp(a.vol[0][4 + 9 * j], .37)
		a.mind.scan(a, b)
		var masked = a.mind.opening.x
		b.vol[1][7] = 0.
		b.vol[1][16] = 0.
		a.mind.scan(a, b)
		assert(a.mind.opening.x > masked + .31)


func evade():
	for n in 6:
		var centers = {}
		for action in ["Hold", "Slip", "Roll", "Pull"]:
			var sim = setup(n)
			var a = sim.fighters[0]
			a.side = 1
			sim.transition(a, action, .48)
			for tick in 19:
				sim.tick(DT)
				assert(a.vol[0][0] == Bout.Rig.shapes(a)[0][0])
				assert(minf(a.pose[6].y, a.pose[14].y) <= .135)
			centers[action] = a.vol[0][0]
		var center = centers.Hold
		assert(centers.Pull.x < center.x - .32)
		assert(centers.Roll.y < center.y - .19)
		assert(centers.Slip.z < center.z - .3)


func shin_checks():
	var blocked = 0
	var beaten = 0
	for n in 6:
		for leg in [-1, 1]:
			for shield in [-1, 1]:
				var sim = Bout.new([KITS[n], KITS[(n + 3) % 6]], 427 + n)
				for i in 2:
					var bot = sim.fighters[i]
					bot.pos.x = 1.94 * (i - .5)
					bot.feet.clear()
					sim.transition(bot, "Hold", 3.)
				sim.tick(DT)
				var a = sim.fighters[0]
				var b = sim.fighters[1]
				sim.attack(0, "Low kick")
				a.side = leg
				var j = int(shield > 0)
				var mounted = b.feet[1 - j]
				for tick in 37:
					if tick == 8:
						b.side = shield
						sim.transition(b, "Check", .512)
					sim.tick(DT)
					if b.state == "Check":
						assert(b.feet[1 - j].is_equal_approx(mounted))
						var foot = b.pose[6 + 8 * j]
						var toe = foot + Basis.from_euler(b.pose[7 + 8 * j]).z * .23
						assert(foot.y > .124 and toe.y > .12)
					for e in sim.events:
						if e[0] != "hit":
							continue
						if e[2] == "CHECK":
							blocked += 1
							assert(e[10] in [9 + j * 9, 10 + j * 9])
							assert(b.pose[6 + 8 * j].y > .31)
							assert(b.counter > 0. and a.chain == 0)
						elif e[3] == 5:
							beaten += 1
	assert(blocked >= 6 and beaten >= 4)
	print("Low kicks caught by the shin ", blocked, ", through to the leg ", beaten)


func returns():
	var covers = 0
	var blocks = 0
	var brakes = 0
	for n in 6:
		for move in ["Cross", "Overhand", "Jab", "Low kick"]:
			for lag in [-7, -2, 3]:
				var sim = Bout.new([KITS[n], KITS[(n + 3) % 6]], 78 + n * 12 + lag)
				var a = sim.fighters[0]
				for j in 2:
					var f = sim.fighters[j]
					f.pos.x = (j - .5) * (1.815 + .094 * (n % 3))
					f.feet.clear()
					sim.transition(f, "Hold", 2.)
				var protected = false
				var recognized = false
				for tick in range(-9, 29):
					if tick == 0:
						sim.attack(0, move)
					if tick == lag:
						sim.attack(1, "Jab" if n % 2 else "Cross")
					var phase = a.clock
					sim.tick(DT)
					recognized = recognized or a.mind.warning
					if a.mind.abort:
						assert(recognized and phase < .64 * a.entry and a.state == "Block")
						brakes += 1
					if a.stance.cover.length() > .36:
						assert(recognized)
						if a.state in Bout.PUNCHES:
							assert(a.stance.cover[int(a.side > 0)] == 0.)
						protected = true
					for e in sim.events:
						if e[0] == "hit" and e[1] == 1 and e[2] == "BLOCK" and a.state == move:
							var side = a.vol[3][e[10]]
							assert(side >= 0 and a.stance.cover[side] > .37)
							blocks += 1
				covers += int(protected)
	print("Free-hand covers ", covers, " active blocks ", blocks, " checked windups ", brakes)
	assert(covers > 12 and blocks > 4 and brakes > 0)
	# A missing support arm leaves the head free to move but offers
	# no defence on the empty side.
	var sim = setup(0)
	var a = sim.fighters[0]
	a.broken[3] = 0
	sim.attack(0, "Cross")
	sim.attack(1, "Cross")
	for tick in 17:
		sim.tick(DT)
		assert(a.stance.cover.x == 0. and a.vol[1][7] == 0.)


func _init():
	sight()
	evade()
	shin_checks()
	returns()
	print("PASS delayed recognition, guard volumes, roll, slip, pull, shin checks and free-hand covers")
	quit()
