extends SceneTree
# Compare the lower bearing, the visible assembly and its swept center.
# Both sides are loaded from the same settled stance.
const Bout = preload("res://bout.gd")
const Rig = Bout.Rig
const KITS = preload("res://tests/footwork.gd").KITS + [
	[5, 5, 5, 5, 5, 5], [6, 6, 6, 6, 6, 6]
]
const DT := 1. / 60.


func check_load(kit, side):
	var sim = Bout.new([kit, kit], 912)
	var a = sim.fighters[0]
	for bot in sim.fighters:
		sim.transition(bot, "Hold", 3.)
	for tick in 29:
		sim.tick(DT)
	var rot = Basis(Vector3.UP, a.yaw)
	var along = Vector3.RIGHT * side
	var push = rot * (a.pose.hip.basis * along) * a.mass
	var driver = a.body.lumbar
	var speed = driver.velocity
	var rest = a.pose.chest.origin
	a.body.absorb(a, 0, a.vol[0][0], push, .32, false, false)
	assert((driver.velocity - speed).dot(along) > 1.)
	assert(driver.value.is_equal_approx(rest.slide(Vector3.UP) / Rig.COLUMN))
	var shift = 0.
	for tick in 12:
		var old = a.pose.duplicate()
		sim.tick(DT)
		var pose = a.pose
		var axis = pose.chest.origin
		assert(absf(axis.length() - Rig.COLUMN) < .00001)
		assert(axis.normalized().is_equal_approx(Rig.core_basis(pose).y))
		shift = maxf(shift, (axis - rest).dot(along))
		var hub = pose.hip * (Rig.core_basis(pose) * Rig.HUB)
		var mark = a.pos + Basis(Vector3.UP, a.yaw) * hub * a.height
		assert(mark.distance_to(a.vol[0][2]) < .00001)
		var live = driver.value
		var velocity = driver.velocity
		Rig.mix_pose(old, pose, .44)
		sim.sample(a)
		assert(driver.value == live and driver.velocity == velocity)
		assert(old.chest.origin.normalized().is_equal_approx(Rig.core_basis(old).y))
	assert(shift > .009 and shift < .105)
	a.body.reset()
	assert(!driver.primed and driver.velocity == Vector3.ZERO)
	return true


func _init():
	for kit in KITS:
		for side in [-1, 1]:
			if !check_load(kit, side):
				quit(1)
				return
	print("PASS waist load and return, hub position and replay across 16 mirrored impacts")
	quit()
