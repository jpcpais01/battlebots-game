extends Node3D
const Forge = preload("res://forge.gd")
const Hall = preload("res://hall.gd")
const Rig = preload("res://rig.gd")
const Spec = preload("res://spec.gd")
const X = Vector3.RIGHT
const Y = Vector3.UP
const Z = Vector3.BACK
const DARK = "1a242c"
const NEON = "ffffff"
var canvas = ShaderMaterial.new()
var material = ShaderMaterial.new()
var pod = Node3D.new()
var lid
var doors = []
var lanes = []
var bloom
var clock = 0.
const DISTRICTS = [
	[preload("res://east_bank.res"),preload("res://pearl_towers.res"),preload("res://crossing.res")],
	[preload("res://east_bank_eco.res"),preload("res://pearl_towers_eco.res"),preload("res://crossing_eco.res")]
]
var city = ShaderMaterial.new()
var districts = []
var quality = -1
var train
var ferry
var turn = 0.
var follow = 0.
var previous_angle = -.34
var spool = AudioStreamPlayer.new()


func setup():
	spool.stream = preload("res://capsule.wav")
	spool.bus = "Battle mix"
	spool.volume_db = -6.
	add_child(spool)
	material.shader = preload("res://showroom.gdshader")
	material.set_shader_parameter("bay",preload("res://bay_reflection.res"))
	var sky = MeshInstance3D.new()
	sky.mesh = BoxMesh.new()
	sky.mesh.size = Vector3.ONE * 240.
	canvas.shader = preload("res://estuary.gdshader")
	canvas.set_shader_parameter("clouds", preload("res://trade_winds.png"))
	canvas.set_shader_parameter("waves", preload("res://ripples.png"))
	canvas.set_shader_parameter("reflection", preload("res://bay_reflection.res"))
	sky.material_override = canvas
	sky.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(sky)
	city.shader = preload("res://glasshouse.gdshader")
	city.set_shader_parameter("canopy", preload("res://canopy.res"))
	city.set_shader_parameter("shadow_map", preload("res://bay_shadow.res"))
	city.set_shader_parameter("clouds", preload("res://trade_winds.png"))
	city.set_shader_parameter("facade", preload("res://facade.res"))
	for i in DISTRICTS[0].size():
		var district = MeshInstance3D.new()
		districts.append(district)
		district.material_override = city
		district.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(district)
	metro()
	launch()
	airfield()
	var f = Forge.new()
	f.rod(-Y * .24, -Y * .008, 1.52, DARK, 80)
	f.rod(-Y * .44, -Y * .26, 1.85, DARK, 80)
	f.rod(-Y * .261, -Y * .244, 1.61, "879098", 80)
	f.ring(-Y * .004, 1.39, .012, NEON)
	f.ring(-Y * .005, 1.15, .009, "8a959a")
	for i in 12:
		f.ring(-Y * .003, 1.31, .015, "849198", false, false, i * TAU / 12, .45, 10)
		f.ring(-Y * .003, 1.31, .063, NEON, true, false, i * TAU / 12, .009, 2)
	# Rooftop safety glass capped by a stainless rail.
	for y in [-.55, -.49, -.07]:
		f.box(Vector3(0, y, -2.61), Vector3(24, .031, .051), DARK)
	f.box(Vector3(0, -.055, -2.61), Vector3(24, .009, .054), "afb9bb")
	for i in range(-7, 8):
		f.box(Vector3(i * 1.49, -.42, -2.61), Vector3(.028, .69, .046), "515963")
	f.finish(self, material)
	bloom = Hall.mist(self, Vector3(0, 1.23, -1.35), Color.WHITE, 4.9, 4.9)
	make_pod()
	return self


const PAD = Vector3(2.03, .18, -5.27)


func metro():
	var f = Forge.new()
	for i in 4:
		var p = X * (i-1.5) * .68
		f.box(p,Vector3(.66,.154,.14), "f6f0dc",.042)
		f.box(p+Z*.069,Vector3(.62,.064,.009), "0d2f47", .003)
		f.box(p+Z*.071-Y*.049,Vector3(.63,.021,.009), "ff6b31")
		for j in 5:
			f.box(p+Z*.075+X*(j-2)*.116,Vector3(.018,.054,.008), "719fa2")
	train = f.finish(self, material)
	train.rotation.y = .18776


