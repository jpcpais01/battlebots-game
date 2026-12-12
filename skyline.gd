extends Node3D
const Forge = preload("res://forge.gd")
const Hall = preload("res://hall.gd")
const Rig = preload("res://rig.gd")
const Spec = preload("res://spec.gd")
const Y = Vector3.UP
const Z = Vector3.BACK
const DARK = "17233a"
const NEON = "ffffff"
const PINK = "ff4ca4"
var material = ShaderMaterial.new()
var gate
var pod = Node3D.new()
var lid
var doors = []
var lanes = []
var bloom
var clock = 0.
var spool = AudioStreamPlayer.new()


func setup():
	spool.stream = preload("res://capsule.wav")
	spool.bus = "Battle mix"
	spool.volume_db = -6.
	add_child(spool)
	material.shader = preload("res://showroom.gdshader")
	var sky = MeshInstance3D.new()
	sky.mesh = QuadMesh.new()
	sky.mesh.size = Vector2(40, 17.5)
	sky.position = Vector3(0, .29, -13.)
	var canvas = StandardMaterial3D.new()
	canvas.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	canvas.albedo_texture = preload("res://harbor.jpg")
	sky.material_override = canvas
	add_child(sky)
	# Two elevated rail lines cut across the far side of the water.
	var f = Forge.new()
	for i in 2:
		var y = .37 + i * .47
		var z = -4.5 - i * 1.6
		f.box(Vector3(0, y, z), Vector3(26, .14, .3), DARK)
		f.box(
			Vector3(0, y + .045, z + .16),
			Vector3(26, .014, .02),
			PINK if i else "2c94e8",
			0,
			Vector3.ZERO,
			1,
			true
		)
		var train = Forge.new()
		for j in 4:
			train.box(Vector3(j * .98, .081, 0), Vector3(.952, .16, .17), "253264", .029)
			for k in 6:
				train.box(
					Vector3(j * .98 + k * .133 - .34, .091, .092),
					Vector3(.103, .058, .021),
					"ffe693" if i else "6dcbff",
					0,
					Vector3.ZERO,
					1,
					true
				)
		var line = train.finish(self, material)
		line.position = Vector3(0, y + .072, z)
		lanes.append(line)
	for s in [-1, 1]:
		for i in 3:
			var x = (2.24 + i * .76) * s
			f.box(Vector3(x, .26, -2.36), Vector3(.135, 4.7, .19), DARK, .023)
			f.box(
				Vector3(x, .8, -2.25),
				Vector3(.024, 3.55, .026),
				PINK if i == 0 else "4e78ed",
				0,
				Vector3.ZERO,
				1,
				true
			)
			f.box(Vector3(x, .93, -4.75), Vector3(.202, 5.6, .222), DARK)
	f.rod(-Y * .24, -Y * .008, 1.52, DARK, 80)
	f.rod(-Y * .44, -Y * .26, 1.85, DARK, 80)
	f.rod(-Y * .261, -Y * .244, 1.61, NEON, 80, true)
	f.ring(-Y * .004, 1.39, .028, NEON)
	f.ring(-Y * .005, 1.15, .011, "d38ff5")
	for i in 72:
		f.ring(
			-Y * .003,
			1.22,
			.078 if i % 6 == 0 else .03,
			NEON if i % 6 == 0 else "687ace",
			true,
			false,
			i * TAU / 72,
			.014,
			2
		)
	f.finish(self, material)
	# Floating illuminated timepiece. A single moving mesh carries all arcs.
	f = Forge.new()
	for i in 3:
		f.ring(Vector3.ZERO, 1.72, .049, DARK, false, true, i * TAU / 3, 1.95, 62)
		f.ring(Vector3.ZERO, 1.681, .019, NEON, true, true, i * TAU / 3, 1.95, 62)
		f.ring(Vector3.ZERO, 1.81, .012, PINK, true, true, i * TAU / 3, .83, 32)
	for i in 72:
		f.ring(Vector3.ZERO, 1.72, .046, NEON, true, true, TAU * i / 72, .009, 2)
	gate = f.finish(self, material)
	gate.position = Vector3(0, 1.42, -1.7)
	bloom = Hall.mist(self, Vector3(0, 1.23, -1.35), Color.WHITE, 4.9, 4.9)
	make_pod()
	return self


func make_pod():
	add_child(pod)
	var f = Forge.new()
	# One armored door is shared eight times. The clamps follow the doors.
	f.box(Vector3(0, 1.335, 0), Vector3(.867, 2.61, .12), DARK, .048)
	f.box(Vector3(0, 1.37, .077), Vector3(.756, 2.14, .097), "9baccc", .045)
	f.box(Vector3(0, 1.33, .137), Vector3(.648, 1.96, .041), "1d2952", .019)
	for s in [-1, 1]:
		f.box(
			Vector3(.389 * s, 1.34, .088), Vector3(.013, 2.33, .023), NEON, 0, Vector3.ZERO, 1, true
		)
		for y in [.27, 2.4]:
			f.box(Vector3(.26 * s, y, .131), Vector3(.245, .224, .151), "324365", .04)
			f.rod(Vector3(.26 * s, y, .203), Vector3(.26 * s, y, .226), .064, "091025", 6)
			f.rod(Vector3(.26 * s, y, .227), Vector3(.26 * s, y, .232), .031, NEON, 6, true)
	for j in 6:
		f.box(Vector3(0, .61 + j * .061, .169), Vector3(.428 - .043 * j, .022, .021), "708db7")
		f.box(
			Vector3(0, 1.91 + j * .061, .169),
			Vector3(.224 + .038 * j, .019, .02),
			NEON,
			0,
			Vector3.ZERO,
			1,
			true
		)
	var c = Vector3(0, 1.36, .166)
	f.rod(c, c + Z * .072, .364, DARK, 8)
	f.ring(c + Z * .073, .271, .022, NEON, true, true, 0., TAU, 8)
	f.box(c + Z * .082, Vector3(.222, .222, .035), "566ead", .011, Z * .785)
	f.box(c + Z * .105, Vector3(.141, .141, .02), NEON, 0, Z * .785, 1, true)
	var leaf = f.finish(pod, material)
	doors.append(leaf)
	for i in range(1, 8):
		var door = leaf.duplicate()
		pod.add_child(door)
		doors.append(door)
	f = Forge.new()
	f.rod(Y * 2.634, Y * 2.798, 1.24, DARK, 8, false, 1.08)
	f.rod(Y * 2.605, Y * 2.641, 1.19, NEON, 8, true)
	f.rod(Y * 2.799, Y * 2.865, .83, "7996b8", 8)
	lid = f.finish(pod, material)


