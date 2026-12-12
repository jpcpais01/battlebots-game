extends RefCounted
# In fight coordinates, just like the animation, ground batch and replay.
const STUDIO = Vector3(-.396, .867, .301)
const WHITE = Projection(Vector4.ONE, Vector4.ONE, Vector4.ONE, Vector4.ONE)
var direction = STUDIO
var direct = Vector3.ONE
var ambient = Vector3.ONE
var gradient = Basis(Vector3.ZERO, Vector3.ZERO, Vector3.ZERO)
var weight = 0.
var strength = .5
var correction = Vector3.ONE
var stale = 0.
var field = WHITE
var target = WHITE
var countdown = 0.
var coords = PackedFloat32Array()
var frame_time = .016
var reduced = false
var stable_time = 0.


func clear():
	RenderingServer.global_shader_parameter_set(&"room_light", Vector3.ONE)
	RenderingServer.global_shader_parameter_set(&"room_key", Vector4(STUDIO.x, STUDIO.y, STUDIO.z, 0.))
	RenderingServer.global_shader_parameter_set(&"room_field", WHITE)


func rgb(data, i):
	return Vector3(data[i], data[i + 1], data[i + 2])


func luminance(c):
	return c.dot(Vector3(.213, .715, .072))


func measure(data, rotation, dt):
	var source = rotation * rgb(data, 32)
	var power = rgb(data, 35)
	var sky = rgb(data, 38)
	var fill = maxf(.001, luminance(sky))
	var flux = luminance(power)
	# Compress exposure, keeping the color and the direct-to-ambient ratio.
	# A weak or below-floor estimate should not flip a long shadow around.
	var amount = flux / (flux + fill * 2.5)
	var blend = 1. - exp(-dt * 3.8)
	if source.length_squared() > .5 and amount > .03:
		var elevation = smoothstep(-.1, .34, source.y)
		amount *= elevation
		source.y = maxf(.42, source.y)
		direction = direction.lerp(source.normalized(), blend * elevation).normalized()
	else:
		amount = 0.
	strength = lerpf(strength, amount, blend)
	var brightness = clampf(.93 + .14 * log(fill + flux * .18 + .04), .54, 1.22)
	var tint = (sky / fill).clampf(.55, 1.65)
	ambient = ambient.lerp(tint * brightness, blend)
	direct = direct.lerp((power / maxf(.001, flux)).clampf(.46, 1.7) * brightness, blend)
	# R, G and B are covectors. Transform all three into the local floor basis.
	var slopes = Basis(rgb(data, 41), rgb(data, 44), rgb(data, 47)) * rotation.transposed()
	for i in 3:
		gradient[i] = gradient[i].lerp((slopes[i] / fill).clampf(-.78, .78) * brightness, blend)


func observe_floor(values):
	if values.size() != 64:
		return
	var reference = []
	for v in values:
		if v >= 0.:
			reference.append(v)
	if reference.size() < 8:
		return
	reference.sort()
	# Estimate the lit ground from the brighter quartile, ignoring isolated
	# glints. Four probes per patch soften seams, road markings and grain.
	var lit = reference[reference.size() * 3 / 4]
	for x in 4:
		for z in 4:
			var total = 0.
			var count = 0
			for i in [0, 1, 8, 9]:
				var v = values[z * 16 + x * 2 + i]
				if v >= 0.:
					total += v
					count += 1
			if count >= 2:
				var contrast = (lit - total / count) / (.15 + lit)
				target[x][z] = 1. - .68 * smoothstep(.08, .68, contrast)


func at(p):
	var u = clampf(p.x * .5 + 1.5, 0., 3.)
	var v = clampf(p.z * .5 + 1.5, 0., 3.)
	var x = mini(2, int(u))
	var z = mini(2, int(v))
	var column = field[x].lerp(field[x+1], u-x)
	return lerpf(1., lerpf(column[z], column[z+1], v-z), weight)


func sample_ground(cam, bridge):
	if cam.position.y < .1:
		return
	coords.resize(128)
	var pixels = cam.get_viewport().get_visible_rect().size
	for i in 64:
		var p = Vector3(i % 8 - 3.5, 0., i / 8 - 3.5)
		var uv = Vector2(-1, -1) if cam.is_position_behind(p) else cam.unproject_position(p) / pixels
		coords[2*i] = uv.x * 2. - 1.
		coords[2*i+1] = 1. - uv.y * 2.
	observe_floor(bridge.floorLight(coords))


func update(cam, data, rotation, dt, bridge):
	var valid = data.size() == 50 and data[31] > .5
	# Only measure after confirmation. Never restart ARCore or change the
	# camera to reduce cost. Hysteresis avoids pulsing at a refresh boundary.
	if bridge:
		frame_time = lerpf(frame_time, dt, 1. - exp(-dt * 2.))
		var change = frame_time < .027 if reduced else frame_time > .044
		stable_time = stable_time + dt if change else 0.
		if stable_time > (4. if reduced else 1.5):
			reduced = !reduced
			stable_time = 0.
	var tint = rgb(data, 10)
	if reduced and valid:
		var sky = rgb(data, 38)
		tint = (sky / maxf(.001, luminance(sky))).clampf(.7, 1.2)
		valid = false
	stale = 0. if valid else stale + dt
	if valid:
		measure(data, rotation, dt)
		weight = minf(1., weight + dt * 2.5)
	elif stale > .85:
		weight = maxf(0., weight - dt)
	correction = correction.lerp(tint, 1. - exp(-dt * 3.))
	RenderingServer.global_shader_parameter_set(&"room_light", correction)
	RenderingServer.global_shader_parameter_set(&"room_key", Vector4(direction.x, direction.y, direction.z, weight))
	if weight <= 0.:
		return
	var values = Projection(Vector4(ambient.x, ambient.y, ambient.z, strength),
			Vector4(gradient.x.x, gradient.x.y, gradient.x.z, direct.x),
			Vector4(gradient.y.x, gradient.y.y, gradient.y.z, direct.y),
			Vector4(gradient.z.x, gradient.z.y, gradient.z.z, direct.z))
	RenderingServer.global_shader_parameter_set(&"room_fill", values)
	countdown -= dt
	if valid and bridge and countdown <= 0.:
		countdown = .45 if frame_time > .032 else .2
		sample_ground(cam, bridge)
	var rise = 1. - exp(-dt * 4.)
	var fade = 1. - exp(-dt * .22)
	for x in 4:
		field[x] = field[x].lerp(target[x], rise)
		target[x] = target[x].lerp(Vector4.ONE, fade)
	RenderingServer.global_shader_parameter_set(&"room_field", field)
