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
var pitch_rate: float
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
	wake = maxf(.76, a.fall_span + .25)
	skid = minf(a.vel.length(), 3.)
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


func advance(a, dt: float, recover: bool):
	a.down_time += dt
	var t: float = a.down_time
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
	if land >= .25:
		return rest
	var u = minf(1., t / a.fall_span)
	var tilt: float = a.down
	var side: float = a.fall_side
	var p = rest.duplicate()
	var hip: Transform3D = start.hip.interpolate_with(rest.hip, tilt)
	var age = maxf(0., land)
	# A small, lossy bounce. The ribs and neck keep rotating after the
	# pelvis touches down, then settle against the shoulder plates.
	var bounce = maxf(0., age * (.115 * impact_speed - .5 * G * age))
	var fall_time = minf(t, a.fall_span)
	var dy = fall_time * (speed - .5 * G * fall_time) - a.air
	hip.origin.y = start.hip.origin.y + (dy + bounce) / a.height
	var roll = side * sin(PI * u) * .5
	hip.basis = Basis(Vector3.BACK, roll) * hip.basis
	p.hip = hip
	var lag = .108 * smoothstep(.5, 1., u) * exp(-25. * age) * cos(27. * age)
	var chest: Transform3D = start.chest.interpolate_with(rest.chest, tilt)
	chest.basis = Basis(X, lag) * chest.basis
	p.chest = chest
	var head: Transform3D = start.head.interpolate_with(rest.head, tilt)
	head.basis = Basis(X, -.12 * sin(u * PI) + lag * .53) * head.basis
	p.head = head
	var torso = hip * chest
	var release = smoothstep(0., .18, t)
	for key in ["ram", "twist", "lean", "brace", "charge", "spin"]:
		p[key] = lerpf(start[key], rest[key], release)
	for j in 2:
		var s = j * 2 - 1
		var k = j * 8
		var shoulder = torso * Vector3(Spec.span[a.kit[1]] * s, Spec.socket_y[a.kit[1]], 0)
		solve_arm(a, p, k, j, s, shoulder, u, land)
		solve_leg(a, p, k, j, s, hip * Vector3(.166 * s, 0, 0), u, land)
	return p


func solve_arm(a, p, k, j, s, shoulder, u, land):
	var t: float = a.down_time
	var length = .499 * Spec.arm_scale[a.kit[3]]
	var bracing = j == post
	var reach = smoothstep(.07, .96 if bracing else 1.19, u + maxf(0., land) * 2.)
	var hand = start[k + 2] + hand_drift[j] * (t * exp(-8. * t))
	hand = hand.lerp(rest[k + 2], reach)
	# The unweighted arm keeps moving past the first contact.
	hand += Vector3(.23 * s, .16 if bracing else .36, .12) * sin(PI * reach)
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
	p[k] = shoulder
	p[k + 1] = elbow
	p[k + 2] = hand
	p[k + 3] = Rig.seat_wrist(elbow, hand, wrist.get_euler(), .42)


func solve_leg(a, p, k, j, s, hip, u, land):
	var length = Spec.leg_scale[a.kit[5]] * .595
	var free = j != post
	var ankle = start[k + 6]
	var lift = 0.
	if !thrown:
		# Leave a loaded heel on the canvas as the torso is driven back.
		var anchor = origin + Basis(Y, yaw) * ankle * a.height
		ankle = Basis(Y, -a.yaw) * (anchor - a.pos) / a.height
		lift = .14 if free else .33
	var reach = smoothstep(lift, 1., u)
	var foot = ankle.lerp(rest[k + 6], reach)
	# The heel still has height at back contact. Let it coast and fall
	# under gravity separately, instead of bouncing both boots in sync.
	var height = (.145 if free else .043) + skid * (.039 if free else .017)
	var age = maxf(0., land)
	var travel = maxf(0., height - .5 * G * age * age)
	foot.y += travel * smoothstep(lift, .92, u) / a.height
	foot.z -= travel * .54 * reach
	foot = hip + (foot - hip).limit_length(length * 1.994)
	foot.y = maxf(.125, foot.y)
	p[k + 4] = hip
	p[k + 5] = hinge(j * 2 + 1, hip, foot, length, smoothstep(0., .94, u))
	p[k + 6] = foot
	p[k + 7] = Basis.from_euler(start[k + 7]).slerp(Basis.from_euler(rest[k + 7]), reach).get_euler()
