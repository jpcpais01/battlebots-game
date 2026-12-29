extends Node3D
const Forge = preload("res://forge.gd")
var location_id := 0
var fence = []
var banners = []
var sponsor = []
var surface
var mat
var people
var upper
var stands
const Spectators = preload("res://venues/spectators.gd")
var haze_mat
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
		g.set_shader_parameter("canvas_map", preload("res://canvas.png"))
		# Stop at the boards. The seating bowl has its own lens, so a
		# plane extending underneath it would hide the first three rows.
		var span := RADIUS + .54
		var center := Vector3.DOWN * .006
		f.paint("080f18")
		for i in 8:
			var edge := Vector3(span * .414214, 0., span)
			var turn := Basis(Vector3.UP, i * PI * .25)
			f.tri(center, center + turn * edge, center + turn * (edge * Vector3(-1, 1, 1)))
	else:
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
	# Recessed service panels on the inner door. Keep the central field
	# clear around a rotating bot, with edge lighting behind the shoulders.
	for side in [-1, 1]:
		f.trans = Transform3D(Basis.IDENTITY, Vector3(side * 1.48, 1.61, -2.556))
		f.box(Vector3.ZERO, Vector3(.38, 2.92, .071), "122033", .03)
		for edge in [-1, 1]:
			f.box(Vector3(.17 * edge, 0, .04), Vector3(.009, 2.73, .013), "66809a")
		for height in [-.74, 0., .74]:
			var center = Vector3(0, height, .041)
			f.box(center, Vector3(.307, .685, .039), "1f3548", .016)
			f.box(center + Vector3.BACK * .019, Vector3(.268, .64, .014), "0b1722")
			for k in 6:
				var slot = center + Vector3(.067 * side, -.234 + k * .089, .035)
				f.box(slot, Vector3(.076, .036, .01), "354a5c", 0., Vector3(0., 0., -.41 * side))
			var tube = center + Vector3(-.041 * side, 0, .038)
			f.box(tube, Vector3(.037, .51, .024), "71caec" if height >= 0 else "ff6e2d")
			f.box(tube + Vector3.BACK * .013, Vector3(.017, .495, .008), "dbffff" if height >= 0 else "ffc390")
		for k in 4:
			var start = Vector3(-.18 * side, -.81 + k * .061, .044)
			var end = start + Vector3(-.42 * side, -.61, 0)
			f.rod(start, end, .018, "2f4556" if k != 2 else "8c4a31", 6)
			f.rod(end, Vector3(end.x, -1.623, end.z), .019, "192c41", 6)
		f.box(Vector3(-.599 * side, -1.31, .044), Vector3(.133, .625, .12), "192832", .022)
		f.box(Vector3(-.599 * side, -1.022, .107), Vector3(.107, .026, .016), "f48b43")
	f.trans = Transform3D.IDENTITY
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
	var booth = ShaderMaterial.new()
	booth.shader = preload("res://cage.gdshader")
	f.finish(self, booth)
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


# Distant tiers use orthographic captures of the same spectators. Use only
# the central part of each cell to avoid excess alpha overdraw at grazing angles.
func supporter(mesh, variant, phase):
	var cell = Vector2(variant % 8, variant >> 3)
	mesh.st.set_normal(mesh.trans.basis * Vector3.FORWARD)
	for index in [0,1,2,2,1,3]:
		var u = .236 + (index%2)*.528
		var v = .027 + (index>>1)*.93
		mesh.st.set_uv((cell + Vector2(u,v))/8.)
		mesh.st.set_uv2(Vector2(phase,1.-v))
		mesh.st.add_vertex(mesh.trans * Vector3((u-.5)*1.9,1.405-v*1.9,-.08))
		mesh.vertices+=1


