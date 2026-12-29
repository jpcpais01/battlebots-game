extends RefCounted
# In fighter space, +Z is forward. Each step solves one skeleton that is shared
# by the visible assemblies, collision shapes and replay recorder.
const Integrity = preload("res://integrity.gd")
const MatContact = preload("res://mat_contact.gd")
const FootSpace = preload("res://foot_space.gd")
const Spec = preload("res://spec.gd")
const V = Vector3.ZERO
const Y = Vector3.UP
const Z = Vector3.BACK
const X = Vector3.RIGHT
const DOME := [.19, .175, .217, .18, 0., .192, .181]
const CHEST := [.276, .24, .307, .223, 0., .286, .258]
const STERNUM := Vector3(0., .375, .047)
const HUB := Vector3(0., .205, .05)
const COLUMN := .37
const VISOR := Vector3(0., .047, .046)
const BOXING := ["Jab", "Cross", "Hook", "Uppercut", "Overhand", "Body hook"]
const ARM_DRIVES := BOXING + ["Piston Punch", "Lance Strike", "Arc Flash", "Pile Driver", "Elbow", "Crosscut", "Lift Hook"]
const ROUND_KICKS := ["Low kick", "Body kick", "High kick"]
const BALL := .23
const TOE := [.251, .253, .255, .296, 0., .26, .271]
const STAGGER_BLEND := .15
const LIFT_START = .46
const CHAIN_AT = .862
# The stance and the footfall track use the same normalized contact times.
const FRONT_SET := .334
const REAR_SET := .765


static func joint(a: Vector3, b: Vector3, hint: Vector3, len: float) -> Vector3:
	var d = b - a
	var pole = hint.slide(d.normalized()).normalized() if d != V else hint.normalized()
	var center = (a + b) * .5
	var radius = sqrt(maxf(.001, len * len - d.length_squared() * .25))
	if center.y + pole.y * radius < .168:
		# Rotate the bend around the socket-to-wrist line. Moving
		# just the elbow vertically changes both shaft lengths.
		var ray = d.normalized()
		var up = Y.slide(ray)
		var height = up.length() * radius
		if height > .0001:
			var amount = clampf((.168 - center.y) / height, -1., 1.)
			var out = ray.cross(up).normalized()
			pole = up.normalized() * amount + out * sqrt(1. - amount * amount) * (-1. if pole.dot(out) < 0. else 1.)
	return center + pole * radius


static func project_chain(p: Dictionary, link: int, leg: bool, length: float, index: int, normal: Vector3, correction: float):
	var socket: Vector3 = p[link]
	var hinge: Vector3 = p[link + 1]
	var end: Vector3 = p[link + 2]
	# Project the contact on the two joint tangents. The distal
	# segment yields more easily than the heavier upper one. A knee
	# contact has no leverage over the shin, a shin contact has half,
	# a boot contact has both. Both shafts retain their real length.
	var leverage = 1. if index == 0 else (0. if index == 2 else (.52 if leg else .53))
	var upper = (hinge - socket).normalized()
	var lower = (end - hinge).normalized()
	var u = normal.slide(upper)
	var v = normal.slide(lower) * leverage
	var inverse = .52 * u.length_squared() + v.length_squared()
	if inverse > .061 or leverage == 0.:
		var displace = correction / maxf(.04, inverse)
		var thigh = upper * length - (u * (.52 * displace)).limit_length(.092)
		var shin = lower * length - (v * displace).limit_length(.145)
		hinge = socket + thigh.normalized() * length
		end = hinge + shin.normalized() * length
	else:
		# A straight, axially loaded limb must buckle before it can
		# retract. Keep the existing side of the bend.
		var pole = hinge - (socket + end) * .5
		end = socket + (end - normal * correction - socket).limit_length(1.994 * length)
		hinge = joint(socket, end, pole, length)
	if leg and end.y < .125:
		var pole = hinge - (socket + end) * .5
		end.y = .125
		hinge = joint(socket, end, pole, length)
	p[link + 1] = hinge
	p[link + 2] = end
	if !leg:
		p[link + 3] = seat_wrist(hinge, end, p[link + 3], .37)


static func accept_bend(a, p: Dictionary, link: int, side: int, leg: bool):
	var bearing = side + (2 if leg else 0)
	var axis = (p[link + 2] - p[link]).normalized()
	var bend = (p[link + 1] - p[link]).slide(axis)
	if bend.length_squared() > .0001:
		a.body.axes[bearing] = axis
		a.body.bends[bearing] = bend.normalized()


# The ankle socket is above and behind the striking face. Ground
# against the turned boot, including its outboard edge during sweeps.
# Keep both shafts at full length and let the tread take up a few mm.
static func seat_boot(p: Dictionary, j: int, maker: int) -> float:
	var k := 4 + 8 * j
	var toe: Vector3 = p[k + 2]
	if toe.y > .38:
		return 0.
	var orientation: Vector3 = p[k + 3]
	if absf(orientation.x) + absf(orientation.z) < .001:
		return 0.
	var gap := MatContact.depth(maker, MatContact.BOOT, j, orientation) - .004 - toe.y
	if gap <= .005:
		return 0.
	var pole: Vector3 = p[k + 1] - (p[k] + toe) * .5
	toe.y += gap
	p[k + 1] = joint(p[k], toe, pole, .595 * Spec.leg_scale[maker])
	p[k + 2] = toe
	return gap


# Stop the outer housing on the swept surface. The telescoping ram
# takes axial compression first. Then solve the wrist, forearm and
# remaining extension as one link, preserving the actual wrist bend.
static func seat_contact(a, side: int, target: Vector3):
	var p: Dictionary = a.pose
	var k := 8 * side
	var shoulder: Vector3 = p[k]
	var elbow: Vector3 = p[k + 1]
	var wrist := Basis.from_euler(p[k + 3])
	if p.ram > 0. and a.broken[4] != side:
		var travel := wrist.z.dot(target - p[k + 2]) - .063
		p.ram -= minf(.102, maxf(0., p.ram - maxf(0., travel)) * .82)
		if !a.follow.is_empty():
			a.follow.stroke = p.ram
	var tip: float = 0. if a.broken[4] == side else .063 + p.ram
	var length: float = .499 * Spec.arm_scale[a.kit[3]]
	var lower: Vector3 = (p[k + 2] - elbow).normalized() * length + wrist.z * tip
	var distal := lower.length()
	# Solve the unequal links in the plane transported from the live
	# elbow. Near full extension keep the same side of the bend.
	var old := (elbow + lower - shoulder).normalized()
	var ray := target - shoulder
	var axis := ray.normalized() if ray.length_squared() > .000001 else old
	if axis == V:
		axis = Z
	var span := clampf(ray.length(), absf(length - distal) + .0005, length + distal - .001)
	var along := (length * length - distal * distal + span * span) / (2. * span)
	var pole := (elbow - shoulder).slide(old)
	if pole.length_squared() > .000001 and old != V:
		pole = Quaternion(old, axis) * pole.normalized()
	else:
		pole = Vector3(2 * side - 1, -1., -.3).slide(axis).normalized()
		if pole == V:
			pole = axis.cross(Z).normalized()
	elbow = shoulder + axis * along + pole * sqrt(maxf(0., length * length - along * along))
	target = shoulder + span * axis
	wrist = Basis(Quaternion(lower.normalized(), (target - elbow).normalized())) * wrist
	var hand := target - wrist.z * tip
	p[k + 1] = elbow
	p[k + 2] = hand
	p[k + 3] = wrist.get_euler()
	accept_bend(a, p, k, side, false)
	a.body.guard[side].constrain(hand)
	if a.motor.has("pos"):
		a.motor.pos = hand


# Two different response times for the load-bearing spine and free hands.
# Integrate the change of velocity, including collision and fence impulses.
# Both springs live in world space so turning does not rotate their momentum.
static func balance(a, dt: float):
	var change = (a.vel - a.last_vel).limit_length(2.9)
	a.last_vel = a.vel
	var weight = 135. / a.mass
	# Leg suspension stores the vertical part of a check or footfall.
	# The heavier chassis takes longer to rebound from the same load.
	if a.down > 0.:
		a.sink = 0.
		a.sink_speed = 0.
	elif a.sink != 0. or a.sink_speed != 0.:
		# Exact critically damped response between successive impulses.
		var frequency = 11.25 * sqrt(weight)
		var decay = exp(-frequency * dt)
		var travel = (a.sink_speed + frequency * a.sink) * dt
		a.sink_speed = (a.sink_speed - frequency * travel) * decay
		a.sink = minf(.165, (a.sink + travel) * decay)
		if absf(a.sink) < .0002 and absf(a.sink_speed) < .004:
			a.sink = 0.
			a.sink_speed = 0.
	var effort = a.drive * .019 + a.vel * .031
	var tilt = (effort - a.pressure * .105).limit_length(.224)
	a.lean_vel += ((tilt - a.lean) * (194. * weight) - a.lean_vel * 21.) * dt
	a.lean = (a.lean + a.lean_vel * dt).limit_length(.23)
	var rate = [14., 18., 12., 15., 13., 13., 16.8][a.kit[4]]
	a.lag_vel -= change * .84
	a.lag_vel -= (a.lag * rate + a.lag_vel * 1.37) * rate * dt
	a.lag = (a.lag + a.lag_vel * dt).limit_length(.135)


# Approximate the mass distribution with the solved collision centers.
# Missing segments contribute no lever arm. Work relative to the pelvis
# so a shift of the root cannot be counted a second time as limb speed.
static func mass_offset(a, vol):
	var points = vol[0]
	var hip = points[2]
	var offset = (points[1] - hip) * .31 + (points[0] - hip) * .09
	for k in [0, 9]:
		if vol[1][k + 5] > 0.:
			offset += (points[k + 5] - hip) * .062
			if a.broken[4] != int(k > 0):
				offset += (points[k + 7] - hip) * .048
		if vol[1][k + 8] > 0.:
			offset += (points[k + 8] - hip) * .079
			offset += (points[k + 10] - hip) * .069
	return offset


# The capture point is where the support must move to brake a falling
# inverted pendulum. Filter the internal velocity to reject motor chatter.
# Planned footsteps can already cover part of the extrapolated excursion.
static func rebalance(a, dt: float, kicking: bool):
	if a.down > 0. or a.feet.is_empty() or a.vol.is_empty():
		a.unsteady = 0.
		a.load_error = 0.
		a.reach_back = V
		a.catch_step = V
		a.mass_rate = V
		return
	var single = a.broken[5] >= 0
	var free = a.broken[5] if single else a.step
	var airborne = (single and a.step >= 0) or kicking and a.clock >= lift_time(a) and a.clock < reset_time(a)
	if free < 0 and (airborne or (a.blend_kick and a.clock < a.blend_time)):
		free = int(a.side > 0)
	var offset = mass_offset(a, a.vol)
	var drift = (offset - a.mass_offset) / maxf(.001, dt)
	a.mass_offset = offset
	a.mass_rate = a.mass_rate.lerp(drift.limit_length(1.48), 1. - exp(-14. * dt))
	var center = a.vol[0][2] + offset + a.vel * dt
	var projected = center + (a.vel + a.mass_rate) * sqrt(maxf(.5, center.y) / 9.81)
	# Resolve projected load against the tread, not the ankle
	# socket. A rolling boot moves its pressure toward the toe.
	# Compare the planned landing on the same horizontal plane.
	var support = foot_pressure(a, 1 - free) if free >= 0 else Geometry3D.get_closest_point_to_segment(
		projected.slide(Y), foot_pressure(a, 0).slide(Y), foot_pressure(a, 1).slide(Y)
	)
	if single and a.step >= 0:
		support = a.landing
	var outside = (projected - support).slide(Y) / a.height
	var gap = outside.length()
	var need = outside
	if a.step >= 0 and !single:
		var contact = a.landing + Basis(Y, a.landing_yaw).z * .055 * a.height
		need = (projected.slide(Y) - Geometry3D.get_closest_point_to_segment(
			projected.slide(Y), support.slide(Y), contact.slide(Y))) / a.height
	# A moving gait intentionally leads the supporting foot. Only the
	# unplanned component needs a corrective reach during an approach.
	var walking = a.state in ["Step", "Circle", "Angle", "Retreat"]
	if walking:
		var advance = a.vel.limit_length(2.4) * .24
		need -= advance.limit_length(maxf(0., need.dot(advance.normalized())))
	var risk = smoothstep(.18, .64, need.length()) if single else smoothstep(.32, .9, need.length())
	a.load_error = lerpf(a.load_error, risk, 1. - exp(-dt * (14. if risk > a.load_error else 8.)))
	# A leg swinging freely cannot arrest a fall. Spend stability until
	# the boot actually gets under the load, especially on a missed kick.
	a.balance = maxf(0., a.balance - a.load_error * dt * (.82 if airborne else .59))
	var catch_target = need.limit_length(.36) * (a.load_error * .78 * a.height)
	a.catch_step = a.catch_step.lerp(catch_target, 1. - exp(-dt * 13.))
	var target = V
	var spread = .49 if airborne else .6
	if walking:
		spread *= smoothstep(.52, 1., risk)
	if single:
		spread = .92
	var instability = maxf(a.unsteady, a.load_error * spread)
	if gap > .14:
		target = outside.normalized() * minf(1., (gap - .14) * 1.49) * instability
	a.unsteady = maxf(0., a.unsteady - dt * (2.6 if gap > .39 else 6.))
	var rate = 18. if target.length_squared() > a.reach_back.length_squared() else 10.
	a.reach_back = a.reach_back.lerp(target, 1. - exp(-rate * dt))
	if a.reach_back.length_squared() < .00001 and a.unsteady <= 0.:
		a.reach_back = V


# Limit the landing relative to the loaded ankle. Use the predicted
# heading so the trailing leg opens the stance before a tight pivot.
static func place_step(a, goal: Vector3, j: int, yaw: float, fighters: Array = [], facing := 0.) -> Vector3:
	var support: Vector3 = a.feet[1 - j]
	var right := Basis(Y, yaw).x
	var side := 2 * j - 1
	var span := goal - support
	var width := span.dot(right) * side
	var minimum: float = [.349, .304, .435, .298, 0., .38, .334][a.kit[5]] * a.height
	span += right * side * maxf(0., minimum - width)
	if !fighters.is_empty():
		goal = FootSpace.reserve(a, fighters, support + span, j, facing, right, minimum)
		span = goal - support
		span += right * side * maxf(0., minimum - span.dot(right) * side)
	return support + span.limit_length(1.147 * a.height)


# Integrate a smooth push, free swing and brake. The middle of a
# long catch step no longer accelerates right up to the apex.
static func swing_progress(phase: float) -> float:
	const RAMP := .34
	var t := minf(phase, 1. - phase)
	var travel := t - .5 * RAMP
	if t < RAMP:
		var u := t / RAMP
		travel = RAMP * u * u * u * (1. - .5 * u)
	travel /= 1. - RAMP
	return travel if phase < .5 else 1. - travel


# Position the rolling foot about the tread of the fitted boot.
# The unrolled ankle stored in feet[] remains the world anchor.
static func heel_offset(kit: int, yaw: float, pitch: float) -> Vector3:
	var pivot := Vector3(0., -.123, TOE[kit])
	return Basis(Y, yaw) * (pivot - Basis(X, pitch) * pivot)


# Standing load acts near midsole. A rising heel puts pressure onto
# the fixed tread, and a turning kick bears on the ball of the foot.
static func foot_pressure(a, j: int) -> Vector3:
	var forward = Basis(Y, a.foot_yaw[j]).z
	var toe = TOE[a.kit[5]]
	var center = lerpf(.055, toe, smoothstep(0., .14, a.heel[j]))
	if j != int(a.side > 0) and !a.pose.is_empty():
		var yaw = a.yaw + a.pose[7 + 8 * j].y
		var swivel = absf(angle_difference(a.foot_yaw[j], yaw))
		center = lerpf(center, BALL, smoothstep(0., .18, swivel))
	return a.feet[j] + (forward * center - Y * .123) * a.height


# A low shot can take the tread out from under the fighter. Compare
# the component across the mat with the weight and downward impulse
# borne by this leg. A pinned sole stays put and loads the suspension.
static func buckle(a, j: int, point: Vector3, impulse: Vector3, committed: bool):
	if a.down > 0. or a.air > 0. or a.held or a.grabbed or a.feet.is_empty():
		return
	var index := j * 8 + 6
	var dv: Vector3 = impulse / a.mass
	var lever := 1. - smoothstep(.295, 1.12, point.y / a.height)
	var level := lerpf(.29, 1., lever)
	var inv := Basis(Y, -a.yaw)
	var kick := inv * dv
	var side := j * 2 - 1
	# Roll the belt towards the collapsing strut, with the shoulders
	# still carrying their prior inertia. Don't add another root impulse.
	var crush := minf(1.7, maxf(0., -dv.y) + .36 * dv.slide(Y).length())
	if a.step != j and a.pose[index].y <= .16:
		a.body.belt.velocity.z -= side * crush * 2.67
		a.body.spine.velocity.z += side * crush * 1.47
		a.body.center.velocity.y -= crush * .84
		a.body.spine.velocity.x += clampf(-kick.z * .89, -1.76, 1.76)
	if a.broken[5] >= 0 or a.blend_kick or committed:
		return
	if a.step >= 0:
		# A boot already swinging can be knocked off its landing.
		# Never unload the only remaining support.
		if a.step == j:
			var spare: float = a.step_time * (1. - a.phase)
			var drift := (dv.slide(Y) * level * spare).limit_length(.235 * a.height)
			a.landing = place_step(a, a.landing + drift, j, a.yaw)
		return
	var loaded := foot_pressure(a, j)
	var other := foot_pressure(a, 1 - j)
	var span := (loaded - other).slide(Y)
	var center: Vector3 = a.vol[0][2] + a.mass_offset
	var share := clampf((center - other).dot(span) / maxf(.012, span.length_squared()), 0., 1.)
	var grip := .82 * maxf(0., share * 9.81 * .066 - dv.y)
	var sweep := dv.slide(Y)
	var speed := sweep.length() * level - grip
	if speed < .236 or a.pose[14 - 8 * j].y > .15:
		return
	var lift := smoothstep(.18, 1.75, speed)
	var release := minf(4.32, speed * 2.66)
	# Once the tread lets go some of the angular load is carried
	# away in the translation of the boot, less through the knee.
	a.body.kickback[j + 2] *= 1. - .36 * lift
	a.body.scuff = sweep.normalized() * release
	a.body.scuff.y = (1.51 + 1.97 * lift) * a.height
	a.step = j
	a.start_foot = a.feet[j]
	a.start_yaw = a.foot_yaw[j]
	a.start_heel = a.heel[j]
	a.phase = 0.
	a.step_time = .149 + .113 * lift
	a.landing = place_step(a, a.start_foot + (sweep * .172).limit_length(.57 * a.height), j, a.yaw)
	a.landing_yaw = a.start_yaw
	a.unsteady = maxf(a.unsteady, .37 + .63 * lift)


