extends Node3D
# All impacts share two fixed-size batches, even during overlapping bursts.
const Y = Vector3.UP
const Z = Vector3.BACK
enum { MIST, CHIP, OIL, EMBER }
var sparks
var vapor
var hot = 0
var cool = 0
var prev = -1.
var clouds = []
var rand = RandomNumberGenerator.new()
var view
var eco = false
var hiss_at = 0.


func batch(shader, capacity, priority):
	var node = MultiMeshInstance3D.new()
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var mm = MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.use_custom_data = true
	mm.mesh = QuadMesh.new()
	mm.instance_count = capacity
	mm.visible_instance_count = 0
	node.multimesh = mm
	node.custom_aabb = AABB(Vector3(-9, -1, -9), Vector3(18, 9, 18))
	node.material_override = ShaderMaterial.new()
	node.material_override.shader = shader
	if priority == 1:
		node.material_override.set_shader_parameter("turbulence", preload("res://wear.png"))
	node.material_override.render_priority = priority
	add_child(node)
	return mm


func _init():
	sparks = batch(preload("res://flare.gdshader"), 112, 2)
	vapor = batch(preload("res://vapor.gdshader"), 64, 1)
	rand.seed = 98791


func draw_flare(p, basis, color, star = false):
	if hot >= sparks.instance_count:
		return
	sparks.set_instance_transform(hot, Transform3D(basis, p))
	sparks.set_instance_color(hot, color)
	sparks.set_instance_custom_data(hot, Color(float(star), 0, 0))
	hot += 1


func draw_soft(p, basis, color, kind, seed1):
	if cool >= vapor.instance_count:
		return
	vapor.set_instance_transform(cool, Transform3D(basis, p))
	vapor.set_instance_color(cool, color)
	vapor.set_instance_custom_data(cool, Color(float(kind) * .5, fposmod(seed1, 1.), fposmod(seed1 * 3.1, 1.)))
	cool += 1


func ribbon(velocity, w, h):
	var along = velocity.slide(view.z).normalized()
	if along.length_squared() < .2:
		along = view.y
	return Basis(along.cross(view.z) * w, along * h, view.z)


func prepare(e, index):
	# Store initial conditions once, then evaluate the ballistic arc at the
	# displayed simulation time. Slow motion shows the same spark paths.
	rand.seed = 8821 + index * 487
	e.spray = []
	var force = e.force
	for j in int(4 + force * 24 + int(e.broken) * 13):
		var dir = Vector3(rand.randf_range(-1., 1.), rand.randf_range(-.74, 1.), rand.randf_range(-1., 1.))
		# Eject chips out of the plate, carrying some of the tangential
		# motion of a sliding blow. Fine hot particles travel further.
		dir = dir.slide(e.normal) + e.normal * rand.randf_range(.12, .95)
		var velocity = dir.normalized() * rand.randf_range(1.7, 4.9) * (.58 + force * .88)
		velocity += e.skid * rand.randf_range(.13, .52)
		var kind = EMBER
		var width = rand.randf_range(.008, .021)
		if j % 7 == 1 and e.grade > .51 and e.zone in [1, 2, 3, 5]:
			kind = OIL
			velocity *= .37
			width *= 1.38
		elif j % 5 == 2 and force > .28:
			kind = CHIP
			velocity *= .6
			width = rand.randf_range(.022, .059) * (.52 + force * .5)
		var floor_t = (
			(velocity.y + sqrt(velocity.y * velocity.y + 19.62 * maxf(0., e.contact.y - .018))) / 9.81
		)
		var life = rand.randf_range(.16, .51) if kind == EMBER else floor_t + .54
		e.spray.append([velocity, life, width, kind, floor_t])
	e.chip_color = Color(e.source.paint)


func impact(e, age):
	var flash = 1. - smoothstep(.0, .098, age)
	if flash > .01:
		var s = (.21 + .46 * e.force) * flash
		var tint = Color(.24, .69, 1., flash) if e.charged else Color(1., .51, .127, flash)
		draw_flare(e.contact, view.scaled_local(Vector3(s, s, 1)), tint, true)
	for i in range(0, e.spray.size(), 2 if eco else 1):
		var particle = e.spray[i]
		var v = particle[0]
		var span = particle[1]
		var width = particle[2]
		var kind = particle[3]
		var floor_t = particle[4]
		if age > span and kind != OIL:
			continue
		var a = minf(age, floor_t)
		var center = e.contact + v * a - Y * 4.905 * a * a
		var speed = v - Y * 9.81 * a
		if kind == OIL:
			if age >= floor_t:
				var size = width * 5.3 * (.46 + .54 * smoothstep(0., .32, age - floor_t))
				var alpha = .86 * (1. - smoothstep(2.3, 4., age))
				draw_soft(center, Basis(Vector3.RIGHT * size, Z * size * .73, Y), Color(0, 0, 0, alpha), OIL, i * .683)
			else:
				draw_soft(center, ribbon(speed, width, width * 1.87), Color.WHITE, OIL, i * .217)
			continue
		if age > floor_t:
			var b = age - floor_t
			speed = Vector3(speed.x * .48, -speed.y * .31, speed.z * .48)
			center += speed * b - Y * 4.905 * b * b
			speed -= Y * 9.81 * b
			if center.y < .014:
				continue
		if kind == CHIP:
			var angle = i * 1.78 + age * (17. + i * .63)
			var tilt = cos(angle * 1.71)
			var size = Vector3(width, width * (.16 + absf(tilt) * .62), 1.)
			var col = e.chip_color if tilt > 0 else Color(.54, .62, .72)
			col = col.darkened((1. - absf(tilt)) * .69)
			draw_soft(center, (view * Basis(Z, angle)).scaled_local(size), col, CHIP, i * .47)
			continue
		var fade = maxf(.0, 1. - age / span)
		var length1 = .016 + speed.length() * .038 * fade
		var col = Color(1., .16 + .63 * fade * fade, .025 + .31 * fade * fade, minf(1., fade * 2.))
		if e.charged:
			col = Color(.18, .46 + .39 * fade, 1., col.a)
		draw_flare(center, ribbon(speed, width * (.38 + .67 * fade), length1), col)
		if !eco and i % 3 == 0:
			col.a *= .32
			draw_flare(center, ribbon(speed, width * 3.4, length1 * 1.37), col)