# A twin-hull passenger launch in the channel between the gardens and
# the first bridge columns. Keep the whole vessel in one indexed surface.
func launch():
	var f = Forge.new()
	for side in [-1,1]:
		var keel = Z*side*.17
		f.rod(keel-X*.73,keel+X*.54,.078,"113345",8)
		f.rod(keel+X*.54,keel+X*.87+Y*.051,.078,"113345",8,false,.014)
		f.box(keel+Y*.078,Vector3(1.38,.048,.11),"c4dedf",.017)
		f.box(keel+Y*.112,Vector3(1.31,.019,.115),"cc832d")
		for i in 6:
			f.box(keel+X*(i*.153-.39)+Y*.168,Vector3(.009,.133,.008),"718490")
	f.box(Y*.1,Vector3(1.47,.062,.374),"dbe3dd",.026)
	f.box(Y*.166,Vector3(.97,.124,.335),"123450",.04)
	f.box(Y*.24,Vector3(1.03,.026,.376),"f5ede0",.011)
	f.box(Y*.26+X*.21,Vector3(.34,.057,.239),"89bcc6",.018)
	f.rod(Y*.23-X*.28,Y*.375-X*.32,.019,"dfe9eb",6)
	f.box(Y*.375-X*.32,Vector3(.092,.014,.028),"fcbd77",0.,Vector3.ZERO,1,true)
	ferry = f.finish(self, material)



func airfield():
	var f = Forge.new()
	# Cantilevered deck over a stepped glass elevator core.
	# Glazed shaft below the platform is baked with the waterfront.
	for s in [-1, 1]:
		f.rod(
			PAD + Vector3(s * .29, -.47, .27),
			PAD + Vector3(s * .479, -.062, .17),
			.021,
			"a9b5b8",
			6
		)
	f.rod(PAD - Y * .16, PAD - Y * .042, .367, DARK, 24, false, .546)
	f.rod(PAD - Y * .063, PAD - Y * .043, .532, "e2b87d", 24, true)
	f.rod(PAD - Y * .043, PAD, .553, "3c505c", 32)
	f.ring(PAD + Y * .002, .369, .013, "d5c7a2", false)
	for i in 12:
		f.ring(PAD + Y * .003, .51, .018, "ffc482", true, false, i * TAU / 12, .133, 3)
		f.rod(
			PAD + Vector3(.514 * cos(i * TAU / 12), 0, .514 * sin(i * TAU / 12)),
			PAD + Vector3(.514 * cos(i * TAU / 12), .026, .514 * sin(i * TAU / 12)),
			.01,
			"ffd089",
			5,
			true
		)
	f.finish(self, material)
	# Shared streamlined air taxi. Short nacelles and navigation lights
	# make the silhouette readable at its projected width of 15–70 px.
	f = Forge.new()
	f.box(Vector3.ZERO, Vector3(.51, .092, .146), "b7c1c6", .036)
	f.box(Vector3(.021, .055, 0), Vector3(.314, .061, .123), "152533", .026, Z * -.04)
	for s in [-1, 1]:
		var pod_pos = Z * s * .097
		f.box(pod_pos, Vector3(.358, .04, .068), DARK, .012)
		f.box(pod_pos - X * .19 + Y * .052, Vector3(.068, .137, .018), "99a2aa", 0., Z * .45)
		f.box(pod_pos + X * .208, Vector3(.089, .022, .028), "edfeff", 0., Vector3.ZERO, 1., true)
		f.box(pod_pos - X * .206, Vector3(.044, .018, .026), "ff6638", 0., Vector3.ZERO, 1., true)
		for j in [-1, 1]:
			var nacelle = X * j * .129 + pod_pos
			f.rod(nacelle - Y * .059, nacelle + Y * .019, .054, "47505c", 8)
			f.rod(nacelle - Y * .061, nacelle - Y * .055, .045, "9cc8da", 8, true)
	var taxi = f.finish(self, material)
	lanes.append(taxi)
	for i in range(1, 5):
		var distant = taxi.duplicate()
		add_child(distant)
		lanes.append(distant)


