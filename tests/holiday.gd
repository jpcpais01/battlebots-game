extends SceneTree
# Exercise the saved backdrop and the real home -> view picker path.
const Main = preload("res://main.tscn")
var game


func _initialize():
	if !OS.get_environment("XDG_DATA_HOME").begins_with("/tmp/bb-test-"):
		quit(2)
		return
	test.call_deferred()


func open():
	game = Main.instantiate()
	root.add_child(game)
	game.set_process(false)
	game.audio.enabled = false
	game.fade = 0.


func snap(label):
	var folder = OS.get_environment("BEACH_SHOTS")
	if folder.is_empty():
		return
	game.hud.queue_redraw()
	await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(folder.path_join(label + ".png"))


func check_grove(beach, full):
	var mesh = beach.grove.mesh
	var fine = preload("res://grove.res")
	var eco = preload("res://grove_eco.res")
	assert(mesh == (fine if full else eco))
	assert(mesh.get_surface_count() == 1)
	assert(mesh.get_aabb().size.y > 2.5)
	assert(beach.grove.material_override.shader == preload("res://grove.gdshader"))
	assert(beach.grove.material_override.get_shader_parameter("fibres") == preload("res://fibres.png"))
	assert(eco.surface_get_array_index_len(0) < .6 * fine.surface_get_array_index_len(0))


func check_surf(beach):
	var tile = beach.coast.get_shader_parameter("surf")
	assert(tile == preload("res://surf.png"))
	var clouds = beach.coast.get_shader_parameter("sky_bounce")
	assert(clouds == preload("res://sky_bounce.png") and clouds.get_size() == Vector2(384,64))
	var data = tile.get_image()
	assert(data.get_size() == Vector2i(512, 512) and data.has_mipmaps())
	# The alpha channel is a density field, including clear pockets.
	var lo = 1.
	var hi = 0.
	for x in range(0,512,7):
		for y in range(0,512,7):
			var foam = data.get_pixel(x,y).a
			lo = minf(lo,foam)
			hi = maxf(hi,foam)
	assert(lo < .1 and hi > .9)
	# Keep the boat batched and the underwater hull below the virtual
	# waterline at the high point of the swell.
	var mesh = beach.boat.mesh
	assert(mesh.get_surface_count() == 1)
	assert(mesh.surface_get_array_index_len(0) <= 2000 * 3)
	assert(mesh.get_aabb().position.y < -.09)
	assert(beach.boat.material_override.shader == preload("res://sloop.gdshader"))
	# Absolute time should give identical motion on either side of a cut.
	beach.drift(1.34)
	var pose = beach.boat.transform
	var flock = beach.gulls.transform
	assert(beach.gulls.mesh.get_surface_count() == 1)
	beach.drift(2.37)
	assert(absf(beach.boat.position.y-pose.origin.y) > .01)
	beach.drift(1.34)
	assert(beach.boat.transform.is_equal_approx(pose))
	assert(beach.gulls.transform.is_equal_approx(flock))
	assert(is_equal_approx(beach.gulls.material_override.get_shader_parameter("flight_time"), 1.34))
	assert(is_equal_approx(beach.grove.material_override.get_shader_parameter("wind_time"), 1.34))
	assert(is_equal_approx(beach.coast.get_shader_parameter("sea_time"),1.34))
	assert(is_equal_approx(beach.boat.material_override.get_shader_parameter("sea_time"),1.34))
	var water_pose = Vector2(pose.origin.y, beach.boat.rotation.z)
	assert(beach.coast.get_shader_parameter("vessel_pose").is_equal_approx(water_pose))
	assert(beach.coast.get_shader_parameter("vessel") == Vector2(pose.origin.x,pose.origin.z))
	beach.drift(beach.clock)


func check_cove(beach):
	var cliffs = false
	for node in beach.get_children():
		if node is MeshInstance3D and node.mesh == preload("res://headlands.res"):
			assert(node.mesh.get_surface_count() == 1)
			assert(node.mesh.get_aabb().size.z > 20.)
			assert(node.material_override.get_shader_parameter("slopes") == preload("res://ridges.png"))
			var slopes = preload("res://ridges.png")
			assert(slopes.get_size() == Vector2(2048, 1536) and slopes.get_image().has_mipmaps())
			# The four full-sized ridges must map the same elevation to
			# the same texel, even beside a steep notch in the skyline.
			var arrays = node.mesh.surface_get_arrays(0)
			var heights = [6.99, 6.65, 2.52, 2.72]
			var starts = [0., 512., 1024., 1280.]
			for tile in 4:
				for j in 9:
					for i in range(0,193,8):
						var k = (tile*9+j)*193+i
						var h = arrays[Mesh.ARRAY_VERTEX][k].y / heights[tile]
						var row = arrays[Mesh.ARRAY_TEX_UV][k].y * 1536.
						var span = 511. if tile < 2 else 255.
						assert(absf(row - (starts[tile]+.5+span*(1.-h/1.12))) < .01)
			cliffs = true
	assert(cliffs)
	var chart = beach.coast.get_shader_parameter("reef_map").get_image()
	assert(chart.get_size() == Vector2i(1024,128))
	# Both peaks should be high above sea level with open water between.
	for angle in [-.61,.48]:
		var bearing = roundi((angle+1.4)*1024./3.2)
		assert(chart.get_pixel(bearing,0).g > .37)
		assert(chart.get_pixel(bearing,43).r > .34)
	assert(chart.get_pixel(448,40).g < .03)
	assert(beach.coast.get_shader_parameter("sky_map") == beach.mirror.get_shader_parameter("sky_map"))
	assert(beach.shades.get_child(0).material_override == beach.mirror)
	assert(beach.furnishings.get_shader_parameter("fibres") == preload("res://fibres.png"))


