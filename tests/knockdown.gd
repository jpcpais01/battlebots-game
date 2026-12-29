extends SceneTree
# Controlled impulses isolate the landing from attack selection. Include a
# real interrupted strike, a broken arm and the visible armor at rest.
const Bout = preload("res://bout.gd")
const Chassis = preload("res://chassis.gd")
const KITS = preload("res://tests/footwork.gd").KITS
const DT = 1. / 60.
var max_head = 0.
var max_knee = 0.
var low = 1.


func _initialize():
	run.call_deferred()


func check_arc(kit, lift, hz):
	var sim = Bout.new([kit, KITS[1]], 78)
	var a = sim.fighters[0]
	var change = Vector3(-1.65, .19, -.57)
	a.vel = change.slide(Vector3.UP)
	a.broken[3] = 0
	a.fall = Bout.Knockdown.new(a, a.vol[0][0], a.mass * change, lift, DT)
	sim.transition(a, "Down", 1.77)
	assert(a.fall.post == 1)
	var start_y = a.pose.hip.origin.y * a.height
	var heights = PackedFloat32Array()
	var land = 0
	var separated = false
	for i in (hz * 3):
		var dt = 1. / hz
		a.fall.advance(a, dt, true)
		a.pose = sim.sample(a)
		var t = a.down_time
		var h = a.pose.hip.origin.y * a.height + a.air
		var floor_y = a.fall.rest.hip.origin.y * a.height
		if t < a.fall_span:
			var predicted = start_y + t * (a.fall.speed - 4.905 * t)
			assert(absf(h - predicted) < .00001)
			assert(a.down < 1.)
		elif t < a.fall.wake:
			assert(a.air == 0. and a.down == 1.)
			assert(h >= floor_y - .00001 and h < floor_y + .032)
			if land == 0:
				assert(t - a.fall_span < dt)
				separated = absf(a.pose[6].y - a.pose[14].y) > .07
			land += 1
		if (i + 1) * 30 % hz == 0:
			heights.append(h)
	assert(land > 0 and separated and a.down == 0.)
	return heights


func check_bout(jab_tick = 9):
	# Reproduce the interrupted jab directly. Footwork changes can
	# change which attack the AI chooses in a complete seeded bout.
	# At nine the jab gets through but exposes the forearm. At ten
	# the piston clips the elbow. One more tick puts the glove in
	# the path of the ram before either can land cleanly.
	var glove_clash = jab_tick >= 11
	var sim = Bout.new([KITS[0], KITS[1]], 17)
	for j in 2:
		var fighter = sim.fighters[j]
		fighter.pos.x = (j - .5) * 2.15
		fighter.feet.clear()
		sim.transition(fighter, "Block", 1.)
	sim.tick(DT)
	var a = sim.fighters[1]
	a.balance = .08
	sim.attack(0, "Piston Punch")
	var interrupted = false
	var landed = false
	var ticks = 0
	for i in 150:
		if i == jab_tick:
			sim.attack(1, "Jab")
		var striking = a.state == "Jab" and a.clock >= a.entry
		sim.tick(DT)
		for e in sim.events:
			if jab_tick == 10 and e[0] == "hit":
				assert(striking and e[1] == 0 and e[2] == "PISTON PUNCH" and e[10] == 5)
				assert(!e[5] and a.knocks == 0)
				return
			if glove_clash and e[0] == "hit":
				assert(striking and e[2] == "CLASH" and !e[5] and a.knocks == 0)
				return
			if e[0] == "hit" and e[5]:
				interrupted = striking and e[9] == "Piston Punch" and e[1] == 0
		if a.down == 0.:
			if landed:
				break
			continue
		if a.down_time > a.fall.wake:
			continue
		ticks += 1
		landed = landed or a.down == 1.
		assert(a.vol[0] == Bout.Rig.shapes(a)[0])
		max_head = maxf(max_head, a.vol[0][0].distance_to(a.prev[0][0]))
		for j in 2:
			var k = 9 + j * 9
			max_knee = maxf(max_knee, a.vol[0][k].distance_to(a.prev[0][k]))
			var offset = j * 8
			for link in [0, 1, 4, 5]:
				var length = .499 * Bout.Spec.arm_scale[a.kit[3]]
				if link >= 4:
					length = .595 * Bout.Spec.leg_scale[a.kit[5]]
				var span = a.pose[offset + link].distance_to(a.pose[offset + link + 1])
				assert(absf(span - length) < .003)
	assert(!glove_clash and interrupted and landed and ticks > 30 and max_head < .18 and max_knee < .16)


