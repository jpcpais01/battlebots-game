extends RefCounted
# Capture the actual interrupted pose once. Evaluate the fall in fighter
# space at simulation time so hit volumes, live play and replay agree.
const Rig = preload("res://rig.gd")
const Mat = Rig.MatContact
const Spec = preload("res://spec.gd")
const G := 9.81
const Y := Vector3.UP
const X := Vector3.RIGHT

var start: Dictionary
var rest: Dictionary
var origin: Vector3
var yaw: float
var thrown: bool
var speed: float
var grip_coefficient: float
var support_span: float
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
var winding: float
var stop_bank: float
var sweep: float
var post_time: float
var post_speed: float
var damping: float
var rim_bounce: float
var catch_time := -1.
var first_pad := -1
var first_shell := 1
var closing_speed := 0.
var pad_height: Array[float] = []
var bank := 0.
var neck := 0.
var neck_rate := 0.
var shoulder_contact := -1.
var physics_steps := 0
var back_pads: Array[Vector3] = []
var shell_slots := PackedByteArray([3, 3, 1])
var loaded: int
var push_off: float
var ankle_vel: Array[Vector3] = []
const H := 1. / 120.
const SETTLE := .32
var impact_speed: float
var recoil := 0.
var recoil_rate := 0.
var settle_time := SETTLE
var wake: float
var rising := false
var base: Vector3
var facing: float
var rise_time := 0.
var rise_begin := 0.
var rise_span := 1.
var rise_load: float
var motors: RandomNumberGenerator
var working := false
var fatigue := 0.
var next_shift := 0.
var brace_arm: int
var target_load := 0.
var extension := 0.
var extension_rate := 0.
var bridge_goal := 0.
var bridge := 0.
var lean := 0.
var reach_goal := 0.
var reaches := Vector2.ZERO
var pull_goal := 0.
var pulls := Vector2.ZERO
var tuck_goal := 0.
var tuck := 0.
var handoff: Dictionary
var impact_cue := 0.
var first_boot: int
var footfall := -1
var skid: float
var head_offset: Vector3
var post: int
var hand_drift: Array[Vector3] = []
var flex_start: Array[float] = []
var hand_speed: Array[float] = []
var hand_gravity: Array[float] = []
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
		"loose_arm": 1 - post, "follow": follow, "bare_arm": a.broken[4], "missing_arm": a.broken[3]}, 0.)
	head_offset = (rest.hip * rest.chest * rest.head).origin * a.height
	# Calibrate contact pads in chest space from this kit's supported
	# pose. Include the outer edge of each shoulder, not just the spine.
	var back = (rest.hip * rest.chest).affine_inverse()
	var width = Spec.span[a.kit[1]] + [.18, .24, .21, .22, 0., .185, .157][a.kit[3]]
	for s in [-1, 1]:
		var shoulder = rest[8 if s > 0 else 0]
		var pad = Spec.span[a.kit[1]] * .57 if a.broken[3] == int(s > 0) else width
		back_pads.append(back * Vector3(s * pad, 0., shoulder.z))
	back_pads.append(back * Vector3(0., 0., -.47))
	# A folded fin, stack or high crown can meet the floor ahead of
	# either shoulder. Include the extreme points of that fitted shell
	# in the angular impulse calculation, using the same pads at render
	# samples between integration ticks.
	var armor := Mat.shape(a.kit[1], Mat.CHEST)
	var crown := Mat.shape(a.kit[0], Mat.HEAD)
	var stop: Basis = back.basis.transposed()
	for lean in [-.47, 0., .33]:
		for roll in [-.42, 0., .42]:
			var orientation: Basis = Basis(Vector3.BACK, roll) * Basis(X, lean) * stop
			var extra: Vector3 = orientation.transposed() * Mat.deepest(orientation, rest.head, armor, crown)
			var distinct := true
			for pad in back_pads:
				if extra.distance_squared_to(pad) < .0016:
					distinct = false
					break
			if distinct:
				back_pads.append(extra)
				var cap: Vector3 = rest.head.origin + orientation.transposed() * Mat.low(crown, orientation * rest.head.basis)
				shell_slots.append(0 if extra.distance_squared_to(cap) < .000001 else 1)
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
	grip_coefficient = [.46, .38, .52, .43, 0., .51, .405][a.kit[5]] if a.broken[5] < 0 else .29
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
	winding = smoothstep(.74, 1.48, absf(twist - stop_twist))
	var retreat = -(plane * velocity).z
	var omega = plane * rotation
	# During a launch the outstretched legs and arms increase the
	# moment of inertia. Keep the angular momentum through the flight.
	# Longer launches have less time on the ground to lever the torso.
	var arc_rate = maxf(.74, stop_angle - pitch) / a.fall_span
	angular_speed = clampf(.76 + .61 * retreat - omega.x, -.48, 1.36 * arc_rate)
	if thrown:
		var carry = clampf(.88 + .046 * retreat - .066 * omega.x, .73, 1.19)
		angular_speed = arc_rate * carry
	damping = sqrt(135. / a.mass)
	rim_bounce = [.121, .139, .094, .145, 0., .104, .138][a.kit[1]]
	rise_load = clampf((a.mass / 135. - .76) * 1.8 + (.27 if a.broken[5] >= 0 else 0.), 0., 1.)
	roll_speed = clampf(omega.z - .48 * (plane * velocity).x, -2., 2.)
	twist_speed = clampf(.34 * a.spin_vel + .27 * spin.y, -2.8, 2.8)
	neck_rate = clampf(-torque.x * 2.6 - change.y * .7, -4., 4.)
	push_off = clampf(.38 + .29 * retreat - .21 * sweep, .18, 1.22)
	# A collapse with little rotation can land seated. Keep simulating
	# while the upper body topples over the stopped hips.
	var projected = pitch + angular_speed * a.fall_span
	settle_time += .216 * (1. - smoothstep(.05, 1.04, projected))
	wake = maxf(.76, a.fall_span + settle_time)
	# Time the press from contact with the mat. A longer flight used
	# to consume the time needed to plant a hand and gather the legs.
	rise_span = .944 + .186 * rise_load + .071 * (1. - a.balance)
	if a.broken[5] >= 0:
		rise_span += .14
	for pad in back_pads:
		pad_height.append(((launch_hip * start.chest) * pad).y)
	# As the knee buckles the boot can pivot, but its normal load drops
	# rapidly. Integrate that impulse once to estimate the ankle's final
	# reach from its original patch on the mat, in the new facing.
	support_span = 0. if thrown else minf(.185, a.fall_span * lerpf(.42, .17, sweep))
	var horizontal = velocity.slide(Y)
	var drift_loss = grip_coefficient * G * .5 * support_span
	var stride = horizontal * a.fall_span
	stride -= horizontal.normalized() * minf(horizontal.length(), drift_loss) * (a.fall_span - support_span / 3.)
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
		if !thrown:
			# Folding a knee is preferable to dragging a planted foot
			# forward to the fully extended pose. Allow more travel for a
			# leg already swinging at impact, or swept off the floor.
			var anchor = plane * (start[k + 2] - stride / a.height)
			var side = 2 * j - 1
			var release = smoothstep(.16, .6, start[k + 2].y)
			var free = j != loaded
			var carry = maxf(release, sweep * (.91 if free else .44))
			var toe = rest[k + 2]
			var forward_limit = .36 if free else .245
			var outward = clampf(side * anchor.x, .245, .54)
			toe.z = lerpf(clampf(anchor.z, forward_limit, toe.z), toe.z, carry)
			toe.x = lerpf(side * outward, toe.x, carry)
			rest[k + 2] = toe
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
		# Predict the wrist's first landing on the same trajectory used
		# for rendering. In flight the arm moves with the chassis until
		# the shoulder starts to extend. A bare cuff gives less support.
		var vy = clampf(hand_drift[j].y * a.height, -2.7, 1.8)
		# The long Vector fairing bears on the deck behind the elbow.
		# Its leverage draws even the free wrist down ahead of contact.
		var loose = 5.7 if a.kit[3] == 3 else 1.4
		var assist = (10.4 if j == post else loose) * 135. / a.mass
		if thrown:
			vy *= .53
			assist *= minf(1., .17 / (a.fall_span * a.fall_span))
		hand_speed.append(vy + speed)
		hand_gravity.append(G + assist)
		if j == post:
			var height = maxf(0., (start[8 * j + 2].y - rest[8 * j + 2].y) * a.height)
			post_speed = sqrt(hand_speed[j] ** 2 + 2. * hand_gravity[j] * height)
			post_time = (hand_speed[j] + post_speed) / hand_gravity[j]
			if a.broken[4] == post:
				post_speed *= .56


