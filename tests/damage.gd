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


func hit(volume, hp, t, velocity = Vector3(-6, 0, 0), power = 19., fx = -1):
	b.sim.clock = t
	var zone = fighter.vol[2][volume]
	var side = fighter.vol[3][volume]
	fighter.parts[zone] = hp
	if zone >= 3:
		fighter.mounts[(zone - 3) * 2 + side] = maxf(hp, 0.) / fighter.durability[zone]
	if hp <= 0.:
		fighter.broken[zone] = maxi(side, 0)
	var normal = Vector3.RIGHT
	var p = fighter.vol[0][volume] + normal * fighter.vol[1][volume]
	b.react(["hit", 1, "CROSS", zone, power, false, p, fx, 125., "Cross", volume, normal, velocity, Vector3.ZERO])
	b.apply(b.sim.frame(), t)
	b.impacts.render(b.wear, t, game.cam, game.audio)
	return b.wear.events.back()


func check_floor():
	var Part = preload("res://floor_part.gd")
	var box = AABB(Vector3(-.14, 0, -.14), Vector3(.28, .22, .28))
	var bounds = [[Transform3D.IDENTITY, box]]
	var fast = Part.new(bounds, Transform3D.IDENTITY, 6.)
	var heavy = Part.new(bounds, Transform3D.IDENTITY, 18.)
	for body in [fast, heavy]:
		body.touch(Vector3(-.45, .5, 0), Vector3(.45, .5, 0), .1)
		assert(body.velocity == Vector3.ZERO)
		# Both endpoints clear the shell, but the swept boot crosses it.
		body.touch(Vector3(-.45, .12, .07), Vector3(.45, .12, .07), .1)
		assert(body.velocity.x > 0. and absf(body.spin) > .1)
	assert(fast.velocity.length() > heavy.velocity.length())
	var edge = preload("res://spec.gd").FENCE
	var rim = Part.new(bounds, Transform3D(Basis.IDENTITY, Vector3(edge - .21, 0, 0)), 6.)
	rim.touch(Vector3(edge - .45, .11, 0), Vector3(edge - .35, .11, 0), .1)
	var empty = PackedVector4Array()
	for i in 120:
		rim.advance(i / 60., empty, empty)
		assert(rim.center.x + rim.offset.x + rim.reach < edge + .001)
	assert(rim.velocity == Vector3.ZERO and rim.offset.x < 0.)
	print("PASS boot sweeps, overhead clearance, mass, spin and octagon containment")


func walk_over(arm, side):
	var body = arm.body
	var k = side * 8 + 6
	var pose = {k: Vector3.ZERO, k + 1: Vector3.ZERO}
	var walker = {
		"pose": pose, "height": 1., "air": 0., "yaw": 0., "pos": body.center,
		"broken": [-1, -1, -1, -1, -1, 1 - side]
	}
	# An absent boot must have no contact, even inside the part.
	var other = (1 - side) * 8 + 6
	pose[other] = Vector3(0., .127, 0.)
	pose[other + 1] = Vector3.ZERO
	for i in 32:
		pose[k] = Vector3(-1. + .05 * i, 1.8, 0.)
		b.wear.advance_floor(3. + i / 60., [walker])
	assert(body.samples.is_empty())
	for i in 41:
		pose[k] = Vector3(-1. + .05 * i, .127, 0.)
		b.wear.advance_floor(3.6 + i / 60., [walker])
	assert(body.offset.length() > .1)
	var live = body.offset
	b.wear.seek(4.22)
	var after = arm.node.transform
	assert(after.origin.distance_to(arm.resting.origin) > .05)
	assert(is_equal_approx(after.origin.y, arm.resting.origin.y))
	b.wear.seek(3.53)
	assert(arm.node.transform.is_equal_approx(arm.resting))
	b.wear.seek(4.22)
	assert(arm.node.transform.is_equal_approx(after) and live == body.offset)
	b.wear.coast(6.)
	assert(body.velocity == Vector3.ZERO and body.spin == 0.)
	assert(body.samples.size() <= body.HISTORY)


