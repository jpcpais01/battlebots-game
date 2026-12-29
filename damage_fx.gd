extends Node3D
# Two particle batches and one opaque mesh batch, shared across both teams.
const Y = Vector3.UP
const Z = Vector3.BACK
const Damage = preload("res://damage.gd")
const Scrap = preload("res://scrap.gd")
enum { MIST, CHIP, OIL, EMBER }
var sparks
var vapor
var scrap := Scrap.new()
var shadows := 0
var hot = 0
var cool = 0
var prev = -1.
var mist_count = 0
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
		node.material_override.set_shader_parameter("plume_atlas", preload("res://vapor.png"))
	node.material_override.render_priority = priority
	add_child(node)
	return mm


func _init():
	sparks = batch(preload("res://flare.gdshader"), 112, 2)
	vapor = batch(preload("res://vapor.gdshader"), 64, 1)
	add_child(scrap)
	rand.seed = 98791


func draw_flare(p, basis, color, star = false):
	if hot >= sparks.instance_count:
		return
	sparks.set_instance_transform(hot, Transform3D(basis, p))
	sparks.set_instance_color(hot, color)
	sparks.set_instance_custom_data(hot, Color(float(star), 0, 0))
	hot += 1


func draw_soft(p, basis, color, kind, seed1, age = 0.):
	if cool >= vapor.instance_count:
		return
	vapor.set_instance_transform(cool, Transform3D(basis, p))
	vapor.set_instance_color(cool, color)
	vapor.set_instance_custom_data(cool, Color(float(kind) * .5, fposmod(seed1, 1.), fposmod(seed1 * 3.1, 1.), age))
	cool += 1


func ribbon(velocity, w, h):
	var along = velocity.slide(view.z).normalized()
	if along.length_squared() < .2:
		along = view.y
	return Basis(along.cross(view.z) * w, along * h, view.z)


func prepare(e, index, fence: float):
	# A shower starts at the contact patch. The wide spray carries the
	# sliding velocity, with a second, slower release from the torn edge.
	rand.seed = 8821 + index * 487
	e.spray = []
	e.airborne = 0.
	e.oil = []
	e.flakes = []
	var burning: bool = e.process == Damage.BURN and !e.broken
	var force = e.force * .29 if burning else e.force
	var up = Y if absf(e.normal.y) < .94 else Z
	var u = up.cross(e.normal).normalized()
	var v = e.normal.cross(u)
	for j in int(6 + force * 36 + int(e.broken) * 12):
		var angle = rand.randf_range(0., TAU)
		var radial = u * cos(angle) + v * sin(angle)
		var carry = rand.randf_range(.15, .55)
		var lift = rand.randf_range(.08, .96) * (1. - .61 * e.shear)
		var dir = (radial + e.normal * lift).normalized()
		var velocity = dir * rand.randf_range(1.63, 5.85) * (.54 + force * .89)
		velocity += e.skid * carry + Y * .39
		if burning:
			velocity = velocity * .38 + Y * 1.64
		var kind = EMBER
		var width = rand.randf_range(.011, .026)
		if burning:
			width *= .66
		elif j % 9 == 1 and e.grade > .51 and e.zone in [1, 2, 3, 5]:
			kind = OIL
			velocity *= .37
			width *= 1.38
		elif j % 7 == 2 and force > .28:
			kind = CHIP
			velocity *= .56
			width = rand.randf_range(.027, .067) * (.52 + force * .5)
		var delay = 0. if j % 3 != 0 else rand.randf_range(.016, .096)
		var start = e.contact + e.normal * .011 + radial * e.radius * rand.randf_range(.04, .31)
		start.y = maxf(.019, start.y)
		var floor_t = (velocity.y + sqrt(velocity.y * velocity.y + 19.62 * (start.y - .018))) / 9.81
		var life = rand.randf_range(.18, .64) * (.76 + force * .39) if kind == EMBER else floor_t + .54
		if kind == OIL:
			e.oil.append(j)
		elif kind == EMBER:
			e.airborne = maxf(e.airborne, delay + life)
		e.spray.append([velocity, life, width, kind, floor_t, start, delay])
		if kind == CHIP:
			var scale1 := 1.56 if j == 2 and e.tear else 1.
			e.flakes.append(Scrap.Flake.new(e.spray.back(), e.when * 5. + j, scale1, fence))
	e.chip_color = Color(e.source.paint)