func halo(mesh, center, size, color, code):
	mesh.paint(color, true)
	mesh.st.set_normal(Vector3.UP)
	for index in [0, 1, 2, 2, 1, 3]:
		var uv = Vector2(index % 2, index >> 1)
		var offset = (uv - Vector2.ONE * .5) * size
		mesh.st.set_uv(uv + Vector2(code, 0))
		mesh.st.add_vertex(mesh.trans * (center + Vector3(offset.x, offset.y, 0)))
		mesh.vertices += 1


const RADIUS = preload("res://spec.gd").FENCE
const HALF = RADIUS * .414214
const BRANDS = ["FORGE      INDUSTRIAL", "KITE      AERO", "BASTION      SYSTEMS", "VECTOR      MOTION", "SABLE      MANTIS", "RELAY      CURRENT"]
var capacity := 0

# Banks have different rake and seat spacing. Break up the upper rows
# with radial stairwells. The rear two tiers use one quad per spectator.
func seating(detailed):
	var rows = []
	for tier in 3:
		for j in [5, 8, 10][tier]:
			if !detailed and j % 2 == 1:
				continue
			var radius = [7.4, 11.55, 17.68][tier] + j * .628
			var level = [.39, 3.04, 6.75][tier] + j * [.298, .274, .36][tier]
			var count = floori((.82843 * radius - .82) / [.419, .39, .382][tier])
			rows.append(Vector3(radius, level, count))
	return rows


func balconies(barrier, beam, angle, side, detailed, rows):
	var warm = side % 2 == 1
	var accent = "fc6737" if warm else "26bdff"
	for level in 2:
		var y = [3.19, 6.38][level]
		var z = [10.83, 16.97][level] - RADIUS
		var half_width = (RADIUS + z) * .414214
		var width = 2. * half_width
		var height = .45 if level == 0 else .657
		barrier.box(Vector3(0, y, z + .119), Vector3(width + .05, height, .234), "081323")
		barrier.box(Vector3(0, y - height * .53, z + .3), Vector3(width, .084, .73), "040914")
		# A curved LED ribbon around the bowl, with the moving strips
		# and the spots in the same transparent batch as the chain link.
		halo(beam, Vector3(0, y, z - .039), Vector2(width, height), accent, 13.)
		for edge in [-1, 1]:
			var rim = Vector3(0, y + height * .48 * edge, z - .054)
			barrier.box(rim, Vector3(width, .018, .046), accent if edge < 0 else "647d95")
		for end in [-1, 1]:
			var x = (half_width - .081) * end
			barrier.box(Vector3(x, y + .445, z + .083), Vector3(.125, 1.27, .166), "172637")
			barrier.box(Vector3(x, y + .47, z - .017), Vector3(.036, .569, .041), "62869c")
			var length = half_width - 2.17
			var center = end * (1.84 + length * .5)
			for q in 3:
				var loc = Vector3(end * (half_width - .57 - q * .162), y, z - .055)
				barrier.box(loc, Vector3(.094, height * .57, .024), accent, 0, Vector3(0, 0, end * .414))
			if detailed:
				barrier.box(Vector3(center, y + height * .5 + .29, z + .08),
					Vector3(length, .025, .04), "324660")
		var led = Label3D.new()
		led.font = preload("res://pitlane.ttf")
		led.pixel_size = .0059 if level == 0 else .0089
		led.position = barrier.trans * Vector3(0, y, z - .065)
		led.rotation.y = angle + PI
		led.font_size = 42
		led.outline_size = 0
		stands.sections[-1].add_child(led)
		sponsor.append(led)
	# Ascending aisle lamps run all the way to the overhead gantry.
	barrier.fine = false
	for seat in rows:
		var z = seat.x - RADIUS
		var width = seat.x * .82843
		barrier.box(Vector3(0, seat.y - .38, z), Vector3(width, .55, .636), "060b16")
		for end in [-1, 1]:
			var loc = Vector3((width * .5 - .244) * end, seat.y - .18, z - .33)
			barrier.box(loc, Vector3(.227, .027, .031), "dea66b")
			if detailed and seat.x > 11.:
				halo(beam, loc, Vector2(.48, .223), "ffbb72", 7.)
	# High, raked roof, scoreboard strip, and an array of stadium floods.
	var roof = Vector3(0., 10.84, 23.75 - RADIUS)
	barrier.box(roof, Vector3(19.8, .83, 1.23), "0b1725")
	for i in 7:
		var point = roof + Vector3((i - 3) * 2.75, -.15, -.64)
		barrier.box(point, Vector3(1.37, .075, .07), "d9ecff" if !warm else "ffdeba")
		halo(beam, point, Vector2(3.9, 1.61), "9ec9ff" if !warm else "ffbc83", 7.)
	if detailed:
		for end in [-1, 1]:
			var lamp = Vector3(end * 4.12, 6.94, 6.56)
			halo(beam, lamp, Vector2(2.97, 1.65), "c1e7ff", 7.)
			beam.paint("6fbaff" if !warm else "ff915a", true)
			for idx in [0, 1, 2, 2, 1, 3]:
				var u = idx % 2
				var v = idx >> 1
				var pos = lamp + Vector3((u - .5) * (.17 + 1.78 * v) - end * v * 3.2, -v * 5.67, -v * 3.89)
				beam.st.set_normal(beam.trans.basis.x * end)
				beam.st.set_uv(Vector2(15 + u, v))
				beam.st.add_vertex(beam.trans * pos)
				beam.vertices += 1


