extends RefCounted
# Contacts which hold no score: withdrawing hands, the off arm, crowded
# knees and the run-in before a blow. Work on the actual articulated
# shapes after the two scoring sweeps have seen the same snapshot.
const Rig = preload("res://rig.gd")
const Spec = preload("res://spec.gd")
const Y = Vector3.UP
const PLATES = [0, 1, 2, 3, 4, 12, 13]
const WITH_THIGHS = [0, 1, 2, 3, 4, 12, 13, 8, 17]
const WITH_LEFT_KNEE = [0, 1, 2, 3, 4, 12, 13, 8, 17, 9]
const WITH_RIGHT_KNEE = [0, 1, 2, 3, 4, 12, 13, 8, 17, 18]


static func loaded_plates(sim, a) -> Array:
	if a.state not in sim.KICKS and a.state != "Check" and !a.blend_kick:
		return PLATES
	# A knee driven up the middle is itself the scoring surface.
	# The shin carries a round kick. Its knee can bear weight if an
	# advancing opponent crowds the arc or traps it on the return.
	if a.state == "Rocket Knee" or a.state == "Check":
		return WITH_THIGHS
	return WITH_RIGHT_KNEE if a.side > 0 else WITH_LEFT_KNEE


# Occupied depth of the stance along the current line of entry. A turn
# outside a planted lead lets the hips come closer. A raised knee isn't
# another supporting leg. The loaded tread and shin keep their lane.
static func stance(a, front: Vector3) -> float:
	var h: float = a.height
	var toe := 0.
	var knee := 0.
	for j in 2:
		var boot := 11 + 9 * j
		if a.vol[1][boot] <= 0. or a.vol[0][boot].y > .29 * h:
			continue
		var reach: Vector3 = (a.vol[0][boot] - a.pos) / h
		var offset: float = absf(front.cross(reach).y)
		var overlap := 1. - smoothstep(.124, .387, offset)
		toe = maxf(toe, reach.dot(front) * (.38 + .62 * overlap))
		var shin: Vector3 = (a.vol[0][boot - 2] - a.pos) / h
		knee = maxf(knee, shin.dot(front))
	var width: float = Spec.span[a.kit[1]]
	var body := .595 + .44 * (width - .395)
	var lead := .227 * clampf(knee, .0, .61) + .133 * minf(.71, toe)
	return h * clampf(body + lead, .612, .823)


# A fixed distance between feet cannot account for two overlapping
# shoulder turns. Move the suspended weight when rigid plates meet,
# without dragging the toes. Keep a little compression for the sweep
# to see, and let the existing scoring impulse handle a real blow.
static func press(sim, a, b):
	if a.down > 0. or b.down > 0. or a.air > .04 or b.air > .04:
		return
	var line: Vector3 = b.pos - a.pos
	if line.length_squared() > 4. or a.vol[0][1].distance_squared_to(b.vol[0][1]) > 2.7:
		return
	var depth := .012
	var spring := Vector3.ZERO
	var axis := line.normalized()
	# A chambered thigh can be trapped between the shoulder and
	# the lower body on a deep entry. Include the hip-to-knee link
	# in the load, even if the shin and foot missed overhead.
	var left := loaded_plates(sim, a)
	var right := loaded_plates(sim, b)
	for i in left:
		var radius: float = a.vol[1][i]
		if radius <= 0.:
			continue
		var center: Vector3 = a.vol[0][i]
		for j in right:
			if i in [8, 9, 17, 18] and j in [8, 9, 17, 18]:
				continue
			var other: float = b.vol[1][j]
			var span := other + radius - .012
			if span <= 0. or other <= 0.:
				continue
			var delta: Vector3 = b.vol[0][j] - center
			if delta.length_squared() >= span * span:
				continue
			# One shoulder can be wedged across a second surface.
			# Add only the compression not already supported by the
			# other loaded normals. Bound their combined displacement.
			var overlap := other + radius - delta.length()
			depth = maxf(depth, overlap)
			var normal := delta.normalized()
			var rest := overlap - .009 - spring.dot(normal)
			if rest > 0.:
				normal = (normal + axis * maxf(.18, .41 - normal.dot(axis))).normalized()
				spring += normal * rest
	if depth <= .012:
		return
	var share: float = b.mass / (a.mass + b.mass)
	spring = spring.limit_length(.149)
	yield_center(sim, a, -spring * share)
	yield_center(sim, b, spring * (1. - share))
	# Unload the springs by taking a step apart. Equal and opposite
	# horizontal impulses keep the pair's total momentum unchanged.
	var opening: float = (b.vel - a.vel).dot(axis)
	var release := axis * clampf(depth * 5. - opening, 0., .24)
	a.vel -= release * share
	b.vel += release * (1. - share)