func minimum_y(node):
	var y = INF
	if node is MeshInstance3D and node.visible:
		var frame = node.global_transform
		for i in node.mesh.get_surface_count():
			for vertex in node.mesh.surface_get_arrays(i)[Mesh.ARRAY_VERTEX]:
				y = minf(y, (frame * vertex).y)
	for child in node.get_children():
		y = minf(y, minimum_y(child))
	return y


func check_deck(kit):
	var bot = Chassis.new().build(kit, 0)
	root.add_child(bot)
	for side in [-.86, 0., .86]:
		bot.pose({"down": 1., "fall_side": side}, 0.)
		var h = minimum_y(bot)
		low = minf(low, h)
		assert(h > -.014 and h < .015)
		for limb in bot.limbs:
			assert(minimum_y(limb[5]) < .017)
			assert(minimum_y(limb[2]) < .037)
	bot.free()


func check_recovery(kit, direction, missing = -1, bare = false):
	var sim = Bout.new([kit, KITS[0]], 11)
	sim.transition(sim.fighters[1], "Block", 5.)
	var a = sim.fighters[0]
	if missing >= 0:
		a.parts[5] = 0.
		a.broken[5] = missing
	if bare:
		# A stripped wrist is the only remaining upper contact.
		a.broken[3] = missing
		a.broken[4] = 1 - missing
		a.parts[3] = 0.
		a.parts[4] = 0.
	var change = Vector3(-1.65, .19, direction * .88)
	a.vel = change.slide(Vector3.UP)
	a.fall = Bout.Knockdown.new(a, a.vol[0][0], a.mass * change, 1.52, DT)
	a.stun = a.fall.wake + a.fall.rise_span
	sim.transition(a, "Down", a.stun + .024)
	var bot = Chassis.new().build(kit, 0)
	root.add_child(bot)
	bot.damage(a.parts, a.broken)
	var post = a.fall.post
	var last = []
	var planted = Vector3.ZERO
	var steps = []
	for tick in 165:
		var previous = a.pose
		sim.tick(DT)
		if !a.fall.rising:
			continue
		var t = a.fall.rise_time
		var first = a.fall.first_boot
		assert(first != missing)
		if a.fall.footfall >= 0:
			steps.append(a.fall.footfall)
		if t > .34 and t < .47:
			# The solver that takes over after the press needs this
			# elbow plane, even if a different arm was free earlier.
			var link = a.fall.post * 8
			var ray = (a.pose[link + 2] - a.pose[link]).normalized()
			var pole = (a.pose[link + 1] - a.pose[link]).slide(ray)
			assert(ray.dot(a.body.axes[a.fall.post]) > .999)
			assert(pole.normalized().dot(a.body.bends[a.fall.post]) > .999)
		if t <= .31:
			var glove = a.vol[0][7 + post * 9].slide(Vector3.UP)
			if planted == Vector3.ZERO:
				planted = glove
			assert(planted.distance_to(glove) < .008)
			var next = sim.frame()[0]
			if last:
				var pos = last[0].lerp(next[0], .5)
				var yaw = lerp_angle(last[1], next[1], .5)
				var k = post * 8
				var pose = last[2].duplicate()
				Bout.Rig.mix_pose(pose, next[2], .5)
				var tip = pose[k + 2]
				if !bare:
					tip += Basis.from_euler(pose[k + 3]).z * .063
				var world = pos + Basis(Vector3.UP, yaw) * tip * a.height
				assert(world.slide(Vector3.UP).distance_to(planted) < .008)
			last = next
		if t > .34 and t < .86:
			var boot = a.pos + Basis(Vector3.UP, a.yaw) * a.pose[first * 8 + 6] * a.height
			assert(boot.distance_to(a.feet[first]) < .001)
		for j in 2:
			var k = j * 8
			assert(previous[k + 5].distance_to(a.pose[k + 5]) < .22)
			assert(previous[k + 1].distance_to(a.pose[k + 1]) < .22)
			assert(previous[k + 2].distance_to(a.pose[k + 2]) < .16)
			var length = .595 * Bout.Spec.leg_scale[kit[5]]
			assert(absf(a.pose[k + 4].distance_to(a.pose[k + 5]) - length) < .003)
		if tick % 4 == 0:
			bot.position = a.pos
			bot.rotation.y = a.yaw
			bot.pose(a.pose, sim.clock)
			# Check rendered surfaces on either side of the handoff.
			var hand_y = minimum_y(bot.limbs[post][1 if bare else 2])
			var sole_y = minimum_y(bot.limbs[first][5])
			assert(minf(hand_y, sole_y) < .029 and minf(hand_y, sole_y) > -.02)
		# Simulate a small shove and turn during the push. The replay
		# samples and the next live sample must keep the planted wrist.
		if t > .14 and t < .17:
			a.pos.x += .008
			a.yaw += .004
		if a.down == 0.:
			assert(a.down_time - a.fall.rise_begin >= .94)
			assert(a.down_time - a.fall.rise_begin < a.fall.rise_span + DT + .00001)
			break
	assert(a.down == 0. and planted != Vector3.ZERO)
	assert(steps == ([0, 1] if missing < 0 else [1 - missing]))
	bot.free()


