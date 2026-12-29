extends RefCounted
# Initial rigid motion of a detached assembly. Clamp/replay samples on the
# same clock as the exchange, independent of the spectator's render rate.
const HULLS = preload("res://supports.res")
const Y := Vector3.UP
const STEP := 1. / 120.
const PAD := .005
const GRAVITY := 9.81
const GRIP := .45

var mass: float
var basis: Basis
var pos: Vector3
var speed: Vector3
var angular: Vector3
var inverse: Vector3
var center := Vector3.ZERO
var reach := 0.
var cloud := PackedVector3Array()
var shells := []
var link: Vector3
var tape: Array[Transform3D] = []
var points := []
var first := INF
var last_impulse := -1.
var last_floor := -1.
var ready := false
var tops := PackedFloat32Array()


func _init(bounds: Array, meshes: Array, start: Transform3D, kg: float,
		along: Vector3, contact: Vector3, carried: Vector3, push: Vector3):
	mass = kg
	basis = start.basis
	tape.append(start)
	link = along
	var extent: AABB
	var total := 0.
	for i in bounds.size():
		var x: Transform3D = bounds[i][0]
		var shell: AABB = bounds[i][1]
		var box := x * shell
		var share := maxf(.0001, shell.get_volume() * absf(x.basis.determinant()))
		center += box.get_center() * share
		total += share
		extent = box if i == 0 else extent.merge(box)
		var pts := x * support(meshes[i])
		shells.append(pts)
		cloud.append_array(pts)
	center /= maxf(.0001, total)
	pos = start * center
	var square := extent.size * extent.size
	var moment := (Vector3.ONE * (square.x + square.y + square.z) - square) / 12.
	inverse = moment.max(Vector3.ONE * .018).inverse()
	for i in cloud.size():
		cloud[i] -= center
		reach = maxf(reach, cloud[i].length())
	speed = carried.limit_length(5.2) * .81 + push
	angular = rotate_impulse((contact - pos).cross(push)).limit_length(15.6)


static func support(mesh: Mesh) -> PackedVector3Array:
	if !(mesh is ArrayMesh):
		return mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	if mesh.has_meta(&"hull_id"):
		var key := "hull_%d" % mesh.get_meta(&"hull_id")
		if HULLS.has_meta(key):
			var cached = HULLS.get_meta(key)
			if cached[0] == mesh.surface_get_array_len(0) and cached[1].is_equal_approx(mesh.get_aabb()):
				return cached[2]
	# Small uncatalogued pieces, cosmetic crests and changed workshop
	# meshes can still collide before the next offline bake.
	if mesh.surface_get_array_len(0) > 400:
		var hull := mesh.create_convex_shape(true, false)
		if hull:
			return hull.points
	return mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]


func rotate_impulse(moment: Vector3) -> Vector3:
	# Principal inertias are per unit mass in the part's local axes.
	return basis * ((moment * basis) * inverse)


func edge(frame: Basis, n: Vector3) -> Vector3:
	var d := n * frame
	var best := INF
	var at := Vector3.ZERO
	for p in cloud:
		var depth := p.dot(d)
		if depth < best:
			best = depth
			at = p
	return frame * at


func strike(t: float, n: Vector3, boundary: float):
	var arm := edge(basis, n)
	var inside := boundary - (pos + arm).dot(n)
	if inside < 0.:
		return
	pos += n * inside
	var before := speed + angular.cross(arm)
	var closing := -before.dot(n)
	if closing < 0.:
		return
	var torque := arm.cross(n)
	var unit := rotate_impulse(torque)
	var spring := clampf(.44 - mass * .012, .12, .39) * smoothstep(.73, 2.8, closing)
	var impulse := (1. + spring) * closing / (1. + unit.dot(torque))
	speed += n * impulse
	angular += unit * impulse
	# Solve friction on the changed contact velocity. A boot or elbow
	# catching first converts forward travel into an end-over-end tumble.
	var slip := (speed + angular.cross(arm)).slide(n)
	if slip.length_squared() > .0001:
		var tangent := slip.normalized()
		var lever := arm.cross(tangent)
		var friction := rotate_impulse(lever)
		var grip := minf(impulse * GRIP, slip.length() / (1. + friction.dot(lever)))
		speed -= tangent * grip
		angular -= friction * grip
	if n == Y:
		first = minf(first, t)
		last_floor = t
		angular *= exp(-STEP * 3.21)
	if closing > 1.14 and t - last_impulse > .078:
		points.append([t, pos + arm, n, closing, before.slide(n)])
		last_impulse = t


func settle():
	# Roll the last few degrees onto the nearest broad face, keeping a
	# long assembly supported at both ends before handing it to the boots.
	var target := basis
	if link.length_squared() > .001:
		var axis := (basis * link).normalized()
		var flat := axis.slide(Y).normalized()
		if flat.length_squared() < .5:
			flat = Vector3.RIGHT
		target = Basis(Quaternion(axis, flat)) * basis
		var best := -edge(target, Y).y
		var anchor := target
		for i in [-1, 1, -2, 2]:
			var option := Basis(flat, i * .155) * anchor
			var height := -edge(option, Y).y
			if height < best - .006:
				target = option
				best = height
	var low := INF
	for shell: PackedVector3Array in shells:
		var pts: PackedVector3Array = Transform3D(target, Vector3.ZERO) * shell
		var high := -INF
		for p in pts:
			low = minf(low, p.y)
			high = maxf(high, p.y)
		tops.append(high)
	shells.clear()
	var last := pos + speed.slide(Y).limit_length(.88) * .077
	var delta := edge(target, Y).y + (target * center).y - low
	var ticks := maxi(17, ceili(basis.get_rotation_quaternion().angle_to(target.get_rotation_quaternion()) * 34.))
	for i in range(1, ticks + 1):
		var u := float(i) / ticks
		var f := u * u * (3. - 2. * u)
		var r := basis.slerp(target, f)
		var base := pos.lerp(last, u * (2. - u))
		base.y = PAD - edge(r, Y).y + delta * f
		tape.append(Transform3D(r, base - r * center))
	ready = true


func advance(age: float, rail: float):
	# Amortize integration between combat ticks. A direct seek just fills
	# any missing samples once. The tape becomes immutable on landing.
	while !ready and (tape.size() - 1) * STEP < age:
		var t := tape.size() * STEP
		pos += (speed - Y * (.5 * GRAVITY * STEP)) * STEP
		speed.y -= GRAVITY * STEP
		var spin := angular.length()
		if spin > .00001:
			basis = (Basis(angular / spin, spin * STEP) * basis).orthonormalized()
		if pos.length_squared() - pos.y * pos.y > (rail - reach) * (rail - reach):
			for i in 8:
				var inward := Vector3.BACK.rotated(Y, i * PI * .25)
				if pos.dot(inward) - reach < -rail:
					strike(t, inward, -rail)
		if pos.y <= reach + PAD:
			strike(t, Y, PAD)
		tape.append(Transform3D(basis, pos - basis * center))
		if t - first > .18 and t - last_floor < .018 and (t - first > 1.19 or
				(speed.length_squared() < .34 and angular.length_squared() < 3.)):
			settle()
		elif t > 4.:
			settle()


func at(age: float) -> Transform3D:
	var i := clampf(age / STEP, 0., tape.size() - 1)
	var j := floori(i)
	if j + 1 >= tape.size():
		return tape[j]
	return tape[j].interpolate_with(tape[j + 1], i - j)
