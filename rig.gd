extends RefCounted
# In fighter space, +Z is forward. Each step solves one skeleton that is shared
# by the visible assemblies, collision shapes and replay recorder.
const Spec = preload("res://spec.gd")
const V = Vector3.ZERO
const Y = Vector3.UP
const Z = Vector3.BACK
const X = Vector3.RIGHT


static func joint(a: Vector3, b: Vector3, hint: Vector3, len: float) -> Vector3:
	var d = b - a
	var pole = hint.slide(d.normalized()).normalized()
	var p = (a + b) * .5 + pole * sqrt(maxf(.001, len * len - d.length_squared() * .25))
	p.y = maxf(.168, p.y)
	return p


static func plant(a, dt):
	# A foot stays in world space while bearing weight. Step the trailing
	# foot toward a predicted landing point, keeping the other one planted.
	var rot = Basis(Y, a.yaw)
	var targets = []
	var speed = a.vel.length()
	for j in 2:
		var s = 2 * j - 1
		var legs = a.kit[5]
		var goal = (
			a.pos
			+ (
				rot
				* Vector3([.31, .246, .396, .238][legs] * s, .125, -[.32, .37, .229, .406][legs] * s)
				* a.height
			)
		)
		if a.parts[5] <= 0:
			goal = a.pos + rot * Vector3(.186 * s, .125, .02) * a.height
		goal += a.vel.limit_length(1.9) * .113
		goal.y = .125 * a.height
		targets.append(goal)
	if a.feet.is_empty() or a.down > .05 or a.air > 0:
		a.feet = targets
		a.step = -1
		return
	if a.step < 0:
		var d0 = targets[0].distance_to(a.feet[0])
		var d1 = targets[1].distance_to(a.feet[1])
		if maxf(d0, d1) < .145:
			return
		a.step = 0 if d0 > d1 else 1
		a.start_foot = a.feet[a.step]
		a.phase = 0.
	a.phase = minf(1., a.phase + dt * ([4.8, 6.45, 4.2, 5.3][a.kit[5]] + speed * 1.7))
	var x = a.phase
	a.feet[a.step] = (
		a.start_foot.lerp(targets[a.step], smoothstep(0, 1, x))
		+ Y * sin(PI * x) * ([.066, .093, .047, .052][a.kit[5]] + .034 * speed)
	)
	if x >= 1:
		a.step = -1


