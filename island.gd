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
	for mat in [matte, leaf]:
		mat.shader = SUN
		mat.set_shader_parameter("grain", GRAIN)
	leaf.set_shader_parameter("leaves", true)
	matte.set_shader_parameter("fibres", preload("res://fibres.png"))
	leaf.set_shader_parameter("fibres", preload("res://fibres.png"))
	mirror.shader = preload("res://sunglass.gdshader")
	mirror.set_shader_parameter("palms", preload("res://fronds.png"))
	mirror.set_shader_parameter("sky_map", preload("res://trade_winds.png"))
	var sky = MeshInstance3D.new()
	sky.mesh = BoxMesh.new()
	sky.mesh.size = Vector3.ONE * 240.
	sky.material_override = ShaderMaterial.new()
	sky.material_override.shader = preload("res://coast.gdshader")
	sky.material_override.set_shader_parameter("tide", GRAIN)
	coast = sky.material_override
	coast.set_shader_parameter("reef_map", preload("res://reef.res"))
	coast.set_shader_parameter("ripples", preload("res://ripples.png"))
	coast.set_shader_parameter("sky_map", preload("res://trade_winds.png"))
	coast.set_shader_parameter("fronds", preload("res://fronds.png"))
	# Draw the sky and surf after opaque props so covered fragments can skip shading.
	sky.material_override.render_priority = 100
	sky.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(sky)
	add_child(seat)
	seat.rotation.y = -.95
	furniture()
	shore()
	return self