func arena(detailed := true):
	deck(true)
	stands = preload("res://venues/stands.gd").new(detailed)
	add_child(stands)
	var rows = seating(detailed)
	surface.set_shader_parameter("radius", RADIUS)
	var links = ShaderMaterial.new()
	links.shader = preload("res://cage.gdshader")
	links.set_shader_parameter("venue", true)
	haze_mat = ShaderMaterial.new()
	haze_mat.shader = preload("res://beam.gdshader")
	var f = Forge.new(-1, detailed)
	for i in 8:
		var a = TAU * i / 8.
		var dir = Vector3(sin(a), 0, cos(a))
		var b = Forge.new(-1, detailed)
		b.trans = Transform3D(Basis(Vector3.UP, a), dir * RADIUS)
		b.box(Vector3(-HALF, 1, 0), Vector3(.244, 2.16, .238), "121a25", .041)
		for y in [.15, .51, 1.52, 1.86, 2.035]:
			b.box(Vector3(-HALF, y, 0), Vector3(.278, .067, .267), "242e3a", .02)
		# Tension plates and anchor bolts on the inside of the corner pad.
		b.fine = false
		if detailed:
			for h in [.3, 1.77]:
				b.box(Vector3(-HALF, h, -.13), Vector3(.21, .134, .042), "354258", .014)
				for side in [-1, 1]:
					var pin = Vector3(-HALF + side * .067, h, -.151)
					b.rod(pin, pin - Vector3.BACK * .014, .022, "93a3b6", 6)
		for index in range(-8, 9):
			var x = (HALF - .25) * index / 8.
			b.box(Vector3(x, 1.96, 0), Vector3(.042, .122, .128), "344053")
			b.box(Vector3(x, .15, 0), Vector3(.028, .12, .029), "27384a")
		b.box(Vector3(0, 2.017, -.024), Vector3(HALF * 2. - .09, .013, .046), "71b6d5", 0, Vector3.ZERO, 1, true)
		b.box(Vector3(0, .39, .066), Vector3(HALF * 2. - .08, .025, .049), "37425a")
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
			Vector3(-HALF, 1.04, -.11),
			Vector3(.098, 1.76, .042),
			"ad3920" if i % 2 else "116888",
			0,
			Vector3.ZERO,
			1,
			true
		)
		for j in 5:
			b.box(
				Vector3(-HALF, .7 + j * .17, -.135),
				Vector3(.079, .032, .02),
				"b7d7e8",
				0,
				Vector3(0, 0, .4),
				1,
				true
			)
		if detailed:
			for side in [-1, 1]:
				var x = -HALF + .071 * side
				b.box(Vector3(x, 1., -.121), Vector3(.02, 1.87, .026), "475564")
				for y in [.622, 1.456]:
					b.box(Vector3(x, y, -.14), Vector3(.017, .059, .019), "adc9e2", 0., Vector3.ZERO, 1., true)
		b.fine = detailed
		b.box(Vector3(0, 1.96, 0), Vector3(HALF * 2., .106, .108), "141a25", .024)
		b.box(Vector3(0, .081, 0), Vector3(HALF * 2., .16, .13), "101622", 0, Vector3.ZERO, 1, true)
		b.box(Vector3(0, .16, 0), Vector3(HALF * 2., .019, .081),
			"f34b21" if i % 2 else "35aaff", 0, Vector3.ZERO, 1, true)
		fence.append(b.finish(self, links))
		var bank = stands.section()
		# Batch the fixtures with the removable fence section. On high
		# tracking shots these lamps can pass directly in front of the lens.
		var barrier = Forge.new(-1, detailed)
		barrier.trans = b.trans
		# The front row sits behind padded boards, even on high angles.
		barrier.box(Vector3(0, .185, .54), Vector3((RADIUS + .54) * .82843, .54, .08), "0c1625", 0, Vector3.ZERO, 1, true)
		barrier.box(Vector3(0, .45, .54), Vector3((RADIUS + .54) * .82843, .026, .09), "334c63", 0, Vector3.ZERO, 1, true)
		var beam = Forge.new()
		beam.trans = b.trans
		# One filtered chain-link panel shares the haze batch. UV.x
		# above 1 distinguishes wire coordinates from cone coordinates.
		beam.paint("6487a6", true)
		for point in [Vector2(0, 0), Vector2(4, 0), Vector2(4, 1.92),
				Vector2(0, 0), Vector2(4, 1.92), Vector2(0, 1.92)]:
			beam.st.set_uv(point + Vector2(2, 0))
			beam.st.set_normal(Vector3.UP)
			beam.st.add_vertex(beam.trans * Vector3((point.x - 2.) * HALF * .5, point.y, 0))
		beam.vertices += 6
		for x in [-1.97, 1.97]:
			var loc = Vector3(x, 4.54, 2.11)
			var bottom = Vector3(signf(x) * .858, .07, -.76)
			beam.paint("ffbb84" if i % 2 else "9cd3ff", true)
			for idx in [0, 1, 2, 2, 1, 3]:
				var vertex = [
					loc - Vector3.RIGHT * .136,
					loc + Vector3.RIGHT * .136,
					bottom - Vector3.RIGHT * 1.18,
					bottom + Vector3.RIGHT * 1.18
				][idx]
				beam.st.set_uv(Vector2(idx % 2, idx >> 1))
				beam.st.set_normal(beam.trans.basis.x)
				beam.st.add_vertex(beam.trans * vertex)
			barrier.box(loc, Vector3(.391, .214, .421), "223449", .018)
			barrier.box(loc + Vector3(0, .151, 0), Vector3(.143, .269, .213), "3e5061")
			barrier.box(
				loc + Vector3(0, -.11, -.108), Vector3(.245, .103, .274), "ffebcc" if i % 2 else "b6e2ff", 0, Vector3.ZERO, 1, true
			)
			halo(beam, loc + Vector3(0, -.12, -.265), Vector2(2.4, 1.49),
				"ffbb84" if i % 2 else "78bdff", 7.)
		# The lamp blooms and reflected strips share the filtered link batch.
		var tint = "ff5a26" if i % 2 else "1fa2ff"
		halo(beam, Vector3(0, .165, -.081), Vector2(HALF * 2., .29), tint, 9.)
		halo(beam, Vector3(0, 1.998, -.071), Vector2(HALF * 2., .235), "60b4f1", 9.)
		halo(beam, Vector3(-HALF, 1.04, -.163), Vector2(.51, 1.77), tint, 11.)
		beam.finish(fence[-1], haze_mat)
		beam = Forge.new()
		beam.trans = b.trans
		for x in [-2.06, 2.06]:
			# Paired lamp bars on steel outriggers fixed to the balcony.
			barrier.box(Vector3(x, 3.38, 1.96), Vector3(.59, .156, .207), "101727")
			barrier.box(Vector3(x, 3.46, 1.955), Vector3(.606, .021, .24), "405465")
			for end in [-.204, .204]:
				barrier.box(Vector3(x + end, 3.23, 2.387), Vector3(.045, .045, .934),
					"2c3f56", 0., Vector3(.35, 0., 0.))
			halo(beam, Vector3(x, 3.38, 1.71), Vector2(2.32, 1.44), "ffb47c" if i % 2 else "78bdff", 7.)
			for cell in range(5):
				var lamp = Vector3(x + (cell - 2) * .103, 3.38, 1.86)
				barrier.box(lamp, Vector3(.069, .049, .169), "ffdfb6" if i % 2 else "caf0ff", 0, Vector3.ZERO, 1, true)
				if detailed:
					barrier.box(lamp + Vector3(0, .026, .043), Vector3(.094, .087, .154), "273950")
		f.trans = b.trans
		f.box(Vector3(0, .003, -.37), Vector3(HALF * 2. - .31, .003, .045), "aac1cc", 0, Vector3.ZERO, 1, true)
		balconies(barrier, beam, a, i, detailed, rows)
		beam.finish(bank, haze_mat)
		barrier.fine = false
		for y in [4.53, 4.83]:
			barrier.rod(Vector3(-2.99, y, 2.11), Vector3(2.99, y, 2.11), .043, "30435a", 6, true)
		for q in 20:
			var x = (q - 9.5) * .298
			barrier.box(Vector3(x, 4.68, 2.11), Vector3(.033, .433, .037),
				"294057", 0., Vector3(0., 0., PI * .25 if q % 2 == 0 else -PI * .25))
		for x in [-2.49, 2.49]:
			barrier.box(Vector3(x, 5.94, 2.11), Vector3(.033, 2.29, .033), "233241")
		barrier.finish(bank, mat)
		var sign = Label3D.new()
		sign.font = preload("res://pitlane.ttf")
		sign.position = dir * (RADIUS + .01) + Vector3.UP * .079
		sign.rotation.y = a + PI
		sign.font_size = 42
		sign.pixel_size = .00235
		sign.outline_size = 0
		fence[-1].add_child(sign)
		sign.position -= dir * .082
		banners.append(sign)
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
	f.finish(self, mat)
	seat_crowd(rows, detailed)
	return self


