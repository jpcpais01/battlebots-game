extends MultiMeshInstance3D
# The contact and reflection batch sits over a shared mesh silhouette.
# Eco arena and reduced Adaptive AR can use this batch alone.
const Rig = preload("res://rig.gd")
const DIM = Color("050919")
const UP = Vector3.UP
const KEY = Vector3(.456, 0, -.347)
var venue_light := 0
var slope = KEY
var density = 1.
var spread = .046
var floor_light = null
const Projector = preload("res://ar_shadow.gd")
var projector
var used = 0
var eye: Vector3
var garage = false

# Small, depth-tested optical blooms, submitted together even on mixed
# builds. Positions in each manufacturer's own shell coordinates.
const LIGHTS = [Color("ff8719"), Color("17faff"), Color("ffbe32"), Color("bd71ff"), Color("ff4813"), Color("ff4656"), Color("47ffb2")]
const EYES = [
	Vector3(.079, .056, .212), Vector3(.076, .023, .26),
	Vector3(.064, .046, .225), Vector3(0, .018, .224), Vector3.ZERO,
	Vector3(.075, .041, .233), Vector3(.057, .028, .238)
]
const PORT = [
	Vector3(0, .307, .334), Vector3(.092, .29, .263),
	Vector3(0, .345, .384), Vector3(0, .366, .221), Vector3.ZERO,
	Vector3(0, .276, .259), Vector3(0, .322, .252)
]
var lamps = MultiMeshInstance3D.new()
var count = 0


func _init():
	build_lamps()
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_custom_data = true
	multimesh.use_colors = true
	multimesh.mesh = QuadMesh.new()
	# Four bots and the referee need 121 slots. Reserve the rest for loose links.
	multimesh.instance_count = 176
	multimesh.visible_instance_count = 0
	material_override = ShaderMaterial.new()
	material_override.shader = preload("res://ground.gdshader")
	material_override.set_shader_parameter("finish_map", preload("res://finish.png"))
	material_override.render_priority = -8
	custom_aabb = AABB(Vector3(-7., -.1, -7.), Vector3(14., .3, 14.))


# Positive fade unloads b, negative unloads a. Negative profiles select
# individual treads, 0 is local contact, 1 a reflection and 2 a cast shadow.
func band(
	a: Vector3, b: Vector3, r: float, opacity: float, inner: float = 0.,
	color: Color = DIM, fade := 0., profile := 0.
):
	if color != DIM:
		profile = 1.
	elif floor_light:
		# Camera colors already contain real ambient occlusion.
		if profile < 0.:
			opacity *= .58
		elif profile == 0.:
			opacity *= .52
		color = Color("0a0b0d")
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
	multimesh.set_instance_custom_data(used, Color(length / (r * 2.), inner, profile, fade))
	used += 1


func cast(a: Vector3, b: Vector3, r: float):
	var h = maxf(0., (a.y + b.y) * .5)
	var strength = .51 * density / (1. + .74 * h)
	var start = a + slope * a.y
	var end = b + slope * b.y
	if floor_light:
		strength *= floor_light.at((start + end) * .5)
	var gradient = clampf((b.y - a.y) * .46 / (1. + h), -.46, .46)
	var width = r + spread * (h + absf(b.y - a.y) * .31)
	band(start, end, width, strength * (1. + absf(gradient) * .5), .12 / (1. + h), DIM, gradient, 2.)


func mirror(p: Vector3):
	# A ray from the eye to a virtual joint beneath the deck intersects
	# y=0 here. Use only its planar coordinates.
	p.y = maxf(0., p.y)
	return eye.lerp(p, eye.y / maxf(.05, eye.y + p.y))


# The four columns carry world-space spheres for key-light occlusion. The
# same globals reach the cloned wear materials without updating each mesh.
const BLOCKERS = [&"fighter_a", &"fighter_b", &"fighter_c", &"fighter_d"]
const ENAMEL = [&"enamel_a", &"enamel_b", &"enamel_c", &"enamel_d"]
static var active_slots := 4
const NO_BLOCKERS = Projection(Vector4.ZERO, Vector4.ZERO, Vector4.ZERO, Vector4.ZERO)


func blocker(p: Vector3, radius: float) -> Vector4:
	return Vector4(p.x, p.y, p.z, radius)


