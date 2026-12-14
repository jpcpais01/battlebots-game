extends Node3D
# Pip is a broadcast spectator. No collision body or fight RNG.
const Forge = preload("res://forge.gd")
const WHITE = "e1ece9"
const DARK = "101927"
const STEEL = "9caebb"
const ORANGE = "ff6217"
const MINT = "32fff0"
const X = Vector3.RIGHT
const Y = Vector3.UP
const Z = Vector3.BACK
var visor = ShaderMaterial.new()
var fans = []
var sight = Vector3.ZERO
var flight = Vector3(0, 2.4, -2.36)
var velocity = Vector3.ZERO
var flinch = 0.
var checking = 0.
var watch = 0.
var bank = 0.
var fine: bool


func _init(detailed := true):
	fine = detailed
	var f = Forge.new(-1, fine)
	# Porcelain helmet, dark rubber seal and a floating glass display.
	f.fairing(
		[
			[-.149, .139, .125, 0, -.013],
			[-.117, .232, .194, 0, -.015],
			[-.039, .271, .217, 0, 0],
			[.062, .269, .211, 0, -.006],
			[.136, .211, .176, 0, -.029],
			[.167, .106, .107, 0, -.032],
			[.174, .025, .023, 0, -.032]
		],
		WHITE,
		20
	)
	f.fairing(
		[
			[-.123, .133, .084, 0, .138],
			[-.098, .214, .108, 0, .133],
			[-.052, .246, .136, 0, .119],
			[.051, .245, .134, 0, .118],
			[.103, .208, .112, 0, .131],
			[.124, .129, .072, 0, .123]
		],
		DARK,
		20
	)
	# Recess the amber beacon in a short, dark housing.
	f.box(Vector3(-.072, .165, -.043), Vector3(.126, .048, .093), DARK, .014)
	f.box(Vector3(-.072, .192, -.043), Vector3(.09, .021, .055), ORANGE, .008)
	f.box(Vector3(-.072, .191, -.014), Vector3(.066, .01, .005), "ffcc50", 0., Vector3.ZERO, 1., true)
	# Referee uniform and a tiny whistle hanging at the collar.
	f.rod(-Y * .145, -Y * .274, .148, DARK, 16, false, .104)
	for i in 8:
		f.trans = Transform3D(Basis(Y, TAU * i / 8.), Vector3.ZERO)
		f.box(Vector3(0, -.208, .125), Vector3(.051, .125, .02), WHITE, .006, Vector3(-.32, 0, 0), 1.2)
	f.trans = Transform3D.IDENTITY
	f.rod(-Y * .132, -Y * .161, .157, ORANGE, 16)
	f.rod(-Y * .266, -Y * .288, .094, STEEL, 12)
	f.rod(-Y * .284, -Y * .302, .078, MINT, 12, true)
	for s in [-1, 1]:
		f.rod(Vector3(.074 * s, -.151, .146), Vector3(.012 * s, -.196, .177), .009, DARK, 6)
		f.rod(X * .237 * s, X * .291 * s, .074, DARK, 12)
		f.rod(X * .257 * s, X * .283 * s, .079, ORANGE, 12)
		f.rod(X * .284 * s, X * .301 * s, .045, STEEL, 10)
	var whistle = Vector3(.003, -.211, .177)
	f.rod(whistle, whistle + Z * .038, .036, ORANGE, 12)
	f.rod(whistle + Z * .037, whistle + Z * .04, .013, DARK, 8)
	f.box(whistle + Vector3(.043, .017, .02), Vector3(.063, .031, .034), ORANGE, .006)
	f.finish(self)
	visor.shader = preload("res://pip_face.gdshader")
	f = Forge.new(-1, fine)
	f.fairing(
		[
			[-.106, .138, .071, 0, .162],
			[-.091, .192, .086, 0, .164],
			[-.051, .225, .119, 0, .153],
			[.039, .226, .122, 0, .151],
			[.085, .196, .093, 0, .161],
			[.105, .142, .074, 0, .159]
		],
		DARK,
		20
	)
	f.finish(self, visor)
	for s in [-1, 1]:
		make_fan(s)


