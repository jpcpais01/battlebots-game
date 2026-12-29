extends RefCounted

# A grazing edge can knock a loose cuff off line without arresting
# the whole swing. Resolve only on the chosen pair, after all strike
# sweeps (a team fight may have several possible receivers).
const Rig = preload("res://rig.gd")
const Spec = preload("res://spec.gd")
const Y = Vector3.UP
# Surface shear of each drive in effect order. The high-traction ridge
# on Crosscut, for example, tends to pull the hand along with it.
const DRAG = [.12, .39, .51, .08, .42, .53, .59, .25, 0., .58, .31, .69, .43]


static func glance(sim, a, b, hit, travel: Vector3, dt: float) -> bool:
	var j: int = hit[4]
	var k: int = hit[5]
	var side: int = b.vol[3][j]
	var cuff := 7 + 9 * side
	if j < cuff - 1 or a.motor.has("glance") or !a.motor.has("velocity"):
		return false
	if a.clock > a.entry + .83 * a.exit or b.down > 0. or b.held or b.state in sim.GRABS:
		return false
	var normal: Vector3 = hit[2]
	var speed := travel.length()
	var approach := normal.dot(travel)
	# Square contacts, a turn onto the end of a punch, and a rigid
	# frame do not roll off. Only the normal component exchanges speed.
	var friction: float = DRAG[a.effect] if a.effect >= 0 else .16
	var angle := lerpf(.74, .11, smoothstep(.16, .6, friction))
	if speed < 4. or approach < .5 or approach > speed * angle:
		return false
	var drive: float = sim.strike_mass(a, k)
	var shield: float = b.mass * (.054 if j == cuff else .085)
	var impulse := 1.12 * approach / (1. / drive + 1. / shield)
	var travel_left: float = dt * (1. - hit[6])
	var yield_distance := minf(.106, impulse / shield * (travel_left + .003))
	var delta: Vector3 = b.vol[0][j] - a.vol[0][k]
	var radius: float = a.vol[1][k] + b.vol[1][j]
	var depth := maxf(.0, radius - delta.dot(normal))
	if depth > yield_distance + .034:
		return false
	# The cuff must have somewhere to go. Test the actual hinge, not
	# simply the distance from the center of the fighter. If there is a
	# second obstruction in the same step, the first is a firm contact.
	var link := 8 * side
	var old: Dictionary = b.pose
	var previous: Array = b.vol
	var move := minf(.124, maxf(.009, maxf(depth + .009, yield_distance)))
	b.pose = old.duplicate()
	Rig.project_chain(b.pose, link, false, .499 * Spec.arm_scale[b.kit[3]],
		cuff - j, Basis(Y, -b.yaw) * -normal, move / b.height)
	Rig.brace_arm(b, b.pose, side)
	b.vol = Rig.shapes(b)
	var shift: Vector3 = b.vol[0][cuff] - previous[0][cuff]
	if shift.length_squared() > .0196 or !clear(a, b, k, j, cuff, normal):
		b.pose = old
		b.vol = previous
		return false
	Rig.accept_bend(b, b.pose, link, side, false)
	b.body.guard[side].constrain(b.pose[link + 2])
	var contact := (normal + travel.slide(normal).normalized() * friction) * impulse
	a.motor.glance = true
	a.motor.velocity -= Basis(Y, -a.yaw) * contact / (drive * a.height)
	if a.state not in sim.KICKS:
		a.body.guard[int(a.side > 0)].velocity = a.motor.velocity
	a.vel -= contact.slide(Y) / a.mass
	b.vel += contact.slide(Y) / b.mass
	b.body.absorb(b, j, hit[1], contact, 0., false, false)
	b.body.guard[side].velocity += Basis(Y, -b.yaw) * (contact / (shield * b.height)).limit_length(5.4)
	sim.events.append(["glance", hit[1], impulse, b.kit[previous[2][j]], j, k])
	return true


