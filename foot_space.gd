extends RefCounted
# Reserve space for the actual tread before the suspension commits to
# a step. Only the free foot can yield. A loaded boot never gets dragged
# along the floor to untangle two legs after contact.
const Y = Vector3.UP
# Half width, forward offset and half length of each fitted sole,
# including the metal cap ahead of its toe pivot.
const SOLE = [
	Vector3(.127, .071, .214), Vector3(.102, .065, .213),
	Vector3(.154, .059, .231), Vector3(.121, .076, .224), Vector3.ZERO,
	Vector3(.122, .06, .213), Vector3(.11, .069, .214)
]


static func separate(goal: Vector3, start: Vector3, boot: Basis, size: Vector3,
		outward: Vector3, width: float, other: Vector3, heading: Basis,
		tread: Vector3, occupied: Vector3) -> Vector3:
	# The four edge normals of the two rectangles are the only possible
	# separating axes. Preserve the approach side so the shortest way
	# out of a deep overlap doesn't take the foot through the other boot.
	var end := goal + boot.z * size.y - (other + heading.z * tread.y)
	var begin := start - occupied
	var best := INF
	var slide := Vector3.ZERO
	var enter := 0.
	var leave := 1.
	for axis in [boot.x, boot.z, heading.x, heading.z]:
		var span := absf(axis.dot(boot.x)) * size.x + absf(axis.dot(boot.z)) * size.z
		span += absf(axis.dot(heading.x)) * tread.x + absf(axis.dot(heading.z)) * tread.z
		var initial := begin.dot(axis)
		var final := end.dot(axis)
		# Intersect the time intervals of overlap as well as the end
		# positions. A long step out of a clinch can clear another boot
		# at both ends yet travel directly through it on the way out.
		var travel := final - initial
		if absf(travel) < .0001:
			if absf(initial) > span:
				return goal
		else:
			var middle := -initial / travel
			var extent := (span + .006) / absf(travel)
			enter = maxf(enter, middle - extent)
			leave = minf(leave, middle + extent)
			if enter >= leave or leave < .16:
				return goal
		var direction := signf(final) if absf(initial) < .069 else signf(initial)
		if direction == 0.:
			continue
		var amount := span + .012 - direction * final
		if amount <= 0.:
			continue
		var shift: Vector3 = axis * direction * amount
		var narrow := maxf(0., -shift.dot(outward) - width)
		# Prefer a plane that also separates the starting tread. Two
		# individually legal targets on opposite sides of a boot would
		# steer through its middle when the goal eases between them.
		var cost := amount + 2.4 * narrow + 3.1 * maxf(0., span - absf(initial))
		if cost < best:
			best = cost
			slide = shift
	return goal + slide


static func reserve(a, fighters: Array, goal: Vector3, j: int, yaw: float,
		right: Vector3, minimum: float) -> Vector3:
	var boot := Basis(Y, yaw)
	var size: Vector3 = SOLE[a.kit[5]] * a.height
	var start: Vector3 = a.feet[j] + Basis(Y, a.foot_yaw[j]).z * size.y
	if a.step == j:
		start = a.start_foot + Basis(Y, a.start_yaw).z * size.y
	var out := right * (j * 2 - 1)
	var base: Vector3 = a.feet[1 - j]
	for b in fighters:
		if is_same(a, b) or b.down > 0. or b.air > .08 or b.feet.is_empty():
			continue
		if b.pos.distance_squared_to(goal) > 3.24:
			continue
		var tread: Vector3 = SOLE[b.kit[5]] * b.height
		for k in 2:
			if b.broken[5] == k:
				continue
			var moving: bool = b.step == k
			var other: Vector3 = b.landing if moving else b.feet[k]
			if other.distance_squared_to(goal) > .694:
				continue
			var heading := Basis(Y, b.landing_yaw if moving else b.foot_yaw[k])
			var occupied: Vector3 = b.feet[k] + Basis(Y, b.foot_yaw[k]).z * tread.y
			# Two feet in flight bow out beyond the direct line between
			# anchors. Leave space for that arc before the final plant.
			var room: Vector3 = tread + Vector3(.043, 0., .028) * b.height if moving else tread
			# A boot rolling off its toe during a collar turn can
			# sweep outside its final rectangle while the other
			# fighter plants. Allow for the arc of both toe caps.
			if a.grabbed or a.held or b.grabbed or b.held or a.state in ["Clinch", "Throw"] or b.state in ["Clinch", "Throw"]:
				room += Vector3(.032, 0., .054) * b.height
			var spare := (goal - base).dot(out) - minimum if a.broken[5] < 0 else INF
			goal = separate(goal, start, boot, size, out, spare, other, heading, room, occupied)
	return goal
