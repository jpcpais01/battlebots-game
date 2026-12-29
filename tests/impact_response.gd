extends SceneTree
# Contact can migrate to a different plate after scoring. Measure every
# live surface of the attacking chain for the next quarter second.
const Bout = preload("res://bout.gd")
const KITS = preload("res://tests/footwork.gd").KITS
const DT = 1. / 60.


func trial(move, n):
	var kit = KITS[n % 6].duplicate()
	for slot in [4, 5]:
		if move in Bout.Spec.models[slot]:
			kit[slot] = Bout.Spec.models[slot].find(move)
	@warning_ignore("integer_division")
	var sim = Bout.new([kit, KITS[(n * 5 + 2 + n / 6) % 6]], 342 + n)
	var a = sim.fighters[0]
	var b = sim.fighters[1]
	for i in 2:
		var bot = sim.fighters[i]
		bot.pos.x = (1.61 + n % 5 * .082) * (i - .5)
		bot.feet.clear()
		sim.transition(bot, "Block" if n % 3 == 1 else "Hold", 2.)
	sim.tick(DT)
	sim.attack(0, move)
	var links = [9, 10, 11] if move in Bout.KICKS else [6, 7]
	var age = -1
	var peak = -1.
	for tick in 64:
		sim.tick(DT)
		for event in sim.events:
			if event[0] == "hit" and event[1] == 0:
				assert(age < 0)
				age = 0
				peak = 0.
		if age < 0:
			continue
		if age >= 15 or a.state != move:
			break
		# Collision and playback must use the same final joints.
		var rendered = Bout.Rig.shapes(a)
		for idx in links:
			var k = idx + 9 * int(a.side > 0)
			assert(rendered[0][k].is_equal_approx(a.vol[0][k]))
			if a.vol[1][k] <= 0.:
				continue
			for j in b.vol[0].size():
				if b.vol[1][j] <= 0.:
					continue
				var distance = a.vol[0][k].distance_to(b.vol[0][j])
				peak = maxf(peak, a.vol[1][k] + b.vol[1][j] - distance)
		age += 1
	return peak


func _init():
	var hits = 0
	var deep = 0
	for move in Bout.MOVES:
		if move in Bout.GRABS or move in Bout.INSIDE or move == "Solar Flare":
			continue
		var before = hits
		var worst = 0.
		for n in 24:
			var depth = trial(move, n)
			hits += int(depth >= 0.)
			deep += int(depth > .05)
			worst = maxf(worst, depth)
		print(move, " hits ", hits - before, " peak overlap ", worst)
		assert(hits - before >= 19, move)
		assert(worst < (.075 if move == "Rocket Knee" else .05))
	assert(hits >= 510 and deep <= 2)
	print("PASS ", hits, " contacts, ", deep, " over 5 cm")
	quit()
