extends SceneTree
const Rig = preload("res://rig.gd")
const Spec = preload("res://spec.gd")


func _initialize():
	if not OS.get_environment("XDG_DATA_HOME").begins_with("/tmp/bb-test-"):
		printerr("Please run using XDG_DATA_HOME=$(mktemp -d /tmp/bb-test-XXXXXX)")
		quit(2)
		return
	test.call_deferred()


func check_rigs():
	# Exercise all slot combinations without constructing thousands of meshes.
	for code in 54432:
		var id = code
		var kit = []
		for i in 6:
			var choices = Spec.GLOVES if i == 4 else Spec.FACTORIES
			kit.append(choices[id % choices.size()])
			@warning_ignore("integer_division")
			id /= choices.size()
		var pose = Rig.solve(kit, {}, .52)
		var guard = Rig.solve(kit, {"guard": 1.}, .73)
		var volumes = Rig.shapes({
			"kit": kit, "pose": pose, "pos": Vector3.ZERO, "air": 0., "height": 1.,
			"yaw": 0., "broken": [-1, -1, -1, -1, -1, -1]
		})
		# A long trailing arm must clear even the widest knee and hip.
		for fist in [7, 16]:
			for bone in [1, 2, 8, 9, 17, 18]:
				var gap = volumes[0][fist].distance_to(volumes[0][bone])
				assert(gap >= volumes[1][fist] + volumes[1][bone])
		for frame in [pose, guard]:
			var chest = frame.hip * frame.chest
			assert(is_equal_approx(frame.head.origin.y, Spec.neck[kit[1]]))
			for j in 2:
				var k = j * 8
				var socket = chest * Vector3(Spec.span[kit[1]] * (2 * j - 1), Spec.socket_y[kit[1]], 0)
				assert(frame[k].is_equal_approx(socket))
				for m in 8:
					assert(frame[k + m].is_finite())
				var forearm = frame[k + 2] - frame[k + 1]
				var axis = Basis.from_euler(frame[k + 3]).z
				assert(axis.angle_to(forearm) < (.0001 if frame == pose else .341))
				assert(frame[k].distance_to(frame[k + 2]) <= Spec.arm_scale[kit[3]])
				assert(is_equal_approx(frame[k + 6].y, .125))
	return true


# Count the submitted index stream, including hidden mechanisms, rather
# than unique positions. Paint, poses and mesh batching must survive a swap.
func mesh_stats(bot):
	var count = 0
	var meshes = bot.find_children("*", "MeshInstance3D", true, false)
	for node in meshes:
		var mesh = node.mesh
		assert(mesh.get_surface_count() == 1)
		var indices = mesh.surface_get_array_index_len(0)
		count += (indices if indices > 0 else mesh.surface_get_array_len(0)) / 3
		var arrays = mesh.surface_get_arrays(0)
		if node.has_meta("part_key"):
			var shade = arrays[Mesh.ARRAY_TEX_UV2]
			assert(shade != null and shade.size() == arrays[Mesh.ARRAY_VERTEX].size())
			for pair in shade:
				assert(pair.is_finite() and pair.x >= pair.y and pair.x <= 1. and pair.y >= 0.)
		for point in arrays[Mesh.ARRAY_VERTEX]:
			assert(point.is_finite())
		for normal in arrays[Mesh.ARRAY_NORMAL]:
			assert(normal.is_finite() and normal.length_squared() > .9)
	return [count, meshes.size()]


