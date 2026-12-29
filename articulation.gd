extends RefCounted

# State belongs to the fighter, never to an animation. Drives are in the
# translating, turning chassis frame. Root acceleration and impact impulses
# enter via Rig.balance and Bout.recoil_step. The stance solver still has
# final authority over the position of each loaded boot.
class Drive:
	var value := Vector3.ZERO
	var velocity := Vector3.ZERO
	var last := Vector3.ZERO
	var primed := false

	func advance(goal: Vector3, dt: float, rate: float, speed: float, acceleration: float) -> Vector3:
		if !primed:
			value = goal
			last = goal
			primed = true
		if dt <= 0.:
			return value
		# Critically damped tracking with a bounded feed-forward term.
		# A discontinuity in a command can't instantaneously stop a link.
		var feed := ((goal - last) / dt).limit_length(speed)
		var force := (goal - value) * rate * rate + (feed * .63 - velocity) * (1.72 * rate)
		last = goal
		velocity += force.limit_length(acceleration) * dt
		velocity = velocity.limit_length(speed)
		value += velocity * dt
		return value

	func constrain(actual: Vector3):
		var error := value - actual
		if error.length_squared() > .0000001:
			var normal := error.normalized()
			velocity -= normal * maxf(0., velocity.dot(normal))
			value = actual


# Compliance of the spine around its bearing, and give at the belt.
# Slots follow Integrity's head, chest, core, arms, fists, legs order.
const TORSION = [3.3, 5.2, 4.1, 2.45, 1.7, .78]
const TRANSLATION = [.19, .5, 1.63, .36, .21, .71]
const DECAY = 9.1
const FREQUENCY = 13.7
const STIFFNESS = DECAY * DECAY + FREQUENCY * FREQUENCY

var look := Drive.new()
var shock := Vector3.ZERO
var angular := Vector3.ZERO
var center := Drive.new()
var belt := Drive.new()
# Horizontal direction cosines of the waist column in the belt frame.
# This lower bearing carries the weight of the entire shoulder assembly.
var lumbar := Drive.new()
var spine := Drive.new()
# The shoulder yoke can twist against the commanded turn. The controller
# still has its own velocity when this compliance winds back out.
var deflection := Vector3.ZERO
var torsion := Vector3.ZERO
var guard := [Drive.new(), Drive.new()]
var compression := {}
var bends := [Vector3.ZERO, Vector3.ZERO, Vector3.ZERO, Vector3.ZERO]
var axes := [Vector3.ZERO, Vector3.ZERO, Vector3.ZERO, Vector3.ZERO]
var knee_clearance := Vector2.ZERO
# Initial world-space velocity if an impact takes a tread off the deck.
# The standing leg, not a root displacement, must arrest this motion.
var scuff := Vector3.ZERO
# Independent compliance at the two elbow and two knee bearings. The
# drives still solve the requested movement under the external load.
var flex := [Vector3.ZERO, Vector3.ZERO, Vector3.ZERO, Vector3.ZERO]
var kickback := [Vector3.ZERO, Vector3.ZERO, Vector3.ZERO, Vector3.ZERO]
var loaded := 0
var dt := 0.
var response := 1.


