extends SceneTree
# Compare actual GLES output at frozen poses, excluding the swatch menus.
var game


func _initialize():
	if DisplayServer.get_name() == "headless" or !OS.get_environment("XDG_DATA_HOME").begins_with("/tmp/bb-test-"):
		quit(2)
		return
	test.call_deferred()


func shot(label):
	game.hud.queue_redraw()
	await process_frame
	await RenderingServer.frame_post_draw
	var image = root.get_texture().get_image()
	var folder = OS.get_environment("SKINSHOTS")
	if folder:
		image.save_png(folder.path_join(label + ".png"))
	return image


func changed(a, b, margin):
	var pixels = 0
	var samples = 0
	for x in range(int(a.get_width() * margin), int(a.get_width() * (1. - margin)), 2):
		for y in range(int(a.get_height() * .15), int(a.get_height() * .8), 2):
			var diff = a.get_pixel(x, y) - b.get_pixel(x, y)
			if absf(diff.r) + absf(diff.g) + absf(diff.b) > .16:
				pixels += 1
			samples += 1
	return float(pixels) / samples


func test():
	game = preload("res://main.tscn").instantiate()
	root.add_child(game)
	game.set_process(false)
	game.audio.enabled = false
	game.fade = 0.
	game.skins.owned = game.skins.ALL
	game.action("garage")
	game.action("skins")
	for n in 14:
		game._process(.05)
	var base = await shot("base")
	var previous = base
	for id in range(1, game.skins.COUNT + 1):
		game.action("swatch/" + str(id))
		var image = await shot("skin%d" % id)
		assert(changed(image, base, .37) > .07)
		assert(changed(image, previous, .37) > .05)
		previous = image
	game.action("finish")
	game.action("back")
	game.action("back")
	for n in 14:
		game._process(.05)
	await shot("equipped")
	seed(2938)
	game.start("quick")
	game.bout.delay = 0.
	for i in 28:
		game._process(.04)
	var player = game.bout.bots[0]
	var rival = game.bout.bots[1]
	assert(player.skin_id == 12 and player.finish_material != rival.finish_material)
	var fight = await shot("fight")
	player.apply_skin(0)
	var plain = await shot("plain")
	var delta = changed(fight, plain, .08)
	assert(delta > .013)
	print("PASS 12 distinct preview changes and equipped battle armor, changed fraction ", delta)
	game.queue_free()
	await process_frame
	quit()
