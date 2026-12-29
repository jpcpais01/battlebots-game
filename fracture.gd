extends RefCounted
# Fit torn sheet metal to the actual triangles after the press has moved
# their corners. A normal-mapped crater can be deeper than its polygon,
# especially on a broad flat panel. Sampling just its center will leave
# the torn lip in mid-air at the sides of a cylinder.
const Forge = preload("res://forge.gd")
const X := Vector3.RIGHT
const Y := Vector3.UP
const Z := Vector3.BACK
const LENGTHS := [.097, .158, .098, .117, .096, .121]
const STEEL := "9caebb"
const LINER := "101927"
const RAW := "d8e6e9"
const COPPER := "c47740"
const PUNCTURED := preload("res://puncture.gdshader")
var surface: TriangleMesh
var faces: PackedVector3Array
var point: Vector3
var frame: Basis
var span: float
var anchor: Vector3
var random: RandomNumberGenerator
var presses := []


static func open_shell(material: ShaderMaterial, splits: Array):
	material.shader = PUNCTURED
	for i in splits.size():
		var tear: MeshInstance3D = splits[i]
		var frame_key := &"cut_frame_b" if i else &"cut_frame_a"
		material.set_shader_parameter(frame_key, Projection(tear.transform.affine_inverse()))
		material.set_shader_parameter(&"cut_b" if i else &"cut_a", tear.get_meta("cut"))


func remember(mat: ShaderMaterial, prefix: String):
	var mark = mat.get_shader_parameter(prefix + "dent")
	if mark == null or mark.w <= 0.:
		return
	var scars: Vector3 = mat.get_shader_parameter("scar_modes")
	var slot := 0 if prefix == "" else (1 if prefix == "prior_" else 2)
	if scars[slot] == 2.:
		return
	var face = mat.get_shader_parameter("axis_grade" if prefix == "" else prefix + "axis")
	var drag = mat.get_shader_parameter(prefix + "shear")
	var n := Vector3(face.x, face.y, face.z)
	var d := Vector3(drag.x, drag.y, drag.z)
	var v := n.cross(d)
	var width: float = 1.09 + 1.23 * drag.w
	presses.append([Vector3(mark.x, mark.y, mark.z), 1. / mark.w, v, width * width - 1.,
			(n - d * (.267 * drag.w)) * (mark.w * .422 * face.w * (1. - drag.w * .61))])


# Mirror wear.gdshaderinc for just the vertices under the split, once
# at contact. Adjacent rays frequently land on the same broad triangle.
var displaced := {}


func crushed(p: Vector3) -> Vector3:
	if displaced.has(p):
		return displaced[p]
	var crush := Vector3.ZERO
	for mark in presses:
		var q: Vector3 = (p - mark[0]) * mark[1]
		var y := q.dot(mark[2])
		var t := maxf(0., 1. - q.length_squared() - y * y * mark[3])
		crush += mark[4] * (t * t * (t * (9. - 5.2 * t) - 2.8))
	var shape := p - crush.limit_length(.108)
	displaced[p] = shape
	return shape


func project(x: float, y: float):
	var p := point + (frame.x * x + frame.y * y) * span
	var ray := frame.z * span
	var hit := surface.intersect_segment(p + ray * .51, p - ray * 1.08)
	if !hit:
		return null
	var index: int = hit.face_index * 3
	var a := faces[index]
	var b := faces[index + 1]
	var c := faces[index + 2]
	var w := Geometry3D.get_triangle_barycentric_coords(hit.position, a, b, c)
	if !w.is_finite() or w.length_squared() < .1:
		return crushed(hit.position)
	return crushed(a) * w.x + crushed(b) * w.y + crushed(c) * w.z


func elevation(x: float, y: float, fallback: float) -> float:
	var sample = project(x, y)
	if sample == null:
		return fallback
	return clampf(frame.z.dot(sample - anchor) / span, -.57, .34)


func reach(side: float) -> float:
	# Truncate the seam near the end of a vane or plate.
	for limit in [1., .78, .54]:
		if project(side * limit, 0.) != null:
			return side * limit
	return side * .29