# Keep each hinge in its original bend plane as the limb swings across
# horizontal. A fixed world-space hint can flip the knee 180 degrees
# when the thigh and shin line up with that hint.
static func hinge_frame(p, k: int) -> Quaternion:
	var axis: Vector3 = (p[k + 2] - p[k]).normalized()
	var normal: Vector3 = (p[k + 1] - p[k]).cross(axis).normalized()
	if normal.length_squared() < .5:
		return Quaternion.IDENTITY
	return Basis(normal, axis.cross(normal), axis).get_rotation_quaternion()


func hinge(index: int, a: Vector3, b: Vector3, length: float, u: float, floor_y: float, limit_y: float = INF) -> Vector3:
	var reference = Basis(hinge_start[index].slerp(hinge_end[index], u))
	var axis := (b - a).normalized()
	var pole = Quaternion(reference.z, axis) * reference.y
	# The deck moves down in rig space when the root is airborne.
	# Rotate around the endpoint axis to clear it. Clamping a joint's
	# height independently would stretch both links through a launch.
	var center = (a + b) * .5
	var radius = sqrt(maxf(0., length * length - a.distance_squared_to(b) * .25))
	var desired = center.y + pole.y * radius
	var constrained = clampf(desired, floor_y, maxf(limit_y, floor_y))
	if desired != constrained:
		var up = Y.slide(axis)
		var height = up.length() * radius
		if height > .0001:
			var amount = clampf((constrained - center.y) / height, -1., 1.)
			var side = axis.cross(up).normalized()
			if pole.dot(side) < 0.:
				side = -side
			pole = up.normalized() * amount + side * sqrt(1. - amount * amount)
	return center + pole * radius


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
	var bounce = maxf(0., age * (rim_bounce * impact_speed - .5 * G * age))
	hip.origin.y = start.hip.origin.y + (chord * (speed - .5 * G * chord) + bounce) / a.height
	var axis = hip.basis * start.chest.basis.y.slerp(rest.chest.basis.y, tilt)
	var bend = clampf((atan2(-axis.z, axis.y) - pitch) * .46, -.48, .48)
	# The waist winds up under the rotating trunk and releases as
	# the pads take load. An offset contact rolls the opposite hip.
	hip.basis = Basis(Vector3.BACK, recoil * settle) * Basis(X, bend * settle) * hip.basis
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
	# Resolve one normal impulse. Multiple plates can cross within a
	# single substep. The one that reaches the floor first sets the
	# rebound and sound, even when the opposite edge is moving faster.
	# Once seated, oppose the fastest remaining inward motion.
	var impact = first_pad < 0
	var first_offset := 0.
	var closing = 0.
	var slot = -1
	for i in back_pads.size():
		var y = center.y + (spine * back_pads[i]).y
		var approach = (pad_height[i] - y) / H
		pad_height[i] = y
		if y > .001 or approach <= 0.:
			continue
		var offset = clampf(y / approach, -H, 0.) if impact else 0.
		if offset < first_offset or (offset == first_offset and approach > closing):
			first_offset = offset
			closing = approach
			slot = i
	if slot < 0:
		return
	var radial = spine * back_pads[slot]
	var arm = minf(-.21, center.z + radial.z - hip.origin.z)
	var axle = spine.y.cross(radial).y
	# While the pelvis is falling it still carries part of the load.
	# Once seated, the same force has to turn the trunk around the hip.
	var mobility = .58 * (1. - smoothstep(-.046, .008, land))
	var inverse_mass = arm * arm + 2.7 * axle * axle + mobility
	var impulse = minf(8., closing) * (1. + (rim_bounce if impact else 0.)) / inverse_mass
	if impact:
		# Report left, right or center separately from which exposed
		# material hit first. A fin can break a fall on either side.
		var contact_x = back_pads[slot].x
		first_pad = 2 if absf(contact_x) < .11 else int(contact_x > 0.)
		first_shell = shell_slots[slot]
		closing_speed = closing * a.height
		catch_time = t + first_offset
		recoil_rate += clampf(-axle * impulse * .57, -2.6, 2.6)
	# Correct penetration about both axes using the rotational
	# effective mass. A shoulder on edge rolls the chassis flat.
	var depth = maxf(0., -pad_height[slot])
	var correction = .85 * depth / (inverse_mass - mobility)
	pitch += arm * correction
	twist += 2.7 * axle * correction
	var release = minf(2.4, closing_speed * .34)
	angular_speed = maxf(-release, angular_speed + arm * impulse)
	twist_speed = clampf(twist_speed + 2.7 * axle * impulse, -5., 5.)