# One tread has no partner to accept the load. Compress on the planted
# sole, launch, coast without steering, then absorb the vertical impulse.
# Flight lives in the solved pose so throw height stays independent.
static func single_support(a, dt, rot, center, fighters: Array):
	var j = 1 - a.broken[5]
	var side = 2 * j - 1
	var scale1 = a.height
	var yaw = a.yaw + .125 * side
	var seat = center + rot.x * (.105 * side * scale1)
	var speed = a.vel.length()
	var error = (seat - a.feet[j]).slide(Y)
	var drift = (error + .13 * a.vel + a.catch_step).length() / scale1
	a.heel = Vector2.ZERO
	a.roll = 0.
	a.hop_wait = maxf(0., a.hop_wait - dt)
	var lift = 0.
	var crouch = 0.
	if a.held:
		a.preload_time = 0.
	if a.step < 0:
		# Keep the sole fixed through small hip turns. Open the foot
		# toward the new heading only when the tread clears the floor.
		var pivot = absf(angle_difference(a.foot_yaw[j], yaw))
		# A planted boot can drive the hand. Defer a small pivot until
		# recoil, but still recover from being knocked off the support.
		# Preserve the only drive contact through the stroke. If the
		# return is off balance, spend the compression on a catch then.
		var bracing = (a.state in ARM_DRIVES or a.state == "Solar Flare") and a.clock < a.entry + a.exit
		if bracing:
			a.preload_time = 0.
		var chase = !bracing and (drift > .19 or pivot > .54)
		if a.hop_wait <= 0. and (chase or a.preload_time > 0.) and !a.held:
			var duration = lerpf(.137, .061, smoothstep(.2, .61, drift))
			a.preload_time += dt
			var wind = minf(1., a.preload_time / duration)
			crouch = -.067 * sin(PI * wind) * (.66 + .34 * a.balance)
			if wind >= 1.:
				a.step = j
				a.phase = 0.
				a.preload_time = 0.
				a.start_foot = a.feet[j]
				a.start_yaw = a.foot_yaw[j]
				var spring = sqrt(135. / a.mass) * (.78 + .22 * a.balance)
				var up = (.62 + .51 * smoothstep(.14, .67, drift)) * spring
				a.step_time = clampf(2. * up / 9.81, .122, .237)
				a.landing_yaw = yaw + clampf(a.turn_rate * a.step_time, -.42, .42)
				var follow = (a.vel * .076 + a.catch_step * .52).limit_length(.23 * scale1)
				a.landing = seat + a.vel * a.step_time + follow
				var clear = FootSpace.reserve(a, fighters, a.landing, j, a.landing_yaw, rot.x, 0.)
				a.landing += (clear - a.landing).limit_length(.22 * scale1)
				a.drive = V
				a.pressure = V
	else:
		a.phase = minf(1., a.phase + dt / a.step_time)
		var x = a.phase
		var swing = swing_progress(x)
		# Ballistic rise plus active knee flexion. An impact can move the
		# body off its planned landing, but cannot steer it back midair.
		lift = 4.905 * a.step_time * a.step_time * x * (1. - x)
		var gather = sin(PI * x)
		a.feet[j] = a.start_foot.lerp(a.landing, swing) + Y * (lift + .081 * gather * scale1)
		a.foot_yaw[j] = lerp_angle(a.start_yaw, a.landing_yaw, swing)
		a.roll = gather * (.26 - .41 * x)
		if x >= 1.:
			a.last_step = j
			a.step = -1
			a.hop_wait = .087 + .048 * (1. - a.balance)
			var miss = (seat - a.landing).slide(Y).length() / scale1
			a.balance = maxf(0., a.balance - .22 * smoothstep(.19, .58, miss))
			a.sink_speed += (4.905 * a.step_time + minf(.68, .21 * speed)) / scale1
	# Load the actual ankle, including the first catch after amputation.
	var anchor = a.feet[j] if a.step < 0 else a.landing
	var correction = (rot.inverse() * (anchor - seat)).slide(Y) / scale1
	var load = correction.limit_length(.39) * (.42 if a.step < 0 else .19)
	load.y = crouch + lift / scale1
	return load


static func plant(a, dt, kicking = false, tie = null, fighters: Array = []):
	var rot = Basis(Y, a.yaw)
	balance(a, dt)
	# Jets unload the contacts. Stale world anchors during a burst or
	# a fast touchdown would pull the hips back behind the chassis.
	var sliding = a.has("sky") and a.down == 0. and (
		a.sky.blur > .045 or a.vel.length_squared() > 10.89 or (a.sky.land > 0. and a.vel.length_squared() > 5.29)
	)
	if !sliding and !(a.has("sky") and a.sky.fly):
		rebalance(a, dt, kicking)
	else:
		a.load_error = 0.
		a.catch_step = V
		a.reach_back = V
		a.mass_offset = mass_offset(a,a.vol)
		a.mass_rate = V
	var legs = a.kit[5]
	var stance = Vector3([.31, .246, .396, .238, 0., .349, .277][legs], 0, -[.32, .37, .229, .406, 0., .272, .381][legs])
	var front: int = a.stance.front
	var rear := 1 - front
	var changing: bool = a.stance.plan != front
	var orientation: int = 1 - 2 * a.stance.plan
	stance.z *= orientation
	if changing:
		# Take the first tread just beyond square, not the entire
		# stagger in a single stride. The trailing foot completes the arc.
		stance.z *= .81
		stance.x += .048
	if a.broken[5] >= 0:
		stance = Vector3(.105, 0, 0)
	var center = a.pos + Y * (.125 * a.height)
	var spread = rot * stance * a.height
	if a.down > .05 and a.fall and a.fall.rising:
		# The last stance chosen before the push is now planted.
		return
	if a.feet.is_empty() or a.down > .05 or a.air > 0. or sliding:
		a.feet = [center - spread, center + spread]
		a.body.scuff = V
		a.foot_yaw = [a.yaw - .255, a.yaw + .255]
		a.step = -1
		a.last_step = -1
		a.preload_time = 0.
		a.hop_wait = .105
		a.roll = 0.
		a.heel = Vector2.ZERO
		a.pressure = V
		a.transfer = V
		a.load_rate = V
		a.stride_rate = 0.
		a.stride_twist = 0.
		a.turn_lag = 0.
		return

	# A missing boot cannot request a catch-up step or constrain the hips.
	if a.broken[5] >= 0:
		a.body.scuff = V
		var absent = a.broken[5]
		a.feet[absent] = center + spread * (2 * absent - 1)
		if a.down > 0.:
			return
		if a.step == absent:
			a.step = -1
		var lone = single_support(a, dt, rot, center, fighters)
		suspend(a, rot, dt, lone, 0.)
		# Vertical displacement follows the ballistic arc, not the lateral spring.
		a.transfer.y = lone.y
		a.load_rate.y = 0.
		return
	# A sweep can catch a pilot just as a planted kick starts.
	# Let the loaded tread slip under extreme shear rather than
	# stretching the leg to reach an anchor metres behind the hip.
	if a.has("sky") and a.down == 0.:
		for j in 2:
			var from_hip = a.feet[j] - center
			a.feet[j] = center + from_hip.limit_length(.92*a.height)
	var speed = a.vel.length()
	var tempo: float = [.231, .188, .248, .214, 0., .227, .202][legs]
	var duration = tempo / (1. + speed * .159)
	# Open sideways for a shuffle. Preserve the lead/rear stagger on
	# a forward drive and widen the catch after a strong deflection.
	# Only swing targets change. The loaded tread stays on its mark.
	var across = smoothstep(.34, 1.77, absf(a.vel.dot(rot.x)))
	var spread_out = .083 * across + .107 * a.unsteady
	spread += (rot.x * spread_out + rot.z * (.084 * across * orientation)) * a.height
	var until_lift = lift_time(a) - a.clock if kicking else INF
	var locked = kicking and until_lift < duration + .025
	var pry = Vector2.ZERO
	if tie:
		pry = tie.heels(a.grabbed)
		locked = tie.throwing and tie.pull > .92
	# sample() clears this after the settling tick. Starting a catch
	# step on that very tick used to skip the landing altogether.
	var recovering = a.blend_kick
	# Set the front boot before a hand strike, allowing a shorter step
	# with a jab. An urgent catch can still break the stance.
	var striking = a.state in ARM_DRIVES
	var set_time = a.entry + .24 * a.exit - a.clock
	var braced = striking and set_time <= duration and a.clock <= swing_end(a)
	# A lead knee has no driving range with the other boot stranded
	# behind the hips. Gather the support tread before lifting. This
	# uses the ordinary swing, pressure transfer and traction limits.
	var switch_knee = kicking and a.state == "Rocket Knee" and int(a.side > 0) == front and until_lift > 0.
	# A stomp needs its support directly below the falling weight.
	# Step into range before raising the other knee. Once loaded the
	# fighter has to live with this placement, even against a retreat.
	var stamping = kicking and a.state == "Quake Stomp" and until_lift > 0.
	var base = int(a.side < 0)
	var set_depth = clampf((a.aim - center).dot(rot.z) / a.height - 1.01, .176, .597) if stamping else 0.
	if (switch_knee or stamping) and a.step < 0 and !recovering and dt > 0. and a.clock <= dt + .001:
		var stride = (center - a.feet[base]).dot(rot.z) / a.height
		if stride + set_depth > .132 and until_lift > .078:
			a.step = base
			a.start_foot = a.feet[base]
			a.start_yaw = a.foot_yaw[base]
			a.step_time = until_lift + dt
			a.phase = 0.
	# On an interrupted kick the old anchor may be far behind the moving
	# hip. Gather only the airborne leg, locking in before touchdown.
	if recovering and a.blend_time > STAGGER_BLEND:
		var j = int(a.side > 0)
		var target = center + spread * a.side + rot.z * .29 * a.height
		var rate = 1. - smoothstep(0., a.blend_time * .8, a.clock)
		var goal = place_step(a, target, j, a.yaw, fighters, a.foot_yaw[j])
		a.feet[j] = a.feet[j].move_toward(goal, rate * dt * 7. * a.height)
	if a.step < 0 and !locked and !recovering:
		# Shift weight before a hard launch. A skidding fighter reaches
		# farther to catch its momentum than one already braking.
		var lead = a.vel.limit_length(2.2) * .11 + a.drive * .004 + a.catch_step
		var turn = clampf(a.turn_rate * .125, -.47, .47)
		var predicted = spread.rotated(Y, turn)
		var left = (center - predicted + lead).distance_to(a.feet[0])
		var right = (center + predicted + lead).distance_to(a.feet[1])
		var threshold = (.169 if speed > .22 else .13) * a.height
		if braced and set_time < .115:
			threshold += .256 * (1. - a.unsteady) * a.height
		# A hard check can start a short corrective step before a normal
		# stride is due. A settled stance keeps both soles still.
		threshold *= 1. - .32 * a.load_error * a.unsteady
		if maxf(left, right) > threshold:
			var opening = clampf(a.vel.dot(spread.normalized()) * .052, -.067, .067)
			# Favour a fresh support leg without forcing alternating steps
			# during a sudden change of direction.
			var bias = .081 * (1 - 2 * a.last_step) if a.last_step >= 0 else 0.
			a.step = int(right - left + opening + bias > 0.)
			if changing and a.stance.switch_time < .03:
				# Step through on entry, draw the front foot back on
				# retreat. Keep a wide split when moving across the line.
				var toward: float = rot.z.dot(a.vel)
				if absf(toward) > .27:
					a.step = rear if toward > 0. else front
			a.start_foot = a.feet[a.step]
			a.start_yaw = a.foot_yaw[a.step]
			var stride = center + predicted * (a.step * 2 - 1) + a.vel.limit_length(2.45) * (duration + .043)
			var travel = a.start_foot.distance_to(stride) / a.height
			# Long catches cost time. Let an incoming punch shorten
			# the step, never a full stride at twice the cadence.
			var carry = .127 + .099 * travel + .25 * (tempo - .204)
			a.step_time = maxf(duration, minf(.237, carry))
			if changing:
				a.step_time = maxf(a.step_time, .134 + travel * .094)
			if braced and set_time > .115:
				a.step_time = minf(a.step_time, maxf(set_time, .127 + travel * .081))
			a.phase = 0.

	var load = V
	var swing_boot = a.step
	if a.step >= 0:
		var j = a.step
		var side = 2 * j - 1
		var x = a.phase
		var scuff: Vector3 = a.body.scuff
		# Correct for braking and changing direction early. Commit the last
		# third of the arc so the moving root cannot drag the landing.
		# A swept foot follows the impulse before the hip can
		# correct it. Preserve its launch point on the first tick.
		if x < .67 and (scuff == V or x > .185):
			var horizon = (1. - x) * a.step_time + .057
			var turn = clampf(a.turn_rate * horizon, -.51, .51)
			var goal = center + spread.rotated(Y, turn) * side + a.vel.limit_length(2.45) * horizon
			goal += a.drive * minf(.011, .38 * horizon * horizon) + a.catch_step
			if scuff != V:
				goal += scuff.slide(Y) * .027
			if striking and j == front and set_time > 0.:
				goal += rot.z * (.091 * smoothstep(.1, 1.4, a.vel.dot(rot.z))) * a.height
			if (switch_knee or stamping) and j == base:
				var lead = set_depth if stamping else .124 + .135 * smoothstep(.18, 1.82, a.vel.dot(rot.z))
				var depth = rot.z.dot(goal - center) / a.height
				goal += rot.z * maxf(0., lead - depth) * a.height
			var yaw = a.yaw + turn + side * (.154 if j == a.stance.plan else .391)
			goal = place_step(a, goal, j, a.yaw + turn, fighters, yaw)
			var reach = minf(.92 * a.height, a.step_time * 4.12)
			if switch_knee or stamping:
				reach = minf(reach, a.step_time * 3.9)
			goal = a.start_foot + (goal - a.start_foot).limit_length(reach)
			if x == 0.:
				a.landing = goal
				a.landing_yaw = yaw
				a.start_heel = a.heel[j]
			else:
				var authority = 1. - smoothstep(.19, .67, x)
				var steer = 1. - exp(-dt * 22.)
				a.landing += ((goal - a.landing) * steer).limit_length(dt * 1.92) * authority
				a.landing_yaw = rotate_toward(a.landing_yaw, yaw, dt * 3.2 * authority)
		# A short counter can start during an existing step.
		var remaining = (1. - x) * a.step_time
		if a.carry_boot.y <= 0.:
			remaining = minf(remaining, until_lift + dt)
		a.phase = 1. if remaining <= dt else x + dt * (1. - x) / remaining
		x = a.phase
		var swing = swing_progress(x)
		# Ease the lateral arc and the toe angle to rest together.
		var lift = sin(PI * x) ** 2
		var length_factor = clampf(a.start_foot.distance_to(a.landing) * 2.3, .44, 1.)
		var clearance = [.086, .091, .074, .081, 0., .078, .094][legs] * length_factor
		clearance *= clampf(a.step_time * 5.7, .66, 1.)
		var path = a.start_foot.lerp(a.landing, swing)
		if scuff != V:
			# Retain the struck boot's departure velocity. Brake it
			# into a new placement, with zero drift on touchdown.
			path += scuff * (a.step_time * x * (1. - x) * (1. - x))
			clearance *= 1.04
		var stride = (a.landing - a.start_foot) / a.height
		var forward_step = clampf(stride.dot(rot.z) * 2.4, -1., 1.)
		var open = .021 + .042 * absf(forward_step)
		# Swing around the loaded knee. An oblique shuffle needs
		# clearance across its path, without a second forward shove.
		var lateral = rot.x - stride * (rot.x.dot(stride) / maxf(.031, stride.length_squared()))
		a.feet[j] = path + (Y * clearance + lateral * side * open) * lift * a.height
		a.foot_yaw[j] = lerp_angle(a.start_yaw, a.landing_yaw, swing)
		# Toe rises first when stepping back. The available clearance
		# bounds pitch so a short shuffle cannot dig into the deck.
		var pitch = forward_step * (.38 - .68 * x) + .038
		a.roll = lift * clampf(pitch, -clearance / .145, clearance / TOE[legs])
		if scuff != V:
			# Let the toe hang while airborne without driving its
			# leading edge into the floor as the strut reloads.
			var room = maxf(0., (a.feet[j].y - center.y) / a.height)
			a.roll = minf(a.roll + .147 * lift, .72 * room / TOE[legs])
			var twist = scuff.dot(rot.x) * .116
			a.foot_yaw[j] += lift * twist
		# Lead the swing with a push over the supporting boot, releasing
		# that load into the landing before the suspension has settled.
		var under = rot.inverse() * (a.feet[1 - j] - center) / a.height
		var receive = rot.inverse() * (a.landing - center) / a.height
		var handoff = 0. if a.carry_boot.y > 0. else smoothstep(.44, .96, x)
		load = under.limit_length(.49) * (.39 * (1. - handoff))
		load += receive.limit_length(.49) * (.23 * handoff)
		load.y = .063 * lift - .032
		load *= length_factor
		if x >= 1.:
			# Accept the load at the new contact, strongest when the foot
			# lands ahead of the moving center of mass to brake a shove.
			if a.carry_boot.y <= 0.:
				var forward = (a.landing - center).slide(Y).normalized()
				var closing = maxf(0., a.vel.dot(forward))
				a.sink_speed += (.29 * length_factor + .32 * closing) / a.height
			a.last_step = j
			a.step = -1
			a.body.scuff = V
	elif locked and kicking:
		var reach = smoothstep(a.entry, a.entry + a.exit, a.clock)
		var end = swing_end(a)
		var reset = reset_time(a)
		var release = smoothstep(end, reset, a.clock)
		var support = (a.feet[0 if a.side > 0 else 1] - center) / a.height
		load = (rot.inverse() * support).limit_length(.54) * .39
		load.y = -.033
		load *= (1. if a.carry_boot.y > 0. else smoothstep(0., lift_time(a), a.clock)) * (1. - release)
		# Let only the airborne boot find a new landing under the body.
		if reach > .2 and release < .58:
			var j = 1 if a.side > 0 else 0
			var goal = place_step(a, center + spread * a.side + a.catch_step, j, a.yaw,
				fighters, a.yaw + a.side * .255)
			a.feet[j] = a.feet[j].move_toward(goal, dt * 2.8)
			a.foot_yaw[j] = rotate_toward(a.foot_yaw[j], a.yaw + a.side * .255, dt * 4.)

	# A hand strike starts against the trailing tread and finishes over
	# the lead knee. Let the heel rise under torque, then re-seat as
	# the hand folds back. This load also survives a combination link.
	var push = 0.
	if striking:
		var end = swing_end(a)
		var drive = smoothstep(a.entry - .57 * a.exit, a.entry + .41 * a.exit, a.clock)
		var release = smoothstep(end, reset_time(a), a.clock)
		var power = .45 if a.state == "Jab" else 1.
		var coil = smoothstep(0., a.entry * .7, a.clock) * (1. - drive)
		push = power * drive * (1. - release)
		if a.step < 0:
			var drive_foot = rot.inverse() * (a.feet[rear] - center) / a.height
			var receive_foot = rot.inverse() * (a.feet[front] - center) / a.height
			load += drive_foot.limit_length(.45) * (.19 * power * coil)
			load += receive_foot.limit_length(.45) * (.24 * push)
	# A trailing heel leaves the mat before the toe. Carry the pitch
	# into the start of the swing, then unload it before touchdown.
	for j in 2:
		if j == swing_boot:
			# Carry the toe push off the mat. Flattening the heel as
			# soon as this foot was free reversed the ankle in midair.
			a.heel[j] = a.start_heel * (1. - smoothstep(.054, .72, a.phase))
			continue
		var angle = 0.
		if !kicking and !recovering and speed > .25:
			var axis = Basis(Y, a.foot_yaw[j]).z
			var stride = (center - a.feet[j]).dot(axis) / a.height
			var pace = smoothstep(.13, 1.8, a.vel.dot(axis))
			angle = .37 * smoothstep(.235, .736, stride) * pace
		if j == rear:
			angle = maxf(angle, .34 * push)
		if !kicking and !striking and !recovering and !a.held and !a.grabbed:
			# A long trailing shin rolls up onto the ball of the foot
			# under load, even at low speed. Let the heels settle when
			# the fighter backs off or waits for the count.
			var behind = Basis(Y, a.foot_yaw[j]).z.dot(center - a.feet[j]) / a.height
			var pressure = a.stance.loaded + a.stance.duck + .57 * absf(a.slip)
			var roll = smoothstep(.146, .519, behind) * minf(.333, .28 * pressure)
			angle = maxf(angle, roll * (1. - a.stance.relax))
		angle = maxf(angle, pry[j])
		a.heel[j] = move_toward(a.heel[j], angle, (5. if kicking else 3.1) * dt)

	# A forward swing rotates that half of the pelvis forward. The
	# shoulder girdle counters the hip and trails a change in heading.
	var separation = (a.feet[0] - a.feet[1]).dot(rot.z) / a.height
	var goal = clampf((separation + 2. * stance.z) * .34, -.196, .196)
	if changing:
		goal = -.14 * a.stance.frame
	if kicking:
		goal = 0.
	suspend(a, rot, dt, load, goal)


