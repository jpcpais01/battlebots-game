extends Node3D
const Forge = preload("res://forge.gd")
const Spec = preload("res://spec.gd")
const D = "080c12"
const K = "1c2531"
const G = "394554"
const S = "81919f"
const W = "d8e1e6"
const CY = "47edff"
const O = "ff9b38"
var paint
var parts
var stats
var chest
var head
var hips
var core
var limbs = []
var shields = []
var fractures = []
var shadow
var reach
var height_factor
var arm_len
var leg_len
var t = 0.


func node(parent, p = Vector3.ZERO):
	var n = Node3D.new()
	parent.add_child(n)
	n.position = p
	return n


func build(spec, ink):
	parts = spec.duplicate()
	paint = Spec.paints[ink]
	stats = Spec.stats(parts)
	height_factor = stats[5] / 192.
	arm_len = [1., .96, 1.02, 1.16][parts[3]]
	leg_len = [1., .995, 1.025, 1.06][parts[5]]
	reach = (1.19 * arm_len + .28) * height_factor
	scale = Vector3.ONE * height_factor
	hips = node(self)
	core = node(hips)
	chest = node(hips, Vector3(0, .37, 0))
	head = node(chest, Vector3(0, .70, 0))
	var f = Forge.new()
	f.box(Vector3(0, .015, 0), Vector3(.63, .26, .41), K, .09, Vector3.ZERO, 1.17)
	f.box(Vector3(0, .02, .192), Vector3(.32, .23, .09), G, .04, Vector3.ZERO, 1.42)
	f.box(Vector3(0, .055, .243), Vector3(.16, .06, .02), D)
	for side in [-1, 1]:
		f.box(Vector3(side * .32, .04, 0), Vector3(.16, .23, .39), paint, .047, Vector3(0, 0, side * .17))
		f.rod(Vector3(.39 * side, .025, 0), Vector3(.42 * side, .025, 0), .074, D)
		f.rod(Vector3(.42 * side, .025, 0), Vector3(.432 * side, .025, 0), .051, S, 8)
		f.rod(Vector3(.432 * side, .025, 0), Vector3(.438 * side, .025, 0), .027, K, 6)
	f.finish(hips)
	f = Forge.new()
	f.rod(Vector3.ZERO, Vector3(0, .55, 0), .202, D, 12)
	for i in 3:
		f.box(Vector3(0, .17 + i * .085, .132), Vector3(.33 + i * .055, .08, .19), G if i != 1 else K, .024)
	for side in [-1, 1]:
		f.rod(Vector3(side * .19, .12, -.07), Vector3(side * .34, .48, -.14), .054, S)
		f.rod(Vector3(side * .19, .12, .08), Vector3(side * .31, .47, .14), .047, D)
	f.rod(Vector3(0, .3, .21), Vector3(0, .3, .26), .086, D, 12)
	f.rod(Vector3(0, .3, .26), Vector3(0, .3, .268), .058, Spec.colors[parts[2]], 6 + parts[2] * 2, true)
	f.finish(core)
	f = Forge.new()
	f.box(Vector3(0, .315, 0), Vector3(.66, .53, .48), K, .09, Vector3.ZERO, 1.38)
	f.rod(Vector3(0, .48, 0), Vector3(0, .84, 0), .163, G, 12)
	for i in 4:
		f.rod(Vector3(0, .55 + i * .055, 0), Vector3(0, .58 + i * .055, 0), .179, D, 16)
	f.box(Vector3(0, .314, .208), Vector3(.55, .28, .18), D, .05)
	for i in 4:
		f.box(Vector3(0, .184 + i * .056, .302), Vector3(.31 + i * .053, .029, .048), G, .009)
	for side in [-1, 1]:
		f.rod(Vector3(.19 * side, .37, .31), Vector3(.36 * side, .48, .3), .028, paint)
		f.box(Vector3(.28 * side, .38, -.22), Vector3(.21, .41, .19), G, .041)
		for j in 4:
			f.box(Vector3(.28 * side, .31 + j * .05, -.319), Vector3(.17, .028, .03), D)
	f.finish(chest)
	f = Forge.new()
	for side in [-1, 1]:
		var j = parts[1]
		var a = Vector3(.07, side * .15, side * [.18, .34, .02, .26][j])
		f.box(
			Vector3(side * .247, .406, .148), Vector3(.498, .34 if j == 2 else .29, .359), paint, .062, a, .96
		)
		f.box(Vector3(side * .26, .56, .102), Vector3(.39, .085, .336), G, .024, a)
		f.box(Vector3(.273 * side, .436, .33), Vector3(.35, .061, .019), D, .009, a)
		f.box(Vector3(.225 * side, .436, .344), Vector3(.206, .022, .012), CY, 0, a, 1, true)
		f.box(
			Vector3(side * .34, .211, .119),
			Vector3(.188, .223, .271),
			G,
			.043,
			Vector3(0, .23 * side, -.43 * side)
		)
		for y in [.34, .51]:
			f.rod(Vector3(side * .402, y, .285), Vector3(side * .402, y, .32), .018, K, 6)
		if j == 2 or j == 3:
			f.box(Vector3(side * .31, .38, .35), Vector3(.14, .28, .06), W, .017, a)
	f.box(Vector3(0, .365, .316), Vector3(.135, .266, .109), K, .034, Vector3.ZERO, 1.32)
	for i in 3:
		f.box(Vector3(0, .322 + i * .049, .374), Vector3(.074, .019, .012), S)
	shields.resize(6)
	shields[1] = f.finish(chest)
	f = Forge.new()
	var h = parts[0]
	f.box(Vector3(0, .047, 0), Vector3(.433, .406, .423), K, .082)
	f.box(Vector3(0, .027, .161), Vector3(.456, .185, .217), D, .051)
	f.box(Vector3(0, .05, .269), Vector3(.362, .046, .023), CY, .01, Vector3.ZERO, 1., true)
	f.box(Vector3(0, .049, .283), Vector3(.274, .021, .01), "baffff", 0, Vector3.ZERO, 1., true)
	f.box(Vector3(0, -.074, .167), Vector3(.265, .175, .21), G, .044, Vector3.ZERO, 1.16)
	for i in 5:
		f.box(Vector3((i - 2) * .036, -.077, .277), Vector3(.02, .089, .027), D, .005)
	for side in [-1, 1]:
		f.rod(Vector3(.19 * side, .052, -.038), Vector3(.265 * side, .052, -.038), .122, G, 12)
		f.rod(Vector3(.265 * side, .052, -.038), Vector3(.275 * side, .052, -.038), .081, D)
		f.rod(Vector3(.274 * side, .052, -.038), Vector3(.28 * side, .052, -.038), .041, paint, 6)
	f.finish(head)
	f = Forge.new()
	f.box(
		Vector3(0, .164, .006),
		Vector3([.5, .45, .566, .466][h], .194, .536),
		paint,
		.065,
		Vector3(-.066, 0, 0)
	)
	f.box(Vector3(0, .247, .043), Vector3(.183, .051, .365), K, .014, Vector3(-.065, 0, 0))
	f.box(Vector3(0, .183, .275), Vector3(.118, .087, .015), K)
	for side in [-1, 1]:
		f.box(
			Vector3(.181 * side, -.064, .162),
			Vector3(.089, .187, .178),
			paint,
			.023,
			Vector3(-.16, .22 * side, -side * .33)
		)
		f.box(
			Vector3(.114 * side, .118, .254),
			Vector3(.248, .062, .088),
			paint,
			.018,
			Vector3(0, .14 * side, .12 * side)
		)
		if h > 0:
			f.box(
				Vector3(.233 * side, .148, -.041),
				Vector3(.057, .2 + h * .066, .158),
				W if h == 2 else paint,
				.02,
				Vector3(-.51, 0, side * -.24)
			)
	shields[0] = f.finish(head)
	for side in [-1, 1]:
		var arm = node(self)
		var lower = node(self)
		var fist = node(self)
		var thigh = node(self)
		var shin = node(self)
		var foot = node(self)
		limbs.append([arm, lower, fist, thigh, shin, foot])
		segment(arm, 0, side)
		segment(lower, 1, side)
		segment(thigh, 2, side)
		segment(shin, 3, side)
		f = Forge.new()
		var bulk = [1., .84, 1.09, .92][parts[4]]
		f.box(Vector3(0, 0, .014), Vector3(.344 * bulk, .333, .33), K, .061)
		f.box(Vector3(.09 * side, .02, .02), Vector3(.192, .34, .36), paint, .044)
		for i in 4:
			var y = (i - 1.5) * .084
			f.box(
				Vector3(.01 * side, y, .183),
				Vector3(.313 * bulk, .08, .123),
				S if parts[4] != 2 else paint,
				.022
			)
			f.box(Vector3(-side * .107, y, .106), Vector3(.114, .077, .136), G, .021)
		f.box(Vector3(-side * .165, .048, .009), Vector3(.15, .202, .161), G, .047, Vector3(.35, 0, 0))
		f.finish(fist)
		f = Forge.new()
		f.box(Vector3(0, -.068, .064), Vector3(.365, .114, .571), D, .031)
		f.box(Vector3(0, .012, .055), Vector3(.34, .18, .519), G, .045, Vector3(.08, 0, 0))
		f.box(Vector3(0, .008, .221), Vector3(.361, .165, .218), paint, .049)
		for i in 3:
			f.box(Vector3(0, .064 + i * .028, .128 - i * .055), Vector3(.287, .036, .049), K, .01)
		f.finish(foot)
	for obj in [head, chest, core, limbs[0][0], limbs[0][2], limbs[0][4]]:
		f = Forge.new()
		for i in 6:
			var y = -.046 * i
			f.rod(Vector3(-.096, y, .25), Vector3(.096, y - .05, .27), .015, D, 5)
			f.rod(Vector3(.09, y, .25), Vector3(-.049, y + .03, .32), .009, O if i % 2 else CY, 5, true)
		fractures.append(f.finish(obj))
		fractures.back().visible = false
	pose({}, 0.)
	return self


