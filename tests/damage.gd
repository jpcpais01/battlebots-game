extends SceneTree
# Feed known hit volumes to the broadcast layer in a controlled pose. The
# headless renderer still builds mesh data and evaluates the replay cursor.
var game
var b
var fighter
var bot


func _initialize():
	game = preload("res://main.tscn").instantiate()
	root.add_child(game)
	run.call_deferred()


func hit(volume, hp, t, velocity = Vector3(-6, 0, 0), power = 19.):
	b.sim.clock = t
	var zone = fighter.vol[2][volume]
	var side = fighter.vol[3][volume]
	fighter.parts[zone] = hp
	if hp <= 0.:
		fighter.broken[zone] = maxi(side, 0)
	var normal = Vector3.RIGHT
	var p = fighter.vol[0][volume] + normal * fighter.vol[1][volume]
	b.react(["hit", 1, "CROSS", zone, power, false, p, -1, 125., "Cross", volume, normal, velocity, Vector3.ZERO])
	b.apply(b.sim.frame(), t)
	b.impacts.render(b.wear, t, game.cam, game.audio)
	return b.wear.events.back()


func run():
	game.set_process(false)
	game.audio.enabled = false
	for maker in 4:
		game.parts = [maker, maker, maker, maker, maker, maker]
		game.start("quick")
		b = game.bout
		fighter = b.sim.fighters[0]
		bot = b.bots[0]
		var clean = b.sim.frame()
		for i in 2:
			assert(game.hud.part_ratios(i) == [1., 1., 1., 1., 1., 1.])
		fighter.hp = 93.
		fighter.energy = 44.
		var first = hit(15, 46., .1)
		assert(first.node.get_parent() == bot.limbs[1][1] and first.tear == null)
		assert(first.material != bot.Forge.alloy and first.node.material_override == first.material)
		var early = b.sim.frame()
		assert(is_equal_approx(game.hud.part_ratios(0)[3], 46. / fighter.durability[3]))
		assert(game.hud.part_ratios(1)[3] == 1.)
		var second = hit(15, 12., .32)
		assert(second.tear.visible and second.grade > first.grade)
		assert(second.material.get_shader_parameter("prior_dent").w > 0.)
		assert(b.impacts.hot > 0 and b.impacts.cool > 0)
		assert(second.tear.get_meta("ends").size() == 2)
		# Start the next hit while the display is interpolating behind it.
		b.apply(early, .1)
		var scrape = hit(15, 11., .34, Vector3(-1, 8, 3), 1.)
		assert(scrape.previous == second and scrape.tear == null and second.tear.visible)
		assert(scrape.material.get_shader_parameter("shear").w > .65)
		assert(scrape.material.get_shader_parameter("deep_dent") == first.material.get_shader_parameter("dent"))
		assert(scrape.force < second.force)
		var broken = hit(13, -1., .51)
		assert(broken.tear.get_meta("ends").size() == 4)
		var late = b.sim.frame()
		assert(broken.tear.get_parent() == bot.chest)
		assert(!bot.limbs[1][0].visible and bot.limbs[0][0].visible)
		assert(b.wear.debris.size() == 1 and b.wear.debris[0].node.visible)
		b.apply(clean, 0.)
		assert(game.hud.part_ratios(0)[3] == 1. and b.display[0][4][3] == -1)
		assert(b.display[0][6] == 155. and b.display[0][7] == 100.)
		assert(b.wear.cursor == 0 and b.wear.active.is_empty() and !broken.tear.visible)
		assert(!b.wear.debris[0].node.visible and first.node.material_override == bot.Forge.alloy)
		assert(bot.limbs[1][0].visible)
		b.apply(early, .1)
		assert(first.node.material_override == first.material and !second.tear.visible)
		b.apply(late, .51)
		assert(game.hud.part_ratios(0)[3] == 0. and b.display[0][4][3] == 1)
		assert(b.display[0][6] == 93. and b.display[0][7] == 44.)
		assert(b.wear.cursor == 4 and broken.tear.visible and b.wear.debris[0].node.visible)
		assert(!bot.limbs[1][0].visible)
		var arm = b.wear.debris[0]
		b.wear.seek(.72)
		var flight = arm.node.transform
		b.wear.seek(3.)
		var resting = arm.node.transform
		assert(is_equal_approx(resting.origin.y, b.wear.clearance(arm.bounds, resting.basis)))
		var link = arm.node.get_child(-1).position - arm.node.get_child(0).position
		assert(absf((resting.basis * link).y) < .001)
		b.wear.seek(.72)
		assert(arm.node.transform.is_equal_approx(flight))
		b.wear.seek(4.)
		assert(arm.node.transform.is_equal_approx(resting))
		b.wear.seek(.51)
		for index in [0, 1, 2, 7, 9]:
			var e = hit(index, 0., b.sim.clock + .01)
			assert(e.broken and e.tear.is_visible_in_tree())
		assert(b.impacts.hot <= 112 and b.impacts.cool <= 64)
		b.impacts.render(b.wear, 25., game.cam, game.audio)
		assert(b.impacts.hot == 0 and b.impacts.cool == 0)
		assert(b.wear.cursor == 9)
		await process_frame
	print("PASS damage tracking, all six slots on four kits, replay rewind, bounded sparks, steam and debris")
	quit()
