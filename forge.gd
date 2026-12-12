extends RefCounted
# Build an entire rigid assembly in one vertex-colored surface.
const shader = preload("res://metal.gdshader")
static var alloy: ShaderMaterial
var st = SurfaceTool.new()
var tint: Color
var trans := Transform3D.IDENTITY
var vertices := 0
# Workshop meshes inherit the finish of their own slot, including on hybrids.
var maker: int
var crown := 0.
var crown_center := Vector3.ZERO


func _init(factory := -1):
	maker = factory
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	if !alloy:
		alloy = ShaderMaterial.new()
		alloy.shader = shader
		alloy.set_shader_parameter("wear_map", preload("res://wear.png"))
		alloy.set_shader_parameter("studio", preload("res://studio.png"))


func tri(a: Vector3, b: Vector3, c: Vector3):
	var n = (b - a).cross(c - a).normalized()
	if crown > 0. and n.length_squared() > .9:
		# Bow the reflection very slightly across pressed faces. Keep the
		# chamfer sharp and leave positions and damage traces untouched.
		var slope = crown * signf(n.dot(a - crown_center))
		for point: Vector3 in [a, b, c]:
			st.set_normal((n + (point - crown_center).slide(n) * slope).normalized())
			st.add_vertex(point)
		vertices += 3
		return
	st.set_normal(n)
	st.add_vertex(a)
	st.add_vertex(b)
	st.add_vertex(c)
	vertices += 3


func quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3):
	tri(a, b, c)
	tri(a, c, d)


func paint(col, lit = false):
	tint = Color(col)
	# Encode finish per face so a complete assembly stays in one draw.
	if lit:
		tint.a = 1.
	elif col == "080c12":
		tint.a = .79
	elif col in ["403c39", "956037"]:
		tint.a = .51
	elif col == "e1ece9":
		tint.a = .39
	elif col == "26313b":
		tint.a = .09
	elif col == "201c37":
		tint.a = .68
	elif col in ["8177ad", "9caebb", "d8e6e9", "c47740", "deb15e", "81919f", "a4b7c8", "b2bed1"]:
		tint.a = .59
	elif col in ["1b2330", "394557", "090d15", "101927"]:
		tint.a = 0.
	else:
		# .16 is generic. Workshop coatings run from .20 to .32.
		tint.a = .20 + .04 * maker
	st.set_color(tint)


# Chamfered armor with inset rims and optional taper.
func box(p: Vector3, size: Vector3, col, b = .0, rot := Vector3.ZERO, taper = 1.0, lit = false):
	paint(col, lit)
	var t = trans * Transform3D(Basis.from_euler(rot), p)
	var x = size.x * .5
	var y = size.y * .5
	var z = size.z * .5
	b = minf(b, minf(x, minf(y, z)) * .91)
	if b <= 0:
		var v = []
		for j in [-1, 1]:
			for i in [Vector2(-1, -1), Vector2(-1, 1), Vector2(1, 1), Vector2(1, -1)]:
				v.append(t * Vector3(i.x * x * (taper if j == 1 else 1.), j * y, i.y * z))
		quad(v[3], v[2], v[1], v[0])
		quad(v[4], v[5], v[6], v[7])
		for i in 4:
			var k = (i + 1) % 4
			quad(v[i], v[k], v[k + 4], v[i + 4])
		return
	if maker >= 0 and !lit:
		crown_center = t.origin
		crown = .106 / maxf(x, maxf(y, z))
	var rings = []
	for j in 4:
		var inset = b * .58 if j == 0 or j == 3 else 0.
		var a = x * (taper if j >= 2 else 1.) - inset
		var d = z - inset
		var h = [-y, -y + b * .58, y - b * .58, y][j]
		var f = b - inset * .76
		var pts = []
		for q in [
			Vector2(-a, -d + f),
			Vector2(-a, d - f),
			Vector2(-a + f, d),
			Vector2(a - f, d),
			Vector2(a, d - f),
			Vector2(a, -d + f),
			Vector2(a - f, -d),
			Vector2(-a + f, -d)
		]:
			pts.append(t * Vector3(q.x, h, q.y))
		rings.append(pts)
	for i in 8:
		var k = (i + 1) % 8
		for j in 3:
			quad(rings[j][i], rings[j][k], rings[j + 1][k], rings[j + 1][i])
		tri(t * Vector3(0, y, 0), rings[3][i], rings[3][k])
		tri(t * Vector3(0, -y, 0), rings[0][k], rings[0][i])
	crown = 0.


func rod(a: Vector3, b: Vector3, r: float, col, n = 10, lit = false, r2 = -1.):
	paint(col, lit)
	var axis = (b - a).normalized()
	var x = axis.cross(Vector3.UP if abs(axis.y) < .96 else Vector3.FORWARD).normalized()
	var z = axis.cross(x)
	var u = trans * (a + x * r)
	var end_radius = r if r2 < 0 else r2
	var v = trans * (b + x * end_radius)
	var turned = maker >= 0 and n >= 8 and !lit
	var taper = axis * ((r - end_radius) / maxf(.0001, a.distance_to(b)))
	var prev = trans.basis * (x + taper).normalized()
	for i in range(1, n + 1):
		var dir = x * cos(i * TAU / n) + z * sin(i * TAU / n)
		var m = trans * (a + dir * r)
		var l = trans * (b + dir * end_radius)
		if turned:
			# Share side normals around machined cylinders, but keep the
			# end caps planar and hexagonal bolts faceted.
			var next = trans.basis * (dir + taper).normalized()
			st.set_normal(prev)
			st.add_vertex(u)
			st.set_normal(next)
			st.add_vertex(m)
			st.add_vertex(l)
			st.set_normal(prev)
			st.add_vertex(u)
			st.set_normal(next)
			st.add_vertex(l)
			st.set_normal(prev)
			st.add_vertex(v)
			vertices += 6
			prev = next
		else:
			quad(u, m, l, v)
		tri(trans * a, m, u)
		tri(trans * b, v, l)
		u = m
		v = l


