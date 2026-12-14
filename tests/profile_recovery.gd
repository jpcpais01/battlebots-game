extends SceneTree
const Main = preload("res://main.tscn")


func _initialize():
	if !OS.get_environment("XDG_DATA_HOME").begins_with("/tmp/bb-test-"):
		quit(2)
		return
	test.call_deferred()


func open():
	var game = Main.instantiate()
	root.add_child(game)
	game.set_process(false)
	return game


func test():
	var game = open()
	game.parts = [6, 5, 1, 2, 4, 3]
	game.coins = 3174
	assert(game.save() == OK)
	game.coins = 3374
	assert(game.save() == OK)
	game.free()
	game = open()
	assert(game.coins == 3374)
	var damaged = ConfigFile.new()
	damaged.set_value("pilot", "parts", [4, 5, 1, 2, 4, 3])
	assert(damaged.save(game.SAVE) == OK)
	game.free()
	game = open()
	assert(game.parts == [6, 5, 1, 2, 4, 3] and game.coins == 3174)
	assert(!game.valid_save and game.save() == OK)
	assert(DirAccess.remove_absolute(game.SAVE) == OK)
	game.free()
	game = open()
	assert(game.coins == 3174 and game.parts[0] == 6)
	assert(game.save() == OK)
	game.free()
	print("PASS fresh, upgrade, invalid kit, missing primary and backup recovery")
	quit()
