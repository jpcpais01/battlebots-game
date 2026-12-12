extends Node3D
# Ribbons track the actual end effector and are rebuilt from replay poses too.
const Hall = preload("res://hall.gd")
const Spec = preload("res://spec.gd")
const Y = Vector3.UP
const Z = Vector3.BACK
var beam = ImmediateMesh.new()
var mesh = MeshInstance3D.new()
var halo
var path = []
var kind = -1
var timer = 0.
var ring_at = Vector3.ZERO
var ring_normal = Y
var ring_color
var clock = 0.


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


func shock(pos, dir, color):
	timer = .32
	ring_at = pos
	ring_normal = dir
	ring_color = Color(color)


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


func render(bot, pose, dt):
	clock += dt
	timer = maxf(0, timer - dt)
	halo.visible = false
	beam.clear_surfaces()
	if pose.effect != kind:
		path.clear()
		kind = pose.effect
	if kind < 0 and timer <= 0:
		return
	beam.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	if timer > 0:
		var age = 1. - timer / .32
		circle(ring_at, ring_normal, .09 + .793 * sqrt(age), .03 * (1. - age), Color(ring_color, 1. - age))
	if kind >= 0:
		var power = pose.charge
		var j = 1 if pose.side == 1 else 0
		var bone = bot.limbs[j][2 if kind < 4 else (4 if kind == 4 else 5)]
		var point = bone.global_position
		var aim = bot.global_basis.z.normalized()
		if kind < 4:
			point += bone.global_basis.z * (pose.ram + .095)
		var color = Color(Spec.fx[kind % 4])
		var col = Color(color, power * .85)
		halo.visible = true
		halo.position = point
		halo.modulate = Color(color, power * .63)
		path.push_front(point)
		if path.size() > 7:
			path.pop_back()
		for q in range(1, path.size()):
			var f = 1. - q / 7.
			strip(path[q - 1], path[q], Y * .104 * f, Color(color, f * power * .466))
			strip(path[q - 1], path[q], Y * .016 * f, Color(Color.WHITE, f * power * .92))
		match kind:
			0, 3:
				for side in [-1, 1]:
					circle(point + aim * .084 * side, aim, .172 + .033 * sin(clock * 34 + side), .009, col)
			1:
				for k in 4:
					var v = point
					for q in 7:
						var t = q / 6.
						var angle = clock * 42. + k * 1.57 + t * 4.
						var w = (
							point
							+ (
								Vector3(sin(angle), cos(angle), sin(angle * 3.1))
								* (.135 + .125 * abs(sin(t * 47. + clock * 31.)))
							)
						)
						strip(v, w, Y * .012, col)
						strip(v, w, aim * .005, Color(Color.WHITE, power))
						v = w
			2, 6:
				circle(point, Y, .197, .016, col)
				circle(point + Y * .092, Y, .153, .008, col)
			4, 7:
				var origin = (
					bone.global_transform * Vector3(0, -.262, -.14) if kind == 4 else point - aim * .135
				)
				for k in 8:
					var axis = Vector3(sin(k * 2.4), cos(k * 2.4), 0)
					var v = origin + axis * .054
					var end = (
						v
						- (aim + Y * (.64 if kind == 4 else .18)) * power * (.35 + .221 * sin(clock * 64 + k))
					)
					strip(v, end, axis * .026, col)
					strip(v, v.lerp(end, .53), axis * .014, Color(Color.WHITE, power))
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