func check_finish():
	# A KO stays down. A points decision during the rise must not
	# teleport a fighter back to the reclining pose.
	for knockout in [true, false]:
		var sim = Bout.new([KITS[2], KITS[3]], 30)
		var a = sim.fighters[0]
		sim.transition(sim.fighters[1], "Block", 5.)
		a.fall = Bout.Knockdown.new(a, a.vol[0][0], Vector3.LEFT * a.mass, 0., DT)
		sim.transition(a, "Down", 1.77)
		a.stun = 1.746
		for tick in 154:
			if tick == (0 if knockout else 76):
				sim.result = 1
			sim.tick(DT)
			if tick > 74:
				assert(a.vol[0][0].distance_to(a.prev[0][0]) < .16)
		assert(a.fall.rising != knockout)
		assert(a.down == (1. if knockout else 0.))


# Changing only the application point must change rotation and the
# order of contacts without rewriting the ballistic path of the hips.
func angular_track(y, hz, thrown):
	var sim = Bout.new([KITS[0], KITS[1]], 78)
	var a = sim.fighters[0]
	var impulse = Vector3(-1.65, 0., -.65)
	a.vel = impulse
	var point = a.pos + Vector3.UP * y
	var fall = Bout.Knockdown.new(a, point, impulse * a.mass, 1.52 if thrown else 0., DT)
	a.fall = fall
	sim.transition(a, "Down", 1.77)
	var samples = PackedVector3Array()
	var loss = 0.
	for i in hz:
		var dt = 1. / hz
		fall.advance(a, dt, false)
		loss += fall.friction(a.down_time, a.fall_span, dt)
		var p = sim.sample(a)
		if a.down_time < .145 and !thrown:
			assert(absf(p[6 + fall.loaded * 8].y - .125) < .001)
		if (i + 1) * 30 % hz == 0:
			samples.append(Vector3(fall.pitch, fall.bank, loss))
			samples.append((p.hip * p.chest * p.head).origin)
			for k in [1, 2, 5, 6, 9, 10, 13, 14]:
				samples.append(p[k])
	assert(fall.shoulder_contact >= a.fall_span)
	assert(fall.shoulder_contact < fall.wake)
	return samples


func check_dynamics():
	for thrown in [true, false]:
		for height in [.48, 1.94]:
			var reference = angular_track(height, 60, thrown)
			for hz in [30, 120]:
				var samples = angular_track(height, hz, thrown)
				assert(samples.size() == reference.size())
				for i in samples.size():
					assert(samples[i].distance_to(reference[i]) < .0002)
	var high = angular_track(1.94, 60, false)
	var low_hit = angular_track(.48, 60, false)
	assert(high[50].x > low_hit[50].x + .24)
	# Contact occurs between samples. Free flight decelerates at g,
	# followed by a much smaller rebound from the first impact.
	var fall = Bout.Knockdown
	assert(is_equal_approx(fall.drop_height(.5, 0., 9.81, .2, .14), .3038))
	var impact = sqrt(1. / 9.81)
	assert(fall.drop_height(.5, 0., 9.81, impact + .032, .14) > .005)
	assert(fall.drop_height(.5, 0., 9.81, impact + .16, .14) == 0.)
	print("PASS angular impulse, loaded heel, contact friction and joint paths at 30/60/120 Hz")