static func suspend(a, rot, dt, load, goal):
	var drive = rot.inverse() * a.drive
	load += Vector3(drive.x, -drive.length(), drive.z) * .0042
	# The pelvis has mass. A change of supporting foot changes the
	# applied load without immediately reversing the body's velocity.
	var rate = 24. * sqrt(135. / a.mass)
	var decay = exp(-rate * dt)
	var offset = a.transfer - load
	var travel = (a.load_rate + rate * offset) * dt
	a.load_rate = (a.load_rate - rate * travel) * decay
	a.transfer = load + (offset + travel) * decay

	var swing_rate = rate * .79
	var twist = (a.stride_rate + swing_rate * (a.stride_twist - goal)) * dt
	var follow = exp(-swing_rate * dt)
	a.stride_rate = (a.stride_rate - swing_rate * twist) * follow
	a.stride_twist = goal + (a.stride_twist - goal + twist) * follow
	a.turn_lag = lerpf(a.turn_lag, clampf(a.turn_rate * .063, -.156, .156), 1. - follow)


# A boot already clear of the mat can chamber straight away.
static func lift_time(a):
	return 0. if a.carry_boot.y > 0. else a.entry * LIFT_START


# End of an uninterrupted return. Ordinary punches can pass the
# remaining motion into a new preparation before this point.
static func reset_time(a):
	return a.duration * CHAIN_AT if a.connected else a.duration - .018


static func swing_end(a):
	if !a.follow.is_empty():
		return a.stop_time + a.follow.span
	return a.entry + a.exit * a.strike_stop


# Hold an exact striking surface through the impulse and follow-through.
# A withdrawing hand needs the two-sided constraints of the guard once
# again, before an advancing shoulder can pin it behind its own armor.
static func loaded_glove(a) -> bool:
	return a.connected and !a.follow.is_empty() and a.clock <= swing_end(a) + .043


# A kick caught in the opponent's guard must actually clear it before a
# follow-up. Reserve time for the *remaining* arc of thigh and shin when
# a check has taken the boot away from the unobstructed return path.
static func reserve_landing(a, dt: float):
	if a.follow.is_empty() or a.clock <= swing_end(a):
		return
	var available = reset_time(a) - a.clock
	if available <= 0. or available > .31:
		return
	var j = int(a.side > 0)
	var k = 4 + 8 * j
	var pose = a.pose
	var hip: Vector3 = pose[k]
	var mark = Basis(Y, -a.yaw) * (a.feet[j] - a.pos) / a.height
	if pose[k + 2].distance_to(mark) < available * 8. + .095:
		return
	var len = .595 * Spec.leg_scale[a.kit[5]]
	var foot = hip + (mark - hip).limit_length(len * 1.994)
	var knee = joint(hip, foot, Vector3(.273 * a.side, 0., 1.), len)
	var thigh_turn = (pose[k + 1] - hip).angle_to(knee - hip)
	var shin_turn = (pose[k + 2] - pose[k + 1]).angle_to(foot - knee)
	var need = maxf(thigh_turn / 11., (thigh_turn + shin_turn) * len / 12.)
	var held = a.follow.get("held", 0.)
	var extension = minf(minf(need - available, .19 - held), dt * .9)
	if extension > 0.:
		a.follow.held = held + extension
		a.duration += extension / CHAIN_AT


# Hip, shoulder and striking surface share the same contact clock.
static func swing_limit(a):
	if a.follow.is_empty():
		return a.strike_stop
	var u = clampf((a.clock - a.stop_time) / a.follow.span, 0., 1.)
	# Continue with the incoming speed and shed it as the joint loads.
	return a.strike_stop + a.follow.carry * u * (2. - u)


static func inside_sequence(a, p):
	var end = swing_end(a)
	var phase = minf((a.clock - a.entry) / a.exit, swing_limit(a))
	var release = smoothstep(end, reset_time(a), a.clock)
	var load = smoothstep(0., .86 * a.entry, a.clock) * (1. - release)
	var hip = smoothstep(-.31, .62, phase) * (1. - release)
	var spine = smoothstep(-.08, .83, phase) * (1. - release)
	var strike = smoothstep(.06, .95, phase) * (1. - release)
	var coil = load * (1. - smoothstep(-.12, .56, phase))
	p.inside = load
	p.close_drive = strike
	p.charge = load
	p.load = .091 * coil
	p.hip_drive = hip
	p.shoulder_drive = spine
	match a.state:
		"Shoulder drive":
			p.hip_turn = a.side * (.21 * coil - .48 * hip)
			p.chest_turn = a.side * (.16 * coil - .66 * spine) - .29 * spine
			# Rise through the check so the plate meets a covering forearm.
			p.load += .121 * load - .151 * strike
		"Head ram":
			p.hip_turn = -.14 * hip
			p.chest_turn = -.15 * spine
			p.load += .064 * load
		"Elbow":
			p.hip_turn = a.side * (.17 * coil - .34 * hip)
			p.chest_turn = a.side * (.23 * coil - .54 * spine) - .22 * spine


# All timing is sampled from the simulation clock. An impact limits extension
# but the heavier links can keep turning as the limb folds back to guard.
static func sequence(a, p, kicking):
	var t = a.clock
	var phase = (t - a.entry) / a.exit
	var end = swing_end(a)
	var reset = reset_time(a)
	var back = smoothstep(end, reset, t)
	var progress = minf(phase, swing_limit(a))
	# Carry speed deeper into the swing. The remaining fraction rolls
	# through an empty line if nothing arrests the striking surface.
	var out = smoothstep(0., 1., progress)
	var drive = clampf(progress, 0., 1.)
	out *= 1. - .68 * (1. - drive) * (1. - drive)
	p.through = smoothstep(.56, 1., drive) * (1. - back)
	var load = smoothstep(0., .88 * a.entry, t)
	var jab = a.state == "Jab"
	# The hips reverse before the shoulders and hand. Arrest the turn
	# sooner on a glancing or jammed strike than on a clean extension.
	var follow = 1. if kicking else .36 + .64 * smoothstep(.14, .55, a.strike_stop)
	var hip = smoothstep(-.46, .54, minf(phase, a.strike_stop + .18 * follow))
	var shoulder = smoothstep(-.16, .83, minf(phase, a.strike_stop + .22 * follow))
	var weight = .32 if jab else 1.
	var settle = 1. - smoothstep(end + .04, reset, t)
	p.wind = load * (1. - smoothstep(-.09, .61, phase)) * weight
	p.hip_drive = hip * (1. - back)
	p.shoulder_drive = shoulder * settle
	var scale = .55 if jab else (1.24 if a.state in ["Hook", "Body hook", "Overhand"] else 1.)
	p.hip_turn = a.side * (.21 * load * weight * (1. - hip) - .46 * scale * hip) * (1. - back)
	p.chest_turn = (
		a.side * (.27 * load * weight * (1. - shoulder) - .64 * scale * shoulder) * settle
	)
	p.charge = load * (1. - back)
	# Bend inwards on recovery. Using the retracting reach as the arc's
	# phase would replay the entire hook or roundhouse in reverse.
	p.arc_out = sin(PI * out) * (1. - back)
	p.fold = 4. * back * (1. - back)
	var reach = out * (1. - back)
	p.release = back
	p.sweep = out
	# A miss carries the shoulder past the line while the hand is
	# already folding. The unloaded leg follows through more slowly.
	# An intercepted swing uses the contact motor's rebound instead.
	if !a.connected and t > end and a.state not in ["Piston Punch", "Solar Flare"]:
		var recovery = clampf((t - end) / maxf(.001, reset - end), 0., 1.)
		p.overrun = 6.75 * recovery * (1. - recovery) ** 2 * a.effort
		var turn = .136 if kicking else (.044 if jab else .108)
		p.hip_turn -= a.side * turn * p.overrun
		p.chest_turn -= a.side * turn * .67 * p.overrun
	if kicking:
		# Lift the knee before the lower link swings out. The boot returns
		# under the knee before weight comes back onto it.
		var start = lift_time(a)
		var lift = smoothstep(start, a.entry + a.exit * .25, t)
		p.chamber = lift * (1. - smoothstep(end + .035, reset, t))
		p.kick = reach
		p.high = .55 if a.state == "Body kick" else float(a.state in ["High kick", "Cyclone Kick"])
		if a.state in ROUND_KICKS:
			# Roll the support toe open, turn over the hip, then let
			# the lower leg whip across. A stopped shin can still carry
			# the waist a short way around the planted leg.
			var high = p.high
			# Raise the thigh before unfolding the knee. A high kick
			# needs to reach face level outside the elbows, so the
			# instep can travel across the guard instead of up into it.
			p.chamber = smoothstep(start, a.entry + a.exit * .113, t) * (1. - smoothstep(end + .027, reset, t))
			p.rising_arc = smoothstep(-.224 - .351 * high, .639 - .192 * high, progress)
			p.sweep = smoothstep(-.091, 1.073 + .038 * high, progress)
			var planted = smoothstep(-.86, .15, phase) * (1. - back)
			var wheel = smoothstep(-.57, .41, minf(phase, a.strike_stop + .173)) * settle
			var cut = smoothstep(-.19, .73, minf(phase, a.strike_stop + .234)) * settle
			p.pivot = -a.side * (.382 * planted + .192 * wheel + .095 * high * lift * (1. - back))
			p.hip_turn += a.side * (.16 * p.wind - (.346 + .136 * high) * wheel)
			p.chest_turn = a.side * (.214 * p.wind + .413 * wheel - .286 * cut)
			p.chest_turn -= .21 * planted
			p.wheel = wheel
			p.cut = cut
			p.hip_drive = wheel
			p.wind *= .82
		match a.state:
			"Push kick":
				# Show a folded knee on the center line. The toe comes back
				# before the hip extends to drive through with the sole.
				p.chamber = smoothstep(start, a.entry + a.exit * .074, t) * (1. - smoothstep(end + .059, reset, t))
				p.kick = smoothstep(.074, .925, drive) * (1. - smoothstep(end, lerpf(end, reset, .72), t))
				p.pivot = -a.side * .216 * p.chamber
				p.hip_turn *= .68
				p.chest_turn *= .26
				p.chest_turn += a.side * .27 * shoulder * settle
			"Body kick":
				p.target.y = clampf(p.target.y, .95, 1.48)
			"Reap Kick":
				# Sink into the supporting leg, lead the outside of the
				# knee and collect the opponent's tread on the return.
				p.chamber = smoothstep(start, a.entry + a.exit * .11, t) * (1. - back)
				p.wheel = smoothstep(-.64, .48, minf(phase, a.strike_stop + .21)) * settle
				p.cut = smoothstep(.074, .878, drive) * (1. - back)
				p.pivot = -a.side * (.357 * p.chamber + .312 * p.wheel)
				p.hip_turn += a.side * (.15 * p.wind - .718 * p.wheel)
				p.chest_turn = a.side * (.163 * p.wind + .48 * p.cut) - .18 * p.chamber
				p.target.y = clampf(p.target.y - .25, .207, .376)
			"Axe Heel":
				# Clear the outside of the shoulder before turning
				# the heel inward. Dropping the hip leads the heel.
				p.chamber = smoothstep(start, a.entry + a.exit * .27, t) * (1. - back)
				p.pivot = -a.side * .383 * p.chamber
				p.hip_turn *= .53
				p.chest_turn *= .43
				p.cut = smoothstep(.24, .837, minf(phase, a.strike_stop + .21)) * settle
				p.kick = smoothstep(.255, .891, drive) * (1. - back)
			"Rocket Knee":
				# Keep the point below the opening until ignition. The
				# supporting tread turns as its suspension extends, the
				# pelvis drives in and the thigh fires from behind it.
				p.chamber = smoothstep(start, a.entry + a.exit * .067, t) * (1. - back)
				p.knee = smoothstep(.057, .864, drive) * (1. - back)
				p.kick = .662 * smoothstep(.044, .824, drive) * (1. - back)
				p.pivot = -a.side * .28 * p.chamber
				p.hip_turn *= .96
				p.chest_turn *= .26
			"Quake Stomp":
				# Hike up the knee, level the sole and collapse the
				# support suspension into the downward stroke.
				p.target.y = clampf(p.target.y - .43, .136, .254)
				p.chamber = smoothstep(start, a.entry + a.exit * .05, t) * (1. - back)
				p.kick = smoothstep(.125, .799, drive) * (1. - back)
				p.pivot = -a.side * .128 * p.chamber
				p.hip_turn *= .31
				p.chest_turn *= .32
				p.cut = smoothstep(.027, .679, minf(phase, a.strike_stop + .22)) * settle
			"Cyclone Kick":
				# Plant, turn over and let the shin whip around at
				# head height. Counterturn the upper body so the visor
				# stays on the opponent as the hips wind past the cut.
				p.chamber = smoothstep(start, a.entry + .064 * a.exit, t) * (1. - back)
				# Carry the rising thigh directly into the wheel. The
				# horizontal sweep leads extension and the boot crests
				# just outside the guard, still travelling across it.
				p.rising_arc = smoothstep(-.392, .645, progress)
				p.sweep = smoothstep(-.125, 1.168, progress)
				p.wheel = smoothstep(-.56, .38, minf(phase, a.strike_stop + .18)) * settle
				p.cut = smoothstep(-.174, .74, minf(phase, a.strike_stop + .21)) * settle
				p.spin = -a.side * 1.115 * p.wheel
				p.pivot = -a.side * (.426 * p.chamber + .315 * p.wheel)
				p.chest_turn = a.side * (.187 * p.wind + .684 * p.wheel - .413 * p.cut) - .2 * p.chamber
			"Comet Heel":
				# Fold the knee across the centerline and set the
				# standing toe away before the long heel thrust.
				p.chamber = smoothstep(start, a.entry + a.exit * .045, t) * (1. - back)
				p.kick = smoothstep(.116, .91, drive) * (1. - back)
				p.hip_turn -= a.side * (.513 * p.chamber + .371 * p.hip_drive)
				p.chest_turn = a.side * (.276 * p.chamber + .118 * p.shoulder_drive)
				p.pivot = -a.side * 1.073 * p.chamber
	else:
		p.hit = reach
		# The hand beats the torso back to guard. Snap the jab home,
		# gather a hook in close and let a loaded uppercut crest first.
		if t > end and a.state in BOXING:
			var speed = .76 if jab else (.92 if a.state == "Uppercut" else .85)
			var retract = smoothstep(end, lerpf(end, reset, speed), t)
			p.release = retract
			p.hit = out * (1. - retract)
			p.fold = 4. * retract * (1. - retract)
			p.arc_out = sin(PI * out) * (1. - retract)
			p.through = smoothstep(.56, 1., drive) * (1. - retract)
		match a.state:
			"Solar Flare":
				# Set the elbow early, then carry a shallow sweep across
				# the committed line while the hips stay behind the fist.
				p.hit = smoothstep(-.19,.25,phase)*(1.-back)
				p.wind = load*(1.-smoothstep(-.24,.14,phase))
				p.hip_turn *= .51
				p.chest_turn *= .56
				p.through = 0.
				p.arc_out = (1.-2.*smoothstep(.19,.99,phase))*p.hit
				p.jet = smoothstep(.23,.45,phase)*(1.-smoothstep(.945,1.,phase))
			"Crosscut":
				# Start the turn in the belt. The elbow stays high until
				# the shoulder has cleared the outside of the guard.
				p.hip_turn += a.side * (.12 * p.wind - .171 * p.hip_drive)
				p.chest_turn += a.side * (.201 * p.wind - .182 * p.shoulder_drive)
				p.cut = smoothstep(.16, .91, minf(phase, a.strike_stop + .19)) * settle
			"Lift Hook":
				p.hip_turn -= a.side * .198 * p.hip_drive
				p.chest_turn *= .71
				p.lift = smoothstep(.04, .82, minf(phase, a.strike_stop + .18)) * settle
			"Piston Punch":
				# First align the cylinder with the target. Drop pressure
				# at the valve before the arm folds back to guard.
				p.ram = .24 * smoothstep(.29, .749, drive) * (1. - back) ** 2
				p.hip_turn *= .81
				p.chest_turn *= .84
			"Arc Flash":
				p.chest_turn += a.side * (.21 * p.wind - .17 * p.shoulder_drive)
			"Pile Driver":
				# Open the hips to make space over the brow, keep the
				# shoulder elevated, then commit the mass to the drop.
				p.cut = smoothstep(.151, .91, minf(phase, a.strike_stop + .19)) * settle
				p.chest_turn *= .75
			"Lance Strike":
				# Expose the guide rails before lunging over the lead leg.
				p.ram = (.091 * load + .294 * smoothstep(.165, .886, drive)) * (1. - back)
				p.hip_turn -= a.side * .242 * p.hip_drive
				p.chest_turn -= a.side * .094 * p.shoulder_drive
				p.lunge = smoothstep(-.202, .613, minf(phase, a.strike_stop + .21)) * settle


