extends "res://island.gd"
# All choreography is in the seated bot's local metres. The chair and the
# camera travel with its height, while the island remains in world space.
const Rig = preload("res://rig.gd")
const Spec = preload("res://spec.gd")
const END = 4.65
const PICKUP = 2.32
const FACE = 3.42
var phone
var display
var drink
var shades
var sip = 0.
var actor
var indoor_finish: ShaderMaterial
var pulse
var ringtone = AudioStreamPlayer.new()
var clock = 0.


func setup():
	build()
	glasses()
	coconut()
	handset()
	ringtone.stream = preload("res://summons.wav")
	ringtone.volume_db = -12.
	add_child(ringtone)
	return self


# A swept brow with two convex, separately rimmed aviator lenses.
# Fan normals follow the lens curvature through the flip onto the forehead.
func lens_vertex(lens, pivot, p):
	var curve = .058 - 1.57 * p.length_squared()
	lens.st.set_normal(pivot.basis * Vector3(p.x*3.14,p.y*3.14,1.).normalized())
	lens.st.add_vertex(pivot * (p + Z*curve))
	lens.vertices += 1


func glasses():
	var frame = Forge.new()
	var lens = Forge.new()
	const STEPS = 44
	const GOLD = "edb563"
	for s in [-1, 1]:
		var pivot = Transform3D(Basis(Y, .167 * s), X * .11 * s)
		frame.trans = pivot
		var outline = []
		for i in STEPS:
			var a = TAU*i/STEPS
			var x = signf(cos(a))*pow(absf(cos(a)),.79)
			var y = signf(sin(a))*pow(absf(sin(a)),.79)
			var p = Vector3(s*.096*x*(.94+.156*y),.071*y-.009-.008*x*(1.-y),0)
			outline.append(p)
		for i in STEPS:
			var a = outline[i-1]
			var b = outline[i]
			var start = a + Z*(.058-1.57*a.length_squared())
			var end = b + Z*(.058-1.57*b.length_squared())
			frame.rod(start-Z*.007,end-Z*.007,.009,"141622",6)
			frame.rod(start+Z*.001,end+Z*.001,.0035,GOLD,6)
			for p in [Vector3.ZERO,a,b]:
				lens_vertex(lens,pivot,p)
		frame.box(Vector3(s*.101,.039,.022),Vector3(.034,.028,.031),GOLD,.006)
		frame.box(Vector3(s*.111,.041,-.131),Vector3(.024,.031,.331),"121827",.009,Y*-.16*s)
		frame.box(Vector3(s*.106,.04,.04),Vector3(.015,.006,.003),"fff2d6",.001)
		frame.rod(Vector3(s*.103,.051,.035),Vector3(-s*.104,.074,.042),.009,"100f1a",8)
		frame.rod(Vector3(s*.103,.058,.04),Vector3(-s*.104,.081,.047),.0035,GOLD,6)
	frame.trans = Transform3D.IDENTITY
	frame.rod(Vector3(-.028,.002,.048),Vector3(.028,.002,.048),.007,GOLD,10)
	frame.box(Vector3(0,.073,.06),Vector3(.044,.018,.02),"121724",.005)
	shades = frame.finish(seat, matte)
	lens.finish(shades, mirror)


