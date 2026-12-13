extends SceneTree
# Run with a disposable XDG_DATA_HOME, like tests/career.gd.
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


func check_airfield(gallery):
	var taxi = gallery.lanes[0]
	var before = gallery.clock
	for t in [8., 10., 13.]:
		gallery.clock = t
		gallery.traffic(false)
		assert(taxi.visible)
		assert((taxi.position - gallery.PAD).is_equal_approx(Vector3.UP * .061))
		assert(taxi.rotation.is_zero_approx())
	gallery.clock = 16.
	gallery.traffic(true)
	assert(taxi.position.y > gallery.PAD.y + .2)
	assert(!gallery.lanes[3].visible and gallery.lanes[2].visible)
	var departure = taxi.transform
	gallery.clock += 28.
	gallery.traffic(false)
	assert(taxi.transform.is_equal_approx(departure) and gallery.lanes[3].visible)
	gallery.clock = before
	gallery.traffic(false)


func projected_x(point):
	var p = game.cam.global_transform.affine_inverse() * point
	return p.x / -p.z


func check_city(gallery):
	var angle = game.rotation_target
	var clock = gallery.clock
	var detailed = game.full_detail
	var train = gallery.train.position
	var launch = gallery.ferry.position
	assert(gallery.canvas.get_shader_parameter("reflection").get_size() == Vector2(1536,448))
	assert(gallery.city.get_shader_parameter("shadow_map").get_size() == Vector2(1536,1536))
	assert(gallery.city.get_shader_parameter("canopy").get_size() == Vector2(256,256))
	var near_roof = Vector3(0, 1.38, -6)
	var far_roof = Vector3(0, 1.38, -42)
	var delta_x = projected_x(near_roof) - projected_x(far_roof)
	var center = projected_x(Vector3.UP * 1.38)
	game.rotation_target += .9
	for i in 12:
		gallery.update(game, 1. / 60.)
	assert(absf(projected_x(near_roof) - projected_x(far_roof) - delta_x) > .01)
	assert(absf(projected_x(Vector3.UP * 1.38) - center) < .001)
	assert(gallery.train.position.distance_to(train) > .5)
	for level in [1, 0]:
		game.full_detail = level == 0
		gallery.update(game, 0.)
		assert(gallery.districts.size() == 3)
		assert(gallery.ferry.visible == (level == 0))
		var pos = gallery.ferry.position
		assert(pos.x > launch.x and absf(pos.z+10.6+.19*pos.x) < .001)
		assert(is_equal_approx(gallery.canvas.get_shader_parameter("launch"),60. if level else pos.x))
		for i in gallery.districts.size():
			var mesh = gallery.districts[i].mesh
			assert(mesh == gallery.DISTRICTS[level][i] and mesh.get_surface_count() == 1)
			assert(mesh.get_aabb().size.z > 5.)
			assert(gallery.DISTRICTS[1][i].surface_get_array_index_len(0) < gallery.DISTRICTS[0][i].surface_get_array_index_len(0))
	game.rotation_target = angle
	game.full_detail = detailed
	gallery.clock = clock
	gallery.turn = 0.
	gallery.follow = 0.
	gallery.update(game, 0.)