# Direct punches drive from the elbow through the shoulder line. Hooks
# sweep on a shortening radius and a rising blow unfolds from below.
# Keep the swing and release independent: after an interception fold from
# the achieved angle, without finishing a blocked arc on the way back.
static func boxing(p, shoulder: Vector3, ready: Vector3, length: float) -> Vector3:
	var side: float = p.side
	var u: float = p.sweep
	var release: float = p.release
	var line: Vector3 = p.target - shoulder
	var reach := minf(length, line.length() + .10)
	var axis := line.normalized()
	var drive := shoulder + axis * reach
	var cast: float = p.cast
	var fold := Vector3.ZERO
	var shot: Vector3
	match p.move:
		"Overhand":
			# The cuff passes outside and then *over* a lead glove.
			# Roll it down the last quarter of the arc, past the brow.
			var high := shoulder + Vector3(side * (.22 + .24 * p.arc), .586, .304)
			var cocked := ready.lerp(high, p.charge)
			var high_line := Vector3.ZERO
			high_line.x = side * (.232 + .36 * p.arc) + cast
			high_line.y = maxf(p.target.y + .284, shoulder.y + .64)
			high_line.z = shoulder.z + .719 * reach
			# Raise the elbow with the loaded hand, then drive across
			# the opening. The knuckles arrive with downward momentum.
			var roof := cocked.lerp(high_line, smoothstep(0., .376, u))
			var finish := drive + Vector3(-side * .14, -.236, .061)
			shot = roof.lerp(finish, smoothstep(.36, .964, u))
			fold = Vector3(side * .075, -.235, -.226)
		"Body hook":
			# A shorter, palm-up shovel into the floating ribs. Keep the
			# elbow low on entry, then let the hand climb on the inside.
			var sweep := axis.rotated(Y, side * (1.22 - 1.64 * u) * p.arc / .547 + cast)
			var pocket := shoulder + sweep * minf(reach, length * (.66 + .234 * u))
			pocket.y -= .234 * sin(PI * u) - .179 * u * u
			shot = ready.lerp(pocket, smoothstep(0., .53, u))
			fold = Vector3(-side * .087, .154, -.139)
		"Hook":
			var radius := minf(reach, length * (.74 + .18 * smoothstep(.65, 1.21, line.length())))
			var sweep := axis.rotated(Y, side * (1.51 - 1.94 * u) * p.arc / .67 + cast)
			var cut := shoulder + sweep * radius
			cut.y += .083 * sin(PI * u)
			shot = ready.lerp(cut, smoothstep(0., .54, u))
			fold = Vector3(-side * .14, .146, -.20)
		"Uppercut":
			var scoop := axis.rotated(X, (.99 - 1.31 * u) * p.dip / .61)
			var arc := shoulder + scoop * reach * lerpf(.56, .96, u)
			arc.x += (side * .113 + cast) * sin(PI * u)
			shot = ready.lerp(arc, smoothstep(0., .61, u))
			fold = Vector3(side * .10, .208, -.17)
		_:
			var lane := Vector3(cast + side * .049, -.041, 0)
			# The rear hand has to clear the rib cage first.
			if p.move == "Cross":
				lane += Vector3(side * .07, -.043, 0)
				fold = Vector3(side * .084, .097, -.13)
			else:
				fold = Vector3(.012 * side, .044, -.032)
			shot = ready.lerp(drive, u) + lane * sin(PI * u)
	return shot.lerp(ready, release) + fold * (4. * release * (1. - release))


# Powered arcs have their own hinge paths. The target supplies a bearing,
# never an endpoint to brake at. A hit stops this same path at the physical
# contact phase. Return from the arrested position, not a complete swing.
static func powered_fist(p, shoulder: Vector3, ready: Vector3, length: float) -> Vector3:
	var s: float = p.side
	var u: float = p.sweep
	var line: Vector3 = p.target - shoulder
	var reach := minf(length, line.length() + .138)
	var axis := line.normalized()
	var shot: Vector3
	var fold: Vector3
	match p.move:
		"Piston Punch":
			# Square up behind the cylinder and advance it with the
			# elbow tucked. Leave room for the second stage to fire.
			var load := shoulder + Vector3(-.092 * s, -.16, .334) * length
			load.y += clampf(line.y * .28, -.108, .142)
			var start := ready.lerp(load, p.charge)
			var stroke := minf(length, maxf(.487, line.length() - .095))
			var guide := shoulder + axis * stroke
			shot = start.lerp(guide, u) + Vector3(.022 * s + p.cast, .044, -.081) * sin(PI * u)
			fold = Vector3(s * .134, -.188, -.263)
		"Lance Strike":
			# With the far shoulder turned away, lead with the point
			# and let the thrust finish as the lead knee bends.
			var load := shoulder + Vector3(-.171 * s, -.121, .378) * length
			var start := ready.lerp(load, p.charge)
			var aim := shoulder + axis * minf(length, maxf(.48, line.length() - .158))
			shot = start.lerp(aim, u)
			shot += Vector3(p.cast, -.06, 0.) * sin(PI * u)
			fold = Vector3(-s * .047, .148, -.162)
		"Arc Flash":
			# Show the coil under the outside elbow. A broad ascending
			# sweep touches the far side of the guard on the way in.
			var load := shoulder + Vector3(.442 * s, -.486, .286) * length
			var start := ready.lerp(load, p.charge)
			var ray := axis.rotated(Y, s * (1.473 - 1.873 * u) * p.arc / .554 + p.cast)
			ray.y += -.363 * sin(PI * u) + .244 * u
			var sweep := shoulder + ray.normalized() * reach
			shot = start.lerp(sweep, smoothstep(.014, .577, u))
			fold = Vector3(.044 * s, .413, -.147)
		"Pile Driver":
			# The cuff passes over the guard as the elbow opens. Turn
			# down through the crown instead of reaching out to meet it.
			var high := shoulder + Vector3(.136 * s, .832, .244) * length
			var raise := ready.lerp(high, p.charge)
			var angle := lerpf(-.861, .658, smoothstep(.08, .954, u))
			var forward := Vector3(0., 0., 1.)
			var blade := forward.slerp(axis, smoothstep(.08, .52, u)).rotated(X, angle)
			blade.x += (.194 * s + p.cast) * (1. - u)
			var hammer := shoulder + blade.normalized() * reach
			shot = raise.lerp(hammer, smoothstep(0., .29, u))
			fold = Vector3(s * .212, -.635, -.078)
		"Crosscut":
			# Descend diagonally across the center line. Lead with the
			# outside rail and accelerate sideways just before contact.
			var cocked := shoulder + Vector3(.537 * s, .383, .219) * length
			var outward := ready.lerp(cocked, p.charge)
			var angle: float = (1.42 - 2.003 * u) * p.arc / .616
			var radial := axis.rotated(Y, s * angle + p.cast)
			radial.y += .497 * (1. - 1.65 * u)
			var swipe := shoulder + radial.normalized() * reach
			shot = outward.lerp(swipe, smoothstep(0., .444, u))
			fold = Vector3(-s * .254, -.334, -.16)
		"Lift Hook":
			# Fold the elbow to wind below the ribs. Drive up through
			# the seam and curl the forearm back over the raised elbow.
			var scoop := shoulder + Vector3(.085 * s, -.634, .312) * length
			var start := ready.lerp(scoop, p.charge)
			var angle: float = (.644 - 1.38 * u) * p.dip / .514
			var radial := axis.rotated(X, angle)
			radial.x += (s * .132 + p.cast) * sin(PI * u)
			var rising := shoulder + radial.normalized() * reach * lerpf(.596, 1., smoothstep(.07, .721, u))
			shot = start.lerp(rising, smoothstep(.0, .39, u))
			fold = Vector3(.057 * s, .321, -.213)
	return shot.lerp(ready, p.release) + fold * p.fold


# A roundhouse is a swing of two links around the hip. The thigh turns
# out first, the shin opens late and the unloaded leg wraps across before
# the knee folds. A missed cut therefore has a different exit from a jam.
static func roundhouse(p, hip: Vector3, plant: Vector3, length: float) -> Vector3:
	var s: float = p.side
	var u: float = p.sweep
	var high: float = p.high
	var release: float = p.release
	var offset: Vector3 = p.target - hip
	var azimuth := atan2(offset.x, maxf(.38, offset.z))
	var elevation := atan2(offset.y, maxf(.52, offset.slide(Y).length()))
	# Lead with the knee. The boot leaves the mat behind the thigh,
	# travels around the *outside* of the guard and then cuts in.
	# Opening a short, vertical shin first used to run into the leg
	# while the boot was still moving away from the contact line.
	var open := smoothstep(.015, .74 - .22 * high, u)
	var arc_phase := sin(PI * u)
	var yaw: float
	var pitch: float
	var radius: float
	if p.move == "Cyclone Kick":
		# Rise outside, flatten out across the guard. On an empty
		# swing carry the toe well beyond the far shoulder.
		var rise: float = p.rising_arc
		yaw = azimuth * rise + s * (2.03 - 2.68 * u + .452 * arc_phase)
		pitch = lerpf(-.319, elevation - .016, rise) - .038 * u
		radius = lerpf(length * .605, length, smoothstep(.018, .427, u))
	elif p.move == "Reap Kick":
		var hook := smoothstep(.402, .931, u)
		radius = lerpf(length * .548, length, smoothstep(.097, .686, u)) - .033 * hook
		yaw = azimuth * open + s * (1.697 - 1.632 * u - .756 * hook + .18 * arc_phase)
		pitch = lerpf(-.409, clampf(elevation, -.49, -.294) - .084 * hook, smoothstep(.18, .664, u))
	else:
		var rise: float = p.rising_arc
		var lane := clampf(p.arc / (.51 + high * .238), .79, 1.19)
		var arc := 1.712 + (lane - 1.) * 1.21 - high * .16
		yaw = azimuth * open + s * (arc - (arc + .49) * u + (.118 + .276 * high) * arc_phase)
		pitch = lerpf(-.786 + .276 * high, elevation, rise) + .046 * sin(PI * rise) + .063 * high * rise
		radius = lerpf(length * .637, minf(length, offset.length() + .17), smoothstep(.013, .582 - .179 * high, u))
	yaw += p.cast * arc_phase
	var ray := Vector3(sin(yaw) * cos(pitch), sin(pitch), cos(yaw) * cos(pitch))
	var leg := ray * radius
	# Roll the instep inward as the boot descends, leaving enough
	# space to sweep across the mat without slamming into it.
	if high < .5:
		var floor_y := .302 - hip.y
		if leg.y < floor_y + .09:
			var room := maxf(.0, leg.y - floor_y + .09)
			leg.y = floor_y + room * room / .36
	var gather := Vector3(.12 * s, -.52, .31)
	leg = leg.lerp(gather, smoothstep(0., .77, release))
	var lift: float = smoothstep(0., .94, p.chamber) if p.move == "Reap Kick" else p.chamber
	return plant.lerp(hip + leg, lift)


# Track the swing with a damped motor in chassis space. The reference
# supplies the intended arc. Acceleration, momentum and available reach
# determine where the actual limb gets this tick, before solving the hinge.
static func actuate(p, goal: Vector3, socket: Vector3, span: float) -> Vector3:
	goal = socket + (goal - socket).limit_length(span)
	if !p.has("motor"):
		return goal
	var m = p.motor
	if !m.has("pos"):
		m.pos = goal
		m.velocity = V
		m.reference = goal
	if m.has("contact"):
		m.pos = socket + (m.contact - socket).limit_length(span)
	elif p.dt > 0.:
		var dt = p.dt
		var rate = p.rate
		var feed = (goal - m.reference) / dt
		var accel = (goal - m.pos) * rate * rate + (feed * .72 - m.velocity) * (1.42 * rate)
		m.velocity += accel.limit_length(8. * rate) * dt
		m.velocity = m.velocity.limit_length(18. if p.has("kick") else 14.)
		var reach = m.pos + m.velocity * dt - socket
		# A hard length clamp straightens a knee or elbow over one
		# frame. Brake radial motion progressively as the links unfold.
		# Tangential motion survives, including the cut across a miss.
		var zone = span * .094
		var distance = reach.length()
		var extra = distance - span + zone
		if extra > 0.:
			var n = reach / distance
			var compression = extra * extra / (extra + zone)
			reach -= compression * n
			m.velocity -= n * minf(maxf(0., m.velocity.dot(n)), compression / dt)
		m.pos = socket + reach
	m.reference = goal
	return m.pos


# The cuff is on the -Z end of every fist. Preserve twist about the
# knuckle axis while allowing only a small bend at the wrist bearing.
static func seat_wrist(elbow: Vector3, hand: Vector3, pose: Vector3, flex: float) -> Vector3:
	var axis = (hand - elbow).normalized()
	var mount = Basis.from_euler(pose)
	var angle = mount.z.angle_to(axis)
	if angle <= flex:
		return pose
	var turn = Quaternion(mount.z, axis)
	var swing = Quaternion.IDENTITY.slerp(turn, 1. - flex / angle)
	return (Basis(swing) * mount).get_euler()


# Vertical support of the knuckle housing in its current orientation.
# Use the authored cylindrical rims, shell widths and swept rails without
# walking the rendered triangle buffers on the simulation thread.
static func glove_depth(maker: int, up: Vector3) -> float:
	var z := -up.z
	var radial := sqrt(maxf(0., 1. - z * z))
	var lateral := absf(up.x) + absf(up.y)
	match maker:
		0:
			var rim := .153 * radial + maxf(.036 * z, .129 * z)
			return maxf(rim, .066 * lateral + .054 * radial + .21 * z)
		1:
			var shell := .157 * Vector2(up.x * .726, z).length() + .036 * z + .042 * up.y
			return maxf(shell, maxf(.123 * radial + .123 * z, .067 * radial + .194 * z))
		2:
			var back := .142 * lateral + .123 * absf(z) + .014 * z
			return maxf(back, .149 * lateral + .209 * z)
		Spec.SABLE:
			return maxf(.132*lateral + maxf(-.03*z,.166*z), .115*lateral + .208*z)
		Spec.RELAY:
			return maxf(.15*radial + maxf(.014*z,.15*z), .089*radial + .213*z)
		4:
			return maxf(.155 * radial + maxf(.019*z,.184*z), .13*radial+.212*z)
	var rail := maxf(-up.x, .5 * up.x + .866 * absf(up.y))
	return maxf(.125 * rail + .1 * z + .045, .084 * rail + .235 * z + .013)


# If the only surviving arm has lost its fist, post on the cuff.
# The projecting rails on the long forearm clear the floor as it tilts.
static func cuff_depth(arm: int, axis: Vector3, side: int) -> float:
	# Envelope of the outer rail and socket on a bare forearm. A
	# steeper strut brings the narrower end of the taper to the floor.
	match arm:
		0:
			return clampf(.087 - .026 * axis.y, .057, .093)
		1:
			# The swept fin can touch before the exposed Kite socket.
			# Use the same forearm basis and length as Chassis.link().
			var x := X.slide(axis).normalized()
			var z := x.cross(axis)
			var center := .187 * z.y - .054 * x.y * side - .35 * axis.y * .998 * Spec.arm_scale[1]
			var rim := Vector2(.077 * x.y, .131 * z.y).length()
			return maxf(.038, center + rim + .004)
		2:
			return clampf(.111 - .045 * axis.y, .071, .12)
		3:
			return clampf(.099 - .121 * axis.y, .041, .088)
		Spec.SABLE:
			return clampf(.113 - .106 * axis.y, .031, .108)
		Spec.RELAY:
			return clampf(.113 - .112 * axis.y, .028, .108)
	return .086


static func posted_hand(p, kit, j, shoulder, goal, pole, length, wrist, elbow):
	var progress = p.rise_time
	var rest = p.rest_pose
	var tip = 0. if p.bare else .063
	var point = p.floor_pose * (rest[8 * j + 2] + Basis.from_euler(rest[8 * j + 3]).z * tip)
	var weight = smoothstep(0., .095, progress) * (1. - smoothstep(.337, .47, progress))
	var hand = goal
	var bearing = seat_wrist(elbow, hand, wrist, .34)
	# Pivot the wrist about the contact while the shoulder rises.
	for i in 2:
		var basis = Basis.from_euler(bearing)
		var contact = point - basis.z * tip
		if p.bare:
			contact.y = cuff_depth(kit[3], (elbow - hand).normalized(), 2 * j - 1)
		else:
			contact.y = glove_depth(kit[4], basis.transposed().y) + .003
		var target = goal.lerp(contact, weight)
		# On release, rotation of the knuckles can overtake the
		# lifting forearm. Do not drive the rim back into the mat.
		if progress > FRONT_SET:
			target.y = maxf(target.y, contact.y)
		hand = shoulder + (target - shoulder).limit_length(length * 1.994)
		elbow = joint(shoulder, hand, pole, length)
		bearing = seat_wrist(elbow, hand, wrist, .34)
	return [elbow, hand, bearing]


# The physical motor, armor, hanging leads and contact volumes all
# use the same bearing between the belt and chest, even in replay.
static func core_basis(p: Dictionary) -> Basis:
	var axis: Vector3 = p.chest.origin
	if absf(axis.x) + absf(axis.z) < .000001:
		return Basis.from_euler(Vector3(0., p.twist, p.lean))
	return Basis(Quaternion(Y, axis.normalized())) * Basis(Y, p.twist)


