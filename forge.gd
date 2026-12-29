extends RefCounted
# Build an entire rigid assembly in one vertex-colored surface.
const shader = preload("res://metal.gdshader")
const FINISH_CODES = [.20, .24, .28, .32, .174, .344]
static var alloy: ShaderMaterial
var st = SurfaceTool.new()
var tint: Color
var trans := Transform3D.IDENTITY
var vertices := 0
# Workshop meshes inherit the finish of their own slot, including on hybrids.
var maker: int
var fine: bool
var part_key = -1
static var baked: Resource
static var baked_eco: Resource
var pressing := -1
var local_frame := Transform3D.IDENTITY
var panel_size := Vector3.ONE
var crown := 0.
var crown_center := Vector3.ZERO


func _init(factory := -1, detailed := false):
	fine = detailed
	maker = factory
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	if fine and maker >= 0:
		st.set_uv(Vector2.ZERO)
	if !alloy:
		alloy = ShaderMaterial.new()
		alloy.shader = shader
		alloy.set_shader_parameter("wrap_map", preload("res://skin_prints.png"))
		alloy.set_shader_parameter("wear_map", preload("res://wear.png"))
		alloy.set_shader_parameter("studio", preload("res://studio.png"))
		alloy.set_shader_parameter("finish_map", preload("res://finish.png"))
		alloy.set_shader_parameter("pressings", preload("res://pressings.png"))
		alloy.set_shader_parameter("markings", preload("res://markings.svg"))
	# Only load the bake for a kit being assembled. The simplified shells
	# have their own vertex order and need their own accessibility sample.
	if maker >= 0:
		if fine and !baked and ResourceLoader.exists("res://occlusion.res"):
			baked = load("res://occlusion.res")
		if !fine and !baked_eco and ResourceLoader.exists("res://occlusion_eco.res"):
			baked_eco = load("res://occlusion_eco.res")


# Ordinary UVs are reserved for lenses and labels. Put panel coordinates
# one tile to the right, with a neutral border between atlas cells.
func panel_uv(style: int, u: float, v: float):
	st.set_uv(Vector2(1., 0.) + (Vector2(style, maker) + Vector2(u, v)) / Vector2(4., 6.))


func tri(a: Vector3, b: Vector3, c: Vector3):
	var n = (b - a).cross(c - a).normalized()
	# Match normals across coplanar triangles despite floating point
	# roundoff, so indexing shares vertices on the same broad face.
	if fine:
		n = n.snapped(Vector3.ONE * .0001)
	if crown > 0. and n.length_squared() > .9:
		# Bow the reflection very slightly across pressed faces. Keep the
		# chamfer sharp and leave positions and damage traces untouched.
		var slope = crown * signf(n.dot(a - crown_center))
		var axis = (local_frame.basis * n).abs().max_axis_index() if pressing >= 0 else 0
		for point: Vector3 in [a, b, c]:
			if pressing >= 0:
				var pos = (local_frame * point) / panel_size
				var uv = Vector2(pos.x, pos.y)
				if axis == 0:
					uv = Vector2(pos.z, pos.y)
				elif axis == 1:
					uv = Vector2(pos.x, pos.z)
				panel_uv(pressing, clampf(uv.x + .5, 0., 1.), clampf(.5 - uv.y, 0., 1.))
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
	elif col is Color:
		# A pre-encoded panel from Workshop, including its finish tag.
		st.set_color(tint)
		return
	elif col == "080c12":
		tint.a = .79
	elif col in ["28282d", "403c39", "956037"]:
		tint.a = .51
	elif col == "e1ece9":
		tint.a = .39
	elif col == "26313b":
		tint.a = .09
	elif col in ["19334a", "201c37"]:
		tint.a = .68
	elif col in ["abc7ca", "b57e63", "8177ad", "9caebb", "d8e6e9", "c47740", "deb15e", "81919f", "a4b7c8", "b2bed1"]:
		tint.a = .59
	elif col in ["1b2330", "394557", "090d15", "101927"]:
		tint.a = 0.
	else:
		# Separate finish codes survive the 8-bit vertex color packing.
		# Sable satin and Relay enamel sit inside the skin-print range.
		tint.a = .16 if maker < 0 else FINISH_CODES[maker]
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
		if fine and size.length() >= .244 and b >= .014:
			pressing = 0
			local_frame = t.affine_inverse()
			panel_size = size
	# Round corners across the silhouette. The extra shoulder rings turn
	# a single hard chamfer into a rolled rim on the larger castings.
	var roll = fine and b >= .026
	var heights = [0., .18, .58, .58, .18, 0.] if roll else [0., .58, .58, 0.]
	var insets = [.58, .19, 0., 0., .19, .58] if roll else [.58, 0., 0., .58]
	var steps = (2 if roll or b <= .009 else 3) if fine else 1
	var rings = []
	for j in heights.size():
		var top = j * 2 >= heights.size()
		var inset = b * insets[j]
		var a = x * (taper if top else 1.) - inset
		var d = z - inset
		var h = (y - b * heights[j]) * (1 if top else -1)
		var radius = minf(b - inset * .76, minf(a, d) * .99)
		var pts = []
		for corner in 4:
			var u = -1 if corner < 2 else 1
			var v = 1 if corner == 1 or corner == 2 else -1
			var center = Vector3(u * (a - radius), h, v * (d - radius))
			for k in steps + 1:
				var angle = (corner - 1 + float(k) / steps) * PI * .5
				pts.append(t * (center + Vector3(-cos(angle), 0, sin(angle)) * radius))
		rings.append(pts)
	var count = 4 * (steps + 1)
	for i in count:
		var k = (i + 1) % count
		for j in rings.size() - 1:
			quad(rings[j][i], rings[j][k], rings[j + 1][k], rings[j + 1][i])
		tri(t * Vector3(0, y, 0), rings[-1][i], rings[-1][k])
		tri(t * Vector3(0, -y, 0), rings[0][k], rings[0][i])
	crown = 0.
	if pressing >= 0:
		pressing = -1
		st.set_uv(Vector2.ZERO)