func coconut():
	var f = Forge.new()
	# The husk has three soft ridges, a flatter foot and a rough cut rim.
	var profile = [[-.156,.067],[-.142,.1],[-.115,.13],[-.076,.155],
			[-.026,.167],[.027,.165],[.081,.15],[.114,.131],[.127,.116]]
	var last = []
	for row in profile:
		var band = []
		for i in 36:
			var a = TAU*i/36.
			var size = row[1]*(1.+.026*cos(3.*a)+.012*sin(11.*a+row[0]*2.))
			var p = Z.rotated(Y,a)*size+Y*(row[0]+.003*sin(a*7.+row[0]))
			band.append(p)
		f.paint(Color(.52,.26,.12,.45))
		for i in 36:
			if last:
				f.quad(last[i-1],last[i],band[i],band[i-1])
			else:
				f.tri(-Y*.156,band[i],band[i-1])
		last = band
	# Chipped ivory flesh around a recessed pool of juice.
	for i in 36:
		var a = Z.rotated(Y,TAU*(i-1)/36.)*.076+Y*.136
		var b = Z.rotated(Y,TAU*i/36.)*.076+Y*.136
		f.paint("fff2d0")
		f.quad(last[i-1],last[i],b,a)
		f.paint("e1b979")
		f.quad(a,b,b-Y*.015,a-Y*.015)
	f.rod(Y*.119,Y*.123,.077,"dd9832",32)
	var a = Y * .121
	var b = Y * .278 - X * .019
	var c = Y * .34 - Z * .164 + X * .028
	f.rod(a, b, .012, "faf2da")
	f.rod(b, c, .012, "faf2da")
	for i in 6:
		f.rod(a.lerp(b, i / 6.), a.lerp(b, (i + .4) / 6.), .0126, "e33735")
	for i in 5:
		f.rod(b.lerp(c,i/5.),b.lerp(c,(i+.33)/5.),.0126,"e33735")
	# Scalloped paper parasol with curved panels and bamboo ribs.
	var tip = Vector3(-.171, .327, .06)
	f.rod(Vector3(-.068, .13, .021), tip, .004, "fff1c8")
	var canopy = Basis(Z,.32)*Basis(X,.19)
	var prev = Vector3.ZERO
	var inner = Vector3.ZERO
	for i in 41:
		var r = X.rotated(Y,TAU*i/40.)
		var fold = sin(PI*(i%4)/4.)
		var next = tip + canopy*(r*(.131-.006*fold)-Y*(.083-.015*fold))
		var mid = tip + canopy*(r*.072-Y*(.029-.009*fold))
		if i:
			f.paint("f44125" if ((i-1)/4)%2 else "ffa82c")
			f.tri(tip,inner,mid)
			f.quad(inner,mid,next,prev)
			f.rod(prev,next,.002,"fff0b4",4)
		if i%4==0:
			f.rod(tip,mid,.0018,"ffe49c",4)
			f.rod(mid,next,.0018,"ffe49c",4)
		prev = next
		inner = mid
	f.rod(tip,tip+canopy*Y*.016,.007,"ffeaae",8)
	var lime = Vector3(.075,.149,.106)
	f.rod(lime-Z*.029,lime,.064,"6eaf09",28)
	f.rod(lime,lime+Z*.002,.058,"f7f6ac",28)
	lime += Z*.003
	for i in 9:
		f.paint(["d3eb59","afcf32","c7e144"][i%3])
		for j in 4:
			var v = X.rotated(Z,TAU*(i+.034+.23*j)/9.)
			var w = v.rotated(Z,TAU*.23/9.)
			f.quad(lime+v*.007,lime+w*.007,lime+w*.053,lime+v*.053)
	drink = f.finish(seat, matte)


func handset():
	var f = Forge.new()
	f.box(Vector3.ZERO, Vector3(.191, .361, .042), "121925", .019)
	f.box(Z * .006, Vector3(.194, .364, .019), "ffa453", .008)
	for x in [-1, 1]:
		f.box(Vector3(x * .097, .061, .002), Vector3(.006, .061, .011), "45536c", .002)
	f.box(Z * .017, Vector3(.189, .358, .014), "080e1a", .006)
	f.box(Vector3(-.043, .11, -.023), Vector3(.082, .109, .024), "172637", .01)
	for i in 2:
		f.rod(
			Vector3(-.043, .088 + i * .045, -.032),
			Vector3(-.043, .088 + i * .045, -.041),
			.019,
			"050918",
			12
		)
	f.box(Vector3(0, .157, .025), Vector3(.049, .009, .002), "414650")
	for i in 3:
		f.box(Vector3((i - 1) * .025, -.03, -.022), Vector3(.013, .052, .003), "ff712b", 0, Z * .32)
	var glass = matte.duplicate()
	glass.set_shader_parameter("handset", true)
	phone = f.finish(seat, glass)
	f = Forge.new()
	f.box(Z * .026, Vector3(.17, .302, .003), "092033", .001, Vector3.ZERO, 1., true)
	f.rod(Vector3(0, -.093, .027), Vector3(0, -.093, .029), .032, "24e6a1", 24, true)
	for i in 2:
		var p = Vector3(-.014 + .014 * i, -.096 - .01 * i, .031)
		f.rod(p, p + Vector3(.014, -.01 + .028 * i, 0), .003, "073342", 5, true)
	for i in 3:
		f.box(
			Vector3((i - 1) * .025, .105, .029),
			Vector3(.014, .036, .003),
			"ff5e26",
			0,
			Z * -.32,
			1.,
			true
		)
	display = f.finish(phone, glass)
	f = Forge.new()
	f.ring(Vector3.ZERO, .037, .002, "54fff6", true, true, 0., TAU, 32)
	pulse = f.finish(display, matte)
	pulse.position = Vector3(0, -.093, .03)
	for i in 2:
		var label = Label3D.new()
		label.font = preload("res://pitlane.ttf")
		label.text = ["BATTLE", "INCOMING"][i]
		label.font_size = 68
		label.pixel_size = [.00052, .00028][i]
		label.modulate = Color.WHITE if !i else Color("85e8ff")
		label.outline_size = 0
		label.position = Vector3(0, .028 - i * .044, .031)
		label.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		display.add_child(label)