func make_fan(side):
	var f = Forge.new(-1, fine)
	f.rod(-X * .129 * side, Vector3.ZERO, .028, STEEL, 8)
	f.rod(Y * .033, -Y * .047, .119, DARK, 14, false, .09)
	f.rod(Y * .051, -Y * .009, .128, WHITE, 14, false, .118)
	f.rod(Y * .055, Y * .04, .103, DARK, 14)
	f.ring(Y * .056, .071, .012, MINT, true, false, 0, TAU, 16)
	f.rod(Y * .053, Y * .075, .043, ORANGE, 10, false, .027)
	f.rod(-Y * .033, -Y * .055, .099, ORANGE, 14, false, .09)
	f.rod(-Y * .055, -Y * .079, .073, DARK, 12, false, .063)
	f.rod(-Y * .079, -Y * .113, .058, MINT, 12, true, .029)
	f.rod(-Y * .112, -Y * .146, .027, "e1ffff", 8, true, .004)
	if fine:
		for k in 8:
			var angle = TAU * k / 8.
			f.box(Vector3(.058 * sin(angle), .058, .058 * cos(angle)),
				Vector3(.01, .008, .062), STEEL, 0., Y * (angle + .39))
	# Swept, orange-tipped winglets.
	f.fairing(
		[
			[.023, .033, .064, .091 * side, -.04],
			[.095, .035, .042, .125 * side, -.086],
			[.152, .014, .022, .163 * side, -.145]
		],
		ORANGE,
		8
	)
	var pod = f.finish(self)
	pod.position = Vector3(.381 * side, -.023, 0)
	fans.append(pod)


# Keep the entire patrol on the far side of the line between fighters.
# Integrate once per simulation tick and record the result for slow motion.
func advance(sim, camera_height: float):
	var left = sim.team.focus[0] if sim.team else 0
	var right_id = sim.team.focus[1] if sim.team else 1
	if sim.team and sim.count:
		if sim.count.target % 2:
			right_id = sim.count.target
		else:
			left = sim.count.target
	var a = sim.fighters[left]
	var b = sim.fighters[right_id]
	var right = (b.pos - a.pos).slide(Y).normalized()
	var back = right.cross(Y)
	var center = (a.pos + b.pos) * .5
	var t = sim.clock
	var phase = sin(t * .91 + .23 * sin(1.87 * t))
	phase *= 1.41 - .41 * phase * phase
	var dt = 1. / 60.
	var inspect = clampf(maxf(a.down, b.down), 0., 1.)
	checking = move_toward(checking, inspect, dt * 2.7)
	flinch = move_toward(flinch, 0., dt * 2.8)
	for event in sim.events:
		if event[0] == "hit":
			watch = (event[1] % 2) * 2. - 1.
			if event[4] > 11. or event[5]:
				flinch = 1.
	watch = lerpf(watch, sin(t * 3.1), dt * 2.4)
	# Cross over the helmets and descend outside the shoulder line. Lead
	# the lift into a turn so the fans are already clear on the way back.
	# During a count, approach from beyond the fallen bot's boots.
	var span = a.pos.distance_to(b.pos) * .5
	var lane = minf(3.35, span + 1.94)
	var check_side = -1. if a.down > b.down else 1.
	var side = lerpf(phase * 3.3, check_side * lane, checking)
	var depth = 2.36 - 1.25 * phase * phase + flinch * .34
	# Leave the vertical lane open from ignition through touchdown.
	# Hold the nearer outside lane until the pair returns to the deck.
	if sim.sky and (a.sky.fly or b.sky.fly) and !sim.count:
		var outer = -1. if (flight - center).dot(right) < 0. else 1.
		side = outer * minf(span + 2.45, 5.85)
		depth = 1.54
	var target = center + right * side - back * depth
	var lateral = (flight - center).dot(right)
	var lead = lateral + velocity.dot(right) * .32
	var clear = maxf(0., minf(absf(lateral), lead * signf(lateral)))
	var dip = smoothstep(span + 1.05, span + 1.92, clear)
	# High broadcast shots see more of the far lane above the fighters.
	# Adjust the flight target, never the recorded position on playback.
	var cruise = 3.04 + (maxf(a.height, b.height) - 1.) * 1.36
	cruise -= (camera_height - 1.6) * .27 + .16 * checking
	target.y = lerpf(cruise, 1.64 - .37 * checking, dip) + .086 * sin(t * 3.67) + .07 * flinch
	if sim.team:
		# Stay overhead when additional fighters enter Pip's path.
		for bot in sim.fighters:
			if flight.slide(Y).distance_squared_to(bot.pos) < 3.24 or target.slide(Y).distance_squared_to(bot.pos) < 3.24:
				target.y = maxf(target.y, 3.06)
	velocity += ((target - flight) * 49. - velocity * 13.) * dt
	flight += velocity.limit_length(5.1) * dt
	# Rapid changes of position can sweep the camera axis across the patrol.
	# Keep clear of the active striking area and the fence.
	var clearance = (flight - center).dot(back)
	if !sim.team and clearance > -.97:
		flight -= back * (clearance + .97)
	var horizontal = flight.slide(Y)
	flight += horizontal.limit_length(sim.fence_radius - .62) - horizontal
	bank = lerpf(bank, clampf(-velocity.dot(right) * .082, -.32, .32), dt * 8.)
	if sim.team:
		# Smooth the look direction across changes of subject. Keep the
		# exact gaze in the snapshot so replays don't follow live targets.
		var look = (center - flight).slide(Y).normalized()
		sight = sight.lerp(look, dt * 7.)
	var pulse = 0.
	if sim.count and sim.count.number > 0:
		var age = sim.count.elapsed - sim.count.number
		pulse = 1. - smoothstep(.04, .42, age)
	return [flight, bank, watch, flinch, checking, pulse, sight]