static func yield_center(sim, a, delta: Vector3):
	var p: Dictionary = a.pose
	var shift: Vector3 = Basis(Y, -a.yaw) * delta / a.height
	var origin: Vector3 = p.hip.origin
	var leg: bool = a.state in sim.KICKS or a.state == "Check" or a.blend_kick
	var free := int(a.side > 0) if leg else -1
	if free >= 0 and p[8 * free + 6].y <= .145:
		free = -1
	p.hip.origin += shift
	for k in [0, 1, 2, 8, 9, 10]:
		p[k] += shift
	if free >= 0:
		for k in [4, 5, 6]:
			p[8 * free + k] += shift
	Rig.settle_legs(p, a, free)
	a.body.center.constrain(p.hip.origin)
	a.body.guard[0].constrain(p[2])
	a.body.guard[1].constrain(p[10])
	if a.motor.has("pos"):
		a.motor.pos += p.hip.origin - origin
	a.vol = Rig.shapes(a)


static func pair(sim, a, b):
	if a.down > 0. or a.air > .04:
		return
	var distance: float = a.pos.distance_squared_to(b.pos)
	if distance > 7.84:
		return
	var falling: bool = b.down > 0. or b.air > .04
	if falling and (a.state != "Throw" or !a.connected or b.down_time > .25):
		return
	for side in 2:
		if a.broken[3] != side and (!a.grabbed or sim.grip_time < .185):
			arm(sim, a, b, side)
			if a.held and b.grabbed:
				post(a, b, side)
		if a.broken[5] == side:
			continue
		var kicking: bool = int(a.side > 0) == side and a.state in sim.KICKS
		var released: bool = a.clock > a.stop_time + .345 if a.connected else a.clock > a.entry + a.exit
		if kicking and released and a.clock < Rig.reset_time(a) - .055:
			withdraw(a, b, side)
		elif !kicking or a.clock > Rig.reset_time(a) - .055:
			knee(a, b, side)


# A post can slide around the opposing shoulder as the two bodies
# turn. Solve the outside of all the neighboring plates together.
# The clavicle and helmet are solid even when the forearms are crossed.
static func post(a, b, side: int):
	var hand := 7 + side * 9
	var point: Vector3 = a.vol[0][hand]
	var start := point
	var radius: float = a.vol[1][hand]
	for iteration in 6:
		var depth := .003
		var shift := Vector3.ZERO
		for slot in [0, 1, 2, 3, 4, 5, 6, 7, 12, 13, 14, 15, 16]:
			if b.vol[1][slot] <= 0.:
				continue
			var room := .016 if slot in [5, 6, 7, 14, 15, 16] else .002
			var span: float = radius + b.vol[1][slot] - room
			var diff: Vector3 = point - b.vol[0][slot]
			var distance := diff.length_squared()
			if distance >= (span - depth) * (span - depth):
				continue
			depth = span - sqrt(distance)
			shift = diff.normalized() * depth
		if shift == Vector3.ZERO:
			break
		point += shift
		# A frame across the two collars must still fit outside
		# the defender's own clavicle and visor as the grip turns.
		for slot in 3:
			var diff: Vector3 = point - a.vol[0][slot]
			var room: float = radius + a.vol[1][slot]
			if diff.length_squared() < room * room:
				point = a.vol[0][slot] + diff.normalized() * room
	if start.distance_squared_to(point) > .000009:
		point = start + (point - start).limit_length(.107 * a.height)
		Rig.seat_contact(a, side, Basis(Y, -a.yaw) * (point - a.pos) / a.height)
		a.vol = Rig.shapes(a)