static func solve(kit, p, time):
	var idle = p.is_empty()
	var body = kit[1]
	var legs = kit[5]
	var arms = kit[3]
	var wave = sin(time * [2.1, 3.8, 1.42, 1.18][body])
	var bounce = (
		wave * [.023, .033, .009, .017][legs]
		if idle
		else sin(time * [7.2, 8.5, 6.1, 7.63][kit[5]]) * [.022, .032, .011, .019][kit[5]]
	)
	var wind = p.get("wind", 0.)
	var punch = p.get("hit", 0.)
	var side = p.get("side", -1)
	var kick = p.get("kick", 0.)
	var block = p.get("guard", 0.)
	var slip = p.get("slip", 0.)
	var recoil = p.get("recoil", 0.)
	var down = p.get("down", 0.)
	var grab = p.get("grab", 0.)
	var rest = p.get("peace", 0.)
	var high = p.get("high", 0.)
	var haul = p.get("haul", 0.)
	var twist = p.get("twist", 0.)
	var knee = p.get("knee", 0.)
	var spin = p.get("spin", 0.)
	var support = p.get("support", 1.)
	var limp = p.get("limp", 0.) * (1. - down)
	var step = p.get("stride", 0.)
	var action = p.get("move", "")
	var ram = p.get("ram", 0.)
	var rise = p.get("rise", 0.)
	var arm_len = Spec.arm_scale[kit[3]]
	var leg_len = Spec.leg_scale[kit[5]]
	var load = wind * (.085 + .123 * p.get("dip", 0.))
	var low = limp * .115 + load + abs(slip) * .155 + block * .05 + grab * .123 + step * .028
	var rhythm = sin(time * 5.31 + p.get("stride", 0.) * .47)
	var sway = (1. - down) * (1. - block) * (1. - kick) * (1. - punch) * (1. - grab) if !idle else 0.
	var turn = (
		[-.16, -.312, .061, -.315][body] + wave * .05
		if idle
		else (
			.29
			+ side * (wind * .51 - punch * 1.12)
			+ slip * .28
			- kick * side * 1.23
			+ haul * .91
			+ twist
			+ rhythm * .094 * sway
		)
	)
	var shift = (
		sin(time * [3.47, 4.96, 2.1, 2.93][legs]) * [.051, .079, .023, .051][legs] * sway
		+ slip * .286
		- side * .18 * kick
		+ support * limp * .17
		+ side * .084 * wind
	)
	var lean = -recoil * .128 + knee * .135 + kick * .293 + grab * .103 + punch * .137 - wind * .093
	if idle:
		shift = [.024, -.089, .0, .061][legs] + wave * [.018, .052, .009, .022][legs]
		lean = [.076, .13, -.047, .015][legs]
	else:
		low += [.026, .018, .062, -.01][legs] * (1. - kick)
	var pelvis = Vector3(
		shift, (Spec.idle_height[legs] if idle else 1.119) * leg_len + bounce - low + kick * high * .138, lean
	)
	pelvis = pelvis.lerp(Vector3(0, .307, -.06), down)
	pelvis.y -= rise * .125
	var hip_angles = Vector3(
		-down * 1.49 - kick * .35,
		turn * .38 + spin,
		-limp * .15 * support + side * kick * high * .64 + p.get("toss", 0.) * .83
	)
	var hips = Transform3D(Basis.from_euler(hip_angles), pelvis)
	var body_pitch = (
		(
			[.169, .234, .054, -.074][body]
			if idle
			else .137 + (.052 if body == 0 else -.066 if body == 3 else 0.) * sway
		)
		+ wind * .17
		+ punch * .105
		- recoil * .5
		+ grab * .1
		- haul * .33
		+ rise * .74
	)
	var chest = Transform3D(
		Basis.from_euler(
			Vector3(body_pitch, turn * .62, -slip * .34 + side * wind * .13 - kick * side * high * .42)
		),
		Vector3(0, .37, 0)
	)
	var head = Transform3D(
		Basis.from_euler(
			Vector3(
				(
					(.08 if !idle else [-.065, -.146, .018, .014][kit[0]])
					+ wave * .022
					+ block * .24
					- recoil * .56
				),
				-turn * .79 + ([.25, .515, .101, .34][kit[0]] + .084 * sin(time * 1.6) if idle else 0.),
				slip * .24
			)
		),
		Vector3(0, Spec.neck[body], [.064, .037, .086, .013][body])
	)
	var torso = hips * chest
	var frame = {
		"hip": hips,
		"chest": chest,
		"head": head,
		"twist": turn * .18,
		"lean": -slip * .18,
		"ram": ram,
		"spin": spin,
		"side": side,
		"effect": p.get("effect", -1),
		"charge": p.get("charge", 0.),
		"brace": block
	}
	var target = p.get("target", Vector3(0, 1.9, 1.49))
	for j in 2:
		var s = 2 * j - 1
		var lead = 1. if s < 0 else 0.
		var shoulder = torso * Vector3(Spec.span[body] * s, Spec.socket_y[body], 0)
		var hand = (
			Vector3(
				[.58, .44, .49, .695][arms] * s,
				[1.18, 1.21, 1.48, .995][arms] + lead * [.122, .392, .078, .143][arms] + wave * .036,
				[.428, .174, .521, .135][arms] - s * [.087, .48, .086, .23][arms]
			)
			if idle
			else Vector3(s * .285, 1.967 + bounce - low - .132 * lead, .403 + .21 * lead)
		)
		hand += Vector3(s * .027 * wave, 0, -wave * .028)
		var extension = 0.
		# The resting position accommodates each assembly's mass and reach.
		hand += Vector3(
			[.03, .024, -.023, .014][kit[4]] * s,
			[-.061, -.106, .037, -.024][kit[4]],
			[.015, .065, -.028, .137][kit[3]] * lead
		)
		if !idle:
			hand += Vector3(.034 * rhythm, .059 * sin(time * 6.13 + s), .077 * rhythm * s) * sway
			hand += (
				Vector3(
					[.063, .017, -.068, .062][arms] * s,
					[-.068, -.088, .078, .034][arms],
					[.041, .14, .044, .154][arms] * lead
				)
				* sway
			)
			var guard_depth = .628 if p.get("deep_guard", false) else .527
			hand = hand.lerp(Vector3(s * .144, 2.135 - low, guard_depth + .025 * s), block)
			hand += Vector3(slip * .31, .072 * step, -recoil * .19)
			hand = hand.lerp(Vector3(.543 * s, 1.723 + haul * .445, .967), grab)
			hand = hand.lerp(Vector3(s * .85, 1.53, .1 - s * side * .275), kick)
			if side == s:
				extension = punch
				var chamber = Vector3(.146 * s, -.203, -.281) * wind
				if action == "Jab":
					chamber *= .34
				chamber.z -= p.get("draw_back", 0.)
				if action == "Pile Driver":
					chamber += Vector3(0, .65, .1) * wind
				var arc = p.get("arc", 0.)
				var dip = p.get("dip", 0.)
				hand = (hand + chamber).lerp(target, punch)
				hand += Vector3(s * arc, -dip, 0) * sin(PI * punch)
			else:
				hand += Vector3(s * .034, .134, -.081) * punch
			hand = hand.lerp(Vector3(s * .724, .33, -.513), down)
			if j == p.get("salute_side", 1):
				hand = hand.lerp(Vector3(s * .68, 1.29, -.96), rest)
		var length1 = arm_len * .499
		hand = shoulder + (hand - shoulder).limit_length(length1 * 1.994)
		var elbow = joint(
			shoulder, hand, Vector3(s * (.6 + wind * .25), -1, -.48).lerp(Vector3(s, .16, .51), down), length1
		)
		var wrist = Vector3(
			[-.3, -.48, -.78, -.056][kit[4]] if idle else -.82 + .83 * extension + grab * .68,
			-.193 * s * (1. - extension),
			s * extension * (.17 + .54 * p.get("arc", 0.))
		)
		var hip = hips * Vector3(.166 * s, 0, 0)
		var foot = (
			Vector3(s * [.341, .208, .444, .228][legs], .125, -s * [.22, .398, .129, .229][legs])
			if idle
			else p.get(j, Vector3(.34 * s, .125, -s * .322))
		)
		var ankle = Vector3(0, .255 * s, 0)
		var knee_pos
		if s == side and kick > 0:
			var chamber = sin(PI * kick)
			var lateral = p.get("sweep", 0.) * chamber
			foot = foot.lerp(target, kick) + Vector3(s * lateral, .41 * chamber, 0)
			foot = hip + (foot - hip).limit_length(1.22 * leg_len)
			ankle += Vector3(-.79 * kick, -s * .67 * high * kick, side * high * .97 * kick)
		foot = foot.lerp(Vector3(.31 * s, .15, 1.02 - rise * .52), down)
		foot.y = maxf(.125, foot.y)
		knee_pos = joint(hip, foot, Vector3(.273 * s + .21 * side * high, 0, 1), .595 * leg_len)
		if knee > 0 and s == side:
			knee_pos = knee_pos.lerp(hip + (target - hip).normalized() * .615 * leg_len, knee)
			foot = foot.lerp(knee_pos + Vector3(s * .082, -.492, -.228), knee)
			ankle.x = knee * .781
		var offset = j * 8
		frame[offset] = shoulder
		frame[offset + 1] = elbow
		frame[offset + 2] = hand
		frame[offset + 3] = wrist
		frame[offset + 4] = hip
		frame[offset + 5] = knee_pos
		frame[offset + 6] = foot
		frame[offset + 7] = ankle
	return frame