func rod(a: Vector3, b: Vector3, r: float, col, n = 10, lit = false, r2 = -1.):
	paint(col, lit)
	# Round turned parts, but keep the flats on hex fasteners and the
	# polygonal rails. Machine a small bevel into their exposed ends.
	if fine and n >= 7:
		n += roundi(n * (.45 if r < .036 else .68))
	var axis = (b - a).normalized()
	var x = axis.cross(Vector3.UP if abs(axis.y) < .96 else Vector3.FORWARD).normalized()
	var z = axis.cross(x)
	var u = trans * (a + x * r)
	var end_radius = r if r2 < 0 else r2
	var v = trans * (b + x * end_radius)
	var milled = fine and maker >= 0 and n >= 8 and !lit and r >= .072 and a.distance_to(b) >= .116
	var turned = (maker >= 0 or fine) and n >= 8 and !lit
	var chamfer = fine and n <= 6 and !lit and r >= .022
	var cut = minf(.008, minf(r * .17, a.distance_to(b) * .22))
	var offset = trans.basis * axis * cut
	var ca = trans * a
	var cb = trans * b
	var taper = axis * ((r - end_radius) / maxf(.0001, a.distance_to(b)))
	var prev = trans.basis * (x + taper).normalized()
	var cap = trans.basis * axis
	for i in range(1, n + 1):
		var dir = x if i == n else x * cos(i * TAU / n) + z * sin(i * TAU / n)
		var m = trans * (a + dir * r)
		var l = trans * (b + dir * end_radius)
		if chamfer:
			var a0 = ca.lerp(u, .83)
			var a1 = ca.lerp(m, .83)
			var b0 = cb.lerp(v, .83)
			var b1 = cb.lerp(l, .83)
			quad(a0, a1, m + offset, u + offset)
			quad(u + offset, m + offset, l - offset, v - offset)
			quad(v - offset, l - offset, b1, b0)
			cap_pair(ca, a0, a1, cb, b0, b1, cap)
			u = m
			v = l
			continue
		if turned:
			# Share side normals around machined cylinders, but keep the
			# end caps planar and hexagonal bolts faceted.
			var next = trans.basis * (dir + taper).normalized()
			if milled:
				for corner in [0, 1, 2, 0, 2, 3]:
					var far = corner == 2 or corner == 3
					var advance = corner == 1 or corner == 2
					panel_uv(3, (i - 1. + float(advance)) / n, float(far))
					st.set_normal(next if advance else prev)
					st.add_vertex([u, m, l, v][corner])
				st.set_uv(Vector2.ZERO)
			else:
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
		cap_pair(ca, u, m, cb, v, l, cap)
		u = m
		v = l


