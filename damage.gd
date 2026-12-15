extends RefCounted
# Per-bout journal of mesh-local wounds. The replay cursor can restore the
# exact surface and detached parts that were present on a particular tick.
const Forge = preload("res://forge.gd")
const FloorPart = preload("res://floor_part.gd")
const Y = Vector3.UP
const Z = Vector3.BACK
const COOL_TIME := 1.08
var fence_radius := preload("res://spec.gd").FENCE
var events = []
var active = {}
var cursor = 0
var triangles = {}
var random = RandomNumberGenerator.new()
var debris = []
var last_boots := PackedVector4Array()
var floor_time := 0.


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
	# Moving vanes are mounted on the shell itself. Follow the struck
	# vane as it swings without treating a cosmetic crown or torn wire
	# as fresh armor. Only build this short list on an actual impact.
	var plates = []
	for shell in parent.get_children():
		if !(shell is MeshInstance3D) or !shell.visible or shell.has_meta("tear"):
			continue
		plates.append(shell)
		for blade in shell.get_children():
			if blade.has_meta("armor_panel") and blade.visible:
				plates.append(blade)
	var direct = false
	for part in plates:
		var mesh = part.mesh
		if !triangles.has(mesh):
			triangles[mesh] = mesh.generate_triangle_mesh()
		var p = part.to_local(contact)
		# Use common endpoints even for independently scaled wrist rods.
		var ray = part.global_basis.inverse() * outward * parent.global_basis.y.length()
		var axis = ray.normalized()
		var center = mesh.get_aabb().get_center()
		var score = (part.global_basis * (p - center)).length_squared()
		if fallback.is_empty() or score < fallback.score:
			fallback = {"node": part, "point": p, "axis": axis, "score": score}
		var start = p + ray * .42
		var hit = triangles[mesh].intersect_segment(start, p - ray * .49)
		if hit:
			# A grazing fallback on another mesh must never displace a
			# real intersection along the impact ray.
			if !direct:
				best = INF
				direct = true
		elif direct:
			continue
		else:
			hit = triangles[mesh].intersect_segment(start, center)
			if !hit:
				continue
		# Compare in world units, including a telescoping wrist shaft.
		var distance = (part.global_basis * (hit.position - start)).length_squared()
		if distance < best:
			best = distance
			found = {"node": part, "point": hit.position, "axis": (axis * .31 + hit.normal).normalized()}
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
		[bot.hips, Vector3(.166 * s, 0, 0), Vector3(.48 * s, -1., 0.)]
	][zone]


func grain(axis, drag):
	var tangent = drag.slide(axis)
	if tangent.length_squared() < .001:
		tangent = (Y if absf(axis.y) < .9 else Z).cross(axis)
		tangent = tangent.rotated(axis, random.randf_range(-1., 1.))
	return tangent.normalized()


# Use the fracture's own coordinates. The cylinder of a severed pivot is
# still attached to the frame, complete with the broken pin and fasteners.
func sheared_joint(f, fine):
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


# An opened plate exposes either the copper windings of a power module
# or a hydraulic ram. Fit the mechanism below the curled sheet edges.
func internals(f, electric, fine):
	var a = Vector3(-.72, .12, -.16)
	var b = Vector3(.75, -.08, .11)
	f.rod(a, b, .114, "101927" if electric else "d8e6e9", 6)
	for i in 2:
		var k = i * .73
		f.rod(a.lerp(b, k), a.lerp(b, k + .27), .186, "26313b", 6)
		f.rod(a.lerp(b, k + .1), a.lerp(b, k + .18), .197, "9caebb", 6)
	if electric:
		for i in 5 if fine else 3:
			var k = .29 + (.09 if fine else .15) * i
			f.rod(a.lerp(b, k), a.lerp(b, k + (.06 if fine else .11)), .142, "c47740", 5)
	else:
		f.rod(a.lerp(b, .26), a.lerp(b, .36), .163, "956037", 6)


