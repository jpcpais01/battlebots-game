extends SceneTree
# Controlled close-up for inspecting material transitions at 30 fps. It places
# hits at known volumes and drives the real broadcast damage system.
var game
var b
var fighter
var bot
var frame = 0
var time = 0.


func _initialize():
	game = preload("res://main.tscn").instantiate()
	root.add_child(game)
	setup.call_deferred()


func setup():
	game.set_process(false)
	game.parts = [0, 0, 0, 0, 0, 0]
	game.paint = 0
	game.hud.visible = false
	seed(3)
	game.start("quick")
	game.action("skip")
	b = game.bout
	b.bots[1].visible = false
	bot = b.bots[0]
	fighter = b.sim.fighters[0]
	fighter.pos = Vector3.ZERO
	game.cam.fov = 27.
	game.audio.enabled = false


func hit(volume, hp, force):
	var zone = fighter.vol[2][volume]
	fighter.parts[zone] = hp
	if hp <= 0.:
		fighter.broken[zone] = maxi(0, fighter.vol[3][volume])
	var normal = Vector3.BACK
	var p = fighter.vol[0][volume] + normal * fighter.vol[1][volume]
	# First strike skids across the shoulder, the later blow drives inward.
	var travel = Vector3(5., -2., -4.) if frame == 25 else Vector3(-1., .6, -7.)
	b.react(["hit", 1, "CROSS", zone, force, false, p, -1, 125., "Cross", volume, normal, travel, Vector3.ZERO])


func _process(_dt):
	if !b:
		return false
	frame += 1
	time += .025
	b.sim.clock = time
	fighter.yaw = -.32 - .22 * smoothstep(.1, 5.7, time)
	fighter.pose = bot.Rig.solve(bot.parts, {}, time)
	fighter.vol = bot.Rig.shapes(fighter)
	if b.flash.w > 0.:
		b.flash.w = maxf(0., b.flash.w - .052)
	match frame:
		25:
			hit(12, 64., 9.)
		65:
			hit(0, 19., 17.)
		99:
			hit(12, 17., 21.)
		159:
			hit(13, -3., 23.)
	# This controlled camera bypasses the broadcast playback cursor.
	b.set_light(b.flash, b.flash_rgb)
	b.apply(b.sim.frame(), time)
	var shift = smoothstep(2.7, 5.2, time)
	game.cam.position = Vector3(.06, 1.98, 3.54 + .34 * shift)
	game.cam.look_at(Vector3(.21 * shift, 1.91 - .14 * shift, 0))
	b.venue.sight(game.cam, .2)
	game.lighting.redraw(game.cam, b.bots)
	b.impacts.render(b.wear, time, game.cam, game.audio)
	return frame >= 239
