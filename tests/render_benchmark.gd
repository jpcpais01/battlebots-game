extends SceneTree
# Run with a graphical renderer and VSync off. Compare the same frames, viewport,
# renderer and machine after shader warm-up. No player save is modified.
var game


func _initialize():
	game = preload("res://main.tscn").instantiate()
	root.add_child(game)
	run.call_deferred()


func run():
	game.set_process(false)
	game.audio.enabled = false
	# Use an isolated profile for the optional quality switch, which saves.
	var mode = OS.get_environment("BB_FIGHT_BENCH")
	if !mode.is_empty():
		if mode not in ["full", "eco"] or !OS.get_environment("XDG_DATA_HOME").begins_with("/tmp/bb-test-"):
			printerr("Choose full or eco and a disposable /tmp/bb-test- profile.")
			quit(2)
			return
		if (mode == "eco") != (game.scale_3d < 1.):
			game.action("quality")
	game.parts = [0, 0, 0, 0, 0, 0]
	game.paint = 0
	game.rebuild()
	var compare = OS.get_environment("BB_ARENAS") == "1" and !mode.is_empty()
	var scenes = ["garage", "octagon"] if mode.is_empty() else ["octagon"]
	if compare:
		scenes = game.Outdoor.NAMES
	for scene in scenes:
		if compare:
			game.go("home")
			game.location_id = scenes.find(scene)
		if scene != "garage":
			seed(3)
			game.start("quick")
			game.action("skip")
			if !mode.is_empty():
				for step in 145:
					game._process(1. / 30.)
		var times = []
		var count = 0.
		var verts = 0.
		for i in 64:
			var start = Time.get_ticks_usec()
			game._process(1. / 30.)
			await process_frame
			await RenderingServer.frame_post_draw
			if i >= 16:
				times.append((Time.get_ticks_usec() - start) * .001)
				count += Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)
				verts += Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)
		times.sort()
		print(
			scene,
			" viewport ",
			root.size,
			" median ",
			times[24],
			" ms / p90 ",
			times[43],
			" ms / calls ",
			round(count / 48.),
			" / primitives ",
			round(verts / 48.)
		)
	quit()
