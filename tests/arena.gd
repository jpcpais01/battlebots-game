extends SceneTree
# Isolate the venue from pose, camera shake, post effects and HUD.
# With a graphical renderer also verify a replay returns to the same image.
const Hall = preload("res://hall.gd")
var camera = Camera3D.new()


func _initialize():
	run.call_deferred()


func view(hall, clock):
	hall.sight(camera, .74, clock)
	await process_frame
	await RenderingServer.frame_post_draw
	return root.get_texture().get_image().get_data()


func run():
	root.add_child(camera)
	camera.fov = 34.
	camera.look_at_from_position(Vector3(1., 1.33, 6.42), Vector3(0, 1.18, 0))
	# Every distant seat cell contains a full silhouette.
	var atlas = preload("res://supporters.png").get_image()
	for i in 64:
		var cell = atlas.get_region(Rect2i(i%8*128, (i>>3)*128,128,128))
		assert(cell.get_used_rect().size.y>61)
	var full_faces = 0
	for detailed in [true, false]:
		RenderingServer.global_shader_parameter_set(&"economy", !detailed)
		var hall = Hall.new().arena(detailed)
		root.add_child(hall)
		hall.set_event("Cape Town", "1dbd92")
		hall.sight(camera, .74, 3.)
		var sway = hall.haze_mat.get_shader_parameter("sway")
		assert(is_equal_approx(hall.surface.get_shader_parameter("sway"), sway))
		assert(is_equal_approx(sway, .36 * sin(3. * .63)))
		assert(hall.fence.size() == 8 and hall.terraces.size() == 16)
		assert(hall.banners.size() == 8 and hall.sponsor.size() == 16)
		assert(hall.capacity >= (5500 if detailed else 2800))
		assert(hall.sponsor[1].text != hall.sponsor[3].text)
		assert(hall.sponsor.front().text.begins_with("CAPE TOWN"))
		for sign in hall.sponsor + hall.banners:
			for c in sign.text:
				assert(sign.font.has_char(c.unicode_at(0)))
		assert(!hall.fence.front().visible and hall.fence[4].visible)
		assert(!hall.terraces.front().visible and hall.terraces[8].visible)
		assert(not hall.stands.sections[0].visible and hall.stands.sections[4].visible)
		assert(hall.stands.lens.global_transform.is_equal_approx(camera.global_transform))
		assert(hall.stands.lens.fov == camera.fov)
		if DisplayServer.get_name() != "headless":
			var size = Vector2i((Vector2(root.size) * (.76 if detailed else .56)).round())
			assert(hall.stands.bowl.size == size)
		hall.hide()
		hall.sight(camera, .4, 4.)
		assert(hall.stands.bowl.render_target_update_mode == SubViewport.UPDATE_DISABLED)
		hall.show()
		var faces = 0
		var cast = {}
		var wardrobe = {}
		var looks = {}
		for key in ["faces","calm","apparel"]:
			var tex = hall.people.get_shader_parameter(key)
			assert(tex.get_width() == tex.get_height() and tex.get_width() <= 1024)
			assert(tex.get_image().has_mipmaps())
		assert(hall.people.get_shader_parameter("faces") != hall.people.get_shader_parameter("calm"))
		for sector in hall.terraces:
			var row = sector.multimesh
			assert(row.use_custom_data and row.use_colors and row.instance_count>10)
			# Dummy rendering has no instance data to read back.
			if DisplayServer.get_name() != "headless":
				var previous = -1
				for i in row.instance_count:
					var seat = row.get_instance_custom_data(i)
					var person = floori(seat.r*36.)
					var outfit = mini(15,floori(seat.a*16.))
					assert(person >= 0 and person < 36 and outfit >= 0 and outfit < 16)
					# Check the front seats where repeat neighbours are most conspicuous.
					if row.instance_count < 20:
						assert(previous != person)
					previous = person
					cast[person] = true
					wardrobe[outfit] = true
					looks[Vector2i(person,outfit)] = true
			faces += row.mesh.surface_get_array_index_len(0) * row.instance_count / 3
			faces += sector.get_child(0).mesh.surface_get_array_index_len(0) / 3
		if DisplayServer.get_name() != "headless":
			assert(cast.size() == 36 and wardrobe.size() == 16 and looks.size() > 200)
		assert(faces <= (280000 if detailed else 90000))
		if detailed:
			full_faces = faces
		else:
			assert(faces > 0 and faces < full_faces)
		if DisplayServer.get_name() != "headless":
			await view(hall, 1.)
			var live = await view(hall, 2.)
			var fixed = hall.stands.bowl.get_texture().get_image().get_data()
			var original = camera.transform
			camera.look_at_from_position(Vector3(5.5, 2.71, 2.43), Vector3(2., 1.18, -.4))
			await view(hall, 2.)
			assert(fixed != hall.stands.bowl.get_texture().get_image().get_data())
			camera.transform = original
			var later = await view(hall, 4.)
			var replay = await view(hall, 2.)
			assert(live != later and live == replay)
			assert(fixed == hall.stands.bowl.get_texture().get_image().get_data())
		print("PASS arena detail ", detailed, " seats ", hall.capacity, " audience triangles ", faces)
		hall.free()
	RenderingServer.global_shader_parameter_set(&"economy", false)
	quit()