func ring(
	p: Vector3, r: float, width: float, col, lit = true, vertical = false, start = 0., span = TAU, n = 96
):
	paint(col, lit)
	var prev
	var outer
	for i in n + 1:
		var a = start + span * i / n
		var d = Vector3(cos(a), sin(a), 0) if vertical else Vector3(cos(a), 0, sin(a))
		var u = trans * (p + d * r)
		var v = trans * (p + d * (r + width))
		if i:
			quad(prev, u, v, outer)
		prev = u
		outer = v


func finish(parent, material = null):
	var m = MeshInstance3D.new()
	if vertices > 512:
		st.index()
	m.mesh = st.commit()
	m.material_override = material if material else alloy
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(m)
	return m


# Flat ribbons are used on sub-pixel geometry such as chain links.
func ribbon(a: Vector3, b: Vector3, r, col):
	var normal = (b - a).cross(Vector3.BACK).normalized() * r
	paint(col, true)
	quad(trans * (a - normal), trans * (a + normal), trans * (b + normal), trans * (b - normal))


# The audience faces the ring. Only the front half of each curved profile
# is visible from the broadcast camera. Omit the rear and internal caps.
func profile(a: Vector3, b: Vector3, r: float, col, r2: float):
	var width = (b - a).cross(Vector3.BACK).normalized()
	paint(col, true)
	var back = Vector3.FORWARD
	var u = trans * (a - width * r)
	var v = trans * (b - width * r2)
	for d in [back * .82 - width * .67, back * .82 + width * .67, width]:
		var m = trans * (a + d * r)
		var l = trans * (b + d * r2)
		quad(u, m, l, v)
		u = m
		v = l


# Loft a shell through elliptical cross sections [height, half width, depth, forward offset].
func shell(rows, col, count = 12, rot = 0.):
	paint(col)
	var last = []
	for j in rows.size():
		var row = rows[j]
		var band = []
		for i in count:
			var a = (i + .5) * TAU / count + rot
			band.append(trans * Vector3(row[1] * sin(a), row[0], row[3] + row[2] * cos(a)))
		for i in count:
			var k = (i + 1) % count
			if j:
				quad(last[i], last[k], band[k], band[i])
			if j == 0:
				tri(trans * Vector3(0, row[0], row[3]), band[k], band[i])
			if j == rows.size() - 1:
				tri(trans * Vector3(0, row[0], row[3]), band[i], band[k])
		last = band


# Armor panel from a convex front outline, with a bright edge chamfer.
func plate(outline, z, depth, col, bevel = .012):
	var center = Vector2.ZERO
	var pts = []
	for i in range(0, outline.size(), 2):
		var p = Vector2(outline[i], outline[i + 1])
		pts.append(p)
		center += p
	center /= pts.size()
	if Geometry2D.is_polygon_clockwise(PackedVector2Array(pts)):
		pts.reverse()
	paint(col)
	if maker >= 0:
		crown_center = trans * Vector3(center.x, center.y, z + depth * .5)
		crown = .54
	var last = []
	for j in 3:
		var band = []
		for p in pts:
			var q = p.move_toward(center, bevel) if j == 2 else p
			band.append(trans * Vector3(q.x, q.y, z + [0., depth - bevel * .7, depth][j]))
		for i in pts.size():
			var k = (i + 1) % pts.size()
			if j:
				quad(last[i], last[k], band[k], band[i])
			if j == 2:
				tri(trans * Vector3(center.x, center.y, z + depth), band[i], band[k])
			if j == 0:
				tri(trans * Vector3(center.x, center.y, z), band[k], band[i])
		last = band
	crown = 0.


# Variable-section fairing with interpolated normals. Sections go from the
# lower tip to the upper tip, with independent lateral and depth offsets.
func fairing(rows, col, n = 12):
	paint(col)
	var bands = []
	var normals = []
	for row in rows:
		var pts = []
		for i in n:
			var a = i * TAU / n
			pts.append(trans * Vector3(row[3] + row[1] * cos(a), row[0], row[4] + row[2] * sin(a)))
		bands.append(pts)
	for k in bands.size():
		var normal = []
		for i in n:
			var tangent = bands[k][(i + 1) % n] - bands[k][(i + n - 1) % n]
			var along = bands[mini(k + 1, bands.size() - 1)][i] - bands[maxi(k - 1, 0)][i]
			normal.append(along.cross(tangent).normalized())
		normals.append(normal)
	for k in range(1, bands.size()):
		for i in n:
			for corner in [0, 1, 2, 2, 1, 3]:
				var u = k - 1 + (corner % 2)
				var v = (i + int(corner / 2)) % n
				st.set_normal(normals[u][v])
				st.add_vertex(bands[u][v])
				vertices += 1
	for k in [0, bands.size() - 1]:
		var row = rows[k]
		for i in n:
			tri(trans * Vector3(row[3], row[0], row[4]), bands[k][i], bands[k][(i + 1) % n])