func test():
	open()
	var beach = game.island
	check_cove(beach)
	check_surf(beach)
	check_grove(beach, true)
	assert(game.beach and beach.visible and !game.garage.visible)
	assert(game.audio.beds[0].stream.loop_mode == AudioStreamWAV.LOOP_FORWARD)
	assert(game.hero.get_parent() == beach.seat and game.hero.scale.is_equal_approx(Vector3.ONE))
	assert(game.hero.finish_material.get_shader_parameter("studio") == preload("res://sunroom.png"))
	assert(beach.indoor_finish.get_shader_parameter("studio") == preload("res://studio.png"))
	var original = game.parts.duplicate()
	await snap("home")
	game.action("profile")
	await snap("profile")
	game.back()
	game.action("play")
	game._process(.05)
	assert(game.call_time > 0. and !game.choosing and !game.bout)
	game.back()
	assert(game.call_time < 0. and !game.profile and !game.choosing)
	game.action("background")
	assert(
		(
			!game.beach
			and !beach.visible
			and game.garage.visible
			and game.hero.get_parent() == game.garage
		)
	)
	assert(game.hero.finish_material == beach.Forge.alloy)
	game.action("play")
	assert(game.choosing == "quick" and game.call_time < 0.)
	game.back()
	game.queue_free()
	await process_frame
	open()
	assert(!game.beach and game.garage.visible and game.parts == original)
	await snap("hangar")
	game.action("background")
	beach = game.island
	game.skins.owned = game.skins.ALL
	game.skins.equipped = 12
	for i in 6:
		game.parts = (
			[i, i, i, i, i, i] if i < 4 else [[1, 2, 0, 3, 2, 1], [3, 3, 2, 1, 1, 0]][i - 4]
		)
		if i == 4:
			game.action("quality")
		game.rebuild()
		assert(game.hero.skin_id == 12 and game.hero.fine == (i < 4))
		check_grove(beach, i < 4)
		if i == 4:
			check_surf(beach)
		assert(beach.shades.is_visible_in_tree() and beach.drink.is_visible_in_tree())
		game._process(.05)
		game.action("play")
		var fps = [30, 60, 120][i % 3]
		var last = beach.phone.position
		var shots = [1.23, 2.24, 2.89, 4.29]
		for tick in 5 * fps:
			game._process(1. / fps)
			if game.choosing:
				assert(absf((tick + 1.) / fps - beach.END) <= 1.01 / fps)
				break
			assert(!game.bout and game.cam.transform.is_finite())
			assert(beach.shades.transform.is_finite() and beach.drink.position.is_finite())
			assert(beach.phone.position.distance_to(last) < 3.5 / fps)
			last = beach.phone.position
			if game.call_time < beach.PICKUP:
				assert(last.distance_to(beach.PHONE) < .005)
			if game.call_time > beach.FACE:
				var local_head = beach.seat.to_local(game.hero.head.global_position)
				assert(last.distance_to(local_head) < .3)
			if i == 0 and shots and game.call_time >= shots[0]:
				await snap("call" + str(shots.pop_front()))
		assert(game.choosing == "quick" and !game.bout)
		game.back()
		await process_frame
	game.action("play")
	game.action("answer")
	assert(game.choosing == "quick" and !beach.ringtone.playing)
	game.action("normal")
	assert(game.page == "fight" and !beach.visible and game.bout.bots[0].skin_id == 12)
	assert(game.bout.bots[0].finish_material.get_shader_parameter("studio") == preload("res://studio.png"))
	game.go("home")
	assert(game.hero.get_parent() == beach.seat and beach.visible)
	print(
		"PASS surf texture, sloop mesh, reflection and timing, Full and Eco grove meshes, backdrop save, profile, call, cancel, phone pickup, view choice, skip, four kits and two wrapped Eco hybrids at 30/60/120 Hz"
	)
	game.queue_free()
	await process_frame
	quit()
