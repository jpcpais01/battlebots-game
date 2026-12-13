extends Node3D
# Static assemblies are built once. Foliage flexes in the vertex shader.
const Forge = preload("res://forge.gd")
const X = Vector3.RIGHT
const Y = Vector3.UP
const Z = Vector3.BACK
const WOOD = "804227"
const TEAK = "ce8249"
const CANVAS = "fff4da"
const TURQUOISE = "079baf"
const TABLE = Vector3(.977, 0, .055)
const PHONE = TABLE + Vector3(0, .789, 0)
const SUN = preload("res://sunlit.gdshader")
const GRAIN = preload("res://tide.png")
var matte = ShaderMaterial.new()
var leaf = ShaderMaterial.new()
var mirror = ShaderMaterial.new()
var seat = Node3D.new()
var rng = RandomNumberGenerator.new()
var coast
var furnishings
var boat
var gulls


func build():
	rng.seed = 11119
	for mat in [matte, leaf, mirror]:
		mat.shader = SUN
		mat.set_shader_parameter("grain", GRAIN)
	leaf.set_shader_parameter("leaves", true)
	mirror.set_shader_parameter("glass", true)
	var sky = MeshInstance3D.new()
	sky.mesh = BoxMesh.new()
	sky.mesh.size = Vector3.ONE * 240.
	sky.material_override = ShaderMaterial.new()
	sky.material_override.shader = preload("res://coast.gdshader")
	sky.material_override.set_shader_parameter("tide", GRAIN)
	coast = sky.material_override
	coast.set_shader_parameter("ripples", preload("res://ripples.png"))
	coast.set_shader_parameter("sky_map", preload("res://cumulus.png"))
	coast.set_shader_parameter("fronds", preload("res://fronds.png"))
	sky.material_override.render_priority = -100
	sky.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(sky)
	add_child(seat)
	seat.rotation.y = -.95
	furniture()
	shore()
	return self


