extends RefCounted
# Capture the actual interrupted pose once. Evaluate the fall in fighter
# space at simulation time so hit volumes, live play and replay agree.
const Rig = preload("res://rig.gd")
const Spec = preload("res://spec.gd")
const G := 9.81
const STANDING := 1.69
const Y := Vector3.UP
const X := Vector3.RIGHT

var start: Dictionary
var rest: Dictionary
var origin: Vector3
var yaw: float
var thrown: bool
var speed: float
var grip_coefficient: float
var pitch_rate: float
var pitch: float
var stop_angle: float
var angular_speed: float
var roll_speed: float
var bank := 0.
var neck := 0.
var neck_rate := 0.
var shoulder_contact := -1.
var physics_steps := 0
var back_pads: Array[Vector3] = []
var loaded: int
var push_off: float
var ankle_vel: Array[Vector3] = []
const H := 1. / 120.
const SETTLE := .32
var impact_speed: float
var wake: float
var rising := false
var base: Vector3
var facing: float
var rise_time := 0.
var first_boot: int
var footfall := -1
var skid: float
var head_offset: Vector3
var post: int
var hand_drift: Array[Vector3] = []
var flex_start: Array[float] = []
var hinge_start: Array[Quaternion] = []
var hinge_end: Array[Quaternion] = []


func _init(a, point: Vector3, impulse: Vector3, lift: float, dt: float):
	start = a.pose
	origin = a.pos
	yaw = a.yaw
	thrown = lift > 0.
	var inv := Basis(Y, -yaw)
	# Angular impulse about the pelvis, divided by mass. A high cross
	# tips the shoulders first. A low kick lets the legs fold underneath.
	var lever = inv * (point - origin) - start.hip.origin * a.height
	var change = inv * impulse / a.mass
	var torque = lever.cross(change)
	pitch_rate = clampf(.65 - .28 * torque.x, .46, 1.24)
	var lateral = (inv * a.vel).x
	a.fall_side = clampf(.32 * torque.z - .43 * lateral - .064 * a.spin_vel, -.86, .86)
	if thrown:
		pitch_rate = 1.
		a.fall_side = clampf(-lateral * .84, -.86, .86)
	# A positive roll lowers the left shoulder. Keep an intact arm
	# available to break the fall even if the preferred one is gone.
	post = int(a.fall_side < 0.)
	if post == a.broken[3] or (post == a.broken[4] and a.broken[3] != 1 - post):
		post = 1 - post
	rest = Rig.solve(a.kit, {"down": 1., "side": a.side, "fall_side": a.fall_side}, 0.)
	head_offset = (rest.hip * rest.chest * rest.head).origin * a.height
	# Calibrate contact pads in chest space from this kit's supported
	# pose. Include the outer edge of each shoulder, not just the spine.
	var back = (rest.hip * rest.chest).affine_inverse()
	var width = Spec.span[a.kit[1]] + [.18, .24, .21, .22][a.kit[3]]
	for s in [-1, 1]:
		var shoulder = rest[8 if s > 0 else 0]
		back_pads.append(back * Vector3(s * width, 0., shoulder.z))
	back_pads.append(back * Vector3(0., 0., -.47))
	# Carry an off-centre impact into the yaw of the whole chassis.
	a.turn_rate = clampf(a.turn_rate + torque.y * 1.27, -1.31, 1.31)
	var drop = (start.hip.origin.y - rest.hip.origin.y) * a.height
	speed = lift if thrown else clampf(change.y * .38, -.49, .53)
	impact_speed = sqrt(speed * speed + 2. * G * maxf(.01, drop))
	a.fall_span = (speed + impact_speed) / G
	# The root stores the arc ABOVE the straight line joining takeoff
	# and landing. Adding the descent along that chord gives the hips
	# initial vertical velocity 'speed' and acceleration -g throughout.
	a.vy = .5 * G * a.fall_span if thrown else 0.
	wake = maxf(.76, a.fall_span + SETTLE)
	skid = minf(a.vel.length(), 3.)
	grip_coefficient = [.46, .38, .52, .43][a.kit[5]] if a.broken[5] < 0 else .29
	# Freeze the supporting tread, not necessarily the arm that braces.
	# In particular, a swept kicking leg cannot be the support.
	loaded = int(start[14].y < start[6].y)
	if absf(start[14].y - start[6].y) < .024:
		loaded = int(start[14].z < start[6].z)
	if a.broken[5] == loaded:
		loaded = 1 - loaded
	var spine = (start.hip * start.chest).basis.y
	pitch = atan2(-spine.z, spine.y)
	var floor_axis = (rest.hip * rest.chest).basis.y
	stop_angle = atan2(-floor_axis.z, floor_axis.y)
	# Carry the rotation that was already present when a strike was
	# interrupted. Estimate it from skull and core relative velocities.
	var dv = (a.vol[0][0] - a.prev[0][0]) - (a.vol[0][2] - a.prev[0][2])
	var arm = a.vol[0][0] - a.vol[0][2]
	var spin = inv * arm.cross(dv) / (dt * maxf(.2, arm.length_squared()))
	var inertia = a.height * a.height
	var retreat = -(inv * a.vel).z
	angular_speed = clampf(.93 + .48 * retreat - 1.21 * torque.x / inertia - .37 * spin.x, .68, 3.95)
	if thrown:
		angular_speed = clampf(1.63 + .54 * lift - .31 * spin.x - torque.x * .34, 1.75, 3.5)
	roll_speed = clampf(torque.z / inertia + .32 * spin.z - lateral * .84, -2.7, 2.7)
	push_off = clampf(.44 + .24 * retreat, .24, 1.04)
	# Let the loaded knee stay folded under the pelvis. The opposite
	# boot travels farther, with its own landing and final heel position.
	for j in 2:
		var k = 4 + 8 * j
		var forward = start[k + 2].z
		var fold = clampf(.13 - .22 * forward - .04 * skid, .015, .27)
		if j == loaded:
			fold += .055
		var delta = a.vol[0][11 + 9 * j] - a.prev[0][11 + 9 * j]
		ankle_vel.append((inv * delta / (dt * a.height)).limit_length(5.))
		rest[k + 2].z -= fold
		rest[k + 2].x += clampf(.072 * lateral + .077 * ankle_vel[j].x, -.16, .16)
		var hint = Vector3((2 * j - 1) * .273, .67, 1.)
		var length = .595 * Spec.leg_scale[a.kit[5]]
		rest[k + 2] = rest[k] + (rest[k + 2] - rest[k]).limit_length(length * 1.994)
		rest[k + 1] = Rig.joint(rest[k], rest[k + 2], hint, length)
	for offset in [0, 4, 8, 12]:
		hinge_start.append(hinge_frame(start, offset))
		hinge_end.append(hinge_frame(rest, offset))
	for j in 2:
		var reach = start[8 * j].distance_to(start[8 * j + 2])
		var span = .998 * Spec.arm_scale[a.kit[3]]
		flex_start.append(acos(minf(1., reach / span)))
		var k = 7 + j * 9
		var carried = (a.vol[0][k] - a.prev[0][k]) / dt
		hand_drift.append((inv * (carried - a.vel) / a.height).limit_length(3.8))