func debris(e: Dictionary, age: float):
	for j in range(0, e.flakes.size(), 2 if eco else 1):
		if scrap.count >= scrap.budget:
			break
		var flake: Scrap.Flake = e.flakes[j]
		var elapsed := age - flake.delay
		var life := 8.96 - j * .478
		if elapsed < 0. or elapsed >= life:
			continue
		var strength := 1. - smoothstep(life - .86, life, elapsed)
		var frame := scrap.draw(flake, elapsed, e.chip_color, strength, e.charged)
		var height := frame.origin.y
		if height > .13 or cool >= vapor.instance_count - 8:
			continue
		var p := frame.origin + Vector3(.42, 0., -.35) * height
		p.y = .003
		var radius := flake.size * 2.26 * strength + height
		var opacity := .83 * strength * (1. - smoothstep(.008, .13, height))
		draw_soft(p, Basis(Vector3.RIGHT * radius, Z * radius * .75, Y), Color(0, 0, 0, opacity), CHIP, .0)
		shadows += 1


func impact(e, age):
	if e.process == Damage.BURN and age < 1.46:
		# A thermal hit sheds incandescent scale and smolders after the
		# jet clears. Keep the heated plate visible between wisps.
		for i in range(0, 7, 2 if eco else 1):
			var drift: float = age - i * .083
			if drift < 0. or drift > .96:
				continue
			var salt: float = e.when + i * .299
			var smoke: Vector3 = e.contact + e.normal * (.048 + .11 * drift)
			smoke += Vector3(.127 * cos(13. * salt), drift * (.81 + .14 * sin(i)), .13 * sin(18. * salt))
			var radius: float = e.radius * .55 + drift * .52
			var tint := Color(.127, .117, .105, (.52 - i * .044) * (1. - drift))
			draw_soft(smoke, view.scaled_local(Vector3(radius, radius * 1.36, 1.)), tint, MIST, salt, drift)
	var flash = 1. - smoothstep(.0, .108, age)
	if flash > .01:
		var s = (.24 + .52 * e.force) * flash
		var tint = Color(.24, .69, 1., flash) if e.charged else Color(1., .51, .127, flash)
		draw_flare(e.contact, view.scaled_local(Vector3(s, s, 1)), tint, true)
	if e.force > .39 and age < .48 and e.process != Damage.BURN:
		# A short puff of powdered coating, distinct from a steam leak.
		var cloud = e.contact + (e.normal + e.skid * .19) * age * .62 + Y * age * .45
		var size = e.radius + age * .89
		var alpha = e.force * .54 * (1. - smoothstep(.04, .48, age))
		draw_soft(cloud, view.scaled_local(Vector3(size, size, 1.)), Color(.57, .51, .46, alpha), MIST, e.when, age)
	# After the final hot particle expires, visit only the oil spots.
	var settled = age > e.airborne
	var count = e.oil.size() if settled else e.spray.size()
	for index in range(0, count, 2 if eco and !settled else 1):
		var i = e.oil[index] if settled else index
		if settled and eco and i % 2:
			continue
		var particle = e.spray[i]
		var v = particle[0]
		var span = particle[1]
		var width = particle[2]
		var kind = particle[3]
		var floor_t = particle[4]
		var elapsed = age - particle[6]
		if kind == CHIP or elapsed < 0. or (elapsed > span and kind != OIL):
			continue
		var a = minf(elapsed, floor_t)
		var center = particle[5] + v * a - Y * 4.905 * a * a
		var speed = v - Y * 9.81 * a
		if kind == OIL:
			if elapsed >= floor_t:
				var size = width * 5.3 * (.46 + .54 * smoothstep(0., .32, elapsed - floor_t))
				var alpha = .86 * (1. - smoothstep(5.1, 8.82, age))
				center.y = .003
				draw_soft(center, Basis(Vector3.RIGHT * size, Z * size * .73, Y), Color(0, 0, 0, alpha), OIL, i * .683)
			else:
				draw_soft(center, ribbon(speed, width, width * 1.87), Color.WHITE, OIL, i * .217)
			continue
		if elapsed > floor_t:
			a = elapsed - floor_t
			speed = Vector3(speed.x * .48, -speed.y * .31, speed.z * .48)
			center += speed * a - Y * 4.905 * a * a
			speed -= Y * 9.81 * a
			if center.y < .014:
				continue
		# Integrate the trail backwards to its last position. Truncate it at
		# the instant of release and on the rebound so it never stabs through
		# the shell or the mat. Project onto the sensor to avoid long streaks
		# when looking straight down the spray.
		var fade = 1. - elapsed / span
		var exposure = minf(a, .013 + .031 * fade)
		var trail = (speed + Y * 4.905 * exposure) * exposure
		var length1 = .021 + trail.slide(view.z).length()
		var col = Color(1., .12 + .72 * fade * fade, .017 + .32 * fade * fade, minf(1., fade * 2.4))
		if e.charged:
			col = Color(.18, .46 + .39 * fade, 1., col.a)
		var mid = center - trail * .5
		draw_flare(mid, ribbon(speed, width * (.43 + .68 * fade), length1), col)
		if !eco and i % 3 == 0:
			col.a *= .38
			draw_flare(mid, ribbon(speed, width * 3.8, length1 * 1.32), col)
		if !eco and i % 4 == 1 and fade > .36:
			var size = width * 1.86
			draw_flare(center, view.scaled_local(Vector3(size, size, 1.)), Color(1., .88, .61, fade))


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


