extends MultiMeshInstance3D
# One transparent batch for all articulated shadows, contact patches and
# blurred reflections. No shadow map, second camera or full-screen pass.
const DIM = Color("050919")
const UP = Vector3.UP
const KEY = Vector3(.456, 0, -.347)
var used = 0
var eye: Vector3
var garage = false


func _init():
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_custom_data = true
	multimesh.use_colors = true
	multimesh.mesh = QuadMesh.new()
	# At most 4 body + 12 per side for each bot, plus one referee.
	multimesh.instance_count = 64
	multimesh.visible_instance_count = 0
	material_override = ShaderMaterial.new()
	material_override.shader = preload("res://ground.gdshader")
	material_override.render_priority = -8
	custom_aabb = AABB(Vector3(-7., -.1, -7.), Vector3(14., .3, 14.))


func band(a: Vector3, b: Vector3, r: float, opacity: float, inner: float = 0., color: Color = DIM):
	if opacity < .005:
		return
	var offset = b - a
	offset.y = 0.
	var length = offset.length()
	var axis = offset / length if length > .0001 else Vector3.RIGHT
	var center = (a + b) * .5
	center.y = .017
	var axes = Basis(axis.cross(UP) * (r * 2.), axis * (length + r * 2.), UP)
	multimesh.set_instance_transform(used, Transform3D(axes, center))
	multimesh.set_instance_color(used, Color(color, opacity))
	multimesh.set_instance_custom_data(used, Color(length / (r * 2.), inner, float(color != DIM)))
	used += 1


func cast(a: Vector3, b: Vector3, r: float):
	var h = maxf(0., (a.y + b.y) * .5)
	var strength = .51 / (1. + .74 * h)
	band(a + KEY * a.y, b + KEY * b.y, r + .102 * h, strength, .27 / (1. + h))


func mirror(p: Vector3):
	# A ray from the eye to a virtual joint beneath the deck intersects
	# y=0 here. Use only its planar coordinates.
	p.y = maxf(0., p.y)
	return eye.lerp(p, eye.y / maxf(.05, eye.y + p.y))


# The four columns carry world-space spheres for key-light occlusion. The
# same globals reach the cloned wear materials without updating each mesh.
const NO_BLOCKERS = Projection(Vector4.ZERO, Vector4.ZERO, Vector4.ZERO, Vector4.ZERO)


func blocker(p: Vector3, radius: float) -> Vector4:
	return Vector4(p.x, p.y, p.z, radius)


func glove(bot, side, size):
	if !bot.limbs[side][2].visible:
		return Vector4.ZERO
	return blocker(bot.knuckles[side].to_global(Vector3(0, 0, .055)), .136 * size)


func shade(bot, skull, chest, size):
	# Losing a plate exposes the smaller frame and helmet underneath.
	var torso = [.29, .241, .339, .22][bot.parts[1]] if bot.shields[1].visible else .151
	var head = .166 if bot.shields[0].visible else .116
	return Projection(
		blocker(chest, torso * size),
		blocker(skull, head * size),
		glove(bot, 0, size),
		glove(bot, 1, size)
	)


# Approximate the dominant reflected shell at the boot and shin separately.
# The selected paint covers little of a Kite sole or Vector's titanium claws.
const SHELL = [Color("cb874e"), Color("e1ece9"), Color("536377"), Color("877aca")]
const TREAD = [Color("be713e"), Color("73e9ef"), Color("384150"), Color("b994fb")]
const SOLE_WIDTH = [.136, .096, .156, .077]


func footprint(limb, size, maker, paint, eco):
	var boot = limb[5].global_transform
	var knee = limb[4].global_position
	var ankle = boot.origin
	var toe = boot * Vector3(0, -.118, .219)
	var heel = boot * Vector3(0, -.118, -.1)
	var width = SOLE_WIDTH[maker] * size
	var front = 1. - smoothstep(.006, .174, toe.y)
	var back = 1. - smoothstep(.006, .174, heel.y)
	var close = maxf(front, back)
	# Contract the contact patch to the loaded end when a foot rolls off.
	band(heel, toe, width + .105 * size, .51 * close, .11)
	var start = heel.lerp(toe, maxf(0., front - back))
	var end = toe.lerp(heel, maxf(0., back - front))
	band(start, end, width, close * .91, .59)
	if eco:
		return
	var lift = 1. - smoothstep(.145, .54, ankle.y)
	if lift <= .01:
		return
	var gain = lift * (1. if garage else .69)
	var shin = SHELL[maker].lerp(paint, .39)
	var cap = TREAD[maker].lerp(paint, [.71, .08, .31, .09][maker])
	band(mirror(ankle), mirror(knee), .18 * size, .33 * gain, .02, shin)
	band(mirror(heel), mirror(toe), width * 1.14, .29 * gain, .14, TREAD[maker])
	band(mirror(toe), mirror(toe + UP * .22 * size), width, .47 * gain, .09, cap)


func redraw(cam, actors, showroom = false, eco = false, referee = null):
	garage = showroom
	eye = cam.global_position
	used = 0
	var first = NO_BLOCKERS
	var second = NO_BLOCKERS
	for bot in actors:
		if !bot.visible:
			continue
		var skull = bot.head.global_position
		var hips = bot.hips.global_position
		var chest = bot.chest.global_position + bot.chest.global_basis.y * .34
		var color = Color(bot.paint)
		var scale1 = bot.scale.x
		var body = NO_BLOCKERS if eco else shade(bot, skull, chest, scale1)
		if bot == actors[0]:
			first = body
		else:
			second = body
		var down = 1. - smoothstep(.25, .74, chest.y)
		band(hips, chest, (.76 - .36 * down) * scale1, .34 + .39 * down)
		band(chest, skull, .31 * scale1, .58 * down, .22)
		cast(hips, chest, .31 * scale1)
		cast(chest, skull, .228 * scale1)
		for side in 2:
			var limb = bot.limbs[side]
			var hip = limb[3].global_position
			var knee = limb[4].global_position
			var ankle = limb[5].global_position
			var elbow = limb[1].global_position
			cast(hip, knee, .158 * scale1)
			if limb[0].visible and !eco:
				var wrist = limb[2].global_position
				cast(limb[0].global_position, elbow, .155 * scale1)
				cast(elbow, wrist, .154 * scale1)
				if limb[2].visible:
					var sphere = body[side + 2]
					var hand = Vector3(sphere.x, sphere.y, sphere.z)
					var low = 1. - smoothstep(.15, .46, hand.y)
					band(wrist, hand, .19 * scale1, .67 * low, .29)
					if low > .01:
						var shell = SHELL[bot.parts[4]].lerp(color, .45)
						band(mirror(hand), mirror(elbow), .173 * scale1, .24 * low, .09, shell)
			band(knee, knee, .186 * scale1, .58 * (1. - smoothstep(.13, .39, knee.y)), .31)
			if limb[4].visible:
				cast(knee, ankle, .128 * scale1)
				footprint(limb, scale1, bot.parts[5], color, eco)
	RenderingServer.global_shader_parameter_set(&"fighter_a", first)
	RenderingServer.global_shader_parameter_set(&"fighter_b", second)
	if referee and referee.visible:
		var p = referee.position
		band(p - Vector3.RIGHT * .12, p + Vector3.RIGHT * .12, .25 + p.y * .084, .16, .08)
	multimesh.visible_instance_count = used