static func solve(kit, p, time):
	var idle = p.is_empty()
	var drive = p.get("body")
	var posture = p.get("stance")
	var body = kit[1]
	var legs = kit[5]
	var arms = kit[3]
	var wave = sin(time * [2.1, 3.8, 1.42, 1.18, 0., 1.72, 2.93][body])
	var bounce = (
		wave * [.023, .033, .009, .017, 0., .015, .026][legs]
		if idle
		else sin(time * [7.2, 8.5, 6.1, 7.63, 0., 6.67, 8.03][kit[5]]) * [.022, .032, .011, .019, 0., .016, .027][kit[5]]
	)
	if posture:
		wave = sin(posture.breath)
		bounce = 0.
	var wind = p.get("wind", 0.)
	var punch = p.get("hit", 0.)
	var side = p.get("side", -1)
	var kick = p.get("kick", 0.)
	var chamber = p.get("chamber", 0.)
	var hip_drive = p.get("hip_drive", 0.)
	var shoulder_drive = p.get("shoulder_drive", 0.)
	var punching = p.has("hit")
	var kicking = p.has("kick")
	var arc_out = p.get("arc_out", 0.)
	var fold = p.get("fold", 0.)
	var overrun = p.get("overrun", 0.)
	var block = p.get("guard", 0.)
	var slip = p.get("slip", 0.)
	var recoil = p.get("recoil", V)
	var down = p.get("down", 0.)
	var grab = p.get("grab", 0.)
	var wave_time = p.get("wave_time", 0.)
	var high = p.get("high", 0.)
	var haul = p.get("haul", 0.)
	var twist = p.get("twist", 0.)
	var knee = p.get("knee", 0.)
	var spin = p.get("spin", 0.)
	var support = p.get("support", 1.)
	var limp = p.get("limp", 0.) * (1. - down)
	bounce *= 1. - limp
	var step = p.get("stride", 0.)
	var tilt = p.get("lean", V) * (1. - down)
	var counter = p.get("counterweight", V)
	var strain = counter.length()
	var lag = p.get("lag", V) * (1. - down)
	var transfer = p.get("transfer", V)
	var action = p.get("move", "")
	var inside = p.get("inside", 0.)
	var thrust = p.get("close_drive", 0.)
	var ram = p.get("ram", 0.)
	var spill = p.get("fall_side", 0.) * down
	var rise = sin(PI * down) if down > 0. and down < 1. else 0.
	var progress = p.get("rise_time", 0.)
	var post_side = 2 * p.post - 1 if progress > 0. else 1
	var weight = 0.
	var push = 0.
	var settle = 0.
	if progress > 0.:
		weight = smoothstep(0., .33, progress) * (1. - smoothstep(.35, .7, progress))
		push = smoothstep(.277, .57, progress) * (1. - smoothstep(.61, .95, progress))
		# The second boot takes the returning weight. Compress the struts
		# under the load, with the upper body lagging the deceleration.
		if p.missing < 0 and progress > REAR_SET:
			var cycle = (progress - REAR_SET) / (1. - REAR_SET)
			settle = p.load_mass * sin(PI * cycle) ** 2
	var arm_len = Spec.arm_scale[kit[3]]
	var leg_len = Spec.leg_scale[kit[5]]
	var arc = p.get("arc", 0.)
	var dip = p.get("dip", 0.)
	var load = wind * (.085 + .123 * dip) + p.get("load", 0.) + p.get("press", 0.) * .123
	var low = limp * .115 + load + abs(slip) * .155 + block * .05 + grab * .123 + step * .028
	low += p.get("sink", 0.) + strain * .107
	bounce *= 1. if idle else .46 * (1. - .94 * step) * (1. - down)
	var rhythm = 0. if posture else sin(time * 5.31 + p.get("stride", 0.) * .47) * .49
	var sway = (
		(1. - down) * (1. - block) * (1. - kick) * (1. - punch) * (1. - grab) if !idle else 0.
	)
	var base_turn = (
		[-.16, -.312, .061, -.315, 0., -.235, -.116][body] + wave * .05
		if idle
		else (
			.29 * (posture.frame if posture else 1.)
			+ side * (.51 * wind if !kicking and !punching else 0.)
			+ slip * .28
			+ haul * .91
			+ twist
			+ (rhythm * .094 - tilt.x * .58 + transfer.x * 1.15) * sway
		)
	)
	if posture:
		base_turn += posture.turn
	var hip_turn = base_turn * .38 + p.get("hip_turn", 0.)
	var chest_turn = base_turn * .62 + p.get("chest_turn", 0.)
	if down > 0.:
		hip_turn = lerpf(hip_turn, .052, down) + spill * .076
		chest_turn = lerpf(chest_turn, .014, down) - spill * .04
	var stride_twist = p.get("stride_twist", 0.) * (1. - down)
	var turn_lag = p.get("turn_lag", 0.) * (1. - down)
	hip_turn += stride_twist
	chest_turn -= 1.47 * stride_twist + turn_lag
	var turn = hip_turn + chest_turn
	var shift = (
		(0. if posture else sin(time * [3.47, 4.96, 2.1, 2.93, 0., 3.12, 4.23][legs])) * [.031, .047, .015, .034, 0., .023, .041][legs] * sway
		+ recoil.x * .16
		+ slip * .286
		- side * (.13 * kick + .065 * chamber)
		+ support * limp * .096
		+ side * (.084 * wind - .065 * hip_drive)
	)
	var lean = (
		recoil.z * .17
		+ knee * .135
		+ kick * .293
		+ grab * .103 + p.get("press", 0.) * .079
		+ hip_drive * (.055 if kicking else .145)
		- wind * .093
	)
	if idle:
		shift = [.024, -.089, .0, .061, 0., -.045, .031][legs] + wave * [.018, .052, .009, .022, 0., .023, .043][legs]
		lean = [.076, .13, -.047, .015, 0., .089, .043][legs]
	else:
		low += [.026, .018, .062, -.01, 0., .046, .01][legs] * (1. - kick)
	# Keep the heavy links moving through the load, impact and release.
	# Every offset here also moves the collision volumes and replay sockets.
	var stroke_pitch = 0.
	var bank = 0.
	match action:
		"Jab":
			# Raise the leading shoulder to shield the chin.
			bank = side * .106 * shoulder_drive
			lean += .054 * hip_drive
		"Cross":
			# Let the head move off the center line over the lead knee.
			bank = side * (.154 * shoulder_drive - .093 * wind)
			shift -= side * .053 * hip_drive
			stroke_pitch = .076 * shoulder_drive
		"Hook":
			# Load the outside knee, roll the rib cage across the stance
			# and dip under the returning elbow.
			low += .082 * wind + .067 * fold
			shift += side * (.068 * wind - .105 * shoulder_drive)
			bank = side * (.165 * shoulder_drive - .18 * wind)
			stroke_pitch = .101 * fold
		"Body hook":
			# Change level from the legs before turning into the body.
			low += .158 * wind + .122 * shoulder_drive + .068 * fold
			shift += side * (.138 * wind - .098 * hip_drive)
			bank = side * (-.327 * wind + .12 * shoulder_drive)
			stroke_pitch = .166 * wind + .19 * shoulder_drive
		"Overhand":
			low += .068 * wind + .116 * shoulder_drive
			shift -= side * (.143 * hip_drive + .063 * fold)
			bank = side * (.344 * shoulder_drive - .113 * wind)
			stroke_pitch = -.118 * wind + .236 * shoulder_drive
			lean += .092 * hip_drive
		"Push kick":
			# The top of the spine checks the driving hip so the center
			# of mass stays back over the ball of the standing boot.
			lean += .056 * kick
			stroke_pitch = -.153 * chamber - .365 * kick
			bank = side * .11 * chamber
		"Low kick", "Body kick", "High kick":
			# The belt carries the mass toward the target. Lay the
			# shoulders back and away from the rising thigh to keep
			# the center of mass over the single remaining tread.
			var wheel = p.wheel
			var cut = p.cut
			low += .066 * wind + .051 * (1. - high) * cut
			lean += .087 * wheel - .052 * wind
			shift += side * (.046 * wind - .047 * wheel + .074 * cut)
			stroke_pitch = -.102 * chamber - (.061 + .316 * high) * wheel + .112 * (1. - high) * cut
			bank = side * (.094 * chamber + .291 * wheel - .18 * cut)
		"Uppercut":
			# Sink into the driving leg, then extend the knees before
			# the rising glove clears the line of the shoulder.
			low += .081 * wind - .079 * hip_drive + .048 * fold
			bank = side * (.098 * shoulder_drive - .303 * wind)
			stroke_pitch = .074 * wind - .221 * shoulder_drive
		"Shoulder drive":
			shift -= side * .139 * shoulder_drive
			lean += .14 * hip_drive
			bank = side * (.18 * inside + .19 * thrust)
			stroke_pitch = .21 * inside + .16 * thrust
		"Head ram":
			lean += .123 * hip_drive - .064 * (inside - thrust)
			stroke_pitch = -.31 * inside + .844 * thrust
		"Elbow":
			bank = side * .14 * thrust
			shift -= side * .095 * thrust
			stroke_pitch = .068 * hip_drive
		"Crosscut":
			shift += side * (.08 * wind - .12 * hip_drive)
			lean += .054 * hip_drive
			bank = side * (.181 * wind + .223 * hip_drive - .51 * p.cut)
			stroke_pitch = -.134 * wind + .173 * p.cut
		"Lift Hook":
			low += .202 * p.charge - .267 * p.lift
			lean += .077 * p.charge
			bank = side * (.24 * p.lift - .316 * wind)
			stroke_pitch = -.276 * p.lift
		"Reap Kick":
			low += .09 * chamber + .074 * p.cut
			lean -= .045 * p.wheel
			bank = side * (.25 * chamber + .172 * p.wheel - .245 * p.cut)
			stroke_pitch = .295 * chamber - .296 * p.cut
		"Axe Heel":
			low += -.126 * chamber + .291 * p.cut
			stroke_pitch = -.564 * chamber + .823 * p.cut
			lean += -.168 * chamber + .229 * p.cut
			bank = side * (.173 * chamber - .259 * p.cut)
		"Piston Punch":
			low += .143 * wind + .068 * punch
			lean += .054 * hip_drive - .113 * fold - .053 * wind
			bank = side * (-.143 * wind + .121 * shoulder_drive)
			stroke_pitch = .078 * wind - .185 * fold
		"Arc Flash":
			low += .196 * wind - .041 * shoulder_drive
			shift += side * (.086 * wind - .046 * shoulder_drive)
			bank = side * (-.36 * wind + .206 * shoulder_drive)
			stroke_pitch = -.155 * shoulder_drive
		"Pile Driver":
			low += .27 * p.cut - .056 * p.charge
			lean += .12 * hip_drive - .059 * wind
			bank = side * (.192 * p.charge - .31 * p.cut)
			stroke_pitch = -.383 * wind + .304 * p.cut
		"Lance Strike":
			low += .209 * p.lunge + .044 * wind
			lean += .153 * p.lunge
			bank = side * (.151 * hip_drive - .069 * wind)
			shift -= side * .107 * p.lunge
			stroke_pitch = .244 * shoulder_drive - .175 * wind
		"Rocket Knee":
			low += .128 * wind - .124 * knee
			lean += .14 * knee - .061 * wind
			bank = side * (-.18 * wind + .263 * knee)
			stroke_pitch = .098 * wind - .384 * knee
		"Cyclone Kick":
			low += .062 * wind - .05 * p.wheel
			lean += .095 * p.wheel
			bank = side * (.082 * chamber + .394 * p.wheel - .176 * p.cut)
			stroke_pitch = -.123 * chamber - .38 * p.wheel
		"Quake Stomp":
			low += -.121 * chamber + .356 * p.cut
			lean += .092 * p.cut - .09 * chamber
			stroke_pitch = -.343 * chamber + .527 * p.cut
			bank = side * (.22 * chamber - .243 * p.cut)
		"Comet Heel":
			lean += -.112 * chamber + .173 * kick
			stroke_pitch = -.272 * chamber - .207 * kick
			bank = side * (.31 * chamber + .153 * kick)
	if overrun > 0.:
		low += .068 * overrun
		lean += .083 * overrun
		bank += side * .114 * overrun
	var pelvis = Vector3(
		shift, (Spec.idle_height[legs] if idle else 1.119) * leg_len + bounce - low + kick * high * .138, lean
	)
	# Sit into the escaping momentum while the shoulders and
	# the free arm reach back across the supporting leg.
	pelvis += transfer + counter * .091
	if p.has("wrestle"):
		pelvis += p.steer
		stroke_pitch += p.wrestle.x
		bank += p.wrestle.z
	if posture:
		pelvis += posture.weight
		pelvis.y += .056 * leg_len * (1. - down) * (1. - .67 * limp)
		pelvis.y -= posture.compression
	if down > 0.:
		# Sit on the hip fairings, leaving room for the widest core.
		var seat = maxf([.171, .241, .191, .137, 0., .174, .169][legs], [.147, .16, .186, .13, 0., .161, .155][kit[2]])
		seat = maxf(seat, [.163, .16, .192, .13, 0., .186, .198][body])
		pelvis = pelvis.lerp(Vector3(0, seat, -.06), down)
	if progress > 0.:
		# Roll toward the supporting arm, then carry the hips over the
		# planted boot. Stay low until the other knee can swing through.
		var stance = p[p.first_boot]
		var stance_drive = Vector3(stance.x, 0, stance.z * .6).limit_length(.42)
		pelvis += stance_drive * (.73 * push)
		pelvis += p.get("rise_shift", V)
		pelvis.x += .103 * post_side * weight
		pelvis.y -= rise * .174 + weight * .074 + settle * .033
		pelvis.z += rise * .107
		if p.missing >= 0:
			# A lone boot sits under the centerline. Keep the hips
			# behind it until the thigh has cleared the shin.
			pelvis.z -= weight * .268 + push * .104
	var hip_angles = Vector3(
		-down * 1.35 - kick * .35,
		hip_turn + spin,
		-limp * .15 * support + side * kick * high * .64 - post_side * .094 * weight
	)
	if drive and (drive.loaded & 12) != 0:
		# A strut compressed on one side tips the belt. The head
		# initially trails the swept foot, then catches the other
		# way as the leg rebounds. Use the same deflection that
		# pushes the knee off its unloaded path.
		for j in 2:
			if !(drive.loaded & (4 << j)) or j == p.missing:
				continue
			var stress: Vector3 = drive.flex[j + 2]
			var load_ratio = 1. - smoothstep(.19, .45, p[j].y)
			if side == 2 * j - 1:
				load_ratio *= 1. - chamber
			var compression = maxf(0., -stress.y) + .37 * stress.slide(Y).length()
			pelvis.y -= minf(.108, compression * .61) * load_ratio
			hip_angles.z -= (2 * j - 1) * 1.43 * compression * load_ratio
			stroke_pitch -= stress.z * 1.07 * load_ratio
			bank += stress.x * .973 * load_ratio
	# In a deep coil the knees track out around the waist instead
	# of trying to fold farther over the toes. Account for that width
	# when solving the height available to the two links.
	var crouch = low + (.243 * posture.duck if posture else 0.)
	var open_knee = smoothstep(.031, .22, crouch) if down == 0. and posture else 0.
	if (drive or posture) and down == 0. and p.has("transfer"):
		# The ankle stop limits how far a loaded knee can fold
		# over the toes. Project the requested hip onto the arc
		# swept by the thigh about that knee. Let the suspension
		# absorb the correction before solving the final links.
		var span = .595 * leg_len
		var across = Basis.from_euler(hip_angles).x * .166
		for j in 2:
			if j == p.missing or (chamber > 0. and j == int(side > 0)):
				continue
			var boot: Vector3 = p[j]
			if boot.y > .237:
				continue
			var heading = Basis(Y, p[2+j].y)
			var seat = pelvis + across * (2 * j - 1)
			# Measured up from the deck. A flat heel leaves the
			# shin roughly forty degrees of travel from vertical.
			var angle = .863 - .94 * clampf(p[2+j].x, 0., .38)
			var over = (seat - boot).dot(heading.z)
			var width = span * .373 * open_knee * (2 * j - 1)
			var outside = (seat - boot).dot(heading.x) * open_knee - width
			# Inside the heel the joint still has its full travel.
			var retreat = clampf(span * cos(angle) - over, 0., span)
			var shin_y = span * sin(angle)
			var clearance = sqrt(maxf(0., shin_y * shin_y - width * width))
			clearance += sqrt(maxf(0., span * span - retreat * retreat - outside * outside))
			var gap = boot.y + clearance - seat.y
			if gap > 0.:
				var limit_load = minf(.205, gap) * (1. - smoothstep(.13, .237, boot.y))
				pelvis.y += .93 * limit_load
				pelvis -= heading.z * .37 * limit_load
	if drive:
		pelvis = drive.center.advance(pelvis, drive.dt, 25. * drive.response, 3.8, 61. * drive.response)
		hip_angles = drive.belt.advance(hip_angles, drive.dt, 27. * drive.response, 13., 184. * drive.response)
		hip_turn = hip_angles.y - spin
	var hip_basis = Basis.from_euler(hip_angles)
	# Rotate about the ball of the support boot before solving leg reach.
	var pivot = -side * kick * (.31 + high * .53) + p.get("pivot", 0.)
	var support_index = 0 if side > 0 else 1
	var pivot_offset = V
	if pivot != 0.:
		var yaw = p.get(2 + support_index, Vector3(0, -.255 * side, 0)).y
		# Anchor the ball of the foot, ahead of the contact sphere.
		pivot_offset = (Basis(Y, yaw).z - Basis(Y, yaw + pivot).z) * BALL
	# Bend into long steps rather than stretching the links to reach a
	# planted boot. The free leg during a kick has its own solve below.
	if p.has("transfer") and down == 0.:
		for j in 2:
			var s = 2 * j - 1
			if (chamber > 0. and s == side) or j == p.get("missing", -1):
				continue
			var offset = (pelvis + hip_basis.x * (.166 * s)) - p[j]
			if j == support_index:
				offset -= pivot_offset
			var span = 1.18 * leg_len
			var limit = sqrt(maxf(.36, span * span - offset.x * offset.x - offset.z * offset.z))
			var compression = clampf(offset.y - limit, 0., .18)
			pelvis.y -= compression
			# A boot stranded behind a clinch may still be out of
			# reach even when the knee is deeply bent. Apply the residual
			# continuously as the support leg unloads.
			offset.y -= compression
			if offset.length_squared() > span * span:
				pelvis += offset.limit_length(span) - offset
	if drive:
		drive.center.constrain(pelvis)
	var hips = Transform3D(hip_basis, pelvis)
	if p.has("ground_hip"):
		var seated = p.ground_hip
		hips = seated.interpolate_with(hips, smoothstep(0., .41, progress))
		hips.origin.y = maxf(hips.origin.y, minf(seated.origin.y, p.rest_pose.hip.origin.y))
	var back_stop = 0.
	if down > 0.:
		# Lift the upper spine against the exhaust stacks or swept fins.
		back_stop = [.126, .125, .115, .306, 0., .166, .208][body]
		if kit[0] == 1 or arms == 1:
			back_stop = minf(back_stop, .129)
	var body_pitch = (
		(
			[.169, .234, .054, -.074, 0., .124, .085][body]
			if idle
			else .137 + (.052 if body == 0 else -.066 if body == 3 else 0.) * sway
		)
		+ tilt.z - .31 * counter.z
		+ wind * .17 + p.get("feint_lean", 0.)
		+ shoulder_drive * (.105 if !kicking else .017)
		+ recoil.z - recoil.y * .38
		+ grab * .1
		- absf(haul) * .36
		+ p.get("press", 0.) * .19
		- back_stop * down
		+ rise * .85 - weight * .105 + push * .115 + settle * .046
	)
	if posture:
		body_pitch += posture.pitch
		bank += posture.roll
	var chest = Transform3D(
		Basis.from_euler(
			Vector3(
				body_pitch + stroke_pitch, chest_turn + post_side * .136 * weight,
				-tilt.x + .31 * counter.x - recoil.x - slip * .34 + side * wind * .13 - kick * side * high * .42
				- post_side * .256 * weight + bank
			)
		),
		Y * COLUMN
	)
	if (posture or drive) and down <= 0.:
		# Let the rib cage travel on an arc about the waist. The
		# shoulders rotate faster than the massive lower assembly.
		# Drive the latter with the planned bend, load on the lead
		# tread and acceleration, leaving its own momentum intact.
		var bend: Vector3 = chest.basis.y.slide(Y) * .51
		var push_off: Vector3 = transfer.slide(Y) * .42 + tilt * .21 - counter * .24
		bend += (hip_basis.transposed() * push_off).slide(Y)
		bend = bend.limit_length(.316)
		if drive:
			bend = drive.lumbar.advance(bend, drive.dt, 16.4 * drive.response, 4.26, 73. * drive.response)
			if bend.length_squared() > .133225:
				bend = bend.limit_length(.365)
				drive.lumbar.constrain(bend)
		bend.y = sqrt(1. - bend.length_squared())
		chest.origin = bend * COLUMN
	if drive:
		var rotation = drive.spine.advance(chest.basis.get_euler(), drive.dt, 24. * drive.response, 11., 160. * drive.response)
		chest.basis = Basis.from_euler(rotation)
		turn = hip_turn + rotation.y
		if drive.deflection != V:
			# Impact torque is resolved in chassis space. Turning the
			# hips into a counter can't reverse the deflection.
			var flexion = hips.basis.transposed() * Basis.from_euler(drive.deflection) * hips.basis
			chest.basis = flexion * chest.basis
			turn += drive.deflection.y
	if p.has("ground_chest"):
		# Carry the chest over the newly planted tread on a single arc.
		# The shoulder sockets and both arms solve from that same frame.
		var over_knee = Basis.from_euler(Vector3(.5, .15 * post_side, -.29 * post_side))
		var climb = p.ground_chest.slerp(over_knee, smoothstep(0., .568, progress))
		var blend = smoothstep(.34, .61, progress)
		chest.basis = (hips.basis.inverse() * climb).slerp(chest.basis, blend)
		if p.bare and progress < .43:
			# A stripped wrist loses the depth of the knuckles. Keep the
			# belt within reach of the planted cuff until the boot takes
			# the weight, so a short forearm won't skid as it straightens.
			var cuff = p.floor_pose * p.rest_pose[p.post * 8 + 2]
			cuff.y = .028
			var socket = hips * chest * Vector3(Spec.span[body] * post_side, Spec.socket_y[body], 0.)
			var reach = socket - cuff
			var cuff_load = smoothstep(.085, .22, progress) * (1. - smoothstep(FRONT_SET, .43, progress))
			hips.origin += (reach.limit_length(arm_len * .987) - reach).limit_length(.081) * cuff_load
	var head = Transform3D(
		Basis.from_euler(
			Vector3(
				(
					(.08 if !idle else [-.065, -.146, .018, .014, 0., -.106, -.015][kit[0]])
					+ wave * .022
					+ block * .24 - tilt.z * .59 + counter.z * .158 + .17 * weight - push * .116
					+ recoil.z - recoil.y * .386
				),
				-turn * .79 + ([.25, .515, .101, .34, 0., .37, .19][kit[0]] + .084 * sin(time * 1.6) if idle else 0.),
				slip * .24 - recoil.x * .64 + tilt.x * .54 - counter.x * .158 + post_side * .19 * weight
			)
		),
		Vector3(0, Spec.neck[body], [.064, .037, .086, .013, 0., .062, .051][body])
	)
	if down == 1. and progress == 0.:
		var seated = p.get("rest_frames")
		if !seated:
			seated = MatContact.settle(kit, hips, chest, head, turn)
		hips = seated[0]
		chest = seated[1]
	var torso = hips * chest
	if posture:
		# Counter-rotate the neck through the *composed* spine and belt.
		# Keep the visor on the opponent through a tuck, dip or shoulder
		# roll. A twisting strike can outrun the bearing's travel.
		var crest = torso.basis * head.basis
		var gaze = Basis.from_euler(Vector3(
			.024 + .031 * block + .35 * posture.chin + .51 * recoil.z,
			turn * .051, -.091 * slip - .42 * recoil.x
		))
		var turn_limit = .57 / maxf(.01, crest.z.angle_to(gaze.z))
		head.basis = torso.basis.inverse() * crest.slerp(gaze, minf(.87, turn_limit))
	if p.has("ground_chest") and progress < .24:
		head = p.rest_pose.head.interpolate_with(head, smoothstep(0., .24, progress))
	if drive:
		# Rotate around the center of the helmet bearing. The sweep and
		# rendered head always use the same local pivot.
		var at = head * VISOR
		var adjustment = Basis.from_euler(drive.look.value + drive.shock)
		head.basis = torso.basis.inverse() * adjustment * torso.basis * head.basis
		head.origin = at - head.basis * VISOR
	if action == "Head ram":
		head.basis = Basis(X, .37 * thrust - .14 * inside) * head.basis
		head.origin.z += .074 * thrust
	var face = torso * head.origin
	var dome = torso * (head * VISOR)
	var frame = {
		"hip": hips,
		"chest": chest,
		"head": head,
		"toe": TOE[legs],
		"twist": turn * .18,
		"lean": 0. if posture else -slip * .18,
		"ram": ram,
		"spin": spin,
		"side": side,
		"effect": p.get("effect", -1),
		"charge": p.get("charge", 0.),
		"jet": p.get("jet",0.),
		"obstruction": Spec.FLARE_REACH,
		"brace": block
	}
	var target = p.get("target", Vector3(0, 1.9, 1.49))
	for j in 2:
		var s = 2 * j - 1
		var lead = 1. if s < 0 else 0.
		var shoulder = torso * Vector3(Spec.span[body] * s, Spec.socket_y[body], 0)
		var hand: Vector3
		var wrist: Vector3
		var length1 = arm_len * .499
		var elbow: Vector3
		if idle:
			# Pose each link from its actual socket. The lead elbow opens
			# farther and the trailing fist hangs just ahead of the hip.
			var flare = [.33, .24, .39, .29, 0., .35, .29][arms] + .024 * wave + (1. - lead) * .12
			var reach = [-.21, -.34, -.19, -.29, 0., -.215, -.273][arms] + lead * .33 - (1. - lead) * .28
			elbow = shoulder + Vector3(s * flare, -1., reach).normalized() * length1
			var pitch = [.63, .49, .29, .47, 0., .52, .43][arms] - lead * [.44, .76, .33, .54, 0., .356, .66][arms]
			pitch += [.045, -.06, .087, -.015, .018, .063, -.039][kit[4]] + wave * .043
			var inward = .12 + lead * .18
			wrist = Vector3(pitch, -s * inward, s * (.14 + lead * .16))
			hand = elbow + Basis.from_euler(wrist).z * length1
		else:
			var extension = 0.
			if posture:
				hand = posture.glove(kit, face, shoulder, s, block)
				hand += lag * (1. - .76 * block)
			else:
				hand = Vector3(s * .285, 1.967 + bounce - low - .132 * lead, .403 + .21 * lead)
				hand += Vector3(s * .027 * wave, 0, -wave * .028)
				# The resting position accommodates each assembly's mass and reach.
				hand += Vector3(
					[.03, .024, -.023, .014, .017, .01, .02][kit[4]] * s,
					[-.061, -.106, .037, -.024, -.056, -.032, -.079][kit[4]],
					[.015, .065, -.028, .137, 0., .008, .076][kit[3]] * lead
				)
				hand += Vector3(.034 * rhythm, .059 * sin(time * 6.13 + s), .077 * rhythm * s) * sway
				hand += (
					Vector3(
						[.063, .017, -.068, .062, 0., .042, .035][arms] * s,
						[-.068, -.088, .078, .034, 0., .021, -.061][arms],
						[.041, .14, .044, .154, 0., .06, .126][arms] * lead
					)
					* sway
				)
				var guard_depth = .628 if p.get("deep_guard", false) else .527
				hand = hand.lerp(Vector3(s * .144, 2.135 - low, guard_depth + .025 * s), block)
				hand += transfer + tilt * .55 + lag * (1. - .74 * block)
			hand += Vector3(-turn_lag * .46, 0., s * (.33 * stride_twist + .16 * turn_lag))
			if !posture:
				hand += Vector3(slip * .31, .072 * step, 0.) + recoil * .46
			if strain > 0.:
				# An arm on the outside opens while the inside glove
				# stays closer to the cheek. Keep guard and attack priority.
				var outward = .55 * strain + .45 * s * counter.x
				var adjust = Vector3(.57 * s, -.56, -.39) * outward - counter * .425
				hand += adjust * (1. - block)
			if p.has("open_guard"):
				hand += Vector3(.38 * s, -.61, -.52) * p.open_guard
			if p.has("feint") and s == p.feint_hand:
				hand += p.feint
			if inside > 0.:
				# Keep the guide for the resting elbow forward of the socket.
				# The fast chest rotation can pass through a fixed guard target
				# and flip the bend plane as the shoulder comes over it.
				var cradle = Vector3(-s * .163, .19, .39)
				if s != side:
					cradle = torso.basis * cradle
				hand = hand.lerp(shoulder + cradle, inside)
			if j == p.get("guard_side", -1):
				hand += p.guard_flex
			hand = hand.lerp(Vector3(.543 * s, 1.723 + absf(haul) * .445, .967), grab)
			if chamber > 0.:
				# Keep one glove near the cheek as the other arm balances the leg.
				var balance = (
					Vector3(s * .82, 1.48, -.16) if side == s else Vector3(s * .29, 2.04, .51)
				)
				match action:
					"Low kick", "Body kick", "High kick":
						if side == s:
							# Hurl the arm out from the turning shoulder.
							# Keep the inside glove high beside the visor.
							var counter_arc = Vector3(s * .676, -.369, -.382)
							balance = shoulder + counter_arc + Vector3(-s * .254, -.115, -.233) * p.cut
						else:
							balance = face + Vector3(s * .285, -.056, .28)
					"Push kick":
						balance = Vector3(.73 * s, 1.51, .08) if side == s else face + Vector3(.27 * s, -.09, .26)
					"Rocket Knee":
						# Snap the near elbow behind the ribs while the
						# opposite hand frames the incoming shoulder.
						if side == s:
							var reach = Vector3(.144 * s, .163, .61)
							var pull = Vector3(.397 * s, -.612, -.302)
							balance = shoulder + reach.lerp(pull, knee)
						else:
							balance = face + Vector3(.296 * s, -.042, .471 - .174 * knee)
					"Quake Stomp", "Axe Heel":
						# Bring the arms down into the stamp. On an
						# axe kick keep the far hand over the jaw.
						var high_hand = Vector3(s * .332, .481, .296)
						var slam = Vector3(s * .316, -.556, .09)
						balance = shoulder + high_hand.lerp(slam, p.cut)
						if action == "Axe Heel" and s != side:
							balance = face + Vector3(.303 * s, -.05, .305)
					"Comet Heel":
						if s == side:
							balance = shoulder + Vector3(.215 * s, .286, .523 - .111 * kick)
						else:
							balance = shoulder + Vector3(.617 * s, -.246, -.324 * kick)
					"Cyclone Kick", "Reap Kick":
						if side == s:
							var reach = Vector3(.537 * s, -.116, .248)
							var cast_out = Vector3(.589 * s, -.392, -.695)
							if action == "Reap Kick":
								cast_out = Vector3(.741 * s, -.15, -.372)
							balance = shoulder + reach.lerp(cast_out, p.wheel)
						else:
							balance = face + Vector3(.31 * s, -.044, .24 + .21 * p.cut)
				var open = .5 * (chamber + kick)
				if p.has("wheel"):
					open = .59 * chamber + .41 * p.wheel
				elif action in ["Rocket Knee", "Quake Stomp", "Axe Heel", "Comet Heel"]:
					open = chamber
				hand = hand.lerp(balance, open)
				if s == side:
					# Sweep around the shoulder rather than through its socket.
					hand += Vector3(.29 * s, -.22, .21) * (4. * open * (1. - open))
				else:
					# Keep the covering wrist clear of the rolling shoulder.
					hand.z += maxf(0., shoulder.z + .28 - hand.z) * chamber
			elif punching:
				if side == s:
					extension = punch
					var draw = V
					match action:
						"Jab":
							draw = Vector3(.026 * s, -.04, -.09)
						"Cross", "Solar Flare":
							draw = Vector3(.135 * s, -.16, -.222)
						"Hook":
							draw = Vector3(.235 * s, -.058, -.135)
						"Body hook":
							draw = Vector3(.18 * s, -.396, -.188)
						"Overhand":
							draw = Vector3(.235 * s, .456, -.154)
						"Uppercut":
							draw = Vector3(.084 * s, -.34, -.258)
					hand += draw * wind
					hand.z -= p.get("draw_back", 0.)
					if action in BOXING:
						hand = boxing(p, shoulder, hand, length1 * 1.986)
					elif action == "Solar Flare":
						# Brace instead of lunging through the defender.
						var span = clampf(target.z-.77,.56,.94*arm_len)
						var brace = Vector3(s*.183+target.x*.38,lerpf(1.59,target.y,.37),span)
						hand = hand.lerp(brace,punch)
					else:
						hand = powered_fist(p, shoulder, hand, length1 * 1.986)
				else:
					var cover = Vector3(s * .23, 2.09 - .4 * low, .434)
					if posture:
						cover = face + Vector3(s * (.121 + Spec.glove_size[kit[4]]), -.065, .192)
						cover.z = maxf(cover.z, shoulder.z + .247)
					if action == "Lance Strike":
						cover = shoulder + Vector3(.487 * s, -.322, -.513)
						hand = hand.lerp(cover, p.lunge)
					else:
						hand = hand.lerp(cover, shoulder_drive * .86)
					hand += Vector3(s * .26, -.185, -.186) * overrun
			if posture and posture.cover[j] > .002 and !(s == side and punching):
				var shell = posture.cover_hand(kit, face, shoulder, s)
				if j == p.get("guard_side", -1):
					shell += p.guard_flex
				hand = hand.lerp(shell, posture.cover[j])
			if down > 0.:
				# One palm catches the fall and posts behind the hip. The
				# free arm reaches forward as the boots come underneath.
				var post = s == post_side
				var cushion = [.159, .152, .188, .135, .166, .171, .151][kit[4]]
				if arms == 1:
					cushion += [.03, .012, .04, .052, .034, .036, .029][kit[4]]
				elif arms == 2 and kit[4] == 3:
					cushion += .023
				var brace = Vector3(s * .81 - spill * .095, cushion, -.37 + spill * s * .14)
				if j == p.get("loose_arm", -1):
					brace.z += p.follow
					brace.x += s * absf(p.follow) * .35
				elif !post and progress > 0.:
					brace = p.floor_pose * p.rest_pose[j * 8 + 2]
				if post and progress > 0.:
					var release = smoothstep(.326, .927, progress)
					var anchor = p.floor_pose * p.rest_pose[j * 8 + 2]
					hand = anchor.lerp(hand, release)
					# Clear the thigh on the way back to guard.
					hand += Vector3(.154 * s, .039, .289) * (4. * release * (1. - release))
				else:
					# Raise the free hand before sweeping across the knee.
					brace += Vector3(-s * .31, 1.12, 1.12) * rise
					brace += Vector3(.118 * s, .21, -.58) * weight
					if p.get("missing", -1) >= 0:
						brace.z -= .116 * weight
					hand = hand.lerp(brace, down)
					# Taper extension before the free elbow locks straight.
					var extra = hand.distance_to(shoulder) - length1 * 1.81
					if extra > 0. and progress > 0.:
						var soften = extra * extra / (extra + length1 * .18)
						hand = hand.move_toward(shoulder, soften * weight)
			var waving = wave_time > .79 and j == p.salute_side
			if waving:
				var lift = smoothstep(.79, 1.48, wave_time)
				hand = hand.lerp(Vector3(s * .68, 1.29, -.96), lift)
			if punching:
				# During the windup the shoulder can advance past a drawn-back
				# hand. Keep the forearm folded in front of its socket.
				var room = .32 * arm_len
				hand.z += maxf(0., shoulder.z + room - hand.z) * smoothstep(0., .42, p.charge)
			wrist = Vector3(
				-.82 + .83 * extension + grab * .68,
				-.193 * s * (1. - extension),
				s * extension * (.17 + .54 * arc)
			)
			if extension > 0.:
				wrist.y -= s * arc * extension
				wrist.x -= dip * extension
			if punching and s == side:
				# Hand off position and velocity from guard to strike, then
				# back to guard even on an interrupted or linked blow.
				if drive and !p.motor.has("pos") and drive.guard[j].primed:
					p.motor.pos = drive.guard[j].value
					p.motor.velocity = drive.guard[j].velocity
					p.motor.reference = drive.guard[j].last
				hand = actuate(p, hand, shoulder, length1 * 1.994)
				if drive:
					drive.guard[j].value = hand
					drive.guard[j].velocity = p.motor.velocity
					drive.guard[j].last = p.motor.reference
					drive.guard[j].primed = true
			elif drive:
				hand = drive.guard[j].advance(hand, drive.dt, 25. * drive.response, 8.8, 128. * drive.response)
			if posture and hand.distance_squared_to(dome) < .21 and !p.has("checked"):
				# The bent elbow brings the cuff up from below. Keep the
				# knuckles on the outside of the helmet as it ducks.
				var knuckles = hand + Vector3(0., .045, .038)
				var clearance = DOME[kit[0]] + Spec.glove_size[kit[4]]
				var line = knuckles - dome
				if line.length_squared() < clearance * clearance:
					line.x = s * maxf(.085, s * line.x)
					line.z = maxf(.058, line.z)
					hand += (line.normalized() * clearance + dome - knuckles).limit_length(.073)
			hand = shoulder + (hand - shoulder).limit_length(length1 * 1.994)
			if drive:
				drive.guard[j].constrain(hand)
			var pole = Vector3(s * (.6 + wind * .25), -1, -.48)
			if chamber > 0. and side == s:
				# When the counterweight hand swings back during a kick,
				# keep the elbow behind it through the vertical position.
				pole = pole.lerp(Vector3(-.2 * s, -.24, -1.), chamber)
			if side == s and punching:
				# A hooking elbow opens level with the fist. A straight stays tucked.
				var flare = clampf(arc * 1.56, 0., 1.) * shoulder_drive
				pole = pole.lerp(Vector3(s, -.09, -.2), flare)
				if action in ["Overhand", "Pile Driver", "Crosscut"]:
					# Start raising the elbow during preparation. Waiting
					# for extension leaves no time to roll the shoulder.
					var wheel = clampf(.85 * wind + .41 * p.charge + .49 * shoulder_drive, 0., 1.)
					var up = .94 if action == "Overhand" else (.452 if action == "Crosscut" else 1.37)
					pole = pole.lerp(Vector3(s * .98, up, -.51), wheel)
				# A jammed punch can fold almost back to the shoulder. Keep
				# the bend hint away from the line of the forearm in that case.
				if p.has("checked"):
					pole.z *= smoothstep(.04, .32, hand.z - shoulder.z)
			if down > 0.:
				var spread = .48 if arms == 1 else -.09
				pole = pole.lerp(Vector3(s, spread, -.62), down)
				pole += Vector3(.71 * s, .16, .46) * rise
				if s == post_side:
					# Clear the shoulder as the loaded elbow folds back.
					pole = pole.lerp(Vector3(.42 * s, -.35, -1.), push)
				if p.has("ground_hip") and progress < .24:
					var k = 8 * j
					var start = p.rest_pose
					var bend = start[k + 1] - .5 * (start[k] + start[k + 2])
					var join = smoothstep(0., .24, progress)
					pole = (p.floor_pose.basis * bend).normalized().lerp(pole, join)
					wrist = (p.floor_pose.basis * Basis.from_euler(start[k + 3])).slerp(Basis.from_euler(wrist), join).get_euler()
			if drive:
				if drive.loaded & (1 << j):
					pole += drive.flex[j] * 4.7
				pole = drive.hinge(j, hand - shoulder, pole)
			elbow = joint(shoulder, hand, pole, length1)
			if drive and s == side and punching:
				var upper = drive.guide(j * 4, elbow - shoulder, 15.6, 468.)
				elbow = shoulder + upper
				var lower = (hand - elbow).normalized() * length1
				hand = elbow + drive.guide(j * 4 + 1, lower, 21.8, 694.)
				drive.guard[j].constrain(hand)
				p.motor.pos = hand
			if inside > 0.:
				# Rotate links about their own sockets. The drive shoulder
				# sweeps past a tucked glove, the ram clears both hands and
				# the elbow arcs across the face with the forearm folded.
				var aim = Vector3(s * .14, -.85, .27)
				var tuck = Vector3(-s * .36, .86, .35)
				if action == "Elbow" and s == side:
					aim = Vector3(s * (.79 - 1.21 * thrust), -.17 + .53 * thrust, .81)
					tuck = Vector3(-s * .94, .46 - .4 * thrust, .21 - .5 * thrust)
				elif action == "Shoulder drive" and s == side:
					# Hide the forearm below the leading shoulder, with
					# the cuff riding the ribs. Folding the links flat
					# puts the wrist inside the shoulder bearing.
					aim = Vector3(.456 * s, -.74, -.60)
					tuck = Vector3(-.11 * s, .23, .89)
				elif action == "Head ram":
					aim = Vector3(.41 * s, -.84, -.27 * thrust)
					tuck = Vector3(-.16 * s, .56, .86 - .11 * thrust)
				elif s != side:
					# Carry the far glove with the rib cage when the lead
					# shoulder turns past it, even in a very deep drive.
					aim = torso.basis * Vector3(s * .21, -.76, .436)
					tuck = torso.basis * Vector3(-s * .39, .971, .41)
				var upper = (elbow - shoulder).normalized().slerp(aim.normalized(), inside)
				var lower = (hand - elbow).normalized().slerp(tuck.normalized(), inside)
				elbow = shoulder + upper * length1
				hand = elbow + lower * length1
				# Fold the arm around the helmet. The elbow is the striking
				# surface here, so preserve it and rotate only the forearm
				# to the nearest point on its sphere outside the shell.
				var cap = dome - Vector3(0., .045, .038)
				var room = DOME[kit[0]] + Spec.glove_size[kit[4]]
				if hand.distance_squared_to(cap) < room * room:
					var axis = cap - elbow
					var gap = maxf(.0001, axis.length())
					axis /= gap
					var along = clampf((gap * gap + length1 * length1 - room * room) / (gap * 2.), -length1, length1)
					var tangent = lower.slide(axis)
					if tangent.length_squared() < .0001:
						tangent = axis.cross(Y if absf(axis.y) < .9 else X) * s
					hand = elbow + along * axis + tangent.normalized() * sqrt(maxf(0., length1 * length1 - along * along))
				if drive:
					# Keep the deflected forearm on its side of a crowded
					# shoulder. A new drive command cannot reset the joint
					# through the other fighter on the very next tick.
					var short = action == "Elbow" and s == side
					lower = hand - elbow
					elbow = shoulder + drive.guide(j * 4, elbow - shoulder, 16. if short else 10.4, 478. if short else 319.)
					hand = elbow + drive.guide(j * 4 + 1, lower, 14., 531.)
					drive.guard[j].constrain(hand)
			var flex = .34 - extension * .21
			if progress > 0. and progress < .47 and s == post_side:
				var seated = posted_hand(p, kit, j, shoulder, hand, pole, length1, wrist, elbow)
				elbow = seated[0]
				hand = seated[1]
				wrist = seated[2]
			else:
				wrist = seat_wrist(elbow, hand, wrist, flex)
			if down == 1. and progress == 0. and !waving:
				# Pivot the wrist as its exact housing comes to rest.
				# Knuckle rails and cuffs have different support planes.
				for trial in 3:
					var height = MatContact.depth(kit[4], MatContact.GLOVE, j, wrist)
					if p.get("bare_arm", -1) == j:
						height = cuff_depth(arms, (elbow - hand).normalized(), s) + .005
					if absf(height - hand.y) < .001:
						break
					hand.y = height
					hand = shoulder + (hand - shoulder).limit_length(length1 * 1.994)
					elbow = joint(shoulder, hand, pole, length1)
					wrist = seat_wrist(elbow, hand, wrist, flex)
			if action == "Solar Flare" and side == s:
				var line = target - hand
				line.z = maxf(.74,line.z)
				line.x += s * .23 * arc_out
				var mount = Basis.from_euler(wrist)
				var aim = Basis(Quaternion(mount.z,line.normalized()))*mount
				wrist = mount.slerp(aim,punch).get_euler()
			if waving:
				# Swing the entire forearm about its solved elbow, keeping
				# the glove seated and the link length unchanged on every kit.
				var u = clampf((wave_time - 1.32) / 1.92, 0., 1.)
				var gain = smoothstep(0., .14, u) * (1. - smoothstep(.81, 1., u))
				var angle = sin(TAU * (2.18 * u - .18 * u * u)) * (.58 - .12 * u)
				var swing = Basis(Vector3.RIGHT, gain * angle)
				hand = elbow + swing * (hand - elbow)
				wrist = (swing * Basis.from_euler(wrist)).get_euler()
		var hip = hips * Vector3(.166 * s, 0, 0)
		var foot = (
			Vector3(s * [.341, .208, .444, .228, 0., .379, .286][legs], .125, -s * [.22, .398, .129, .229, 0., .246, .354][legs])
			if idle
			else p.get(j, Vector3(.34 * s, .125, -s * .322))
		)
		var ankle = p.get(2 + j, Vector3(0, .255 * s, 0))
		if j == support_index:
			ankle.y += pivot
			foot += pivot_offset
		var knee_pos
		if s == side and chamber > 0.:
			if p.has("wheel"):
				foot = roundhouse(p, hip, foot, 1.18 * leg_len)
				if action == "Reap Kick":
					ankle.z += .615 * kick * s
			elif action == "Push kick":
				var tucked = hip + leg_len * Vector3(s * .072, -.343, .398)
				var heel = target + Vector3(p.cast, -.027, .197)
				foot = foot.lerp(tucked, chamber)
				foot = foot.lerp(heel, kick)
				foot.y -= .076 * arc_out
				ankle.x -= .39 * chamber + .211 * kick
				ankle.y *= 1. - .89 * chamber
			elif action == "Rocket Knee":
				# Fold the shin into its launch lane. The knee, not
				# the boot, drives the final two-link solve below.
				var tucked = hip + Vector3(s * .156, -.33, .007)
				foot = foot.lerp(tucked, chamber).lerp(target, kick)
				foot += Vector3(s * arc + p.cast, .23, 0) * arc_out
				foot.x -= (s * arc * .53 + p.cast) * p.through
			elif action == "Quake Stomp":
				# Pass in front of the hip on the lift, brake at the
				# crest, then stamp down. Retract along a lower arc.
				var arch = sin(PI * chamber)
				var lift = hip + Vector3(s * .119, .189 - .481 * p.release, .483)
				var below = target + Vector3(p.cast, -.186, .047)
				foot = foot.lerp(lift, chamber) + Vector3(s * .096, -.249, .204) * arch
				foot = foot.lerp(below, kick)
				ankle.x += .657 * kick - .393 * chamber
				ankle.y *= 1. - chamber
			elif action == "Axe Heel":
				# Open wide of the lead shoulder and bring the heel
				# down a vertical arc. Do not retrace it after impact.
				var down_line = target - hip
				var slope = atan2(down_line.y, maxf(.51, down_line.slide(Y).length()))
				var pitch = lerpf(1.055, clampf(slope - .363, -.34, .27), kick)
				var across = Vector3(s * .794, 0, .608)
				var bearing = across.lerp(down_line.slide(Y).normalized(), kick).normalized()
				var leg = (bearing * cos(pitch) + Y * sin(pitch)) * (1.176 * leg_len)
				leg += Vector3(p.cast, -.197, 0) * p.through
				leg = leg.lerp(Vector3(s * .143, -.46, .365), smoothstep(0., .62, p.release))
				var arch = sin(PI * chamber)
				foot = foot.lerp(hip + leg, chamber) + Vector3(.375 * s, -.286, .31) * arch
				ankle.x -= 1.36 * chamber - .86 * kick
				ankle.y += s * .437 * chamber * (1. - kick)
			elif action == "Comet Heel":
				# Cross the heel in front of the hip before extending
				# the sole along the sightline. Tip the boot onto its edge.
				var tucked = hip + Vector3(-.082 * s, -.199, .309)
				var heel = target + Vector3(p.cast, .06, .251)
				foot = foot.lerp(tucked, chamber).lerp(heel, kick)
				foot += Vector3(.144 * s, -.099, .12) * sin(PI * chamber)
				ankle.x -= .987 * chamber - .387 * kick
				ankle.z += s * .97 * chamber
			if action != "Rocket Knee":
				foot = actuate(p, foot, hip, 1.188 * leg_len)
			foot = hip + (foot - hip).limit_length(1.188 * leg_len)
			ankle += Vector3(
				.37 * (chamber - kick) - .79 * kick,
				-s * .67 * high * kick,
				side * high * .97 * kick
			)
		var bend = Vector3((.273 + .65 * open_knee) * s, 0, 1)
		if p.has("wrestle"):
			bend.x += s * p.wrestle.y
		if down > 0.:
			if progress > 0.:
				# A missing front boot cannot take weight. Gather the
				# remaining foot first and plant it before releasing the arm.
				var rear = j != p.first_boot
				var fold_leg = smoothstep(.379 if rear else .015, REAR_SET if rear else FRONT_SET, progress)
				var gather = sin(PI * fold_leg)
				var heel = p.floor_pose * p.rest_pose[6 + j * 8]
				var start_angle = p.rest_pose[7 + j * 8]
				start_angle.y += p.floor_pose.basis.get_euler().y
				ankle = start_angle.lerp(ankle, fold_leg)
				foot = heel.lerp(foot, fold_leg) + Vector3(.127 * s, .079, 0) * gather
				# A forward pole can line up with the shin and flip
				# the knee inside out while the pelvis is still low.
				# Fold up and out, then point forward under load.
				var tucked = Vector3(s * .43, .86, .06)
				var rest_hint = bend + Y * .67
				var folding = rest_hint.lerp(tucked, smoothstep(0., .32, fold_leg))
				bend = folding.lerp(bend, smoothstep(.025, .43, hip.y - foot.y))
				if p.has("ground_hip") and progress < .21:
					var k = 8 * j + 4
					var start = p.rest_pose
					var axis = start[k + 1] - .5 * (start[k] + start[k + 2])
					bend = (p.floor_pose.basis * axis).normalized().lerp(bend, smoothstep(0., .21, progress))
			else:
				var contact = [.187, .19, .211, .188, 0., .198, .189][legs]
				var reach = 1.19 * leg_len - [.157, .188, .128, .128, 0., .163, .166][legs]
				foot = Vector3(.324 * s - spill * .076, contact, reach)
				foot.z -= maxf(0., s * spill) * .135
				ankle.x -= .78
				ankle.y += .19 * s - spill * .21
				foot.y = MatContact.depth(legs, MatContact.BOOT, j, ankle)
				bend.y = .67
			foot = hip + (foot - hip).limit_length(1.188 * leg_len)
		foot.y = maxf(.125, foot.y)
		if chamber > 0. and s == side:
			# Carry the knee pole around the thigh instead of projecting a
			# constant forward vector through the shin as it passes horizontal.
			var hinge = Vector3(1., 0., -s * (.27 + arc * .85))
			if p.has("wheel"):
				# The bent knee points into the cut, ahead of the ankle.
				hinge.y = s * (.44 + .48 * high) * chamber
			var plane = (foot - hip).cross(hinge).normalized()
			# Carry the hinge around the extended leg, never through it
			# as the folded boot swings back under the thigh.
			bend = bend.normalized().slerp(plane, smoothstep(0., .56, chamber))
		if s == side and p.has("shield"):
			# Clear the deck before pointing the toe down. Guide the
			# knee outward and the heel under it. A rear leg has a
			# longer travel than the one already out in front.
			var up = p.shield
			var arch = 4. * up * (1. - up)
			var lift = Vector3(s * .282, .204, .939).normalized()
			var tuck = Vector3(-s * .157, -.961, -.28).normalized()
			var heel = hip + (lift + tuck) * .595 * leg_len
			foot = foot.lerp(heel, up) + Vector3(.058 * s, .056, -.041) * arch
			foot.y = maxf(.125, foot.y)
			bend = bend.lerp(lift - tuck, up)
			ankle += Vector3(.647 * up, s * .348, s * .143) * up
		if drive:
			if drive.loaded & (4 << j):
				# A planted foot keeps its mark while the knee buckles.
				# An unloaded shin can also recoil away from impact.
				var deflect = drive.flex[j + 2]
				# With the leg straighter there is less hinge travel
				# for a given tilt. Let the knee yield under the blow.
				bend += deflect * 6.
				if s == side and p.has("shield"):
					foot += deflect * (1.23 * p.shield)
					foot.y = maxf(.125, foot.y)
					ankle.z -= deflect.x * 1.35 * p.shield
			bend = drive.hinge(j + 2, foot - hip, bend)
		knee_pos = joint(hip, foot, bend, .595 * leg_len)
		if action == "Rocket Knee" and s == side and chamber > 0.:
			# Rotate fixed-length links. Interpolating endpoints independently
			# used to collapse the shin as the knee rose past the pelvis.
			var thigh = (knee_pos - hip).normalized()
			var shin = (foot - knee_pos).normalized()
			var line = target - hip
			var yaw = clampf(atan2(line.x, maxf(.4, line.z)), -.43, .43)
			var elevation = atan2(line.y, maxf(.52, line.slide(Y).length()))
			var pitch = lerpf(-.336, clampf(elevation + .305, .244, .811), knee)
			var bearing = Vector3(sin(yaw) * cos(pitch), sin(pitch), cos(yaw) * cos(pitch))
			var folded = Vector3(.071 * s, -.399 - .20 * knee, -.902 + .13 * knee)
			knee_pos = hip + thigh.lerp(bearing, chamber).normalized() * .595 * leg_len
			foot = knee_pos + shin.lerp(folded, chamber).normalized() * .595 * leg_len
			ankle.x = .94 * chamber
		if drive and s == side and chamber > 0. and p.release <= 0. and !p.motor.has("contact"):
			var upper = drive.guide(j * 4 + 2, knee_pos - hip, 13.3, 322.)
			knee_pos = hip + upper
			var shin = (foot - knee_pos).normalized() * .595 * leg_len
			foot = knee_pos + drive.guide(j * 4 + 3, shin, 22.7, 628.)
			# A fast rear boot can overrun the rising thigh in the
			# first few frames of a stomp. Lift it clear of the mat as
			# it leaves its tread, with no change while still planted.
			var deck = .125
			if action == "Quake Stomp" and p.kick < .23:
				var travel = (foot - p.get(j, foot)).slide(Y).length()
				deck += .074 * smoothstep(0., .287, travel) * (1. - smoothstep(.08, .23, p.kick))
			if foot.y < deck:
				foot.y = deck
				knee_pos = joint(hip, foot, knee_pos - (hip + foot) * .5, .595 * leg_len)
			if action != "Rocket Knee":
				p.motor.pos = foot
		if s == side and p.has("wheel") and chamber > 0.:
			# Present the instep and distal shin. Save the heel-first
			# angle for a straight push or a powered thrust.
			var line = (foot - knee_pos).normalized()
			var down_slope = atan2(-line.y, maxf(.41, line.z))
			var toe = clampf(down_slope * .78 + .167, -.473, .88)
			ankle.x = lerpf(ankle.x, toe, smoothstep(.19, .96, chamber))
			ankle.z += side * (.36 - .24 * high) * kick
		var offset = j * 8
		frame[offset] = shoulder
		frame[offset + 1] = elbow
		frame[offset + 2] = hand
		frame[offset + 3] = wrist
		frame[offset + 4] = hip
		frame[offset + 5] = knee_pos
		frame[offset + 6] = foot
		frame[offset + 7] = ankle
	if down == 1. and progress == 0. and arms == 1 and p.get("pad_solve", 0) < 3:
		# Long swept pauldrons can bear weight before the chest. Tip
		# the spine and re-solve the two elbows at their planted hands.
		var clearance = .004
		for j in 2:
			if j == p.get("missing_arm", -1):
				continue
			var k = 8 * j
			var upper = MatContact.shaft(arms, MatContact.ARM, j, frame[k], frame[k+1])
			var lower = MatContact.shaft(arms, MatContact.FORE, j, frame[k+1], frame[k+2])
			clearance = minf(clearance, minf(upper.y, lower.y))
		if clearance < .001:
			chest.basis = hips.basis.transposed() * Basis(X, (.005 - clearance) * 2.26) * torso.basis
			var next = p.duplicate()
			next.rest_frames = [hips, chest]
			next.pad_solve = p.get("pad_solve", 0) + 1
			return solve(kit, next, time)
	return frame


