extends Node3D
const Forge = preload("res://forge.gd")
var fence = []
var banners = []
var surface
var mat
var people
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
	var f = Forge.new()
	var p = Vector3(0, 1.61, -2.36)
	f.box(Vector3(0, 2, -6), Vector3(35, 12, .1), "0c1520", 0, Vector3.ZERO, 1, true)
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
		mist(self, Vector3(s * 1.72, 1.4, -2.1), "338aff65", 4., 5.)
		mist(self, Vector3(s * 2.67, .37, -1.9), "ff501b65", 1.33, 1.33)
		mist(self, Vector3(s * 1.25, .04, -1.4), "92deff8a", 3.1, .57)
		mist(self, Vector3(s * 1.74, 2.53, -2.16), "5cc5ffd5", 1.63, 1.22)
	mist(self, Vector3(0, 1.9, -2.25), "508bb3dd", 7, 6)
	f.finish(self, mat)
	f = Forge.new()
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
	mist(self, Vector3(0, .01, 0), "010306fa", 2.87, 1.83, false, false)
	return self


func arena():
	deck(true)
	var f = Forge.new()
	for i in 8:
		var a = TAU * i / 8.
		var dir = Vector3(sin(a), 0, cos(a))
		var b = Forge.new()
		b.trans = Transform3D(Basis(Vector3.UP, a), dir * 4.85)
		b.box(Vector3(-2, 1, 0), Vector3(.21, 2.1, .21), "121a25", .041)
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
		b.box(Vector3(0, 1.96, 0), Vector3(4., .106, .108), "141a25", .024)
		for j in 41:
			var x = -2 + j * .1
			for s in [-1, 1]:
				var dx = minf(2. - s * x, 1.92)
				b.ribbon(Vector3(x, 0, 0), Vector3(x + dx * s, dx, 0), .005, "263442")
		for j in range(1, 20):
			for s in [-1, 1]:
				b.ribbon(Vector3(2 * s, j * .1, 0), Vector3((2 - 1.92 + j * .1) * s, 1.92, 0), .005, "243240")
		fence.append(b.finish(self))
		var barrier = Forge.new()
		barrier.trans = b.trans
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
		mist(self, dir * 8.15 + Vector3.UP * 4.21, "65bcffcc", 6.2, 3.)
		mist(self, dir * 8.12 + Vector3.UP * 3.2, "288cff58", 3.2, 7.)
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
	f.ring(Vector3.ZERO, 1.46, .033, "425165")
	f.ring(Vector3.ZERO, 1.55, .013, "495968")
	for i in 3:
		f.box(
			Vector3((i - 1) * .41, .006, 0),
			Vector3(.26, .003, 1.45),
			"415166",
			0,
			Vector3(0, -.39, 0),
			1,
			true
		)
	f.finish(self, mat)
	var crowd = Forge.new()
	for row in 7:
		for i in 110:
			var a = (i + seed_rng.randf() * .46) * TAU / 110.
			var p = Vector3(
				sin(a) * (6 + row * .65), .74 + row * .41 + seed_rng.randf() * .19, cos(a) * (6 + row * .65)
			)
			crowd.trans = Transform3D(Basis(Vector3.UP, a), p)
			crowd.profile(
				Vector3(0, -.36, 0),
				Vector3(0, .206, 0),
				.148,
				["162b46", "342333", "285272", "111d33", "354362"].pick_random(),
				.21
			)
			crowd.profile(
				Vector3.UP * .21,
				Vector3.UP * .451,
				.108,
				["666173", "584551", "8b7674", "595a65"].pick_random(),
				.116
			)
			crowd.profile(Vector3.UP * .405, Vector3.UP * .49, .122, "151b25", .088)
			for s in [-1, 1]:
				var elbow = Vector3(s * .31, seed_rng.randf_range(-.06, .39), -.103)
				crowd.ribbon(Vector3(.15 * s, .125, 0), elbow, .072, "344358")
				crowd.ribbon(elbow, elbow + Vector3(-.052 * s, .255, -.156), .051, "725558")
			if seed_rng.randf() < .1:
				crowd.box(
					Vector3(.19, .62, -.13), Vector3(.05, .074, .025), "cbf6ff", 0, Vector3.ZERO, 1, true
				)
	people = ShaderMaterial.new()
	people.shader = preload("res://crowd.gdshader")
	crowd.finish(self, people)
	return self


func set_event(label, color):
	surface.set_shader_parameter("accent", Color(color))
	for sign in banners:
		sign.text = label.to_upper() + "    /    BATTLEBOTS"
		sign.modulate = Color(color).lightened(.28)


func sight(cam, cheer):
	for i in 8:
		var a = TAU * i / 8.
		fence[i].visible = cam.position.dot(Vector3(sin(a), 0, cos(a))) < 3.96
	people.set_shader_parameter("cheer", cheer)
