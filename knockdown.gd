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
var heading: float
var turned := 0.
var launch_hip: Transform3D
var twist: float
var twist_speed: float
var stop_twist: float
var stop_bank: float
var sweep: float
var first_pad := -1
var closing_speed := 0.
var pad_height: Array[float] = []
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
var settle_time := SETTLE
var wake: float
var rising := false
var base: Vector3
var facing: float
var rise_time := 0.
var rise_begin := 0.
var attempt_start := 0.
var attempt := 0.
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
	var velocity: Vector3 = inv * a.vel
	var lateral = velocity.x
	a.fall_side = clampf(.32 * torque.z - .43 * lateral - .064 * a.spin_vel, -.86, .86)
	if thrown:
		pitch_rate = 1.
		a.fall_side = clampf(-lateral * .84, -.86, .86)
	# A positive roll lowers the left shoulder. Keep an intact arm
	# available to break the fall even if the preferred one is gone.
	post = int(a.fall_side < 0.)
	if post == a.broken[3] or (post == a.broken[4] and a.broken[3] != 1 - post):
		post = 1 - post
	var drift = (inv * (a.vol[0][7 + 9 * (1 - post)] - a.prev[0][7 + 9 * (1 - post)])) / dt
	var follow = clampf((drift.z - velocity.z) * .058 + .11 * torque.x, -.36, .34)
	if a.broken[3] == 1 - post:
		follow = 0.
	rest = Rig.solve(a.kit, {"down": 1., "side": a.side, "fall_side": a.fall_side,
		"loose_arm": 1 - post, "follow": follow}, 0.)
	head_offset = (rest.hip * rest.chest * rest.head).origin * a.height
	# Calibrate contact pads in chest space from this kit's supported
	# pose. Include the outer edge of each shoulder, not just the spine.
	var back = (rest.hip * rest.chest).affine_inverse()
	var width = Spec.span[a.kit[1]] + [.18, .24, .21, .22][a.kit[3]]
	for s in [-1, 1]:
		var shoulder = rest[8 if s > 0 else 0]
		var pad = Spec.span[a.kit[1]] * .57 if a.broken[3] == int(s > 0) else width
		back_pads.append(back * Vector3(s * pad, 0., shoulder.z))
	back_pads.append(back * Vector3(0., 0., -.47))
	# Carry an off-centre impact into the yaw of the whole chassis.
	a.turn_rate = clampf(.52 * a.turn_rate + torque.y * 1.46, -2.45, 2.45)
	var drop = (start.hip.origin.y - rest.hip.origin.y) * a.height
	speed = lift if thrown else clampf(change.y * .62 - .17 * a.sink_speed, -.89, 1.12)
	impact_speed = sqrt(speed * speed + 2. * G * maxf(.01, drop))
	a.fall_span = (speed + impact_speed) / G
	# The root stores the arc ABOVE the straight line joining takeoff
	# and landing. Adding the descent along that chord gives the hips
	# initial vertical velocity 'speed' and acceleration -g throughout.
	a.vy = .5 * G * a.fall_span if thrown else 0.
	skid = minf(a.vel.length(), 3.)
	grip_coefficient = [.46, .38, .52, .43][a.kit[5]] if a.broken[5] < 0 else .29
	# Freeze the supporting tread, not necessarily the arm that braces.
	# In particular, a swept kicking leg cannot be the support.
	loaded = int(start[14].y < start[6].y)
	if absf(start[14].y - start[6].y) < .024:
		loaded = int(start[14].z < start[6].z)
	if a.broken[5] == loaded:
		loaded = 1 - loaded
	# Estimate pre-impact rotation from the relative motion of the helmet
	# and core. Translation already includes the exchange from Bout.
	var dv = (a.vol[0][0] - a.prev[0][0]) - (a.vol[0][2] - a.prev[0][2])
	var arm = a.vol[0][0] - a.vol[0][2]
	var spin = inv * arm.cross(dv) / (dt * maxf(.2, arm.length_squared()))
	var inertia = a.height * a.height
	var rotation = (torque / inertia * (1.38 if !thrown else .55) + spin.limit_length(5.) * .41)
	# Choose a vertical plane through the projected shoulder velocity.
	# During a sweep the boot goes with the blow and the torso can go
	# the other way. A planted heel supplies the remaining pivot.
	sweep = smoothstep(.08, .83, -lever.y) * smoothstep(.1, 1.6, change.length()) if !thrown else 0.
	var support = start.hip.origin - start[6 + loaded * 8]
	var tip = rotation.cross(Y) + velocity * (.78 - .53 * sweep)
	tip += support.slide(Y) * (.79 if !thrown else .12)
	heading = clampf(atan2(-tip.x, maxf(.32, .51 - tip.z)), -1.47, 1.47)
	var plane = Basis(Y, -heading)
	launch_hip = Transform3D(plane, Vector3.ZERO) * start.hip
	var spine = (launch_hip * start.chest).basis
	pitch = atan2(-spine.y.z, spine.y.y)
	bank = -asin(clampf(spine.y.x, -1., 1.))
	twist = axial_angle(spine, pitch, bank)
	var floor_basis = (rest.hip * rest.chest).basis
	stop_angle = atan2(-floor_basis.y.z, floor_basis.y.y)
	stop_bank = -asin(floor_basis.y.x)
	stop_twist = axial_angle(floor_basis, stop_angle, stop_bank)
	twist = stop_twist + angle_difference(stop_twist, twist)
	var retreat = -(plane * velocity).z
	var omega = plane * rotation
	angular_speed = clampf(.76 + .61 * retreat - omega.x, -.48, 5.85)
	if thrown:
		angular_speed = clampf(1.43 + .51 * lift - omega.x + .21 * retreat, 1.51, 4.12)
	roll_speed = clampf(omega.z - .48 * (plane * velocity).x, -2., 2.)
	twist_speed = clampf(.34 * a.spin_vel + .27 * spin.y, -2.8, 2.8)
	neck_rate = clampf(-torque.x * 2.6 - change.y * .7, -4., 4.)
	push_off = clampf(.38 + .29 * retreat - .21 * sweep, .18, 1.22)
	# A collapse with little rotation can land seated. Keep simulating
	# while the upper body topples over the stopped hips.
	var projected = pitch + angular_speed * a.fall_span
	settle_time += .216 * (1. - smoothstep(.05, 1.04, projected))
	wake = maxf(.76, a.fall_span + settle_time)
	for pad in back_pads:
		pad_height.append(((launch_hip * start.chest) * pad).y)
	# Let the loaded knee stay folded under the pelvis. The opposite
	# boot travels farther, with its own landing and final heel position.
	for j in 2:
		var k = 4 + 8 * j
		var forward = start[k + 2].z
		var fold = clampf(.13 - .22 * forward - .04 * skid, .015, .27)
		if j == loaded:
			fold += .075 + .24 * sweep + .11 * absf(heading)
		else:
			fold *= 1. - .9 * sweep
		var delta = a.vol[0][11 + 9 * j] - a.prev[0][11 + 9 * j]
		ankle_vel.append((inv * delta / (dt * a.height)).limit_length(5.))
		rest[k + 2].z -= fold
		rest[k + 2].x += clampf(.065 * lateral + .069 * ankle_vel[j].x + .14 * heading, -.19, .19)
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


