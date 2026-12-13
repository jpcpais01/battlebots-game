extends SceneTree
# Use a graphical renderer to also compare lit pixels. The isolated scene
# has no animated environment, camera noise or HUD to mask shader failures.
const Chassis = preload("res://chassis.gd")
const Ground = preload("res://ground.gd")
var cam = Camera3D.new()
var deck = Ground.new()
var bots = []


func _initialize():
	run.call_deferred()


func capture(eco):
	deck.redraw(cam, bots, false, eco)
	return await read_frame()


func read_frame():
	await process_frame
	await RenderingServer.frame_post_draw
	return root.get_texture().get_image()


func check_pixels():
	# Exclude the batched deck. Any difference must come from shading
	# the actual armor, including on a hybrid in the second corner.
	deck.visible = false
	var lit = await capture(true)
	var shaded = await capture(false)
	var restored = await capture(true)
	var count = 0
	for y in range(0, lit.get_height(), 3):
		for x in range(0, lit.get_width(), 3):
			var before = lit.get_pixel(x, y).get_luminance()
			var after = shaded.get_pixel(x, y).get_luminance()
			assert(absf(restored.get_pixel(x, y).get_luminance() - before) < .01)
			if before - after > .035:
				count += 1
	assert(count > 50)
	print("Shaded samples ", count, " at ", root.size)
	# Change only the tint sent with the chest volume. The meshes keep
	# their original colors. Removing the cuirass must retire its tint.
	var bot = bots[0]
	var ink = bot.paint
	bot.paint = Chassis.Spec.paints[1]
	var blue = await capture(false)
	bot.shields[1].visible = false
	var bare = await capture(false)
	bot.paint = ink
	var unpainted = await capture(false)
	bot.shields[1].visible = true
	var reflected = 0
	for y in range(0, lit.get_height(), 3):
		for x in range(0, lit.get_width(), 3):
			assert(bare.get_pixel(x, y) == unpainted.get_pixel(x, y))
			var delta = blue.get_pixel(x, y) - shaded.get_pixel(x, y)
			if delta.b - delta.r > .05:
				reflected += 1
	print("Reflected samples ", reflected)
	assert(reflected > 20)
	return true


# Opposite inks on the same pose seen from the amber bank. Count samples
# which visibly switch hue, excluding differences in cables and highlights.
func check_livery():
	deck.visible = false
	cam.look_at_from_position(Vector3(-5.32, 1.92, -3.03), Vector3(0., 1.25, 0.))
	for eco in [false, true]:
		RenderingServer.global_shader_parameter_set(&"economy", eco)
		var counts = []
		for maker in 4:
			var kit = [maker, maker, maker, maker, maker, maker]
			var frames = []
			for ink in 2:
				var bot = Chassis.new()
				root.add_child(bot)
				bot.build(kit, ink, !eco)
				bot.rotation.y = -2.83
				bot.pose({"guard": .94}, .5)
				deck.redraw(cam, [bot], false, eco)
				frames.append(await read_frame())
				bot.free()
			var samples = 0
			var size = frames[0].get_size()
			for x in range(int(size.x * .3), int(size.x * .7), 3):
				for y in range(0, size.y, 3):
					var warm = frames[0].get_pixel(x, y)
					var cool = frames[1].get_pixel(x, y)
					if warm.r - warm.b > .16 and cool.b - cool.r > .16:
						samples += 1
			counts.append(samples)
			assert(samples > 1000. * pow(size.y / 540., 2))
		print("Distinct orange and cyan samples ", counts, " Eco ", eco)
	RenderingServer.global_shader_parameter_set(&"economy", false)
	deck.visible = true
	return true


func luminance(image, point):
	point.y = .017
	var pixel = cam.unproject_position(point) / root.get_visible_rect().size * Vector2(image.get_size())
	return image.get_pixelv(Vector2i(pixel)).get_luminance()