func glove(bot, side, size):
	if !bot.limbs[side][2].visible:
		return Vector4.ZERO
	return blocker(bot.knuckles[side].to_global(Vector3(0, 0, .055)), .136 * size)


func shade(bot, skull, chest, size):
	# Losing a plate exposes the smaller frame and helmet underneath.
	var torso = [.29, .241, .339, .22, 0., .291, .261][bot.parts[1]] if bot.shields[1].visible else .151
	var head = .166 if bot.shields[0].visible else .116
	return Projection(
		blocker(chest, torso * size),
		blocker(skull, head * size),
		glove(bot, 0, size),
		glove(bot, 1, size)
	)


# Approximate the dominant reflected shell at the boot and shin separately.
# The selected paint covers little of a Kite sole or Vector's titanium claws.
const SHELL = [Color("cb874e"), Color("e1ece9"), Color("536377"), Color("877aca"), Color("c97542"), Color("594b45"), Color("53748a")]
const TREAD = [Color("be713e"), Color("73e9ef"), Color("384150"), Color("b994fb"), Color.BLACK, Color("a16b52"), Color("62bc96")]
# Load points in boot space. The toe follows the tread used for the heel
# roll in Rig.heel_offset. Vector has a narrow heel and two separate claws.
const SOLE_WIDTH = [.154, .112, .183, .161, 0., .149, .128]
const HEEL = [-.132, -.122, -.142, -.141, 0., -.14, -.13]


func footprint(limb, size, maker, paint, eco):
	var boot = limb[5].global_transform
	var toe = boot * Vector3(0, -.123, Rig.TOE[maker])
	var heel = boot * Vector3(0, -.123, HEEL[maker])
	var width = SOLE_WIDTH[maker] * size
	# Gradually lift the contact under one end of the tread before the
	# free foot swings. The broad penumbra persists after contact breaks.
	var front = maxf(0., toe.y / size)
	var back = maxf(0., heel.y / size)
	var tip = 1. - smoothstep(.004, .092, front)
	var rear = 1. - smoothstep(.004, .092, back)
	var close = maxf(tip, rear)
	var height = minf(front, back)
	var halo = 1. - smoothstep(0., .276, height)
	var gradient = clampf((front - back) * 4.1, -.85, .85)
	band(heel, toe, width + (.083 + height * .53) * size, .58 * halo, .055, DIM, gradient)
	if !eco and !floor_light and halo > .01:
		reflect_boot(limb, size, maker, paint, width, heel, toe, halo)
	# Place the opaque contact over the blurred image of the shin.
	if close > .005:
		band(heel, toe, width, .94 * close, .35, DIM, (rear - tip) / close, -1. - maker)


func reflect_boot(limb, size, maker, paint, width, heel, toe, halo):
	var ankle = limb[5].global_position
	# A smaller grazing angle reveals more of the leg in the satin deck.
	var shallow = 1. - absf(ankle.direction_to(eye).y)
	var gain = halo * (.54 + .45 * shallow * shallow) * (1.28 if garage else 1.)
	var shin = SHELL[maker].lerp(paint, [.61, .34, .39, .46, 0., .53, .42][maker])
	var cap = TREAD[maker].lerp(paint, [.71, .08, .31, .09, 0., .31, .54][maker])
	band(mirror(ankle), mirror(limb[4].global_position), .175 * size, .38 * gain, .015, shin)
	band(mirror(heel), mirror(toe), width, .23 * gain, .1, TREAD[maker])
	band(mirror(toe), mirror(toe + UP * .22 * size), width, .44 * gain, .06, cap)


func carrier_shadow(deck, eco, projected):
	# The platform takes the load off the boots. Replace the individual
	# contact patches with its hull shadow and four pools of thruster light.
	var at = deck.global_transform
	var size = at.basis.x.length()
	var a = at * Vector3(0, 0, -.99)
	var b = at * Vector3(0, 0, .99)
	if !projected:
		cast(a, b, .82 * size)
	band(a, b, .88 * size, .53 - .41 * smoothstep(.0, .58, at.origin.y), .34)
	if !eco:
		var gain = .38 * smoothstep(.17, .39, at.origin.y)
		for x in [-.566, .566]:
			for z in [-1.11, 1.11]:
				var foot = at * Vector3(x, -.239, z)
				band(foot, mirror(foot), .39 * size, gain, .015, Color("4fdafb"))