# A counterweight arm still has two massive links. During a break in
# balance the wrist can pass close to the moving socket. Limit the turn
# on the final, blended arm so the elbow cannot flip through the chest.
static func guide_guard(a, p: Dictionary):
	var length: float = .499 * Spec.arm_scale[a.kit[3]]
	for j in 2:
		if a.broken[3] == j:
			continue
		var k := j * 8
		var upper: Vector3 = a.body.guide(j * 4, p[k + 1] - p[k], 11., 376.)
		var hinge: Vector3 = p[k] + upper
		var lower: Vector3 = (p[k + 2] - hinge).normalized() * length
		var hand: Vector3 = hinge + a.body.guide(j * 4 + 1, lower, 14., 531.)
		if hand.distance_squared_to(p[k + 2]) + hinge.distance_squared_to(p[k + 1]) < .00000001:
			continue
		p[k + 1] = hinge
		p[k + 2] = hand
		p[k + 3] = seat_wrist(hinge, hand, p[k + 3], .37)
		accept_bend(a, p, k, j, false)
		a.body.guard[j].constrain(hand)


# Guard targets are only a guide. Check all three rigid centers after
# the elbow and cuff have turned, including when another bot presses a
# glove back. The two bearing tangents carry the correction.
static func clear_plate(p: Dictionary, k: int, length: float, pad: float,
		tip: float, center: Vector3, radius: float) -> bool:
	var changed := false
	var line: Vector3 = p[k + 1] - center
	var span := radius + .095
	if line.length_squared() < span * span:
		project_chain(p, k, false, length, 2, -line.normalized(), span - line.length())
		changed = true
	line = p[k + 1].lerp(p[k + 2], .53) - center
	span = radius + .116
	if line.length_squared() < span * span:
		project_chain(p, k, false, length, 1, -line.normalized(), span - line.length())
		changed = true
	line = p[k + 2] - center
	span = radius + pad
	if line.length_squared() < (span + tip) * (span + tip):
		line += Basis.from_euler(p[k + 3]).z * tip
		if line.length_squared() < span * span:
			project_chain(p, k, false, length, 0, -line.normalized(), span - line.length())
			changed = true
	return changed