func tabletop(f):
	# Chord-cut boards. Leave a narrow gap above the recessed dark apron.
	f.rod(TABLE + Y*.548, TABLE + Y*.582, .34, WOOD, 64, false, .371)
	f.rod(TABLE + Y*.581, TABLE + Y*.59, .372, "d69e58", 64)
	f.rod(TABLE + Y*.59, TABLE + Y*.614, .372, "482514", 64)
	for row in range(-4, 5):
		var col = ["af6338","ad622c","bd733d","bd7441"][posmod(row,4)]
		var left = []
		var right = []
		for j in 13:
			var t = j/12.
			var z = .083*row+.0395*(t*2.-1.)
			var w = sqrt(.378*.378-z*z)
			var bevel = .002 if j == 0 or j == 12 else 0.
			var mid = TABLE+Z*z
			var a = [mid-X*w+Y*.612,mid-X*w+Y*.638,mid-X*(w-.004)+Y*(.643-bevel)]
			var b = [mid+X*w+Y*.612,mid+X*w+Y*.638,mid+X*(w-.004)+Y*(.643-bevel)]
			f.paint(col)
			if j:
				f.quad(left[2],right[2],b[2],a[2])
				for k in 2:
					f.quad(left[k],left[k+1],a[k+1],a[k])
					f.quad(right[k],right[k+1],b[k+1],b[k])
			if j == 0 or j == 12:
				f.quad(a[0],b[0],b[1],a[1])
				f.quad(a[1],b[1],b[2],a[2])
			left = a
			right = b
	for i in 3:
		var d = Z.rotated(Y, i * TAU / 3.)
		var foot = TABLE + d * .27
		var knee = TABLE + d * .167 + Y * .574
		f.rod(foot, knee, .023, WOOD, 12, false, .039)
		f.rod(foot, foot.lerp(knee,.14),.025,"c48a47",12,false,.026)
		f.rod(foot.lerp(knee,.87),knee,.04,"d09b5f",12)
		f.rod(TABLE + Y*.245, TABLE + d*.221 + Y*.219, .013, TEAK)
	f.rod(TABLE + Y*.214,TABLE+Y*.26,.044,"bf8747",16)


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
	tabletop(f)
	for side in [-1, 1]:
		var edge = X * .51 * side
		for z in [-.28, .6]:
			f.rod(edge + Vector3(0,.558,z), edge + Vector3(0,.581,z), .029, "e3af64")
		for i in 2:
			f.rod(edge + Vector3(.055*side,.384+i*.019,-.268),
					edge + Vector3(.055*side,.384+i*.019,1.485), .006, CANVAS, 6)
	for i in 2:
		f.trans = Transform3D(Basis(Y, -.24 if i == 0 else .13), TABLE + Y * (.673 + i * .06))
		var cover = "0e4259" if !i else "ac3021"
		f.box(Vector3.ZERO, Vector3(.306, .047, .406), "f9daac", .004)
		for s in [-1, 1]:
			f.box(Y * .026 * s, Vector3(.325, .008, .416), cover, .003)
		f.box(-X * .155, Vector3(.022, .058, .413), cover, .007)
		# Foil frame and spine, visible in the close-up of the ringing phone.
		for side in [-1, 1]:
			f.box(Vector3(side * .141,.0304,0), Vector3(.002,.0007,.374), "ffc65a")
			f.box(Vector3(0,.0304,side * .186), Vector3(.282,.0007,.002), "ffc65a")
		# Bookmark ribbon, inset spine and gilt motifs.
		f.box(Vector3(.066,.005,.215),Vector3(.017,.002,.033),"b99651" if i else "9b2317")
		f.box(Vector3(-.129,.0302,0),Vector3(.004,.0009,.409),"501723" if i else "102740")
		for band in 7:
			f.box(Vector3(-.111,.0306,.14-.014*band),Vector3(.011+.0018*band,.0007,.0024),"ebab54")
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
		for j in 37:
			var u = (j + 1) / 37.
			var tip = top + length1 * (dir * u + Y * ((rise + .36) * u - .91 * u * u))
			f.paint("849239")
			var vein = side * length1 * (.007 - u * .005)
			f.quad(last-vein, tip-vein, tip+vein, last+vein)
			var width = (.015 + .14 * sin(PI * u)) * length1
			for s in [-1, 1]:
				var offset = (
					width
					* (side * s + dir * rng.randf_range(.25, .78) - Y * rng.randf_range(.43, 1.05))
				)
				f.paint(color)
				var fold = offset * .61 + Y * (.032 * length1)
				var end = last.lerp(tip, .66) + offset
				var stem = last.lerp(tip,.86)
				var narrow = last.lerp(tip,.18)
				f.quad(last, stem, stem + fold, narrow + fold)
				f.paint(Color(color).darkened(.14))
				f.tri(narrow + fold, stem + fold, end)
			last = tip
	for i in 4:
		var stem = top + Z.rotated(Y, i * 1.57) * .114
		f.trans = Transform3D(Basis.IDENTITY,stem)
		f.shell([[-.109,.026,.027,0],[-.058,.083,.086,0],[.02,.087,.089,0],[.076,.042,.044,0]], "80532a", 9)
		f.trans = Transform3D.IDENTITY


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
	var land = MeshInstance3D.new()
	land.mesh = preload("res://headlands.res")
	var cliff = ShaderMaterial.new()
	cliff.shader = preload("res://headlands.gdshader")
	cliff.set_shader_parameter("slopes", preload("res://ridges.png"))
	land.material_override = cliff
	land.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(land)
	# Keep foliage independent from changes in the terrain generator.
	rng.seed = 42064
	var f = Forge.new()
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
	palm(f, Vector3(-3.33, -.1, -1.76), 2.7, .33, 12)
	palm(f, Vector3(4.05, -.08, -.96), 2.75, .78, 11)
	for j in 16:
		var p = Vector3(
			(1. if j % 2 else -1.) * rng.randf_range(1.93, 2.87), 0, rng.randf_range(-.8, 1.45)
		)
		for k in 9:
			var d = Z.rotated(Y, k * 2.4)
			var v = d * rng.randf_range(.19, .62) + Y * rng.randf_range(.21, .76)
			var side = d.cross(Y) * rng.randf_range(.042,.077)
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
			# Hibiscus petals turn out from the throat and overlap at the rim.
			for i in 5:
				var axis = X.rotated(Z,i*TAU/5.+j)
				var side = axis.cross(Z)
				var center = flower+axis*.041+Z*.012
				var a = center-side*.026
				var b = center+side*.026
				f.paint(["d72e1c","ec4b24","ffdeb2","bd1022"][j%4])
				f.tri(flower,a,b)
				f.paint(["ff6132","ff8830","fff7ce","fb3254"][j%4])
				f.quad(a,b,center+axis*.023+side*.018+Z*.017,center+axis*.026-side*.012+Z*.009)
			f.rod(flower, flower + Z * .052, .006, "ffe857", 5)
	f.finish(self, leaf)
	sloop()
	f = Forge.new()
	for i in 6:
		var p = Vector3(
			rng.randf_range(-2., 2.), rng.randf_range(-.6, .6), rng.randf_range(-1., 1.)
		)
		# Encode wing span in alpha to keep each flock in a single draw.
		for side in [-1, 1]:
			for vertex in [Vector3.ZERO,Vector3(.134,.075,0),Vector3(.31,.089,.056),
					Vector3(.134,.075,0),Vector3(.31,.089,.056),Vector3(.162,.046,.084)]:
				f.st.set_color(Color(.18,.29,.35,.55+vertex.x))
				f.st.set_normal(Y)
				f.st.add_vertex(p+Vector3(vertex.x*side,vertex.y,vertex.z))
				f.vertices += 1
	var wings = matte.duplicate()
	wings.set_shader_parameter("flock", true)
	gulls = f.finish(self, wings)


func drift(t):
	boat.position = Vector3(-5. + 2. * sin(t * .084), .024 * sin(t * 2.), -11.)
	coast.set_shader_parameter("vessel", Vector2(boat.position.x, boat.position.z))
	boat.rotation.z = .048 * sin(t * 1.85)
	gulls.position = Vector3(sin(t * .12) * 7., 2.46 + .34 * sin(t * .71), -13.)
	gulls.rotation.z = .14 * sin(t * .8)