func enter(hero):
	actor = hero
	grove.mesh = preload("res://grove.res") if hero.fine else preload("res://grove_eco.res")
	# Keep the arena lookup on the shared material, even if the player
	# changes skins, rebuilds the preview or leaves during the cutscene.
	indoor_finish = hero.finish_material
	var outdoor = indoor_finish.duplicate()
	outdoor.set_shader_parameter("studio", preload("res://sunroom.png"))
	hero.replace_finish(outdoor)
	seat.scale = Vector3.ONE * actor.scale.x
	coast.set_shader_parameter("chair_scale", actor.scale.x)
	actor.reparent(seat, false)
	actor.transform = Transform3D.IDENTITY
	visible = true


func leave(garage):
	ringtone.stop()
	if is_instance_valid(actor):
		actor.replace_finish(indoor_finish)
		indoor_finish = null
		actor.reparent(garage, false)
		actor.transform = Transform3D(Basis.IDENTITY.scaled(seat.scale), Vector3.ZERO)
		actor.pose({}, clock)
	actor = null
	visible = false


func cue():
	ringtone.play()


func pose(cam, elapsed, dt):
	clock += dt
	var t = maxf(0., elapsed)
	var kit = actor.parts
	var lift = smoothstep(PICKUP, 3.32, t)
	var reach = smoothstep(1.63, PICKUP, t)
	var sit = smoothstep(1.4, 2.38, t) * .56 + smoothstep(2.56, 3.56, t) * .44
	var look = smoothstep(.14, .66, t) - smoothstep(2.53, 3.52, t)
	var nod = smoothstep(3.55, 3.83, t) - smoothstep(3.83, 4.14, t)
	if elapsed < 0.:
		sip = smoothstep(-.4, .74, cos(clock * 1.14))
	var sipping = sip * (1. - smoothstep(.05, .81, t))
	var breath = sin(clock * 1.92)
	var body = kit[1]
	var hip = Transform3D(Basis(X, -.59 + .42 * sit), Vector3(0, .614, 0))
	var chest = Transform3D(
		Basis.from_euler(Vector3(.04 + .17 * sit + .012 * breath, .2 * look, -.11 * look)), Y * .37
	)
	var skull = Transform3D(
		Basis.from_euler(
			Vector3(
				.47 - .41 * sit + .165 * look + .177 * nod + .057 * sipping,
				.36 + .44 * look - .43 * sit + .055 * sin(clock * .89),
				.06 - .1 * sipping
			)
		),
		Vector3(0, Spec.neck[body], [.064, .037, .086, .013, 0., .062, .051][body])
	)
	var torso = hip * chest
	var head = torso * skull
	var frame = {
		"hip": hip,
		"chest": chest,
		"head": skull,
		"twist": .12 * look,
		"lean": -.05 * look,
		"ram": 0.,
		"side": 1,
		"charge": nod,
		"brace": 0.
	}
	var front = [.25, .285, .258, .21, 0., .253, .248][kit[0]]
	var flip = smoothstep(3.86, 4.14, t)
	shades.transform = (
		head
		* Transform3D(Basis(X, -.64 * flip), Vector3(0, .056 + .142 * flip, front - .066 * flip))
	)
	var straw = Vector3(.028, .34, -.164)
	var mouth = head * Vector3(-.016, -.063, front + .012)
	var cup = Vector3(-.432, 1.08 + breath * .017, .319).lerp(mouth - straw, sipping)
	var pickup = PHONE - X * .18 + Y * .065
	var rest = Vector3(.572, .798, .316)
	var gap = [.17, .155, .224, .16, .183, .186, .163][kit[4]]
	var ear = head.origin + X * [.246, .234, .26, .255, 0., .243, .236][kit[0]] + Y * .028 + Z * .102
	var grip = rest.lerp(pickup, reach) + Y * .125 * sin(reach * PI)
	grip = grip.lerp(ear + X * gap - Z * .056, lift) + Vector3(.1, .085, .282) * sin(lift * PI)
	for j in 2:
		var s = 2 * j - 1
		var k = j * 8
		var shoulder = torso * Vector3(s * Spec.span[body], Spec.socket_y[body], 0)
		var length1 = .499 * Spec.arm_scale[kit[3]]
		var wrist = grip if j else cup - X * .025 - Y * .178
		wrist = shoulder + (wrist - shoulder).limit_length(length1 * 1.992)
		var elbow = Rig.joint(shoulder, wrist, Vector3(s * .54, -1., -.51), length1)
		frame[k] = shoulder
		frame[k + 1] = elbow
		frame[k + 2] = wrist
		frame[k + 3] = Rig.seat_wrist(
			elbow, wrist, Vector3(-1.32 if !j else -.1 - 1.23 * lift, -s * .36, 0), .46
		)
		if !j:
			drink.position = wrist + X * .025 + Y * .178
		var joint = hip * Vector3(s * .166, 0, 0)
		var length2 = .595 * Spec.leg_scale[kit[5]]
		var foot = Vector3(.244 * s, .595, .0) + Z * length2 * (1.88 + .06 * s)
		frame[k + 4] = joint
		frame[k + 5] = Rig.joint(joint, foot, Vector3(.2 * s, 1, 0), length2)
		frame[k + 6] = foot
		frame[k + 7] = Vector3(-1.12 - .06 * s, .18 * s, .17 * s + .045 * breath)
	actor.pose(frame, clock)
	var buzz = sin(86 * t) * (1. - smoothstep(1.23, 1.55, t))
	display.visible = t > .12 and t < 3.12
	if display.visible:
		phone.material_override.set_shader_parameter("ring_time", t)
	pulse.scale = Vector3.ONE * (1.17 + .16 * sin(t * 16.))
	furnishings.set_shader_parameter("raised", lift)
	furnishings.set_shader_parameter("upright", sit)
	var on_books = Transform3D(
		Basis.from_euler(Vector3(-PI * .5, .13 + .019 * buzz, 0)), PHONE + X * .0035 * buzz
	)
	var in_hand = Transform3D(
		head.basis * Basis(Y, -1.92) * Basis(X, .19), frame[10] - X * gap + Z * .056
	)
	phone.transform = on_books.interpolate_with(in_hand, lift)
	phone.position = (
		frame[10] + (PHONE - pickup).lerp(-X * gap + Z * .056, lift)
		if t >= PICKUP
		else on_books.origin
	)
	shoot(cam, t, head.origin, frame[10])
	drift(clock)


