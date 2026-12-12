extends Node3D
const Forge = preload("res://forge.gd")
var fence = []
var banners = []
var sponsor = []
var surface
var mat
var people
var terraces = []
var seed_rng = RandomNumberGenerator.new()
static var haze


static func mist(parent, pos, col, size_x, size_y, billboard = true, add = true):
	if haze == null:
		var g = Gradient.new()
		g.offsets = PackedFloat32Array([0., .09, .24, .55, 1.])
		g.colors = PackedColorArray(
			[Color.WHITE, Color(1, 1, 1, .75), Color(1, 1, 1, .43), Color(1, 1, 1, .114), Color(1, 1, 1, 0)]
		)
		haze = GradientTexture2D.new()
		haze.width = 128
		haze.height = 128
		haze.fill = GradientTexture2D.FILL_RADIAL
		haze.fill_from = Vector2(.5, .5)
		haze.fill_to = Vector2(1, .5)
		haze.gradient = g
	var m = Sprite3D.new()
	m.texture = haze
	m.position = pos
	m.scale = Vector3(size_x, size_y, 1) / 1.28
	m.modulate = Color(col)
	if billboard:
		m.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	else:
		m.rotation.x = -PI / 2
	if add:
		var s = StandardMaterial3D.new()
		s.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		s.billboard_mode = m.billboard
		s.billboard_keep_scale = true
		s.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		s.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		s.albedo_texture = haze
		s.vertex_color_use_as_albedo = true
		m.material_override = s
	parent.add_child(m)
	return m


func deck(arena):
	var f = Forge.new()
	var g = ShaderMaterial.new()
	g.shader = preload("res://deck.gdshader")
	g.set_shader_parameter("arena", arena)
	g.set_shader_parameter("finish_map", preload("res://finish.png"))
	if arena:
		surface = g
	f.box(Vector3(0, -.106, 0), Vector3(32, .2, 32), "080f18")
	f.finish(self, g)


func _init():
	mat = StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.vertex_color_use_as_albedo = true
	seed_rng.seed = 31


