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


func test():
	var cfg = ConfigFile.new()
	cfg.set_value("pilot", "paint", 3)
	cfg.set_value("pilot", "coins", 1200)
	assert(cfg.save("user://career.cfg") == OK)
	open()
	var book = game.skins
	var stats = game.hero.stats
	assert(game.paint == 3 and game.commentary and game.audio.commentary_enabled)
	assert(book.remaining() == 12 and book.pool() == 100 and book.price() == 0)
	for tier in 4:
		assert(book.odds(tier) == [60., 28., 10., 2.][tier])
	game.action("settings")
	game.action("commentary")
	game.action("unlock")
	game.action("back")
	game.action("garage")
	game.action("skins")
	assert(!game.audio.commentary_enabled and book.owned == 0)
	for id in range(1, book.COUNT + 1):
		game.action("swatch/" + str(id))
		assert(game.hero.skin_id == id and game.hero.stats == stats)
		game.action("finish")
		assert(book.equipped == 0)
	game.action("case")
	game.action("back")
	game.action("claim")
	assert(game.page == "skins" and book.owned == 0)
	game.action("back")
	assert(game.hero.skin_id == 0 and game.hero.paint == game.hero.base_paint)
	game.action("skins")
	book.rng.seed = 1234
	game.action("case")
	game.action("claim")
	game.action("claim")
	var prize = book.selected
	assert(book.remaining() == 11 and book.price() == 250 and game.coins == 1200)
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
	game.action("garage")
	game.action("skins")
	game.coins = 249
	game.action("case")
	assert(book.confirming)
	game.action("claim")
	assert(game.coins == 249 and book.remaining() == 11)
	game.coins = 2750
	book.rng.seed = 2026
	for left in range(11, 0, -1):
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
	assert(book.owned == book.ALL and book.pick() == 0)
	game.action("case")
	assert(!book.confirming)
	game.action("finish")
	game.action("back")
	assert(game.hero.skin_id == book.equipped)
	game.action("paint/2")
	assert(book.equipped == 0 and game.hero.skin_id == 0 and book.owned == book.ALL)
	cfg.set_value("skins", "owned", -1)
	cfg.set_value("skins", "equipped", 9)
	book.restore(cfg)
	assert(book.owned == 0 and book.equipped == 0)
	print("PASS skin previews, legacy save, commentary, all 12 draws, odds, cost, Eco, paint reset")
	game.queue_free()
	await process_frame
	quit()