func seat_crowd(rows, detailed):
	var sections = []
	var near = []
	for i in 16:
		sections.append(Forge.new())
		near.append([])
	for row in rows.size():
		var seat = rows[row]
		var count = int(seat.z)
		var pitch = (seat.x * .82843 - .98) / count
		for side in 8:
			if location_id == 2 and side % 2 == 0:
				continue
			capacity += count
			var angle = TAU * side / 8.
			var turn = Basis(Vector3.UP, angle)
			for i in count:
				var x = (i - .5*(count-1) + seed_rng.randf_range(-.089,.089)) * pitch
				# Keep the front rail and the remaining rows in separate
				# batches. Both share the same side and visibility test.
				var second = row > 0 if seat.x < 10.83 else x < 0.
				var block = posmod(side*2 - int(second),16)
				var yaw = angle + x / seat.x + seed_rng.randf_range(-.107,.107)
				var p = turn * Vector3(x, seat.y, seat.x + seed_rng.randf_range(-.039,.039))
				var size = seed_rng.randf_range(.873,1.05)
				var facing = Basis(Vector3.UP,yaw).scaled(Vector3(.956,size,size))
				var face = (i*17 + row*13 + side*29) % 64
				if seat.x < 10.83:
					# Lower banks sit on the steps. The first row has room for knees behind the rail.
					p.y += .041 if !location_id else .101
					# Stagger the cast between rows. No repeated faces among
					# adjacent seats, even on the more densely packed tiers.
					face = (i*13 + row*8 + side*17) % 36
					var params = Color((face+.5)/36.,seed_rng.randf(),seed_rng.randf(),seed_rng.randf())
					near[block].append([Transform3D(facing,p),params])
				else:
					var crowd = sections[block]
					facing = facing.scaled(Vector3(.92,.837,.92))
					crowd.trans = Transform3D(facing,p)
					supporter(crowd, face, seed_rng.randf()*TAU)
	people = ShaderMaterial.new()
	people.shader = preload("res://venues/ringside.gdshader")
	Spectators.dress(people)
	if !location_id:
		upper = ShaderMaterial.new()
		upper.shader = preload("res://crowd.gdshader")
		upper.set_shader_parameter("figures",preload("res://supporters.png"))
	for i in 16:
		if near[i].is_empty():
			terraces.append(null)
			continue
		var detail = Spectators.Detail.RAIL if i%2==0 else Spectators.Detail.BANK
		var node = Spectators.bank(near[i],people,detail if detailed else Spectators.Detail.ECO)
		if stands:
			stands.bowl.add_child(node)
		else:
			add_child(node)
		terraces.append(node)
		if sections[i].vertices:
			sections[i].finish(node, upper)


