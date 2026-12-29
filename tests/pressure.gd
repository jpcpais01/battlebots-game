extends SceneTree
# Drive a shoulder across an opening arm at several depths. Include
# interrupted punches, misses and high kick chambers. Use both stances.
const Bout = preload("res://bout.gd")
const KITS = preload("res://tests/footwork.gd").KITS + [
	[5, 5, 5, 5, 5, 5], [6, 6, 6, 6, 6, 6]
]
const DT = 1. / 60.
var sampled = 0
var contacts = 0
var crowded = 0
var trapped = 0
var peak = 0.
var rapid = 0.


func measure(a, b):
	var largest = 0.
	for i in [3, 4, 5, 6, 7, 8, 9, 10, 12, 13, 14, 15, 16, 17, 18, 19]:
		var radius = a.vol[1][i]
		if radius <= 0.:
			continue
		var point = a.vol[0][i]
		for plate in Bout.BodyContact.PLATES:
			if b.vol[1][plate] <= 0.:
				continue
			var span = b.vol[1][plate] + radius
			var d2 = point.distance_squared_to(b.vol[0][plate])
			if d2 < span * span:
				largest = maxf(largest, span - sqrt(d2))
		# An arm can escape from between the chests in one tick
		# without leaving a final penetration. Check its speed too.
		if i in [7, 16] and a.connected and a.clock > a.stop_time + .16:
			rapid = maxf(rapid, point.distance_to(a.prev[0][i]))
	sampled += 1
	crowded += int(largest > .001)
	trapped += int(largest > .08)
	peak = maxf(peak, largest)


func exchange(index, move, side):
	var kit = KITS[index].duplicate()
	if move in Bout.Spec.models[4]:
		kit[4] = Bout.Spec.models[4].find(move)
	var sim = Bout.new([kit, KITS[(index + 3) % KITS.size()]], 413 + index)
	for i in 2:
		var actor = sim.fighters[i]
		actor.pos.x = (.77 + .036 * (index % 5)) * (i * 2 - 1)
		actor.pos.z = .08 * i * side
		actor.feet.clear()
		sim.transition(actor, "Hold", 2.)
	for t in 9:
		sim.tick(DT)
	var a = sim.fighters[0]
	var b = sim.fighters[1]
	sim.attack(0, move)
	a.side = side
	for tick in 46:
		if tick == 2 + (index % 4) * 4:
			sim.attack(1, "Shoulder drive")
			b.side = -side
		sim.tick(DT)
		if a.down > 0. or b.down > 0.:
			break
		for e in sim.events:
			if e[0] == "hit":
				contacts += 1
		measure(a, b)
		measure(b, a)


func _init():
	for i in KITS.size():
		for move in ["Jab", "Cross", "Pile Driver", "High kick", "Body kick", "Lance Strike", "Uppercut"]:
			for side in [-1, 1]:
				exchange(i, move, side)
	print("Pressure: ", contacts, " hits, ", crowded, "/", sampled,
		" crowded frames, ", trapped, " over 8 cm. Peak depth ", peak, " returning wrist travel ", rapid)
	assert(sampled > 8500 and contacts > 100 and crowded > 300)
	assert(trapped <= 3 and peak < .114)
	assert(rapid < .31)
	quit()