func furniture():
	var f = Forge.new()
	# Cross-braced teak frame, canvas piping and a padded headrest.
	for side in [-1, 1]:
		var x = X * .51 * side
		for z in [-.29, .92]:
			f.box(x + Vector3(0, .188, z), Vector3(.076, .398, .084), WOOD, .009, X * .18)
			f.box(x + Vector3(0, .026, z + .03), Vector3(.081, .055, .092), TEAK, .006)
		f.box(x + Vector3(0, .29, .45), Vector3(.085, .102, 2.1), TEAK, .014)
		f.rod(x + Vector3(0, .33, -.28), x + Vector3(0, 1.51, -1.11), .043, WOOD)
		f.rod(x + Vector3(0, .3, -.56), x + Vector3(0, 1.01, -.74), .03, TEAK)
		for z in [-.28, .6]:
			f.rod(x + Vector3(0, .29, z), x + Vector3(0, .606, z), .023, WOOD)
		f.box(x + Vector3(0, .606, .13), Vector3(.124, .052, 1.13), TEAK, .014)
		for z in [-.28, .92]:
			f.rod(x + Vector3(0, .29, z), x * 1.1 + Vector3(0, .29, z), .022, "ffcf78")
	for z in [-.49, .24, 1.41]:
		f.box(Vector3(0, .298, z), Vector3(1., .05, .11), WOOD, .008)
	for i in 13:
		var col = CANVAS if i % 2 else TURQUOISE
		var x = X * (i - 6) * .075
		f.box(x + Vector3(0, .384, .616), Vector3(.075, .106, 1.788), col, .008)
		f.box(x + Vector3(0, .941, -.669), Vector3(.075, 1.412, .104), col, .008, X * -.606)
	f.box(Vector3(0, 1.294, -.824), Vector3(.768, .3, .198), CANVAS, .071, X * -.606)
	for i in [-1, 1]:
		f.box(Vector3(i * .308, 1.31, -.81), Vector3(.044, .302, .2), TURQUOISE, .017, X * -.606)
	# Slatted pedestal table and offset hardbacks.
	f.rod(TABLE + Y * .555, TABLE + Y * .619, .368, WOOD, 40)
	f.rod(TABLE + Y * .617, TABLE + Y * .643, .376, TEAK, 64)
	# Brass inset and a shadow gap under the top.
	f.rod(TABLE + Y * .581, TABLE + Y * .59, .369, "edbc70", 64)
	for side in [-1, 1]:
		var edge = X * .51 * side
		for z in [-.28, .6]:
			f.rod(edge + Vector3(0,.558,z), edge + Vector3(0,.581,z), .029, "e3af64")
		for i in 2:
			f.rod(edge + Vector3(.055*side,.384+i*.019,-.268),
					edge + Vector3(.055*side,.384+i*.019,1.485), .006, CANVAS, 6)
	for i in 3:
		var d = Z.rotated(Y, i * TAU / 3.)
		f.rod(TABLE + d * .27, TABLE + d * .161 + Y * .574, .032, WOOD)
		f.rod(TABLE + Y * .245, TABLE + d * .21 + Y * .219, .017, TEAK)
	for i in 2:
		f.trans = Transform3D(Basis(Y, -.24 if i == 0 else .13), TABLE + Y * (.673 + i * .06))
		var cover = "135074" if !i else "ed5636"
		f.box(Vector3.ZERO, Vector3(.306, .047, .406), "f9daac", .004)
		for s in [-1, 1]:
			f.box(Y * .026 * s, Vector3(.325, .008, .416), cover, .003)
		f.box(-X * .155, Vector3(.022, .058, .413), cover, .007)
		# Foil frame and spine, visible in the close-up of the ringing phone.
		for side in [-1, 1]:
			f.box(Vector3(side * .141,.0304,0), Vector3(.002,.0007,.374), "ffc65a")
			f.box(Vector3(0,.0304,side * .186), Vector3(.282,.0007,.002), "ffc65a")
		for stripe in 3:
			f.box(Vector3(.118,.0304,.099 + .019*stripe), Vector3(.021,.0007,.01), "ffd58a", 0., Y * -.26)
		for z in [-.161, .161]:
			f.box(Vector3(-.155, 0, z), Vector3(.024, .06, .008), "ffc65a")
	var material = matte.duplicate()
	material.set_shader_parameter("furniture", true)
	furnishings = material
	f.finish(seat, material)


func palm(f, base, height, lean, count):
	var top = base
	for i in 21:
		var t = (i + 1) / 21.
		var end = base + Vector3(lean * t * (2. - t), height * t, .14 * sin(t * PI))
		var radius = height * (.022 + .025 * (1. - t) ** 4)
		f.rod(top, end, radius, ["885b43", "92694f", "7f5741"][i % 3], 12, false, radius * 1.075)
		top = end
	for i in count:
		var angle = 2.4 * i
		var dir = Z.rotated(Y, angle)
		var side = dir.cross(Y)
		var length1 = height * rng.randf_range(.41, .69)
		var rise = .13 + .068 * i
		var color = ["27623b", "4d932e", "34884b", "609b27", "93b43b"][i % 5]
		var last = top
		for j in 29:
			var u = (j + 1) / 29.
			var tip = top + length1 * (dir * u + Y * ((rise + .36) * u - .91 * u * u))
			f.paint("849239")
			var vein = side * length1 * (.007 - u * .005)
			f.quad(last-vein, tip-vein, tip+vein, last+vein)
			var width = (.032 + .122 * sin(PI * u)) * length1
			for s in [-1, 1]:
				var offset = (
					width
					* (side * s + dir * rng.randf_range(.25, .78) - Y * rng.randf_range(.43, 1.05))
				)
				f.paint(color)
				var fold = offset * .61 + Y * (.032 * length1)
				var end = last.lerp(tip, .66) + offset
				f.quad(last, tip, tip + fold, last + fold)
				f.paint(Color(color).darkened(.14))
				f.tri(last + fold, tip + fold, end)
			last = tip
	for i in 4:
		var stem = top + Z.rotated(Y, i * 1.57) * .114
		f.rod(stem - Y * .104, stem + Y * .068, .089, "996122", 8, false, .067)


