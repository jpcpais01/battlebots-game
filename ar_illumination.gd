extends RefCounted
# In fight coordinates, just like the animation, ground batch and replay.
const STUDIO = Vector3(-.396, .867, .301)
const SIDE = 48
const N = SIDE * SIDE
var direction = Vector3.UP
var direct = Vector3.ONE
var ambient = Vector3.ONE
var gradient = Basis(Vector3.ZERO, Vector3.ZERO, Vector3.ZERO)
var weight = 0.
var strength = 0.
var correction = Vector3.ONE
var stale = 0.
# One 4.5 KiB pair of visibility maps. Interpolate on the GPU between
# camera observations. Coordinates stay attached to the floor, even in replay.
var field: ImageTexture
var pixels = PackedByteArray()
var phase = 1.
var age = 10.
var fade = 0.
var band = Vector2.ZERO
var contrast = 0.
var local_sun = 0.
var slope = Vector3.ZERO
var override_light = Vector3.ZERO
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
var stable_time = 0.


func directional():
	return key_power * .62 > .015


func status():
	if mode == Mode.SOFT:
		return "Soft contacts"
	if override_light != Vector3.ZERO:
		return "Matched  /  simplified shadows" if reduced else "Matched shadow"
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
	RenderingServer.global_shader_parameter_set(&"room_beam", Vector4.ZERO)
	RenderingServer.global_shader_parameter_set(&"room_contrast", 0.)
	RenderingServer.global_shader_parameter_set(&"room_map", null)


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


func observe_floor(values: PackedFloat32Array):
	if values.size() != N + 3 or values[N] < 0.:
		return
	if pixels.is_empty():
		pixels.resize(2 * N)
		pixels.fill(255)
	for i: int in N:
		var old: float = lerpf(255., lerpf(pixels[2*i], pixels[2*i+1], phase), fade)
		pixels[2*i] = roundi(old)
		# Hold unobserved cells briefly while circling the anchor.
		var next: float = lerpf(old, 255., .15) if values[i] < 0. else values[i] * 255.
		pixels[2*i+1] = roundi(lerpf(old, next, .84))
	var image = Image.create_from_data(SIDE, SIDE, false, Image.FORMAT_RG8, pixels)
	if !field:
		field = ImageTexture.create_from_image(image)
		RenderingServer.global_shader_parameter_set(&"room_map", field)
	else:
		field.update(image)
	phase = 0.
	age = 0.
	contrast = values[N]
	band = Vector2(values[N+1], values[N+2])


func cell(x, z):
	var i = (z * SIDE + x)*2
	return lerpf(pixels[i], pixels[i+1], phase) / 255.


func at(p):
	if !field:
		return 1.
	var u = p.x * 4. + 23.5
	var v = p.z * 4. + 23.5
	var edge = 1. - smoothstep(21., 23.5, maxf(absf(u-23.5), absf(v-23.5)))
	if edge <= 0.:
		return 1.
	var x = mini(SIDE-2, int(u))
	var z = mini(SIDE-2, int(v))
	var level = lerpf(lerpf(cell(x,z), cell(x+1,z), u-x),
		lerpf(cell(x,z+1), cell(x+1,z+1), u-x), v-z)
	return lerpf(1., level, fade * edge)


func sample_ground(cam, bridge):
	if cam.position.y < .1:
		return
	# Clip-space X,Y,W for (x,0,z,1). Project all cells in one Android call.
	var vp = cam.get_camera_projection() * Projection(cam.global_transform.affine_inverse())
	coords = PackedFloat32Array([vp.x.x,vp.x.y,vp.x.w, vp.z.x,vp.z.y,vp.z.w, vp.w.x,vp.w.y,vp.w.w])
	var start = Time.get_ticks_usec() if mode == Mode.ADAPTIVE else 0
	var samples = bridge.floorLight(coords)
	if mode == Mode.ADAPTIVE and Time.get_ticks_usec() - start > 5000:
		probe_cooldown = 2.
	observe_floor(samples)


func align_light(dt):
	# A strip has no sign, and may be a painted line. Only steer a plausible
	# HDR bearing toward it. Keep the measured elevation and fade out old maps.
	phase = minf(1., phase + dt * 6.)
	age += dt
	var fresh = (1. - smoothstep(.5, 1.6, age)) if field else 0.
	fade = lerpf(fade, fresh, 1. - exp(-dt * 7.))
	var axis = Vector2(source.x, source.z)
	var along = band.normalized()
	var alignment = axis.normalized().dot(along)
	var trust = band.length() * smoothstep(.52,.92,absf(alignment)) * smoothstep(.05,.35,axis.length())
	var target = axis.normalized().lerp(along * signf(alignment), trust * fade * .93).normalized() * axis.length()
	var incoming = Vector3(target.x, source.y, target.y)
	var goal = Vector3.UP.lerp(incoming, weight).normalized()
	if override_light != Vector3.ZERO:
		goal = override_light
	direction = direction.lerp(goal, 1. - exp(-dt * 13.)).normalized()
	slope = -Vector3(direction.x, 0., direction.z) / maxf(.36, direction.y)
	if weight == 0. and override_light == Vector3.ZERO:
		slope = Vector3.ZERO
	local_sun = lerpf(local_sun, contrast * fade, 1. - exp(-dt * 7.))
	var beam = Vector4(slope.x, slope.z, phase, fade)
	RenderingServer.global_shader_parameter_set(&"room_contrast", local_sun)
	RenderingServer.global_shader_parameter_set(&"room_beam", beam)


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
	align_light(dt)
	key_power = strength * weight * (.35 + .65 * confidence)
	key_power += local_sun * smoothstep(.08, .35, key_power) * (1. - key_power) * .54
	if override_light != Vector3.ZERO:
		key_power = maxf(key_power, .63)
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