func traffic(eco):
	var rail = fposmod(clock * 2.67 + 13.95, 40.) - 20.
	train.position = Vector3(rail,-1.853,-14.5-.19*rail)
	# Keep the wake on the hull, even while the camera orbits.
	ferry.visible = !eco
	var x = fposmod(clock*1.34+20.4,32.)-16.
	ferry.position = Vector3(x,-3.298+.008*sin(clock*2.47),-10.6-.19*x)
	ferry.rotation = Vector3(0.,.18776,.009*sin(clock*2.06))
	canvas.set_shader_parameter("launch",ferry.position.x if !eco else 60.)
	var phase = fposmod(clock, 28.)
	var approach = 1. - smoothstep(0., 8., phase)
	var depart = smoothstep(13., 24., phase)
	var taxi = lanes[0]
	taxi.visible = phase < 24.
	material.set_shader_parameter(
		"landing", Vector4(PAD.x, PAD.y, PAD.z, 1. - smoothstep(0., .14, approach + depart))
	)
	# Bleed off forward speed before settling onto the nacelles.
	taxi.position = (
		PAD
		+ Vector3(
			-11. * approach * approach + 11. * depart * depart,
			.061 + 2.72 * approach + 3.46 * depart,
			-4. * approach - 4. * depart
		)
	)
	taxi.rotation = Vector3(0., .31 * (approach - depart), .091 * (depart - approach))
	for i in range(1, lanes.size()):
		var car = lanes[i]
		car.visible = !eco or i <= 2
		if !car.visible:
			continue
		var dir = 1. if i % 2 else -1.
		var t = fposmod(clock * (.83 + .18 * i) + i * 7., 29.) - 14.5
		car.position = Vector3(dir * t, .57 + .86 * i + .073 * t, -8. - .98 * i)
		car.scale = Vector3.ONE * (.45 if i % 2 else .67)
		car.rotation = Vector3(0, 0 if i % 2 else PI, .072)


func make_pod():
	add_child(pod)
	var f = Forge.new()
	# One armored door is shared eight times. The clamps follow the doors.
	f.box(Vector3(0, 1.335, 0), Vector3(.867, 2.61, .12), DARK, .048)
	f.box(Vector3(0, 1.37, .077), Vector3(.756, 2.14, .097), "929a9d", .045)
	f.box(Vector3(0, 1.33, .137), Vector3(.648, 1.96, .041), "313b40", .019)
	for s in [-1, 1]:
		f.box(
			Vector3(.389 * s, 1.34, .088), Vector3(.006, 2.33, .023), NEON, 0, Vector3.ZERO, 1, true
		)
		for y in [.27, 2.4]:
			f.box(Vector3(.26 * s, y, .131), Vector3(.245, .224, .151), "454f56", .04)
			f.rod(Vector3(.26 * s, y, .203), Vector3(.26 * s, y, .226), .064, "091025", 6)
			f.rod(Vector3(.26 * s, y, .227), Vector3(.26 * s, y, .232), .026, "b69b76", 6)
	for j in 6:
		f.box(Vector3(0, .61 + j * .061, .169), Vector3(.428 - .043 * j, .022, .021), "20262b")
		f.box(
			Vector3(0, 1.91 + j * .061, .169),
			Vector3(.224 + .038 * j, .019, .02),
			"192125",
			0,
			Vector3.ZERO,
			1,
			true
		)
	var c = Vector3(0, 1.36, .166)
	# Flush combination lock. Expose a narrow lit index along the cam.
	f.rod(c, c + Z * .031, .29, "758087", 24)
	f.rod(c + Z * .032, c + Z * .044, .263, DARK, 24)
	f.ring(c + Z * .045, .223, .009, NEON, true, true, .29, 2.55, 24)
	f.rod(c + Z * .044, c + Z * .058, .187, "8a9395", 12)
	f.box(c + Z * .059, Vector3(.244, .061, .026), DARK, .009)
	f.box(c + Z * .074, Vector3(.134, .012, .01), NEON, 0., Vector3.ZERO, 1, true)
	var leaf = f.finish(pod, material)
	doors.append(leaf)
	for i in range(1, 8):
		var door = leaf.duplicate()
		pod.add_child(door)
		doors.append(door)
	f = Forge.new()
	f.rod(Y * 2.634, Y * 2.798, 1.24, DARK, 8, false, 1.08)
	f.rod(Y * 2.605, Y * 2.641, 1.19, NEON, 8, true)
	f.rod(Y * 2.799, Y * 2.865, .83, "899290", 8)
	lid = f.finish(pod, material)