func integrate(a):
	var t = physics_steps * H
	var land = t - a.fall_span
	var before = angular_speed
	# The bracing hand bears some of the weight as its elbow folds.
	# Transmit the support through the shoulder over the damper stroke.
	var load_age = t - post_time
	if load_age > 0. and load_age < .125 and catch_time < 0.:
		var support = post_speed * sin(PI * load_age / .125) * H
		angular_speed -= support * .85
		twist_speed += (2 * post - 1) * support * 1.9
	if land < 0.:
		if !thrown:
			var grip = 1. - smoothstep(.44, .91, t / a.fall_span)
			angular_speed += H * (G / a.height * (push_off * grip + maxf(0., sin(pitch)) * .84) - .92 * angular_speed)
		# A waist damper resists the upper body running ahead of the
		# pelvis. There is no horizontal hard stop in midair.
		var lead = pitch - stop_angle * t / a.fall_span
		angular_speed -= H * smoothstep(.12, .61, lead) * maxf(0., angular_speed) * (5.6 + 7. * winding)
	else:
		if land < H and catch_time < 0.:
			angular_speed += impact_speed * maxf(.54, sin(pitch)) * .88 / a.height
		if catch_time < 0.:
			angular_speed += H * G * maxf(.54, sin(pitch)) / (.58 * a.height)
		else:
			angular_speed += H * ((stop_angle - pitch) * 246. * damping - 17. * angular_speed)
	angular_speed = clampf(angular_speed, -3., 6.7)
	pitch += H * angular_speed
	var load = smoothstep(-.037, .082, land)
	roll_speed += H * ((stop_bank - bank) * (29. + 206. * load) - (6. + 18. * load) * roll_speed)
	bank += H * roll_speed
	# A glancing hook can wind the chassis nearly sideways. Unwind
	# against the turning pelvis before it lands edge-on, otherwise
	# the shoulder acts as a long lever and jacks the helmet back up.
	var seat = maxf(load, .40 * winding * smoothstep(.27, .65, t / a.fall_span))
	if catch_time >= 0.:
		seat = maxf(seat, smoothstep(0., .062, t - catch_time))
	twist_speed += H * ((stop_twist - twist) * (5. + 287. * seat) - (2.6 + 23. * seat) * twist_speed)
	# Before contact, dissipate the last part of a large unwind.
	# Otherwise the heavier turning shoulder can cross through neutral
	# while the chassis is still in the air and land on the wrong side.
	if land < 0. and winding > .0 and catch_time < 0.:
		var remaining = stop_twist - twist
		if remaining * twist_speed > 0.:
			var max_rate = absf(remaining) * 24.
			var damped = clampf(twist_speed, -max_rate, max_rate)
			twist_speed = lerpf(twist_speed, damped, winding)
	twist += H * twist_speed
	catch_pads(a, t, land)
	if land >= 0. and catch_time >= 0. and shoulder_contact < 0.:
		# Both the back assembly and the pelvis have now taken load.
		shoulder_contact = t
	recoil_rate -= H * (197. * damping * recoil + 16. * recoil_rate)
	recoil = clampf(recoil + H * recoil_rate, -.12, .12)
	neck_rate += (angular_speed - before) * .54 - H * (222. * neck + 17. * neck_rate)
	neck = clampf(neck + H * neck_rate, -.17, .17)