# Swing the spine in the impact plane, with an independent twist around
# its own long axis. This factorization also works when lying horizontally.
static func axial_angle(b: Basis, lean: float, side: float) -> float:
	var z = Basis(Vector3.BACK, -side) * (Basis(X, lean) * b.z)
	return atan2(z.x, z.z)


func tilt_at(u: float) -> float:
	return u * (pitch_rate + (1. - pitch_rate) * u)


func pelvis(a, t: float, tilt: float, settle: float) -> Transform3D:
	var hip = launch_hip.interpolate_with(rest.hip, tilt)
	var chord = minf(t, a.fall_span)
	var age = t - chord
	var bounce = maxf(0., age * (.115 * impact_speed - .5 * G * age))
	hip.origin.y = start.hip.origin.y + (chord * (speed - .5 * G * chord) + bounce) / a.height
	var axis = hip.basis * start.chest.basis.y.slerp(rest.chest.basis.y, tilt)
	var bend = clampf((atan2(-axis.z, axis.y) - pitch) * .46, -.48, .48)
	hip.basis = Basis(X, bend * settle) * hip.basis
	return hip


func trunk(settle: float) -> Basis:
	return Basis(X, -lerpf(stop_angle, pitch, settle)) * Basis(Vector3.BACK,
		lerpf(stop_bank, bank, settle)) * Basis(Y, lerpf(stop_twist, twist, settle))