static func clear(a, b, k: int, j: int, cuff: int, normal: Vector3) -> bool:
	for bone in 3:
		var r: float = b.vol[1][cuff] + b.vol[1][bone] + .006
		if b.vol[0][cuff].distance_squared_to(b.vol[0][bone]) < r * r:
			return false
	var front: Vector3 = a.vol[0][k]
	if normal.dot(b.vol[0][j] - front) < a.vol[1][k] + b.vol[1][j] - .005:
		return false
	# If the shin hit first the toe still has to be in the clear.
	var first := k
	var last := k
	if k in [10, 11, 19, 20]:
		first = 10 if k <= 11 else 19
		last = first + 1
	for tip in range(first, last + 1):
		for slot in b.vol[0].size():
			if (slot == j and tip == k) or b.vol[1][slot] == 0.:
				continue
			var radius: float = a.vol[1][tip] + b.vol[1][slot]
			var from: Vector3 = b.prev[0][slot] - a.prev[0][tip]
			var to: Vector3 = b.vol[0][slot] - a.vol[0][tip]
			if Rig.sweep(from, to - from, radius) <= 1.:
				return false
	return true


# If the fist is backed by armor, part of the same load passes to that
# plate. Only the local articulation changes. No second hit, HP debit,
# knockdown draw or momentum is awarded to either fighter.
static func backing(b, slot: int, line: Vector3) -> int:
	if slot not in [6, 7, 15, 16]:
		return -1
	var best := .174
	var bone := -1
	for index in 3:
		var gap: Vector3 = b.vol[0][index] - b.vol[0][slot]
		var span: float = b.vol[1][index] + b.vol[1][slot] + .012
		if gap.length_squared() > span * span:
			continue
		var incidence := line.dot(gap.normalized())
		if incidence > best:
			best = incidence
			bone = index
	return bone


static func transmit(b, slot: int, bone: int, exchange: Vector3, support: float, block: bool) -> Vector3:
	var normal: Vector3 = (b.vol[0][bone] - b.vol[0][slot]).normalized()
	var pass_on := normal * maxf(0., exchange.dot(normal)) * (.49 if block else .78)
	var center: Vector3 = b.vol[0][bone]
	var point: Vector3 = center - normal * b.vol[1][bone]
	b.body.absorb(b, bone, point, pass_on, support, false, false)
	if bone == 0:
		# The compressed glove snaps the chin along the contact normal.
		# Normal torque dominates here. The wrist absorbs most of the shear.
		var impulse: Vector3 = Basis(Y, -b.yaw) * pass_on / (b.mass * b.height)
		var neck := Vector3(impulse.z - .48 * impulse.y, 0., -impulse.x)
		b.body.angular += (neck * 8.63).limit_length(10.3)
	return exchange - pass_on


# The heel of a glove can arrive at the face a few steps *after* the
# punch. Resolve this internal collision once, with equal opposing loads.
# If either surface moves away there is no secondary recoil.
static func settle(sim, b, dt: float):
	var pending: Dictionary = b.body.compression
	var slot: int = pending.slot
	var side: int = b.vol[3][slot]
	pending.time -= dt
	if pending.time < 0. or b.down > 0. or b.vol[2][slot] != pending.zone or b.vol[1][slot] <= 0.:
		pending.clear()
		return
	if b.state in sim.MOVES and b.state not in sim.KICKS and int(b.side > 0) == side:
		pending.clear()
		return
	var bone := backing(b, slot, pending.line)
	if bone < 0:
		return
	var offset: Vector3 = b.vol[0][bone] - b.vol[0][slot]
	var old: Vector3 = b.prev[0][bone] - b.prev[0][slot]
	var closing := (old - offset).dot(offset.normalized()) / dt
	if closing > .17:
		var impulse: float = minf(pending.load, b.mass * .107 * closing)
		var load := offset.normalized() * impulse
		var residual := transmit(b, slot, bone, load, pending.support, pending.guarded)
		b.body.absorb(b, slot, b.vol[0][slot], residual - load, pending.support, pending.guarded, false)
		if b.guard_side == side:
			b.guard_vel -= offset.normalized() * maxf(0., b.guard_vel.dot(offset.normalized()))
	pending.clear()
