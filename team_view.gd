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


func overlap(b, angle, pitch):
	var axis = Vector3(cos(angle), 0., -sin(angle))
	var depth = Vector3(sin(angle), 0., cos(angle))
	var penalty = 0.
	for i in 3:
		if b.display[i][9] < 0:
			continue
		for j in range(i + 1, 4):
			if b.display[j][9] < 0:
				continue
			var delta = b.bots[i].position - b.bots[j].position
			if !replay:
				delta += (b.sim.fighters[i].vel - b.sim.fighters[j].vel).limit_length(2.6) * .31
			var gap = Vector2(delta.dot(axis), delta.dot(depth) * sin(pitch) * .49).length()
			# Keep the action side-on and look around third-party silhouettes.
			var both = featured(i) and featured(j)
			if both or featured(i) or featured(j):
				penalty += pow(maxf(0., 1.18 - gap), 2.) * (2.6 if both and replay else 1.)
	return penalty


func compose(b, dt):
	var cam = b.cam
	var reset = distance == 0. or dt == 0. or replay != (b.slow >= 0.)
	replay = b.slow >= 0.
	scan -= dt
	if scan <= 0. or reset:
		scan = .27
		var best = INF
		for j in range(-6, 7):
			var angle = j * .21
			var cost = overlap(b, angle, elevation) + .28 * absf(angle - bearing)
			if cost < best:
				best = cost
				goal = angle
	if reset:
		bearing = goal
	else:
		bearing = move_toward(bearing, goal, dt * (.27 if replay else .62))
	var rise = smoothstep(.03, .57, overlap(b, bearing, .32))
	var pitch = (.31 if replay else .38) + rise * .38 + .16 * smoothstep(.0, 1.84, b.delay)
	elevation = lerpf(elevation, pitch, 1. if reset else 1. - exp(-dt * 4.7))
	var axis = Vector3(cos(bearing), 0., -sin(bearing))
	var back = Vector3(sin(bearing)*cos(elevation), sin(elevation), cos(bearing)*cos(elevation))
	var up = back.cross(axis)
	var center = Vector3.ZERO
	var weight = 0.
	for i in 4:
		if b.display[i][9] < 0:
			continue
		if !featured(i):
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
	for i in 4:
		if b.display[i][9] < 0:
			continue
		if !featured(i):
			continue
		var bot = b.bots[i]
		var offset = bot.position - aim
		var crown = bot.head.global_position - aim
		var high = crown.dot(back) + (crown.dot(up) + .33) / vertical
		var low = offset.dot(back) + (.16 - offset.dot(up)) / vertical
		var wide = offset.dot(back) + (absf(offset.dot(axis)) + .93) / horizontal
		fit = maxf(fit, maxf(wide, maxf(high, low)))
		# Ease out ahead of a running fighter. Keep current bounds as a hard
		# minimum for launches and throws; close back in more gradually.
		if !replay:
			var lead = b.sim.fighters[i].vel.limit_length(4.) * .21
			var projected = offset + lead
			var edge = projected.dot(back) + (absf(projected.dot(axis)) + .93) / horizontal
			var lift = lead.dot(up) / vertical
			anticipated = maxf(anticipated, maxf(edge, maxf(high + lift, low - lift) + lead.dot(back)))
	fit += b.delay * .68
	var target = maxf(fit, anticipated)
	var rate = 6.4 if target > distance else 2.15
	distance = maxf(fit, lerpf(distance, target, 1. if reset else 1. - exp(-dt * rate)))
	cam.position = aim + back * distance
	cam.look_at(aim)
	b.venue.sight(cam, b.stand_response, b.render_time - b.delay + b.decision_time)
