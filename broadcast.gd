extends Node3D
const Spec = preload("res://spec.gd")
const Chassis = preload("res://chassis.gd")
const Hall = preload("res://hall.gd")
const Forge = preload("res://forge.gd")
const Drive = preload("res://drive_fx.gd")
var fx = []
var poses = []
var special = ""
var special_clock = 0.
var accent = Color.WHITE
const Bout = preload("res://bout.gd")
var venue
var bots = []
var sim
var cam
var sound
var elapsed = 0.
var delay = 1.84
var exiting = 0.
var accumulator = 0.
var cheer = 0.
var shake = 0.
var caption = ""
var hit_pause = 0.
var banner = 0.
var highlight = []
var history = []
var slow = -1.
var replay_cooldown = 5.
var replay_delay = -1.
var stretch
var focus
var angle = 0.
var cut = 0.
var style = 0
var motes = []
var pools = []
var drip = 0.
var scrap = []
var completed = false
var loss = []
var sparks
var splash = []


func _init(camera, audio, stage, pair, inks, match_seed):
	cam = camera
	sound = audio
	venue = stage
	sim = Bout.new(pair, match_seed)
	for i in 2:
		var bot = Chassis.new().build(pair[i], inks[i])
		add_child(bot)
		bots.append(bot)
		var drive = Drive.new()
		add_child(drive)
		fx.append(drive)
		poses.append({})
		bot.shadow = Hall.mist(self, Vector3.ZERO, "00030aef", 3.1, 2.1, false, false)
		for s in 2:
			var spot = Hall.mist(self, Vector3.ZERO, "00030ce5", .796, .976, false, false)
			bot.limbs[s][5].set_meta("shadow", spot)
		loss.append([false, false, false, false, false, false])
	sparks = MultiMeshInstance3D.new()
	var multi = MultiMesh.new()
	multi.transform_format = MultiMesh.TRANSFORM_3D
	multi.use_colors = true
	var cube = BoxMesh.new()
	cube.material = venue.mat
	multi.mesh = cube
	multi.instance_count = 96
	multi.visible_instance_count = 0
	sparks.multimesh = multi
	add_child(sparks)
	for j in 10:
		var m = Hall.mist(self, Vector3.ZERO, "bdedff58", .73, .91)
		m.visible = false
		splash.append(m)


func burst(p, power, oil = false):
	for j in int(10 + power * 1.2):
		var velocity = (
			Vector3(randf_range(-1., 1.), randf_range(-.4, 1.2), randf_range(-1., 1.)) * randf_range(1.7, 5.)
		)
		var color = Color(["ff6718", "fff188", "fffcea"].pick_random())
		if oil and j % 2 == 0:
			color = Color("120e0d")
		motes.append([p, velocity, randf_range(.15, .55), color])
		if motes.size() > 96:
			motes.pop_front()
	var puff = splash.pop_front()
	puff.position = p
	puff.visible = true
	puff.modulate.a = .43
	splash.append(puff)


func effects(dt):
	drip -= dt
	if drip <= 0 and exiting == 0 and slow < 0:
		drip = randf_range(.26, .55)
		for i in 2:
			var bot = bots[i]
			if loss[i][3] or loss[i][4] or loss[i][5] or loss[i][1]:
				var p = bot.chest.global_position
				if loss[i][5]:
					p = bot.limbs[sim.fighters[i].broken[5]][4].global_position
				elif loss[i][3]:
					p = bot.limbs[sim.fighters[i].broken[3]][0].global_position
				elif loss[i][4]:
					p = bot.limbs[sim.fighters[i].broken[4]][2].global_position
				var puff = splash.pop_front()
				puff.position = p
				puff.visible = true
				puff.modulate.a = .43
				splash.append(puff)
				for k in 4:
					motes.append(
						[
							p,
							Vector3(randf_range(-.7, .7), .09, randf_range(-.7, .7)),
							.5,
							Color("141016") if k else Color("ffa231")
						]
					)
				while motes.size() > 96:
					motes.pop_front()
	var count = 0
	for j in range(motes.size() - 1, -1, -1):
		var p = motes[j]
		p[2] -= dt
		p[1].y -= dt * 10.
		p[0] += p[1] * dt
		if p[0].y < 0 or p[2] <= 0:
			motes.remove_at(j)
			continue
		var basis = Basis(Quaternion(Vector3.UP, p[1].normalized())).scaled_local(
			Vector3(.017, .029 + p[1].length() * .019, .017)
		)
		sparks.multimesh.set_instance_transform(count, Transform3D(basis, p[0]))
		sparks.multimesh.set_instance_color(count, p[3])
		count += 1
	sparks.multimesh.visible_instance_count = count
	for puff in splash:
		if puff.visible:
			puff.modulate.a = maxf(0, puff.modulate.a - dt * .72)
			puff.position.y += dt
			puff.visible = puff.modulate.a > .01
	for item in scrap:
		item[0].visible = slow < 0 or slow >= highlight.size() - 23
		if item[0].position.y < .168:
			continue
		item[1].y -= dt * 9.8
		item[0].position += item[1] * dt
		item[0].rotate_x(dt * 6.4)
		item[0].position.y = maxf(.16, item[0].position.y)