func check_impacts(e):
	var fx = b.impacts
	assert(!e.electric and e.jets.has(0))
	assert(e.radius > e.previous.radius)
	assert(e.material.get_shader_parameter("axis_grade").w > .93)
	assert(e.tear.mesh.get_surface_count() == 1)
	assert(e.tear.get_aabb().size.z > 1.)
	assert(e.material.shader == preload("res://fracture.gd").PUNCTURED)
	var opening = Transform3D(e.material.get_shader_parameter("cut_frame_a"))
	assert((opening * e.tear.position).length() < .00001)
	assert(e.material.get_shader_parameter("cut_a") == e.tear.get_meta("cut"))
	assert(e.material.get_shader_parameter("wear_map") == bot.finish_material.get_shader_parameter("wear_map"))
	if bot.skin_id:
		assert(e.material.get_shader_parameter("wrap_tile") == game.skins.coating(bot.skin_id))
	var delay = 0.
	var kinds = {}
	for particle in e.spray:
		var velocity = particle[0]
		var floor_t = particle[4]
		var origin = particle[5]
		var bottom = origin.y + (velocity.y - 4.905 * floor_t) * floor_t
		assert(absf(bottom - .018) < .001)
		assert(origin.distance_to(e.contact) < e.radius * .46)
		kinds[particle[3]] = true
		delay = maxf(delay, particle[6])
	assert(delay > .025 and kinds.has(fx.CHIP) and kinds.has(fx.OIL) and kinds.has(fx.EMBER))
	assert(e.flakes.size() >= 4)
	for flake in e.flakes:
		var early: Transform3D = flake.at(.08)
		assert(!early.basis.is_equal_approx(flake.at(.10).basis))
		assert(flake.at(2.6).is_equal_approx(flake.stopped))
		assert(absf(flake.stopped.basis.y.normalized().y) > .999)
		assert(absf(flake.stopped.origin.y - flake.clearance(flake.stopped.basis)) < .0001)
		for i in 130:
			var px: Transform3D = flake.at(i / 60.)
			assert(px.origin.y >= flake.clearance(px.basis) - .0001)
		assert(flake.at(.08) == early)

	var start = bot.position
	var economy = fx.eco
	var first = e.jets[0][0]
	bot.position += Vector3(.26, 0, 0)
	fx.eco = false
	fx.render(b.wear, .49, game.cam, game.audio)
	assert(e.jets[0][0] == first)
	assert(e.jets[2][0].is_equal_approx(first + Vector3(.26, 0, 0)))
	var full = Vector3i(fx.hot, fx.cool, fx.mist_count)
	var flakes = fx.scrap.count
	assert(flakes >= 4)
	assert(full.z > 3 and full.x > 20)
	var release = e.jets.duplicate(true)
	fx.eco = true
	fx.render(b.wear, .49, game.cam, game.audio)
	assert(fx.hot < full.x and fx.cool < full.y and fx.mist_count < full.z)
	assert(fx.scrap.count < flakes)
	fx.eco = false
	bot.position = start
	b.wear.seek(.16)
	fx.render(b.wear, .16, game.cam, game.audio)
	assert(!e.tear.visible and fx.mist_count == 0)
	b.wear.seek(.49)
	fx.render(b.wear, .49, game.cam, game.audio)
	assert(release == e.jets and full == Vector3i(fx.hot, fx.cool, fx.mist_count))
	assert(fx.scrap.count == flakes)
	# The jet has shut off, but released steam is still expanding.
	fx.render(b.wear, 1.17, game.cam, game.audio)
	assert(fx.mist_count > 0)
	fx.render(b.wear, 2.2, game.cam, game.audio)
	assert(fx.mist_count == 0 and fx.hot == 0 and fx.cool - fx.shadows == e.oil.size())
	assert(fx.shadows > 0 and fx.scrap.count == flakes)
	fx.eco = economy


func check_scars():
	var wear = b.wear
	var press = hit(6, 30., .2, Vector3(-6, 0, 0), 2.)
	var fire = hit(6, 14., .3, Vector3(-7, 0, 0), 9., 8)
	assert(fire.node == press.node and fire.process == wear.BURN and !fire.tear)
	assert(fire.flakes.is_empty() and fire.oil.is_empty())
	var model = preload("res://fracture.gd").new()
	model.remember(fire.material, "")
	assert(model.crushed(fire.point) == fire.point)
	model = preload("res://fracture.gd").new()
	model.remember(fire.material, "prior_")
	assert(model.crushed(press.point).distance_to(press.point) > .005)
	var cut = hit(6, 9., .45, Vector3(-4, 1, 4), 12., 9)
	assert(cut.tear.visible and cut.deepest == press)
	assert(cut.material.get_shader_parameter("scar_modes") == Vector3(wear.CUT, wear.BURN, wear.PRESS))
	var arc = hit(6, 8., .5, Vector3(-8, 2, 1), 11., 1)
	assert(arc.material.get_shader_parameter("scar_modes") == Vector3(wear.ARC, wear.CUT, wear.BURN))
	assert(!cut.tear.visible and arc.tear.visible)
	wear.seek(2.)
	assert(arc.heat == 0. and arc.older.x == 0. and arc.older.y > .38)
	var heat = arc.older
	wear.seek(6.)
	assert(arc.older == Vector2.ZERO)
	wear.seek(.46)
	assert(cut.tear.visible and !arc.tear.visible)
	wear.seek(.31)
	assert(!cut.tear.visible and fire.node.material_override == fire.material)
	wear.seek(2.)
	assert(arc.older == heat and arc.tear.visible)


