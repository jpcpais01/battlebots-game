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
var swings = 0
var rushed = 0
var peak_step = 0.
var toe_offs = 0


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
		if a.step == j and a.state in Bout.Ringcraft.MOBILE and old.state in Bout.Ringcraft.MOBILE and !a.blend_kick:
			# A fast change of direction should be absorbed by the
			# placement of the next step. Observe actual ankle motion.
			swings += 1
			var speed = ankle.distance_to(prior) / DT
			peak_step = maxf(peak_step, speed)
			rushed += int(speed > 7.)
			if old.step < 0 and old.heel[j] > .073 and a.phase < .16:
				toe_offs += 1
				assert(a.heel[j] >= .9 * old.heel[j])
				assert(ankle.y >= prior.y - .005)
		if old.step == j and a.step == -1 and !kicking and a.carry_boot.y <= 0.:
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
	var center = a.vol[0][11]
	var toe = a.feet[0] + Basis(Vector3.UP, a.foot_yaw[0]).z * .23 * a.height
	# A small change in facing should not twist a loaded sole.
	a.yaw += .12
	Bout.Rig.plant(a, DT)
	a.pose = sim.sample(a)
	assert(Bout.Rig.shapes(a)[0][11].distance_to(center) < .00001)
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
		var point = previous[6] + Basis.from_euler(previous[7]).z * .23
		var world = a.pos + Basis(Vector3.UP, a.yaw) * point * a.height
		assert(world.distance_to(toe) < .0001)
		# The sphere follows the boot as it rotates behind the fixed toe.
		var axis = Basis(Vector3.UP, a.yaw + a.pose[7].y).z
		var expected = toe - axis * .09 * a.height
		assert(Bout.Rig.shapes(a)[0][11].distance_to(expected) < .00001)
	assert(absf(a.pose[7].y - yaw) > .6)


func check_heel(kit):
	var sim = Bout.new([kit, KITS[0]], 19)
	var a = sim.fighters[0]
	var pivot = Vector3(0., -.123, [.251, .253, .255, .296][kit[5]])
	for j in 2:
		var anchor = a.feet[j] + Basis(Vector3.UP, a.foot_yaw[j]) * pivot * a.height
		a.heel[j] = .28
		var pose = sim.sample(a)
		var k = 6 + 8 * j
		var contact = pose[k] + Basis.from_euler(pose[k + 1]) * pivot
		assert(pose[k].y > .18)
		assert((a.pos + Basis(Vector3.UP, a.yaw) * contact * a.height).distance_to(anchor) < .00001)
		a.heel[j] = 0.
	return true


func check_drive(kit):
	# Isolate the weight transfer of a stationary cross. Pressure should
	# move onto the rear toe while the hips advance onto the front knee.
	var sim = Bout.new([kit, KITS[0]], 42)
	var a = sim.fighters[0]
	sim.attack(0, "Cross")
	var rig = Bout.Rig
	var toe = Vector3(0., -.123, rig.TOE[kit[5]])
	var anchor = a.feet[1] + Basis(Vector3.UP, a.foot_yaw[1]) * toe * a.height
	var rear = 0.
	var advance = 0.
	var peak = 0.
	while a.clock < a.duration:
		a.clock += DT
		var half = a.pose.duplicate()
		rig.plant(a, DT)
		a.pose = sim.sample(a, DT)
		a.vol = rig.shapes(a)
		rig.mix_pose(half, a.pose, .5)
		for pose in [half, a.pose]:
			var contact = pose[14] + Basis.from_euler(pose[15]) * toe
			var world = a.pos + Basis(Vector3.UP, a.yaw) * contact * a.height
			assert(world.distance_to(anchor) < .00001 and a.step == -1)
		if a.heel[1] >= .14:
			assert(rig.foot_pressure(a, 1).distance_to(anchor) < .00001)
		rear = minf(rear, a.transfer.z)
		advance = maxf(advance, a.transfer.z)
		peak = maxf(peak, a.heel[1])
	assert(peak > .24 and a.heel[1] < .01)
	assert(rear < -.01 and advance > .025)
	return true


