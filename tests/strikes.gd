extends SceneTree
const Bout = preload("res://bout.gd")
const KITS = preload("res://tests/footwork.gd").KITS
const DT = 1. / 60.
var transitions = 0
var travel = 0.
var largest = 0.
var jumps = 0
var joint_ticks = 0
var joint_flips = 0
var max_bend = 0.
var max_turn = 0.


func check_path(kit, move, side):
	# Hold the root, aim and breathing clock steady to isolate the stroke.
	var sim = Bout.new([kit, KITS[0]], 27)
	var a = sim.fighters[0]
	sim.attack(0, move)
	a.side = side
	var facing = Basis(Vector3.UP, a.yaw)
	a.aim = a.pos + facing * Vector3(0, 2., 1.55) * a.height
	var at = 8 if side > 0 else 0
	var limb = at + (6 if move in Bout.KICKS else 2)
	var ready = sim.sample(a)
	a.clock = a.entry
	var launch = sim.sample(a)
	if move in Bout.KICKS:
		# Measure the fold relative to its socket. Bastion squats lower
		# during the load, so floor height alone hides part of the lift.
		var hanging = ready[at + 4].y - ready[at + 5].y
		var folded = launch[at + 4].y - launch[at + 5].y
		assert(hanging - folded > .14, move)
		assert(launch[limb].y > .25, move)
		assert(launch[14 - at].y < .126)
	if move == "Cross":
		# The pelvis has already turned forward while the chest is still loaded.
		var hip = launch.hip.basis.get_euler().y - ready.hip.basis.get_euler().y
		var chest = launch.chest.basis.get_euler().y - ready.chest.basis.get_euler().y
		assert(hip * side < -.03 and chest * side > .1)
	a.clock = a.entry + a.exit * .5
	var drive = sim.sample(a)
	a.clock = lerpf(a.entry + a.exit, Bout.Rig.reset_time(a), .5)
	var back = sim.sample(a)
	if move == "Hook" or move == "High kick":
		assert((drive[limb].x - back[limb].x) * side > .23, move)
	if move == "Uppercut":
		assert(back[limb].y > drive[limb].y + .26)
	if move in Bout.PUNCHES:
		# Compare the same fraction of recovery with the same full
		# extension. Nothing checks the empty swing, so the torso carries
		# on and the opposite arm opens to catch the extra rotation.
		a.connected = true
		a.clock = lerpf(a.entry + a.exit, Bout.Rig.reset_time(a), .5)
		var checked = sim.sample(a)
		var free = 10 - at
		assert(back.hip.origin.z > checked.hip.origin.z + .03)
		assert((checked[free].x - back[free].x) * side > .08)
		a.connected = false
	# Distinctive powered paths should survive a different arm/leg length
	# and mirrored stance even in the absence of drive particles.
	match move:
		"Piston Punch":
			assert(launch.ram == 0. and drive.ram > .025)
			assert(ready.hip.origin.y - launch.hip.origin.y > .14)
			assert(drive.hip.origin.z - back.hip.origin.z > .1)
		"Arc Flash":
			assert(launch[limb].y < 1.3 and back[limb].y > drive[limb].y + .4)
			assert(drive[limb].x * side > .47)
		"Pile Driver":
			assert(launch[limb].y > 2.34 and drive[limb].y > back[limb].y + .6)
		"Lance Strike":
			assert(launch.ram > .075 and drive.ram > .155)
			assert(drive[10 - at].x * -side > .47)
		"Rocket Knee":
			var length = Bout.Spec.leg_scale[kit[5]] * .595
			for i in 25:
				a.clock = lerpf(a.entry, Bout.Rig.reset_time(a), i / 24.)
				var stroke = sim.sample(a)
				for k in [at + 4, at + 5]:
					assert(absf(stroke[k].distance_to(stroke[k + 1]) - length) < .001)
			assert(drive[limb - 1].z - drive[limb].z > .3)
		"Cyclone Kick":
			assert(drive.spin * side < -1. and drive[limb].x * side > .75)
		"Quake Stomp":
			# Use an actual shin target for the descending phase.
			a.aim = a.pos + facing * Vector3(0, .61, 1.33) * a.height
			a.clock = a.entry + a.exit * .57
			var stamp = sim.sample(a)
			assert(launch[limb].y - stamp[limb].y > .35)
		"Comet Heel":
			assert(drive[limb + 1].x < -.89 and absf(drive[limb].x) < .17)
			if kit[5] == 3:
				a.clock = a.entry + a.exit
				a.pose = sim.sample(a)
				var boot = (Basis(Vector3.UP, a.yaw) * Basis.from_euler(a.pose[limb + 1])).z
				var heel = Bout.Rig.shapes(a)[0][11 if side < 0 else 20]
				var ankle = a.pos + facing * a.pose[limb] * a.height
				assert((heel - ankle).dot(boot) < -.04)
	# Both short interceptions and full extensions should settle back
	# into guard if the fighter opts out of an early combination.
	for stop in [.28, 1.]:
		a.connected = true
		a.strike_stop = stop
		a.clock = a.duration * Bout.Rig.CHAIN_AT
		var pose = sim.sample(a)
		for j in 16:
			assert(pose[j].distance_to(ready[j]) < .0001, move + " joint " + str(j))
		assert(pose.hip.is_equal_approx(ready.hip) and pose.chest.is_equal_approx(ready.chest))
		assert(pose.ram == 0. and pose.charge == 0.)
	return true