func anchor(a):
	base = a.pos
	facing = a.yaw
	first_boot = 1 - a.broken[5] if a.broken[5] >= 0 else a.stance.front


# One continuous motor effort from landing to recovery. Its private
# generator never draws from the referee, impact or attack streams.
func begin_count(seed_value: int, damage: float):
	motors = RandomNumberGenerator.new()
	motors.seed = seed_value
	fatigue = damage
	next_shift = wake
	brace_arm = post


func shift_weight(a, t):
	# A braced bot can change its grip without dropping back to the mat.
	# Short catches, extended drives and occasional complete collapses
	# have different durations. None is clocked by the referee.
	var strength = (1. - .18 * rise_load) * (1. - .22 * fatigue)
	var choice = motors.randf()
	if rise_time < .085 or (target_load < .15 and choice < .74):
		target_load = motors.randf_range(.22, .39) * strength
		next_shift = t + motors.randf_range(.34, .79) * (1. + .24 * rise_load)
	elif rise_time > .16 and choice < .22:
		target_load = 0.
		next_shift = t + motors.randf_range(.38, .60)
	elif choice < .77 or rise_time > .25:
		target_load = motors.randf_range(.055, .158) * strength
		next_shift = t + motors.randf_range(.22, .51)
	else:
		target_load = motors.randf_range(.16, .29) * strength
		next_shift = t + motors.randf_range(.21, .64)
	# Reposition the free hand under low load. The old support has to
	# stay down until the incoming hand is touching the floor.
	if rise_time < .185 and motors.randf() < .52:
		var other = 1 - brace_arm
		if other != a.broken[3] and other != a.broken[4]:
			brace_arm = other
	if a.broken[4] == brace_arm:
		target_load *= .83
	bridge_goal = motors.randf_range(.04, .98)
	reach_goal = 0. if bridge_goal > .76 else motors.randf_range(.26, .94)
	if motors.randf() < .47 and a.broken[5] < 0:
		first_boot = 1 - first_boot
	pull_goal = motors.randf_range(.25, .91)
	tuck_goal = motors.randf_range(.47, 1.) if target_load > .1 else motors.randf_range(.08, .47)