# One exact normal per end keeps the fan center and rim vertices shared.
func cap_pair(a, u, m, b, v, l, normal):
	st.set_normal(-normal)
	st.add_vertex(a)
	st.add_vertex(m)
	st.add_vertex(u)
	st.set_normal(normal)
	st.add_vertex(b)
	st.add_vertex(v)
	st.add_vertex(l)
	vertices += 6


# Continuous turned cross section, in local +Z. One shared rim between
# stations, no covered discs inside a bearing. The slope at each station
# sets the normal so the edge of a collar stays crisp when it turns.
func spindle(radius: float, stations: Array, steps: int):
	var axis = trans.basis.z
	for i in range(stations.size() - 1):
		var a = stations[i]
		var b = stations[i + 1]
		paint(a[2])
		var slope = Vector2(b[1] - a[1], radius * (a[0] - b[0])).normalized()
		var radial = trans.basis.x
		var u = trans.origin + radial * (radius * a[0]) + axis * a[1]
		var v = trans.origin + radial * (radius * b[0]) + axis * b[1]
		var normal = radial * slope.x + axis * slope.y
		for j in range(1, steps + 1):
			var angle = j * TAU / steps
			radial = trans.basis.x if j == steps else trans.basis.x * cos(angle) + trans.basis.y * sin(angle)
			var m = trans.origin + radial * (radius * a[0]) + axis * a[1]
			var l = trans.origin + radial * (radius * b[0]) + axis * b[1]
			var next = radial * slope.x + axis * slope.y
			st.set_normal(normal)
			st.add_vertex(u)
			st.set_normal(next)
			st.add_vertex(m)
			st.add_vertex(l)
			st.set_normal(normal)
			st.add_vertex(u)
			st.set_normal(next)
			st.add_vertex(l)
			st.set_normal(normal)
			st.add_vertex(v)
			vertices += 6
			u = m
			v = l
			normal = next


func ring(
	p: Vector3, r: float, width: float, col, lit = true, vertical = false, start = 0., span = TAU, n = 96
):
	paint(col, lit)
	var prev
	var outer
	if fine and n > 3:
		n += roundi(n * .5) if maker == 3 or r < .13 else n
	for i in n + 1:
		var a = start + span * i / n
		var d = Vector3(cos(a), sin(a), 0) if vertical else Vector3(cos(a), 0, sin(a))
		var u = trans * (p + d * r)
		var v = trans * (p + d * (r + width))
		if i:
			quad(prev, u, v, outer)
		prev = u
		outer = v


# Print on the assembly itself. The UVs, damage and occlusion share the
# same indexed surface as the surrounding armor, even after detachment.
func print_plate(p, width, rot := Vector3.ZERO, start = .009, span = .982):
	if !fine:
		return
	var pose = trans * Transform3D(Basis.from_euler(rot), p)
	st.set_color(Color(1., 1., 1., .85))
	st.set_normal(pose.basis.z)
	for corner in [0, 1, 3, 0, 3, 2]:
		var u = float(corner % 2)
		var v = float(corner / 2)
		st.set_uv(Vector2(start + span * u, (maker + .055 + .89 * v) / 6.))
		st.add_vertex(pose * Vector3((u - .5) * width, (.5 - v) * width * .23 / span, 0))
	st.set_uv(Vector2.ZERO)
	vertices += 6


func lens(p, axis, radius, color):
	var basis = trans.basis * Basis(Quaternion(Vector3.BACK, axis))
	var center = trans * p
	var paint_code = Color(color)
	paint_code.a = .89
	st.set_color(paint_code)
	st.set_normal(basis.z)
	for k in 20:
		st.set_uv(Vector2(.5, .5))
		st.add_vertex(center)
		for j in [k, (k + 1) % 20]:
			var d = Vector2.from_angle(j * TAU / 20.)
			st.set_uv(d * .5 + Vector2.ONE * .5)
			st.add_vertex(center + basis * Vector3(d.x, d.y, 0.) * radius)
	st.set_uv(Vector2.ZERO)
	vertices += 60


