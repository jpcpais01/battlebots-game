extends RefCounted
# Planar rigid body after the initial tumble. Boots are kinematic so nudging
# a loose shell cannot change the fight, AI decisions or combat hit volumes.
const Rig = preload("res://rig.gd")
const Y = Vector3.UP
const DT = 1. / 60.
const HISTORY = 1200 # Can rewind a delayed count or a full finisher.
var disks := PackedVector4Array()
var patches := []
var center := Vector3.ZERO
var fence_radius: float
var reach := 0.
var mass: float
var inertia: float
var offset := Vector3.ZERO
var velocity := Vector3.ZERO
var angle := 0.
var spin := 0.
var next_clink := 0.
var samples := PackedVector4Array()


func _init(bounds, rest: Transform3D, kg: float, tops := PackedFloat32Array(), boundary := preload("res://spec.gd").FENCE):
	fence_radius = boundary
	mass = kg
	# Fit overlapping disks along each link's longest projected mesh axis.
	# This preserves the bend in an arm instead of filling the space between
	# the shoulder and fist. Cache each link's top for stepping over it.
	var local := rest.affine_inverse()
	var weight := 0.
	for index in bounds.size():
		var bound = bounds[index]
		var frame: Transform3D = rest * bound[0]
		var box: AABB = bound[1]
		var axis := Vector3.ZERO
		for i in 3:
			var edge := frame.basis[i].slide(Y) * box.size[i]
			if edge.length_squared() > axis.length_squared():
				axis = edge
		var along := axis.normalized()
		var across := Y.cross(along)
		var width := 0.
		var length := 0.
		for i in 3:
			width += absf(across.dot(frame.basis[i])) * box.size[i]
			length += absf(along.dot(frame.basis[i])) * box.size[i]
		var radius := clampf(width * .43, .04, .30)
		var half := maxf(0., length * .47 - radius)
		var count := clampi(1 + ceili(half / (.78 * radius)), 1, 5)
		var at := frame * box.get_center()
		patches.append([local * (at - along * half), local * (at + along * half), radius])
		var mid := at.slide(Y)
		var top: float = (frame * box).end.y if tops.is_empty() else tops[index] + rest.origin.y
		var area := radius * (half + radius)
		center += mid * area
		weight += area
		for j in count:
			var pos := mid + along * lerpf(-half, half, float(j) / maxi(1, count - 1))
			disks.append(Vector4(pos.x, top, pos.z, radius))
	center /= maxf(.0001, weight)
	for disk in disks:
		reach = maxf(reach, center.distance_to(Vector3(disk.x, 0, disk.z)) + disk.w)
	inertia = mass * maxf(.012, .36 * reach * reach)


func touch(start: Vector3, end: Vector3, radius: float):
	var pivot := center + offset
	var delta := end - start
	var extent := reach + radius + delta.length()
	if end.slide(Y).distance_squared_to(pivot) > extent * extent:
		return
	var turn := Basis(Y, angle)
	var best := 0.
	var impulse := Vector3.ZERO
	var torque := 0.
	for disk in disks:
		if minf(start.y, end.y) > disk.y + radius:
			continue
		var arm := turn * (Vector3(disk.x, 0., disk.z) - center)
		var gap := (pivot - start).slide(Y) + arm
		var limit := radius + disk.w
		var travel := delta.slide(Y)
		# Clip the sweep to the interval in which the boot is low enough.
		var entry := 0.
		if start.y > disk.y + radius:
			entry = (start.y - disk.y - radius) / -delta.y
		gap -= travel * entry
		var u := 0. if gap.length_squared() < limit * limit else Rig.sweep(
			gap, -travel * (1. - entry), limit
		)
		if u == INF:
			continue
		var at := lerpf(entry, 1., u)
		if start.y + delta.y * at > disk.y + radius + .0001:
			continue
		var normal := (gap - travel * (at - entry)).normalized()
		if normal.is_zero_approx():
			normal = travel.normalized() if !travel.is_zero_approx() else Vector3.RIGHT
		var lever := arm - normal * disk.w
		var relative := travel / DT - velocity - Y.cross(lever) * spin
		var penetration := maxf(0., limit - gap.length() - .003)
		var closing := relative.dot(normal) + maxf(0., -delta.y / DT) * .28
		var drive := maxf(1.13 * closing, minf(1.45, penetration * 14.))
		if drive < .025:
			continue
		var tangent := Y.cross(normal)
		var grip := clampf(relative.dot(tangent) * .24, -.35 * drive, .35 * drive)
		var response := normal + tangent * (grip / drive)
		var moment := lever.cross(response).y
		var strength := drive / (1. / mass + 1. / 26. + moment * moment / inertia)
		# One impulse per sweep, even across overlapping proxy disks.
		if strength > best:
			best = strength
			impulse = strength * response
			torque = strength * moment
	velocity = (velocity + impulse / mass).limit_length(4.25 - .068 * mass)
	spin = clampf(spin + torque / inertia, -11., 11.)


func advance(t: float, previous: PackedVector4Array, boots: PackedVector4Array) -> float:
	var incoming := velocity
	for i in boots.size():
		var now := boots[i]
		if now.w > 0. and previous[i].w > 0.:
			var last := previous[i]
			touch(Vector3(last.x, last.y, last.z), Vector3(now.x, now.y, now.z), now.w)
	if velocity == Vector3.ZERO and spin == 0.:
		return 0.
	if samples.is_empty() or t - samples[-1].w > DT * 1.5:
		samples.append(Vector4(offset.x, offset.z, angle, t - DT))
	offset += velocity * DT
	angle += spin * DT
	var impact := incoming.distance_to(velocity)
	if (center + offset).length() + reach > fence_radius:
		var turn := Basis(Y, angle)
		for i in 8:
			var normal := Vector3.BACK.rotated(Y, i * PI / 4.)
			var gap := fence_radius - (center + offset).dot(normal)
			if gap > reach:
				continue
			var depth := 0.
			for disk in disks:
				var arm := turn * (Vector3(disk.x, 0., disk.z) - center)
				depth = maxf(depth, arm.dot(normal) + disk.w - gap)
			if depth > 0.:
				offset -= normal * minf(depth, .08)
				velocity -= normal * 1.26 * maxf(0., velocity.dot(normal))
				spin *= .65
	velocity = velocity.move_toward(Vector3.ZERO, 5.2 * DT)
	spin = move_toward(spin, 0., 15. * DT)
	samples.append(Vector4(offset.x, offset.z, angle, t))
	while samples.size() > HISTORY:
		samples.remove_at(0)
	if impact > .75 and t >= next_clink:
		next_clink = t + .24
		return impact
	return 0.


func pose(rest: Transform3D, t: float) -> Transform3D:
	if samples.is_empty() or t < samples[0].w:
		return rest
	var i := samples.size() - 1
	while i > 0 and samples[i].w > t:
		i -= 1
	var state := samples[i]
	if i + 1 < samples.size():
		var next := samples[i + 1]
		state = state.lerp(next, (t - state.w) / (next.w - state.w))
	var turn := Basis(Y, state.z)
	var origin := center + Vector3(state.x, 0., state.y) + turn * (rest.origin - center)
	return Transform3D(turn * rest.basis, origin)