func struggle(a, t, dt):
	if t < wake or t >= a.fall_span + 10.:
		return
	if !working:
		anchor(a)
		working = true
	if t >= next_shift:
		shift_weight(a, t)
	# The spine carries velocity through a stall. Only a real return to
	# the back pads produces a landing sound. The last half-second after
	# the ninth unsuccessful roll lets the rig settle for a count-out.
	var fade = 1. - smoothstep(9.49, 9.98, t - a.fall_span)
	var falling = target_load == 0.
	var stiffness = 117. - 39. * rise_load
	var torque = (target_load - extension) * stiffness - extension_rate * 13.
	if falling:
		torque = -6.8 - extension_rate * 2.
	extension_rate = clampf(extension_rate + torque * dt, -1.87, 1.08)
	extension += extension_rate * dt
	if extension <= 0.:
		if extension_rate < -.68:
			impact_cue = -.15 * extension_rate * fade
		extension = 0.
		extension_rate = maxf(0., -.13 * extension_rate)
	rise_time = extension * fade
	a.down = 1. - smoothstep(0., 1., rise_time)
	var rate = 1. - exp(-dt * 7.7)
	bridge = lerpf(bridge, bridge_goal * fade, rate)
	tuck = lerpf(tuck, tuck_goal * fade, 1. - exp(-dt * 11.))
	for j in 2:
		var free = j != a.broken[3] and j != brace_arm and reaches[1 - j] < .012
		var goal = reach_goal if free else 0.
		reaches[j] = move_toward(reaches[j], goal, dt * (1.9 if free else 3.2))
		var pull = pull_goal if j == first_boot else pull_goal * .17
		pulls[j] = lerpf(pulls[j], pull, rate * .81)
	lean = lerpf(lean, (2. * brace_arm - 1.) * (1. - bridge * .72), rate)


func working_pose(a):
	var fade = 1. - smoothstep(9.49, 9.98, a.down_time - a.fall_span)
	if fade <= 0.:
		return rest
	var load = rise_time
	var roll = lean * load
	var p = rest.duplicate()
	var hip: Transform3D = rest.hip
	hip.origin += Vector3(.144 * lean, .084 + .151 * bridge, .23) * load
	hip.basis = Basis(X, load * 1.72) * hip.basis
	p.hip = hip
	var chest: Transform3D = rest.chest
	chest.basis = Basis.from_euler(Vector3(load * 1.39, roll * .6, -roll)) * chest.basis
	p.chest = chest
	var head: Transform3D = rest.head
	head.basis = Basis.from_euler(Vector3(.31 * tuck, -lean * .24 * tuck, roll * .48) * fade) * head.basis
	p.head = head
	var torso = hip * chest
	var arm = Spec.arm_scale[a.kit[3]] * .499
	var leg = Spec.leg_scale[a.kit[5]] * .595
	var blend = smoothstep(0., .16, a.down_time - wake) * fade
	for j in 2:
		var k = j * 8
		var s = 2 * j - 1
		var shoulder = torso * Vector3(Spec.span[a.kit[1]] * s, Spec.socket_y[a.kit[1]], 0)
		var reach = smoothstep(0., 1., reaches[j]) * fade
		var hand = rest[k + 2] + Vector3(-s * .294, .62, .27 + .31 * bridge) * reach
		var pole = rest[k + 1] - (rest[k] + rest[k + 2]) * .5
		pole += Vector3(s * .14, .06, -.045) * load
		var wrist = rest[k + 3]
		var elbow = rest[k + 1]
		for step in 2:
			hand = shoulder + (hand - shoulder).limit_length(arm * 1.994)
			elbow = Rig.joint(shoulder, hand, pole, arm)
			wrist = Rig.seat_wrist(elbow, hand, rest[k + 3], .34)
			var depth = Rig.cuff_depth(a.kit[3], (elbow - hand).normalized(), s) if a.broken[4] == j else (
				Rig.glove_depth(a.kit[4], Basis.from_euler(wrist).transposed().y)
			)
			hand.y = lerpf(rest[k + 2].y, depth + .003, blend) + .62 * reach
		p[k] = shoulder
		p[k + 1] = rest[k + 1].lerp(elbow, blend)
		p[k + 2] = hand
		p[k + 3] = Basis.from_euler(rest[k + 3]).slerp(Basis.from_euler(wrist), blend).get_euler()
		var socket = hip * Vector3(.166 * s, 0, 0)
		var foot = rest[k + 6]
		var pull = pulls[j] * fade
		foot.z -= maxf(0., foot.z - .138) * pull * (.53 + .16 * bridge)
		foot.y += .064 * sin(PI*pull)
		p[k + 4] = socket
		# Keep the same knee plane as the foot draws up. A fixed
		# forward hint goes singular when a long shin points through it.
		var line = rest[k + 6] - rest[k + 4]
		var bend = rest[k + 5] - (rest[k + 4] + rest[k + 6]) * .5
		var arc = Quaternion(line.normalized(), (foot - socket).normalized())
		p[k + 5] = Rig.joint(socket, foot, arc * bend, leg)
		p[k + 6] = foot
	return p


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
	impact_cue = 0.
	if t >= wake and (recover or rising):
		if !rising:
			# Freeze the floor under the resting pose. A shove during the
			# recovery should move the chassis relative to the contacts.
			rising = true
			if working:
				# Finish from the exact boot and hand placements at the
				# successful roll, even half way through a weight transfer.
				handoff = a.pose
				var choice = int(reaches.x > reaches.y) if maxf(reaches.x, reaches.y) > .012 else brace_arm
				if choice != a.broken[3]:
					post = choice
				if a.broken[5] < 0:
					first_boot = a.stance.front
			else:
				anchor(a)
			rise_begin = maxf(wake, t - dt)
			if working:
				# A count gives time to brace properly. A bot that has
				# already pulled a knee up can finish the drive sooner.
				var purchase = .48 * extension + .14 * pulls[first_boot]
				var cost = .194 * rise_load + .205 * fatigue
				if a.broken[5] >= 0:
					cost += .13
				rise_span = clampf(1.088 + cost - purchase, .965, 1.57)
		var last := rise_time
		# Load the arm before lifting the torso. A heavy chassis has a
		# longer wind-up and carries more momentum through extension.
		var phase = minf(1., (t - rise_begin) / rise_span)
		var tension = sin(PI * minf(1., phase / .49))
		rise_time = phase - (.009 + .012 * rise_load) * tension * tension
		if last < Rig.FRONT_SET and rise_time >= Rig.FRONT_SET:
			footfall = first_boot
		elif last < Rig.REAR_SET and rise_time >= Rig.REAR_SET and a.broken[5] < 0:
			footfall = 1 - first_boot
		a.down = 1. - smoothstep(0., 1., rise_time)
		a.balance = maxf(a.balance, .67)
	elif motors:
		struggle(a, t, dt)


