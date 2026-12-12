extends SceneTree
const Rig = preload("res://rig.gd")
const Spec = preload("res://spec.gd")


func _initialize():
	if not OS.get_environment("XDG_DATA_HOME").begins_with("/tmp/bb-test-"):
		printerr("Please run using XDG_DATA_HOME=$(mktemp -d /tmp/bb-test-XXXXXX)")
		quit(2)
		return
	test.call_deferred()


func check_rigs():
	# Exercise all slot combinations without constructing thousands of meshes.
	for code in 4096:
		var kit = []
		for i in 6:
			kit.append((code >> (2 * i)) & 3)
		var pose = Rig.solve(kit, {}, .52)
		var guard = Rig.solve(kit, {"guard": 1.}, .73)
		var volumes = Rig.shapes({
			"kit": kit, "pose": pose, "pos": Vector3.ZERO, "air": 0., "height": 1.,
			"yaw": 0., "broken": [-1, -1, -1, -1, -1, -1]
		})
		# A long trailing arm must clear even the widest knee and hip.
		for fist in [7, 16]:
			for bone in [1, 2, 8, 9, 17, 18]:
				var gap = volumes[0][fist].distance_to(volumes[0][bone])
				assert(gap >= volumes[1][fist] + volumes[1][bone])
		for frame in [pose, guard]:
			var chest = frame.hip * frame.chest
			assert(is_equal_approx(frame.head.origin.y, Spec.neck[kit[1]]))
			for j in 2:
				var k = j * 8
				var socket = chest * Vector3(Spec.span[kit[1]] * (2 * j - 1), Spec.socket_y[kit[1]], 0)
				assert(frame[k].is_equal_approx(socket))
				for m in 8:
					assert(frame[k + m].is_finite())
				var forearm = frame[k + 2] - frame[k + 1]
				var axis = Basis.from_euler(frame[k + 3]).z
				assert(axis.angle_to(forearm) < (.0001 if frame == pose else .341))
				assert(frame[k].distance_to(frame[k + 2]) <= Spec.arm_scale[kit[3]])
				assert(is_equal_approx(frame[k + 6].y, .125))
	return true


func test():
	if !check_rigs():
		quit(1)
		return
	seed(43)
	for maker in 4:
		for stage in 3:
			var rival = Spec.rival_kit(Spec.standard, maker, stage)
			assert(rival[0] == maker and rival[1] == maker and rival.count(maker) >= 4 + stage)
	var game = preload("res://main.tscn").instantiate()
	root.add_child(game)
	game.set_process(false)
	game.audio.enabled = false
	game.parts = [2, 0, 1, 0, 0, 0]
	game.owned = [5, 1, 3, 1, 1, 1]
	var original = game.parts.duplicate()
	game.rebuild()
	game.action("garage")
	game.action("sets")
	for maker in 4:
		game.action("setpreview/" + str(maker))
		game._process(.05)
		assert(game.hero.parts.count(maker) == 6 and game.parts == original)
		assert(game.hero.panels.has(maker))
		game.hero.damage([0, 0, 1, 1, 1, 1], [-1, -1, -1, -1, -1, -1])
		for panel in game.hero.panels[maker]:
			assert(!panel.is_visible_in_tree())
		await process_frame
	game.action("fitset")
	assert(game.parts == original)
	game.action("findpart")
	assert(game.page == "shop" and game.preview == 3 and game.hero.parts == [3, 0, 1, 0, 0, 0])
	game.action("back")
	assert(game.page == "garage" and game.hero.parts == original)
	game.action("sets")
	game.action("setpreview/1")
	game.action("slot/3")
	assert(!game.factory and game.hero.parts == original)
	game.action("sets")
	game.action("setpreview/2")
	game.action("back")
	assert(game.page == "home" and game.hero.parts == original and game.coins == 1200)
	game.action("settings")
	game.action("unlock")
	game.action("back")
	game.action("garage")
	game.action("sets")
	game.action("setpreview/3")
	game.action("fitset")
	game.action("back")
	assert(game.parts.count(3) == 6 and game.hero.parts == game.parts and game.coins == 1200)
	print(
		"PASS 4096 idle and guard rigs, factory previews, detached mechanisms, shop, set fitting and cup kits"
	)
	game.queue_free()
	await create_timer(.14).timeout
	quit()
