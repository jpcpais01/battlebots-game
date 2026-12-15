extends SceneTree
# Run with a separate XDG_DATA_HOME so career tests cannot alter a real save.
const Main = preload("res://main.tscn")
var game


func _initialize():
	if not OS.get_environment("XDG_DATA_HOME").begins_with("/tmp/bb-test-"):
		printerr("Please run using XDG_DATA_HOME=$(mktemp -d /tmp/bb-test-XXXXXX)")
		quit(2)
		return
	test.call_deferred()


func open():
	game = Main.instantiate()
	root.add_child(game)
	game.set_process(false)
	game.audio.enabled = false


func test():
	open()
	# The hangar owns the projected floor reflections under test.
	game.action("background")
	assert(game.garage.visible and !game.island.visible)
	game._process(.03)
	var full = game.lighting.used
	assert(game.lighting.projector.visible and full > 0)
	game.action("quality")
	game._process(.03)
	assert(game.scale_3d < 1. and !game.lighting.projector.visible and game.lighting.used > 0)
	assert(game.get_viewport().msaa_3d == Viewport.MSAA_DISABLED)
	game.action("quality")
	game._process(.03)
	assert(game.scale_3d == 1. and game.lighting.used == full and game.lighting.projector.visible)
	assert(game.get_viewport().msaa_3d == Viewport.MSAA_2X)
	game.action("shop")
	game.action("back")
	assert(game.page == "home")
	game.action("garage")
	assert(game.finisher == 0)
	game.action("finishers")
	assert(game.selecting_finisher)
	game.back()
	assert(!game.selecting_finisher and game.page == "garage")
	game.action("finishers")
	game.action("finisher/4")
	assert(!game.selecting_finisher and game.finisher == 4)
	game.action("paint/3")
	game.action("equip/2")
	assert(game.page == "shop")
	# Force a write failure with no permissions or disk-space assumptions.
	var blocked = game.SAVE + ".new"
	assert(DirAccess.make_dir_absolute(blocked) == OK)
	game.action("buy")
	assert(game.coins == 1200 and !game.has_part(0, 2) and game.parts[0] == 0)
	assert(game.notice.contains("Unable to save"))
	game.action("paint/2")
	assert(game.paint == 3)
	assert(DirAccess.remove_absolute(blocked) == OK)
	game.action("buy")
	game.action("buy")
	assert(game.coins == 960 and game.parts[0] == 2)
	game.action("back")
	game.action("back")
	game.action("settings")
	game.action("unlock")
	game.action("back")
	game.action("garage")
	game.action("slot/3")
	game.action("equip/3")
	assert(game.parts[3] == 3)
	game.action("back")
	game.action("settings")
	game.action("unlock")
	assert(game.parts[3] == 0 and game.parts[0] == 2)
	game.action("back")
	game.action("world")
	game.action("venue/2")
	game.action("cup")
	assert(game.choosing != "")
	game.action("normal")
	game.action("back")
	assert(game.paused)
	game.action("back")
	game.action("skip")
	game.action("coach/0")
	assert(game.bout.sim.advice == "Attack")
	# Inject outcomes to deterministically exercise each tournament branch.
	game.bout.sim.result = 0
	assert(DirAccess.make_dir_absolute(blocked) == OK)
	game.finish()
	game.finish()
	assert(game.runs[2] == 1 and game.coins == 1300 and game.pending_reward)
	game.action("retry_save")
	assert(game.pending_reward and game.coins == 1300)
	assert(DirAccess.remove_absolute(blocked) == OK)
	game.action("retry_save")
	assert(!game.pending_reward and game.coins == 1300)
	game.action("back")
	assert(!game.pending_reward)
	var recovered = ConfigFile.new()
	assert(recovered.load(game.SAVE) == OK and recovered.get_value("pilot", "coins") == 1300)
	game.action("venue/4")
	game.queue_free()
	await process_frame
	open()
	assert(game.cup == 4 and game.parts[0] == 2 and game.paint == 3)
	game.action("world")
	game.action("venue/2")
	game.action("cup")
	assert(game.choosing != "")
	game.action("normal")
	assert(game.round_no == 1)
	assert(game.finisher == 4 and game.bout.sim.finishers[0] == 4)
	game.bout.sim.result = 0
	game.finish()
	game.action("again")
	assert(game.choosing != "")
	game.action("normal")
	assert(game.round_no == 2)
	game.bout.sim.result = 0
	game.finish()
	assert(game.cups[2] == 1 and game.runs[2] == 0 and game.payout == 840)
	game.action("cup")
	assert(game.choosing != "")
	game.action("normal")
	game.bout.sim.result = 1
	game.finish()
	assert(game.runs[2] == 0 and game.cups[2] == 1 and game.payout == 65)
	game.action("home")
	game.action("fight")
	assert(game.choosing != "")
	game.action("normal")
	var saw_replay = false
	var salute = false
	for i in 2000:
		game._process(.06)
		if game.bout.slow >= 0:
			saw_replay = true
		if game.bout.exiting > 1.3:
			salute = true
		if game.page == "result":
			break
	assert(saw_replay and salute and game.page == "result" and game.fights == 5)
	game.action("again")
	game.action("duel")
	game.action("join")
	for i in 8:
		game.action("digit/0")
	game.action("connect")
	game._process(.03)
	assert(game.page == "home" and !game.room and game.choosing == "duel" and game.room_note)
	print("PASS failed purchase rollback, idempotent payout retry and invalid post-fight invite")
	print(
		"PASS purchases, test mode, restart, cup rewards, loss, pause, coach, full fight, replay, stretcher"
	)
	game.queue_free()
	await create_timer(.14).timeout
	quit()