# Follow the displayed piece through flight, floor contact and replay.
# Reuse the collision footprint in the same transparent batch as the boots.
func loose_shadows(debris, eco, projected):
	for item in debris:
		if !item.node.visible:
			continue
		var frame: Transform3D = item.node.global_transform
		for patch in item.body.patches:
			if used + 2 > multimesh.instance_count:
				return
			var a: Vector3 = frame * patch[0]
			var b: Vector3 = frame * patch[1]
			var r: float = patch[2]
			var low := 1. - smoothstep(r, r + .31, minf(a.y, b.y))
			if !eco and !projected:
				cast(a, b, r)
			band(a, b, r * 1.35, .76 * low, .32)


func redraw(cam, actors, showroom = false, eco = false, referee = null, room = null, carrier = null, debris = [], summit = false):
	slope = Vector3(.563, 0., 1.134) if summit else KEY
	density = 1. if eco else .49
	spread = .102 if eco else .046
	if !summit and !showroom and !room and venue_light in [1,3]:
		slope = Vector3(.81, 0., -.48)
		spread = .071 if eco else .024
		density *= 1.17
	floor_light = room
	var projected = !eco
	if room:
		slope = room.slope
		density = .62 * room.key_power
		spread = room.penumbra
		projected = !room.reduced and room.directional()
	if projected:
		if !projector:
			projector = Projector.new()
			add_child(projector)
		projector.project(actors, referee, carrier, debris, slope, spread, density, room != null)
	elif projector:
		projector.visible = false
	garage = showroom
	eye = cam.global_position
	used = 0
	count = 0
	var slot := 0
	for bot in actors:
		if !bot.visible:
			continue
		if !eco:
			emitters(bot)
		var skull = bot.head.global_position
		var hips = bot.hips.global_position
		var chest = bot.chest.global_position + bot.chest.global_basis.y * .34
		var color = Color(bot.paint)
		var scale1 = bot.scale.x
		var body = shade(bot, skull, chest, scale1) if projected or !eco else NO_BLOCKERS
		# The chest blocker also supplies a soft reflection on nearby
		# metal. Exposed structure no longer returns lacquer color.
		var ink = Vector3.ZERO
		if !eco and bot.shields[1].visible:
			ink = Vector3(color.r, color.g, color.b)
			ink *= ink
		RenderingServer.global_shader_parameter_set(BLOCKERS[slot], body)
		RenderingServer.global_shader_parameter_set(ENAMEL[slot], ink)
		slot += 1
		if carrier:
			carrier_shadow(carrier, eco, projected)
			continue
		var down = 1. - smoothstep(.25, .74, chest.y)
		# Keep a compact shadow under the seat until the legs lift it,
		# even when the shoulders have already tilted upright.
		var seated = 1. - smoothstep(.23, .7, hips.y / scale1)
		var pool = .34 + .39 * maxf(down, seated * .78)
		if room or projected:
			# Keep contact occlusion close to the floor, independent of the key.
			pool *= 1. - smoothstep(.25, 1.19, hips.y / scale1)
		band(hips, chest, (.76 - .36 * down) * scale1, pool)
		band(chest, skull, .31 * scale1, .58 * down, .22)
		if !projected:
			cast(hips, chest, .31 * scale1)
			cast(chest, skull, .228 * scale1)
		for side in 2:
			var limb = bot.limbs[side]
			var hip = limb[3].global_position
			var knee = limb[4].global_position
			var ankle = limb[5].global_position
			var elbow = limb[1].global_position
			# The shoulders load the floor a fraction after the hip.
			# Local contact is independent of the direction of the key light.
			if limb[0].visible and down > 0.:
				var shoulder = limb[0].global_position
				var load = 1. - smoothstep(.19, .58, shoulder.y / scale1)
				var reach = 1. - smoothstep(.23, .56, elbow.y / scale1)
				band(shoulder, shoulder.lerp(elbow, reach), .235 * scale1, load * .63 * down, .26)
			# In Eco the key-light blockers are disabled. Use the
			# wrist joint directly for the small loaded glove shadow.
			if eco and limb[2].visible and seated > 0.:
				var contact = limb[2].global_position
				var close = 1. - smoothstep(.17, .38, contact.y / scale1)
				band(contact, contact, .188 * scale1, .73 * close * seated, .34)
			if limb[0].visible and !eco:
				var wrist = limb[2].global_position
				if !projected:
					cast(limb[0].global_position.lerp(chest, .22), elbow, .155 * scale1)
					cast(elbow, wrist, .154 * scale1)
				if limb[2].visible:
					var sphere = body[side + 2]
					var hand = Vector3(sphere.x, sphere.y, sphere.z)
					var low = 1. - smoothstep(.17, .46, hand.y / scale1)
					var radius = [.166, .157, .194, .146, .161, .166, .151][bot.parts[4]]
					band(wrist, hand, (radius + .066 * (1. - low)) * scale1, .8 * low, .43 * low)
					if low > .01 and !room:
						var shell = SHELL[bot.parts[4]].lerp(color, .45)
						band(mirror(hand), mirror(elbow), .173 * scale1, .24 * low, .09, shell)
			if limb[3].visible:
				if !projected:
					cast(hip, knee, .158 * scale1)
					cast(knee, ankle, .128 * scale1)
				band(knee, knee, .186 * scale1, .58 * (1. - smoothstep(.13, .39, knee.y)), .31)
				footprint(limb, scale1, bot.parts[5], color, eco)
	# Shader globals outlive a fight. Clear the unused slots on a mode change.
	trim_slots(slot)
	if referee and referee.visible and !projected:
		var p = referee.position
		band(p - Vector3.RIGHT * .12, p + Vector3.RIGHT * .12, .25 + p.y * .084, .16, .08)
	loose_shadows(debris, eco, projected)
	multimesh.visible_instance_count = used
	lamps.multimesh.visible_instance_count = count