func segment(parent, i, side):
	var f = Forge.new()
	var a = parts[3 if i < 2 else 5]
	var base = [.127, .155, .16, .152][i]
	var b = base * [1., .88, 1.14, .94][a]
	var col = paint if i != 2 else G
	f.rod(Vector3(0, .016, 0), Vector3(0, -.48, 0), base * .77, K)
	for d in [-1, 1]:
		f.rod(Vector3(d * base * .63, -.04, .066), Vector3(d * base * .63, -.467, .066), .031, S)
		f.rod(Vector3(d * base * .66, -.14, -.066), Vector3(d * base * .66, -.463, -.066), .042, D)
	f.rod(Vector3(-base, 0, 0), Vector3(base, 0, 0), base * .94, G, 12)
	if i == 1 or i == 2:
		f.rod(Vector3(base * side, 0, 0), Vector3((base + .01) * side, 0, 0), base * .74, K, 12)
		f.rod(Vector3(base * side, 0, 0), Vector3((base + .021) * side, 0, 0), base * .45, S, 8)
		f.rod(Vector3(base * side, 0, 0), Vector3((base + .027) * side, 0, 0), base * .23, D, 6)
	var len1 = .174 if i == 0 else .312
	f.box(Vector3(0, -.267, .012), Vector3(b * 2., len1, b * 2.08), col, .046, Vector3.ZERO, 1.12)
	f.box(Vector3(0, -.261, b + .024), Vector3(b * 1.12, len1 * .72, .049), K, .013)
	for j in 3:
		f.box(Vector3(0, -.224 - j * .042, b + .053), Vector3(.113, .017, .013), S if j == 0 else G)
	f.box(Vector3(0, -.428, 0), Vector3(base * 1.86, .074, base * 1.86), K, .018)
	if i == 0:
		f.box(
			Vector3(side * .042, .009, 0),
			Vector3(b * 3.46, .38, b * 3.78),
			paint,
			.075,
			Vector3(0, 0, -.18 * side),
			.91
		)
		for j in 2:
			f.box(
				Vector3(side * (.068 + j * .075), .201 - j * .013, 0),
				Vector3(.047, .014, .327),
				W,
				.004,
				Vector3(0, 0, -.18 * side)
			)
			f.box(
				Vector3(side * (.068 + j * .075), .031, b * 1.89),
				Vector3(.047, .204, .014),
				W,
				.004,
				Vector3(0, 0, -.18 * side)
			)
	if i == 3:
		f.box(Vector3(0, -.015, .104), Vector3(.301, .241, .205), G, .043)
	var x = b * (2. if i == 0 else 1.07) * side
	var y = 0 if i == 0 or i == 3 else -.228
	for j in 3:
		f.rod(
			Vector3(x - side * .057, y, 0),
			Vector3(x + side * j * .016, y, 0),
			[.124, .097, .052][j],
			[K, S, D][j],
			12
		)
	f.rod(Vector3(x + side * .032, y, 0), Vector3(x + side * .041, y, 0), .025, CY, 6, true)
	if a == 1:
		for j in 3:
			f.box(
				Vector3(b * .8 * side, -.182 - j * .08, .118),
				Vector3(.096, .049, .097),
				W,
				.013,
				Vector3(.28, 0, 0)
			)
	elif a == 2:
		f.box(Vector3(b * 1.15 * side, -.3, 0), Vector3(.16, .29, b * 1.64), paint, .042)
		for j in 3:
			f.box(Vector3((b * 1.15 + .09) * side, -.24 - j * .058, 0), Vector3(.025, .034, .17), K)
	elif a == 3:
		f.rod(Vector3(.12 * side, -.073, -.147), Vector3(.12 * side, -.45, -.147), .035, S)
		f.rod(Vector3(.12 * side, -.117, -.147), Vector3(.12 * side, -.261, -.147), .047, CY, 8, true)
	f.finish(parent)


