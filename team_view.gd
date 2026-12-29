extends Node3D
# A stable side of the broadcast line, with a higher angle when silhouettes
# bunch together. The phone owns the entire camera transform in AR.
const INKS = ["46e4ff", "ff783d", "649cff", "ffbc53"]
var marks = []
var aim = Vector3.ZERO
var distance := 0.
var bearing := -.59
var goal := -.59
var elevation := .42
var scan := 0.
var pan_speed := 0.
var lift := 0.
var crowding := 0.
var previous_fit := 0.
var widening := 0.
var roots: Array[Vector3] = []
var heads: Array[Vector3] = []
var leads: Array[Vector3] = []
var live_angle := 0.
var replay := false
var falls = [[], [], [], []]
var dropped_by = [-1, -1, -1, -1]
var focus_mask := 0


func focus(victim):
	# A count can outlive several changes of target. Use the actual pair
	# from contact, even when another exchange happened during the count.
	var striker = dropped_by[victim]
	focus_mask = (1 << victim) | (1 << striker) if striker >= 0 else 0


func featured(i):
	return !replay or !focus_mask or (focus_mask & (1 << i)) != 0


func remember(team, history):
	# A count lasts longer than the rolling history. Keep just the references
	# around each knockdown until we know which one decided the bout.
	for i in 4:
		var timer = team.counts[i]
		if !timer:
			if !falls[i].is_empty():
				falls[i] = []
		elif timer.elapsed >= .53 and timer.number == 0 and falls[i].is_empty():
			falls[i] = history.duplicate()


func _init():
	var mesh = PlaneMesh.new()
	mesh.size = Vector2(1.46, 1.46)
	for i in 4:
		var ring = MeshInstance3D.new()
		ring.mesh = mesh
		ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var material = ShaderMaterial.new()
		material.shader = preload("res://corner.gdshader")
		material.set_shader_parameter("tint", Color(INKS[i]))
		material.set_shader_parameter("partner", i >= 2)
		ring.material_override = material
		add_child(ring)
		marks.append(ring)


func label_bots(bots, frame):
	for i in 4:
		var root = bots[i].position
		marks[i].position = Vector3(root.x, .024, root.z)
		marks[i].visible = frame[i][9] >= 0


# Score the action now and a short time ahead. A cluster stretched along
# the lens axis needs a different bearing, even if a steep pitch would
# technically leave a gap between the four projected helmets.
func overlap(b, angle, lead):
	var axis = Vector3(cos(angle), 0., -sin(angle))
	var depth = Vector3(-axis.z, 0., axis.x)
	var penalty = 0.
	var slope = .67 if !replay else .5
	for i in 3:
		if b.display[i][9] < 0:
			continue
		for j in range(i + 1, 4):
			if b.display[j][9] < 0 or (!featured(i) and !featured(j)):
				continue
			var shift = (leads[i] - leads[j]) * lead
			var delta = roots[i] - roots[j] + shift
			var gap = Vector2(delta.dot(axis), delta.dot(depth) * .225).length()
			var cost = maxf(0., 1.26 - gap)
			if replay and featured(i) and featured(j):
				cost *= 2.2
			penalty += cost * cost
			# Check the actual helmets. A short frame can disappear behind
			# a raised shoulder even when the boots are well separated.
			var ahead = delta.dot(depth) > 0.
			var near_head = i if ahead else j
			var far_head = j if ahead else i
			if !featured(far_head):
				continue
			var behind = heads[far_head] - heads[near_head] + (-shift if ahead else shift)
			var y = behind.y - behind.dot(depth) * slope
			var x = behind.dot(axis)
			var dy = maxf(y, maxf(0., -1.08 - y))
			penalty += 2.9 * pow(maxf(0., .94 - sqrt(x*x + dy*dy)), 2.)
	return penalty


func steer(b, dt, reset, resume):
	scan -= dt
	if scan <= 0. or reset:
		scan = .21
		roots.clear()
		heads.clear()
		leads.clear()
		# A replay can open before the fighters have approached. Choose
		# an angle that is clear at contact too, without reading live AI.
		var sample = []
		if replay and !b.highlight.is_empty():
			var index = maxi(int(b.slow) + 10, int(.59 * b.highlight.size()))
			sample = b.highlight[mini(index, b.highlight.size() - 1)][0]
		for i in 4:
			roots.append(b.bots[i].position)
			heads.append(b.bots[i].head.global_position)
			if replay:
				leads.append(Vector3.ZERO if sample.is_empty() else (sample[i][0] - roots[i]) / .29)
			else:
				leads.append(b.sim.fighters[i].vel.limit_length(2.6))
		var best = INF
		var choice = goal
		var current = bearing + pan_speed * .15
		# Search locally on either side of the current lens. Preserve
		# continuity through the old +/-72 degree bearing limit.
		for j in range(-7, 8):
			var angle = current + j * .21
			var cost = overlap(b, angle, 0.)
			cost = lerpf(cost, overlap(b, angle, .29), .73 if replay else .46)
			cost += .34 * absf(angle - current)
			if !reset:
				cost += .73 * overlap(b, lerpf(bearing, angle, .5), .21)
				cost += .23 * absf(angle - goal)
			if cost < best:
				best = cost
				choice = angle
		goal = choice
		crowding = smoothstep(.03, .62, overlap(b, bearing, 0.))
	if reset:
		if !resume:
			bearing = goal
		pan_speed = 0.
		crowding = smoothstep(.03, .62, overlap(b, bearing, 0.))
	else:
		var limit = .26 if replay else .65
		var speed = clampf((goal - bearing) * 3.4, -limit, limit)
		pan_speed = move_toward(pan_speed, speed, dt * 3.1)
		bearing += pan_speed * dt
	var pitch = (.4 if replay else .5) + crowding * .355 + .16 * smoothstep(.0, 1.84, b.delay)
	elevation = lerpf(elevation, pitch, 1. if reset else 1. - exp(-dt * 4.7))