static func mix_pose(pose, other, fraction):
	for k in pose:
		if k in ["side", "effect"]:
			continue
		pose[k] = (
			pose[k].interpolate_with(other[k], fraction)
			if pose[k] is Transform3D
			else lerp(pose[k], other[k], fraction)
		)


# Compound hit volumes are centered on the same solved joints as the meshes.
# Each slot is stable across frames, even after a piece is detached.
static func shapes(a):
	var pose = a.pose
	var root = Transform3D(Basis(Y, a.yaw).scaled(Vector3.ONE * a.height), a.pos + Y * a.air)
	var hips = root * pose.hip
	var chest = hips * pose.chest
	var skull = chest * pose.head
	var radii = PackedFloat32Array()
	var points = PackedVector3Array()
	var zones = PackedInt32Array()
	var limbs = PackedInt32Array()
	var volumes = [points, radii, zones, limbs]
	add(volumes, skull * Vector3(0, .047, .046), [.19, .175, .217, .18][a.kit[0]], 0)
	add(volumes, chest * Vector3(0, .375, .047), [.276, .24, .307, .223][a.kit[1]], 1)
	add(volumes, hips * Vector3(0, .205, .05), .192, 2)
	for j in 2:
		var k = j * 8
		var s = j * 2 - 1
		var arm = a.broken[3] != j
		var fist = arm and a.broken[4] != j
		var leg = a.broken[5] != j
		var r = Spec.leg_size[a.kit[5]]
		var wrist = Basis.from_euler(pose[k + 3])
		var piston = pose.ram if pose.side == s else 0.
		add(
			volumes,
			chest * Vector3(Spec.span[a.kit[1]] * .53 * s, .367, .043),
			[.17, .149, .198, .145][a.kit[1]],
			1
		)
		add(volumes, root * pose[k], [.153, .14, .181, .143][a.kit[3]] if arm else 0., 3, j)
		add(volumes, root * pose[k + 1], .095 if arm else 0., 3, j)
		add(volumes, root * pose[k + 1].lerp(pose[k + 2], .53), .116 if arm else 0., 3, j)
		if fist:
			add(volumes, root * (pose[k + 2] + wrist * Z * (.063 + piston)), Spec.glove_size[a.kit[4]], 4, j)
		else:
			add(volumes, root * pose[k + 2], .067 if arm else 0., 3, j)
		add(volumes, root * pose[k + 4].lerp(pose[k + 5], .53), r, 5, j)
		add(volumes, root * (pose[k + 5] + Z * .062), r + .034 if leg else 0., 5, j)
		add(volumes, root * pose[k + 5].lerp(pose[k + 6], .52), r if leg else 0., 5, j)
		add(
			volumes, root * (pose[k + 6] + Basis.from_euler(pose[k + 7]) * Z * .14), .136 if leg else 0., 5, j
		)
	for k in radii.size():
		radii[k] *= a.height
	return volumes


