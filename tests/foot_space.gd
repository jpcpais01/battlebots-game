extends SceneTree
# Opposite leads occupy the same channel in a collar tie. Exercise the
# full approach and release, including turns and simultaneous shuffles.
const Bout = preload("res://bout.gd")
const Rig = Bout.Rig
const KITS = preload("res://tests/guard_clearance.gd").KITS
const DT = 1. / 60.
const WIDTH = [.126, .10, .153, .12, 0., .122, .107]
var samples = 0
var planted = 0
var deep = 0
var peak = 0.
var grips = 0


func sole(a, j):
	# Measure the visible transforms and rounded toe caps, independently
	# of the two rectangles used to steer the landing.
	var k = 6 + 8 * j
	if a.pose[k].y >= .31 or a.broken[5] == j:
		return []
	var root = Basis(Vector3.UP, a.yaw)
	var shoe = root * Basis.from_euler(a.pose[k + 1])
	var base = a.pos + (root * a.pose[k] - shoe.y * .035) * a.height
	var toe = Rig.TOE[a.kit[5]] - .093
	return [base - shoe.z * (.039 * a.height), base + shoe.z * (toe * a.height),
		WIDTH[a.kit[5]] * a.height]


func measure(a, b):
	if a.down > 0. or b.down > 0. or a.air > .025 or b.air > .025:
		return
	samples += 1
	for j in 2:
		var left = sole(a, j)
		if !left:
			continue
		for k in 2:
			if a.vol[0][11 + 9 * j].distance_squared_to(b.vol[0][11 + 9 * k]) > .64:
				continue
			var right = sole(b, k)
			if !right:
				continue
			var points = Geometry3D.get_closest_points_between_segments(
				left[0], left[1], right[0], right[1])
			var depth = left[2] + right[2] - points[0].distance_to(points[1])
			peak = maxf(peak, depth)
			deep += int(depth > .06)
			if a.step != j and b.step != k:
				planted += int(depth > .025)


func turn(n, move):
	var pair = [KITS[n % KITS.size()], KITS[(n / KITS.size() + n) % KITS.size()]]
	var sim = Bout.new(pair, 711 + n)
	for i in 2:
		var actor = sim.fighters[i]
		actor.pos.x = (.76 + .04 * (n % 3)) * (2 * i - 1)
		actor.pos.z = .037 * (n % 4) * (2 * i - 1)
		actor.stance.front = i
		actor.stance.plan = i
		actor.feet.clear()
		sim.transition(actor, "Hold", 3.)
	for t in 7:
		sim.tick(DT)
	sim.attack(0, move)
	sim.fighters[0].side = -1 if n % 2 == 1 else 1
	var caught = false
	for t in 65:
		sim.tick(DT)
		caught = caught or sim.grip >= 0
		measure(sim.fighters[0], sim.fighters[1])
	grips += int(caught)


func _init():
	var count = KITS.size() * KITS.size()
	for n in count:
		turn(n, "Clinch")
		turn(n + count, "Throw")
	print(grips, " grips, ", samples, " upright steps, loaded overlaps >25mm ",
		planted, ", deep ", deep, ", peak ", peak)
	assert(grips > 245 and samples > 14500)
	assert(deep < 6 and peak < .082 and planted < 100)
	print("PASS opposite leads in clinches and throws with all six manufacturers and hybrids")
	quit()