# A split has two opposing lips anchored under the skin. Their folds expose
# a bright cut edge, the dark inner liner and a loom crossing the opening.
func torn_edge(parent, p, normal, zone, rupture, paint, tangent, fine, electric, severity):
	var f = Forge.new(-1, fine)
	var size = [.097, .149, .111, .126, .099, .134][zone]
	var width = .81 if rupture else .25 + .22 * severity
	var span = size * (1. if rupture else .43 + .46 * severity)
	var gaps = []
	for i in 8:
		var x = i / 3.5 - 1.
		var profile = (1. - x * x) * random.randf_range(.8, 1.15)
		gaps.append(Vector3(x, random.randf_range(-.1, .1), profile * width))
	var axis = normal.normalized()
	var u = grain(axis, tangent)
	var basis = Basis(u, axis.cross(u), axis)
	if rupture:
		sheared_joint(f, fine)
	else:
		internals(f, electric, fine)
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
			var well = Vector3(g.x, g.y, -.38 if !rupture else -.1)
			if i:
				f.paint("090d15")
				f.quad(last[4], well, edge, last[3])
				f.paint("403c39" if i % 2 else "26313b")
				f.quad(last[0], root, rim, last[1])
				f.paint(paint if i % 3 else "47556b")
				f.quad(last[1], rim, bend, last[2])
				f.paint("d8e6e9")
				f.quad(last[2], bend, edge, last[3])
				if i in [2, 5] and (rupture or side > 0):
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
	for i in 4 if rupture else 2:
		var x = random.randf_range(-.56, -.38) + (.3 if rupture else .67) * i
		var a = Vector3(x, -width, -.07)
		var b = Vector3(x - .13, -.15, .41)
		var c = Vector3(x + .22, .21, .5)
		var d = Vector3(x + .34, width, -.12)
		var color = ["782619", "b67c22", "101927", "c47740"][i]
		if !rupture:
			# Uneven harness tension and different insulation between an
			# electrical bus and a pressure line.
			color = ["8e2a18", "b4842f"][i] if electric else ["101927", "57271b"][i]
			b.z = .38 - .18 * i
			c.z = .18 + .22 * i
			b.x += .17 * i
			c.x -= .24 * i
		if rupture:
			a = Vector3(x, -.12, .17)
			b = Vector3(x * 1.3, .11 * i, .72)
			c = b + Vector3(random.randf_range(-.54, .57), -.32, random.randf_range(.52, 1.03))
			d = c + Vector3(.13 * (i - 1), -.37, .13)
		var radius = .058 if rupture else (.047 if electric else .059)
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
		f.rod(c, d, radius * .82, "c47740" if rupture else color, 5)
		if rupture:
			for j in [-1, 1]:
				f.rod(d, d + Vector3(j * .109, -.19, .092), .023, "d88b51", 4)
		ends.append(d if rupture else c)
	var piece = f.finish(parent)
	piece.set_meta("tear", true)
	piece.set_meta("ends", ends)
	piece.transform = Transform3D(basis.scaled_local(Vector3.ONE * span), p)
	piece.visible = false
	return piece


func clearance(bounds, basis):
	var low = 0.
	var pose = Transform3D(basis, Vector3.ZERO)
	for bound in bounds:
		low = minf(low, (pose * bound[0] * bound[1]).position.y)
	return .009 - low