# Measure world-space travel, not the solver's requested angles. Keep
# stance, kit and seed identical and vary one input to the impulse.
func launch(kit, velocity: Vector3, height: float):
	var sim = Bout.new([kit, KITS[2]], 9)
	var a = sim.fighters[0]
	var frame = Basis(Vector3.UP, a.yaw)
	a.vel = frame * velocity
	var point = a.pos + Vector3.UP * height * a.height
	var fall = Bout.Knockdown.new(a, point, a.vel * a.mass, 0., DT)
	a.fall = fall
	sim.transition(a, "Down", 1.77)
	sim.transition(sim.fighters[1], "Block", 3.)
	a.stun = 1.746
	var trace = {}
	for i in 67:
		sim.tick(DT)
		if i == 14:
			trace.tilt = (a.pose.hip * a.pose.chest).basis.y.y
			trace.boot = maxf(a.pose[6].y, a.pose[14].y)
		if a.down_time >= fall.wake - DT:
			break
	assert(fall.first_pad >= 0 and fall.closing_speed > 0.)
	assert(fall.shoulder_contact >= a.fall_span and fall.shoulder_contact < fall.wake)
	trace.pad = fall.first_pad
	trace.delay = fall.shoulder_contact - a.fall_span
	trace.head = frame.transposed() * (a.vol[0][0] - fall.origin)
	return trace


func check_pad_timing():
	# Both supports cross the mat in one tick. The slower shoulder
	# crosses 6 ms before the sample, the faster one only 1 ms before.
	# Reversing the pad order must preserve contact time and material.
	for first in 2:
		var sim = Bout.new([KITS[3], KITS[2]], 9)
		var a = sim.fighters[0]
		var fall = Bout.Knockdown.new(a, a.vol[0][0], Vector3.LEFT * a.mass, 0., DT)
		var t = a.fall_span
		var center = fall.pelvis(a, t, 1., 1.) * fall.rest.chest.origin
		var inv = fall.trunk(1.).transposed()
		fall.back_pads.clear()
		fall.pad_height.clear()
		for i in 2:
			var speed = 3. if i == first else 6.
			var y = -speed * (.006 if i == first else .001)
			fall.back_pads.append(inv * Vector3((i * 2 - 1) * .45, y - center.y, -.28))
			fall.pad_height.append(y + speed * Bout.Knockdown.H)
			fall.shell_slots[i] = 3 if i == first else 1
		fall.catch_pads(a, t, 0.)
		assert(fall.first_pad == first and fall.first_shell == 3)
		assert(absf(fall.catch_time - (t - .006)) < .00001)
		assert(absf(fall.closing_speed - 3. * a.height) < .001)


func check_direction(kit):
	var left = launch(kit, Vector3(-2., 0., -.75), 2.1)
	var right = launch(kit, Vector3(2., 0., -.75), 2.1)
	assert(left.pad == 0 and right.pad == 1)
	assert(left.head.x < -1.3 and right.head.x > 1.3)
	var weak = launch(kit, Vector3(0., 0., -.72), 2.1)
	var strong = launch(kit, Vector3(0., 0., -3.1), 2.1)
	assert(strong.tilt < weak.tilt - .4 and strong.head.z < weak.head.z - .75)
	var sweep = launch(kit, Vector3(0., 0., -1.6), .35)
	var high = launch(kit, Vector3(0., 0., -1.6), 2.1)
	assert(sweep.delay > high.delay + .1 and sweep.boot > high.boot + .115)


