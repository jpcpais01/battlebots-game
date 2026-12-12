extends RefCounted
# Per-bout journal of mesh-local wounds. The replay cursor can restore the
# exact surface and detached parts that were present on a particular tick.
const Forge = preload("res://forge.gd")
const Y = Vector3.UP
const Z = Vector3.BACK
var events = []
var active = {}
var cursor = 0
var triangles = {}
var random = RandomNumberGenerator.new()
var debris = []


func _init():
	random.seed = 183469


func attachment(bot, volume):
	if volume < 3:
		return [bot.head, bot.chest, bot.core][volume]
	var side = int((volume - 3) / 9)
	var bone = [-1, 0, 1, 1, 2, 3, 4, 4, 5][(volume - 3) % 9]
	if bone < 0:
		return bot.chest
	if bone == 2 and !bot.limbs[side][2].visible:
		bone = 1
	return bot.limbs[side][bone]


func trace(parent, contact, outward):
	# A broad-phase sphere can be slightly outside a bevel. Trace into the
	# actual assembly, then toward its center if the strike grazed an edge.
	var best = INF
	var found = {}
	var fallback = {}
	for part in parent.get_children():
		if !(part is MeshInstance3D) or !part.visible or part.has_meta("tear"):
			continue
		var mesh = part.mesh
		if !triangles.has(mesh):
			triangles[mesh] = mesh.generate_triangle_mesh()
		var p = part.to_local(contact)
		var axis = (part.global_basis.inverse() * outward).normalized()
		var center = mesh.get_aabb().get_center()
		var score = p.distance_squared_to(center)
		if fallback.is_empty() or score < fallback.score:
			fallback = {"node": part, "point": p, "axis": axis, "score": score}
		var start = p + axis * .42
		var hit = triangles[mesh].intersect_segment(start, p - axis * .49)
		if !hit:
			hit = triangles[mesh].intersect_segment(start, center)
		if !hit:
			continue
		var distance = hit.position.distance_squared_to(p)
		if distance < best:
			best = distance
			found = {"node": part, "point": hit.position, "axis": (axis + hit.normal).normalized()}
	return found if found else fallback


func socket(bot, zone, side):
	var limb = bot.limbs[side]
	var s = 2 * side - 1
	return [
		[bot.head, Vector3(0, .026, .162), Z],
		[bot.chest, Vector3(.107 * s, .347, .176), Vector3(.42 * s, .1, 1.)],
		[bot.core, Vector3(.13 * s, .254, .096), Vector3(.9 * s, .14, .67)],
		[
			bot.chest,
			Vector3((bot.Spec.span[bot.parts[1]] - .025) * s, bot.Spec.socket_y[bot.parts[1]], 0),
			Vector3(s, -.31, .11)
		],
		[limb[1], Vector3(0, -.466, 0), Vector3.DOWN],
		[limb[3], Vector3(0, -.472, 0), Vector3.DOWN]
	][zone]


func torn_edge(parent, p, normal, zone, rupture, paint):
	var f = Forge.new()
	var size = [.078, .115, .072, .089, .062, .083][zone] * (1. if rupture else .65)
	var count = 10
	var corners = []
	for i in count:
		var theta = i * TAU / count
		corners.append(Vector3(cos(theta), sin(theta), 0) * size * random.randf_range(.79, 1.18))
	for i in count:
		var a = corners[i]
		var b = corners[(i + 1) % count]
		var tip = (a + b) * random.randf_range(.26, .64) + Z * size * random.randf_range(.26, .89)
		f.paint("080a10")
		f.tri(a, b, Z * .006)
		if i % 4 == 0:
			continue
		f.paint(paint if i % 3 else "47556b")
		f.tri(a, b, tip)
		f.paint("c2d2db")
		f.quad(tip, a, a + Z * .007, tip + Z * .007)
		f.paint("512c1d")
		f.tri(tip, b, b * .57 + Z * .011)
	# Braided cable ends sit inside the curled lip of the panel.
	for i in 5 if rupture else 3:
		var a = corners[(i * 3) % count] * .52
		var b = a + Z * size * random.randf_range(.64, 1.11)
		var c = b + Vector3(random.randf_range(-.8, .8), random.randf_range(-.9, .65), .74) * size
		var d = c + Vector3(random.randf_range(-.47, .47), -.48, .41) * size
		var insulation = ["161c2b", "f39d23", "a62e17", "233a58", "090d16"][i]
		f.rod(a, b, size * .125, insulation, 6)
		f.rod(b, c, size * .111, insulation, 6)
		f.rod(c, d, size * .057, "e19658", 5)
		f.rod(d, d + Z * .009, size * .066, "ffba57", 5, true)
	var piece = f.finish(parent)
	piece.set_meta("tear", true)
	piece.transform = Transform3D(Basis(Quaternion(Z, normal.normalized())), p)
	piece.visible = false
	return piece