func react(event):
	if event[0] == "wind":
		sound.play("swish", -10, randf_range(.8, 1.2))
		if event[3] >= 0:
			var style_id = event[3] % 4
			special_clock = .96
			accent = Color(Spec.fx[style_id])
			special = event[2].to_upper()
			sound.play(["ram", "coil", "slam", "jet"][style_id], -4, .87 if event[3] > 3 else 1.1)
		return
	var i = 1 - event[1]
	var zone = event[3]
	var a = sim.fighters[i]
	var p = event[6]
	if event[7] >= 0:
		var flat = event[7] == 6
		fx[event[1]].shock(
			Vector3(p.x, .047, p.z) if flat else p,
			Vector3.UP if flat else (a.pos - sim.fighters[event[1]].pos).normalized(),
			Spec.fx[event[7] % 4]
		)
	var damage = event[4]
	var large = event[5] or damage > 17
	sound.play("crash" if large else "clang", -2, randf_range(.8, 1.2))
	if large or damage > 11:
		cheer = 1.
		sound.play("cheer", -5., randf_range(.88, 1.12))
	shake = minf(.056, damage * .003)
	if damage >= 10:
		hit_pause = .063 if large else .039
	banner = .69
	caption = event[2]
	burst(p, damage, a.parts[zone] < 17)
	if a.parts[zone] < 16 and pools.size() < 25:
		var puddle = Hall.mist(
			self,
			a.pos + Vector3.UP * .021,
			"03020af4",
			randf_range(.41, 1.1),
			randf_range(.35, .8),
			false,
			false
		)
		pools.append(puddle)
	if a.parts[zone] <= 0 and !loss[i][zone]:
		loss[i][zone] = true
		var bot = bots[i]
		var m = bot.limbs[maxi(0, a.broken[zone])]
		var piece = [bot.shields[0], bot.shields[1], null, m[1], m[2], m[4]][zone]
		if piece:
			var clone = piece.duplicate()
			add_child(clone)
			clone.global_transform = piece.global_transform
			scrap.append([clone, Vector3(randf_range(-2., 2.), 2.7, randf_range(-2., 2.))])
	if (large and replay_cooldown <= 0 or sim.result != -1) and replay_delay < 0:
		replay_delay = .35
		focus = p


func apply(frame, t):
	for i in 2:
		var bot = bots[i]
		var data = frame[i]
		bot.position = data[0]
		bot.rotation.y = data[1]
		poses[i] = data[2]
		bot.pose(data[2], t)
		bot.damage(data[3], data[4])
		bot.shadow.position = Vector3(bot.position.x, .019, bot.position.z)
		for s in 2:
			var foot = bot.limbs[s][5]
			var spot = foot.get_meta("shadow")
			spot.position = Vector3(foot.global_position.x, .023, foot.global_position.z)
			spot.rotation.y = data[1]
			spot.modulate.a = (
				.92 * (1. - smoothstep(.15, .55, foot.global_position.y)) if foot.visible else 0.
			)


func camera(dt):
	var mid = (bots[0].position + bots[1].position) * .5
	var diff = bots[1].position - bots[0].position
	var heading = atan2(-diff.z, diff.x)
	if delay > 0:
		angle = heading + .35 * delay
	elif slow >= 0:
		angle = heading - .61 + .25 * slow / 60.
	else:
		cut -= dt
		if (
			cut <= 0
			and shake < .008
			and !sim.fighters.any(func(a): return a.state in ["Throw", "Down", "Clinch"])
		):
			style = (style + 1) % 4
			cut = randf_range(4., 6.)
			angle = heading + [.27, -.28, .05, .38][style]
		angle = lerp_angle(angle, heading + [.31, -.23, -.16, .22][style], minf(1., dt * 2.7))
		if abs(angle_difference(angle, heading)) > .66:
			angle = heading
	var dist = diff.length()
	var radius = maxf(6.09, 4.23 + dist * .86) + delay * .83
	var h = [1.24, 1.91, 3.14, 1.04][style]
	if slow >= 0:
		h = 1.43
		radius = 5.64
	if exiting > 0:
		mid = bots[1 - sim.result].position
		radius = 5.42
		h = 2.38
		angle = bots[1 - sim.result].rotation.y - 1.85
	if exiting <= 0:
		radius *= maxf(1., maxf(bots[0].scale.y, bots[1].scale.y) * .995)
	cam.fov = 36.
	cam.position = mid + Vector3(sin(angle) * radius, h, cos(angle) * radius)
	var aim = mid + Vector3.UP * (1.31 if exiting == 0 else 1.04)
	cam.look_at(aim + Vector3.UP * shake * sin(elapsed * 131.))
	venue.sight(cam, cheer)
	venue.shadows(bots)