# A long finisher launch used to lock the trunk horizontal at the
# apex and hold it there until touchdown. Measure actual rotation and
# the delay between the back plate catching and the pelvis settling.
func check_flight(kit):
	var sim = Bout.new([kit, KITS[0]], 17)
	var a = sim.fighters[0]
	a.vel = Basis(Vector3.UP, a.yaw) * Vector3(.35, 0., -2.64)
	var fall = Bout.Knockdown.new(a, a.vol[0][0], a.vel * a.mass, 4.93, DT)
	a.fall = fall
	sim.transition(a, "Down", 1.77)
	var last = (a.pose.hip * a.pose.chest).basis.y
	var turn = 0.
	var returned = false
	var rocking = 0.
	for i in 106:
		fall.advance(a, DT, false)
		var p = fall.sample(a)
		var axis = (p.hip * p.chest).basis.y
		var time = a.down_time / a.fall_span
		if time > .43 and time < .78:
			var travel = last.angle_to(axis)
			assert(travel > .006 and travel < .068)
			turn += travel
		if fall.catch_time >= 0.:
			returned = returned or fall.angular_speed < -.3
			rocking = maxf(rocking, absf(fall.recoil))
		for k in [0, 8]:
			var arm = .499 * Bout.Spec.arm_scale[kit[3]]
			assert(absf(p[k + 1].distance_to(p[k]) - arm) < .003)
			assert(absf(p[k + 1].distance_to(p[k + 2]) - arm) < .003)
		last = axis
	assert(turn > .32 and returned)
	assert(fall.catch_time > .78 * a.fall_span and fall.catch_time <= fall.shoulder_contact)
	assert(fall.shoulder_contact < fall.wake and fall.sample(a) == fall.rest)
	if fall.first_pad in [0, 1]:
		assert(rocking > .004)


# Start at the same head impact and track the loaded boot in world space.
func carry(speed, hz):
	var a = Bout.new([KITS[0], KITS[1]], 912).fighters[0]
	var dt = 1. / hz
	a.vel = Vector3.LEFT * speed
	var fall = Bout.Knockdown.new(a, a.vol[0][0], a.vel * a.mass, 0., dt)
	var index = 6 + 8 * fall.loaded
	var patch = a.pos + Basis(Vector3.UP, a.yaw) * a.pose[index] * a.height
	var origin = a.pos
	var coasting = 0.
	for i in hz:
		var previous = a.vel.length()
		fall.advance(a, dt, false)
		fall.coast(a, dt)
		var t = a.down_time
		if t < a.fall_span:
			var foot = a.pos + Basis(Vector3.UP, a.yaw) * fall.sample(a)[index] * a.height
			if foot.y < .15:
				assert(foot.slide(Vector3.UP).distance_to(patch.slide(Vector3.UP)) < .025)
			if t - dt >= fall.support_span:
				assert(is_equal_approx(previous, a.vel.length()))
				coasting += dt
		elif t - dt < a.fall_span:
			assert(previous > speed - .5 and a.vel.length() < previous - .5)
	assert(coasting > .15 and a.vel.length() < .001)
	return origin.x - a.pos.x


# Follow the whole count, including the instant a successful roll
# hands a moving pose off to the final stand.
func check_attempts(maker, missing, stand_at = 0):
	var kit = [maker, maker, maker, maker, maker, maker]
	var sim = Bout.new([kit, KITS[1]], 78)
	var a = sim.fighters[0]
	if missing:
		a.broken[3] = 0
		a.broken[4] = 0
		a.broken[5] = 1
	var fall = Bout.Knockdown.new(a, a.vol[0][0], a.mass * Vector3(-1.65, .19, -.57), 0., DT)
	a.fall = fall
	sim.transition(a, "Down", 1.77)
	fall.begin_count(74 + maker, .55)
	var last = a.pose
	var shifts = 0
	var held = 0
	var cues = 0
	var beat = 0
	for i in 680:
		var change = fall.next_shift
		var recover = stand_at > 0 and a.down_time - a.fall_span >= stand_at
		fall.advance(a, DT, recover)
		Bout.Rig.plant(a, DT, false)
		var pose = sim.sample(a, DT)
		a.pose = pose
		if !fall.working:
			last = pose
			continue
		if fall.rising and a.down <= 0.:
			for k in [0, 8]:
				assert(pose[k + 2].distance_to(last[k + 2]) < .066)
				assert(pose[k + 1].distance_to(last[k + 1]) < .066)
			break
		assert(fall.brace_arm != a.broken[3] and fall.first_boot != a.broken[5])
		shifts += int(change != fall.next_shift)
		if a.down_time - a.fall_span >= beat + 1 and beat < 9:
			beat += 1
			held += int(fall.rise_time > .012)
		if fall.impact_cue > 0.:
			assert(fall.rise_time == 0.)
			cues += 1
		for k in [0, 8]:
			for n in [1, 2, 5, 6]:
				assert(pose[k+n].distance_to(last[k+n]) < (.19 if fall.rising else .11))
			var axis = Basis.from_euler(pose[k+3]).transposed().y
			if k != a.broken[4]*8 and !fall.rising:
				assert(pose[k+2].y >= Bout.Rig.glove_depth(maker, axis) - .008)
		last = pose
	if stand_at > 0:
		assert(fall.rising and a.down <= 0.)
	else:
		assert(beat == 9 and held >= 6 and shifts > 10)
		assert(last == fall.rest and a.down == 1.)
	return cues


