extends SceneTree
# Contact regression independent of frame rate. Exercise both baked part
# hulls and unfamiliar geometry, including the last metre by the fence.
const Path = preload("res://loose_motion.gd")
const Chassis = preload("res://chassis.gd")
const Y := Vector3.UP


func _initialize():
	var catalog := {}
	for fine in [true, false]:
		for maker in Chassis.Spec.GLOVES:
			var kit := [maker, maker, maker, maker, maker, maker]
			if maker == Chassis.Spec.FLARE:
				kit = [0, 0, 0, 0, maker, 0]
			var bot = Chassis.new().build(kit, 0, fine)
			for node in bot.find_children("*", "MeshInstance3D", true, false):
				var mesh: Mesh = node.mesh
				if !mesh.has_meta("hull_id"):
					continue
				var key := "hull_%d" % mesh.get_meta("hull_id")
				assert(Path.HULLS.has_meta(key), key)
				var record = Path.HULLS.get_meta(key)
				assert(mesh.surface_get_array_len(0) == record[0] and mesh.get_aabb().is_equal_approx(record[1]), key)
				catalog[key] = true
			bot.free()
	assert(catalog.size() == Path.HULLS.get_meta_list().size())
	print("PASS ", catalog.size(), " baked support clouds match Full and Eco geometry")
	var baseline = lob(60, Vector3.ZERO, Vector3(.74, .41, 0.))
	for fps in [24, 30, 75, 120]:
		var alternate = lob(fps, Vector3.ZERO, Vector3(.74, .41, 0.))
		assert(baseline.tape == alternate.tape and baseline.points == alternate.points)
	var opposite = lob(60, Vector3.ZERO, Vector3(-.32, -.18, -.03))
	assert(opposite.at(.18).basis.y.distance_to(baseline.at(.18).basis.y) > .27)
	var fence = lob(30, Vector3(3.43, 0., 0.), Vector3(.74, .41, 0.))
	assert(fence.points[0][2] != Y)
	assert(fence.at(.79).origin.x < fence.at(.43).origin.x)
	print("PASS off-center release, gravity, rebound, friction, cage deflection, support and replay from 24 to 120 Hz")
	quit()


func lob(fps: int, offset: Vector3, lever: Vector3):
	var bounds := []
	var meshes := []
	var vertices := PackedVector3Array()
	for i in 2:
		var block := BoxMesh.new()
		block.size = Vector3(.43, .21, .316) if i else Vector3(.215, .64, .29)
		var parent := Transform3D(Basis.IDENTITY, Vector3(.24, -.20, .018) if i else Vector3.ZERO)
		meshes.append(block)
		bounds.append([parent, block.get_aabb()])
		vertices.append_array(parent * block.surface_get_arrays(0)[Mesh.ARRAY_VERTEX])
	var start := Transform3D(Basis.IDENTITY, offset + Y * 1.8)
	var path := Path.new(bounds, meshes, start, 8.7, Vector3(.24, -.20, .018),
			start.origin + lever, Vector3(.15, .41, .26), Vector3(3.91, .21, -.47))
	var initial_center := path.pos
	var initial_speed := path.speed
	for i in 4 * fps:
		path.advance(float(i) / fps, 4.85)
		if path.ready:
			break
	assert(path.ready and !path.points.is_empty())
	var sample := path.at(.15)
	var expected := initial_center + initial_speed * .15 - Y * 4.905 * .15 * .15
	assert((sample * path.center).distance_to(expected) < .00001)
	var worst := 0.
	for frame in path.tape:
		for point in frame * vertices:
			worst = minf(worst, point.y)
	assert(worst > -.001)
	var contact := path.at(path.first)
	path.advance(22., 4.85)
	assert(path.at(path.first) == contact)
	assert(path.first > .3 and path.first < 1.05)
	assert(path.at(10.).is_equal_approx(path.tape.back()))
	return path
