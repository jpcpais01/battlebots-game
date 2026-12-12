extends Node3D
# Static assemblies are built once. Foliage flexes in the vertex shader.
const Forge = preload("res://forge.gd")
const X = Vector3.RIGHT
const Y = Vector3.UP
const Z = Vector3.BACK
const WOOD = "ae5833"
const TEAK = "dd9050"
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
	f.rod(TABLE + Y * .617, TABLE + Y * .643, .376, TEAK, 40)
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
		f.rod(top, end, radius, ["8d5637", "a76d49", "815234"][i % 3], 8, false, radius * 1.12)
		top = end
	for i in count:
		var angle = 2.4 * i
		var dir = Z.rotated(Y, angle)
		var side = dir.cross(Y)
		var length1 = height * rng.randf_range(.41, .69)
		var rise = .13 + .068 * i
		var color = ["27623b", "4d932e", "34884b", "609b27", "93b43b"][i % 5]
		var last = top
		for j in 17:
			var u = (j + 1) / 17.
			var tip = top + length1 * (dir * u + Y * ((rise + .36) * u - .91 * u * u))
			f.rod(last, tip, .008 * length1, "90a037", 4)
			var width = (.032 + .122 * sin(PI * u)) * length1
			for s in [-1, 1]:
				var offset = (
					width
					* (side * s + dir * rng.randf_range(.25, .78) - Y * rng.randf_range(.43, 1.05))
				)
				f.paint(color)
				f.quad(last, tip, tip + offset * .92, last + offset)
				f.paint("305e23")
				f.tri(last, last + offset, last + offset + Y * .013)
			last = tip
	for i in 4:
		var stem = top + Z.rotated(Y, i * 1.57) * .114
		f.rod(stem - Y * .104, stem + Y * .068, .089, "996122", 8, false, .067)


func ridge(f, center, size):
	# A broken limestone ridge with light shallows and a dark tree line.
	var last = []
	for i in 41:
		var u = (i - 20) * .05
		var mass = pow(1. - u * u, .62)
		var height = (
			mass
			* (.64 + .17 * sin(8. * u) + .14 * cos(16. * u) + rng.randf_range(-.08, .08))
			* size.y
		)
		var row = []
		for j in 9:
			var v = (j - 4) * .25
			var h = height * (1. - v * v) + rng.randf_range(.04, .31)
			var p = center + Vector3(u * size.x, h, v * size.z + sin(7. * u) * .45)
			row.append(p)
			if i and j:
				f.paint(["136154", "20755a", "36693c", "115243", "488040"][rng.randi_range(0, 4)])
				f.tri(last[j - 1], last[j], p)
				f.tri(last[j - 1], p, row[j - 1])
		if i:
			for j in [0, 8]:
				var w = Z * .26 * signf(j - 4)
				f.paint("92856a")
				f.quad(last[j], row[j], row[j] + w - Y * .34, last[j] + w - Y * .34)
				f.paint("f9dea1")
				f.quad(
					last[j] * Vector3(1, 0, 1) + Y * .06,
					row[j] * Vector3(1, 0, 1) + Y * .06,
					row[j] + w * 3 - Y * .36,
					last[j] + w * 3 - Y * .36
				)
		last = row


func shore():
	var f = Forge.new()
	# Uneven ridgelines beyond the reef.
	ridge(f, Vector3(-17, 0, -23), Vector3(6., 4.6, 2.4))
	ridge(f, Vector3(10, 0, -22), Vector3(6.7, 3.8, 2.3))
	ridge(f, Vector3(25, 0, -17), Vector3(7.5, 4.4, 3.1))
	for i in 62:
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
	for j in 14:
		var p = Vector3(
			(1. if j % 2 else -1.) * rng.randf_range(1.78, 2.85), 0, rng.randf_range(-.8, 1.45)
		)
		for k in 9:
			var d = Z.rotated(Y, k * 2.4)
			var v = d * rng.randf_range(.19, .62) + Y * rng.randf_range(.21, .76)
			var side = d.cross(Y) * .084
			var spine = p + v * .54 + Y * .096
			f.paint(["1d673a", "528a29", "8fb437"][k % 3])
			for s in [-1, 1]:
				var edge = spine + side * s - Y * .054
				f.tri(p, spine, edge)
				f.tri(spine, p + v, edge)
		for k in 4:
			var flower = p + Y * rng.randf_range(.32, .54) + X * rng.randf_range(-.24, .24)
			for i in 5:
				f.rod(
					flower,
					flower + X.rotated(Z, i * TAU / 5.) * .053 + Z * .022,
					.022,
					"ff513c",
					5,
					false,
					.032
				)
			f.rod(flower, flower + Z * .054, .014, "ffcf3c", 6)
	f.finish(self, leaf)
	f = Forge.new()
	f.box(Y * .064, Vector3(1.23, .14, .32), "f9fcff", .05)
	f.rod(Y * .08, Y * 1.68, .016, "675344")
	f.paint("fff2e5")
	f.tri(Y * .22, Y * 1.63, X * .58 + Y * .22)
	f.paint("ff7446")
	f.tri(Y * .22, Y * 1.37, -X * .57 + Y * .22)
	boat = f.finish(self, matte)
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
	boat.rotation.z = .048 * sin(t * 1.85)
	gulls.position = Vector3(sin(t * .12) * 7., 2.46 + .34 * sin(t * .71), -13.)
	gulls.rotation.z = .14 * sin(t * .8)