# Keep each hinge in its original bend plane as the limb swings across
# horizontal. A fixed world-space hint can flip the knee 180 degrees
# when the thigh and shin line up with that hint.
static func hinge_frame(p, k: int) -> Quaternion:
	var axis: Vector3 = (p[k + 2] - p[k]).normalized()
	var normal: Vector3 = (p[k + 1] - p[k]).cross(axis).normalized()
	if normal.length_squared() < .5:
		return Quaternion.IDENTITY
	return Basis(normal, axis.cross(normal), axis).get_rotation_quaternion()


func hinge(index: int, a: Vector3, b: Vector3, length: float, u: float) -> Vector3:
	var reference = Basis(hinge_start[index].slerp(hinge_end[index], u))
	var axis := (b - a).normalized()
	var pole = Quaternion(reference.z, axis) * reference.y
	return Rig.joint(a, b, pole, length)


# Reduced angular dynamics of the trunk about the hips. Free flight
# conserves spin. A supporting leg and then the stopped pelvis provide
# a pivot for gravity. The shell's rest angle is specific to its kit.
func integrate(a):
	var t = physics_steps * H
	var land = t - a.fall_span
	var before = angular_speed
	if land < 0.:
		if !thrown:
			var lever = maxf(.0, sin(pitch))
			var grip = 1. - smoothstep(.44, .91, t / a.fall_span)
			angular_speed += H * (G / a.height * (push_off * grip + lever * .84) - 1.28 * angular_speed)
		# Resist folding past horizontal before the pelvis has landed.
		if pitch > stop_angle - .16:
			angular_speed *= exp(-H * 22.)
	else:
		if land < H:
			# The pelvis loses vertical momentum at contact. The upper
			# body keeps moving with the tangential fraction of that speed.
			angular_speed += impact_speed * maxf(.45, sin(pitch)) * .88 / a.height
		if shoulder_contact < 0.:
			angular_speed += H * (G * maxf(.45, sin(pitch)) / (.58 * a.height))
		else:
			angular_speed += H * ((stop_angle - pitch) * 615. - 35. * angular_speed)
	angular_speed = clampf(angular_speed, -3., 6.7)
	pitch += H * angular_speed
	if pitch >= stop_angle:
		pitch = stop_angle
		if land >= 0. and shoulder_contact < 0.:
			shoulder_contact = t
			angular_speed *= -.16
		else:
			angular_speed = 0.
	# The bracing side dips before the opposite shoulder settles. The
	# head lags the spine, including the reversal on back contact.
	var cushion = smoothstep(-.157, .025, land)
	roll_speed += H * (-(10. + 220. * cushion) * bank - (3. + 23. * cushion) * roll_speed)
	bank += H * roll_speed
	neck_rate += (angular_speed - before) * .54 - H * (222. * neck + 17. * neck_rate)
	neck = clampf(neck + H * neck_rate, -.17, .17)


