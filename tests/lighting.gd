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


func run():
	root.add_child(cam)
	root.add_child(deck)
	cam.position = Vector3(0., 1.69, 6.4)
	cam.look_at(Vector3(0., 1.31, 0.))
	cam.fov = 28.
	for kit in [[0, 0, 0, 0, 0, 0], [1, 2, 3, 0, 2, 1]]:
		var bot = Chassis.new()
		root.add_child(bot)
		bot.build(kit, 0)
		bot.pose({"guard": .94}, .5)
		bot.position.x = -.96 if bots.is_empty() else .96
		bots.append(bot)
	if DisplayServer.get_name() != "headless":
		await check_pixels()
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
	right.damage([1, 1, 1, 1, 0, 0], [-1, -1, -1, -1, 1, 0])
	assert(deck.glove(right, 1, 1.) == Vector4.ZERO)
	deck.redraw(cam, bots)
	# Lost glove removes two patches, lower leg removes six.
	assert(deck.used == full - 8)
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
