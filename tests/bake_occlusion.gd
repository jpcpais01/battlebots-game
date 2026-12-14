extends SceneTree
# Bake onto each rigid assembly in its own coordinate system. Never include a
# neighbor from the test kit, as it might be replaced in the garage.
const Chassis = preload("res://chassis.gd")
const SAMPLES = 32
var directions = PackedVector3Array()


func sample_mesh(mesh):
	var data = mesh.surface_get_arrays(0)
	var positions = data[Mesh.ARRAY_VERTEX]
	var normals = data[Mesh.ARRAY_NORMAL]
	var surface = mesh.generate_triangle_mesh()
	var out = PackedVector2Array()
	for i in positions.size():
		var n: Vector3 = normals[i]
		var point: Vector3 = positions[i] + n * .0016
		var u = n.cross(Vector3.UP if absf(n.y) < .96 else Vector3.RIGHT).normalized()
		var frame = Basis(u, n.cross(u), n)
		var shadow := 0.
		var cavity := 0.
		for d in directions:
			var hit = surface.intersect_segment(point, point + frame * d)
			if hit:
				var dist = point.distance_to(hit.position)
				shadow += 1. - smoothstep(.008, .162, dist)
				cavity += 1. - smoothstep(.002, .035, dist)
		out.append(Vector2(shadow, cavity) / SAMPLES)
	return out


func _initialize():
	for i in SAMPLES:
		var r = sqrt((i + .5) / SAMPLES)
		var angle = i * 2.39996323
		directions.append(Vector3(r * cos(angle), r * sin(angle), sqrt(1. - r*r)) * .162)
	var bake = Resource.new()
	for maker in Chassis.Spec.GLOVES:
		var kit = [maker, maker, maker, maker, maker, maker]
		if maker == Chassis.Spec.FLARE:
			kit = [0,0,0,0,Chassis.Spec.FLARE,0]
		var bot = Chassis.new().build(kit, 0)
		for node in bot.find_children("*", "MeshInstance3D", true, false):
			if !node.has_meta("part_key"):
				continue
			var key = "mesh_%d" % node.get_meta("part_key")
			if maker == Chassis.Spec.FLARE and bake.has_meta(key):
				continue
			assert(!bake.has_meta(key))
			bake.set_meta(key, sample_mesh(node.mesh))
		bot.free()
		print("Baked ", bake.get_meta_list().size(), " surfaces")
	quit(ResourceSaver.save(bake, "res://occlusion.res", ResourceSaver.FLAG_COMPRESS))