# Friction impulse per unit mass, integrated over the part of the tick
# spent on each surface. The falling boot progressively unloads, the mat
# absorbs a fraction of the normal impulse, then sliding friction takes over.
func tread_loss(t: float, dt: float) -> float:
	if support_span <= 0. or t - dt >= support_span:
		return 0.
	var t0 = maxf(0., t - dt)
	var t1 = minf(support_span, t)
	return grip_coefficient * G * (t1 - t0) * (1. - .5 * (t0 + t1) / support_span)


func friction(t: float, span: float, dt: float) -> float:
	var age = t - span
	var loss = tread_loss(t, dt) + .68 * G * clampf(age, 0., dt)
	if age >= 0. and age < dt:
		loss += .19 * (1. + rim_bounce) * impact_speed
	return loss


# Integrate the incoming and outgoing travel separately across touchdown.
# An end-of-tick impact must not remove distance already travelled in air.
func coast(a, dt: float):
	var before = clampf(a.fall_span - (a.down_time - dt), 0., dt)
	var along = a.vel.normalized()
	var speed_in = a.vel.length()
	var loss = friction(a.down_time, a.fall_span, dt)
	var speed_out = maxf(0., speed_in - loss)
	var after = dt - before
	var drag = tread_loss(a.down_time, dt)
	var distance = before * .5 * (speed_in + maxf(0., speed_in - drag))
	if after > 0.:
		var speed_mat = maxf(0., speed_in - loss + .68 * G * after)
		distance += .5 * (speed_mat + speed_out) * minf(after, speed_mat / (.68 * G))
	a.pos += along * distance
	a.vel = along * speed_out


func join_rise(a, pose, dt):
	# A gathered heel can pass directly under the thigh. Transport the
	# bend plane rather than letting an almost parallel IK pole flip it.
	a.body.dt = dt
	for j in 2:
		var k = 8*j
		var hip = pose[k+4]
		var foot = pose[k+6]
		var hint = pose[k+5] - (hip+foot)*.5
		var pole = a.body.hinge(j+2,foot-hip,hint)
		pose[k+5] = Rig.joint(hip,foot,pole,.595*Spec.leg_scale[a.kit[5]])
		# The free glove passes close to the shoulder as the hand
		# comes around the knee. Preserve its elbow plane through that
		# turn and through the first tick in the standing guard.
		if j != post or rise_time > .47:
			var shoulder = pose[k]
			var hand = pose[k + 2]
			var bend = pose[k + 1] - (shoulder + hand) * .5
			var normal = a.body.hinge(j, hand - shoulder, bend.normalized())
			var elbow = Rig.joint(shoulder, hand, normal, .499 * Spec.arm_scale[a.kit[3]])
			pose[k + 1] = elbow
			pose[k + 3] = Rig.seat_wrist(elbow, hand, pose[k + 3], .34)
		elif dt > 0.:
			# The floor owns this chain until the knuckles unload.
			# Keep its live bend as the starting plane at release,
			# including when a failed rise changed the posting hand.
			Rig.accept_bend(a, pose, k, j, false)


