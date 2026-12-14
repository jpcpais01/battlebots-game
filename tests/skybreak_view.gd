extends SceneTree
# Run with GLES and a disposable profile for the picker and replay checks.
var game
var hud


func _initialize():
	if DisplayServer.get_name() == "headless" or !OS.get_environment("XDG_DATA_HOME").begins_with("/tmp/bb-test-"):
		quit(2)
		return
	test.call_deferred()


func paint():
	game.fade = 0.
	hud.queue_redraw()
	await process_frame
	await RenderingServer.frame_post_draw


func tap(id):
	var center = hud.regions[id].get_center()
	assert(hud.under(center) == id)
	for down in [true,false]:
		var click = InputEventMouseButton.new()
		click.position = center
		click.button_index = MOUSE_BUTTON_LEFT
		click.pressed = down
		hud._input(click)
	await paint()


func test():
	game = preload("res://main.tscn").instantiate()
	root.add_child(game)
	hud = game.hud
	game.set_process(false)
	game.beach = false
	game.go("home")
	await paint()
	await tap("play")
	assert(hud.regions.has("augmented") and hud.regions.has("normal"))
	await tap("sky")
	await tap("boost/2")
	await tap("back")
	assert(game.choosing == "quick")
	await tap("sky")
	await tap("deploy")
	assert(game.match_type == "sky" and !game.arena.visible and game.lighting.visible)
	assert(game.bout.sim.sky.boost[0] == 2 and game.ar == null)
	var cfg = ConfigFile.new()
	assert(cfg.load(game.SAVE) == OK and cfg.get_value("pilot","boost") == 2)
	assert(cfg.get_value("pilot","parts") == game.parts)
	var before = game.bout.delay
	game.back()
	game._process(.1)
	assert(game.paused and game.bout.delay == before)
	game.back()
	var samples = 0
	var bursts = 0
	var high = 1.
	var low = 0.
	for detail in [false,true]:
		game.bout.visible = false
		game.bout.queue_free()
		var kits = preload("res://tests/footwork.gd").KITS
		var b = game.Broadcast.new(game.cam, game.audio, game.arena, [kits[0], kits[1]], [0,1],147,detail,0)
		game.bout = b
		game.add_child(b)
		game.go("fight")
		b.update(0.)
		for tick in 214:
			game._process(1./30.)
			for bot in b.bots:
				var y = game.cam.unproject_position(bot.head.global_position).y/root.size.y
				high = minf(high,y)
				for side in bot.limbs:
					low = maxf(low,game.cam.unproject_position(side[5].global_position).y/root.size.y)
			if tick in [76, 91, 100, 115]:
				await paint()
				print("Skybreak full ", detail, " tick ",tick, " draws ",Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME), " primitives ",Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME))
			if tick == 105:
				await paint()
				var now = b.sim.clock
				b.highlight = b.history.duplicate()
				b.slow = 0.
				for step in range(1,b.highlight.size()):
					b.update(1./24.)
					var stored = b.highlight[int(b.slow)][9]
					assert(b.suit.frames[0].is_equal_approx(stored[0]))
					samples += int(stored.size() > 2)
					assert(b.suit.effects == b.highlight[int(b.slow)][10])
					bursts += int(!b.suit.effects[0].is_empty())
					assert(b.sim.clock == now)
				b.end_replay()
				assert(b.suit.frames[0] == b.history.back()[9][0])
			if tick == 135:
				game.action("coach/0")
				assert(b.sim.advice == "Attack")
		b.sim.result = 0
		b.sim.cause = "DECISION"
		game.finish()
		assert(game.page == "result" and !game.arena.visible and b.venue.visible)
		game.action("again")
		assert(game.choosing == "sky")
	print("SKY replay samples ",samples," highest head ",high," lowest boot ",low)
	assert(samples > 10 and bursts > 4 and high > .065 and low < .97)
	game.start("quick")
	assert(game.arena.visible and game.bout.sim.sky == null and game.bout.suit == null)
	game.go("world")
	game.action("cup")
	await paint()
	assert(!hud.regions.has("sky") and hud.regions.has("normal"))
	print("PASS picker, boost persistence, pause, replay, coaching, rematch, Full and Eco suits, standard mode isolation")
	quit()