func compose(b, dt):
	var cam = b.cam
	var reset = distance == 0. or dt == 0. or replay != (b.slow >= 0.)
	var resume = replay and b.slow < 0.
	if resume:
		bearing = live_angle
		pan_speed = 0.
	elif !replay and b.slow >= 0.:
		live_angle = bearing
	replay = b.slow >= 0.
	steer(b, dt, reset, resume)
	var axis = Vector3(cos(bearing), 0., -sin(bearing))
	var back = Vector3(sin(bearing)*cos(elevation), sin(elevation), cos(bearing)*cos(elevation))
	var up = back.cross(axis)
	var center = Vector3.ZERO
	var weight = 0.
	for i in 4:
		if b.display[i][9] < 0 or !featured(i):
			continue
		center += b.bots[i].position
		if !replay:
			center += b.sim.fighters[i].vel.limit_length(2.8) * .115
		weight += 1.
	center = center / maxf(1., weight) + Vector3.UP * 1.18
	aim = aim.lerp(center, 1. if reset else 1. - exp(-dt * 5.))
	cam.fov = 37.
	var size = cam.get_viewport().get_visible_rect().size
	var vertical = tan(deg_to_rad(cam.fov * .5))
	var horizontal = vertical * size.x / maxf(1.,size.y) * .93
	vertical *= 1. - 2. * b.frame_margin
	var fit = 5.05 if replay else 5.6
	var anticipated = fit
	var roof = up + vertical * back
	var floor_plane = -up + vertical * back
	var high = -INF
	var low = -INF
	var future_high = -INF
	var future_low = -INF
	for i in 4:
		if b.display[i][9] < 0 or !featured(i):
			continue
		var bot = b.bots[i]
		var offset = bot.position - aim
		var top = b.crown(bot, b.helmets[i], roof) - aim.dot(roof)
		var base = b.lower_edge(bot, floor_plane) - aim.dot(floor_plane)
		high = maxf(high, top)
		low = maxf(low, base)
		var wide = offset.dot(back) + (absf(offset.dot(axis)) + .93) / horizontal
		fit = maxf(fit, wide)
		# Predict the leading edge of each silhouette. Avoid chasing the
		# precise upper body bob when space opens up on the other side.
		var lead = Vector3.ZERO if replay else b.sim.fighters[i].vel.limit_length(4.) * .21
		var projected = offset + lead
		var edge = projected.dot(back) + (absf(projected.dot(axis)) + .93) / horizontal
		anticipated = maxf(anticipated, edge)
		future_high = maxf(future_high, top + lead.dot(roof))
		future_low = maxf(future_low, base + lead.dot(floor_plane))
	if weight > 0.:
		fit = maxf(fit, (high + low) * .5 / vertical)
		anticipated = maxf(anticipated, (future_high + future_low) * .5 / vertical)
	fit += b.delay * .68
	# A boot sliding out in a knockdown can cross the edge before the
	# chassis itself has moved. Measure screen expansion from the actual
	# silhouette. Use a little of the inner margin during a fast catch.
	if reset:
		widening = 0.
	else:
		var expansion = clampf((fit - previous_fit) / dt, -8., 8.)
		widening = lerpf(widening, expansion, 1. - exp(-dt * 13.))
	previous_fit = fit
	var target = maxf(fit + .17 * maxf(0., widening), anticipated)
	var rate = 9. if target > distance else 2.15
	var comfort = maxf(fit - .43, minf(fit, distance + 6.1 * dt))
	distance = maxf(comfort, lerpf(distance, target, 1. if reset else 1. - exp(-dt * rate)))
	if weight > 0.:
		# First use any spare headroom for the approaching boot. Only
		# retreat if a lift cannot fit both edges without hiding the head.
		var goal_lift = (high - low) * .5
		lift = lerpf(lift, goal_lift, 1. if reset else 1. - exp(-dt * 5.))
		var slack = maxf((high + low) * .5, distance * vertical)
		lift = clampf(lift, high - slack, slack - low)
	cam.position = aim + up * lift + back * distance
	cam.look_at(aim + up * lift)
	b.venue.sight(cam, b.stand_response, b.render_time - b.delay + b.decision_time, distance)
