extends SceneTree
# Check the actual collision centers after the last contact iteration.
# A glove can clear the other fighter and still bury itself in the visor
# or chest on the way back. Include compressed, asymmetric guards.
const Bout = preload("res://bout.gd")
const Rig = Bout.Rig
const Spec = Bout.Spec
const DT = 1. / 60.
const KITS = preload("res://tests/footwork.gd").KITS + [
	[5, 5, 5, 5, 5, 5], [6, 6, 6, 6, 6, 6], [1, 6, 1, 3, 4, 0],
	[3, 1, 3, 2, 3, 3], [6, 1, 0, 2, 0, 5], [5, 6, 1, 1, 3, 6]
]
const MOVES = [
	"Shoulder drive", "Head ram", "Elbow", "Jab", "Cross", "Uppercut", "High kick",
	"Cyclone Kick", "Overhand", "Lance Strike", "Crosscut", "Clinch", "Throw"
]
var samples = 0
var intrusions = 0
var worst = 0.
var visor = 0.
var stretch = 0.


func observe(a):
	if a.down > 0. or a.air > .05:
		return
	var v = a.vol
	var length = .499 * Spec.arm_scale[a.kit[3]]
	for j in 2:
		if a.broken[3] == j:
			continue
		var k = 8 * j
		for link in range(k, k + 2):
			var segment = a.pose[link].distance_to(a.pose[link + 1])
			stretch = maxf(stretch, absf(length - segment))
		var tip = 7 + 9 * j
		for slot in range(tip - 2, tip + 1):
			for zone in [0, 1, 2, 16]:
				if zone == 16 and (slot != 7 or v[1][zone] <= 0.):
					continue
				var radius = v[1][slot] + v[1][zone]
				var d = v[0][slot].distance_squared_to(v[0][zone])
				samples += 1
				if d >= radius * radius:
					continue
				var depth = radius - sqrt(d)
				intrusions += int(depth > .008)
				worst = maxf(worst, depth)
				if zone == 0:
					visor = maxf(visor, depth)


func shove(kit, j, bare):
	var sim = Bout.new([kit, KITS[0]], 228)
	var a = sim.fighters[0]
	if bare:
		Bout.Integrity.wear_part(a, 4, j, 30., true)
	Bout.Integrity.wear_part(a, 3, 1 - j, 30., true)
	a.vol = Rig.shapes(a)
	var face = a.pose.hip * a.pose.chest * a.pose.head * Rig.VISOR
	var radius = (a.vol[1][0] + a.vol[1][7 + 9 * j]) / a.height
	var ray = Vector3(.42 * (2 * j - 1), -.34, 1.).normalized()
	Rig.seat_contact(a, j, face + ray * (radius - .085))
	a.vol = Rig.shapes(a)
	var slot = 7 + 9 * j
	assert(a.vol[0][slot].distance_to(a.vol[0][0]) < (radius - .075) * a.height)
	var untouched = a.pose[8 * (1 - j) + 2]
	Rig.guard_clearance(a, a.pose, false)
	a.vol = Rig.shapes(a)
	assert(a.pose[8 * (1 - j) + 2] == untouched)
	assert(a.vol[0][slot].distance_to(a.vol[0][0]) >= (radius - .008) * a.height)
	observe(a)


func exchange(n, move, side):
	var kit = KITS[n].duplicate()
	for idx in [4, 5]:
		if move in Spec.models[idx]:
			kit[idx] = Spec.models[idx].find(move)
	var sim = Bout.new([kit, KITS[(n + 6) % KITS.size()]], n + 75)
	var inside = move in Bout.INSIDE or move in Bout.GRABS
	var gap = 1.34 + .055 * (n % 4) if inside else 1.68 + .086 * (n % 3)
	for i in 2:
		var bot = sim.fighters[i]
		bot.pos.x = gap * (i - .5)
		bot.feet.clear()
		sim.transition(bot, "Block" if (i == 1 and side > 0) else "Hold", 2.)
	for t in 9:
		sim.tick(DT)
	sim.attack(0, move)
	sim.fighters[0].side = side
	for t in 66:
		sim.tick(DT)
		for a in sim.fighters:
			observe(a)
		if sim.fighters[0].state != move and sim.grip < 0:
			break


func _init():
	for n in KITS.size():
		for j in 2:
			for bare in [false, true]:
				shove(KITS[n], j, bare)
		for move in MOVES:
			for side in [-1, 1]:
				exchange(n, move, side)
	print("Guard tests ", samples, " overlaps >8mm ", intrusions, " peak ", worst,
		" visor ", visor, " link error ", stretch)
	assert(samples > 450000 and intrusions < 30 and worst < .034)
	assert(visor < .015 and stretch < .001)
	print("PASS guard clearance during strikes, grip transition, recoil and missing parts")
	quit()