func detach(world, bot, zone, side, when, contact, carried, outward, impulse):
	var limb = bot.limbs[side]
	var pieces = [
		[bot.shields[0]], [bot.shields[1]], [], [limb[0], limb[1], limb[2]], [limb[2]], [limb[3], limb[4], limb[5]]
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
	var meshes_at_rest = []
	for part in pieces:
		if !part.visible:
			continue
		var copy = part.duplicate()
		group.add_child(copy)
		copy.global_transform = part.global_transform
		var meshes = [copy] if copy is MeshInstance3D else copy.get_children()
		# Include the fitted crest in the loose helmet's rotating bounds
		# and resting vertices without changing a fighter's hit volumes.
		if zone == 0 and bot.crest:
			meshes.append(copy.get_node("Crest"))
		for item in meshes:
			if item is MeshInstance3D and item.visible:
				var local = item.transform if item == copy else copy.transform * item.transform
				bounds.append([local, item.get_aabb()])
				meshes_at_rest.append(item.mesh)
	# Linear momentum follows the struck link. An off-center blow
	# contributes angular momentum about the loose assembly's center.
	var mass = preload("res://integrity.gd").loose_mass(bot.parts, zone, limb[2].visible)
	var push = -outward * minf(3.9, impulse * .21 / mass)
	var speed = carried.limit_length(3.) * .76 + push + Y * 1.14
	var torque = (contact - group.global_position).cross(push)
	var spin = (torque + Vector3(.034, -.026, .014)).normalized()
	var rate = clampf(3. + torque.length() * 6., 3., 12.)
	# Solve first floor contact once, using the rotating assembly's lowest
	# corner. A long boot and a loose gauntlet should land differently.
	var start = group.transform
	var flight = 0.
	var step = 1. / 30.
	for i in 64:
		var t = flight + step
		var bottom = clearance(bounds, Basis(spin, rate * t) * start.basis)
		if start.origin.y + t * (speed.y - 4.905 * t) <= bottom:
			step *= .5
			if step < .0005:
				break
		else:
			flight = t
	var bounce = clampf((9.81 * flight - speed.y) * (.42 - mass * .011) / 9.81, .02, .34)
	var landing = Basis(spin, rate * (flight + .22 * bounce)) * start.basis
	var rest = landing
	var roll = Vector3.ZERO
	if group.get_child_count() > 1:
		# Let the raised end of a long limb fall toward the floor. Pick
		# the lower resting face on either side of that roll, once.
		var link = group.get_child(-1).position - group.get_child(0).position
		var up = landing * link.normalized()
		if up.y < 0.:
			up = -up
		var flat = up.slide(Y).normalized()
		if flat.length_squared() < .5:
			flat = Vector3.RIGHT
		var down = Basis(Quaternion(up, flat)) * landing
		rest = down
		var height = clearance(bounds, rest)
		for i in [-1, 1, -2, 2, -3, 3]:
			var test = Basis(flat, i * PI / 8.) * down
			var h = clearance(bounds, test)
			if h < height - .009:
				rest = test
				height = h
		roll = (flat - up.slide(Y)) * link.length() * .42
	# Match the end of the analytic bounce exactly, including the lateral
	# roll and arena clamp. Floor simulation is independent of render seeks.
	var landing_pos = start.origin + speed.slide(Y) * (flight + .245 * bounce) + roll
	# A tilted mesh can sit centimetres above its lowest bounding-box
	# corner. Measure its actual vertical span once in the resting pose.
	var low := INF
	var tops := PackedFloat32Array()
	for i in bounds.size():
		var frame: Transform3D = Transform3D(rest, Vector3.ZERO) * bounds[i][0]
		var vertices: PackedVector3Array = frame * meshes_at_rest[i].surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
		var high := -INF
		for point in vertices:
			low = minf(low, point.y)
			high = maxf(high, point.y)
		tops.append(high)
	if !is_finite(low):
		group.queue_free()
		return
	landing_pos = landing_pos.slide(Y).limit_length(fence_radius - .56) + Y * (.005 - low)
	var resting = Transform3D(rest, landing_pos)
	debris.append({
		"node": group, "start": start, "speed": speed, "when": when, "bounds": bounds,
		"spin": spin, "rate": rate, "flight": flight, "bounce": bounce,
		"rest": rest, "roll": roll, "resting": resting,
		"ready": when + flight + bounce + .31, "body": FloorPart.new(bounds, resting, mass, tops, fence_radius),
		"sound": "shell" + str(bot.parts[zone] if bot.parts[zone] != bot.Spec.FLARE else 0)
	})


# Use the fixed-step joint pose, not the last rendered or replayed pose.
func advance_floor(t: float, fighters, foley = null):
	if debris.is_empty():
		return
	floor_time = t
	var boots := PackedVector4Array()
	for a in fighters:
		var root := Transform3D(Basis(Y, a.yaw).scaled(Vector3.ONE * a.height), a.pos + Y * a.air)
		for j in 2:
			if a.broken[5] == j:
				boots.append(Vector4.ZERO)
				boots.append(Vector4.ZERO)
				continue
			var foot := root * Transform3D(Basis.from_euler(a.pose[8 * j + 7]), a.pose[8 * j + 6])
			for z in [-.042, .162]:
				var p: Vector3 = foot * Vector3(0., -.012, z)
				boots.append(Vector4(p.x, p.y, p.z, .115 * a.height))
	if !last_boots.is_empty():
		for item in debris:
			if t >= item.ready:
				var body = item.body
				var hit = body.advance(t, last_boots, boots)
				if hit > 0. and foley:
					foley.emit(item.sound, body.center + body.offset,
						-23. + minf(8., hit * 2.), 1.33 - body.mass * .021)
	last_boots = boots


func coast(t: float):
	if debris.is_empty():
		return
	while floor_time + FloorPart.DT <= t:
		floor_time += FloorPart.DT
		for item in debris:
			if floor_time >= item.ready:
				item.body.advance(floor_time, PackedVector4Array(), PackedVector4Array())


func record(bot, hit, remaining, broken, when, world):
	# Interpolation can still be displaying the preceding tick when the
	# next hit arrives. Always extend the latest simulation snapshot.
	if cursor < events.size():
		seek(when)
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
	var motion = hit[12] if hit.size() > 12 else -hit[11] * 6.
	var carried = hit[13] if hit.size() > 13 else Vector3.ZERO
	var normal = (mesh.global_basis.inverse().transposed() * axis).normalized()
	var skid = motion.slide(normal)
	var tangent = grain(axis, mesh.global_basis.inverse() * skid)
	var shear = clampf(skid.length() / maxf(.01, motion.length()), 0., .96)
	var grade = clampf(1. - remaining / bot.Spec.part_health(zone, bot.parts[zone]), .04, 1.)
	var force = clampf(hit[4] / 23. + hit[8] / 810., .06, 1.)
	# Part health controls fatigue, local impulse controls how deep this
	# particular mark is. A tap on damaged armor should still be a tap.
	var severity = clampf(.45 * grade + .69 * force, .06, 1.)
	var radius = [.173, .292, .203, .204, .175, .218][zone]
	radius *= (.34 + .36 * grade + .46 * force) * (1. + shear * .38)
	var mat = bot.finish_material.duplicate()
	mat.set_shader_parameter("dent", Vector4(point.x, point.y, point.z, radius))
	mat.set_shader_parameter("axis_grade", Vector4(axis.x, axis.y, axis.z, severity))
	mat.set_shader_parameter("shear", Vector4(tangent.x, tangent.y, tangent.z, shear))
	var previous = active.get(mesh)
	var deepest_event = null
	if previous:
		previous.material.set_shader_parameter("flash", Vector4.ZERO)
		var old = previous.material
		mat.set_shader_parameter("prior_dent", old.get_shader_parameter("dent"))
		mat.set_shader_parameter("prior_axis", old.get_shader_parameter("axis_grade"))
		mat.set_shader_parameter("prior_shear", old.get_shader_parameter("shear"))
		# Keep the stronger of the two older scars, without retaining an
		# unbounded list of shader uniforms for a long combination.
		if previous.previous:
			var keep = "prior_"
			var deepest = old.get_shader_parameter("deep_axis")
			if deepest != null and deepest.w > old.get_shader_parameter("prior_axis").w:
				keep = "deep_"
			deepest_event = previous.deepest if keep == "deep_" else previous.previous
			for field in ["dent", "axis", "shear"]:
				mat.set_shader_parameter("deep_" + field, old.get_shader_parameter(keep + field))
	var electric = zone in [0, 2, 4] or hit[7] == 1
	var tip = null
	var contact = mesh.to_global(point)
	if broken:
		var joint = socket(bot, zone, side)
		var along = joint[0].global_basis.inverse() * motion
		tip = torn_edge(joint[0], joint[1], joint[2], zone, true, bot.paint, along, bot.fine, electric, severity)
		# The loose copy inherits the last dent. Earlier replay materials
		# remain untouched when we switch back to the attached version.
		mesh.material_override = mat
		detach(world, bot, zone, side, when, contact, carried, hit[11], hit[8])
	elif grade > .53 and remaining > 0. and force > .28:
		tip = torn_edge(mesh, point, axis, zone, false, bot.paint, tangent, bot.fine, electric, severity)
	if tip:
		bot.caster_parts.clear()
	# Retain a second, spatially separate split. An unrelated glancing
	# contact on the same batched shell must not repair an open seam.
	var splits = previous.splits.duplicate() if previous else []
	var retired = []
	if tip and !broken:
		for old_tip in splits.duplicate():
			if old_tip.position.distance_to(point) < .108:
				retired.append(old_tip)
				splits.erase(old_tip)
		if splits.size() >= 2:
			retired.append(splits.pop_front())
		splits.append(tip)
	var entry = {
		"splits": splits, "retired": retired, "deepest": deepest_event,
		"node": mesh, "material": mat, "point": point, "axis": axis, "grade": grade,
		"tear": tip, "broken": broken, "when": when, "zone": zone, "previous": previous,
		"contact": contact, "normal": normal, "power": hit[4], "source": bot, "side": side,
		"skid": skid.limit_length(9.), "force": force, "charged": hit[7] == 1,
		"electric": electric, "radius": radius, "shear": shear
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
			for retired in e.retired:
				retired.visible = true
		else:
			active.erase(e.node)
			e.node.material_override = e.source.finish_material
	while cursor < events.size() and events[cursor].when <= t:
		var e = events[cursor]
		for retired in e.retired:
			retired.visible = false
		active[e.node] = e
		e.node.material_override = e.material
		if e.tear:
			e.tear.visible = true
		cursor += 1
	for entry in active.values():
		var heat = maxf(0., 1. - (t - entry.when) / COOL_TIME) * entry.force
		if heat != entry.get("heat", -1.):
			entry.heat = heat
			entry.material.set_shader_parameter("residual_heat", heat)
			# A second hit does not quench the last one. Compute the heat
			# of the two retained dents from the same clock in either
			# replay direction. Once the newest is cold all three are.
			if entry.previous:
				var prior = entry.previous
				var older = Vector2(maxf(0., 1. - (t - prior.when) / COOL_TIME) * prior.force, 0.)
				if entry.deepest:
					var deep = entry.deepest
					older.y = maxf(0., 1. - (t - deep.when) / COOL_TIME) * deep.force
				entry.material.set_shader_parameter("older_heat", older)
	for item in debris:
		var age = t - item.when
		var obj = item.node
		obj.visible = age >= 0.
		if age < 0.:
			continue
		var start = item.start
		var flight = item.flight
		var span = item.bounce
		if t >= item.ready:
			var floor_pose = item.body.pose(item.resting, t)
			if obj.transform != floor_pose:
				obj.transform = floor_pose
			continue
		var settle = smoothstep(0., .31, age - flight - span)
		var dt = minf(age, flight)
		var rebound = clampf(age - flight, 0., span)
		# Friction slows both slide and spin during the first bounce. The
		# closed form is independent of playback direction and frame rate.
		var slide = rebound * (1. - .5 * rebound / span)
		var basis = Basis(item.spin, (dt + slide * .44) * item.rate) * start.basis
		var pos = start.origin + item.speed * dt - Y * 4.905 * dt * dt
		pos += item.speed.slide(Y) * slide * .49
		if settle > 0.:
			basis = basis.slerp(item.rest, settle)
			pos += item.roll * settle
		var bottom = clearance(item.bounds, basis)
		if settle > 0.:
			bottom = lerpf(bottom, item.resting.origin.y, settle)
		pos.y = maxf(bottom, pos.y) if age < flight else bottom + 4.905 * rebound * (span - rebound)
		obj.transform = Transform3D(basis, pos.slide(Y).limit_length(fence_radius - .56) + Y * pos.y)


func illuminate(flash, color):
	for e in active.values():
		e.material.set_shader_parameter("flash", flash)
		e.material.set_shader_parameter("flash_color", color)