func recovery(a, p, inv):
	p.rise_time = rise_time
	p.load_mass = clampf(a.mass / 135., .76, 1.28)
	# Initial support flows through the arm, then into the front boot.
	# Its strut compresses under the arriving mass, followed by a
	# damped return. Keep both support targets locked in floor space.
	var gather = smoothstep(.03, .25, rise_time) * (1. - smoothstep(.27, .49, rise_time))
	var drive = smoothstep(.28, .42, rise_time) * (1. - smoothstep(.43, .58, rise_time))
	var front = inv * (a.feet[first_boot] - a.pos) / a.height
	var arm = rest[8 * post + 2]
	var shift = arm.slide(Y) * (.043 * gather)
	shift += front.slide(Y).limit_length(.46) * (.073 * drive)
	# Don't sit directly on top of a planted ankle. Leave room to
	# fold the thick shin between heel and knee, then drive the hips
	# past the tread as the other leg accepts the remaining load.
	var crouch = smoothstep(.16, .402, rise_time) * (1. - smoothstep(.494, .796, rise_time))
	shift.z -= maxf(.031, .337 - front.z * .72) * crouch
	var age = maxf(0., rise_time - Rig.FRONT_SET)
	shift.y = -(.033 + .024 * rise_load) * exp(-9. * age) * sin(18. * age)
	shift.y *= 1. - smoothstep(.47, .58, rise_time)
	shift.y += .041 * crouch
	p.rise_shift = shift
	p.first_boot = first_boot
	p.rest_pose = handoff if working else rest
	p.post = post
	p.bare = a.broken[4] == post
	p.floor_pose = Transform3D(Basis(Y, facing - a.yaw), inv * (base - a.pos) / a.height)
	if rise_time < .61:
		# Keep turning forward from the live effort, including its
		# velocity. Interpolating a seated chassis back through a lying
		# pose here used to make it rock backwards on a successful roll.
		var start: Transform3D = p.floor_pose * p.rest_pose.hip
		p.ground_hip = start
		var ahead = (a.down_time - rise_begin) * exp(-6.3 * (a.down_time - rise_begin))
		var momentum = clampf(extension_rate, -.46, 1.08) * ahead
		p.ground_chest = Basis(X, 3.11 * momentum) * start.basis * p.rest_pose.chest.basis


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
	var head: Transform3D = start.head.interpolate_with(rest.head, tilt)
	head.basis = Basis(X, neck * settle) * head.basis
	p.head = head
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
		# The helmet lags the shoulder on a hard landing. Check this
		# tick's bearing as well as the fixed angular impulse pads.
		var contact_point = offset + Mat.deepest(spine, head, Mat.shape(a.kit[1], Mat.CHEST), Mat.shape(a.kit[0], Mat.HEAD))
		if floor_y + contact_point.y < .002 and contact_point.z < -.15:
			fix = maxf(fix, atan2(.002 - floor_y - contact_point.y, -contact_point.z))
		if fix > 0.:
			var contact = Basis(X, fix)
			spine = contact * spine
			hip.basis = contact * hip.basis
	chest.basis = hip.basis.transposed() * spine
	hip = Transform3D(Basis(Y, heading - turned), Vector3.ZERO) * hip
	p.hip = hip
	p.chest = chest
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
			if a.kit[3] in [1, 3] and a.broken[3] != j and pass_index == 0 and shoulder.y < .57:
				# Swept fairings can brace on the deck behind the pivot.
				# Their support depends on the solved elbow.
				var tip = Mat.shaft(a.kit[3], Mat.ARM, j, shoulder, p[k + 1])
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
	var vy = hand_speed[j]
	var accel = hand_gravity[j]
	if !bracing:
		# The loose arm swings on past the pelvis when the first pad
		# catches. Use its own incoming speed and measured contact loss.
		var age = maxf(0., t - catch_time) if catch_time >= 0. else 0.
		var follow = age * exp(-12. * age) * (1. - smoothstep(.17, SETTLE, land))
		hand += Vector3(.21 * s, 0., -.32) * minf(8., closing_speed) * follow
	var gap = drop_height(maxf(0., initial), vy, accel, t, .062 if bracing else .153)
	hand.y = floor_y + (gap * (1. - smoothstep(.074, SETTLE, land)) - a.air) / a.height
	# A nearly straight arm has little bending leverage. Bound the
	# rate of folding when an interrupted spin carries its socket away.
	var arm = hand - shoulder
	# When a checked glove is trapped against the shoulder the
	# endpoint axis is nearly undefined. Route the wrist around the
	# shell as the socket drops, before solving the elbow bend.
	var socket_clearance = .34 + .07 * (length - .5)
	if arm.length_squared() < .36:
		var free = smoothstep(0., .14, t) * (1. - smoothstep(.7, 1., reach))
		var outside = Vector3(s * .92, -.28, .56).normalized()
		var amount = (1. - smoothstep(.24, .60, arm.length())) * free
		arm += outside * amount * maxf(0., socket_clearance - arm.dot(outside))
	var flex = flex_start[j] + t * 7.8
	if flex < PI * .5:
		var minimum = 2. * length * cos(flex)
		if arm.length_squared() < minimum * minimum:
			arm = arm.normalized() * minimum
	# A glove crowded back against its socket has very little leverage.
	# Rotating the entire elbow plane with that short ray could throw
	# the elbow from behind the back to in front of the face in one
	# tick. Release the interrupted plane with the falling arm's weight.
	var bend = smoothstep(0., .94, u)
	if arm.length_squared() < .49 and t < .24:
		var reference := Basis(hinge_start[j * 2].slerp(hinge_end[j * 2], bend)).z
		var angle := reference.angle_to(arm)
		var reach_factor := smoothstep(.12, .69, arm.length())
		var turn_limit := smoothstep(.035, .211, t)
		# A short radius has almost no leverage on the elbow. Release
		# the plane with a continuous gain instead of chasing a wrist
		# past the socket and hitting an angular stop on the other side.
		var travel := lerpf(turn_limit, 1., reach_factor * reach_factor)
		if angle > .001 and travel < 1.:
			arm = reference.slerp(arm.normalized(), travel) * arm.length()
	# Ease into full extension. A hard reach clamp produces an
	# unbounded angular velocity as the elbow opens straight.
	var over = arm.length() - length * 1.75
	if over > 0.:
		var limit = length * .244
		var reach_limit = length * 1.75 + limit * over / (limit + over)
		var cushion = smoothstep(0., .13, t) * (1. - smoothstep(.87, 1., reach))
		arm = arm.limit_length(lerpf(length * 1.994, reach_limit, cushion))
	hand = shoulder + arm
	# A swept Vector fin can lever the torso off the floor if its
	# elbow folds above the shoulder. Roll it outwards as it lands.
	var floor_y_local = .168 - a.air / a.height
	var limit_y = INF
	if a.kit[3] == 3:
		var clearance = maxf(0., shoulder.y - floor_y_local - .125)
		limit_y = shoulder.y + clearance * .51
	var elbow = hinge(j * 2, shoulder, hand, length, bend, floor_y_local, limit_y)
	var wrist = Basis.from_euler(start[k + 3]).slerp(Basis.from_euler(rest[k + 3]), reach)
	wrist = transported.slerp(Basis.IDENTITY, reach) * wrist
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
			elbow = hinge(j * 2, shoulder, hand, length, bend, floor_y_local, limit_y)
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
	# Keep the patch stationary until the sole actually unloads.
	# A hard backward launch has to release sooner to avoid stretching.
	var trail = smoothstep(.09, .55, -ankle.z)
	var delay = .34 - .21 * sweep if free else .62 - .13 * trail - .21 * sweep
	delay *= (1. - raised) * (1. - .43 * smoothstep(1.7, 3.4, skid))
	if thrown:
		delay = 0.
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
		var release = delay * a.fall_span
		var flick = (1.59 + .25 * skid + .84 * sweep + .21 * absf(heading)) * (1. - raised)
		gap = drop_height(initial, vy + flick, G, maxf(0., t - release), .138)
	else:
		# The support rolls off its heel, clears the mat and then
		# lands under gravity. Never skate it along the floor.
		var lift_speed = (.84 + .12 * skid) * (1. - raised)
		gap = drop_height(initial, vy + lift_speed, G, maxf(0., t - delay * a.fall_span), .09)
	gap *= 1. - smoothstep(.113, SETTLE, land)
	foot.y = heel + (gap - a.air) / a.height
	foot.z -= minf(.27, gap * .49) * reach
	# Swing about the tread that actually touches. The toe of an
	# interrupted kick and the folded heel rarely have the same depth.
	var bearing = Basis.from_euler(start[k + 7])
	if !thrown:
		bearing = Basis(Y, yaw - a.yaw) * bearing
	p[k + 7] = bearing.slerp(Basis.from_euler(rest[k + 7]), reach).get_euler()
	if foot.y + a.air / a.height < .38:
		heel = maxf(heel, Mat.depth(a.kit[5], Mat.BOOT, j, p[k + 7]) - .004)
		foot.y = maxf(heel - a.air / a.height, foot.y)
	foot = hip + (foot - hip).limit_length(length * 1.994)
	foot.y = maxf(heel - a.air / a.height, foot.y)
	p[k + 4] = hip
	p[k + 5] = hinge(j * 2 + 1, hip, foot, length, smoothstep(0., .94, u), .168 - a.air / a.height)
	p[k + 6] = foot