func stretcher(dt):
	var bot = bots[1 - sim.result]
	if !stretch:
		var f = Forge.new()
		f.box(Vector3.ZERO, Vector3(1.42, .19, 2.93), "233242", .087)
		f.box(Vector3(0, .1, 0), Vector3(1.27, .09, 2.82), "dce5ef", .039)
		for s in [-1, 1]:
			f.box(Vector3(.702 * s, 0, 0), Vector3(.039, .071, 2.69), "53faff", 0, Vector3.ZERO, 1, true)
			for j in [-1, 1]:
				f.rod(Vector3(s * .53, -.193, j), Vector3(s * .53, 0, j), .207, "0d1a26")
				f.rod(Vector3(s * .53, -.224, j), Vector3(s * .53, -.194, j), .157, "6cffff", 12, true)
		stretch = f.finish(self)
		stretch.rotation.y = bot.rotation.y
		for s in [-1, 1]:
			Hall.mist(stretch, Vector3(0, -.29, s), "46ffffae", 1.3, .57)
		sound.play("bell")
		exiting = .001
	exiting += dt
	var lift = smoothstep(.04, .94, exiting)
	bot.position.y = lift * (.585 + .044 * sin(exiting * 5))
	bot.position += bot.basis.z * dt * minf(exiting * exiting * .24, 1.8)
	bot.pose({"down": 1., "salute_side": bot.salute_side(), "peace": smoothstep(.76, 1.48, exiting)}, elapsed)
	if exiting > 1.12:
		bot.salute()
	stretch.position = bot.position - Vector3.UP * .128
	bots[sim.result].visible = false
	bots[sim.result].shadow.visible = false
	if exiting >= 3.37:
		completed = true


func interpolate(key, next, fraction):
	var frame = []
	for i in 2:
		var data = key[i].duplicate()
		data[0] = data[0].lerp(next[i][0], fraction)
		data[1] = lerp_angle(data[1], next[i][1], fraction)
		data[2] = data[2].duplicate()
		Bout.Rig.mix_pose(data[2], next[i][2], fraction)
		frame.append(data)
	return frame


func update(dt):
	elapsed += dt
	special_clock -= dt
	cheer = move_toward(cheer, 0, dt * .63)
	shake = move_toward(shake, 0, dt * .31)
	banner -= dt
	if delay > 0:
		delay = maxf(0., delay - dt)
		apply(sim.frame(), elapsed)
		if delay <= 0:
			sound.play("bell")
	elif slow >= 0:
		var old = slow
		slow += dt * 24.
		if slow >= highlight.size():
			slow = -1.
			replay_cooldown = 14.
			apply(sim.frame(), elapsed)
		else:
			var key = highlight[int(slow)]
			var next = highlight[mini(int(slow) + 1, highlight.size() - 1)]
			var fraction = fmod(slow, 1.)
			var frame = interpolate(key[0], next[0], fraction)
			apply(frame, lerpf(key[1], next[1], fraction))
			if old < highlight.size() - 23 and slow >= highlight.size() - 23:
				burst(focus, 18.)
				sound.play("crash", -4, .58)
	elif sim.result != -1 and replay_delay < 0:
		stretcher(dt)
	else:
		var hold = minf(hit_pause, dt)
		hit_pause -= hold
		accumulator += dt - hold * .8
		replay_cooldown -= dt
		while accumulator >= 1. / 60:
			accumulator -= 1. / 60
			sim.tick(1. / 60)
			for event in sim.events:
				react(event)
			var key = sim.frame()
			history.append([key, elapsed - accumulator])
			if history.size() > 74:
				history.pop_front()
			if replay_delay >= 0:
				replay_delay -= 1. / 60
				if replay_delay < 0:
					highlight = history.duplicate()
					slow = 0.
					motes.clear()
					break
		if history.size() > 1 and slow < 0:
			apply(interpolate(history[-2][0], history[-1][0], accumulator * 60.), elapsed)
		elif history:
			apply(history.back()[0], elapsed)
	for i in 2:
		fx[i].visible = exiting <= 0
		if exiting <= 0:
			fx[i].render(bots[i], poses[i], dt * (.4 if slow >= 0 else 1.))
		else:
			for m in bots[i].limbs:
				m[5].get_meta("shadow").visible = false
	effects(dt * (.4 if slow >= 0 else 1.))
	camera(dt)
