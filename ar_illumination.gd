extends RefCounted
# In fight coordinates, just like the animation, ground batch and replay.
const STUDIO = Vector3(-.396, .867, .301)
const WHITE = Projection(Vector4.ONE, Vector4.ONE, Vector4.ONE, Vector4.ONE)
var direction = Vector3.UP
var direct = Vector3.ONE
var ambient = Vector3.ONE
var gradient = Basis(Vector3.ZERO, Vector3.ZERO, Vector3.ZERO)
var weight = 0.
var strength = 0.
var correction = Vector3.ONE
var stale = 0.
const FIELDS = [&"room_field", &"room_east", &"room_south", &"room_corner"]
# Four 4x4 blocks keep all 64 samples in global uniforms, without an
# uploaded texture or an extra camera image on the GPU.
var field = [WHITE, WHITE, WHITE, WHITE]
var target = [WHITE, WHITE, WHITE, WHITE]
var source = Vector3.UP
var confidence = 0.
var key_power = 0.
var penumbra = .16
var countdown = 0.
var coords = PackedFloat32Array()
var frame_time = .016
var reduced = false
enum Mode { FULL, SOFT, ADAPTIVE }
var mode = Mode.FULL
var probe_cooldown = 0.
var field_active = false
var stable_time = 0.


func directional():
	return key_power * .62 > .015


func status():
	if mode == Mode.SOFT:
		return "Soft contacts"
	var shadows = "Soft contacts"
	if directional():
		shadows = "Simplified shadows" if reduced else "Directional shadows"
	if reduced or probe_cooldown > 0.:
		return shadows + "  /  floor sampling paused"
	if mode == Mode.ADAPTIVE and frame_time > .032:
		return shadows + "  /  slower sampling"
	return shadows


func clear():
	RenderingServer.global_shader_parameter_set(&"room_light", Vector3.ONE)
	RenderingServer.global_shader_parameter_set(&"room_key", Vector4(STUDIO.x, STUDIO.y, STUDIO.z, 0.))
	for name in FIELDS:
		RenderingServer.global_shader_parameter_set(name, WHITE)


func rgb(data, i):
	return Vector3(data[i], data[i + 1], data[i + 2])


func luminance(c):
	return c.dot(Vector3(.213, .715, .072))


func measure(data, rotation, dt):
	var axis = rotation * rgb(data, 32)
	var power = rgb(data, 35)
	var sky = rgb(data, 38)
	var fill = maxf(.001, luminance(sky))
	var flux = luminance(power)
	# Compress exposure, keeping the color and the direct-to-ambient ratio.
	# A weak or below-floor estimate should not flip a long shadow around.
	var amount = flux / (flux + fill * 2.5)
	var blend = 1. - exp(-dt * 3.8)
	# A broad window or an overcast sky may have no single strong key.
	# Infer the brighter hemisphere from the first-order irradiance, but
	# never turn it into a hard sun. Suppress sources below the floor.
	var slopes = Basis(rgb(data, 41), rgb(data, 44), rgb(data, 47)) * rotation.transposed()
	var sky_axis = Vector3(luminance(slopes.x), luminance(slopes.y), luminance(slopes.z)) / fill
	var contrast = sky_axis.length()
	if axis.length_squared() < .5 or axis.y < .015 or amount < .06:
		axis = sky_axis + Vector3.UP * .38
		amount = .15 * smoothstep(.08, .55, contrast) * smoothstep(0., .4, axis.y)
	else:
		amount *= smoothstep(.015, .24, axis.y)
	axis.y = maxf(.32, axis.y)
	axis = axis.normalized()
	# Short noisy estimates should soften the cast before swinging it around.
	var alignment = source.dot(axis)
	var steady = smoothstep(.47, .94, alignment)
	confidence = lerpf(confidence, steady, 1. - exp(-dt * (4. if steady > confidence else 11.)))
	source = source.lerp(axis, blend).normalized()
	strength = lerpf(strength, amount, blend)
	var brightness = clampf(.93 + .14 * log(fill + flux * .18 + .04), .54, 1.22)
	var tint = (sky / fill).clampf(.55, 1.65)
	ambient = ambient.lerp(tint * brightness, blend)
	direct = direct.lerp((power / maxf(.001, flux)).clampf(.46, 1.7) * brightness, blend)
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
	field_active = true
	reference.sort()
	# Reject isolated dark flecks and bright reflections. Contiguous
	# shade survives, including narrow stripes along a window frame.
	var lit = reference[reference.size() * 3 / 4]
	for i in 64:
		var v = values[i]
		if v < 0.:
			continue
		var x = i % 8
		var z = i / 8
		var neighbors = 0
		var support = 0.
		for j in [i - 8, i + 8, i - 1, i + 1]:
			if j < 0 or j >= 64 or abs(j % 8 - x) > 1 or values[j] < 0.:
				continue
			neighbors += 1
			support += smoothstep(.08, .38, (lit - values[j]) / (.13 + lit))
		var contrast = (lit - v) / (.13 + lit)
		var coherent = smoothstep(.09, .54, support / maxf(1., neighbors))
		var shade = smoothstep(.09, .65, contrast) * coherent
		target[x / 4 + 2 * (z / 4)][x % 4][z % 4] = 1. - .76 * shade