# Three contiguous centers per chain. A new search only runs when a
# correction might have met another plate. Most queries return -1.
static func deepest(points: PackedVector3Array, radii: PackedFloat32Array,
		other: PackedVector3Array, bounds: PackedFloat32Array, start: int, legs: bool, pulling := false) -> int:
	var best := -.036 if legs else .009
	var winner := -1
	for k in range(start, start + 3):
		var radius := radii[k]
		if radius <= 0.:
			continue
		var center := points[k]
		for i in range(2 if legs else 0, 21):
			if legs and ((i > 2 and i < 8) or (i >= 12 and i < 17)):
				continue
			var extent := bounds[i]
			# Share wrist correction through the two arms. The padded
			# knuckles can give, the breastplate can't.
			if pulling and (i >= 5 and i < 8 or i >= 14 and i < 17):
				extent -= .039
			var limit := radius + extent - best
			if extent <= 0. or limit <= 0.:
				continue
			var d2 := center.distance_squared_to(other[i])
			if d2 < limit * limit:
				best = radius + extent - sqrt(d2)
				winner = (k << 5) | i
	return winner


# A high swing can clear a ducking helmet with the entire forearm,
# then trap the helmet between the elbow and shoulder. The upper arm
# is a solid link too. Move the elbow onto the tangent cone from its
# socket, carrying the forearm with it instead of bending the link.
static func upper(a, b, side: int, tip: int) -> bool:
	var socket: Vector3 = a.vol[0][tip - 3]
	if socket.distance_squared_to(b.vol[0][1]) > 1.98:
		return false
	var origin: Vector3 = a.vol[0][tip - 2] - socket
	var reach := origin.length()
	if reach < .001:
		return false
	var link := origin / reach
	var moved := false
	for slot in PLATES:
		var ray: Vector3 = b.vol[0][slot] - socket
		var along := link.dot(ray)
		if along <= 0. or along >= reach or b.vol[1][slot] <= 0.:
			continue
		var radius: float = b.vol[1][slot] + .091 * a.height
		var span := ray.length_squared()
		if span - along * along >= radius * radius:
			continue
		var axis := ray.normalized()
		var tangent := link.slide(axis)
		if tangent.length_squared() < .00001:
			tangent = (a.prev[0][tip - 2] - a.prev[0][tip - 3]).slide(axis)
			if tangent.length_squared() < .00001:
				tangent = axis.cross(Y if absf(axis.y) < .9 else Vector3.RIGHT)
		var sine := minf(1., radius / sqrt(span))
		link = axis * sqrt(1. - sine * sine) + tangent.normalized() * sine
		moved = true
	if !moved:
		return false
	var change := (link * reach - origin).limit_length(.143 * a.height)
	change = (origin + change).normalized() * reach - origin
	change = Basis(Y, -a.yaw) * change / a.height
	var k := 8 * side
	a.pose[k + 1] += change
	a.pose[k + 2] += change
	Rig.brace_arm(a, a.pose, side)
	a.vol = Rig.shapes(a)
	return true


