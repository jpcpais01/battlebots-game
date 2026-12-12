extends Node3D
# Ribbons track the actual end effector and are rebuilt from replay poses too.
const Hall = preload("res://hall.gd")
const Workshop = preload("res://workshop.gd")
const Spec = preload("res://spec.gd")
const Y = Vector3.UP
const Z = Vector3.BACK
var beam = ImmediateMesh.new()
var mesh = MeshInstance3D.new()
var halo
# One tenth of a second of fixed-tick sockets, even in a 120 Hz replay.
const TRAIL = 6
const PULSE = .32
var trail := PackedVector3Array()
var source := -1
var pulse
var sample
var following
var blend := 0.


func _init():
	var mat = StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.vertex_color_use_as_albedo = true
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mesh.mesh = beam
	mesh.material_override = mat
	add_child(mesh)
	halo = Hall.mist(self, Vector3.ZERO, "ffffffaa", 1.24, 1.24)
	halo.visible = false


func shock(pos, dir, color, stamp):
	pulse = [stamp, pos, dir, Color(color)]


# The replay buffer needs its own snapshot. Packed arrays are shared by reference.
# No history allocation for the common case of an unpowered exchange.
func record(frame, height: float):
	if pulse and frame[5] - pulse[0] >= PULSE:
		pulse = null
	var pose = frame[2]
	var kind = pose.effect
	var j = 1 if pose.side == 1 else 0
	var broken = frame[4]
	var missing = (broken[3] == j or broken[4] == j) if kind < 4 else broken[5] == j
	if missing:
		kind = -1
	var id = kind * 2 + j if kind >= 0 else -1
	if source != id:
		source = id
		trail = PackedVector3Array()
	if kind < 0 and !pulse:
		return null
	if kind >= 0:
		var k = j * 8
		var point: Vector3
		if kind < 4:
			point = pose[k + 2] + Basis.from_euler(pose[k + 3]).z * (pose.ram + .095)
		else:
			point = pose[k + (5 if kind == 4 else 6)]
		trail.insert(0, frame[0] + Basis(Y, frame[1]) * (point * height))
		if trail.size() > TRAIL + 1:
			trail.resize(TRAIL + 1)
	return [source, trail.duplicate(), pulse]


func seek(a, b, fraction: float):
	sample = a
	following = b if a and b and a[0] == b[0] else a
	blend = fraction


func vertex(point, color):
	beam.surface_set_color(color)
	beam.surface_add_vertex(point)


func strip(a, b, w, col):
	vertex(a - w, col)
	vertex(a + w, col)
	vertex(b + w, col)
	vertex(a - w, col)
	vertex(b + w, col)
	vertex(b - w, col)


func circle(center, axis, r, w, col):
	var right = axis.cross(Y if absf(axis.y) < .82 else Z).normalized()
	var back = axis.cross(right)
	var prev = right
	for i in range(1, 29):
		var angle = TAU * i / 28
		var d = right * cos(angle) + back * sin(angle)
		strip(center + prev * r, center + d * r, (d + prev) * .5 * w, col)
		prev = d


func ribbon(point, color, power, camera):
	var prev = point
	var last_axis := Vector3.ZERO
	for q in range(1, sample[1].size()):
		var p = sample[1][q].lerp(following[1][q], blend)
		var delta = prev - p
		var axis = delta.cross(camera - prev).normalized()
		if axis.dot(last_axis) < 0.:
			axis = -axis
		var f = 1. - q / float(TRAIL + 1)
		var strength = f * power * smoothstep(.003, .064, delta.length())
		if strength > .005:
			strip(prev, p, axis * .092 * f, Color(color, strength * .44))
			strip(prev, p, axis * .012 * f, Color(Color.WHITE, strength * .84))
			last_axis = axis
		prev = p


