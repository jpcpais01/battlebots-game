extends SceneTree
# Original synthetic light measurements. No device, camera or player profile required.
const Light = preload("res://ar_illumination.gd")
const Ground = preload("res://ground.gd")
const Chassis = preload("res://chassis.gd")
var room = Light.new()
var deck = Ground.new()
var cam = Camera3D.new()
var bots = []
var data = PackedFloat32Array()
var calls = 0
var shade = false
var display = false
var path = OS.get_environment("AR_SHOTS")


func _initialize():
	run.call_deferred()


func floorLight(ndc):
	assert(ndc.size() == 128)
	calls += 1
	var field = PackedFloat32Array()
	for i in 64:
		field.append(.15 if shade and i % 8 < 4 else .82)
	return field


func frame(dt, rotation = Basis.IDENTITY):
	room.update(cam, data, rotation, dt, self)
	deck.redraw(cam, bots, false, false, null, room)


func capture(label):
	if !display:
		return null
	await process_frame
	await RenderingServer.frame_post_draw
	var image = root.get_texture().get_image()
	if path:
		image.save_png(path + "/" + label + ".png")
	return image


func brightness(image, bot):
	var center = cam.unproject_position(bot.chest.global_position + Vector3.UP * .32)
	var size = root.get_visible_rect().size
	var sum = 0.
	for i in range(-28, 29, 2):
		for j in range(-36, 37, 2):
			var p = (center + Vector2(i,j)) / size * Vector2(image.get_size())
			sum += image.get_pixelv(Vector2i(p)).get_luminance()
	return sum


func run():
	display = DisplayServer.get_name() != "headless"
	root.add_child(cam)
	root.add_child(deck)
	cam.fov = 29.
	cam.look_at_from_position(Vector3(0., 3.8, 6.6), Vector3(0., 1.12, 0.))
	var plane = MeshInstance3D.new()
	plane.mesh = PlaneMesh.new()
	plane.mesh.size = Vector2(70., 70.)
	var material = StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.albedo_color = Color("acaaaa")
	plane.material_override = material
	root.add_child(plane)
	for kit in [[0, 0, 0, 0, 0, 0], [1, 2, 3, 0, 2, 1]]:
		var bot = Chassis.new()
		root.add_child(bot)
		bot.build(kit, 0)
		if bots.is_empty():
			bot.apply_skin(12)
		bot.pose({"guard": .94}, .5)
		bot.position.x = -1.32 if bots.is_empty() else 1.32
		bot.rotation.y = -signf(bot.position.x) * .52
		bots.append(bot)
	data.resize(31)
	data[10] = 1.
	data[11] = 1.
	data[12] = 1.
	frame(.016)
	assert(room.weight == 0. and deck.slope == Ground.KEY and calls == 0)
	var base = await capture("studio")
	data.append_array(PackedFloat32Array([1, -.59,.8,.13, 5.,3.55,2.1, .77,.91,1.12,
		.12,.06,-.09, .28,.33,.41, -.18,-.11,-.03]))
	for i in 120:
		frame(1./60.)
	assert(calls <= 10 and calls >= 9 and room.weight == 1.)
	assert(deck.slope.x > .7 and deck.slope.z < 0.)
	var axis = deck.slope
	var sunny = await capture("warm")
	shade = true
	for i in 60:
		frame(1./60.)
	assert(room.at(Vector3(-2,0,0)) < .48 and room.at(Vector3(2,0,0)) > .99)
	var shadow = await capture("shade")
	if display:
		var ratio = brightness(shadow, bots[0]) / brightness(sunny, bots[0])
		var other = brightness(shadow, bots[1]) / brightness(sunny, bots[1])
		print("Shaded torso ", ratio, " lit torso ", other)
		assert(ratio < .96 and other > .96)
	for i in 90:
		var angle = TAU * (i+1) / 90.
		cam.look_at_from_position(Vector3(6.6*sin(angle), 3.8, 6.6*cos(angle)), Vector3(0,1.12,0))
		var eye = cam.transform
		frame(1./30.)
		assert(cam.transform == eye and deck.slope.distance_to(axis) < .002)
		if i == 30:
			await capture("orbit")
	var last = room.direction
	data[31] = 0.
	for i in 12:
		frame(1./30.)
	assert(room.weight == 1. and room.direction == last)
	data[31] = 1.
	shade = false
	# FAR converts the observer's basis to the aimed floor basis.
	var rotation = Basis(Vector3.UP, PI)
	data[35] = 2.
	data[37] = 5.
	for i in 90:
		frame(1./30., rotation)
	assert(deck.slope.x < -.7 and deck.slope.z > 0. and room.direct.z > room.direct.x)
	await capture("cool")
	for i in 100:
		frame(.06)
	var stopped = calls
	assert(room.reduced and room.weight == 0.)
	for i in 60:
		frame(.016)
	assert(calls == stopped)
	for i in 300:
		frame(.016)
	assert(!room.reduced and room.weight == 1. and calls > stopped)
	data[31] = 0.
	for i in 130:
		frame(1./60.)
	assert(room.weight == 0. and deck.slope == Ground.KEY)
	room.clear()
	deck.redraw(cam, bots)
	var restored = await capture("restored")
	if display:
		assert(absf(brightness(restored, bots[0]) / brightness(base, bots[0]) - 1.) < .01)
	print("PASS floor patches, light reversal, orbit, FAR, estimate loss and studio recovery")
	quit()