# A contact does not move a joint on the scoring frame. Inject velocity
# into the struck chain, around the actual spine pivot, before the next
# servo update. This is deformation relative to the translating chassis.
func absorb(a, slot: int, point: Vector3, impulse: Vector3, support: float, guarded: bool, active: bool):
	var inv := Basis(Vector3.UP, -a.yaw)
	var dv: Vector3 = inv * impulse / (a.mass * a.height)
	var hit: Vector3 = inv * (point - a.pos - Vector3.UP * a.air) / a.height
	var torso: Transform3D = a.pose.hip * a.pose.chest
	var zone: int = a.vol[2][slot]
	var lever := (hit - torso.origin).cross(dv)
	var yield_ratio := 1. - .32 * support
	# A high cross torques the upper bearing. A blow at the belt
	# folds it the other way and drives the pelvis back under it.
	var shock: Vector3 = lever * TORSION[zone] * yield_ratio
	shock.y *= .51
	var arm := zone == 3 or zone == 4
	# Resolve the same impulse about the heel of the waist column.
	# A leg strike principally removes support, while a shoulder hit
	# sends the loaded end of the column away before it winds back up.
	if zone != 5:
		var moment: Vector3 = (hit - a.pose.hip.origin).cross(dv)
		var local: Vector3 = a.pose.hip.basis.transposed() * moment
		var bend := local.cross(Vector3.UP) * yield_ratio
		lumbar.velocity += (bend * (1.07 if arm else 1.89)).limit_length(2.94)
	spine.velocity += shock.limit_length(5.2) * (.44 if arm else 1.)
	if zone != 5:
		var moment := lever
		var give: float = [1.71, 2.13, 3.08, 5.85, 6.46][zone]
		if arm:
			# A bent elbow absorbs shear locally. Load down the
			# forearm reaches the shoulder as the glove folds into it.
			var j: int = a.vol[3][slot]
			var root: Vector3 = a.pose[j * 8]
			var axis := (root - hit).normalized()
			var bearing := maxf(0., axis.dot(dv.normalized()))
			moment = (root - torso.origin).cross(dv).lerp(lever, .46 + .45 * bearing)
			give *= (.74 + .26 * bearing) * (1.13 if guarded else 1.)
		moment.y *= .73 if arm else .32
		var load := moment * give * yield_ratio
		torsion += load.limit_length(5.26 if arm else 3.56)
	var base: Vector3 = dv * TRANSLATION[zone] * yield_ratio
	if zone == 2:
		base.y -= .32 * dv.length()
	center.velocity += base.limit_length(2.84)
	var side: int = a.vol[3][slot]
	if side < 0:
		return
	var leg := zone == 5
	var j := side + (2 if leg else 0)
	var index := 8 * side + (4 if leg else 0)
	var reach: float = hit.distance_to(a.pose[index])
	var free_end := smoothstep(.1, .95, reach)
	var gain := lerpf(3.1, 2.6, free_end) if leg else lerpf(2., 3.13, free_end)
	if guarded:
		gain *= 1.35 if leg else .85
	kickback[j] += (dv * gain).limit_length(5.3)
	loaded |= 1 << j
	# A strike already in flight can be knocked off its line, but
	# a kick cannot tug a planted boot toward a new location.
	if !leg:
		guard[side].velocity += (dv * (1.36 + 1.13 * free_end)).limit_length(4.35)
	if active and a.motor.has("velocity"):
		a.motor.velocity += (dv * (1.22 + 1.47 * free_end)).limit_length(4.86)


func release(dt_seconds: float):
	if deflection != Vector3.ZERO or torsion != Vector3.ZERO:
		# A slower, heavily damped flex under the short local impact.
		# Integrate the angular impulse independently of render cadence.
		const LOSS := 8.6
		const RATE := 9.3
		const K := LOSS * LOSS + RATE * RATE
		var decay := exp(-LOSS * dt_seconds)
		var cos_t := decay * cos(RATE * dt_seconds)
		var sin_t := decay * sin(RATE * dt_seconds) / RATE
		var last := deflection
		deflection = ((cos_t + LOSS * sin_t) * last + sin_t * torsion).limit_length(.237)
		torsion = (cos_t - LOSS * sin_t) * torsion - K * sin_t * last
		if torsion.length_squared() + K * deflection.length_squared() < .00004:
			deflection = Vector3.ZERO
			torsion = Vector3.ZERO
	if !loaded:
		return
	# Exact damped spring, peaking at about four simulation steps.
	var envelope := exp(-DECAY * dt_seconds)
	var c := envelope * cos(FREQUENCY * dt_seconds)
	var s := envelope * sin(FREQUENCY * dt_seconds) / FREQUENCY
	for j in 4:
		if !(loaded & (1 << j)):
			continue
		var offset: Vector3 = flex[j]
		var rate: Vector3 = kickback[j]
		flex[j] = ((c + DECAY * s) * offset + s * rate).limit_length(.194)
		kickback[j] = (c - DECAY * s) * rate - STIFFNESS * s * offset
		if kickback[j].length_squared() + STIFFNESS * flex[j].length_squared() < .00004:
			loaded &= ~(1 << j)
			flex[j] = Vector3.ZERO
			kickback[j] = Vector3.ZERO