func check_broken_lines():
	var wear = b.wear
	var frame = fighter.pose
	for parent in [bot.head, bot.core, bot.chest, bot.hips] + bot.limbs[0] + bot.limbs[1]:
		var side := int(parent in bot.limbs[1])
		var sampled = bot.global_transform * bot.mount_frame(parent, frame, side)
		assert(sampled.is_equal_approx(parent.global_transform))
	var snap = hit(13, 0., 2.2)
	var wire = snap.cables
	var first = snap.tear.get_meta("ends")
	var initial: Vector3 = first[0]
	var base = fighter.pos
	var launch: Transform3D = snap.nozzles[0]
	var saved
	for j in range(1, 154):
		var dt = j / 60.
		fighter.pos = base + Vector3.RIGHT * dt * .64
		fighter.yaw = PI * .5 + smoothstep(.44, .74, dt) * .67
		# The display may still be half a tick before the break.
		if j == 1:
			wear.seek(snap.when - .008)
		wear.advance_wounds(snap.when + dt, b.sim.fighters)
		wear.seek(snap.when + dt)
		for i in 4:
			var tip = snap.tear.get_meta("ends")[i]
			assert(is_equal_approx(tip.distance_to(wire.anchors[i]), wire.rest[i].length()))
			assert(tip.z > wire.anchors[i].z)
		if j == 14:
			saved = snap.tear.get_meta("ends")
			assert(saved[0].distance_to(initial) > .21)
	assert(snap.nozzles.has(34))
	assert(snap.nozzles[3].origin.is_equal_approx(launch.origin + Vector3.RIGHT * 3. * .052 * .64))
	wear.seek(snap.when)
	for i in 4:
		assert(snap.tear.get_meta("ends")[i].is_equal_approx(first[i]))
	wear.seek(snap.when + 14. / 60.)
	for i in 4:
		assert(snap.tear.get_meta("ends")[i].is_equal_approx(saved[i]))
	assert(snap.tear.mesh.get_surface_count() == 1)
	print("PASS moving sockets, four independent wire lengths, fixed pressure releases and rewound tips")


func check_panels():
	var wear = preload("res://damage.gd").new()
	var fixture = Node3D.new()
	root.add_child(fixture)
	var shell = MeshInstance3D.new()
	shell.mesh = BoxMesh.new()
	shell.mesh.size = Vector3(.3, .3, .04)
	fixture.add_child(shell)
	var vane = MeshInstance3D.new()
	vane.mesh = shell.mesh
	shell.add_child(vane)
	vane.set_meta("armor_panel", true)
	vane.position.z = .12
	var target = Vector3.BACK * .17
	var strike = wear.trace(fixture, target, Vector3.BACK)
	assert(strike.node == vane)
	assert(is_equal_approx(vane.to_global(strike.point).z, .14))
	# Aim past the vane. A shorter fallback toward its center should
	# not steal a direct hit on the back shell.
	vane.position.x = .18
	assert(wear.trace(fixture, target, Vector3.BACK).node == shell)
	vane.position.x = 0.
	vane.visible = false
	assert(wear.trace(fixture, target, Vector3.BACK).node == shell)
	vane.visible = true
	shell.visible = false
	assert(wear.trace(fixture, target, Vector3.BACK).is_empty())
	fixture.free()
	print("PASS moving panel contact, direct ray priority and hidden shells")