# Sample a moving nozzle at fixed emission times. A puff keeps its release
# pose while the damaged arm moves away. Store only those poses, so rewinding
# also restores a plume in mid-flight with no live particle simulation.
func plume(e, tip, cycle, burst, active, strength):
	var step = Damage.PUFF_STEP
	var lifetime = .97
	var limit = 14 if eco else 32
	if cycle > active + lifetime or mist_count >= limit:
		return
	if !e.has("jets"):
		e.jets = {}
	var p = tip * Vector3(.36, -.05, .39)
	var axis = tip.basis.z.normalized()
	if cycle < active:
		var pressure = strength * (1. - smoothstep(.0, active, cycle))
		var length1 = .17 + .37 * pressure
		var jet = p + axis * (length1 * .37)
		draw_soft(jet, ribbon(axis, .072, length1), Color(.83, .95, 1., pressure), MIST, e.when, cycle)
		mist_count += 1
	for j in range(floori(minf(cycle, active) / step), -1, -1):
		if eco and j % 2:
			continue
		var age = cycle - step * j
		if age >= lifetime or mist_count >= limit:
			break
		var slot = burst * 32 + j
		var phase = fposmod(e.when * 23. + slot * 2.4, TAU)
		var pressure = strength * (1. - smoothstep(.0, active, step * j))
		if !e.jets.has(slot):
			var nozzle: Transform3D = e.nozzles.get(slot, tip)
			var spread = nozzle.basis.x.normalized() * sin(phase) + nozzle.basis.y.normalized() * cos(phase)
			e.jets[slot] = [nozzle * Vector3(.36, -.05, .39),
				nozzle.basis.z.normalized() * (1.53 + pressure * 3.42) + spread * .63]
		var launch = e.jets[slot]
		var drift = Vector3(sin(phase) * .17, .39 + age * .54, cos(phase) * .17)
		var center = launch[0] + launch[1] * (1. - exp(-5.4 * age)) * .185 + drift * age
		var width = .093 + age * (.628 + .169 * sin(phase))
		# A pipe can point at the floor during a fall. The gas rolls along
		# the mat, then rises as the jet slows.
		center.y = maxf(center.y, width * .28)
		var alpha = pressure * (.66 if eco else .457) * (1. - smoothstep(.0, lifetime, age))
		var basis = view * Basis(Z, sin(phase) * .56 + age * (.92 if j % 2 else -.71))
		draw_soft(center, basis.scaled_local(Vector3(width, width * 1.21, 1.)),
			Color(.79, .891, .97, alpha), MIST, phase, age)
		mist_count += 1