static func arm(sim, a, b, side: int):
	# Both hands are still bearing the load on the release tick. This
	# exact grip also seeds the first unweighted frame of follow-through.
	if a.connected and a.state in sim.GRABS and a.blend_start == a.clock:
		return
	# A scoring arm already has a two-body load solve in separate_links.
	# Let the faster collision solve keep its exact contact point.
	var own: bool = int(a.side > 0) == side and a.state in sim.MOVES and a.state not in sim.KICKS
	if own and a.state not in sim.INSIDE and Rig.loaded_glove(a):
		return
	var tip := 7 + 9 * side
	var shifted := false
	# Don't lever a scoring elbow or shoulder away from a charge.
	# Only the cuff is free to move on those entries.
	if !a.grabbed and !a.held and !(own and a.state in ["Elbow", "Shoulder drive"]):
		shifted = upper(a, b, side, tip)
	var slot := deepest(a.vol[0], a.vol[1], b.vol[0], b.vol[1], tip - 2, false, a.grabbed)
	if slot < 0 and !shifted:
		return
	var k := 8 * side
	var inv := Basis(Y, -a.yaw)
	var length: float = .499 * Spec.arm_scale[a.kit[3]]
	var p: Dictionary = a.pose
	var powered: bool = own and a.motor.has("pos")
	var budget := .173 if a.grabbed or a.held else .149
	var passes := 4
	if !a.grabbed and !a.held:
		# A return can be trapped between a helmet and a pauldron.
		# Recover the attempted motion first. Travel which was already
		# going to be cancelled should not consume the whole allowance.
		var travel := 0.
		for i in range(tip - 2, tip + 1):
			travel = maxf(travel, a.vol[0][i].distance_squared_to(a.prev[0][i]))
		budget += minf(.247, 1.65 * sqrt(travel) / a.height)
		passes = 8
	var trapped := false
	for attempt in passes:
		if slot < 0:
			break
		var index := slot >> 5
		var plate := slot & 31
		var span: float = a.vol[1][index] + b.vol[1][plate]
		var ray: Vector3 = b.vol[0][plate] - a.vol[0][index]
		var axis := ray.normalized()
		if attempt == 0:
			var old: Vector3 = b.prev[0][plate] - a.prev[0][index]
			if old.distance_squared_to(ray) > .0009:
				var when := Rig.sweep(old, ray - old, span)
				if when < 1.:
					axis = old.lerp(ray, when).normalized()
		var depth := minf(budget, (span - axis.dot(ray) - .005) / a.height)
		if a.grabbed and (plate >= 5 and plate < 8 or plate >= 14 and plate < 17):
			depth *= .4
		var normal := inv * axis
		var before: Vector3 = a.vol[0][index]
		# A landing elbow is the striking plate. Rotate the trailing
		# forearm clear without taking that elbow off its target.
		if own and a.state == "Elbow" and a.connected and a.clock == a.stop_time:
			if index == tip - 2:
				break
			Rig.turn_cuff(a, p, side, normal * depth * (1. if index == tip else 1.86))
		else:
			Rig.project_chain(p, k, false, length, tip - index, normal, depth)
			Rig.brace_arm(a, p, side)
		if powered:
			a.motor.velocity -= normal * maxf(0., a.motor.velocity.dot(normal))
		a.vol = Rig.shapes(a)
		# A glove carried around a helmet by the upper arm can
		# still be resting on the breastplate. Discount the travel
		# the two constraints have already cancelled.
		if shifted:
			var moved := before.distance_to(a.vol[0][index]) / float(a.height)
			depth = clampf(moved, depth * .23, depth)
		budget -= depth
		if budget < .004 or attempt == passes - 1:
			trapped = true
			break
		slot = deepest(a.vol[0], a.vol[1], b.vol[0], b.vol[1], tip - 2, false, a.grabbed)
	Rig.accept_bend(a, p, k, side, false)
	a.body.guard[side].constrain(p[k + 2])
	if powered:
		a.motor.pos = p[k + 2]
	if trapped and !a.held and !a.grabbed and b.down <= 0. and b.air <= .04:
		take_pressure(sim, a, b, tip)


# A forearm caught in a charge or on the way home from a miss can
# run out of room to fold.
# Only the pressure left after the links have given way reaches the
# chassis. It can stop the run-in but never scores a second blow.
static func take_pressure(sim, a, b, tip: int):
	var slot := deepest(a.vol[0], a.vol[1], b.vol[0], b.vol[1], tip - 2, false)
	if slot < 0:
		return
	var index := slot >> 5
	var plate := slot & 31
	var line: Vector3 = b.vol[0][plate] - a.vol[0][index]
	var depth: float = a.vol[1][index] + b.vol[1][plate] - line.length() - .014
	if depth <= 0.:
		return
	var axis: Vector3 = (b.pos - a.pos).normalized()
	var before: Vector3 = b.prev[0][plate] - a.prev[0][index]
	var normal := (before + line).normalized()
	# Let a wedged cuff roll sideways while the advancing chassis
	# checks its motion along the line of entry.
	normal = (normal + axis * maxf(.08, .27 - normal.dot(axis))).normalized()
	var share: float = b.mass / (a.mass + b.mass)
	var speed: float = (a.vel - b.vel).dot(axis)
	var brake := axis * minf(.79, maxf(0., speed + depth * 5.) * smoothstep(.0, .057, depth))
	a.vel -= brake * share
	b.vel += brake * (1. - share)
	# Keep the point of a scored hit fixed on its resolving sample.
	if (a.connected and a.clock == a.stop_time) or (b.connected and b.clock == b.stop_time):
		return
	var shift := normal * minf(.077, depth)
	yield_center(sim, a, -shift * share)
	yield_center(sim, b, shift * (1. - share))


