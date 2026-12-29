extends SceneTree
# Bake just the vertices that can touch a plane. Spherical and beveled
# cases keep all their support directions without building hulls on impact.
const Chassis = preload("res://chassis.gd")
var by_maker := {}


# The mat sees an assembly, including its rotating housings and guards,
# rather than a set of unmounted meshes. Union the Full and Eco shapes.
# Both players in a room must run the same physics regardless of detail.
func gather(bot, maker: int, bake: Resource):
	var mounts = [bot.hips, bot.core, bot.chest, bot.head] + bot.limbs[0] + bot.limbs[1]
	bot.pose({"down": 1.}, 0.)
	for node in bot.find_children("*", "MeshInstance3D", true, false):
		if !node.visible or !node.mesh.has_meta(&"hull_id"):
			continue
		var basis: Transform3D = node.transform
		var parent = node.get_parent()
		while parent not in mounts:
			basis = parent.transform * basis
			parent = parent.get_parent()
		var index: int = mounts.find(parent)
		if maker == Chassis.Spec.FLARE and index not in [6, 12]:
			continue
		var key := "hull_%d" % node.mesh.get_meta(&"hull_id")
		var id := "m%d_%d" % [maker, index]
		if !by_maker.has(id):
			by_maker[id] = PackedVector3Array()
		by_maker[id].append_array(basis * (bake.get_meta(key)[2] as PackedVector3Array))


func contacts() -> Error:
	var table = Resource.new()
	var count := 0
	for key in by_maker:
		var points: PackedVector3Array = by_maker[key]
		var active := {}
		for i in 648:
			var z := float(i % 9 - 4) / 4.
			var x := float((i / 9) % 9 - 4) / 4.
			var side := i / 81
			var view: Vector3 = [Vector3(x, z, 1), Vector3(x, z, -1), Vector3(x, 1, z), Vector3(x, -1, z),
				Vector3(1, x, z), Vector3(-1, x, z), Vector3(x * .22, z * .22, 1), Vector3(x * .22, z * .22, -1)][side]
			var far := -INF
			var contact := Vector3.ZERO
			for pt in points:
				var d: float = view.dot(pt)
				if d > far:
					far = d
					contact = pt
			active[contact] = true
		count += active.size()
		table.set_meta(key, PackedVector3Array(active.keys()))
	print("Baked ", count, " directions on ", by_maker.size(), " rigid mounts")
	return ResourceSaver.save(table, "res://floor_contacts.res", ResourceSaver.FLAG_COMPRESS)


func _initialize():
	var bake = Resource.new()
	var count := 0
	for fine in [true, false]:
		for maker in Chassis.Spec.GLOVES:
			var kit = [maker, maker, maker, maker, maker, maker]
			if maker == Chassis.Spec.FLARE:
				kit = [0, 0, 0, 0, Chassis.Spec.FLARE, 0]
			var bot = Chassis.new().build(kit, 0, fine)
			for node in bot.find_children("*", "MeshInstance3D", true, false):
				var mesh: Mesh = node.mesh
				if !mesh.has_meta(&"hull_id"):
					continue
				var key := "hull_%d" % mesh.get_meta(&"hull_id")
				if bake.has_meta(key):
					assert(maker == Chassis.Spec.FLARE)
					continue
				var shape := mesh.create_convex_shape(true, false)
				assert(shape and !shape.points.is_empty())
				bake.set_meta(key, [mesh.surface_get_array_len(0), mesh.get_aabb(), shape.points])
				count += shape.points.size()
			gather(bot, maker, bake)
			bot.free()
	print("Baked ", count, " support points across ", bake.get_meta_list().size(), " surfaces")
	var status := contacts()
	if status == OK:
		status = ResourceSaver.save(bake, "res://supports.res", ResourceSaver.FLAG_COMPRESS)
	quit(status)