# Show just the tread on a neutral floor, looking down the camera axis.
# This catches a reversed quad UV and clamping of signed instance data.
func check_treads(graphical):
	cam.look_at_from_position(Vector3(0., 2., 0.), Vector3.ZERO, Vector3.FORWARD)
	var floor_plane = MeshInstance3D.new()
	floor_plane.mesh = PlaneMesh.new()
	var mat = StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	floor_plane.material_override = mat
	root.add_child(floor_plane)
	var boot = Node3D.new()
	root.add_child(boot)
	var limb = [null, null, null, null, null, boot]
	for maker in 4:
		var toe = Vector3(0., -.123, Ground.Rig.TOE[maker])
		var heel = Vector3(0., -.123, Ground.HEEL[maker])
		for pitch in [.32, -.32]:
			var pivot = toe if pitch > 0. else heel
			var turn = Basis(Vector3.RIGHT, pitch)
			boot.transform = Transform3D(turn, Vector3.UP * .125 + pivot - turn * pivot)
			deck.used = 0
			deck.footprint(limb, 1., maker, Color.WHITE, true)
			assert(deck.used == 2)
			if !graphical:
				continue
			deck.multimesh.visible_instance_count = deck.used
			var frame = await read_frame()
			var rear = luminance(frame, boot.transform * heel)
			var tip = luminance(frame, boot.transform * toe)
			if maker == 3:
				var fork = luminance(frame, boot.transform * toe + Vector3.RIGHT * .089)
				if pitch > 0.:
					assert(fork < tip - .14)
				tip = fork
			assert((rear - tip) * signf(pitch) > .25)
		boot.position.y = .82
		deck.used = 0
		deck.footprint(limb, 1., maker, Color.WHITE, true)
		assert(deck.used == 0)
	boot.free()
	floor_plane.free()
	print("PASS heel, toe, fork clearance and airborne shadow release")
	return true


func run():
	root.add_child(cam)
	root.add_child(deck)
	var graphical = DisplayServer.get_name() != "headless"
	cam.fov = 28.
	if !(await check_treads(graphical)) or (graphical and !(await check_livery())):
		quit(1)
		return
	cam.position = Vector3(0., 1.69, 6.4)
	cam.look_at(Vector3(0., 1.31, 0.))
	for kit in [[0, 0, 0, 0, 0, 0], [1, 2, 3, 0, 2, 1]]:
		var bot = Chassis.new()
		root.add_child(bot)
		bot.build(kit, 0)
		bot.pose({"guard": .94}, .5)
		bot.position.x = -.96 if bots.is_empty() else .96
		bots.append(bot)
	if graphical and !(await check_pixels()):
		quit(1)
		return
	# Face the camera with both visors, ports and power hubs. Disabling a
	# chest or changing quality must retire the corresponding bloom.
	deck.redraw(cam, bots)
	var lights = deck.count
	assert(lights >= 6 and lights <= 14)
	assert(deck.lamps.multimesh.visible_instance_count == lights)
	bots[0].shields[1].visible = false
	deck.redraw(cam, bots)
	assert(deck.count == lights - 1)
	bots[0].shields[1].visible = true
	deck.redraw(cam, bots, false, true)
	assert(deck.count == 0 and deck.lamps.multimesh.visible_instance_count == 0)
	print("PASS lamp batch, armor loss and Eco")
	# Force all contact patches and reflections into the same batch.
	for bot in bots:
		bot.position.y = -2.
	deck.redraw(cam, bots)
	var full = deck.used
	assert(full == 60 and full + 1 <= deck.multimesh.instance_count)
	var right = bots[1]
	assert(deck.glove(right, 1, 1.).w > 0.)
	right.damage([1, 1, 1, 1, 0, 1], [-1, -1, -1, -1, 1, -1])
	assert(deck.glove(right, 1, 1.) == Vector4.ZERO)
	deck.redraw(cam, bots)
	assert(deck.used == full - 2)
	# The whole leg leaves at the hip. Remove both casts, knee
	# contact, two boot contacts and all three boot reflections.
	right.damage([1, 1, 1, 1, 0, 0], [-1, -1, -1, -1, 1, 0])
	deck.redraw(cam, bots)
	assert(deck.used == full - 2 - 8)
	right.damage([1, 1, 1, 1, 1, 1], [-1, -1, -1, -1, -1, -1])
	deck.redraw(cam, bots)
	assert(deck.used == full)
	deck.redraw(cam, bots, false, true)
	# A seated fighter retains both wrist contacts in Eco.
	assert(deck.used == 36)
	right.damage([1, 1, 1, 1, 0, 1], [-1, -1, -1, -1, 1, -1])
	deck.redraw(cam, bots, false, true)
	assert(deck.used == 35)
	right.visible = false
	deck.redraw(cam, bots, false, true)
	assert(deck.used == 18)
	print("PASS contact batch capacity, loss and restoration, Eco and hidden fighters")
	quit()