static func add(vol, pos, r, zone, side = -1):
	vol[0].append(pos)
	vol[1].append(r)
	vol[2].append(zone)
	vol[3].append(side)


# Exact first time of intersection of two linearly swept spheres. Work in
# relative coordinates to handle a moving target and fast piston extensions.
static func sweep(p: Vector3, v: Vector3, r: float) -> float:
	var c = p.length_squared() - r * r
	var b = p.dot(v)
	if b >= 0.:
		return INF
	if c <= 0.:
		return 0.
	var aa = v.length_squared()
	var disc = b * b - aa * c
	if disc < 0. or aa < 1e-10:
		return INF
	var t = c / (-b + sqrt(disc))
	return t if t <= 1. else INF


static func contact(a, b, indices, dt):
	var best = INF
	var found = []
	for k in indices:
		if a.vol[1][k] <= 0:
			continue
		var p0 = a.prev[0][k]
		var step = a.vol[0][k] - p0
		for j in b.vol[0].size():
			if b.vol[1][j] <= 0:
				continue
			var offset = b.prev[0][j] - p0
			var rel = step - (b.vol[0][j] - b.prev[0][j])
			var toi = sweep(offset, -rel, a.vol[1][k] + b.vol[1][j])
			if toi >= best:
				continue
			var n = (offset - rel * toi).normalized()
			var speed = rel.dot(n) / dt
			if speed < .53:
				continue
			best = toi
			found = [b.vol[2][j], p0 + step * toi + n * a.vol[1][k], n, speed, j, k, toi]
	return found
