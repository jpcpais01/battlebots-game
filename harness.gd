extends RefCounted
# Frayed cable and exposed spindle left on the fighter after a complete break.
const Forge = preload("res://forge.gd")
const Z := Vector3.BACK
const STEP := 1. / 60.
# Longer than a full count, its preceding impact and its saved replay.
const TICKS := 1200
const IDENTITY := Vector4(0., 0., 0., 1.)
var piece: MeshInstance3D
var anchors: PackedVector3Array
var rest: PackedVector3Array
var bobs: PackedVector3Array
var prev: PackedVector3Array
var tape: PackedVector4Array
var tick := 0
var when: float
var displayed := -1.


func _init(socket: MeshInstance3D, time: float, velocity: Vector3):
	piece = socket
	when = time
	anchors = piece.get_meta("base")
	var initial = piece.get_meta("ends")
	tape.resize(TICKS * 4)
	for i in 4:
		var offset: Vector3 = initial[i] - anchors[i]
		rest.append(offset)
		var p := piece.to_global(initial[i])
		bobs.append(p)
		# The leads release at slightly different angles as their
		# insulation stretches, with the original joint's momentum.
		var snap := piece.global_basis * Vector3((i - 1.5) * 4., sin(i * 5.) * 6., 6.4)
		prev.append(p - (velocity + snap) * STEP)
		tape[i] = IDENTITY
	display(when)


func advance(mount: Transform3D):
	tick += 1
	var inverse := mount.basis.inverse()
	for i in 4:
		# Inertial pendulum in world space with a spring at the ferrule.
		# Integrate once per combat step, including through a throw.
		var root := mount * anchors[i]
		var neutral := mount.basis * rest[i]
		var p := bobs[i]
		var pull := (root + neutral - p) * (37. + i * 19.)
		var next := p + (p - prev[i]) * (.913 - i * .006) + (pull + Vector3.DOWN * 9.81) * (STEP * STEP)
		next.y = maxf(next.y, .025)
		var axis := inverse * (next - root)
		# Clamp travel to the outside of the joint. The flexible part
		# can't thread itself through the broken pin on a reversal.
		axis.z = maxf(.129, axis.z)
		var q := Quaternion(rest[i].normalized(), axis.normalized())
		var swing := q.get_angle()
		if swing > 1.29:
			q = Quaternion.IDENTITY.slerp(q, 1.29 / swing)
		prev[i] = p
		bobs[i] = root + mount.basis * (q * rest[i])
		tape[(tick % TICKS) * 4 + i] = Vector4(q.x, q.y, q.z, q.w)


func display(time: float):
	if time < when:
		return
	var sample_time := clampf((time - when) / STEP, maxi(0, tick + 1 - TICKS), tick)
	if displayed == sample_time:
		return
	displayed = sample_time
	var at := floori(sample_time)
	var a := (at % TICKS) * 4
	var b := (mini(tick, at + 1) % TICKS) * 4
	var rotations := Projection()
	var ends := PackedVector3Array()
	for i in 4:
		var v := tape[a + i].lerp(tape[b + i], sample_time - at).normalized()
		rotations[i] = v
		# The plasma arc must touch the same moving copper as the shader.
		ends.append(anchors[i] + Quaternion(v.x, v.y, v.z, v.w) * rest[i])
	piece.set_meta("ends", ends)
	piece.material_override.set_shader_parameter(&"leads", rotations)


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


# Opposite half of the coupling. Only revealed on the loose assembly,
# where the inside of a shoulder or hip is finally visible to the camera.
static func coupling(parent, axis: Vector3, at: Vector3, radius: float, fine: bool):
	var f = Forge.new()
	f.rod(-Z * .25, Z * .028, 1., "26313b", 12)
	f.rod(Z * .028, Z * .058, .91, "81919f", 12)
	f.rod(Z * .058, Z * .08, .85, "101927", 12)
	f.rod(Z * .08, Z * .11, .636, "956037", 10)
	f.rod(Z * .11, Z * .117, .55, "080c12", 10)
	f.rod(Z * .117, Z * .19, .33, "47556b", 9)
	f.rod(Z * .19, Z * .223, .27, "9caebb", 9)
	f.rod(Z * .223, Z * .236, .17, "101927", 8)
	for i in 8:
		var ray := Vector3.RIGHT.rotated(Z, i * PI * .25)
		var socket := ray * .742 + Z * .077
		if i % 3 == 2:
			# One sheared lug, one empty bolt hole.
			f.rod(socket, socket + Z * .014, .094, "080c12", 6)
			if i == 2:
				f.rod(socket, socket + Z * .21 + ray * .14, .061, "d8e6e9", 5)
			continue
		f.rod(socket, socket + Z * .097, .084, "81919f", 6)
		if fine:
			f.rod(socket + Z * .097, socket + Z * .105, .042, "403c39", 5)
	for i in 3:
		var ray := Vector3.RIGHT.rotated(Z, 1.16 + 2.094 * i)
		var root := ray * .44 + Z * .116
		var tip := root + Z * (.221 + .093 * i) + ray * .11
		f.rod(root, tip, .052, ["101927", "b67c22", "782619"][i], 5)
		f.rod(tip, tip + ray * .17 + Z * .089, .033, "d88b51", 4)
	var part = f.finish(parent)
	var frame := Basis(Quaternion(Z, axis)) if axis != -Z else Basis(Vector3.UP, PI)
	part.transform = Transform3D(frame.scaled_local(Vector3.ONE * radius), at)
	part.set_meta(&"coupling", true)


static func build(parent, p, axis: Vector3, zone, paint, u: Vector3, fine, random):
	var f = Forge.new(-1, fine)
	f.st.set_uv(Vector2.ZERO)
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
	var ends := PackedVector3Array()
	var base := PackedVector3Array()
	for i in 4:
		var x = random.randf_range(-.56, -.38) + .3 * i
		f.st.set_uv(Vector2(-1. - i, x))
		base.append(Vector3(x, -.03, .44))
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
	var metal = Forge.alloy.duplicate()
	metal.set_meta("harness", true)
	var piece = f.finish(parent, metal)
	piece.extra_cull_margin = .28
	piece.set_meta("tear", true)
	piece.set_meta("ends", ends)
	piece.set_meta("base", base)
	piece.transform = Transform3D(basis.scaled_local(Vector3.ONE * span), p)
	piece.visible = false
	return piece