func cell(x, z):
	return field[x / 4 + 2 * (z / 4)][x % 4][z % 4]


func at(p):
	var u = clampf(p.x + 3.5, 0., 7.)
	var v = clampf(p.z + 3.5, 0., 7.)
	var x = mini(6, int(u))
	var z = mini(6, int(v))
	return lerpf(lerpf(cell(x,z), cell(x+1,z), u-x),
		lerpf(cell(x,z+1), cell(x+1,z+1), u-x), v-z)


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
	# Only time the camera read. Projection and decoding run in the game thread.
	var start = Time.get_ticks_usec() if mode == Mode.ADAPTIVE else 0
	var samples = bridge.floorLight(coords)
	if mode == Mode.ADAPTIVE and Time.get_ticks_usec() - start > 5000:
		probe_cooldown = 2.
	observe_floor(samples)


func update(cam, data, rotation, dt, bridge):
	var valid = mode != Mode.SOFT and data.size() == 50 and data[31] > .5
	# Only measure after confirmation. Never restart ARCore or change the
	# camera to reduce cost. Hysteresis avoids pulsing at a refresh boundary.
	if mode == Mode.ADAPTIVE and bridge:
		probe_cooldown = maxf(0., probe_cooldown - dt)
		frame_time = lerpf(frame_time, dt, 1. - exp(-dt * 2.))
		# Allow a steady 30 Hz phone to recover after a temporary stall.
		var change = frame_time < .036 if reduced else frame_time > .044
		stable_time = stable_time + dt if change else 0.
		if stable_time > (4. if reduced else 1.5):
			reduced = !reduced
			stable_time = 0.
	var tint = rgb(data, 10)
	stale = 0. if valid else stale + dt
	if valid:
		measure(data, rotation, dt)
		weight = minf(1., weight + dt * 2.5)
	elif stale > .85:
		weight = maxf(0., weight - dt)
	# AR stays a separate lighting environment even before the first
	# estimate, on Eco, and if the camera can only report a color tint.
	correction = correction.lerp(tint, 1. - exp(-dt * 3.))
	direction = Vector3.UP.lerp(source, weight).normalized()
	key_power = strength * weight * (.35 + .65 * confidence)
	penumbra = lerpf(.20, .018, smoothstep(.07, .7, key_power))
	RenderingServer.global_shader_parameter_set(&"room_light", correction)
	RenderingServer.global_shader_parameter_set(&"room_key", Vector4(direction.x, direction.y, direction.z, 1.))
	var fill = Vector3.ONE.lerp(ambient, weight)
	var values = Projection.IDENTITY
	values[0] = Vector4(fill.x, fill.y, fill.z, key_power)
	for j in 3:
		var col = gradient[j] * weight
		values[j + 1] = Vector4(col.x, col.y, col.z, direct[j])
	RenderingServer.global_shader_parameter_set(&"room_fill", values)
	countdown -= dt
	if mode != Mode.SOFT and !reduced and bridge and countdown <= 0. and probe_cooldown <= 0.:
		var adaptive = mode == Mode.ADAPTIVE
		var interval = .45 if adaptive and frame_time > .032 else .2
		# Carry fractional frames so the sample rate stays fixed at 30 and 60 Hz.
		countdown = interval + maxf(-dt, countdown)
		sample_ground(cam, bridge)
	if !field_active:
		return
	var rise = 1. - exp(-dt * 5.)
	var fade = 1. - exp(-dt * (.24 if !reduced else 1.6))
	for i in 4:
		var block = field[i]
		var goal = target[i]
		for x in 4:
			block[x] = block[x].lerp(goal[x], rise)
			goal[x] = goal[x].lerp(Vector4.ONE, fade)
		target[i] = goal
		field[i] = block
		RenderingServer.global_shader_parameter_set(FIELDS[i], block)