func trim_slots(slot):
	for index in range(slot, active_slots):
		RenderingServer.global_shader_parameter_set(BLOCKERS[index], NO_BLOCKERS)
		RenderingServer.global_shader_parameter_set(ENAMEL[index], Vector3.ZERO)
	active_slots = slot


func build_lamps():
	var batch = MultiMesh.new()
	batch.transform_format = MultiMesh.TRANSFORM_3D
	batch.use_colors = true
	batch.use_custom_data = true
	batch.mesh = QuadMesh.new()
	# Two eyes, two chest ports, two hands and a power hub per bot.
	batch.instance_count = 28
	batch.visible_instance_count = 0
	lamps.multimesh = batch
	lamps.material_override = ShaderMaterial.new()
	lamps.material_override.shader = preload("res://optic.gdshader")
	lamps.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	lamps.custom_aabb = AABB(Vector3(-7., -1., -7.), Vector3(14., 6., 14.))
	add_child(lamps)


func glow(part, maker, spot, width, height, strength, streak = 0.):
	var frame = part.global_transform
	var position3 = frame * spot
	var forward = frame.basis.z.normalized()
	var angle = forward.dot(position3.direction_to(eye))
	var alpha = strength * smoothstep(.03, .74, angle)
	if alpha < .012:
		return
	var plane = Basis(frame.basis.x * width, frame.basis.y * height, frame.basis.z)
	lamps.multimesh.set_instance_transform(count, Transform3D(plane, position3))
	lamps.multimesh.set_instance_color(count, Color(LIGHTS[maker], alpha))
	lamps.multimesh.set_instance_custom_data(count, Color(streak, 0., 0.))
	count += 1


func emitters(bot):
	for slot in 2:
		if !bot.shields[slot].visible:
			continue
		var maker = bot.parts[slot]
		var point = EYES[maker] if slot == 0 else PORT[maker]
		var node = bot.head if slot == 0 else bot.chest
		for side in [-1, 1]:
			var location = point * Vector3(side, 1., 1.)
			if slot == 0:
				glow(node, maker, location, .41, .242, .53, .92)
			else:
				glow(node, maker, location, .49, .43, .36)
			if point.x == 0.:
				break
	var core = bot.parts[2]
	if core == 0 or core == 1:
		glow(bot.core, core, Vector3(0, .248, .216 if core == 0 else .17), .4, .38, .41)
	var glove_type = bot.parts[4]
	if glove_type in [1,3,4]:
		for side in 2:
			if bot.limbs[side][2].visible:
				glow(bot.knuckles[side], glove_type, Vector3(0, 0, .177 if glove_type == 3 else .199), .38, .38, .42)