# Contact impulses act at the actual kit's shoulder edges and back plate.
# The same normal impulse brakes the fall and rolls the raised shoulder
# down. Angular effective mass is lower about the narrow axis of the trunk.
func catch_pads(a, t: float, land: float):
	var tilt = tilt_at(minf(1., t / a.fall_span))
	var hip = pelvis(a, t, tilt, 1.)
	var center = hip * start.chest.origin.lerp(rest.chest.origin, tilt)
	var spine = trunk(1.)
	for i in back_pads.size():
		var radial = spine * back_pads[i]
		var point = center + radial
		var speed_y = (point.y - pad_height[i]) / H
		pad_height[i] = point.y
		if point.y > 0. or speed_y >= 0.:
			continue
		var arm = point.z - hip.origin.z
		var axle = spine.y.cross(radial).y
		var inverse_mass = arm * arm + 2.7 * axle * axle
		var impulse = minf(7., -speed_y * 1.14) / maxf(.24, inverse_mass)
		# Successive contacts in one tick share the available momentum.
		angular_speed += clampf(arm * impulse, -maxf(0., angular_speed) * 1.17, 0.)
		twist_speed = clampf(twist_speed + 2.7 * axle * impulse, -6.8, 6.8)
		if first_pad < 0:
			first_pad = i
			closing_speed = -speed_y * a.height
		if shoulder_contact < 0. and land >= 0.:
			shoulder_contact = t


func integrate(a):
	var t = physics_steps * H
	var land = t - a.fall_span
	var before = angular_speed
	if land < 0.:
		if !thrown:
			var grip = 1. - smoothstep(.44, .91, t / a.fall_span)
			angular_speed += H * (G / a.height * (push_off * grip + maxf(0., sin(pitch)) * .84) - .92 * angular_speed)
		# The waist resists hyperextension while the boots are loaded.
		if pitch > stop_angle - .09:
			angular_speed *= exp(-H * 22.)
	else:
		if land < H:
			angular_speed += impact_speed * maxf(.54, sin(pitch)) * .88 / a.height
		if shoulder_contact < 0.:
			angular_speed += H * G * maxf(.54, sin(pitch)) / (.58 * a.height)
		else:
			angular_speed += H * ((stop_angle - pitch) * 246. - 19. * angular_speed)
	angular_speed = clampf(angular_speed, -3., 6.7)
	pitch += H * angular_speed
	var load = smoothstep(-.037, .082, land)
	roll_speed += H * ((stop_bank - bank) * (29. + 206. * load) - (6. + 18. * load) * roll_speed)
	bank += H * roll_speed
	twist_speed += H * ((stop_twist - twist) * (5. + 142. * load) - (2.6 + 14. * load) * twist_speed)
	twist += H * twist_speed
	if land > -.24:
		catch_pads(a, t, land)
	if pitch >= stop_angle:
		pitch = stop_angle
		if land >= 0. and shoulder_contact < 0.:
			shoulder_contact = t
			angular_speed *= -.16
		else:
			angular_speed = minf(0., angular_speed)
	neck_rate += (angular_speed - before) * .54 - H * (222. * neck + 17. * neck_rate)
	neck = clampf(neck + H * neck_rate, -.17, .17)


func anchor(a):
	base = a.pos
	facing = a.yaw
	first_boot = 1 if a.broken[5] == 0 else 0


func brace(a, effort: float):
	anchor(a)
	attempt_start = a.down_time
	attempt = effort