func hangar():
	deck(false)
	var f = Forge.new(-1, true)
	var p = Vector3(0, 1.61, -2.36)
	for s in [-1, 1]:
		for i in 4:
			var x = s * (2.5 + .34 * i)
			for k in 6:
				f.box(Vector3(x, .26 + .504 * k, -2.14), Vector3(.228, .422, .096), "141d2a", .024)
				f.box(
					Vector3(x, .28 + .504 * k, -2.083),
					Vector3(.148, .287, .024),
					"0b141f",
					0,
					Vector3.ZERO,
					1,
					true
				)
				f.box(
					Vector3(x, .137 + .504 * k, -2.064),
					Vector3(.132, .015, .023),
					"7fa4b8" if k % 3 else "ff551d",
					0,
					Vector3.ZERO,
					1,
					true
				)
		for y in [.062, .128]:
			f.rod(Vector3(s * 1.54, y, -2.12), Vector3(s * 4.97, y, -2.12), .027, "253346")
		for i in 4:
			f.rod(
				Vector3(s * (1.63 + i * .075), .14, -2.22),
				Vector3(s * (2.44 + i * .075), 1.01, -2.26),
				.035,
				"1c2b36"
			)
	var wall = MeshInstance3D.new()
	wall.mesh = QuadMesh.new()
	wall.mesh.size = Vector2(12, 7)
	wall.position = Vector3(0, 1.81, -2.61)
	wall.material_override = ShaderMaterial.new()
	wall.material_override.shader = preload("res://backdrop.gdshader")
	wall.material_override.set_shader_parameter("finish_map", preload("res://finish.png"))
	add_child(wall)
	# Recess the service carousel behind the illuminated ring. A dark
	# baffle on each rib separates the work lamps at grazing angles.
	for i in 24:
		var theta = TAU * i / 24.
		var turn = Vector3(0, 0, theta)
		var radial = Vector3(cos(theta), sin(theta), 0)
		var center = p + radial * 2.17
		f.box(center - Vector3.BACK * .117, Vector3(.66, .114, .148), "1c2f40", .024, turn)
		f.box(center - Vector3.BACK * .039, Vector3(.535, .071, .019), "0a1620", 0., turn)
		f.box(center + radial * .227, Vector3(.119, .061, .041), "486579", 0., turn)
		f.box(center - radial * .234, Vector3(.083, .041, .023), "344859", 0., turn)
		if i % 3 == 0:
			f.box(center - radial * .235 + Vector3.BACK * .016,
				Vector3(.043, .014, .012), "81e6ff", 0., turn, 1., true)
	f.ring(p - Vector3.BACK * .08, 1.88, .036, "22384a", true, true)
	f.ring(p - Vector3.BACK * .04, 1.923, .009, "506f80", true, true)
	f.ring(p, 2.1, .29, "101c29", true, true)
	f.ring(p, 2.13, .025, "55849f", true, true)
	f.ring(p, 2.4, .016, "3e637d", true, true)
	for j in 36:
		f.ring(p + Vector3.BACK * .015, 2.15, .167, "243644", true, true, j * PI / 18, .164, 5)
		f.ring(p + Vector3.BACK * .022, 2.17, .11, "0c141d", true, true, j * PI / 18, .161, 5)
		if j % 9 != 4:
			f.ring(
				p + Vector3.BACK * .027,
				2.187,
				.067,
				"9bdfff" if j % 9 != 3 else "ff6122",
				true,
				true,
				j * PI / 18 + .009,
				.144,
				5
			)
	for j in 120:
		f.ring(p, 2.02, .051 if j % 5 == 0 else .024, "628ca5", true, true, j * TAU / 120, .009, 1)
	for s in [-1, 1]:
		for i in 7:
			var x = s * (2.73 + i * .86)
			f.box(Vector3(x, 2, -3), Vector3(.68, 6, .6), "141f2b", 0, Vector3.ZERO, 1, true)
			f.box(Vector3(x, 2, -2.65), Vector3(.57, 6, .03), "080f17", 0, Vector3.ZERO, 1, true)
			for j in 14:
				f.box(
					Vector3(x, .3 + j * .24, -2.61),
					Vector3(.47, .1, .036),
					"111e2a",
					0,
					Vector3.ZERO,
					1,
					true
				)
			f.box(
				Vector3(x - .29, 2.57, -2.61), Vector3(.024, 3.54, .064), "659abe", 0, Vector3.ZERO, 1, true
			)
			f.box(Vector3(x - .23, .63, -2.61), Vector3(.034, .49, .064), "ff6226", 0, Vector3.ZERO, 1, true)
		for j in 3:
			f.box(
				Vector3(s * 4.9, .16 + j * .07, -2.45),
				Vector3(5.2, .04, .05),
				"4281a1",
				0,
				Vector3.ZERO,
				1,
				true
			)
		for i in 2:
			var loc = Vector3(s * (1.9 + i * .65), 3.12 + i * .48, -1.7)
			f.box(loc, Vector3(.52, .051, .035), "cbf3ff", 0, Vector3(0, 0, s * .65), 1, true)
			mist(self, loc, "7ed4ff86", 2.5, 1.25)
		mist(self, Vector3(s * 2.67, .37, -1.9), "ff501b65", 1.33, 1.33)
		mist(self, Vector3(s * 1.25, .04, -1.4), "92deff8a", 3.1, .57)
		mist(self, Vector3(s * 1.74, 2.53, -2.16), "5cc5ffd5", 1.63, 1.22)
	f.finish(self, mat)
	f = Forge.new(-1, true)
	for i in 36:
		f.ring(
			Vector3.ZERO, 1.37, .025, "b3e4ff" if i % 6 != 0 else "ff6422", true, false, i * TAU / 36, .148, 7
		)
		f.ring(Vector3.ZERO, 1.42, .15, "152433", true, false, i * TAU / 36, .161, 7)
		for j in 4:
			f.ring(Vector3.UP * .004, 1.44, .082, "486072", true, false, i * TAU / 36 + .03 * j, .014, 1)
	f.ring(Vector3.ZERO, 1.65, .018, "4d647a")
	f.ring(Vector3.ZERO, 1.245, .009, "89a7b5")
	f.ring(Vector3.ZERO, 1.11, .007, "3e5a71")
	f.finish(self, mat)
	return self


