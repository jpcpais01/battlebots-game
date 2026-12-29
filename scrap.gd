extends MultiMeshInstance3D
# A single opaque batch of folded, sheared plating. Every fragment has a
# real thickness, a painted face, exposed edges and a bare metal backing.
const Y := Vector3.UP
const RIM := [
	Vector3(-.57, .05, -.17), Vector3(-.25, .0, -.49), Vector3(.21, .018, -.38),
	Vector3(.54, .23, -.45), Vector3(.44, .014, .21), Vector3(-.12, .02, .51),
	Vector3(-.21, .046, .34), Vector3(-.46, .093, .39)
]
const DROP := Vector3.DOWN * .093
const CAP := 52
var count := 0
var budget := CAP


func _init():
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	custom_aabb = AABB(Vector3(-12, -1, -12), Vector3(24, 15, 24))
	material_override = ShaderMaterial.new()
	material_override.shader = preload("res://scrap.gdshader")
	material_override.set_shader_parameter("studio", preload("res://studio.png"))
	var f = preload("res://forge.gd").new()
	for i in RIM.size():
		var a: Vector3 = RIM[i]
		var b: Vector3 = RIM[(i + 1) % RIM.size()]
		# Distinct bent planes catch the studio at different times in a tumble.
		f.st.set_uv(Vector2.ZERO)
		f.tri(Vector3.ZERO, b * .91, a * .91)
		f.st.set_uv(Vector2.RIGHT)
		f.quad(a * .91, b * .91, b - Y * .024, a - Y * .024)
		f.quad(a - Y * .024, b - Y * .024, b + DROP, a + DROP)
		f.st.set_uv(Vector2(2., 0.))
		f.tri(DROP, a + DROP, b + DROP)
	var batch := MultiMesh.new()
	batch.transform_format = MultiMesh.TRANSFORM_3D
	batch.use_colors = true
	batch.use_custom_data = true
	batch.mesh = f.st.commit()
	batch.instance_count = CAP
	batch.visible_instance_count = 0
	multimesh = batch


# Closed forms for free flight, a losing rebound and friction against
# the deck. Work out the final broad face once and cache the resting pose.
class Flake extends RefCounted:
	var launch: Vector3
	var initial: Basis
	var pivot: Vector3
	var motion: Vector3
	var scale: Vector3
	var rate: float
	var flight: float
	var kick: float
	var skid: float
	var delay: float
	var landing: Basis
	var settle: float
	var stopped: Transform3D
	var rail: float
	var size: float


	func _init(particle: Array, seed_value: float, size_factor: float, limit: float):
		motion = particle[0]
		size = particle[2] * size_factor
		flight = particle[4]
		launch = particle[5]
		delay = particle[6]
		rail = limit - size * .72
		var seed1 := seed_value * 1.779
		var r := .5 + .5 * sin(seed1 * 7.36)
		scale = Vector3(size * (1.14 + .53 * r), size, size * (.56 + .5 * cos(seed1) * cos(seed1)))
		pivot = Vector3(cos(seed1), .63 * sin(seed1 * .93), sin(seed1)).normalized()
		initial = Basis.from_euler(Vector3(seed1, seed1 * .61, seed1 * 2.71))
		rate = (21. + 14. * r + motion.length() * 3.) * signf(cos(seed1 * .37))
		kick = clampf((9.81 * flight - motion.y) * (.041 + .037 * r), .048, .43)
		skid = kick + .106 + .066 * motion.length()
		var end := Basis(pivot, rate * (flight + .24 * kick)) * initial
		var up := Y if end.y.y >= 0. else -Y
		landing = Basis(Quaternion(end.y, up)) * end
		settle = flight + skid
		stopped = tumble(settle)


	func clearance(basis: Basis) -> float:
		var low := 0.
		var v := Vector3(basis.x.y, basis.y.y, basis.z.y)
		for p: Vector3 in RIM:
			low = minf(low, p.dot(v))
		low += minf(0., DROP.dot(v))
		return .002 - low


	func tumble(age: float) -> Transform3D:
		var t := minf(flight, age)
		var d := clampf(age - flight, 0., skid)
		var hop := minf(d, kick)
		var slip := d * (1. - .5 * d / skid)
		var pivot_time := t + .48 * hop * (1. - .5 * hop / kick)
		var frame := Basis(pivot, rate * pivot_time) * initial
		if d > .24 * kick:
			frame = frame.slerp(landing, smoothstep(.24 * kick, kick + .08, d))
		frame = frame.scaled_local(scale)
		var center := launch + motion * t - Y * (4.905 * t * t)
		if d > 0.:
			center += motion.slide(Y) * (.53 * slip)
			center.y = .018 * (1. - smoothstep(0., kick, d)) + 4.905 * hop * (kick - hop)
		if center.y < size * 1.4:
			center.y = maxf(center.y, clearance(frame))
		# For fragments leaving the ring, reflect the part of the travel
		# beyond the actual octagonal barrier at low restitution.
		if center.x * center.x + center.z * center.z > rail * rail:
			for i in 8:
				var n := Vector3.BACK.rotated(Y, i * PI * .25)
				var over := center.dot(n) - rail
				if over > 0.:
					center -= n * (over * 1.24)
		return Transform3D(frame, center)


	func at(t: float) -> Transform3D:
		return stopped if t >= settle else tumble(t)


func draw(flake: Flake, t: float, enamel: Color, strength: float, arc: bool) -> Transform3D:
	var frame := flake.at(t)
	if strength < 1.:
		frame.basis = frame.basis.scaled_local(Vector3.ONE * strength)
		frame.origin.y = (.002 + (frame.origin.y - .002) * strength)
	var glow := maxf(0., 1. - t * 2.36)
	multimesh.set_instance_transform(count, frame)
	multimesh.set_instance_color(count, enamel)
	multimesh.set_instance_custom_data(count, Color(glow * glow, float(arc), 0.))
	count += 1
	return frame