func run():
	check_panels()
	check_floor()
	game.set_process(false)
	game.audio.enabled = false
	for maker in preload("res://spec.gd").FACTORIES:
		game.parts = [maker, maker, maker, maker, maker, maker]
		game.skins.equipped = [0, 3, 8, 12, 0, 15, 20][maker]
		game.start("quick")
		game.action("skip")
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
		assert(first.material != bot.finish_material and first.node.material_override == first.material)
		if bot.skin_id:
			var tile = game.skins.coating(bot.skin_id)
			assert(first.material.get_shader_parameter("wrap_tile") == tile)
			assert(bot.finish_material != b.bots[1].finish_material)
		var early = b.sim.frame()
		assert(is_equal_approx(game.hud.part_ratios(0)[3], 46. / fighter.durability[3]))
		assert(game.hud.part_ratios(1)[3] == 1.)
		var second = hit(15, 12., .32)
		assert(second.tear.visible and second.grade > first.grade)
		assert(second.material.get_shader_parameter("prior_dent").w > 0.)
		assert(b.impacts.hot > 0 and b.impacts.cool > 0)
		assert(second.tear.get_meta("ends").size() == 2)
		check_impacts(second)
		# Start the next hit while the display is interpolating behind it.
		b.apply(early, .1)
		var scrape = hit(15, 11., .34, Vector3(-1, 8, 3), 1.)
		assert(scrape.previous == second and scrape.tear == null and second.tear.visible)
		assert(scrape.material.get_shader_parameter("shear").w > .65)
		assert(scrape.material.get_shader_parameter("deep_dent") == first.material.get_shader_parameter("dent"))
		# Older cuts cool independently through both directions of replay.
		var warmth = scrape.material.get_shader_parameter("older_heat")
		assert(is_equal_approx(warmth.x, second.force * (1. - .02 / 1.08)))
		assert(is_equal_approx(warmth.y, first.force * (1. - .24 / 1.08)))
		b.wear.seek(2.)
		assert(scrape.material.get_shader_parameter("older_heat") == Vector2.ZERO)
		b.wear.seek(.34)
		assert(scrape.material.get_shader_parameter("older_heat") == warmth)
		assert(scrape.force < second.force)
		assert(scrape.material.get_shader_parameter("axis_grade").w < .6)
		var broken = hit(13, -1., .51)
		assert(broken.tear.get_meta("ends").size() == 4)
		var late = b.sim.frame()
		assert(broken.tear.get_parent() == bot.chest)
		assert(!bot.limbs[1][0].visible and bot.limbs[0][0].visible)
		assert(b.wear.debris.size() == 1 and b.wear.debris[0].node.visible)
		b.apply(clean, 0.)
		assert(game.hud.part_ratios(0)[3] == 1. and b.display[0][4][3] == -1)
		assert(b.display[0][8][0] == 1. and b.display[0][8][1] == 1.)
		assert(b.display[0][6] == 155. and b.display[0][7] == 100.)
		assert(b.wear.cursor == 0 and b.wear.active.is_empty() and !broken.tear.visible)
		assert(!b.wear.debris[0].node.visible and first.node.material_override == bot.finish_material)
		assert(bot.limbs[1][0].visible)
		b.apply(early, .1)
		assert(first.node.material_override == first.material and !second.tear.visible)
		assert(is_equal_approx(b.display[0][8][1], 46. / fighter.durability[3]))
		b.apply(late, .51)
		assert(game.hud.part_ratios(0)[3] == 0. and b.display[0][4][3] == 1)
		assert(b.display[0][8][0] == 1. and b.display[0][8][1] == 0.)
		assert(b.display[0][6] == 93. and b.display[0][7] == 44.)
		assert(b.wear.cursor == 4 and broken.tear.visible and b.wear.debris[0].node.visible)
		assert(!bot.limbs[1][0].visible)
		var arm = b.wear.debris[0]
		b.wear.seek(.72)
		var flight = arm.node.transform
		b.wear.seek(3.)
		var resting = arm.node.transform
		var low = INF
		for bone in arm.node.get_children():
			for mesh in bone.get_children():
				if mesh is MeshInstance3D and mesh.visible:
					for point in mesh.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]:
						low = minf(low, mesh.to_global(point).y)
		assert(absf(low - .005) < .001)
		var link = arm.node.get_child(-1).position - arm.node.get_child(0).position
		assert(absf((resting.basis * link).y) < .001)
		b.wear.seek(.72)
		assert(arm.node.transform.is_equal_approx(flight))
		b.wear.seek(4.)
		assert(arm.node.transform.is_equal_approx(resting))
		walk_over(arm, maker % 2)
		b.wear.seek(.51)
		for index in [0, 1, 2, 7, 9]:
			var e = hit(index, 0., b.sim.clock + .01)
			assert(e.broken and e.tear.is_visible_in_tree())
			assert(e.electric == (e.zone in [0, 2, 4]))
			if index == 9:
				var leg = b.wear.debris.back()
				assert(leg.node.get_child_count() == 3 and e.tear.get_parent() == bot.hips)
				for k in [3, 4, 5]:
					assert(!bot.limbs[0][k].visible and bot.limbs[1][k].visible)
			if index == 0 and bot.crest:
				var helmet = b.wear.debris.back()
				assert(helmet.bounds.size() == 2 and !bot.crest.is_visible_in_tree())
				assert(helmet.node.get_child(0).get_node("Crest").mesh == bot.crest.mesh)
		assert(b.impacts.hot <= 112 and b.impacts.cool <= 64)
		b.impacts.render(b.wear, 25., game.cam, game.audio)
		assert(b.impacts.hot == 0 and b.impacts.cool == 0)
		assert(b.impacts.scrap.count == 0)
		assert(b.wear.cursor == 9)
		await process_frame
	game.start("quick")
	game.action("skip")
	b = game.bout
	fighter = b.sim.fighters[0]
	bot = b.bots[0]
	check_scars()
	check_broken_lines()
	print("PASS fitted fracture openings, independent burning, scored and arced panels, retained skins and replay")
	print("PASS grounded arm contacts, damage tracking, all six slots on six kits, replay rewind, bounded sparks, moving jets, Eco, oil and debris")
	quit()