func finish(parent, material = null):
	var m = MeshInstance3D.new()
	if vertices > 128:
		st.index()
	if part_key >= 0:
		var arrays = st.commit_to_arrays()
		m.set_meta("part_key", part_key)
		var key = "mesh_%d" % part_key
		var bake = baked if fine else baked_eco
		if bake and bake.has_meta(key):
			var occlusion = bake.get_meta(key)
			if occlusion.size() == arrays[Mesh.ARRAY_VERTEX].size():
				arrays[Mesh.ARRAY_TEX_UV2] = occlusion
		m.mesh = ArrayMesh.new()
		m.mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	else:
		m.mesh = st.commit()
	if part_key >= 0:
		m.mesh.set_meta(&"hull_id", part_key + (10000 if fine else 0))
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
	var arc = [back * .82 - width * .67, back * .82 + width * .67, width]
	if fine:
		arc = [back * .72 - width * .77, back, back * .72 + width * .77, width]
	for d in arc:
		var m = trans * (a + d * r)
		var l = trans * (b + d * r2)
		quad(u, m, l, v)
		u = m
		v = l


# Loft a shell through elliptical cross sections [height, half width, depth, forward offset].
func shell(rows, col, count = 12, rot = 0.):
	if fine and count >= 8:
		count *= 2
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
		if fine and depth > .021:
			var bounds = Rect2(pts[0], Vector2.ZERO)
			for xy in pts:
				bounds = bounds.expand(xy)
			if bounds.size.x > .093 and bounds.size.y > .093:
				var mid = bounds.get_center()
				pressing = 2
				local_frame = (trans * Transform3D(Basis.IDENTITY, Vector3(mid.x, mid.y, z + depth * .5))).affine_inverse()
				panel_size = Vector3(bounds.size.x, bounds.size.y, depth)
	# A stepped perimeter catches a thin highlight along the pressed edge.
	var rim = [0., 0., .18, .68, 1., 1.31, 1.57] if fine else [0., 0., 1.]
	var cuts = [0., .81, .46, .09, 0., .14, .14] if fine else [0., .7, 0.]
	var last = []
	for j in rim.size():
		var band = []
		var height = depth - bevel * cuts[j] if j else 0.
		for p in pts:
			var q = p.move_toward(center, minf(bevel * rim[j], p.distance_to(center) * .85))
			band.append(trans * Vector3(q.x, q.y, z + height))
		for i in pts.size():
			var k = (i + 1) % pts.size()
			if j:
				quad(last[i], last[k], band[k], band[i])
			if j == rim.size() - 1:
				tri(trans * Vector3(center.x, center.y, z + height), band[i], band[k])
			if j == 0:
				tri(trans * Vector3(center.x, center.y, z), band[k], band[i])
		last = band
	crown = 0.
	if pressing >= 0:
		pressing = -1
		st.set_uv(Vector2.ZERO)


# Add a curved half-section between authored stations. Limiting the
# tangents at extrema keeps fin tips closed and avoids negative radii.
func refine(rows):
	var result = []
	for i in rows.size() - 1:
		var a = rows[i]
		var b = rows[i + 1]
		var mid = [(a[0] + b[0]) * .5]
		for k in range(1, 5):
			var slope = b[k] - a[k]
			var prev = a[k] - rows[i - 1][k] if i else slope
			var next = rows[i + 2][k] - b[k] if i + 2 < rows.size() else slope
			var m = 2. * slope * prev / (slope + prev) if slope * prev > 0 else 0.
			var n = 2. * slope * next / (slope + next) if slope * next > 0 else 0.
			mid.append(.5 * (a[k] + b[k]) + .125 * (m - n))
		result.append(a)
		result.append(mid)
	result.append(rows[-1])
	return result


# Variable-section fairing with interpolated normals. Sections go from the
# lower tip to the upper tip, with independent lateral and depth offsets.
func fairing(rows, col, n = 12):
	paint(col)
	if fine:
		rows = refine(rows)
		n += 4 if n >= 16 else 2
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
				if fine and maker >= 0:
					panel_uv(1, (i + (corner >> 1)) / float(n), 1. - float(u) / (bands.size() - 1))
				st.set_normal(normals[u][v])
				st.add_vertex(bands[u][v])
				vertices += 1
	if fine and maker >= 0:
		st.set_uv(Vector2.ZERO)
	for k in [0, bands.size() - 1]:
		var row = rows[k]
		for i in n:
			tri(trans * Vector3(row[3], row[0], row[4]), bands[k][i], bands[k][(i + 1) % n])