func detach(world, bot, zone, side, when):
	var limb = bot.limbs[side]
	var pieces = [
		[bot.shields[0]], [bot.shields[1]], [], [limb[0], limb[1], limb[2]], [limb[2]], [limb[4], limb[5]]
	][zone]
	if pieces.is_empty():
		return
	var group = Node3D.new()
	world.add_child(group)
	group.global_position = pieces[0].global_position.lerp(pieces.back().global_position, .5)
	if zone == 1:
		group.global_position += bot.chest.global_basis * Vector3(0, .35, .08)
	group.visible = false
	var bounds = []
	for part in pieces:
		if !part.visible:
			continue
		var copy = part.duplicate()
		group.add_child(copy)
		copy.global_transform = part.global_transform
		var meshes = [copy] if copy is MeshInstance3D else copy.get_children()
		for item in meshes:
			if item is MeshInstance3D and item.visible:
				bounds.append(
					(
						item.transform * item.get_aabb()
						if item == copy
						else copy.transform * item.transform * item.get_aabb()
					)
				)
	var speed = Vector3(random.randf_range(-1.6, 1.6), 2.3, random.randf_range(-1.6, 1.6))
	var spin = Vector3(random.randf_range(-1., 1.), .3, random.randf_range(-1., 1.)).normalized()
	debris.append([group, group.transform, speed, when, bounds, spin])


func record(bot, hit, remaining, broken, when, world):
	var zone = hit[3]
	var volume = hit[10]
	var side = int(volume >= 12)
	var part = attachment(bot, volume)
	var target = trace(part, hit[6], hit[11])
	if target.is_empty():
		return
	var mesh = target.node
	var point = target.point
	var axis = target.axis
	var grade = clampf(1. - remaining / bot.Spec.part_health(zone, bot.parts[zone]), .04, 1.)
	var radius = (
		[.214, .272, .187, .178, .161, .192][zone] * (.38 + .41 * grade + .21 * minf(1., hit[4] / 14.))
	)
	var mat = Forge.alloy.duplicate()
	mat.set_shader_parameter("dent", Vector4(point.x, point.y, point.z, radius))
	mat.set_shader_parameter("axis_grade", Vector4(axis.x, axis.y, axis.z, grade))
	var previous = active.get(mesh)
	if previous:
		previous.material.set_shader_parameter("flash", Vector4.ZERO)
		mat.set_shader_parameter("prior_dent", previous.material.get_shader_parameter("dent"))
		mat.set_shader_parameter("prior_axis", previous.material.get_shader_parameter("axis_grade"))
	var tip = null
	if broken:
		var joint = socket(bot, zone, side)
		tip = torn_edge(joint[0], joint[1], joint[2], zone, true, bot.paint)
		detach(world, bot, zone, side, when)
	elif grade > .53 and remaining > 0.:
		tip = torn_edge(mesh, point, axis, zone, false, bot.paint)
	var entry = {
		"node": mesh,
		"material": mat,
		"point": point,
		"axis": axis,
		"grade": grade,
		"tear": tip,
		"broken": broken,
		"when": when,
		"zone": zone,
		"previous": previous,
		"contact": hit[6],
		"normal": hit[11],
		"power": hit[4],
		"source": bot,
		"side": side
	}
	events.append(entry)
	seek(when)


func seek(t):
	while cursor > 0 and events[cursor - 1].when > t:
		cursor -= 1
		var e = events[cursor]
		if e.tear:
			e.tear.visible = false
		if e.previous:
			active[e.node] = e.previous
			e.node.material_override = e.previous.material
			if e.previous.tear:
				e.previous.tear.visible = true
		else:
			active.erase(e.node)
			e.node.material_override = Forge.alloy
	while cursor < events.size() and events[cursor].when <= t:
		var e = events[cursor]
		if e.previous and e.previous.tear and !e.previous.broken:
			e.previous.tear.visible = false
		active[e.node] = e
		e.node.material_override = e.material
		if e.tear:
			e.tear.visible = true
		cursor += 1
	for entry in active.values():
		var heat = maxf(0., 1. - (t - entry.when) / 1.29) * entry.grade
		if heat != entry.get("heat", -1.):
			entry.heat = heat
			entry.material.set_shader_parameter("residual_heat", heat)
	for item in debris:
		var age = t - item[3]
		var obj = item[0]
		obj.visible = age >= 0.
		if age < 0.:
			continue
		var start = item[1]
		var flight = (item[2].y + sqrt(item[2].y * item[2].y + 19.62 * maxf(0., start.origin.y - .12))) / 9.81
		var dt = minf(age, flight)
		var rebound = clampf(age - flight, 0., .28)
		var pos = start.origin + item[2] * dt - Y * 4.905 * dt * dt
		pos += item[2].slide(Y) * rebound * .37 + Y * rebound * (1.3734 - 4.905 * rebound)
		var rotate = Transform3D(Basis(item[5], dt * 6.4 + rebound * 2.) * start.basis, Vector3.ZERO)
		var floor_y = 0.
		for bound in item[4]:
			floor_y = maxf(floor_y, -(rotate * bound).position.y)
		pos.y = maxf(floor_y + .01, pos.y + (floor_y - .12) * smoothstep(flight * .68, flight, dt))
		rotate.origin = pos.slide(Y).limit_length(4.29) + Y * pos.y
		obj.transform = rotate


func illuminate(flash, color):
	for e in active.values():
		e.material.set_shader_parameter("flash", flash)
		e.material.set_shader_parameter("flash_color", color)