func test():
	var cfg = ConfigFile.new()
	cfg.set_value("pilot", "paint", 3)
	cfg.set_value("pilot", "coins", 1200)
	assert(cfg.save("user://career.cfg") == OK)
	open()
	var book = game.skins
	var stats = game.hero.stats
	assert(game.paint == 3 and game.commentary and game.audio.commentary_enabled)
	assert(book.remaining() == 20 and book.pool() == 600 and book.price() == 0)
	for tier in 4:
		assert(book.odds(tier) == [60., 28., 10., 2.][tier])
	game.action("settings")
	game.action("commentary")
	game.action("unlock")
	game.action("back")
	game.action("skins")
	assert(game.page == "skins" and game.gallery.visible and !game.garage.visible)
	check_airfield(game.gallery)
	check_city(game.gallery)
	assert(!game.audio.commentary_enabled and book.owned == 0)
	for id in range(1, book.COUNT + 1):
		game.action("swatch/" + str(id))
		assert(game.hero.skin_id == id and game.hero.stats == stats)
		assert(game.hero.crest.get_parent() == game.hero.shields[0])
		assert(game.hero.crest.is_visible_in_tree())
		var fitting = game.hero.crest.mesh
		assert(fitting.get_surface_count() == 1 and fitting.get_aabb().end.y < .28)
		assert(fitting.surface_get_format(0) & Mesh.ARRAY_FORMAT_TEX_UV)
		game.action("finish")
		assert(book.equipped == 0)
	game.action("case")
	game.action("back")
	game.action("claim")
	assert(game.page == "skins" and book.owned == 0)
	game.action("back")
	assert(game.page == "home" and !game.gallery.visible and game.island.visible)
	assert(game.hero.skin_id == 0 and game.hero.paint == game.hero.base_paint)
	game.action("skins")
	book.rng.seed = 1234
	game.action("case")
	game.action("claim")
	game.action("claim")
	var prize = book.selected
	assert(book.remaining() == 19 and book.price() == 250 and game.coins == 1200)
	assert(book.has(prize) and book.equipped == prize and book.reveal > 0.)
	assert(cfg.load("user://career.cfg") == OK)
	assert(cfg.get_value("skins", "owned") == book.owned)
	game.queue_free()
	await process_frame
	open()
	book = game.skins
	assert(book.has(prize) and book.equipped == prize and game.hero.skin_id == prize)
	assert(!game.commentary and !game.audio.commentary_enabled and game.paint == 3)
	game.action("quality")
	game.start("quick")
	assert(game.bout.bots[0].skin_id == prize and game.bout.bots[1].skin_id == 0)
	assert(!game.bout.bots[0].fine and game.bout.bots[0].stats == stats)
	game.action("home")
	game.action("skins")
	assert(game.page == "skins" and game.gallery.visible and !game.garage.visible)
	assert(game.hero.is_visible_in_tree() and !game.hero.fine and game.gallery.quality == 1)
	game.coins = 249
	game.action("case")
	assert(book.confirming)
	game.action("claim")
	assert(game.coins == 249 and book.remaining() == 19)
	game.coins = 4750
	book.rng.seed = 2026
	for left in range(19, 0, -1):
		var sum = 0.
		for tier in 4:
			sum += book.remaining(tier) * book.odds(tier, true)
		assert(is_equal_approx(sum, 100.))
		var old = book.owned
		game.action("case")
		game.action("claim")
		game.action("claim")
		assert(game.coins == (left - 1) * 250 and book.remaining() == left - 1)
		assert(book.equipped == prize)
		assert((old ^ book.owned) == (1 << (book.selected - 1)))
		var prize_id = book.selected
		game.action("swatch/0")
		game.action("case")
		game.action("finish")
		assert(!book.confirming and book.selected == prize_id and book.equipped == prize)
		assert(!game.hero.visible and game.gallery.pod.visible)
		if left >= 17:
			var fps = [30, 60, 120][19 - left]
			for i in 4 * fps:
				game._process(1. / fps)
				if book.reveal <= 0.:
					assert(absf((i + 1.) / fps - book.SHOW) < 1.01 / fps)
					break
				assert(game.hero.position.y == 0.)
		else:
			game.back()
		assert(book.reveal == 0. and game.hero.visible and !game.gallery.pod.visible)
		assert(book.last_pull == prize_id and game.hero.skin_id == prize_id)
		game.action("back")
		assert(!book.last_pull and game.page == "skins")
	assert(book.owned == book.ALL and book.pick() == 0)
	game.action("case")
	assert(!book.confirming)
	game.action("finish")
	game.action("back")
	assert(game.hero.skin_id == book.equipped)
	game.action("garage")
	game.action("paint/2")
	assert(book.equipped == 0 and game.hero.skin_id == 0 and book.owned == book.ALL)
	cfg.set_value("skins", "owned", 4095)
	cfg.set_value("skins", "equipped", 12)
	book.restore(cfg)
	assert(book.remaining() == 8 and book.equipped == 12 and book.price() == 250)
	cfg.set_value("skins", "owned", -1)
	cfg.set_value("skins", "equipped", 9)
	book.restore(cfg)
	assert(book.owned == 0 and book.equipped == 0)
	print("PASS skin previews, city parallax, legacy save, commentary, all 20 draws, odds, cost, Eco, paint reset")
	game.queue_free()
	await process_frame
	quit()
