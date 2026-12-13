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
var slow_read = false
var shade = false
var beam = false
var display = false
var path = OS.get_environment("AR_SHOTS")


func _initialize():
	run.call_deferred()


func floorLight(ndc):
	assert(ndc.size() == 9)
	var marker = Vector3(.3, 0., -.2)
	var screen = cam.unproject_position(marker) / cam.get_viewport().get_visible_rect().size
	var clip = Vector3.ZERO
	for j in 3:
		clip[j] = ndc[j] * marker.x + ndc[j+3] * marker.z + ndc[j+6]
	assert((Vector2(clip.x, -clip.y) * .5 / clip.z + Vector2(.5,.5)).distance_to(screen) < .001)
	calls += 1
	if slow_read:
		OS.delay_msec(7)
	var field = PackedFloat32Array()
	if beam:
		for i in Light.N:
			var d = (i%48-23.5)*.215+(i/48-23.5)*.1275+.38
			field.append(1. if absf(d) < .78 else .04)
		field.append_array(PackedFloat32Array([1.,.51,-.86]))
		return field
	for i in Light.N:
		field.append(.04 if shade and i % Light.SIDE < 27 else 1.)
	field.append_array(PackedFloat32Array([1. if shade else 0.,0.,0.]))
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
	deck.redraw(cam, bots)
	var base = await capture("studio")
	frame(.016)
	assert(room.weight == 0. and deck.slope == Vector3.ZERO and deck.density == 0.)
	assert(!deck.projector.visible)
	await capture("ambient")
	calls = 0
	room.countdown = 0.
	data.append_array(PackedFloat32Array([1, -.59,.8,.13, 5.,3.55,2.1, .77,.91,1.12,
		.12,.06,-.09, .28,.33,.41, -.18,-.11,-.03]))
	for i in 120:
		frame(1./60.)
	assert(calls <= 10 and calls >= 9 and room.weight == 1.)
	assert(deck.slope.x > .7 and deck.slope.z < 0.)
	var first = deck.projector
	var casters = first.used
	assert(first.visible and casters > 36)
	var original = first.projection * bots[0].hips.global_position
	bots[0].damage([1, 1, 1, 1, 1, 0], [-1, -1, -1, -1, -1, 0])
	frame(.016)
	assert(first.used == casters - 3 and !first.copies[casters-1].visible)
	bots[0].damage([1, 1, 1, 1, 1, 1], [-1, -1, -1, -1, -1, -1])
	frame(.016)
	assert(first.used == casters and first.copies[casters-1].visible)
	assert(original.x > bots[0].hips.global_position.x)
	assert(original.distance_to(first.projection * bots[0].hips.global_position) < .002)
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
	# Full keeps the same target sampling rate and projects even with low scene detail.
	var before = calls
	slow_read = true
	for i in 100:
		frame(.06)
	assert(!room.reduced and first.visible and calls - before >= 29)
	deck.redraw(cam, bots, false, true, null, room)
	assert(first.visible and first.used == casters)
	room.mode = Light.Mode.ADAPTIVE
	room.countdown = 0.
	frame(.016)
	assert(room.probe_cooldown > 0. and room.status().contains("paused"))
	slow_read = false
	for i in 100:
		frame(.06)
	var stopped = calls
	assert(room.reduced and room.weight == 1. and deck.slope.x > .7)
	assert(!first.visible)
	for i in 60:
		frame(.016)
	assert(calls == stopped)
	for i in 160:
		frame(1./30.)
	assert(!room.reduced and room.weight == 1. and calls > stopped)
	assert(first.visible and room.frame_time > .032)
	# A preempted test runner can also trigger a real read cooldown.
	room.probe_cooldown = 0.
	assert(room.status().contains("slower sampling"))
	data[31] = 0.
	for i in 130:
		frame(1./60.)
	assert(room.weight == 0. and deck.slope == Vector3.ZERO and !first.visible)
	# Weak, diffuse illumination can have a bright side even with no key.
	for j in range(32,38):
		data[j] = 0.
	data[31] = 1.
	for i in 150:
		frame(1./60.)
	assert(room.key_power < .16 and deck.spread > .16 and deck.slope.x < 0.)
	await capture("diffuse")
	# Isolate the strip test from the intentional slow-read Adaptive cooldown.
	room = Light.new()
	beam = true
	data[32] = .17
	data[33] = .81
	data[34] = -.56
	for j in range(35,38):
		data[j] = 1.4
	for i in 150:
		frame(1./60.)
	assert(deck.slope.normalized().dot(Vector3(-.51,0,.86)) > .99)
	assert(room.at(Vector3(-.8,0,0)) > .95 and room.at(Vector3(1.,0,0)) < .1)
	# A tilted plate spans both sides of the measured strip at the same height.
	assert(room.at(Vector3(-.8,1,0) + deck.slope) > .95)
	assert(room.at(Vector3(1,1,0) + deck.slope) < .1)
	await capture("strip")
	for i in 150:
		room.update(cam, data, Basis.IDENTITY, 1./60., null)
	assert(room.at(Vector3(1.,0,0)) > .99)
	room.clear()
	room = Light.new()
	room.mode = Light.Mode.SOFT
	before = calls
	for i in 100:
		frame(.06)
	assert(!first.visible and calls == before and !room.reduced and room.weight == 0.)
	room.clear()
	deck.redraw(cam, bots)
	assert(deck.slope == Ground.KEY and first.visible and !first.material_override.get_shader_parameter("ar"))
	var restored = await capture("restored")
	if display:
		assert(absf(brightness(restored, bots[0]) / brightness(base, bots[0]) - 1.) < .01)
	print("PASS floor patches, light reversal, orbit, FAR, estimate loss and studio recovery")
	quit()