func update(game, dt):
	clock += dt
	var book = game.skins
	var t = book.SHOW - book.reveal if book.reveal > 0. else -1.
	var opening = t >= 0.
	var sealed = book.confirming or opening
	var focus = book.last_pull > 0 or sealed
	var hue = (
		Color("82ecff")
		if book.confirming or (opening and t < .86)
		else (
			book.HUES[book.RARITY[book.selected]]
			if focus
			else Color(book.INKS[book.selected]) if book.selected else Color("8debff")
		)
	)
	var split = smoothstep(book.OPEN, book.OPEN + .68, t)
	var pulse = smoothstep(.71, book.OPEN, t) * (1. - smoothstep(book.OPEN, 2.52, t))
	var hero = game.hero
	var cam = game.cam
	var lift = smoothstep(1.54, 2.64, t) if opening else 1.
	var closeup = smoothstep(.14, 1.37, t) - smoothstep(1.37, 2.28, t)
	pod.visible = sealed and split < 1.
	hero.visible = !book.confirming and (!opening or t >= 1.52)
	hero.position.y = 0.
	if opening:
		hero.rotation.y = game.rotation_target - 2.37 * (1. - smoothstep(1.56, 3.27, t))
	else:
		hero.rotation.y = lerp_angle(hero.rotation.y, game.rotation_target, minf(1., dt * 11.))
	if opening and hero.visible:
		hero.pose(entrance(hero.parts, game.time, t), game.time)
	else:
		hero.pose({}, game.time)
	if pod.visible:
		pod.rotation.y = (
			.18 + clock * .12
			if book.confirming
			else .18 + clock * .12 + TAU * smoothstep(.06, 1.43, t)
		)
		lid.position.y = 3. * smoothstep(1.32, 1.84, t)
		for i in 8:
			var blade = doors[i]
			var axis = Basis(Y, TAU * i / 8.)
			blade.transform = Transform3D(
				axis * Basis(Vector3.RIGHT, split * 1.43),
				axis * Z * (1.051 + split * .93) - Y * split * 1.26
			)
	material.set_shader_parameter("accent", Vector3(hue.r, hue.g, hue.b))
	material.set_shader_parameter("pulse", pulse)
	gate.rotation.z = clock * .117 + smoothstep(.13, 2.42, t) * TAU
	bloom.modulate = Color(hue, .35 + pulse * .43)
	for i in 2:
		lanes[i].position.x = fposmod(clock * (2.1 if i else -2.63) + i * 12., 21.) - 12.
	var offset = (1. - smoothstep(0., .61, t)) if sealed else 0.
	var fit = lerpf(game.garage_fit, 1.16, 1. - lift)
	var pan = 1.34 * offset
	cam.fov = 32.
	cam.position = Vector3(
		pan + .12 * sin(clock * .46), 1.85 + closeup * .62, 6.42 * fit - closeup * 1.38
	)
	cam.look_at(Vector3(pan, 1.38 * fit + .03 * closeup, 0))


# Unfold from a low crouch. The platform and both feet stay fixed while
# the hips, shoulders and sensor head settle at different times.
func entrance(kit, time, t):
	var pose = Rig.solve(kit, {}, time)
	var crouch = 1. - smoothstep(1.71, 2.52, t)
	var guard = 1. - smoothstep(2.42, 3.28, t)
	var lower = .4 * crouch + .049 * (smoothstep(2.44, 2.63, t) - smoothstep(2.63, 3.01, t))
	pose.hip.origin.y -= lower
	pose.chest.basis = Basis(Vector3.RIGHT, crouch * .49) * pose.chest.basis
	pose.head.basis = (
		Basis(Vector3.RIGHT, .29 * (1. - smoothstep(1.92, 2.42, t)) - .21 * crouch)
		* pose.head.basis
	)
	for i in 2:
		var s = 2 * i - 1
		var k = i * 8
		var shoulder = (
			pose.hip * pose.chest * Vector3(Spec.span[kit[1]] * s, Spec.socket_y[kit[1]], 0)
		)
		var upper = pose[k + 1] - pose[k]
		var fore = pose[k + 2] - pose[k + 1]
		var spread = Basis(Vector3.RIGHT, -guard * (.91 if i else .56))
		var raise = Basis(Vector3.RIGHT, -guard * (1.15 if i else .94))
		pose[k] = shoulder
		pose[k + 1] = shoulder + spread * upper
		pose[k + 2] = pose[k + 1] + raise * fore
		pose[k + 3] = (raise * Basis.from_euler(pose[k + 3])).get_euler()
		pose[k + 4].y -= lower
		pose[k + 5] = Rig.joint(
			pose[k + 4], pose[k + 6], Vector3(.273 * s, 0, 1), .595 * Spec.leg_scale[kit[5]]
		)
	return pose