func advance(a, dt: float, recover: bool):
	a.down_time += dt
	var t: float = a.down_time
	while physics_steps < int(minf(t, a.fall_span + SETTLE) / H + .00001):
		physics_steps += 1
		integrate(a)
	var u = minf(1., t / a.fall_span)
	a.down = u * (pitch_rate + (1. - pitch_rate) * u)
	if thrown:
		a.air = .5 * G * t * maxf(0., a.fall_span - t)
		a.vy = G * (.5 * a.fall_span - t) if t < a.fall_span else 0.
	footfall = -1
	if t >= wake and (recover or rising):
		if !rising:
			# Freeze the floor under the resting pose. A shove during the
			# recovery should move the chassis relative to the contacts.
			rising = true
			base = a.pos
			facing = a.yaw
			first_boot = 1 if a.broken[5] == 0 else 0
		var last := rise_time
		rise_time = minf(1., (t - wake) / (STANDING - wake))
		if last < Rig.FRONT_SET and rise_time >= Rig.FRONT_SET:
			footfall = first_boot
		elif last < Rig.REAR_SET and rise_time >= Rig.REAR_SET and a.broken[5] < 0:
			footfall = 1 - first_boot
		a.down = 1. - smoothstep(0., 1., rise_time)
		a.balance = maxf(a.balance, .67)


# Friction impulse per unit mass, integrated over the part of the tick
# spent on each surface. The falling boot progressively unloads, the mat
# absorbs a fraction of the normal impulse, then sliding friction takes over.
func friction(t: float, span: float, dt: float) -> float:
	var age = t - span
	var floor_time = clampf(age, 0., dt)
	var loss = .68 * G * floor_time
	if age >= 0. and age < dt:
		loss += .19 * 1.115 * impact_speed
	if !thrown and floor_time < dt:
		var t0 = maxf(0., t - dt)
		var t1 = minf(span, t)
		var load = 1. - .42 * (t0 + t1) / span
		loss += grip_coefficient * G * load * (t1 - t0)
	return loss


func recovery(a, p, inv):
	p.rise_time = rise_time
	p.load_mass = clampf(a.mass / 135., .76, 1.28)
	p.first_boot = first_boot
	p.rest_pose = rest
	p.post = post
	p.bare = a.broken[4] == post
	p.floor_pose = Transform3D(Basis(Y, facing - a.yaw), inv * (base - a.pos) / a.height)