func check_detail():
	var keys = {}
	for maker in Spec.FACTORIES:
		var kit = [maker, maker, maker, maker, maker, maker]
		var eco = preload("res://chassis.gd").new().build(kit, 0, false)
		var full = preload("res://chassis.gd").new().build(kit, 0, true)
		for node in full.find_children("*", "MeshInstance3D", true, false):
			if node.has_meta("part_key"):
				var key = node.get_meta("part_key")
				assert(!keys.has(key))
				keys[key] = node.mesh.surface_get_arrays(0)[Mesh.ARRAY_TEX_UV2]
		# UVs beyond the lens and label tile address pressed surface
		# detail. Every kit must stay on its own row of the atlas.
		var tooled = 0
		for node in full.find_children("*", "MeshInstance3D", true, false):
			if !node.has_meta("part_key"):
				continue
			for uv in node.mesh.surface_get_arrays(0)[Mesh.ARRAY_TEX_UV]:
				assert(uv.is_finite())
				if uv.x > 1.:
					var row = Spec.FACTORIES.find(maker)
					assert(uv.x <= 2. and uv.y * 6. >= row - .000001 and uv.y * 6. <= row + 1.000001)
					tooled += 1
		assert(tooled > 100)
		var low = mesh_stats(eco)
		var high = mesh_stats(full)
		print("Factory ", maker, " Eco ", low[0], " full ", high[0], " in ", high[1], " meshes")
		assert(high[1] == low[1] and high[0] >= low[0] * 1.8 and high[0] <= low[0] * 2)
		for side in 2:
			for bone in 6:
				assert(full.limbs[side][bone].transform == eco.limbs[side][bone].transform)
		full.free()
		eco.free()
	assert(keys.size() == 127)
	# Paint and neighboring parts must never select another assembly's bake.
	for color in Spec.paints.size():
		var pair = [0, 1, 2, 3, 0, 1]
		for i in pair.size():
			pair[i] = Spec.FACTORIES[(pair[i] + color) % Spec.FACTORIES.size()]
		var mixed = preload("res://chassis.gd").new().build(pair, color, true)
		for node in mixed.find_children("*", "MeshInstance3D", true, false):
			if node.has_meta("part_key"):
				var shade = node.mesh.surface_get_arrays(0)[Mesh.ARRAY_TEX_UV2]
				assert(shade == keys[node.get_meta("part_key")])
		mixed.free()
	print("PASS 127 baked assemblies and seven painted hybrids")
	return true


func test():
	if !check_rigs() or !check_detail():
		quit(1)
		return
	seed(43)
	for maker in Spec.FACTORIES:
		for stage in 3:
			var rival = Spec.rival_kit(Spec.standard, maker, stage)
			assert(rival[0] == maker and rival[1] == maker and rival.count(maker) >= 4 + stage)
	var game = preload("res://main.tscn").instantiate()
	root.add_child(game)
	game.set_process(false)
	game.audio.enabled = false
	game.parts = [2, 0, 1, 0, 0, 0]
	game.owned = [5, 1, 3, 1, 1, 1]
	var original = game.parts.duplicate()
	game.rebuild()
	game.action("garage")
	game.action("sets")
	for maker in Spec.FACTORIES:
		game.action("setpreview/" + str(maker))
		game._process(.05)
		assert(game.hero.parts.count(maker) == 6 and game.parts == original)
		assert(game.hero.panels.has(maker))
		game.hero.damage([0, 0, 1, 1, 1, 1], [-1, -1, -1, -1, -1, -1])
		for panel in game.hero.panels[maker]:
			assert(!panel.is_visible_in_tree())
		await process_frame
	game.action("fitset")
	assert(game.parts == original)
	game.action("findpart")
	assert(game.page == "shop" and game.preview == 6 and game.hero.parts == [6, 0, 1, 0, 0, 0])
	game.action("back")
	assert(game.page == "garage" and game.hero.parts == original)
	game.action("sets")
	game.action("setpreview/1")
	game.action("slot/3")
	assert(!game.factory and game.hero.parts == original)
	game.action("sets")
	game.action("setpreview/2")
	game.action("back")
	assert(game.page == "home" and game.hero.parts == original and game.coins == 1200)
	game.action("settings")
	game.action("unlock")
	game.action("back")
	game.action("garage")
	game.action("sets")
	game.action("setpreview/3")
	game.action("fitset")
	game.action("back")
	assert(game.parts.count(3) == 6 and game.hero.parts == game.parts and game.coins == 1200)
	print(
		"PASS 54432 idle and guard rigs, factory previews, detached mechanisms, shop, set fitting and cup kits"
	)
	game.queue_free()
	await create_timer(.14).timeout
	quit()