func ridge(f, center, size):
	# A folded crest and a lower, uneven skirt meet a narrow sandbar.
	# Front and back slopes share a continuous ridge even from the call shot.
	var last = []
	var outer_shore = Vector3.ZERO
	var n = 92
	for i in n+1:
		var u = (i - n * .5) * 2. / n
		var mass = pow(maxf(0., 1. - u*u), .64)
		var height = mass * (.68 + .16*sin(8.*u) + .13*cos(16.*u) + .053*sin(36.*u)
				+ .04*sin(71.*u) + rng.randf_range(-.035,.035)) * size.y
		var row = []
		var fold = .53*sin(7.*u) + .31*cos(19.*u) + rng.randf_range(-.082,.082)
		for j in 13:
			var v = (j - 6) / 6.
			var cliff = pow(1. - absf(v), 1.24)
			var h = .146 + height * cliff + rng.randf_range(-.052,.052)
			var point = center + Vector3(u * size.x, h, v * size.z * (.47 + .53*mass) + fold)
			row.append(point)
			if i and j:
				f.paint("41602f")
				f.quad(last[j-1], last[j], point, row[j-1])
		var surf = row[12] * Vector3(1,0,1) + Z*(.48 + .22*sin(13.*u))
		if i:
			f.paint("f9dea1")
			f.quad(last[12], row[12], surf, outer_shore)
		if size.z > 2. and i > 0 and i < n:
			# Irregular tree line along the ridge and lowland coastal forest.
			for j in [6, 11, 12]:
				var width = .084 + .026*sin(13.*i+j)
				var peak = row[j] + Y * (width * (1.72 + .62*sin(5.*i)))
				var crown = peak - Y*width*.51
				f.paint("16492a")
				var root = row[j] - Y*.042
				f.quad(root-X*width, root+X*width, crown+X*width, crown-X*width)
				f.tri(crown-X*width,crown+X*width,peak)
		outer_shore = surf
		last = row


func sloop():
	var f = Forge.new()
	f.shell([[-.05,.42,.056,0],[.08,.607,.152,0],[.143,.67,.16,0]], "f5efe3", 24)
	f.shell([[.023,.545,.132,0],[.06,.604,.149,0]], "183854", 24)
	f.box(Vector3(-.12,.167,0), Vector3(.41,.084,.219), "e6dcc8", .022)
	f.box(Vector3(-.11,.173,0), Vector3(.34,.041,.225), "163049", .009)
	f.rod(Y*.1,Y*1.72,.013,"574433",6)
	f.rod(Y*.326,Y*.326-X*.626,.014,WOOD,6)
	for side in [-1,1]:
		var high = 1.67 if side < 0 else 1.49
		f.rod(X*.645*side+Y*.14,Y*high,.004,"cfc6ae",4)
		# Narrow battens follow the belly of each sail.
		for j in 11:
			var u = j/11.
			var v = (j+1)/11.
			var a = Y * lerpf(.385,high,u) + X*.03*side
			var b = Y * lerpf(.385,high,v) + X*.03*side
			var width = X*(.56*side) + Y*(-.106 if side > 0 else .014)
			var bulge = width*.48 + Z*.105
			f.paint("fb652d" if side < 0 and j in [1,2,7] else "fff9ec")
			f.quad(a,b,b+bulge*(1.-v),a+bulge*(1.-u))
			f.paint("cb4023" if side < 0 and j in [1,2,7] else "cfdbde")
			f.quad(a+bulge*(1.-u),b+bulge*(1.-v),b+width*(1.-v),a+width*(1.-u))
	f.paint("ff7137")
	f.tri(Y*1.73,Y*1.635,Y*1.69-X*.24)
	boat = f.finish(self, matte)