func advance(a, dt: float, recover: bool):
	a.down_time += dt
	var t: float = a.down_time
	while physics_steps < int(minf(t, a.fall_span + settle_time) / H + .00001):
		physics_steps += 1
		integrate(a)
	var u = minf(1., t / a.fall_span)
	a.down = tilt_at(u)
	# Bring the root into the impact plane progressively. The residual
	# rotation below keeps the trunk independent of the boot pivot.
	var turn = heading * smoothstep(.06, 1. + .135 / a.fall_span, t / a.fall_span)
	a.yaw += turn - turned
	turned = turn
	if thrown:
		a.air = .5 * G * t * maxf(0., a.fall_span - t)
		a.vy = G * (.5 * a.fall_span - t) if t < a.fall_span else 0.
	footfall = -1
	if t >= wake and (recover or rising):
		if !rising:
			# Freeze the floor under the resting pose. A shove during the
			# recovery should move the chassis relative to the contacts.
			rising = true
			anchor(a)
			rise_begin = maxf(wake, t - dt)
		var last := rise_time
		rise_time = minf(1., (t - rise_begin) / (STANDING - wake))
		if last < Rig.FRONT_SET and rise_time >= Rig.FRONT_SET:
			footfall = first_boot
		elif last < Rig.REAR_SET and rise_time >= Rig.REAR_SET and a.broken[5] < 0:
			footfall = 1 - first_boot
		a.down = 1. - smoothstep(0., 1., rise_time)
		a.balance = maxf(a.balance, .67)
	elif attempt > 0.:
		var age = t - attempt_start
		var peak = .23 + attempt
		rise_time = attempt * smoothstep(.03, peak, age) * (1. - smoothstep(peak, peak + .33, age))
		a.down = 1. - smoothstep(0., 1., rise_time)
		if age >= peak + .33:
			attempt = 0.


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
	if land >= settle_time:
		return rest
	var u = minf(1., t / a.fall_span)
	var tilt: float = a.down
	var p = rest.duplicate()
	var settle = 1. - smoothstep(settle_time - .125, settle_time, land)
	var hip = pelvis(a, t, tilt, settle)
	hip.origin.y -= a.air / a.height
	var chest: Transform3D = start.chest.interpolate_with(rest.chest, tilt)
	var spine = trunk(settle)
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
	hip = Transform3D(Basis(Y, heading - turned), Vector3.ZERO) * hip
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
	var lag = .15 * smoothstep(.5, 3.8, hand_drift[j].length())
	var reach = smoothstep(.07, .96 if bracing else 1.19 + lag, u + maxf(0., land) * 2.)
	var transported = Basis(Y, yaw - a.yaw)
	var hand = transported * (start[k + 2] + hand_drift[j] * (t * exp(-4.4 * t)))
	hand = hand.lerp(rest[k + 2], reach)
	# The unweighted arm keeps moving past the first contact.
	hand += Vector3((.17 + .051 * skid) * s, 0., .08 + .19 * sweep) * sin(PI * reach)
	# A glove caught across the face must clear the helmet on the
	# way out. Keep the elbow from inverting above the shoulder.
	var crossed = smoothstep(.08, .55, -s * (start[k + 2].x - start[k].x))
	hand.z += .51 * crossed * sin(PI * reach)
	# The post drives toward the deck while the loose arm continues
	# on its incoming trajectory. Never pull the wrist out of its socket.
	var floor_y = rest[k + 2].y
	var initial = (start[k + 2].y - floor_y) * a.height
	var vy = clampf(hand_drift[j].y * a.height, -2.7, 1.8) + speed
	var accel = G + (10.4 if bracing else 1.4) * 135. / a.mass
	if !bracing:
		# The loose arm swings on past the pelvis when the first pad
		# catches. Use its own incoming speed and measured contact loss.
		var age = maxf(0., t - shoulder_contact) if shoulder_contact >= 0. else 0.
		var follow = age * exp(-12. * age) * (1. - smoothstep(.17, SETTLE, land))
		hand += Vector3(.21 * s, 0., -.32) * minf(8., closing_speed) * follow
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
	# A trailing tread must start sliding out sooner on a deep fold.
	# Otherwise the ankle can pass right under its hip and flip the knee.
	var trail = smoothstep(.09, .55, -ankle.z)
	var delay = 0. if thrown else (.12 if free else .43 - .24 * trail) * (1. - raised)
	# A boot on the floor stays in world space until the knee folds.
	# An interrupted kick keeps its velocity instead of freezing midair.
	if !thrown:
		var anchor = origin + Basis(Y, yaw) * ankle * a.height
		ankle = Basis(Y, -a.yaw) * (anchor - a.pos) / a.height
	ankle += ankle_vel[j].slide(Y) * (t * exp(-7. * t) * raised)
	var reach = smoothstep(delay, 1. + (.19 if !free else .074), t / a.fall_span)
	var foot = ankle.lerp(rest[k + 6], reach)
	foot.x += (j * 2 - 1) * (.095 * trail + .125 * sweep + .054 * absf(heading)) * sin(PI * reach)
	var lift = reach if free or thrown else reach * smoothstep(.145, .26, t)
	var heel = lerpf(.125, rest[k + 6].y, lift) + .018 * sin(PI * lift)
	var vy = clampf(ankle_vel[j].y * a.height, -3.4, 1.2) * raised
	var gap = 0.
	if thrown:
		# The loaded foot is carried off the deck along with the trunk.
		var launch = .5 * G * a.fall_span + (.47 if free else .035)
		gap = drop_height(initial, launch + vy, G, t, .113)
	elif free:
		var release = (.34 - .21 * sweep) * a.fall_span * (1. - raised)
		var flick = (1.59 + .25 * skid + .84 * sweep + .21 * absf(heading)) * (1. - raised)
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
