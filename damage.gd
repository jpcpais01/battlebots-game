extends RefCounted
# Per-bout journal of mesh-local wounds. The replay cursor can restore the
# exact surface and detached parts that were present on a particular tick.
const Harness = preload("res://harness.gd")
const FloorPart = preload("res://floor_part.gd")
const Fracture = preload("res://fracture.gd")
const Y = Vector3.UP
const Z = Vector3.BACK
const COOL_TIME := 1.08
const FLAME_TIME := 3.34
const PUFF_STEP := .052
const VENT_TIME := 9.
enum { PRESS, ARC, BURN, CUT }
var fence_radius := preload("res://spec.gd").FENCE
var events = []
var active = {}
var cursor = 0
var triangles = {}
var random = RandomNumberGenerator.new()
var debris = []
var last_boots := PackedVector4Array()
var floor_time := 0.
var vents := []
var leads := []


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


func begin_vent(e: Dictionary, mount: Node3D, index: int, velocity: Vector3):
	var frame: Transform3D = e.tear.global_transform
	e.mount = mount
	e.offset = mount.global_transform.affine_inverse() * frame
	e.fighter = index
	e.vent_period = 1.81 if e.broken else 2.51
	e.vent_open = .74 if e.broken else .48
	e.slot = 1
	e.vent_time = e.when
	e.last_frame = frame
	e.nozzles = {0: frame}
	e.cables = Harness.new(e.tear, e.when, velocity) if e.broken else null
	if e.cables:
		leads.append(e.cables)
	vents.append(e)


func advance_wounds(t: float, fighters: Array):
	# Save the pose at each release time, even if an entire burst is
	# crossed between frames. A replay only reads these launch poses.
	for j in range(vents.size() - 1, -1, -1):
		var e = vents[j]
		if !e.cables and (t - e.when >= VENT_TIME or e.tear.has_meta(&"sealed")):
			vents.remove_at(j)
			continue
		if t <= e.vent_time:
			continue
		var a = fighters[e.fighter]
		if e.zone == 4 and a.broken[3] == e.side:
			# A lost forearm can carry an already-broken wrist away.
			vents.remove_at(j)
			continue
		var root := Transform3D(Basis(Y, a.yaw).scaled(Vector3.ONE * a.height), a.pos + Y * a.air)
		var frame: Transform3D = root * e.source.mount_frame(e.mount, a.pose, e.side) * e.offset
		if e.cables:
			e.cables.advance(frame)
		while t - e.when < VENT_TIME:
			var fire_time: float = e.when + floori(e.slot / 32.) * e.vent_period + (e.slot % 32) * PUFF_STEP
			if fire_time > t:
				break
			var u: float = (fire_time - e.vent_time) / (t - e.vent_time)
			e.nozzles[e.slot] = e.last_frame.interpolate_with(frame, clampf(u, 0., 1.))
			e.slot += 1
			if (e.slot % 32) * PUFF_STEP > e.vent_open:
				e.slot += 32 - e.slot % 32
		e.vent_time = t
		e.last_frame = frame


func record(bot, hit, remaining, broken, when, world, index: int):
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
	var process := PRESS
	if hit[7] == 1:
		process = ARC
	elif hit[7] == bot.Spec.FLARE_FX:
		process = BURN
		# Convective heating rises across the coating. The flame
		# transfers heat without pressing the plate inwards.
		tangent = grain(axis, mesh.global_basis.inverse() * Y)
		shear = .132
	elif hit[7] in [9, 11]:
		process = CUT
		shear = maxf(.54, shear)
	var radius = [.173, .292, .203, .204, .175, .218][zone]
	radius *= (.39 + .27 * grade + .432 * force) * (1. + shear * .34)
	if process == BURN:
		radius = [.218, .368, .237, .271, .23, .262][zone] * (.87 + .44 * force)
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
	mat.set_shader_parameter("scar_modes", Vector3(process, previous.process if previous else PRESS,
			deepest_event.process if deepest_event else PRESS))
	var electric = zone in [0, 2, 4] or hit[7] == 1
	var tip = null
	var mount = part
	var contact = mesh.to_global(point)
	if broken:
		var joint = socket(bot, zone, side)
		mount = joint[0]
		var along = joint[0].global_basis.inverse() * motion
		var axle = joint[2].normalized()
		tip = Harness.build(joint[0], joint[1], axle, zone, bot.paint, grain(axle, along), bot.fine, random)
		# The loose copy inherits the last dent. Earlier replay materials
		# remain untouched when we switch back to the attached version.
		mesh.material_override = mat
		detach(world, bot, zone, side, when, contact, carried, hit[11], hit[8])
	elif grade > .53 and remaining > 0. and force > .28 and process != BURN:
		tip = Fracture.new().build(mesh, triangles[mesh.mesh], mat, point, axis,
				tangent, zone, bot, electric, severity, random)
	if tip:
		bot.caster_parts.clear()
	# Retain a second, spatially separate split. An unrelated glancing
	# contact on the same batched shell must not repair an open seam.
	var splits = previous.splits.duplicate() if previous else []
	var retired = []
	if tip and !broken:
		for old_tip in splits.duplicate():
			if old_tip.get_meta("origin").distance_to(point) < .108:
				retired.append(old_tip)
				splits.erase(old_tip)
		if splits.size() >= 2:
			retired.append(splits.pop_front())
		splits.append(tip)
	if !splits.is_empty():
		Fracture.open_shell(mat, splits)
	for expired in retired:
		# Only the simulation timeline owns emission. Display visibility
		# can still lag a tick behind or be rewound for a replay.
		expired.set_meta(&"sealed", true)
	var entry = {
		"splits": splits, "retired": retired, "deepest": deepest_event,
		"node": mesh, "material": mat, "point": point, "axis": axis, "grade": grade,
		"tear": tip, "broken": broken, "when": when, "zone": zone, "previous": previous,
		"contact": contact, "normal": normal, "power": hit[4], "source": bot, "side": side,
		"skid": skid.limit_length(9.), "force": force, "charged": hit[7] == 1,
		"electric": electric, "radius": radius, "shear": shear, "process": process,
		"cool_time": FLAME_TIME if process == BURN else COOL_TIME,
		"start_heat": minf(1., .69 + force) if process == BURN else force
	}
	events.append(entry)
	if tip:
		begin_vent(entry, mount, index, carried.limit_length(3.) + motion.limit_length(6.) * .16)
	seek(when)


func temperature(entry: Dictionary, t: float) -> float:
	return maxf(0., 1. - (t - entry.when) / entry.cool_time) * entry.start_heat


func seek(t):
	for cable in leads:
		cable.display(t)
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
		# Allow a burned panel to keep cooling behind a newer cold
		# scrape in either direction of the replay cursor.
		if entry.get("cold", false) and t - entry.when >= FLAME_TIME:
			continue
		var heat = temperature(entry, t)
		if heat != entry.get("heat", -1.):
			entry.heat = heat
			entry.material.set_shader_parameter("residual_heat", heat)
		entry.cold = heat == 0.
		if entry.previous:
			var older := Vector2(temperature(entry.previous, t), 0.)
			if entry.deepest:
				older.y = temperature(entry.deepest, t)
			entry.cold = entry.cold and older == Vector2.ZERO
			if entry.get("older") != older:
				entry.older = older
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