func sample(a):
	var t: float = a.down_time
	var land: float = t - a.fall_span
	if land >= SETTLE:
		return rest
	var u = minf(1., t / a.fall_span)
	var tilt: float = a.down
	var p = rest.duplicate()
	var hip: Transform3D = start.hip.interpolate_with(rest.hip, tilt)
	var age = maxf(0., land)
	# A small, lossy bounce. The ribs and neck keep rotating after the
	# pelvis touches down, then settle against the shoulder plates.
	var bounce = maxf(0., age * (.115 * impact_speed - .5 * G * age))
	var fall_time = minf(t, a.fall_span)
	var dy = fall_time * (speed - .5 * G * fall_time) - a.air
	hip.origin.y = start.hip.origin.y + (dy + bounce) / a.height
	var chest: Transform3D = start.chest.interpolate_with(rest.chest, tilt)
	var axis = (hip * chest).basis.y
	var settle = 1. - smoothstep(.16, SETTLE, land)
	var correction = (atan2(-axis.z, axis.y) - pitch) * settle
	var roll = bank * settle
	# Share rotation across the hip and spine so the legs can buckle
	# underneath a low hit without taking the helmet straight down.
	var swing = Basis(X, correction)
	var bend = clampf(correction * .56, -.38, .38)
	var seat = Basis(Vector3.BACK, roll * .48) * Basis(X, correction - bend)
	var spine = Basis(Vector3.BACK, roll) * swing * hip.basis * chest.basis
	hip.basis = seat * hip.basis
	# Unilateral floor constraint. When a shoulder catches first,
	# pivot about the seated pelvis until all three pads clear the mat.
	var floor_y = hip.origin.y + a.air / a.height
	if floor_y < .64:
		var offset = hip.basis * chest.origin
		var fix = 0.
		for pad in back_pads:
			var r = offset + spine * pad
			if floor_y + r.y < 0. and r.z < -.15:
				fix = maxf(fix, atan2(-floor_y - r.y, -r.z))
		if fix > 0.:
			var contact = Basis(X, fix)
			spine = contact * spine
			hip.basis = contact * hip.basis
	chest.basis = hip.basis.transposed() * spine
	p.hip = hip
	p.chest = chest
	var head: Transform3D = start.head.interpolate_with(rest.head, tilt)
	head.basis = Basis(X, neck * settle) * head.basis
	p.head = head
	var release = smoothstep(0., .18, t)
	for key in ["ram", "twist", "lean", "brace", "charge", "spin"]:
		p[key] = lerpf(start[key], rest[key], release)
	for pass_index in 2:
		var torso = hip * chest
		var correction_angle = 0.
		for j in 2:
			var s = j * 2 - 1
			var k = j * 8
			var shoulder = torso * Vector3(Spec.span[a.kit[1]] * s, Spec.socket_y[a.kit[1]], 0)
			solve_arm(a, p, k, j, s, shoulder, u, land)
			if a.kit[3] == 3 and a.broken[3] != j and pass_index == 0 and shoulder.y < .57:
				# Vector has a long rigid fairing behind the elbow pivot.
				# Its lowest point depends on the solved upper arm, so this
				# contact can only be evaluated after the first hinge solve.
				var upper = shoulder - p[k + 1]
				var right = X.slide(upper.normalized()).normalized()
				var tip = shoulder + right * (.307 * s) + upper * .726 - right.cross(upper.normalized()) * .141
				var depth = .004 - tip.y - a.air / a.height
				if depth > 0.:
					correction_angle = maxf(correction_angle, atan2(depth, maxf(.5, shoulder.z * -1.)))
		if correction_angle <= 0.:
			break
		hip.basis = Basis(X, correction_angle) * hip.basis
		p.hip = hip
	for j in 2:
		solve_leg(a, p, j * 8, j, hip * Vector3(.166 * (j * 2 - 1), 0, 0), u, land)
	return p


# Exact time of first contact followed by one lossy rebound. Input
# heights and velocities are in metres, not scaled rig coordinates.
static func drop_height(y: float, v: float, gravity: float, t: float, loss: float) -> float:
	var speed_at_floor = sqrt(maxf(0., v * v + 2. * gravity * y))
	var age = t - (v + speed_at_floor) / gravity
	if age < 0.:
		return maxf(0., y + t * (v - .5 * gravity * t))
	return maxf(0., age * (speed_at_floor * loss - .5 * G * age))