# Track the rival independently of the chest, including before the feet
# turn on a target change. A hit can momentarily overpower the neck drive.
func track(ray: Vector3, dt_seconds: float, gain: float):
	var yaw = clampf(atan2(ray.x, ray.z), -.74, .74)
	var pitch = clampf(-atan2(ray.y, maxf(.2, ray.slide(Vector3.UP).length())), -.63, .49)
	look.advance(Vector3(pitch, yaw, 0.) * gain, dt_seconds, 15., 4.9, 56.)
	if angular == Vector3.ZERO and shock == Vector3.ZERO:
		return
	# Closed form of a damped torsion spring. Fast initial deflection,
	# one small overshoot and a quiet return to the tracking position.
	var decay = exp(-12. * dt_seconds)
	var c = decay * cos(17. * dt_seconds)
	var s = decay * sin(17. * dt_seconds) / 17.
	var offset = shock
	shock = ((c + 12. * s) * offset + s * angular).limit_length(.34)
	angular = (c - 12. * s) * angular - 433. * s * offset
	if angular.length_squared() + 433. * shock.length_squared() < .00001:
		shock = Vector3.ZERO
		angular = Vector3.ZERO


func reset():
	compression.clear()
	knee_clearance = Vector2.ZERO
	scuff = Vector3.ZERO
	look.value = Vector3.ZERO
	look.velocity = Vector3.ZERO
	look.last = Vector3.ZERO
	shock = Vector3.ZERO
	angular = Vector3.ZERO
	deflection = Vector3.ZERO
	torsion = Vector3.ZERO
	center.primed = false
	belt.primed = false
	lumbar.primed = false
	spine.primed = false
	for arm in guard:
		arm.primed = false
		arm.velocity = Vector3.ZERO
	center.velocity = Vector3.ZERO
	belt.velocity = Vector3.ZERO
	lumbar.velocity = Vector3.ZERO
	spine.velocity = Vector3.ZERO
	axes.fill(Vector3.ZERO)
	loaded = 0
	flex.fill(Vector3.ZERO)
	kickback.fill(Vector3.ZERO)


# Transport the bend plane along the moving chain. Projecting an authored
# elbow/knee hint from scratch can reverse the hinge when the limb passes
# through the hint or approaches full extension.
func hinge(index: int, ray: Vector3, hint: Vector3) -> Vector3:
	var axis := ray.normalized()
	if axis == Vector3.ZERO:
		return hint
	var aim := hint.slide(axis)
	if index >= 2 and knee_clearance[index - 2] != 0.:
		# A shin displaced by the other fighter keeps its line until
		# the leg can unwind. Avoid immediately turning back into it.
		var turn := knee_clearance[index - 2]
		aim = aim.rotated(axis, turn)
		knee_clearance[index - 2] = move_toward(turn, 0., dt * 3.8)
	var old: Vector3 = axes[index]
	var pole := aim.normalized()
	if old != Vector3.ZERO and axis != Vector3.ZERO:
		var carry: Vector3 = Quaternion(old, axis) * bends[index]
		var confidence := smoothstep(.015, .27, aim.length_squared())
		var angle := carry.signed_angle_to(pole, axis)
		var limit := dt * (10. if index >= 2 else 13.)
		var step := angle * confidence * (1. - exp(-23. * dt))
		pole = carry.rotated(axis, clampf(step, -limit, limit))
	if dt > 0. and pole != Vector3.ZERO:
		axes[index] = axis
		bends[index] = pole
	return pole