func set_event(label, color):
	surface.set_shader_parameter("accent", Color(color))
	people.set_shader_parameter("focus",Vector2.ZERO)
	people.set_shader_parameter("team", Color(color).lightened(.28))
	if upper:
		upper.set_shader_parameter("team",Color(color).lightened(.28))
	for i in sponsor.size():
		var panel = sponsor[i]
		var bank = i >> 1
		if i % 2 == 0:
			panel.text = label.to_upper() + "      LIVE" if bank % 2 == 0 else "BATTLEBOTS      PRO"
			panel.modulate = Color(color).lightened(.74)
		else:
			panel.text = BRANDS[bank % BRANDS.size()]
			panel.modulate = Color("fff3dc") if bank % 2 else Color("def4ff")
	for sign in banners:
		sign.text = label.to_upper() + "      BATTLEBOTS"
		sign.modulate = Color(color).lightened(.28)


func sight(cam, cheer, clock = 0., focus_distance := 6.6):
	if stands:
		stands.expose(cam, focus_distance)
	for i in 8:
		var a = TAU * i / 8.
		fence[i].visible = cam.position.dot(Vector3(sin(a), 0, cos(a))) < RADIUS - .98
		if stands:
			stands.sections[i].visible = fence[i].visible
	# Cull entire seating blocks behind the camera and leave intact
	# silhouettes along the edges of the remaining blocks.
	for i in terraces.size():
		var a = ((i+1)>>1) * TAU / 8.
		if terraces[i]:
			terraces[i].visible = cam.global_basis.z.dot(Vector3(sin(a), 0, cos(a))) < .43
	people.set_shader_parameter("cheer", cheer)
	if upper:
		upper.set_shader_parameter("cheer",cheer)
		upper.set_shader_parameter("clock",clock)
	haze_mat.set_shader_parameter("clock", clock)
	haze_mat.set_shader_parameter("surge", minf(1., cheer))
	people.set_shader_parameter("clock", clock)
	# Match the end of each beam to the light pool on the mat, including
	# freeze frames and replay. Evaluate the sweep only once per frame.
	var sway = .36 * sin(clock * .63)
	if !location_id:
		surface.set_shader_parameter("sway", sway)
		if is_visible_in_tree():
			RenderingServer.global_shader_parameter_set(&"ring_lights", Vector3(1., sway, clampf(cheer, 0., 1.)))
	haze_mat.set_shader_parameter("sway", sway)