func update(game, dt):
	var level = int(game.scale_3d < 1.)
	if level != quality:
		quality = level
		for i in districts.size():
			districts[i].mesh = DISTRICTS[level][i]
	clock += dt
	canvas.set_shader_parameter("time", 0. if game.scale_3d < 1. else clock)
	var book = game.skins
	var t = book.SHOW - book.reveal if book.reveal > 0. else -1.
	var opening = t >= 0.
	var sealed = book.confirming or opening
	var focus = book.last_pull > 0 or sealed
	var hue = (
		Color("cbdadb")
		if book.confirming or (opening and t < .86)
		else (
			book.HUES[book.RARITY[book.selected]]
			if focus
			else Color(book.INKS[book.selected]) if book.selected else Color("c8d1cf")
		)
	)
	var split = smoothstep(book.OPEN, book.OPEN + .68, t)
	var pulse = smoothstep(.71, book.OPEN, t) * (1. - smoothstep(book.OPEN, 2.52, t))
	var hero = game.hero
	var cam = game.cam
	var lift = smoothstep(1.54, 2.64, t) if opening else 1.
	var closeup = smoothstep(.14, 1.37, t) - smoothstep(1.37, 2.28, t)
	pod.visible = sealed and split < 1.
	hero.visible = !book.confirming and (!opening or t >= 1.52)
	hero.position.y = 0.
	if opening:
		hero.rotation.y = game.rotation_target - 2.37 * (1. - smoothstep(1.56, 3.27, t))
	else:
		hero.rotation.y = lerp_angle(hero.rotation.y, game.rotation_target, minf(1., dt * 11.))
	if opening and hero.visible:
		hero.pose(entrance(hero.parts, game.time, t), game.time)
	else:
		hero.pose({}, game.time)
	if pod.visible:
		pod.rotation.y = (
			.18 + clock * .12
			if book.confirming
			else .18 + clock * .12 + TAU * smoothstep(.06, 1.43, t)
		)
		lid.position.y = 3. * smoothstep(1.32, 1.84, t)
		for i in 8:
			var blade = doors[i]
			var axis = Basis(Y, TAU * i / 8.)
			blade.transform = Transform3D(
				axis * Basis(Vector3.RIGHT, split * 1.43),
				axis * Z * (1.051 + split * .93) - Y * split * 1.26
			)
	material.set_shader_parameter(
		"accent", Vector3(hue.r, hue.g, hue.b).lerp(Vector3(.87, .91, .92), .57 if !focus else .14)
	)
	material.set_shader_parameter("pulse", pulse)
	bloom.modulate = Color(hue, .064 + pulse * .32)
	traffic(game.scale_3d < 1.)
	var offset = (1. - smoothstep(0., .61, t)) if sealed else 0.
	var fit = lerpf(game.garage_fit, 1.16, 1. - lift)
	var pan = 1.34 * offset
	cam.fov = 32.
	# Follow the turn of the inspection stand with a small camera arc.
	# Let the city coast back into frame when the player releases the bot.
	var delta = angle_difference(previous_angle, game.rotation_target)
	previous_angle = game.rotation_target
	turn = clampf(turn * exp(-dt*1.42) + (0. if sealed or dt <= 0. else delta*.11), -.245, .245)
	follow = lerpf(follow,turn,1.-exp(-dt*9.))
	var arc = .095*sin(clock*.33) + follow + .148*closeup
	var radius = 6.42 * fit - closeup * 1.38
	cam.position = Vector3(pan + radius*sin(arc), 1.85 + closeup*.62, radius*cos(arc))
	cam.look_at(Vector3(pan, 1.38 * fit + .03 * closeup, 0))


# Unfold from a low crouch. The platform and both feet stay fixed while
# the hips, shoulders and sensor head settle at different times.
func entrance(kit, time, t):
	var pose = Rig.solve(kit, {}, time)
	var crouch = 1. - smoothstep(1.71, 2.52, t)
	var guard = 1. - smoothstep(2.42, 3.28, t)
	var lower = .4 * crouch + .049 * (smoothstep(2.44, 2.63, t) - smoothstep(2.63, 3.01, t))
	pose.hip.origin.y -= lower
	pose.chest.basis = Basis(Vector3.RIGHT, crouch * .49) * pose.chest.basis
	pose.head.basis = (
		Basis(Vector3.RIGHT, .29 * (1. - smoothstep(1.92, 2.42, t)) - .21 * crouch)
		* pose.head.basis
	)
	for i in 2:
		var s = 2 * i - 1
		var k = i * 8
		var shoulder = (
			pose.hip * pose.chest * Vector3(Spec.span[kit[1]] * s, Spec.socket_y[kit[1]], 0)
		)
		var upper = pose[k + 1] - pose[k]
		var fore = pose[k + 2] - pose[k + 1]
		var spread = Basis(Vector3.RIGHT, -guard * (.91 if i else .56))
		var raise = Basis(Vector3.RIGHT, -guard * (1.15 if i else .94))
		pose[k] = shoulder
		pose[k + 1] = shoulder + spread * upper
		pose[k + 2] = pose[k + 1] + raise * fore
		pose[k + 3] = (raise * Basis.from_euler(pose[k + 3])).get_euler()
		pose[k + 4].y -= lower
		pose[k + 5] = Rig.joint(
			pose[k + 4], pose[k + 6], Vector3(.273 * s, 0, 1), .595 * Spec.leg_scale[kit[5]]
		)
	return pose