func vent(e, t, dt, sound, cam):
	if !e.tear.is_visible_in_tree():
		return
	var age = t - e.when
	var length1 = e.vent_period
	var burst = floori(age / length1)
	var cycle = fmod(age, length1)
	var active = e.vent_open
	var strength = (.63 + .37 * e.grade) * (1. - smoothstep(0., Damage.VENT_TIME, burst * length1))
	var tip = e.tear.global_transform
	if cycle <= dt + .001 and t > hiss_at:
		var pan = view.x.dot(tip.origin - cam.global_position)
		var pitch = (.97 + e.grade * .17) * (.69 if sound.replay else 1.)
		sound.play(
			sound.variant("snap" if e.electric else "vent", 3), -16. if e.electric else -14., pitch, pan, 0
		)
		hiss_at = t + .41
	if e.electric and cycle < active:
		arc(tip, e.tear.get_meta("ends"), cycle, strength * (1. - cycle / active))
	if !e.electric or e.broken:
		plume(e, tip, cycle, burst, active, strength * (.69 if e.electric else 1.))


func strike_deck(impact: Array, elapsed: float, mass: float, first: bool):
	var p: Vector3 = impact[1]
	var n: Vector3 = impact[2]
	var skid: Vector3 = impact[4]
	var load := smoothstep(1.47, 7.6, impact[3]) * minf(1., .48 + .04 * mass)
	if load < .03:
		return
	var u := Z if n == Y else Y
	var v := n.cross(u)
	var t := minf(elapsed, .48)
	if n == Y:
		# Powder is trapped under the leading edge and pushed out along
		# the direction of travel. It lifts as the part bounces away.
		for i in (2 if eco else 4):
			var phase := i * 2.4 + p.x
			var radial := (u * sin(phase) + v * cos(phase))
			var origin := p + (radial * 1.11 + skid * .27) * t * (1. - t) + n * (.041 + .183 * t)
			var size := (.14 + t * .95) * (.79 + load * .55)
			var fade := load * .43 * (1. - smoothstep(.02, .44, t))
			draw_soft(origin, view.scaled_local(Vector3(size, size * .63, 1.)),
				Color(.59, .54, .51, fade), MIST, phase, t)
	if !first or elapsed > .265:
		return
	# Live flecks from the severed connector. Clip each one's trail at
	# the canvas so even a low replay camera sees a grounded release.
	for j in range(0, int(4. + 12. * load), 2 if eco else 1):
		var phase := p.z * 5.51 + j * 2.4
		var radial := u * sin(phase) + v * cos(phase)
		var launch := n * (.68 + .47 * sin(j * .76)) + radial * (1.89 + .91 * sin(j)) + skid * .43
		var tip := p + n * .008 + launch * t - Y * 4.905 * t * t
		if tip.y < .013:
			continue
		var trail := (launch - Y * 9.81 * t) * minf(.021, t)
		var tint := Color(1., .52 - t * 1.41, .083, load * (1. - smoothstep(.072, .256, t)))
		draw_flare(tip - trail * .5, ribbon(trail, .012, trail.slide(view.z).length() + .01), tint)


func render(journal, t, cam, sound):
	view = cam.global_basis
	hot = 0
	cool = 0
	shadows = 0
	scrap.count = 0
	scrap.budget = 24 if eco else Scrap.CAP
	mist_count = 0
	var dt = t - prev
	if dt < 0. or dt > .25:
		hiss_at = t
		dt = 0.
	prev = t
	for j in range(journal.cursor - 1, -1, -1):
		var e = journal.events[j]
		var age = t - e.when
		if age >= Damage.VENT_TIME:
			break
		# A later scuff can share the same mesh with a still-open leak.
		if e.tear:
			vent(e, t, dt, sound, cam)
		if !e.has("spray"):
			prepare(e, j, journal.fence_radius)
		impact(e, age)
		debris(e, age)
	for item in journal.debris:
		var age: float = t - item.when
		if age < 0. or age > item.ready - item.when + .48:
			continue
		var points = item.path.points
		for k in range(points.size() - 1, -1, -1):
			var since: float = age - points[k][0]
			if since > .48:
				break
			if since >= 0.:
				strike_deck(points[k], since, item.path.mass, k == 0)
	sparks.visible_instance_count = hot
	vapor.visible_instance_count = cool
	scrap.multimesh.visible_instance_count = scrap.count
