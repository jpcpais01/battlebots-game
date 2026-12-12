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
	for i in hz:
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
	assert(land > 0 and separated and a.down < 1.)
	return heights


func check_bout():
	# Forge's powered right interrupts a Kite jab in seed 8.
	var sim = Bout.new([KITS[0], KITS[1]], 8)
	var a = sim.fighters[1]
	var landed = false
	var ticks = 0
	for i in 360:
		sim.tick(DT)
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
	assert(landed and ticks > 30 and max_head < .18 and max_knee < .16)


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


func run():
	for kit in KITS:
		for lift in [0., 1.52]:
			var reference = check_arc(kit, lift, 60)
			for hz in [30, 120]:
				var other = check_arc(kit, lift, hz)
				assert(reference.size() == other.size())
				for i in reference.size():
					assert(absf(reference[i] - other[i]) < .0001)
		check_deck(kit)
	# A swept helmet on the narrow chassis and a low-slung set of
	# legs under the full wing assembly both need additional clearance.
	check_deck([1, 3, 0, 3, 0, 1])
	check_deck([3, 1, 3, 2, 3, 3])
	check_bout()
	print("Peak head ", max_head, " knee ", max_knee, " lowest resting vertex ", low)
	print("PASS gravity, independent heel contact, interrupted strike, articulated reach and deck clearance")
	quit()