static func seat_guard(a, p: Dictionary, j: int, dome: Vector3, chest: Vector3, hub: Vector3) -> bool:
	var k := 8 * j
	var length: float = .499 * Spec.arm_scale[a.kit[3]]
	var changed := false
	var bare: bool = a.broken[4] == j
	var tip: float = 0. if bare else .063 + (p.ram if p.side == 2 * j - 1 else 0.)
	var pad: float = .052 if bare else Spec.glove_size[a.kit[4]]
	var other := 1 - j
	var twin: bool = !bare and a.broken[3] != other and a.broken[4] != other
	var near: Vector3 = p[other * 8 + 2]
	var separation := 2. * pad
	var limit: float = separation + .126 + p.ram
	twin = twin and near.distance_squared_to(p[k + 2]) < limit * limit
	if twin:
		var extension: float = .063 + (p.ram if p.side == 2 * other - 1 else 0.)
		near += Basis.from_euler(p[other * 8 + 3]).z * extension
	for pass_id in 5:
		# Don't let a trailing balance arm fold its wrist back into
		# its own shoulder when the fighter throws the hips across.
		var shift := false
		var line: Vector3 = p[k + 2] - p[k]
		var room := .488 * length
		if line.length_squared() < room * room:
			project_chain(p, k, false, length, 0, -line.normalized(), room - line.length())
			shift = true
		if twin:
			line = p[k + 2] + Basis.from_euler(p[k + 3]).z * tip - near
			if line.length_squared() < separation * separation:
				project_chain(p, k, false, length, 0, -line.normalized(), (separation - line.length()) * .62)
				shift = true
		if clear_plate(p, k, length, pad, tip, hub, .192):
			shift = true
		if clear_plate(p, k, length, pad, tip, chest, CHEST[a.kit[1]]):
			shift = true
		if clear_plate(p, k, length, pad, tip, dome, DOME[a.kit[0]]):
			shift = true
		if !shift:
			break
		changed = true
	return changed


static func brace_arm(a, p: Dictionary, j: int):
	var torso: Transform3D = p.hip * p.chest
	seat_guard(a, p, j, torso * p.head * VISOR, torso * STERNUM, p.hip * (core_basis(p) * HUB))


static func turn_cuff(a, p: Dictionary, j: int, pressure: Vector3):
	# Rotate the entire lower link around a planted elbow. The wrist
	# travels on a sphere, with a cap excluded by the fighter's helmet.
	var k := 8 * j
	var hinge: Vector3 = p[k + 1]
	var link: Vector3 = p[k + 2] - hinge
	var mount := Basis.from_euler(p[k + 3])
	var bare: bool = a.broken[4] == j
	var end := link if bare else link + mount.z * .063
	var axis: Vector3 = p.hip * p.chest * p.head * VISOR - hinge
	var room: float = DOME[a.kit[0]] + (.052 if bare else Spec.glove_size[a.kit[4]])
	var aim := (end - pressure.limit_length(.152)).normalized()
	var far := axis.length()
	var reach := end.length()
	if far > .001 and (aim * reach - axis).length_squared() < room * room:
		axis /= far
		var along := clampf((far * far + reach * reach - room * room) / (2. * far * reach), -1., 1.)
		var tangent := aim.slide(axis)
		if tangent.length_squared() < .00001:
			tangent = end.slide(axis)
			if tangent.length_squared() < .00001:
				tangent = axis.cross(Y if absf(axis.y) < .9 else X)
		aim = axis * along + tangent.normalized() * sqrt(1. - along * along)
	var turn := Basis(Quaternion(end.normalized(), aim.normalized()))
	p[k + 2] = hinge + turn * link
	p[k + 3] = (turn * mount).get_euler()


