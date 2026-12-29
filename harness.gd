extends RefCounted
# Frayed cable and exposed spindle left on the fighter after a complete break.
const Forge = preload("res://forge.gd")
const Z := Vector3.BACK


# Use the fracture's own coordinates. The cylinder of a severed pivot is
# still attached to the frame, complete with the broken pin and fasteners.
static func sheared_joint(f, fine):
	f.rod(-Z * .83, Z * .085, .94, "26313b", 9)
	f.rod(Z * .085, Z * .21, .79, "81919f", 9)
	f.rod(Z * .21, Z * .23, .66, "090d15", 9)
	f.rod(Z * .23, Z * .31, .49, "956037", 9)
	f.rod(Z * .31, Z * .32, .39, "080c12", 8)
	var end = Vector3(.28, -.16, .91)
	f.rod(Z * .27, end, .204, "a4b7c8", 7)
	f.rod(end, end + Z * .03, .154, "403c39", 6)
	for i in 4:
		var root = Vector3(.84, 0, .04).rotated(Z, TAU * (i + .5) / 4.)
		f.rod(root, root + Z * .17, .116, "403c39", 6)
		if fine:
			f.rod(root + Z * .17, root + Z * .19, .069, "d8e6e9", 5)


static func build(parent, p, axis: Vector3, zone, paint, u: Vector3, fine, random):
	var f = Forge.new(-1, fine)
	var span = [.097, .149, .111, .126, .099, .134][zone]
	var width = .81
	var gaps = []
	for i in 8:
		var x = i / 3.5 - 1.
		var profile = (1. - x * x) * random.randf_range(.8, 1.15)
		gaps.append(Vector3(x, random.randf_range(-.1, .1), profile * width))
	var basis = Basis(u, axis.cross(u), axis)
	sheared_joint(f, fine)
	for side in [-1, 1]:
		var last = []
		for i in 8:
			var g = gaps[i]
			var flare = random.randf_range(.08, .39) * (1. - g.x * g.x)
			var y = g.y + g.z * side
			var root = Vector3(g.x, y + side * .31, -.53)
			var rim = Vector3(g.x, y, flare + .1)
			var bend = rim + Vector3(.045, -side * .088, flare * .34)
			var edge = bend - Z * .047
			var well = Vector3(g.x, g.y, -.1)
			if i:
				f.paint("090d15")
				f.quad(last[4], well, edge, last[3])
				f.paint("403c39" if i % 2 else "26313b")
				f.quad(last[0], root, rim, last[1])
				f.paint(paint if i % 3 else "47556b")
				f.quad(last[1], rim, bend, last[2])
				f.paint("d8e6e9")
				f.quad(last[2], bend, edge, last[3])
				if i in [2, 5]:
					# A strip still attached by one corner folds back on
					# itself. Its underside is bare rolled steel.
					var flap = bend + Vector3(.13, side * .29, .21 + .26 * flare)
					var curl = flap + Vector3(-.16, side * .24, -.09)
					f.paint(paint)
					f.tri(last[2], bend, flap)
					f.paint("9caebb")
					f.tri(flap, edge, bend)
					f.paint("403c39")
					f.tri(last[2], flap, curl)
					f.paint("d8e6e9")
					f.tri(flap, curl, curl - Z * .085)
			last = [root, rim, bend, edge, well]
	# The lip and liner above use normalized dimensions. Forge rods below
	# share their local frame and the complete fracture costs one draw.
	var ends = []
	for i in 4:
		var x = random.randf_range(-.56, -.38) + .3 * i
		var color = ["782619", "b67c22", "101927", "c47740"][i]
		var a = Vector3(x, -.12, .17)
		var b = Vector3(x * 1.3, .11 * i, .72)
		var c = b + Vector3(random.randf_range(-.54, .57), -.32, random.randf_range(.52, 1.03))
		var d = c + Vector3(.13 * (i - 1), -.37, .13)
		var radius = .058
		if fine:
			# Bend the insulation through the exit, with a steel ferrule
			# around each cut end. Keep it in the same batched surface.
			var first = a.lerp(b, .75)
			var last = b.lerp(c, .26)
			f.rod(a, first, radius, color, 5)
			f.rod(first, last, radius, color, 5)
			f.rod(last, c, radius, color, 5)
			f.rod(c.lerp(last, .23), c.lerp(last, .09), radius * 1.31, "81919f", 5)
		else:
			f.rod(a, b, radius, color, 5)
			f.rod(b, c, radius, color, 5)
		f.rod(c, d, radius * .82, "c47740", 5)
		for j in [-1, 1]:
			f.rod(d, d + Vector3(j * .109, -.19, .092), .023, "d88b51", 4)
		ends.append(d)
	var piece = f.finish(parent)
	piece.set_meta("tear", true)
	piece.set_meta("ends", ends)
	piece.transform = Transform3D(basis.scaled_local(Vector3.ONE * span), p)
	piece.visible = false
	return piece
