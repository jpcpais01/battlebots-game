extends SceneTree
# Bake just the vertices that can touch a plane. Spherical and beveled
# cases keep all their support directions without building hulls on impact.
const Chassis = preload("res://chassis.gd")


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
			bot.free()
	print("Baked ", count, " support points across ", bake.get_meta_list().size(), " surfaces")
	quit(ResourceSaver.save(bake, "res://supports.res", ResourceSaver.FLAG_COMPRESS))