static func guard_clearance(a, p: Dictionary, driving: bool):
	var torso: Transform3D = p.hip * p.chest
	var dome: Vector3 = torso * p.head * VISOR
	var chest := torso * STERNUM
	var hub: Vector3 = p.hip * (core_basis(p) * HUB)
	for j in 2:
		if a.broken[3] == j:
			continue
		var active: bool = driving and int(a.side > 0) == j
		if active and (a.motor.has("contact") or loaded_glove(a)):
			continue
		if seat_guard(a, p, j, dome, chest, hub):
			var k := 8 * j
			accept_bend(a, p, k, j, false)
			a.body.guard[j].constrain(p[k + 2])
			if active and a.motor.has("pos"):
				a.motor.pos = p[k + 2]


# Remaining area under a trapezoidal speed profile. An interrupted
# swing has less time to land, so spend more of it at cruising speed.
static func return_weight(u: float, ramp: float) -> float:
	var cruise = 1. / (1. - ramp)
	if u < ramp:
		return 1. - .5 * cruise * u * u / ramp
	if u > 1. - ramp:
		return .5 * cruise * (1. - u) * (1. - u) / ramp
	return 1. - (u - .5 * ramp) * cruise


# Fold the actual, possibly checked leg back under the fighter. Interpolate
# the individual link directions, not an ankle through the hip. The latter
# can flip the knee through a singularity or run out of time to land.
static func gather(a, pose, dt: float, plant: Vector3, interrupted = false):
	var end = 0. if interrupted else swing_end(a)
	var landing = a.blend_time if interrupted else reset_time(a)
	var remaining = landing - a.clock
	if remaining <= 0.:
		return
	var j = int(a.side > 0)
	var k = 4 + 8 * j
	var hip: Vector3 = pose[k]
	var span = .595 * Spec.leg_scale[a.kit[5]]
	var foot = hip + (plant - hip).limit_length(span * 1.994)
	var pole = Vector3(a.side * .273, 0., 1.)
	var knee = joint(hip, foot, pole, span)
	var duration = landing - end
	var u = (a.clock - end) / duration
	# Remaining fraction to cover this tick. Rebase after every constraint
	# so a boot brushing the guard doesn't snap back to its unopposed path.
	var ramp = .134 if interrupted else .22
	var weight = return_weight(u, ramp)
	var prior = return_weight(maxf(0., u - dt / duration), ramp)
	var next = 1. - weight / maxf(.00001, prior)
	var shin = foot - knee
	var upper = a.pose[k+1] - a.pose[k]
	var lower = a.pose[k+2] - a.pose[k+1]
	# Bring the shin under the thigh first so even a short return clears
	# the surface, then let the knee accept load on the final approach.
	var fold = next * (1. + (.19 if interrupted else .36) * (1. - next) * (1. - u))
	knee = hip + upper.slerp(knee - hip, next)
	foot = knee + lower.slerp(shin, fold)
	# Don't drag the toe through the mat as the shin folds. Keep the
	# remaining horizontal travel in the air until just before touchdown.
	# Lift both links using the transported bend plane. Rotating only
	# the shin can kick it sideways as it passes through vertical.
	var clearance = .125 + .072 * sin(PI * u) ** 2
	if foot.y < clearance:
		var bend = knee - (hip + foot) * .5
		foot.y = clearance
		knee = joint(hip, foot, bend, span)
	pose[k+1] = knee
	pose[k+2] = foot
	var axis = (foot - hip).normalized()
	a.body.axes[j+2] = axis
	a.body.bends[j+2] = (knee - hip).slide(axis).normalized()


# A stagger or combination blends poses in body space, but support
# stays in world space. Keep the sockets on the turning chassis and
# re-seat the hips before solving the hinges around the blended paths.
static func settle_legs(pose, a, free_leg):
	var length = .595 * Spec.leg_scale[a.kit[5]]
	var limit = length * 1.994
	var shift = V
	for j in 2:
		var k = 4 + j * 8
		pose[k] = pose.hip * Vector3(.166 * (2 * j - 1), 0., 0.)
		if j == free_leg or j == a.broken[5]:
			continue
		var offset = pose[k] + shift - pose[k + 2]
		shift += offset.limit_length(limit) - offset
	if shift != V:
		pose.hip.origin += shift
		for k in [0, 1, 2, 4, 8, 9, 10, 12]:
			pose[k] += shift
	for j in 2:
		var k = 4 + j * 8
		var hip = pose[k]
		var foot = pose[k + 2]
		var pole = pose[k + 1] - (hip + foot) * .5
		if j == free_leg:
			# gather() takes over the unloaded links from their actual
			# orientation, even on an interruption halfway through a kick.
			pose[k + 2] = hip + (foot - hip).limit_length(limit)
			foot = pose[k + 2]
		pose[k + 1] = joint(hip, foot, pole, length)
	# Blending two bent arms directly shortens their links and pulls
	# the shoulder away from its mounting plate during a quick switch.
	var torso = pose.hip * pose.chest
	var body = a.kit[1]
	var arm = Spec.arm_scale[a.kit[3]] * .499
	for j in 2:
		var k = 8 * j
		var shoulder = torso * Vector3(Spec.span[body] * (2 * j - 1), Spec.socket_y[body], 0.)
		var hand = shoulder + (pose[k + 2] - shoulder).limit_length(arm * 1.994)
		var pole = pose[k + 1] - (shoulder + hand) * .5
		pose[k] = shoulder
		pose[k + 1] = joint(shoulder, hand, pole, arm)
		pose[k + 2] = hand
		pose[k + 3] = seat_wrist(pose[k + 1], hand, pose[k + 3], .42)


# A missing upper arm leaves the fixed shoulder plate as a purchase point.
static func socket(a, j):
	return j * 9 + (3 if a.broken[3] == j else 4)


# A turn can put the collar between the pulling hand and its purchase
# on the upper arm. Slide the grip along the rounded shoulder until the
# fitted knuckle clears the adjoining plates, without breaking contact.
static func cup(b, slot: int, glove: float, normal: Vector3) -> Vector3:
	var radius: float = b.vol[1][slot] + glove
	var origin: Vector3 = b.vol[0][slot]
	for plate in [0, 1, 2, 3, 12]:
		if plate == slot or b.vol[1][plate] <= 0.:
			continue
		var line: Vector3 = b.vol[0][plate] - origin
		var room: float = b.vol[1][plate] + glove + .003
		if line.distance_squared_to(normal * radius) >= room * room:
			continue
		var span := line.length()
		if span < .0001:
			continue
		var axis := line / span
		var cut := clampf((radius * radius + span * span - room * room) / (2. * radius * span), -1., 1.)
		var along := normal.slide(axis)
		if along.length_squared() < .00001:
			along = (Basis(Y, b.yaw).z - Y * .24).slide(axis)
		normal = axis * cut + along.normalized() * sqrt(1. - cut * cut)
	return normal


# A locked hand removes all but one degree of freedom. The elbow
# still has a circle of travel about the shoulder-to-hand axis. Keep
# the hinge on the outside of the rib cage while the opponent turns.
static func elbow_clear(shoulder: Vector3, elbow: Vector3, hand: Vector3,
		center: Vector3, radius: float) -> Vector3:
	if elbow.distance_squared_to(center) >= radius * radius or hand.distance_squared_to(shoulder) < .000001:
		return elbow
	var axis := (hand - shoulder).normalized()
	var arm := (elbow - shoulder).slide(axis)
	var origin := elbow - arm
	var delta := center - origin
	var toward := delta.slide(axis)
	var scale := arm.length() * toward.length()
	if scale < .00001:
		return elbow
	# Intersect the swivel circle with the armor sphere. The nearer
	# boundary preserves which way the elbow was already passing.
	var cut := (delta.length_squared() + arm.length_squared() - radius * radius) / (2. * scale)
	var limit := acos(clampf(cut, -1., 1.))
	var current := toward.signed_angle_to(arm, axis)
	var target := limit if current >= 0. else -limit
	return origin + arm.rotated(axis, target - current)


static func bind_arms(a, b, weight, pulling):
	var inv = Basis(Y, -a.yaw)
	var length = Spec.arm_scale[a.kit[3]] * .499
	var chest = a.pose.hip * a.pose.chest * STERNUM
	var room = CHEST[a.kit[1]] + .115
	for j in 2:
		if a.broken[3] == j:
			continue
		var k = j * 8
		var slot = socket(b, 1 - j) if pulling else 3 + 9 * (1 - j)
		var shoulder = a.pose[k]
		var target = inv * (b.vol[0][slot] - a.pos) / a.height
		var s = 2 * j - 1
		# The pulling hands cup the shoulders from outside. The defender
		# posts against the front clavicles. Using the inner face of
		# the shoulder as a handle buried those gloves inside the chest.
		var wrap = Vector3(s * .63, -.16, 0.)
		var normal = ((shoulder - target).normalized() + wrap).normalized()
		if !pulling:
			var front: Vector3 = inv * Basis(Y, b.yaw).z
			var line: Vector3 = inv * (a.pos - b.pos).normalized()
			normal = (.33 * front + .67 * line + Vector3(.21 * s, -.32, 0.)).normalized()
		var radius = (a.vol[1][7 + j * 9] + b.vol[1][slot]) / a.height
		if pulling:
			# As the arm runs out of reach, ease the outside hook back
			# along the rounded pauldron towards its nearest surface.
			var line = (shoulder - target).normalized()
			var reach = (target - shoulder).length() - radius
			normal = normal.slerp(line, smoothstep(1.69, 2.094, reach / length))
			normal = inv * cup(b, slot, a.vol[1][7 + j * 9], inv.transposed() * normal)
		var grab = Basis.from_euler(Vector3(-.12, -s * .52, s * .39))
		var wrist = Basis.from_euler(a.pose[k + 3]).slerp(grab, weight).get_euler()
		var bend = a.pose[k + 1] - (shoulder + a.pose[k + 2]) * .5
		var pole = bend.normalized().slerp(Vector3(s * (.84 if pulling else .21), -1., -.34).normalized(), weight)
		# Refine the offset from the fitted knuckle so wide grips stay
		# seated on the shoulder when the elbow changes the wrist angle.
		var hand: Vector3
		var elbow: Vector3
		for pass_index in 2:
			var tip = V if a.broken[4] == j else Basis.from_euler(wrist).z * .063
			hand = a.pose[k + 2].lerp(target + normal * radius - tip, weight)
			# Thread one hand high and outside while the other posts
			# underneath. Give the incoming guards room to pass.
			var lane = Vector3(s * .142, .095, -.051) if pulling else Vector3(-s * .063, -.118, -.084)
			hand += lane * (4. * weight * (1. - weight))
			if !pulling:
				# When the opponent turns beyond the back shoulder
				# the far collar disappears behind the defender's
				# own ribs. Slide that post down and out along the
				# breastplate instead of reaching through the body.
				var outside = (shoulder - chest).normalized()
				var depth = (hand - chest).dot(outside)
				if depth < .14:
					var lost = smoothstep(0., .48, .14 - depth)
					hand += outside * (.14 - depth) - Y * (.135 * lost)
					var offset = hand - chest
					var minimum = room + .115
					if offset.length_squared() < minimum * minimum:
						hand = chest + offset.normalized() * minimum
			hand = shoulder + (hand - shoulder).limit_length(length * 1.994)
			elbow = joint(shoulder, hand, pole, length)
			elbow = elbow_clear(shoulder, elbow, hand, chest, room)
			wrist = seat_wrist(elbow, hand, wrist, .42)
		var lower: Vector3 = hand - elbow
		elbow = shoulder + a.body.guide(j * 4, elbow - shoulder, 11., 404.)
		hand = elbow + a.body.guide(j * 4 + 1, lower, 14., 531.)
		wrist = seat_wrist(elbow, hand, wrist, .42)
		a.pose[k + 1] = elbow
		a.pose[k + 2] = hand
		a.pose[k + 3] = wrist
		# The torso can arrive before a posting arm or a wrapping
		# hand finishes turning. Slide it over the moving armor.
		brace_arm(a, a.pose, j)
		accept_bend(a, a.pose, k, j, false)
		a.body.guard[j].constrain(a.pose[k + 2])


# Interpolate the point on the tread through a planted turn. The chord
# between two ankle positions cuts inside the arc around that point.
static func mix_boot(pose, other, k, fraction):
	var from: Vector3 = pose[k + 1]
	var to: Vector3 = other[k + 1]
	var angle := from.lerp(to, fraction)
	angle.y = lerp_angle(from.y, to.y, fraction)
	var foot: Vector3 = pose[k].lerp(other[k], fraction)
	if foot.y <= .12501 and absf(from.y - to.y) > .01:
		var start = Basis(Y, from.y).z
		var end = Basis(Y, to.y).z
		foot += (start.lerp(end, fraction) - Basis(Y, angle.y).z) * BALL
	elif from.x != to.x and from.x >= 0. and to.x >= 0. and foot.y < .25:
		# A rising heel rotates around the fitted tread. Follow its arc
		# when both samples still have the same point on the deck.
		var toe = Vector3(0., -.123, pose.toe)
		var start = Basis.from_euler(from) * toe
		var end = Basis.from_euler(to) * toe
		if absf(pose[k].y + start.y - .002) < .00001 and absf(other[k].y + end.y - .002) < .00001:
			foot += start.lerp(end, fraction) - Basis.from_euler(angle) * toe
	pose[k] = foot
	pose[k + 1] = angle


static func mix_pose(pose, other, fraction, anchored = false, free_leg = -1):
	for k in pose:
		if k is int and k >= 16:
			if other.has(k):
				pose[k] = pose[k].lerp(other[k], fraction)
			continue
		# A stagger can interrupt a running step. Its frozen local foot
		# coordinates belong to the old root, never drag them with the new one.
		if k in [6, 14]:
			if !anchored or k == 6 + free_leg * 8:
				mix_boot(pose, other, k, fraction)
			continue
		if k in [7, 15, "side", "effect"]:
			continue
		if k in [3, 11]:
			# Blend the whole bearing across the vertical guard and replay
			# wrap-around, where Euler interpolation can spin the glove.
			pose[k] = Basis.from_euler(pose[k]).slerp(Basis.from_euler(other[k]), fraction).get_euler()
			continue
		pose[k] = (
			pose[k].interpolate_with(other[k], fraction)
			if pose[k] is Transform3D
			else lerp(pose[k], other[k], fraction)
		)
	# Interpolated elbow and hand positions can shorten the forearm
	# during a flinch. Keep the cuff on its new axis, including in replay.
	for j in [3, 11]:
		pose[j] = seat_wrist(pose[j - 2], pose[j - 1], pose[j], .42)


# Compound hit volumes are centered on the same solved joints as the meshes.
# Each slot is stable across frames, even after a piece is detached.
# Radii, zone and side labels only change when an assembly comes off.
# Keep the layout on the fighter. Each sweep gets a fresh set of centers,
# including retries after contact. Never edit a previous tick's geometry.
static func layout(a, mask):
	var radii = PackedFloat32Array([
		DOME[a.kit[0]],
		CHEST[a.kit[1]], .192])
	var zones = PackedInt32Array([0,1,2])
	var sides = PackedInt32Array([-1,-1,-1])
	for j in 2:
		var arm = Integrity.attached(a.broken, 3, j)
		var fist = Integrity.attached(a.broken, 4, j)
		var leg = Integrity.attached(a.broken, 5, j)
		var r = Spec.leg_size[a.kit[5]]
		radii.append_array(PackedFloat32Array([
			[.17, .149, .198, .145, 0., .179, .156][a.kit[1]],
			[.153, .14, .181, .143, 0., .164, .148][a.kit[3]] if arm else 0.,
			.095 if arm else 0., .116 if arm else 0.,
			Spec.glove_size[a.kit[4]] if fist else .052 if arm else 0.,
			r if leg else 0., r + .034 if leg else 0., r if leg else 0., .136 if leg else 0.]))
		zones.append_array(PackedInt32Array([1,3,3,3,4 if fist else 3,5,5,5,5]))
		sides.append_array(PackedInt32Array([-1,j,j,j,j,j,j,j,j]))
	for k in radii.size():
		radii[k] *= a.height
	return [mask, radii, zones, sides, a.height, a.kit.duplicate()]


static func shapes(a):
	var pose = a.pose
	var root = Transform3D(Basis(Y, a.yaw).scaled(Vector3.ONE * a.height), a.pos + Y * a.air)
	var hips = root * pose.hip
	var chest = hips * pose.chest
	var skull = chest * pose.head
	var mask = a.broken[3] * 9 + a.broken[4] * 3 + a.broken[5]
	var data = a.get("geometry")
	if !data or data[0] != mask or data[4] != a.height or data[5] != a.kit:
		data = layout(a, mask)
		a.geometry = data
	var points = PackedVector3Array()
	points.resize(21)
	points[0] = skull * VISOR
	points[1] = chest * STERNUM
	points[2] = hips * (core_basis(pose) * HUB)
	for j in 2:
		var k = j * 8
		var idx = 3 + j * 9
		var s = j * 2 - 1
		points[idx] = chest * Vector3(Spec.span[a.kit[1]] * .53 * s, .367, .043)
		points[idx+1] = root * pose[k]
		points[idx+2] = root * pose[k+1]
		points[idx+3] = root * pose[k+1].lerp(pose[k+2], .53)
		var hand = pose[k+2]
		if data[2][idx+4] == 4:
			var piston = pose.ram if pose.side == s else 0.
			hand += Basis.from_euler(pose[k+3]).z * (.063 + piston)
		points[idx+4] = root * hand
		points[idx+5] = root * pose[k+4].lerp(pose[k+5], .53)
		points[idx+6] = root * (pose[k+5] + Z * .062)
		points[idx+7] = root * pose[k+5].lerp(pose[k+6], .52)
		var boot = Basis.from_euler(pose[k+7])
		var contact = boot.z * .14
		if a.kit[5] == 3 and boot.z.y > .59:
			contact -= boot.z * (.207 * smoothstep(.59, .92, boot.z.y))
		points[idx+8] = root * (pose[k+6] + contact)
	return [points, data[1], data[2], data[3]]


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


static func contact(a, b, indices, dt, start = 0., finish = 1., grabbing = false):
	var best = INF
	var found = []
	for k in indices:
		if a.vol[1][k] <= 0:
			continue
		var p0 = a.prev[0][k]
		var step = a.vol[0][k] - p0
		for j in b.vol[0].size():
			if b.vol[1][j] <= 0 or (grabbing and b.vol[2][j] in [0, 5]):
				continue
			var offset = b.prev[0][j] - p0
			var rel = step - (b.vol[0][j] - b.prev[0][j])
			# Only the part of this tick inside the strike window can score.
			var toi = start + sweep(offset - rel * start, -rel, a.vol[1][k] + b.vol[1][j])
			if toi > finish or toi >= best:
				continue
			var n = (offset - rel * toi).normalized()
			var speed = rel.dot(n) / dt
			if speed < .53:
				continue
			best = toi
			found = [b.vol[2][j], p0 + step * toi + n * a.vol[1][k], n, speed, j, k, toi]
	return found