# An unloaded kick can meet an advancing knee on the way home after
# missing. Gather from the deflected pose on the following tick. Only
# the strike sweep can score damage, never the return journey.
static func withdraw(a, b, side: int):
	var start := 9 + side * 9
	var k := 4 + side * 8
	var length: float = .595 * Spec.leg_scale[a.kit[5]]
	var room := .118
	for attempt in 3:
		var slot := deepest(a.vol[0], a.vol[1], b.vol[0], b.vol[1], start, false)
		if slot < 0:
			return
		var index := slot >> 5
		var plate := slot & 31
		var axis: Vector3 = b.vol[0][plate] - a.vol[0][index]
		var depth: float = a.vol[1][index] + b.vol[1][plate] - axis.length() - .006
		var local := Basis(Y, -a.yaw) * axis.normalized()
		var shift := minf(room, depth / a.height)
		Rig.project_chain(a.pose, k, true, length, start + 2 - index, local, shift)
		Rig.seat_boot(a.pose, side, a.kit[5])
		Rig.accept_bend(a, a.pose, k, side, true)
		a.vol = Rig.shapes(a)
		room -= shift
		if room < .003:
			return


# Move the knee along the hinge circle around hip-to-ankle. The sole
# stays exactly on the same patch of floor, even under the other leg.
static func knee(a, b, side: int):
	var start := 8 + side * 9
	# A long stance can put the loaded knees together even with
	# the two centers well apart. Cull about the actual hinges.
	var hinge: Vector3 = a.vol[0][start + 1]
	if hinge.distance_squared_to(b.vol[0][9]) > 1.65 and hinge.distance_squared_to(b.vol[0][18]) > 1.65:
		return
	var slot := deepest(a.vol[0], a.vol[1], b.vol[0], b.vol[1], start, true)
	if slot < 0:
		return
	var k := 4 + side * 8
	var p: Dictionary = a.pose
	var chord: Vector3 = (p[k + 2] - p[k]).normalized()
	var center: Vector3 = (p[k] + p[k + 2]) * .5
	var radial: Vector3 = p[k + 1] - center
	var index := slot >> 5
	var plate := slot & 31
	var reach: float = a.vol[1][index] + b.vol[1][plate]
	var separation: float = a.vol[0][index].distance_to(b.vol[0][plate])
	var closing: float = a.prev[0][index].distance_to(b.prev[0][plate]) - separation
	# Anticipate one more tick of closure. Sustained pressure alone
	# should not make a loaded knee turn away before it meets the shin.
	var radius := reach - .006 + clampf(closing, 0., .041)
	if separation >= radius:
		return
	# Intersect the hinge circle with the obstacle sphere. A gradient
	# has no useful direction when two bent knees meet head on.
	var lever := 1. if index == start + 1 else (.53 if index == start else .48)
	var arc: Vector3 = Basis(Y, a.yaw) * radial * a.height * lever
	var perpendicular := (Basis(Y, a.yaw) * chord).cross(arc)
	var offset: Vector3 = b.vol[0][plate] - a.vol[0][index] + arc
	var x := offset.dot(arc)
	var y := offset.dot(perpendicular)
	var denominator := 2. * sqrt(x * x + y * y)
	if denominator < .00001:
		return
	var delta := acos(clampf((offset.length_squared() + arc.length_squared() - radius * radius) / denominator, -1., 1.))
	var angle := atan2(y, x)
	var last: float = a.body.knee_clearance[side]
	var direction := signf(last) if absf(angle) < .095 and absf(last) > .073 else (-1. if angle > 0. else 1.)
	var turn := clampf(angle + direction * delta, -.16, .16)
	a.body.knee_clearance[side] = clampf(last + turn, -.82, .82)
	p[k + 1] = center + radial.rotated(chord, turn)
	Rig.accept_bend(a, p, k, side, true)
	a.vol = Rig.shapes(a)