# The same elbow weight on both strips keeps cheering arms connected.
func sleeve(mesh, a: Vector3, b: Vector3, width, tint, phase, start, end):
	var side = (b - a).cross(Vector3.BACK).normalized() * width
	var points = [a - side, a + side, b + side, b - side]
	mesh.paint(tint, true)
	mesh.st.set_normal(mesh.trans.basis * Vector3.FORWARD)
	for index in [0, 1, 2, 0, 2, 3]:
		mesh.st.set_uv(Vector2(phase, start if index < 2 else end))
		mesh.st.add_vertex(mesh.trans * points[index])
	mesh.vertices += 6


func arena(detailed := true):
	deck(true)
	var links = ShaderMaterial.new()
	links.shader = preload("res://cage.gdshader")
	var haze_mat = ShaderMaterial.new()
	haze_mat.shader = preload("res://beam.gdshader")
	var f = Forge.new(-1, detailed)
	for i in 8:
		var a = TAU * i / 8.
		var dir = Vector3(sin(a), 0, cos(a))
		var b = Forge.new(-1, detailed)
		b.trans = Transform3D(Basis(Vector3.UP, a), dir * 4.85)
		b.box(Vector3(-2, 1, 0), Vector3(.244, 2.16, .238), "121a25", .041)
		for y in [.15, .51, 1.52, 1.86, 2.035]:
			b.box(Vector3(-2, y, 0), Vector3(.278, .067, .267), "242e3a", .02)
		# Tension plates and anchor bolts on the inside of the corner pad.
		b.fine = false
		if detailed:
			for h in [.3, 1.77]:
				b.box(Vector3(-2, h, -.13), Vector3(.21, .134, .042), "354258", .014)
				for side in [-1, 1]:
					var pin = Vector3(-2 + side * .067, h, -.151)
					b.rod(pin, pin - Vector3.BACK * .014, .022, "93a3b6", 6)
		for x in [-1.76, -1.47, -1.18, -.89, -.6, -.31, 0, .31, .6, .89, 1.18, 1.47, 1.76]:
			b.box(Vector3(x, 1.96, 0), Vector3(.042, .122, .128), "344053", .009)
			b.rod(Vector3(x, .09, 0), Vector3(x, .21, 0), .015, "27384a", 6)
		b.box(Vector3(0, 2.017, -.024), Vector3(3.91, .013, .046), "71b6d5", 0, Vector3.ZERO, 1, true)
		b.box(Vector3(0, .39, .066), Vector3(3.92, .025, .049), "37425a")
		for x in [-1.49, 1.49]:
			for q in 7:
				f.trans = b.trans
				f.box(
					Vector3(x + (q - 3) * .074, .005, -.79),
					Vector3(.034, .003, .149),
					"afbac5",
					0,
					Vector3(0, -.483, 0),
					1,
					true
				)
		b.box(
			Vector3(-2, 1.04, -.11),
			Vector3(.136, 1.76, .042),
			"e04820" if i % 2 else "2285a3",
			0,
			Vector3.ZERO,
			1,
			true
		)
		for j in 5:
			b.box(
				Vector3(-2, .7 + j * .17, -.135),
				Vector3(.099, .045, .02),
				"b7d7e8",
				0,
				Vector3(0, 0, .4),
				1,
				true
			)
		b.fine = detailed
		b.box(Vector3(0, 1.96, 0), Vector3(4., .106, .108), "141a25", .024)
		fence.append(b.finish(self, links))
		# Batch the fixtures with the removable fence section. On high
		# tracking shots these lamps can pass directly in front of the lens.
		var barrier = Forge.new(-1, detailed)
		barrier.trans = b.trans
		# The front row sits behind padded boards, even on high angles.
		barrier.box(Vector3(0, .185, .54), Vector3(4.48, .54, .08), "0c1625", 0, Vector3.ZERO, 1, true)
		barrier.box(Vector3(0, .45, .54), Vector3(4.48, .026, .09), "334c63", 0, Vector3.ZERO, 1, true)
		var beam = Forge.new()
		beam.trans = b.trans
		# One filtered chain-link panel shares the haze batch. UV.x
		# above 1 distinguishes wire coordinates from cone coordinates.
		beam.paint("6487a6", true)
		for point in [Vector2(0, 0), Vector2(4, 0), Vector2(4, 1.92),
				Vector2(0, 0), Vector2(4, 1.92), Vector2(0, 1.92)]:
			beam.st.set_uv(point + Vector2(2, 0))
			beam.st.set_normal(Vector3.UP)
			beam.st.add_vertex(beam.trans * Vector3(point.x - 2., point.y, 0))
		beam.vertices += 6
		for x in [-1.43, 1.43]:
			var loc = Vector3(x, 4.54, 2.11)
			var bottom = Vector3(x * .6, .07, -.76)
			beam.paint("87caff", true)
			for idx in [0, 1, 2, 2, 1, 3]:
				var vertex = [
					loc - Vector3.RIGHT * .136,
					loc + Vector3.RIGHT * .136,
					bottom - Vector3.RIGHT * 1.18,
					bottom + Vector3.RIGHT * 1.18
				][idx]
				beam.st.set_uv(Vector2(idx % 2, idx / 2))
				beam.st.set_normal(Vector3.UP)
				beam.st.add_vertex(beam.trans * vertex)
			barrier.box(loc, Vector3(.391, .214, .421), "223449", .053)
			barrier.box(
				loc + Vector3(0, -.11, -.108), Vector3(.314, .125, .274), "a1e5ff", 0, Vector3.ZERO, 1, true
			)
			mist(fence[-1], b.trans * loc, "60c3ffa1", 2.4, 1.49)
		for x in [-1.52, 1.52]:
			for cell in range(5):
				var lamp = Vector3(x + (cell - 2) * .103, 2.76, 1.86)
				barrier.box(lamp, Vector3(.069, .049, .169), "caf0ff", 0, Vector3.ZERO, 1, true)
				if detailed:
					barrier.box(lamp + Vector3(0, .026, .043), Vector3(.094, .087, .154), "273950")
		beam.finish(fence[-1], haze_mat)
		f.trans = b.trans
		barrier.box(Vector3(0, .081, 0), Vector3(4.01, .16, .13), "101622", 0, Vector3.ZERO, 1, true)
		barrier.box(
			Vector3(0, .16, 0),
			Vector3(4.01, .019, .081),
			"f34b21" if i % 2 else "35aaff",
			0,
			Vector3.ZERO,
			1,
			true
		)
		f.box(Vector3(0, .003, -.37), Vector3(3.71, .003, .045), "aac1cc", 0, Vector3.ZERO, 1, true)
		barrier.box(Vector3(0, 3.55, 5), Vector3(8.25, .13, .11), "174366", 0, Vector3.ZERO, 1, true)
		barrier.box(Vector3(0, 3.58, 4.92), Vector3(8.25, .045, .11), "5ac0ed", 0, Vector3.ZERO, 1, true)
		for j in 5:
			barrier.box(
				Vector3((j - 2) * .34, 4.21, 3.4),
				Vector3(.273, .142, .25),
				"dafaff",
				0,
				Vector3.ZERO,
				1,
				true
			)
		for y in [2.26, 3.83]:
			barrier.box(Vector3(0, y, 5.37), Vector3(8.67, .29, .15), "0a111d", 0, Vector3.ZERO, 1, true)
			for s in [-1, 1]:
				barrier.box(
					Vector3(0, y + s * .139, 5.29),
					Vector3(8.6, .02, .036),
					"2e7799",
					0,
					Vector3.ZERO,
					1,
					true
				)
			for q in 22:
				var x1 = (q - 10.5) * .381
				if abs(x1) > 1.67:
					barrier.box(
						Vector3(x1, y, 5.262),
						Vector3(.133, .168, .026),
						"d95431" if i % 2 else "52b7dc",
						0,
						Vector3(0, 0, -.413),
						1,
						true
					)
			var led = Label3D.new()
			led.pixel_size = .0047
			led.position = b.trans * Vector3(0, y, 5.26)
			led.rotation.y = a + PI
			led.font_size = 42
			led.outline_size = 0
			fence[-1].add_child(led)
			sponsor.append(led)
		barrier.fine = false
		for y in [4.53, 4.83]:
			barrier.rod(Vector3(-2.99, y, 2.11), Vector3(2.99, y, 2.11), .043, "30435a", 6, true)
		for q in 24:
			var x1 = (q - 12) * .243
			barrier.rod(Vector3(x1, 4.53, 2.11), Vector3(x1 + .18, 4.83, 2.11), .026, "385674", 5, true)
		barrier.finish(fence[-1], mat)
		var sign = Label3D.new()
		sign.position = dir * 4.86 + Vector3.UP * .085
		sign.rotation.y = a + PI
		sign.font_size = 42
		sign.pixel_size = .0028
		sign.outline_size = 0
		fence[-1].add_child(sign)
		sign.position -= dir * .082
		banners.append(sign)
		mist(fence[-1], dir * 7.61 + Vector3.UP * 3.15, "4ea9ff9b", 3.9, 2.4)
		for j in 2:
			f.box(
				Vector3((j - .5) * 1.78, .005, -.59),
				Vector3(1.63, .002, .112),
				"465970",
				0,
				Vector3.ZERO,
				1,
				true
			)
	f.trans = Transform3D.IDENTITY
	# Track markers are flush with the mat and share the floor batch.
	for index in 72:
		var a = index * TAU / 72.
		var tick = index % 3 == 0
		f.ring(Vector3.UP * .002, 1.508, .032 if tick else .016,
			"8a9eb0" if tick else "516375", true, false, a, .015, 1)
	for sector in 8:
		var a = TAU * sector / 8.
		f.ring(Vector3.UP * .001, 1.581, .012,
			"9eb7c9", true, false, a - .16, .32, 9)
	f.ring(Vector3.ZERO, 1.46, .033, "425165")
	f.ring(Vector3.ZERO, 1.55, .013, "495968")
	f.finish(self, mat)
	var badge = Forge.new()
	badge.trans = Transform3D(Basis(Vector3.RIGHT, -PI / 2), Vector3(0, .014, 0))
	badge.plate(
		[
			-.445,
			.523,
			.48,
			.523,
			.658,
			.337,
			.582,
			.104,
			.431,
			0,
			.002,
			0,
			.032,
			.17,
			.326,
			.17,
			.354,
			.267,
			-.512,
			.267
		],
		0,
		.003,
		"26384a",
		.001
	)
	badge.plate(
		[
			-.54,
			.069,
			-.287,
			.218,
			-.389,
			-.231,
			.235,
			-.231,
			.27,
			-.132,
			-.023,
			-.132,
			.014,
			.028,
			.469,
			.028,
			.534,
			-.122,
			.481,
			-.342,
			.337,
			-.479,
			-.67,
			-.479
		],
		0,
		.003,
		"26384a",
		.001
	)
	badge.finish(self, mat)
	var sections = []
	for i in 16:
		sections.append(Forge.new())
	for row in 10:
		for i in 109 + row * 4:
			var a = (i + seed_rng.randf() * .46) * TAU / (109 + row * 4)
			var p = Vector3(
				sin(a) * (6 + row * .65), .53 + row * .358 + seed_rng.randf() * .19, cos(a) * (6 + row * .65)
			)
			var crowd = sections[int(a * 16. / TAU)]
			var phase = seed_rng.randf() * TAU
			var shirt = ["203050", "853543", "316c99", "1c2a43", "525f85", "976444", "639295"].pick_random()
			var skin = ["c29277", "855149", "dfb59d", "90645a", "74473b"].pick_random()
			crowd.st.set_uv(Vector2(phase, 0.))
			var lean = seed_rng.randf_range(-.154, .154)
			crowd.trans = Transform3D(Basis.from_euler(Vector3(lean, a, lean)), p)
			# Spend the curved profiles on the first few rows. Keep the
			# distant silhouettes light and share the existing cheer phase.
			crowd.fine = detailed and row < 4
			crowd.profile(Vector3(0, -.39, 0), Vector3(0, .176, 0), .148, shirt, .21)
			if row < 3:
				crowd.profile(Vector3.UP * .176, Vector3.UP * .23, .21, shirt, .091)
			if crowd.fine:
				crowd.profile(Vector3.UP * .196, Vector3.UP * .285, .061, skin, .078)
				crowd.profile(Vector3.UP * .272, Vector3.UP * .344, .072, skin, .111)
				crowd.profile(Vector3.UP * .344, Vector3.UP * .448, .111, skin, .114)
			else:
				crowd.profile(Vector3.UP * .185, Vector3.UP * .445, .083, skin, .118)
			if detailed and row < 3:
				var hair = ["151b25", "38272a", "17181e", "66503e"][i % 4]
				var hat = i % 5 == 1
				crowd.profile(Vector3.UP * .411, Vector3.UP * .489, .122, shirt if hat else hair, .092)
				crowd.profile(Vector3.UP * .489, Vector3.UP * .512, .092, shirt if hat else hair, .034)
				if hat:
					crowd.ribbon(Vector3(0, .413, -.104), Vector3(0, .4, -.183), .113, shirt)
			elif row < 3:
				crowd.profile(Vector3.UP * .405, Vector3.UP * .49, .122, "151b25", .088)
			else:
				crowd.ribbon(Vector3(0, .405, -.093), Vector3(0, .49, -.093), .114, "151b25")
			if seed_rng.randf() < .33:
				crowd.ribbon(Vector3(0, .332, -.113), Vector3(0, .382, -.113), .072, "161829")
			for s in [-1, 1]:
				crowd.st.set_uv(Vector2(phase, 0.))
				var lift = seed_rng.randf()
				var elbow = Vector3(s * (.21 + .089 * lift), -.122 + .478 * lift, -.103)
				sleeve(crowd, Vector3(.15 * s, .125, 0), elbow, .069, shirt, phase, 0., .51)
				crowd.st.set_uv(Vector2(phase, 1.))
				var hand = elbow + Vector3(-.097 * s, .014 + .25 * lift, -.21 + .095 * lift)
				sleeve(crowd, elbow, hand, .042, skin, phase, .51, 1.)
				if detailed and row < 3:
					crowd.profile(hand - Vector3.UP * .048, hand + Vector3.UP * .046, .032, skin, .048)
					crowd.ribbon(hand + Vector3.UP * .035, hand + Vector3.UP * .076, .042, skin)
				else:
					crowd.ribbon(hand - Vector3.UP * .038, hand + Vector3.UP * .062, .048, skin)
				if s == 1 and seed_rng.randf() < .17:
					crowd.ribbon(hand + Vector3.UP * .021, hand + Vector3.UP * .117, .031, "cbf6ff")
	people = ShaderMaterial.new()
	people.shader = preload("res://crowd.gdshader")
	for section in sections:
		terraces.append(section.finish(self, people))
	return self


func set_event(label, color):
	surface.set_shader_parameter("accent", Color(color))
	people.set_shader_parameter("team", Color(color).lightened(.28))
	for panel in sponsor:
		panel.text = "•   " + label.to_upper() + "    /    LIVE   •"
		panel.modulate = Color(color).lightened(.51)
	for sign in banners:
		sign.text = label.to_upper() + "    /    BATTLEBOTS"
		sign.modulate = Color(color).lightened(.28)


func sight(cam, cheer, clock = 0.):
	for i in 8:
		var a = TAU * i / 8.
		fence[i].visible = cam.position.dot(Vector3(sin(a), 0, cos(a))) < 3.96
	# Cull entire seating blocks behind the camera and leave intact
	# silhouettes along the edges of the remaining blocks.
	for i in terraces.size():
		var a = (i + .5) * TAU / terraces.size()
		terraces[i].visible = cam.global_basis.z.dot(Vector3(sin(a), 0, cos(a))) < .43
	people.set_shader_parameter("cheer", cheer)
	people.set_shader_parameter("clock", clock)