func shoot(cam, t, face, hand):
	var target = Vector3(-.58, .975, 0)
	var eye = Vector3(.05 + .095 * sin(clock * .35), 1.45, 4.25)
	var fov = 35.5
	if t >= .69 and t < 1.78:
		# Cut in on the call, pushing over the edge of the books.
		var u = smoothstep(.69, 1.86, t)
		eye = seat.transform * (PHONE + Vector3(.055, .638, .394) * (1.13 - .19 * u))
		target = seat.transform * PHONE
		fov = 39.
	elif t >= 1.78 and t < FACE:
		var u = smoothstep(1.78, FACE, t)
		eye = seat.transform * Vector3(1.79 - .99 * u, 1.53 + .25 * u, 1.39 + .32 * u)
		target = seat.transform * (face.lerp(hand, .49) - Y * .053)
		fov = 46. - u * 5.
	elif t >= FACE:
		var u = smoothstep(FACE, END, t)
		eye = seat.transform * (face + Vector3(.235 - .214 * u, .029 - .189 * u, 1.88 - .18 * u))
		target = seat.transform * (face + Vector3(.074, -.105, 0))
		fov = 37.
	else:
		var u = smoothstep(0., .77, t)
		eye.z -= .44 * u
		target = target.lerp(seat.transform * face, .4 * u)
	cam.fov = fov
	cam.position = eye
	cam.look_at(target, Y)