func check_tucked_arm(maker, side):
	# A return can drop a shoulder drive with the wrist jammed only
	# centimetres from the shoulder. Crossing that joint must not
	# invert the elbow, even with a long forearm.
	var kit = [maker, maker, maker, maker, maker, maker]
	for arc in 6:
		var sim = Bout.new([kit, KITS[0]], 96 + arc)
		var a = sim.fighters[0]
		var k = side * 8
		var s = side * 2 - 1
		var theta = .01 + arc * PI / 3.
		var length = .499 * Bout.Spec.arm_scale[maker]
		var ray = Vector3(s * cos(theta), .08, sin(theta)).normalized()
		var p = a.pose
		p[k + 2] = p[k] + ray * .045
		p[k + 1] = Bout.Rig.joint(p[k], p[k + 2], Vector3(s * .23, -1., -.53), length)
		p[k + 3] = Bout.Rig.seat_wrist(p[k + 1], p[k + 2], p[k + 3], .24)
		a.vol = Bout.Rig.shapes(a)
		a.prev = a.vol
		var change = Vector3(-1.89, .18, -.82 * s)
		a.vel = change.slide(Vector3.UP)
		a.fall = Bout.Knockdown.new(a, a.vol[0][9], a.mass * change, 0., DT)
		sim.transition(a, "Down", 2.)
		for i in 28:
			a.fall.advance(a, DT, false)
			var last = p
			p = sim.sample(a)
			assert(p[k + 1].distance_to(last[k + 1]) < .34)
			for j in [k, k + 1]:
				assert(absf(p[j].distance_to(p[j + 1]) - length) < .001)


func run():
	check_pad_timing()
	var cues = 0
	for maker in Bout.Spec.FACTORIES:
		for side in 2:
			check_tucked_arm(maker, side)
		for missing in [false, true]:
			cues += check_attempts(maker, missing)
			check_attempts(maker, missing, 1 + maker)
	assert(cues > 0)
	print("PASS continuous recovery, missing supports, landing cues, stand and count-out across six factories")
	var light = carry(1.2, 60)
	var heavy = carry(2.4, 60)
	assert(light > .36 and heavy > light + .52)
	for hz in [30, 120]:
		assert(absf(carry(1.2, hz) - light) < .002)
		assert(absf(carry(2.4, hz) - heavy) < .002)
	print("PASS boot lock and carry at 30/60/120 Hz ", light, " m and ", heavy, " m")
	check_dynamics()
	for maker in 4:
		check_flight(KITS[maker])
	print("PASS airborne rotation, arm reach, impact recoil and failed recovery")
	for kit in KITS:
		check_direction(kit)
		for lift in [0., 1.52]:
			var reference = check_arc(kit, lift, 60)
			for hz in [30, 120]:
				var other = check_arc(kit, lift, hz)
				assert(reference.size() == other.size())
				for i in reference.size():
					assert(absf(reference[i] - other[i]) < .0001)
		check_deck(kit)
		for direction in [-1, 1]:
			check_recovery(kit, direction)
	for lost in 2:
		check_recovery(KITS[3], 1, lost)
		check_recovery(KITS[2], -1, lost)
		for maker in Bout.Spec.FACTORIES:
			var full_kit = [maker, maker, maker, maker, maker, maker]
			check_recovery(full_kit, 1 - 2 * lost, lost, true)
	check_finish()
	# A swept helmet on the narrow chassis and a low-slung set of
	# legs under the full wing assembly both need additional clearance.
	check_deck([1, 3, 0, 3, 0, 1])
	check_deck([3, 1, 3, 2, 3, 3])
	check_bout(12)
	check_bout(11)
	check_bout(10)
	check_bout()
	print("Peak head ", max_head, " knee ", max_knee, " lowest resting vertex ", low)
	print("PASS impact direction, shoulder order, skid distance, sweeps, gravity, independent heel contact, interrupted strike, articulated reach, planted recovery and deck clearance")
	quit()