func link(obj, begin, end):
	var y = (begin - end).normalized()
	var x = Vector3.RIGHT.slide(y).normalized()
	if x.length_squared() < .2:
		x = Vector3.UP
	obj.transform = Transform3D(
		Basis(x, y, x.cross(y)).scaled_local(Vector3(1, begin.distance_to(end) / .5, 1)), begin
	)


func solve(upper, lower, a, b, hint, length1):
	var line = b - a
	var pole = hint.slide(line.normalized()).normalized()
	var elbow = (a + b) * .5 + pole * sqrt(maxf(.003, length1 * length1 - line.length_squared() * .25))
	elbow.y = maxf(.19, elbow.y)
	link(upper, a, elbow)
	link(lower, elbow, b)


func pose(state, time):
	t = time
	var idle = state.is_empty()
	var wave = sin(time * 2.14)
	var bounce = wave * .015 if idle else sin(time * 9.5) * .033
	var wind = state.get("wind", 0.)
	var punch = state.get("hit", 0.)
	var side = state.get("side", -1)
	var kick = state.get("kick", 0.)
	var block = state.get("guard", 0.)
	var slip = state.get("slip", 0.)
	var recoil = state.get("recoil", 0.)
	var down = state.get("down", 0.)
	var grab = state.get("grab", 0.)
	var rest = state.get("peace", 0.)
	var high = state.get("high", 0.)
	var haul = state.get("haul", 0.)
	var toss = state.get("toss", 0.)
	var angle = (
		-.23
		if idle
		else .235 + side * (wind * .46 - punch * .93) + slip * .4 - kick * side * 1.04 + haul * 1.31
	)
	var limp = state.get("limp", 0.) * (1. - down)
	var low = limp * .107 + wind * .099 + abs(slip) * .19 + block * .067 + grab * .14 - kick * high * .13
	hips.position = Vector3(
		slip * .24 - side * .129 * kick + limp * .145,
		(1.113 if idle else 1.016) * leg_len + bounce - low - down * .74,
		-recoil * .103 + kick * .35 + grab * .11 + punch * .083
	)
	hips.rotation = Vector3(
		-down * 1.51 - kick * .36, angle * .39, toss * -1.1 + kick * side * high * .57 - limp * .18
	)
	core.rotation = Vector3(0, angle * .21, -slip * .21)
	chest.rotation = Vector3(
		(.04 if idle else .19) + punch * .139 + wind * .14 - recoil * .54 - kick * .13 + grab * .14,
		angle * .61,
		-slip * .35 + side * wind * .14 - kick * side * high * .34
	)
	head.rotation = Vector3(
		.085 + wave * .036 + block * .28 - recoil * .76, -angle * .74 + (.23 if idle else 0.), slip * .19
	)
	var body = hips.transform * chest.transform
	for i in 2:
		var s = i * 2 - 1
		var bones = limbs[i]
		var shoulder = body * Vector3(.617 * s, .397, 0)
		var hand = (
			Vector3(.797 * s, 1.121 + wave * .022, .355 - s * .093)
			if idle
			else Vector3(.379 * s, 1.81 + bounce - low, .523 - s * .104)
		)
		hand += Vector3(s * .022 * wave, 0, -.017 * wave)
		if !idle:
			hand = hand.lerp(Vector3(s * .184, 2.035 - low, .5), block)
			hand += Vector3(slip * .38, 0, 0)
			if side == s:
				hand += Vector3(.12 * s, -.24, -.27) * wind
				var target = state.get("target", Vector3(0, 1.98, 1.25))
				hand = hand.lerp(target, punch)
				hand.x += s * sin(punch * PI) * state.get("arc", 0.)
				hand.y -= sin(punch * PI) * state.get("dip", 0.)
			hand = hand.lerp(Vector3(.503 * s, 1.77 + haul * .42, .97), grab)
			hand = hand.lerp(Vector3(s * .91, 1.54, .18), kick)
			hand = hand.lerp(Vector3(s * .68, .33, -.74), down)
			if i == 1:
				hand = hand.lerp(Vector3(.68, .35 + rest * .95, -.96), rest)
		hand = shoulder + (hand - shoulder).limit_length(arm_len * 1.07)
		solve(
			bones[0],
			bones[1],
			shoulder,
			hand,
			Vector3(.41 * s, -1, -.38).lerp(Vector3(s, .14, .31), down),
			.546 * arm_len
		)
		bones[2].position = hand
		bones[2].rotation = Vector3(
			-.31 if idle else -.93 + (punch * .94 if s == side else 0.), -.24 * s, -.06 * s
		)
		var hip = hips.transform * Vector3(s * .223, 0, 0)
		var foot = Vector3(s * (.381 if idle else .417), .124, -s * (.148 if idle else .397))
		if !idle:
			var step1 = state.get("walk", 0.)
			foot += Vector3(0, max(0, s * sin(time * 12.)) * .17, s * cos(time * 12.) * .27) * step1
			if s == side:
				var target = state.get("target", Vector3(0, 1., 1.4))
				foot = foot.lerp(target, kick) + Vector3(s * sin(kick * PI) * .28, sin(kick * PI) * .31, 0)
				if kick > .05:
					foot = hip + (foot - hip).limit_length(1.23 * leg_len)
			if limp > 0:
				foot = foot.lerp(Vector3(.235 * s, .125, .02 if i else .33), limp)
			foot = foot.lerp(Vector3(.3 * s, .145, 1.05), down)
		solve(bones[3], bones[4], hip, foot, Vector3(.264 * s, 0, 1), .533 * leg_len)
		bones[5].position = foot
		bones[5].rotation = Vector3(
			-kick * .65 if s == side else 0, .26 * s, side * kick * high * .98 if s == side else 0
		)


func damage(values):
	for i in 6:
		fractures[i].visible = values[i] < 17.
	for i in 2:
		shields[i].visible = values[i] > 0.
	limbs[0][0].visible = values[3] > 0
	limbs[0][1].visible = values[3] > 0
	limbs[0][2].visible = values[4] > 0 and values[3] > 0
	limbs[0][4].visible = values[5] > 0
	limbs[0][5].visible = values[5] > 0
	fractures[3].visible = values[3] < 17 and values[3] > 0


func salute():
	var hand = limbs[1][2]
	hand.rotation = Vector3(-.2, .24, 0)
	if hand.has_meta("salute"):
		return
	hand.set_meta("salute", true)
	var f = Forge.new()
	for s in [-1, 1]:
		var start = Vector3(.06 * s, .109, .089)
		var end = Vector3(.151 * s, .471, .075)
		f.rod(start, end, .055, S, 8)
		f.rod(end, end + Vector3.UP * .049, .055, CY, 8, true)
	f.finish(hand)
