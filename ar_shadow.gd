extends MeshInstance3D
# A soft projection of the displayed rig, including replay, onto the
# horizontal AR surface. No second camera, shadow map or screen copy.
const UP = Vector3.UP
var links = PackedVector4Array()
var used = 0
var bounds: Rect2
var slope: Vector3
var spread: float
var basis_2d: Basis


func _init():
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mesh = QuadMesh.new()
	material_override = ShaderMaterial.new()
	material_override.shader = preload("res://ar_shadow.gdshader")
	material_override.render_priority = -9
	links.resize(32)


func link(a: Vector3, b: Vector3, radius: float):
	var start = a + slope * maxf(0., a.y)
	var end = b + slope * maxf(0., b.y)
	var delta = end - start
	var h = maxf(0., (a.y + b.y) * .5 - radius)
	# A broad source loses both edge definition and peak occlusion
	# as the plate rises. Keep boots sharp at the plane of contact.
	var blur = .019 + spread * h
	var outer = radius + blur
	var inner = maxf(0., radius - blur)
	var gain = 1. / (outer * outer - inner * inner)
	var opacity = minf(1., radius * 1.25 / outer)
	links[used*2] = Vector4(start.x, start.z, delta.x, delta.z)
	links[used*2+1] = Vector4(1. / maxf(.00001, delta.x*delta.x + delta.z*delta.z),
		outer * outer * gain, gain, opacity)
	var p = Vector2(start.dot(basis_2d.x), start.dot(basis_2d.y))
	var q = Vector2(end.dot(basis_2d.x), end.dot(basis_2d.y))
	var patch = Rect2(p, Vector2.ZERO).expand(q).grow(outer)
	bounds = patch if used == 0 else bounds.merge(patch)
	used += 1


func project(bot, hips, chest, skull, body, axis, softness, power, heels, toes, widths):
	used = 0
	slope = axis
	spread = softness
	var along = slope.normalized() if slope.length_squared() > .001 else Vector3.RIGHT
	basis_2d = Basis(along.cross(UP), along, UP)
	var scale1 = bot.scale.x
	var middle = hips.lerp(chest, .53)
	link(hips, middle, scale1 * .19)
	link(middle, chest, body[0].w)
	link(chest, skull, scale1 * .124)
	link(skull, skull + bot.head.global_basis.y * .1, body[1].w)
	for side in 2:
		var arm = bot.limbs[side]
		if arm[0].visible:
			var shoulder = arm[0].global_position
			var elbow = arm[1].global_position
			var wrist = arm[2].global_position
			var shoulder_width = [.15, .137, .175, .133][bot.parts[3]]
			link(chest.lerp(shoulder, .57), elbow, shoulder_width * scale1)
			link(elbow, wrist, .116 * scale1)
			var glove = body[side + 2]
			if glove.w > 0.:
				link(wrist, Vector3(glove.x, glove.y, glove.z), .163 * scale1)
		if arm[3].visible:
			var hip = arm[3].global_position
			var knee = arm[4].global_position
			var boot = arm[5].global_transform
			var maker = bot.parts[5]
			link(hip, knee, .137 * scale1)
			link(knee, boot.origin, .119 * scale1)
			link(boot * Vector3(0, -.048, heels[maker]), boot * Vector3(0, -.048, toes[maker]), widths[maker] * scale1)
	for i in range(used, 16):
		links[2*i+1] = Vector4.ZERO
	var center = bounds.get_center()
	global_transform = Transform3D(Basis(basis_2d.x * bounds.size.x, along * bounds.size.y, UP),
		basis_2d.x * center.x + along * center.y + UP * .009)
	material_override.set_shader_parameter("links", links)
	material_override.set_shader_parameter("density", power)
	visible = true