func arc(tip, ends, age, pressure):
	# Attach the discharge to the exposed lead, even when the arm rotates.
	# Hold one irregular path for several ticks so it reads in slow motion.
	var step = floori(age * 24.)
	if step % 5 in [2, 4]:
		return
	var a = tip * ends[step % ends.size()]
	var b = tip * Vector3(.73 if step % 2 else -.76, -.27, .32)
	var last = a
	var count = 4 if eco else 6
	var col = Color(.22, .73, 1., pressure)
	for i in range(1, count + 1):
		var u = float(i) / count
		var k = i * 7.3 + step * 3.71
		var bend = Vector3(sin(k), cos(2.1 * k) * .23, .42 + .24 * sin(k * 3.))
		var p = a.lerp(b, u) + tip.basis * bend * sin(PI * u)
		var delta = p - last
		var size = delta.slide(view.z).length() + .014
		draw_flare((p + last) * .5, ribbon(delta, .009, size), col)
		if !eco:
			draw_flare((p + last) * .5, ribbon(delta, .033, size), Color(.08, .37, 1., .43 * pressure))
		last = p
	draw_flare(a, view.scaled_local(Vector3(.174, .174, 1.)), col, true)


func vent(e, t, dt, sound, cam):
	if !e.tear or !e.tear.is_visible_in_tree():
		return
	var age = t - e.when
	var length = 1.61 if e.broken else 2.43
	var cycle = fmod(age, length)
	var active = .53 if e.broken else .33
	if cycle > active or age > 9.:
		return
	var tip = e.tear.global_transform
	var axis = tip.basis.z.normalized()
	var p = tip * Vector3(0, 0, .48)
	var electric = e.zone in [0, 2, 4] or e.charged
	var pressure = (1. - cycle / active) * (.72 + .28 * e.grade) * (1. - smoothstep(0., 9., age))
	if cycle <= dt + .001 and t > hiss_at:
		var pan = view.x.dot(p - cam.global_position)
		var pitch = (.97 + e.grade * .17) * (.69 if sound.replay else 1.)
		sound.play(
			sound.variant("snap" if electric else "vent", 3), -16. if electric else -14., pitch, pan, 0
		)
		hiss_at = t + .41
	if electric:
		arc(tip, e.tear.get_meta("ends"), cycle, pressure)
	else:
		var velocity = axis * pressure * 3.9 + Y * .51
		draw_soft(p + axis * .067, ribbon(axis, .052, .219), Color(.8, .937, 1., pressure * .91), MIST, age)
		if clouds.size() < (10 if eco else 23) and t >= e.get("next_puff", 0.):
			clouds.append([p, velocity, t, pressure, fmod(e.when * 23. + floor(cycle * 22.) * 2.4, TAU)])
			e.next_puff = t + (.089 if eco else .047)


func render(journal, t, cam, sound):
	view = cam.global_basis
	eco = get_viewport().scaling_3d_scale < 1.
	hot = 0
	cool = 0
	var dt = t - prev
	if dt < 0. or dt > .25:
		clouds.clear()
		hiss_at = t
		for e in journal.events:
			e.next_puff = t
		dt = 0.
	prev = t
	for j in range(journal.cursor - 1, -1, -1):
		var e = journal.events[j]
		var age = t - e.when
		if age >= 9.:
			break
		# A later scuff can share the same mesh with a still-open leak.
		if e.tear:
			vent(e, t, dt, sound, cam)
		if age >= 4.:
			continue
		if !e.has("spray"):
			prepare(e, j)
		impact(e, age)
	for i in range(clouds.size() - 1, -1, -1):
		var cloud = clouds[i]
		var age = t - cloud[2]
		if age > .66:
			clouds.remove_at(i)
			continue
		var phase = cloud[4]
		var drift = Vector3(sin(phase) * .24, .54 + age * .53, cos(phase) * .24)
		var p = cloud[0] + cloud[1] * (1. - exp(-5.3 * age)) * .196 + drift * age
		var amount = (1. - age / .66) * cloud[3]
		var width = .094 + age * .93
		var basis = view * Basis(Z, phase + .87 * age)
		draw_soft(
			p,
			basis.scaled_local(Vector3(width, width * 1.2, 1.)),
			Color(.77, .892, .991, amount * .81),
			MIST,
			phase + age * .29
		)
	sparks.visible_instance_count = hot
	vapor.visible_instance_count = cool
