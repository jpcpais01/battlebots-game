extends SceneTree
# Check real visible part transforms against the deck. Use each mesh's
# full support points here, independent of the smaller mount table.
const Bout = preload("res://bout.gd")
const Chassis = preload("res://chassis.gd")
const SHELLS = preload("res://supports.res")
const DT := 1. / 60.
const KITS = preload("res://tests/footwork.gd").KITS + [
	[5, 5, 5, 5, 5, 5], [6, 6, 6, 6, 6, 6], [1, 6, 1, 3, 4, 0],
	[3, 1, 3, 2, 3, 3], [6, 1, 0, 2, 0, 5], [5, 6, 1, 1, 3, 6]
]
var deepest := INF
var highest := -INF
var live := INF
var samples := 0


func _initialize():
	run.call_deferred()


func parts(bot) -> Array:
	var hulls := []
	for node in bot.find_children("*", "MeshInstance3D", true, false):
		if !node.is_visible_in_tree() or !node.mesh.has_meta(&"hull_id"):
			continue
		var key := "hull_%d" % node.mesh.get_meta(&"hull_id")
		assert(SHELLS.has_meta(key))
		var hull = SHELLS.get_meta(key)
		assert(node.mesh.surface_get_array_len(0) == hull[0])
		# Swept upper arms and elbow vanes can carry the trunk.
		var support = bot.hips.is_ancestor_of(node)
		for limb in bot.limbs:
			support = support or limb[0].is_ancestor_of(node) or limb[1].is_ancestor_of(node)
		hulls.append([node, hull[2], support])
	assert(!hulls.is_empty())
	return hulls


func measure(hulls: Array, air: float, rest: bool):
	var belly := INF
	for hull in hulls:
		var mount: Transform3D = hull[0].global_transform
		var normal := mount.basis.transposed().y
		var contact := INF
		for pt in hull[1]:
			contact = minf(contact, normal.dot(pt))
		contact += mount.origin.y + air
		deepest = minf(deepest, contact)
		if hull[2]:
			belly = minf(belly, contact)
	if rest:
		highest = maxf(highest, belly)
	samples += 1


func drop(n: int, fine: bool):
	var kit = KITS[n]
	var bot = Chassis.new().build(kit, 0, fine)
	root.add_child(bot)
	var hulls := parts(bot)
	for direction in [-.94, -.4, 0., .45, .87]:
		bot.pose({"down": 1., "fall_side": direction}, 0.)
		measure(hulls, 0., true)
	var sim = Bout.new([kit, KITS[0]], 821 + n)
	var a = sim.fighters[0]
	sim.transition(sim.fighters[1], "Hold", 6.)
	sim.attack(0, ["Cross", "Body kick", "Arc Flash", "Low kick"][n % 4])
	for tick in 8 + n:
		sim.tick(DT)
	var change := Vector3(-1.28 - .18 * n, .34, sin(1.38 * n) * 2.)
	a.vel = change.slide(Vector3.UP)
	a.fall = Bout.Knockdown.new(a, a.vol[0][n % 3], a.mass * change, 1.57 if n % 2 else 0., DT)
	a.stun = a.fall.wake + a.fall.rise_span
	sim.transition(a, "Down", a.stun + .024)
	for tick in 180:
		sim.tick(DT)
		if !a.fall:
			break
		bot.pose(a.pose, tick * DT)
		measure(hulls, a.air, false)
	bot.free()


func check_treads(kit):
	var mat = Bout.Rig.MatContact
	for move in ["Low kick", "Reap Kick", "Quake Stomp"]:
		var sim = Bout.new([kit, KITS[2]], 123)
		var a = sim.fighters[0]
		sim.transition(sim.fighters[1], "Hold", 4.)
		sim.attack(0, move)
		for frame in 64:
			sim.tick(DT)
			for j in 2:
				var k := 4 + 8 * j
				var p = a.pose
				var ankle: Vector3 = p[k + 2]
				var tread := ankle.y + .005 - mat.depth(kit[5], mat.BOOT, j, p[k + 3])
				var shin := mat.shaft(kit[5], mat.SHIN, j, p[k + 1], ankle, p[19 + j * 4])
				live = minf(live, minf(tread, shin.y) * a.height + a.air)


func run():
	for n in KITS.size():
		check_treads(KITS[n])
		for fine in [true, false]:
			drop(n, fine)
	print("Deck samples ", samples, " lowest fall ", deepest, " highest rest ", highest, " lowest live ", live)
	assert(samples > 2000 and highest < .03 and deepest > -.025 and live > -.01)
	print("PASS planted, sweeping and stomping soles, fitted back supports, launch, rest and rise in Full and Eco")
	quit()