func exhaust(bone, knee: bool, power: float, clock: float, color: Color):
	# A rotating, tapered plume seated on the actual outlet. The shin is
	# scaled along its length, so transform both ends of the port.
	var port = Workshop.KNEE_PORT if knee else Workshop.HEEL_PORT
	var origin = bone.to_global(port)
	var axis = origin - bone.to_global(Workshop.KNEE_INLET) if knee else -bone.global_basis.z
	axis = axis.normalized()
	var right = bone.global_basis.x.normalized()
	var up = right.cross(axis)
	var reach = power * (.47 + .09 * sin(clock * 41.))
	if axis.y < -.01:
		reach = minf(reach, maxf(0., origin.y - .012) / -axis.y)
	for k in 8:
		var theta = TAU * k / 8. + clock * 5.
		var radial = right * cos(theta) + up * sin(theta)
		var edge = origin + radial * (.052 if knee else .037)
		var wing = radial.cross(axis) * .029
		var tip = origin + axis * reach * (.91 + .21 * sin(clock * 54. + k * 2.4))
		tip.y = maxf(.009, tip.y)
		vertex(edge - wing, Color(color, power * .66))
		vertex(edge + wing, Color(color, power * .66))
		vertex(tip + radial * .014, Color(color, 0.))
		vertex(edge - wing * .61, Color(Color.WHITE, power * .78))
		vertex(edge + wing * .61, Color(Color.WHITE, power * .78))
		vertex(edge.lerp(tip, .54), Color(color, 0.))


func render(bot, pose, clock: float, camera: Vector3):
	halo.visible = false
	beam.clear_surfaces()
	if !sample:
		return
	var kind = pose.effect if sample[0] >= 0 else -1
	var wave = sample[2]
	var age = (clock - wave[0]) / PULSE if wave else 1.
	if kind < 0 and age >= 1.:
		return
	beam.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	if age < 1.:
		var radius = .09 + .793 * sqrt(maxf(0., age))
		var fade = 1. - age
		var tint = wave[3]
		# A broad falloff and a thin hot edge share one additive batch.
		circle(wave[1], wave[2], radius, .052 * fade, Color(tint, .26 * fade))
		circle(wave[1], wave[2], radius + .014 * fade, .012 * fade,
				Color(tint.lerp(Color.WHITE, fade * .48), .91 * fade))
	if kind >= 0:
		var power = pose.charge
		var j = 1 if pose.side == 1 else 0
		var bone = bot.limbs[j][2 if kind < 4 else (4 if kind == 4 else 5)]
		var point = bone.global_position
		var aim = bot.global_basis.z.normalized()
		if kind < 4:
			aim = bone.global_basis.z.normalized()
			point += bone.global_basis.z * (pose.ram + .095)
		var color = Color(Spec.fx[kind % 4])
		var col = Color(color, power * .85)
		halo.visible = true
		halo.position = point
		halo.modulate = Color(color, power * .63)
		ribbon(point, color, power, camera)
		match kind:
			0, 3:
				for side in [-1, 1]:
					circle(point + aim * .084 * side, aim, .172 + .033 * sin(clock * 34 + side), .009, col)
			1:
				# Discharge from the four sides of the coil to its central lens.
				var basis = bone.global_basis.orthonormalized()
				for k in 4:
					var v = point + aim * .1
					for q in range(1, 8):
						var t = q / 7.
						var angle = clock * 8. + k * PI * .5 + sin(clock * 32. + q * 2.4) * .39
						var radial = basis.x * sin(angle) + basis.y * cos(angle)
						var arc = sin(PI * t)
						var spike = arc * (.133 + .063 * sin(t * 43. + clock * 31. + k))
						var w = point + radial * (.113 * t + spike) + aim * (.1 - .12 * t + spike)
						var width = (w - v).cross(camera - v).normalized()
						strip(v, w, width * .014, col)
						strip(v, w, width * .004, Color(Color.WHITE, power))
						v = w
			2:
				circle(point, aim, .216, .016, col)
				circle(point + aim * .092, aim, .199, .008, col)
			6:
				circle(point, Y, .197, .016, col)
				circle(point + Y * .092, Y, .153, .008, col)
			4, 7:
				exhaust(bone, kind == 4, power, clock, color)
			5:
				for q in 3:
					circle(
						point + Y * .07 * (q - 1),
						Vector3(.32, 1, .05).normalized(),
						.231 + .038 * q,
						.009,
						col
					)
	beam.surface_end()
