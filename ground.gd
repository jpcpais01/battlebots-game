extends MultiMeshInstance3D
# One transparent batch for all articulated shadows, contact patches and
# blurred reflections. No shadow map, second camera or full-screen pass.
const DIM = Color("050919")
const UP = Vector3.UP
const KEY = Vector3(.456, 0, -.347)
var used = 0
var eye
var garage = false


func _init():
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_custom_data = true
	multimesh.use_colors = true
	multimesh.mesh = QuadMesh.new()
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
	multimesh.set_instance_custom_data(used, Color(length / (r * 2.), inner, 0.))
	used += 1


func cast(a: Vector3, b: Vector3, r: float):
	var h = maxf(0., (a.y + b.y) * .5)
	var strength = .42 / (1. + .84 * h)
	band(a + KEY * a.y, b + KEY * b.y, r + .102 * h, strength, .27 / (1. + h))


func mirror(p: Vector3):
	# A ray from the eye to a virtual joint beneath the deck intersects
	# y=0 here. Use only its planar coordinates.
	return eye.lerp(p, eye.y / maxf(.05, eye.y + p.y))


func redraw(cam, actors, showroom = false, eco = false, referee = null):
	garage = showroom
	eye = cam.global_position
	used = 0
	for bot in actors:
		if !bot.visible:
			continue
		var skull = bot.head.global_position
		var hips = bot.hips.global_position
		var chest = bot.chest.global_position + bot.chest.global_basis.y * .34
		var color = Color(bot.paint)
		var burn = 1. if garage else .43
		var scale1 = bot.scale.x
		band(hips, chest, .76 * scale1, .34)
		cast(hips, chest, .31 * scale1)
		cast(chest, skull, .228 * scale1)
		for limb in bot.limbs:
			var hip = limb[3].global_position
			var knee = limb[4].global_position
			var ankle = limb[5].global_position
			var elbow = limb[1].global_position
			cast(hip, knee, .158 * scale1)
			if limb[0].visible and !eco:
				cast(limb[0].global_position, elbow, .155 * scale1)
				cast(elbow, limb[2].global_position, .154 * scale1)
			if !limb[4].visible:
				continue
			cast(knee, ankle, .128 * scale1)
			var foot = limb[5].global_basis.z
			var toe = ankle + foot * .234
			var heel = ankle - foot * .12
			var grounded = 1. - smoothstep(.15, .43, ankle.y)
			band(heel, toe, .234 * scale1, grounded * .54, .16)
			band(heel, toe, .138 * scale1, grounded * .86, .53)
			if !eco and grounded > .12:
				# Rough vinyl in the pit reflects less than the polished turntable.
				band(mirror(ankle), mirror(knee), .178 * scale1, .19 * grounded * burn, .0, color)
				band(
					mirror(toe - UP * .08),
					mirror(toe + UP * .096),
					.165 * scale1,
					.36 * grounded * burn,
					.18,
					color
				)
				band(
					mirror(toe),
					mirror(toe + UP * .171),
					.087 * scale1,
					.22 * grounded * burn,
					.02,
					color.lightened(.39)
				)
	if referee and referee.visible:
		var p = referee.position
		band(p - Vector3.RIGHT * .12, p + Vector3.RIGHT * .12, .25 + p.y * .084, .16, .08)
	multimesh.visible_instance_count = used