func animate(t, roll, gaze, hit, inspect, grin, tilt, pulse = 0.):
	var blink = smoothstep(.008, .085, abs(fmod(t + .51, 2.77) - 1.385))
	visor.set_shader_parameter("expression", Vector4(blink, gaze * .021, smoothstep(.36, .86, hit), inspect))
	visor.set_shader_parameter("smile", grin)
	rotation.z = roll + .043 * sin(t * 4.3)
	rotation.x = tilt + pulse * .16 + .046 * sin(t * 5.2) - hit * .25
	for i in 2:
		var s = 2 * i - 1
		var fan = fans[i]
		var signal_down = inspect * (.16 + .84 * pulse)
		fan.position.y = -.018 + .032 * sin(t * 6.4 + .34 * s) + grin * .056 + hit * .046 - signal_down * .119
		fan.rotation.z = (
			s * (.127 + .088 * sin(t * 5.) + grin * .34 + hit * .46 - signal_down * .58) - roll * .52
		)
		fan.rotation.x = -tilt * .54 + sin(t * 3.75) * .14


func patrol(a, b, fraction, t, bots):
	position = a[0].lerp(b[0], fraction)
	var toward = ((bots[0].position + bots[1].position) * .5 - position).slide(Y)
	var axis = (bots[1].position - bots[0].position).slide(Y).normalized()
	var inspect = lerpf(a[4], b[4], fraction)
	var gaze = lerpf(a[2], b[2], fraction)
	var dir = toward.normalized().lerp(axis.cross(Y), .56) + axis * gaze * .18
	if bots.size() == 4:
		dir = a[6].lerp(b[6], fraction)
	rotation.y = atan2(dir.x, dir.z)
	animate(
		t, lerpf(a[1], b[1], fraction), gaze, lerpf(a[3], b[3], fraction), inspect, 0., .11 + inspect * .28, lerpf(a[5], b[5], fraction)
	)


func introduce(delay, cam):
	var t = 1.84 - delay
	var u = smoothstep(.49, 1.84, t)
	# During the opening camera sweep, fly down its centre line.
	var facing = cam.global_basis.z.slide(Y).normalized()
	position = (
		facing * lerpf(2.42, flight.z, u)
		+ Y * (lerpf(1.63, flight.y, u) + (.075 * sin(t * 6.8) + .32 * sin(u * PI)) * (1. - u))
	)
	rotation.y = cam.rotation.y
	animate(t - 1.84, .12 * sin(t * 5.), sin(t * 5.), 0., 0., 1. - smoothstep(.41, 1., t), .025)


func escort(t, bot, cam):
	# Leave the raised service fork clear on either surviving arm.
	var side = cam.global_basis.x * (2 * bot.salute_side() - 1)
	position = bot.position - side * (1.42 + .12 * sin(t * 2.)) + Y * (1.18 + .086 * sin(5. * t))
	rotation.y = cam.rotation.y + .37
	animate(t, -.12, -.1, 0., 0., smoothstep(.69, 1.16, t), .14)
