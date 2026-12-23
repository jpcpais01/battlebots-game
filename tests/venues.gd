extends SceneTree
# Run with GLES and a disposable career. Exercise both exported and source builds.
const Main = preload("res://main.tscn")
var game


func _initialize():
	if DisplayServer.get_name() == "headless" or !OS.get_environment("XDG_DATA_HOME").begins_with("/tmp/bb-test-"):
		quit(2)
		return
	test.call_deferred()


func boot():
	game = Main.instantiate()
	root.add_child(game)
	game.set_process(false)
	game.audio.enabled = false
	game.beach = false
	game.go("home")


func sample(clock, reaction=.69):
	game.arena.sight(game.cam, reaction, clock)
	await process_frame
	await RenderingServer.frame_post_draw
	return root.get_texture().get_image().get_data()


func test():
	boot()
	assert(!game.location_id and !game.valid_field("location_id", -1))
	assert(!game.valid_field("location_id", 4) and !game.valid_field("location_id", "1"))
	var seats = {}
	for quality in [0, 1]:
		game.set_graphics("detail", quality)
		for index in [1,2,3]:
			game.action("fight")
			game.action("venues")
			game.action("stage/9")
			assert(game.selecting_venue)
			game.action("stage/" + str(index))
			assert(game.location_id == index and !game.selecting_venue)
			seed(43)
			game.action("normal")
			var venue = game.arena
			assert(venue.location_id == index and game.bout.venue == venue)
			assert(venue.visible and game.lighting.venue_light == index)
			assert(venue.fence.size() == 8 and venue.banners.size() == 8)
			assert(venue.wings.size() == (9 if index == 2 else 8))
			assert(venue.capacity > 60)
			var audience = 0
			for sector in venue.terraces.size():
				var bank = venue.terraces[sector]
				if bank:
					audience += bank.multimesh.instance_count
					var tier = venue.Spectators.Detail.RAIL if sector%2==0 else venue.Spectators.Detail.BANK
					if quality: tier = venue.Spectators.Detail.ECO
					assert(bank.multimesh.mesh == venue.Spectators.model(tier))
			assert(audience==venue.capacity)
			if quality == 0:
				seats[index] = venue.capacity
			else:
				assert(venue.capacity < seats[index])
			game.action("skip")
			for n in 97:
				game._process(1. / 30.)
			assert(venue.footing.times.size() > 0)
			var center = (game.bout.bots[0].position+game.bout.bots[1].position)*.5
			assert(venue.people.get_shader_parameter("focus").is_equal_approx(Vector2(center.x,center.z)))
			assert(!game.bout.entrance and game.bout.sim.fence_radius == game.Spec.FENCE)
			game.cam.look_at_from_position(Vector3(.5, 1.4, 6.4), Vector3(0, 1.8, 0))
			game.cam.fov = 46.
			game.hud.hide()
			await sample(1.)
			var live = await sample(2.)
			var roar = await sample(2.,1.4)
			assert(roar!=live)
			var later = await sample(4.)
			var replay = await sample(2.)
			assert(live != later and live == replay)
			assert(!venue.fence[0].visible and venue.fence[4].visible)
			game.hud.show()
			game.go("home")
			assert(!venue.visible and !game.lighting.venue_light)
			await process_frame
			print("PASS venue ",index," detail ",quality," capacity ",venue.capacity," and replay")
	game.queue_free()
	await process_frame
	boot()
	assert(game.location_id == 3 and !game.full_detail)
	game.start("team",true)
	assert(game.ar and !game.arena.visible and !game.lighting.venue_light)
	game.action("arena")
	assert(game.lighting.venue_light == 3 and game.bout.bots.size() == 4)
	game.go("home")
	game.start("sky")
	assert(!game.lighting.venue_light and !game.arena.visible and game.bout.suit)
	game.go("home")
	game.go("world")
	game.action("cup")
	game.action("venues")
	game.action("stage/0")
	game.action("normal")
	assert(game.arena.visible and game.arena.location_id == 0 and game.match_type == "cup")
	game.go("home")
	game.queue_free()
	await process_frame
	print("PASS venue persistence, team AR fallback, Skybreak isolation and original cup arena")
	quit()