func observe(a, old):
	if a.flow and !a.blend_from.is_empty():
		# Switching hands must not shorten either arm or slide the
		# shoulder away from its socket on the rotating chest.
		var torso = a.pose.hip * a.pose.chest
		var body = a.kit[1]
		var arm = Bout.Spec.arm_scale[a.kit[3]] * .499
		for j in 2:
			var k = j * 8
			var socket = Vector3(Bout.Spec.span[body] * (2 * j - 1), Bout.Spec.socket_y[body], 0.)
			assert(a.pose[k].distance_to(torso * socket) < .00001)
			for i in [k, k + 1]:
				assert(absf(a.pose[i].distance_to(a.pose[i + 1]) - arm) < .001)
	# A kick can flip the balancing elbow even when the attacking leg
	# follows its intended arc. Check both wrists at replay half-ticks.
	var half = old.pose.duplicate()
	Bout.Rig.mix_pose(half, a.pose, .5)
	for k in [3, 11]:
		var forearm = half[k - 1] - half[k - 2]
		max_bend = maxf(max_bend, forearm.angle_to(Basis.from_euler(half[k]).z))
		var from = Basis.from_euler(old.pose[k]).get_rotation_quaternion()
		var to = Basis.from_euler(a.pose[k]).get_rotation_quaternion()
		max_turn = maxf(max_turn, from.angle_to(to))
	if old.state not in Bout.MOVES or old.state in Bout.GRABS:
		return
	var i = (8 if old.side > 0 else 0) + (4 if old.state in Bout.KICKS else 0)
	if a.clock == 0. and old.connected and a.state not in ["Stagger", "Down"]:
		var distance = a.pose[i + 2].distance_to(old.pose[i + 2])
		transitions += 1
		travel += distance
		largest = maxf(largest, distance)
		jumps += int(distance > .15)
	elif old.state == a.state:
		joint_ticks += 1
		joint_flips += int(a.pose[i + 1].distance_to(old.pose[i + 1]) > .45)


func check_helix():
	# A checked low kick in this combination used to snap back to the
	# mat in a single tick. Measure both links in the striker's space.
	const Fixtures = preload("res://tests/finishers.gd")
	var peak = Vector2.ZERO
	for maker in Bout.Spec.FACTORIES:
		for rival in Fixtures.PAIRS[0]:
			var kit = [maker, maker, maker, maker, maker, maker]
			var sim = Bout.new([kit, rival], 13)
			Fixtures.prepare(sim, 1)
			var a = sim.fighters[0]
			var sampled = 0
			for tick in 200:
				var prior = a.pose
				sim.tick(DT)
				if a.state == "Low kick" and a.connected and a.clock > Bout.Rig.swing_end(a):
					sampled += 1
					peak.x = maxf(peak.x, prior[13].distance_to(a.pose[13]))
					peak.y = maxf(peak.y, prior[14].distance_to(a.pose[14]))
				elif sampled > 0:
					break
			if sampled < 8:
				printerr("Missed Helix return ", kit, " vs ", rival)
				return false
	print("Helix peak knee / boot travel per tick ", peak)
	return peak.x < .24 and peak.y < .29