func edge(f, line: Array, side: int, paint, grade: float, fine: bool):
	var last: Array = []
	var peel := random.randi_range(2, line.size() - 3)
	var backing := "403c39"
	for i in line.size():
		var node: Vector4 = line[i]
		var x := node.x
		var u := float(i) / (line.size() - 1)
		var mass := minf(1., (1. - absf(u * 2. - 1.)) * 3.2)
		var offset := random.randf_range(-.046, .066)
		var y := node.y + side * maxf(0., node.z + offset * mass)
		var root_y := y + side * (.18 + .19 * mass)
		var outer := elevation(x, root_y, node.w - .22)
		var inner := elevation(x, y, node.w)
		var lift := mass * random.randf_range(.074, .197) * grade
		if i == peel:
			lift += .27 * grade
		var lip := maxf(node.w, inner) + lift + .024
		var foot := Vector3(x, root_y, outer - .27)
		var enamel := Vector3(x, lerpf(root_y, y, .43), lerpf(outer, inner, .66) + .032 * mass)
		var fold := Vector3(x + .018 * mass, y + .08 * side, lip - .019)
		var cut := Vector3(x - offset * .42, y, lip)
		var bevel := cut - Z * .031
		var trough := Vector3(x, node.y, node.w + .027)
		if i:
			# From the layer below the dent to the lifted sheet and
			# the two narrow edges of its freshly exposed cross-section.
			f.paint(backing)
			f.quad(last[0], foot, enamel, last[1])
			f.paint(paint if i != peel + 1 else "47556b")
			f.quad(last[1], enamel, fold, last[2])
			f.paint(STEEL if i % 4 else backing)
			f.quad(last[2], fold, cut, last[3])
			f.paint(RAW)
			f.quad(last[3], cut, bevel, last[4])
			f.paint("090d15")
			f.quad(last[4], bevel, trough, last[5])
			if i == peel or (fine and i == peel + 2):
				var twist := .29 if i == peel else .14
				var shard := cut + Vector3(.066, side * twist, twist * .62)
				var turn := shard + Vector3(-.14, side * twist * .36, -twist * .31)
				f.paint(paint)
				f.tri(last[3], cut, shard)
				f.paint(STEEL)
				f.tri(last[3], shard, turn)
				f.paint(RAW)
				f.tri(shard, cut, bevel)
				f.tri(shard, turn, turn - Z * .054)
		last = [foot, enamel, fold, cut, bevel, trough]


func internals(f, line: Array, electric: bool, fine: bool) -> Array:
	# Fit the internal bus or hydraulic line along the floor of the
	# split. Terminate both hoses in real ferrules for steam and arcing.
	var prev := Vector3.ZERO
	for i in line.size():
		var cell: Vector4 = line[i]
		var p := Vector3(cell.x, cell.y, cell.w + .03)
		if i:
			f.rod(prev, p, .09, LINER if electric else "81919f", 6)
			if fine or i % 2:
				f.rod(prev.lerp(p, .16), prev.lerp(p, .46), .106, COPPER if electric else "403c39", 6)
		prev = p
	var ends := []
	for i in 2:
		var side := 2 * i - 1
		var center: Vector4 = line[roundi((.35 + i * .29) * (line.size() - 1))]
		var port := Vector3(center.x, center.y, center.w + .025)
		var width := center.z
		var radius := .043 if electric else .058
		var color = ["8e2a18", "b4842f"][i] if electric else [LINER, "57271b"][i]
		var a := port + Vector3(-.08 * side, width * side, -.27)
		var b := port + Vector3(-.09 * side, width * side * .57, .24 + i * .079)
		var c := port + Vector3(.09 * side, -.08 * side, .279 - i * .07)
		var d := port + Vector3(.115 * side, -.14 * side, .286 + .088 * side)
		var bend := a.lerp(b, .76)
		var exit := b.lerp(c, .37)
		# Anchor the exposed runs into the actuator below the liner.
		var stem := port - Z * .756
		f.rod(stem, a, radius * 1.24, "26313b", 6)
		f.rod(a, bend, radius, color, 6)
		f.rod(bend, exit, radius, color, 6)
		f.rod(exit, c, radius, color, 6)
		f.rod(exit.lerp(c, .54), c, radius * 1.31, STEEL, 6)
		f.rod(c, d, radius * .69, COPPER if electric else "26313b", 6)
		if electric and fine:
			for j in [-1, 1]:
				f.rod(d, d + Vector3(j * .03, -.067 * side, j * .08), .012, "deb15e", 4)
		ends.append(d)
	return ends


func build(parent, mesh: TriangleMesh, mat, p: Vector3, normal: Vector3, tangent: Vector3,
		zone: int, bot, electric: bool, grade: float, rng: RandomNumberGenerator):
	surface = mesh
	faces = surface.get_faces()
	point = p
	frame = Basis(tangent, normal.cross(tangent), normal).orthonormalized()
	random = rng
	span = LENGTHS[zone] * (.57 + grade * .4)
	for slot in ["", "prior_", "deep_"]:
		remember(mat, slot)
	var contact = project(0., 0.)
	anchor = contact if contact != null else crushed(p)
	var left := reach(-1.)
	var right := reach(1.)
	var line := []
	var count := 12 if bot.fine else 7
	var skew := random.randf_range(-.209, .209)
	for i in count + 1:
		var u := float(i) / count
		var x := lerpf(left, right, u)
		var y := x * skew + random.randf_range(-.067, .067)
		var width := sin(u * PI) * random.randf_range(.23, .389) * grade
		var z := elevation(x, y, -.21)
		line.append(Vector4(x, y, width, z))
	var f = Forge.new(-1, bot.fine)
	for side in [-1, 1]:
		edge(f, line, side, bot.paint, grade, bot.fine)
	var ends := internals(f, line, electric, bot.fine)
	var piece = f.finish(parent)
	piece.set_meta("tear", true)
	piece.set_meta("ends", ends)
	piece.set_meta("origin", p)
	piece.set_meta("cut", Vector4(-left, right, skew, grade))
	piece.transform = Transform3D(frame.scaled_local(Vector3.ONE * span), anchor)
	piece.visible = false
	return piece
