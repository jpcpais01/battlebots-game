extends Node3D
# All impacts share two fixed-size batches, even during overlapping bursts.
const Y = Vector3.UP
const Z = Vector3.BACK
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


func draw_soft(p, basis, color, oil, seed1):
	if cool >= vapor.instance_count:
		return
	vapor.set_instance_transform(cool, Transform3D(basis, p))
	vapor.set_instance_color(cool, color)
	vapor.set_instance_custom_data(cool, Color(float(oil), fposmod(seed1, 1.), fposmod(seed1 * 3.1, 1.)))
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
	var force = clampf(e.power / 19., .18, 1.)
	for j in int(10 + force * 19 + int(e.broken) * 13):
		var dir = Vector3(rand.randf_range(-1., 1.), rand.randf_range(-.74, 1.), rand.randf_range(-1., 1.))
		dir = (dir + e.normal * .36).normalized()
		var velocity = dir * rand.randf_range(1.7, 4.6) * (1. + force * .39)
		var oil = j % 5 == 1 and e.grade > .43 and e.zone in [1, 2, 3, 5]
		if oil:
			velocity *= .49
		var time_to_floor = (
			(velocity.y + sqrt(velocity.y * velocity.y + 19.62 * maxf(0., e.contact.y - .028))) / 9.81
		)
		var life = rand.randf_range(.19, .54) if !oil else time_to_floor
		e.spray.append([velocity, life, rand.randf_range(.016, .038), oil, time_to_floor])


func impact(e, age):
	var flash = 1. - smoothstep(.0, .126, age)
	if flash > .01:
		var s = (.39 + .024 * minf(24., e.power)) * flash
		draw_flare(e.contact, view.scaled_local(Vector3(s, s, 1)), Color(1., .5, .117, flash), true)
	for i in range(0, e.spray.size(), 2 if eco else 1):
		var particle = e.spray[i]
		var v = particle[0]
		var span = particle[1]
		var floor_t = particle[4]
		var oil = particle[3]
		var width = particle[2]
		if age > span and !oil:
			continue
		var a = minf(age, floor_t)
		var center = e.contact + v * a - Y * 4.905 * a * a
		var speed = v - Y * 9.81 * a
		if oil and age >= floor_t:
			var size = width * 7. * (.46 + .54 * smoothstep(0., .32, age - floor_t))
			var alpha = .88 * (1. - smoothstep(2.3, 4., age))
			draw_soft(
				center, Basis(Vector3.RIGHT * size, Z * size * .73, Y), Color(0, 0, 0, alpha), true, i * .683
			)
			continue
		if age > floor_t:
			var b = age - floor_t
			speed = Vector3(speed.x * .48, -speed.y * .31, speed.z * .48)
			center += speed * b - Y * 4.905 * b * b
			speed -= Y * 9.81 * b
			if center.y < .024:
				continue
		if oil:
			draw_soft(center, ribbon(speed, width * 1.35, width * 2.7), Color.WHITE, true, i * .217)
			continue
		var fade = maxf(.0, 1. - age / span)
		var length1 = .021 + speed.length() * .043 * fade
		var col = Color(1., .16 + .63 * fade * fade, .025 + .31 * fade * fade, minf(1., fade * 2.))
		draw_flare(center, ribbon(speed, width * (.38 + .67 * fade), length1), col)
		if !eco and i % 3 == 0:
			draw_flare(center, ribbon(speed, width * 3.4, length1 * 1.37), Color(1., .255, .03, fade * .33))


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
	var p = tip.origin + axis * .072
	var electric = e.zone in [0, 2, 4]
	var pressure = (1. - cycle / active) * (.72 + .28 * e.grade)
	if cycle <= dt + .001 and t > hiss_at:
		var pan = view.x.dot(p - cam.global_position)
		var pitch = (.97 + e.grade * .17) * (.69 if sound.replay else 1.)
		sound.play(
			sound.variant("snap" if electric else "vent", 3), -16. if electric else -14., pitch, pan, 0
		)
		hiss_at = t + .41
	if electric:
		var beat = t * 51.
		if sin(beat) > .22:
			draw_flare(p, view.scaled_local(Vector3(.29, .29, 1.)), Color(.29, .76, 1., pressure), true)
			for i in 4:
				var off = Vector3(cos(beat + i * 2.), sin(beat + i * 4.), cos(i + beat * 2.))
				var v = (axis + off).normalized()
				draw_flare(p + v * .083, ribbon(v, .019, .096), Color(.48, .91, 1., pressure))
	else:
		var velocity = axis * pressure * 3.9 + Y * .51
		draw_soft(p + axis * .067, ribbon(axis, .079, .263), Color(.8, .937, 1., pressure * .97), false, age)
		if clouds.size() < (10 if eco else 23) and t >= e.get("next_puff", 0.):
			clouds.append([p, velocity, t, pressure, rand.randf() * 6.28])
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
		if age >= 4.:
			break
		if !e.has("spray"):
			prepare(e, j)
		impact(e, age)
	for e in journal.active.values():
		vent(e, t, dt, sound, cam)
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
		var width = .163 + age * 1.02
		var basis = view * Basis(Z, phase + .87 * age)
		draw_soft(
			p,
			basis.scaled_local(Vector3(width, width * 1.2, 1.)),
			Color(.77, .892, .991, amount * .94),
			false,
			phase + age * .29
		)
	sparks.visible_instance_count = hot
	vapor.visible_instance_count = cool