func check_interruption(kit):
	var sim = Bout.new([kit, KITS[0]], 39)
	var a = sim.fighters[0]
	sim.transition(sim.fighters[1], "Block", 2.)
	sim.attack(0, "High kick")
	# Keep this a miss until the interruption at full extension.
	sim.fighters[1].pos.x = 3.
	while a.clock < a.entry + .88 * a.exit and a.state == "High kick":
		sim.tick(DT)
	var k = 9 if a.side < 0 else 18
	assert(a.state == "High kick" and a.vol[0][k + 2].y > 1.)
	sim.transition(a, "Stagger", .233)
	var peak_knee = 0.
	var peak_boot = 0.
	for i in 13:
		var prev = a.vol[0]
		sim.tick(DT)
		peak_knee = maxf(peak_knee, a.vol[0][k].distance_to(prev[k]))
		peak_boot = maxf(peak_boot, a.vol[0][k + 2].distance_to(prev[k + 2]))
	assert(peak_knee < .28 and peak_boot < .33)
	assert(a.vol[0][k + 2].y < .14)
	return true


func check_entry(kit, move: String, carry: bool, phase: float):
	# Launch off a real advancing step. Either the moving boot
	# drives on into the kick or it must first accept the weight.
	var sim = Bout.new([kit, KITS[0]], 73)
	var a = sim.fighters[0]
	sim.transition(a, "Step", 3.)
	sim.transition(sim.fighters[1], "Hold", 3.)
	for tick in 36:
		sim.tick(DT)
		if tick > 7 and a.step >= 0 and a.phase >= phase and a.phase < phase + .16:
			break
	assert(a.step >= 0 and a.phase <= .74)
	var j = a.step
	var index = 6 + 8 * j
	var last = a.pos + Basis(Vector3.UP, a.yaw) * a.pose[index] * a.height
	a.side = 1 - 2 * (j if carry else 1 - j)
	sim.attack(0, move)
	assert(a.state == move and (a.carry_boot.y > 0.) == carry)
	var rise = 0.
	while a.clock < a.entry * .9:
		sim.tick(DT)
		var boot = a.pos + Basis(Vector3.UP, a.yaw) * a.pose[index] * a.height
		if a.clock < .106:
			assert(boot.distance_to(last) < DT * (8. if carry else 7.))
		if carry:
			assert(boot.y >= last.y - .002 and a.pose[index].y > .132)
			rise += boot.y - last.y
		elif a.clock >= Bout.Rig.lift_time(a):
			assert(a.step == -1 and a.pose[index].y < .14)
		last = boot
	assert(!carry or rise > .095)
	return true


func check_fence(kit):
	var sim = Bout.new([kit, KITS[0]], 14)
	var a = sim.fighters[0]
	var edge = sim.fence_radius - Bout.Spec.APRON
	a.pos = Vector3(.11 - edge, 0, 0)
	sim.fighters[1].pos = Vector3(1.92 - edge, 0, 0)
	sim.transition(a, "Retreat", 1.)
	# Run steering alone. It should brake without requiring hard wall
	# correction while the tangential path remains open.
	for i in 22:
		sim.motion(0, DT)
		assert(a.pos.x >= -edge)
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
					{"pose": a.pose, "pos": a.pos, "yaw": a.yaw, "step": a.step,
						"down": a.down, "state": a.state, "heel": a.heel}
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
	print("Mobile swing samples ", swings, " rushed ", rushed, " peak m/s ", peak_step, " toe-offs ", toe_offs)
	assert(swings > 1000 and rushed < swings * .001 and toe_offs > 10)
	assert(planted > 1000 and slides < planted * .001)
	assert(stretched == 0)
	assert(kicks > 100 and unsupported == 0)
	assert(landings > 100 and fast < landings * .01)
	for kit in KITS:
		if !(check_heel(kit) and check_drive(kit) and check_interruption(kit)):
			quit(1)
			return
		for move in ["Push kick", "High kick", "Body kick", "Low kick"]:
			if !(check_entry(kit, move, true, .13) and check_entry(kit, move, true, .58)):
				quit(1)
				return
		if !check_entry(kit, "Low kick", false, .13):
			quit(1)
			return
		check_pivot(kit)
		check_fence(kit)
	print("PASS footwork, heel roll, strike transfer, interrupted kick, pivots, replay and fence steering across four sets and two hybrids")
	quit()
