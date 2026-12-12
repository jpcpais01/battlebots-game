extends SceneTree
# Measure the rendered joints, not the gait planner's requested anchors.
const Bout = preload("res://bout.gd")
const KITS = [
	[0, 0, 0, 0, 0, 0],
	[1, 1, 1, 1, 1, 1],
	[2, 2, 2, 2, 2, 2],
	[3, 3, 3, 3, 3, 3],
	[1, 2, 3, 0, 2, 1],
	[3, 0, 1, 2, 1, 2]
]
const DT = 1. / 60.
var planted = 0
var slides = 0
var drift = 0.
var kicks = 0
var unsupported = 0
var landings = 0
var fast = 0
var stretched = 0


func observe(a, old):
	if a.down > 0 or old.down > 0 or a.broken[5] >= 0:
		return
	var kicking = a.state in Bout.KICKS and a.clock > a.entry and a.clock < a.duration - .025
	if kicking:
		kicks += 1
		if minf(a.pose[6].y, a.pose[14].y) > .135:
			unsupported += 1
	for j in 2:
		var i = 6 + j * 8
		var p = a.pose[i]
		var q = old.pose[i]
		if p.distance_to(a.pose[i - 2]) > 1.215 * Bout.Spec.leg_scale[a.kit[5]]:
			stretched += 1
		var ankle = a.pos + Basis(Vector3.UP, a.yaw) * p * a.height
		var prior = old.pos + Basis(Vector3.UP, old.yaw) * q * a.height
		if old.step == j and a.step == -1 and !kicking:
			landings += 1
			if (ankle - prior).slide(Vector3.UP).length() > .0167:
				fast += 1
		# Exclude kick pivots, but include interruptions and flinches.
		if p.y > .12501 or q.y > .12501 or kicking:
			continue
		planted += 1
		var toe = ankle + Basis(Vector3.UP, a.yaw + a.pose[i + 1].y).z * .23 * a.height
		var prev = prior + Basis(Vector3.UP, old.yaw + old.pose[i + 1].y).z * .23 * a.height
		var delta = toe.distance_to(prev)
		drift += delta
		slides += int(delta > .001)


func check_pivot(kit):
	var sim = Bout.new([kit, KITS[0]], 42)
	var a = sim.fighters[0]
	var toe = a.vol[0][11]
	# A small change in facing should not twist a loaded sole.
	a.yaw += .12
	Bout.Rig.plant(a, DT)
	a.pose = sim.sample(a)
	assert(Bout.Rig.shapes(a)[0][11].distance_to(toe) < .00001)
	# An extended high kick must keep the support toe fixed even at
	# intermediate replay samples. Leave the torso free to turn.
	sim.attack(0, "High kick")
	assert(a.side == 1)
	var yaw = a.pose[7].y
	for i in 25:
		a.clock = a.entry + a.exit * i / 24.
		var previous = a.pose.duplicate()
		a.pose = sim.sample(a)
		Bout.Rig.mix_pose(previous, a.pose, .5)
		var point = previous[6] + Basis.from_euler(previous[7]).z * .14
		var world = a.pos + Basis(Vector3.UP, a.yaw) * point * a.height
		assert(world.distance_to(toe) < .0001)
		assert(Bout.Rig.shapes(a)[0][11].distance_to(toe) < .00001)
	assert(absf(a.pose[7].y - yaw) > .6)


func check_fence(kit):
	var sim = Bout.new([kit, KITS[0]], 14)
	var a = sim.fighters[0]
	a.pos = Vector3(-3.25, 0, 0)
	sim.fighters[1].pos = Vector3(-1.44, 0, 0)
	sim.transition(a, "Retreat", 1.)
	# Run steering alone. It should brake without requiring hard wall
	# correction while the tangential path remains open.
	for i in 22:
		sim.motion(0, DT)
		assert(a.pos.x >= -3.36)
	assert(absf(a.pos.z) > .18)


func _init():
	for n in 24:
		@warning_ignore("integer_division")
		var pair = [KITS[n % 6], KITS[(n + 1 + n / 6) % 6]]
		var sim = Bout.new(pair, 711 + n)
		for i in 720:
			if sim.result >= 0:
				break
			var old = []
			for a in sim.fighters:
				old.append(
					{"pose": a.pose, "pos": a.pos, "yaw": a.yaw, "step": a.step, "down": a.down}
				)
			sim.tick(DT)
			for k in 2:
				observe(sim.fighters[k], old[k])
	print(
		"Toe drift >1 mm ",
		slides,
		"/",
		planted,
		" mean mm ",
		drift * 1000. / planted,
		". Unsupported kicks ",
		unsupported,
		"/",
		kicks,
		". Stretched legs ",
		stretched,
		". Fast landings ",
		fast,
		"/",
		landings
	)
	assert(planted > 1000 and slides < planted * .02)
	assert(kicks > 100 and unsupported == 0)
	assert(landings > 100 and fast < landings * .1)
	for kit in KITS:
		check_pivot(kit)
		check_fence(kit)
	print("PASS footwork, pivots, replay and fence steering across four sets and two hybrids")
	quit()