func solve_arm(a, p, k, j, s, shoulder, u, land):
	var t: float = a.down_time
	var length = .499 * Spec.arm_scale[a.kit[3]]
	var bracing = j == post
	var reach = smoothstep(.07, .96 if bracing else 1.19, u + maxf(0., land) * 2.)
	var hand = start[k + 2] + hand_drift[j] * (t * exp(-8. * t))
	hand = hand.lerp(rest[k + 2], reach)
	# The unweighted arm keeps moving past the first contact.
	hand += Vector3(.23 * s, 0., .12) * sin(PI * reach)
	# The post drives toward the deck while the loose arm continues
	# on its incoming trajectory. Never pull the wrist out of its socket.
	var floor_y = rest[k + 2].y
	var initial = (start[k + 2].y - floor_y) * a.height
	var vy = clampf(hand_drift[j].y * a.height, -2.7, 1.8) + speed
	var accel = G + (10.4 if bracing else 1.4) * 135. / a.mass
	var gap = drop_height(maxf(0., initial), vy, accel, t, .062 if bracing else .153)
	hand.y = floor_y + (gap * (1. - smoothstep(.074, SETTLE, land)) - a.air) / a.height
	# A nearly straight arm has little bending leverage. Bound the
	# rate of folding when an interrupted spin carries its socket away.
	var arm = hand - shoulder
	var flex = flex_start[j] + t * 7.8
	if flex < PI * .5:
		var minimum = 2. * length * cos(flex)
		if arm.length_squared() < minimum * minimum:
			arm = arm.normalized() * minimum
	hand = shoulder + arm.limit_length(length * 1.994)
	var elbow = hinge(j * 2, shoulder, hand, length, smoothstep(0., .94, u))
	var wrist = Basis.from_euler(start[k + 3]).slerp(Basis.from_euler(rest[k + 3]), reach)
	# Respect the fitted shell, including long tips and bare cuffs.
	var bearing = Rig.seat_wrist(elbow, hand, wrist.get_euler(), .42)
	if hand.y < .34 and a.broken[3] != j:
		var pad = Rig.glove_depth(a.kit[4], Basis.from_euler(bearing).transposed().y)
		if a.broken[4] == j:
			pad = Rig.cuff_depth(a.kit[3], (elbow - hand).normalized(), s)
		var penetration = pad - hand.y - a.air / a.height
		if penetration > 0.:
			hand.y += penetration * (1. - smoothstep(.14, SETTLE, land))
			hand = shoulder + (hand - shoulder).limit_length(length * 1.994)
			elbow = hinge(j * 2, shoulder, hand, length, smoothstep(0., .94, u))
			bearing = Rig.seat_wrist(elbow, hand, wrist.get_euler(), .42)
	p[k] = shoulder
	p[k + 1] = elbow
	p[k + 2] = hand
	p[k + 3] = bearing


func solve_leg(a, p, k, j, hip, u, land):
	var length = Spec.leg_scale[a.kit[5]] * .595
	var t: float = a.down_time
	var free = j != loaded
	var ankle: Vector3 = start[k + 6]
	var initial = maxf(0., (ankle.y - .125) * a.height)
	var raised = smoothstep(.04, .45, initial)
	var delay = 0. if thrown else (.12 if free else .43) * (1. - raised)
	# A boot on the floor stays in world space until the knee folds.
	# An interrupted kick keeps its velocity instead of freezing midair.
	if !thrown:
		var anchor = origin + Basis(Y, yaw) * ankle * a.height
		ankle = Basis(Y, -a.yaw) * (anchor - a.pos) / a.height
	ankle += ankle_vel[j].slide(Y) * (t * exp(-7. * t) * raised)
	var reach = smoothstep(delay, 1. + (.19 if !free else .074), t / a.fall_span)
	var foot = ankle.lerp(rest[k + 6], reach)
	var heel = lerpf(.125, rest[k + 6].y, reach) + .018 * sin(PI * reach)
	var vy = clampf(ankle_vel[j].y * a.height, -3.4, 1.2) * raised
	var gap = 0.
	if thrown:
		# The loaded foot is carried off the deck along with the trunk.
		var launch = .5 * G * a.fall_span + (.47 if free else .035)
		gap = drop_height(initial, launch + vy, G, t, .113)
	elif free:
		var release = .34 * a.fall_span * (1. - raised)
		var flick = (1.67 + .21 * skid) * (1. - raised)
		gap = drop_height(initial, vy + flick, G, maxf(0., t - release), .138)
	else:
		gap = drop_height(initial, vy, G, t, .09)
	gap *= 1. - smoothstep(.113, SETTLE, land)
	foot.y = heel + (gap - a.air) / a.height
	foot.z -= minf(.27, gap * .49) * reach
	foot = hip + (foot - hip).limit_length(length * 1.994)
	foot.y = maxf(heel - a.air / a.height, foot.y)
	p[k + 4] = hip
	p[k + 5] = hinge(j * 2 + 1, hip, foot, length, smoothstep(0., .94, u))
	p[k + 6] = foot
	p[k + 7] = Basis.from_euler(start[k + 7]).slerp(Basis.from_euler(rest[k + 7]), reach).get_euler()