# Measure the actual point of impact, after targeting, motor lag and contact.
# A roundhouse cuts across with the shin while a push kick drives straight.
func check_kicks():
	for move in ["Low kick", "Body kick", "High kick", "Push kick"]:
		var count = 0
		var cut = 0.
		var back = 0.
		var belt = 0.
		var cover = 0.
		var lean = 0.
		for n in 24:
			@warning_ignore("integer_division")
			var sim = Bout.new([KITS[n % 6], KITS[(n * 5 + 2 + n / 6) % 6]], 342 + n)
			for i in 2:
				var f = sim.fighters[i]
				f.pos.x = (1.61 + n % 5 * .082) * (i - .5)
				f.feet.clear()
				sim.transition(f, "Block" if (n % 3) == 1 else "Hold", 2.)
			sim.tick(DT)
			var a = sim.fighters[0]
			sim.attack(0, move)
			a.side = 1 if n % 12 < 6 else -1
			var j = int(a.side > 0)
			var boot = 11 + 9 * j
			for tick in 60:
				sim.tick(DT)
				if a.state != move:
					break
				var p = a.pose
				for e in sim.events:
					if e[0] != "hit" or e[1] != 0:
						continue
					var torso = p.hip * p.chest
					var velocity = (a.vol[0][boot] - a.prev[0][boot]) / DT
					cut -= velocity.dot(Basis(Vector3.UP, a.yaw).x) * a.side
					back -= p[2 + 8 * j].z
					cover += p[10 - 8 * j].distance_to(torso * p.head * Bout.Rig.VISOR)
					belt -= p.hip.basis.get_euler().y * a.side
					lean -= torso.basis.get_euler().x
					count += 1
				if a.connected:
					break
		print(move, " n ", count, " lateral m/s ", cut / count, " hip ", belt / count)
		assert(count >= 20 and cover / count < .52, move)
		if move == "Push kick":
			assert(absf(cut / count) < 1.6 and back / count < 0.)
		else:
			assert(cut / count > 3. and back / count > -.03 and belt / count > .65, move)
			if move == "High kick":
				assert(back / count > .25 and lean / count > .38)
	return true


func _init():
	if !check_kicks():
		quit(1)
		return
	if !check_helix():
		quit(1)
		return
	for kit in KITS:
		for move in Bout.MOVES:
			if move not in Bout.GRABS:
				for side in [-1, 1]:
					if !check_path(kit, move, side):
						quit(1)
						return
	for n in 24:
		@warning_ignore("integer_division")
		var pair = [KITS[n % 6], KITS[(n + 1 + n / 6) % 6]]
		var sim = Bout.new(pair, 711 + n)
		for tick in 720:
			if sim.result >= 0:
				break
			var old = []
			for a in sim.fighters:
				old.append(
					{"state": a.state, "pose": a.pose, "side": a.side, "connected": a.connected}
				)
			sim.tick(DT)
			for i in 2:
				observe(sim.fighters[i], old[i])
	print(
		"Strike transitions ",
		transitions,
		" mean travel ",
		travel / transitions,
		" max ",
		largest,
		" jumps over .15 ",
		jumps,
		" joint travel over .45 ",
		joint_flips,
		"/",
		joint_ticks
	)
	assert(transitions > 100 and travel / transitions < .045 and jumps < transitions * .02)
	assert(joint_flips < joint_ticks * .001)
	print("Peak wrist bend ", rad_to_deg(max_bend), " degrees, peak tick turn ", rad_to_deg(max_turn))
	assert(max_bend < .421 and max_turn < PI * .5)
	print("PASS strike sequencing, distinct returns and recovery on four sets and two hybrids")
	quit()
