extends RefCounted
# Compact convex supports in the same local frames as the visible mounts.
# These are shared by all quality settings. Sample only near the floor.
const CLOUDS = preload("res://floor_contacts.res")
const Y := Vector3.UP
const X := Vector3.RIGHT
const MARGIN := .005
const PELVIS := 0
const CORE := 1
const CHEST := 2
const HEAD := 3
const ARM := 4
const FORE := 5
const GLOVE := 6
const THIGH := 7
const SHIN := 8
const BOOT := 9


static func shape(maker: int, link: int, side := 0) -> PackedVector3Array:
	return CLOUDS.get_meta("m%d_%d" % [maker, link + 6 * side])


static func low(points: PackedVector3Array, basis: Basis) -> Vector3:
	var normal := basis.transposed().y
	var reach := INF
	var hit := Vector3.ZERO
	for point in points:
		var y := normal.dot(point)
		if y < reach:
			reach = y
			hit = point
	return basis * hit


static func deepest(frame: Basis, helmet: Transform3D, back: PackedVector3Array, crown: PackedVector3Array) -> Vector3:
	var pad := low(back, frame)
	var dome := frame * helmet.origin + low(crown, frame * helmet.basis)
	return pad if pad.y <= dome.y else dome


static func shaft(maker: int, link: int, j: int, a: Vector3, b: Vector3, right := X) -> Vector3:
	var y := (a - b).normalized()
	var x := right.slide(y).normalized()
	if x.length_squared() < .2:
		x = Y.slide(y).normalized()
	var basis := Basis(x, a.distance_to(b) * 2. * y, x.cross(y))
	return a + low(shape(maker, link, j), basis)


static func depth(maker: int, link: int, j: int, orient: Vector3) -> float:
	return MARGIN - low(shape(maker, link, j), Basis.from_euler(orient)).y


# Seat the pelvis, then hinge the spine onto its back armor. Iterating
# resolves a change of support, e.g. exhaust to shoulder or fin to helmet.
# The arm and leg chains are solved about the resulting sockets afterwards.
static func settle(kit, hip: Transform3D, chest: Transform3D, head: Transform3D, turn: float) -> Array:
	var rim := low(shape(kit[5], PELVIS), hip.basis).y
	var core := low(shape(kit[2], CORE), hip.basis * Basis(Y, turn * .18)).y
	hip.origin.y = MARGIN - minf(rim, core)
	# The rear thigh bearing sits just outside the belt on these
	# chassis. Its rim can be wider than the pelvis itself.
	if kit[5] in [5, 6]:
		var collar := hip.basis * Vector3(.166, 0., 0.)
		var drum := shaft(kit[5], THIGH, 1, Vector3.ZERO, Vector3(.1, .32, .48))
		hip.origin.y = maxf(hip.origin.y, absf(collar.y) - drum.y + .012)
	var back := shape(kit[1], CHEST)
	var crown := shape(kit[0], HEAD)
	var center := (hip * chest.origin).y
	var base := hip.basis * chest.basis
	var tilt := 0.
	for i in 4:
		var outer := deepest(Basis(X, tilt) * base, head, back, crown)
		var gap := center + outer.y - MARGIN
		if absf(gap) < .001:
			break
		# Clamp travel at the waist bearing. A projecting lower guard
		# may need to lift the pelvis if there is no rotational clearance.
		tilt = clampf(tilt - gap / maxf(.2, -outer.z), -.214, .244)
	var spine := Basis(X, tilt) * base
	var y := deepest(spine, head, back, crown).y
	hip.origin.y += maxf(0., MARGIN - center - y)
	chest.basis = hip.basis.transposed() * spine
	return [hip, chest]