func shore():
	var f = Forge.new()
	# Uneven ridgelines beyond the reef.
	ridge(f, Vector3(-17, 0, -23), Vector3(6., 4.6, 2.4))
	ridge(f, Vector3(10, 0, -22), Vector3(6.7, 3.8, 2.3))
	ridge(f, Vector3(25, 0, -17), Vector3(7.5, 4.4, 3.1))
	ridge(f, Vector3(-14, 0, -39), Vector3(9., 2.25, 1.8))
	ridge(f, Vector3(19, 0, -36), Vector3(15., 4.6, 2.4))
	var rock = matte.duplicate()
	rock.set_shader_parameter("islets", true)
	f.finish(self, rock)
	f = Forge.new()
	for i in 104:
		var spot = Vector3(rng.randf_range(-3.7, 3.7), .002, rng.randf_range(-2.2, 2.4))
		if spot.length() < 1.45:
			continue
		var size = rng.randf_range(.006, .043)
		f.rod(
			spot,
			spot + Y * size * .4,
			size,
			["c88d68", "ffefbd", "efaa86"][i % 3],
			6,
			false,
			size * .57
		)
	f.finish(self, matte)
	f = Forge.new()
	palm(f, Vector3(2.29, -.1, -.44), 2.5, -.45, 13)
	palm(f, Vector3(-3.33, -.1, -1.76), 2.66, .47, 12)
	palm(f, Vector3(4.05, -.08, -.96), 2.75, .78, 11)
	for j in 18:
		var p = Vector3(
			(1. if j % 2 else -1.) * rng.randf_range(1.78, 2.85), 0, rng.randf_range(-.8, 1.45)
		)
		for k in 9:
			var d = Z.rotated(Y, k * 2.4)
			var v = d * rng.randf_range(.19, .62) + Y * rng.randf_range(.21, .76)
			var side = d.cross(Y) * rng.randf_range(.046,.089)
			var tone = Color(["146346", "51822a", "a2ba34", "0e583a"][k % 4])
			var bend = rng.randf_range(.064, .14)
			var last = p
			var half_width = Vector3.ZERO
			for i in range(1,7):
				var u = i/6.
				var spine = p + v*u + Y*bend*sin(u*PI)
				var spread = side * sin(u*PI)
				for s in [-1,1]:
					f.paint(tone.lightened(.065*u) if s == 1 else tone.darkened(.19))
					var rim = spine + spread*s - Y*spread.length()*.38
					f.quad(last,spine,rim,last+half_width*s-Y*half_width.length()*.38)
				last = spine
				half_width = spread
		for k in 4:
			var flower = p + Y * rng.randf_range(.32, .54) + X * rng.randf_range(-.24, .24)
			f.rod(p, flower, .006, "597326", 4)
			for i in 5:
				f.rod(
					flower,
					flower + X.rotated(Z, i * TAU / 5.) * .053 + Z * .022,
					.022,
					["f84124", "ff6933", "fff0bc", "e33a21"][j % 4],
					5,
					false,
					.032
				)
			f.rod(flower, flower + Z * .054, .014, "ffcf3c", 6)
	f.finish(self, leaf)
	sloop()
	f = Forge.new()
	for i in 6:
		var p = Vector3(
			rng.randf_range(-2., 2.), rng.randf_range(-.6, .6), rng.randf_range(-1., 1.)
		)
		f.paint("385877")
		for side in [-1, 1]:
			f.tri(p, p + X * .119 * side + Y * .075, p + X * .32 * side + Y * .093)
	gulls = f.finish(self, matte)


func drift(t):
	boat.position = Vector3(-5. + 2. * sin(t * .084), .024 * sin(t * 2.), -11.)
	coast.set_shader_parameter("vessel", Vector2(boat.position.x, boat.position.z))
	boat.rotation.z = .048 * sin(t * 1.85)
	gulls.position = Vector3(sin(t * .12) * 7., 2.46 + .34 * sin(t * .71), -13.)
	gulls.rotation.z = .14 * sin(t * .8)