# Keep a material frame on the eight rigid limb segments. The old
# projection of the fighter's X axis becomes singular on a lateral
# sweep. Transport the shaft's X axis with its swing and relax twist
# back toward neutral only when that projection is well conditioned.
const LINKS = [0, 1, 4, 5, 8, 9, 12, 13]
var shafts := PackedVector3Array()
var tangents := PackedVector3Array()
var swings := PackedVector3Array()
var step_time := 0.
var cuffs := [Basis.IDENTITY, Basis.IDENTITY]


# The end-effector motor cannot by itself limit joint speed. A short
# motion of a glove near the shoulder (or of a boot near the hip) can
# demand half a turn of the upper link. Slew the link on its own sphere.
# Use the last *resolved* direction, so a change of action, deflection or
# second sample for contact continues from the same physical joint.
func guide(i: int, link: Vector3, rate: float, torque: float) -> Vector3:
	if step_time <= 0. or shafts[i] == Vector3.ZERO:
		return link
	var last := -shafts[i]
	var diff := link.normalized() - last
	var limit := rate * step_time
	var bend := swings[i].slide(last).limit_length(limit)
	var budget := torque * step_time * step_time
	if diff.length_squared() <= limit * limit and diff.distance_squared_to(bend) <= budget * budget:
		return link
	var command := diff.limit_length(limit)
	# Friction in the bearing arrests overshoot on a change of direction.
	var retained := bend * (.42 if bend.dot(command) < 0. else .87)
	var turn := retained + (command - retained).limit_length(budget)
	return (last + turn).normalized() * link.length()


func orient(pose: Dictionary, step: float):
	# Swing with the final knuckle axis, but slew the roll of the
	# housing about it independently. A reversed forearm can otherwise
	# swap the two sides of the glove in one frame. Its contact geometry
	# and the telescoping piston are both on the unchanged Z axis.
	for j in 2:
		var k := j * 8 + 3
		var bearing := Basis.from_euler(pose[k])
		var old: Basis = cuffs[j]
		if step_time > 0. and old.x.dot(bearing.x) < .996:
			var carried := Quaternion(old.z, bearing.z) * old.x
			var twist := carried.signed_angle_to(bearing.x, bearing.z)
			var limit := step * 10.4
			if absf(twist) > limit:
				bearing = bearing.rotated(bearing.z, clampf(twist, -limit, limit) - twist)
				pose[k] = bearing.get_euler()
		cuffs[j] = bearing
	if shafts.is_empty():
		shafts.resize(8)
		tangents.resize(8)
		swings.resize(8)
	step_time = step
	for i in 8:
		var k: int = LINKS[i]
		var y: Vector3 = (pose[k] - pose[k + 1]).normalized()
		if y == Vector3.ZERO:
			pose[16 + i] = Vector3.RIGHT
			continue
		var facing := Vector3.RIGHT.slide(y)
		var x := facing.normalized()
		if shafts[i] != Vector3.ZERO and y != Vector3.ZERO:
			x = Quaternion(shafts[i], y) * tangents[i]
			var confidence := smoothstep(.05, .72, facing.length_squared())
			if confidence > 0.:
				var turn := x.signed_angle_to(facing, y)
				x = x.rotated(y, clampf(turn * 9., -5., 5.) * step * confidence)
			x = x.slide(y).normalized()
		if x == Vector3.ZERO:
			x = Vector3.UP.slide(y).normalized()
		swings[i] = (shafts[i] - y) if shafts[i] != Vector3.ZERO else Vector3.ZERO
		shafts[i] = y
		tangents[i] = x
		pose[16 + i] = x
