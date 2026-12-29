extends RefCounted
const Forge = preload("res://forge.gd")
const Spec = preload("res://spec.gd")
const D = "080c12"
const K = "1b2330"
const G = "394557"
const S = "9caebb"
const W = "d8e6e9"
const CU = "c47740"
const BR = "deb15e"
const X = Vector3.RIGHT
const Y = Vector3.UP
const Z = Vector3.BACK
# Local exhaust sockets shared by the shell builder and powered leg effects.
const KNEE_INLET := Vector3(0, -.351, -.169)
const KNEE_PORT := Vector3(0, -.401, -.182)
const HEEL_PORT := Vector3(0, -.089, -.146)
var p
var f
var glow
var trim
var inlay: Color
var kit
var actuator
var j
var fine: bool
var sequence = [0, 0, 0, 0, 0, 0]


func _init(spec, paint, detailed := true):
	fine = detailed
	p = paint
	kit = spec


func start(slot):
	j = kit[slot]
	var finish = Spec.FACTORIES.find(j) if j != Spec.FLARE else 0
	f = Forge.new(finish, fine)
	# The side panels carry the selected paint even in profile, when
	# the front plates and the crest disappear behind the guard.
	inlay = Color(Color(p), .41 + .02 * finish)
	f.part_key = j * 1000 + slot * 100 + sequence[slot]
	sequence[slot] += 1
	glow = ["ffac61", "8bd8e4", "e1b979", "a6abde", "ff5363", "55ffc1"][finish]
	trim = [CU, W, BR, "b2bed1", ROSE, NICKEL][finish]


func base(pos = Vector3.ZERO, rot = Vector3.ZERO):
	f.trans = Transform3D(Basis.from_euler(rot), pos)


func bolt(pos, r = .019, axis = Z):
	f.rod(pos, pos + axis * .008, r, D, 8)
	f.rod(pos + axis * .008, pos + axis * .012, r * .61, S, 6)
	if fine:
		f.rod(pos + axis * .012, pos + axis * .013, r * .32, K, 6)


func optic(pos, r, axis = Z):
	f.rod(pos, pos + axis * .022, r, D, 12)
	f.rod(pos + axis * .022, pos + axis * .029, r * .81, trim, 12)
	f.rod(pos + axis * .029, pos + axis * .038, r * .65, K, 12)
	if fine:
		f.lens(pos + axis * .039, axis, r * .61, glow)
	else:
		f.rod(pos + axis * .038, pos + axis * .041, r * .51, glow, 12, true)
		f.rod(pos + axis * .041, pos + axis * .043, r * .28, "f2ffff", 10, true)
	if fine:
		# Index marks sit on the annular bearing, outside the lens.
		var old = f.trans
		f.trans *= Transform3D(Basis(Quaternion(Z, axis)), pos + axis * .027)
		for k in 10:
			var a = TAU * k / 10.
			f.box(Vector3(cos(a), sin(a), 0) * r * .798, Vector3(.21 * r, .088 * r, .011),
				W if k % 5 == 0 else K, 0., Z * a)
		f.trans = old


# The side-on broadcast sees the transmission more often than the visor.
# Forge has a lock nut and a split copper clutch. Relay uses a ceramic
# centre, insulating sleeve and opposing charge windows. Keep the light
# inside the races so the whole joint no longer reads as another eye.
func drive_socket(pos, r, axis, shoulder := false):
	var old = f.trans
	f.trans *= Transform3D(Basis(Quaternion(Z, axis)), pos)
	var electric = j == Spec.RELAY
	var case_color = BLUE if electric else IRON
	var liner = NICKEL if electric else BRONZE
	var cap = p if electric else S
	var steps = (24 if shoulder else 16) if fine else (14 if shoulder else 10)
	f.spindle(r, [
		[1., -.003, case_color],
		[1., .012, liner],
		[.936, .018, case_color],
		[.77, .018, G],
		[.68, .01, D],
		[.37, .01]
	], steps)
	# Hexagonal steel drive on the ram. A short crown protects the sleeve
	# on the current-limited spindle.
	var core = 10 if electric else 6
	f.rod(Z*.006, Z*.024, r*.493, case_color, core, false, r*.434)
	f.rod(Z*.024, Z*.033, r*.357, cap, core, false, r*.32)
	if electric:
		for s in [-1, 1]:
			f.box(Vector3(s*r*.112, 0., .033), Vector3(r*.082, r*.375, .004), D)
	else:
		f.rod(Z*.033, Z*.035, r*.18, K, 6)
	var arcs = 2 if electric else 3
	for tick in arcs:
		var a = tick*TAU/arcs + .14
		var col = glow if electric or tick == 0 else CU
		f.ring(Z*.011,r*.552,r*.087,col,col == glow,true,a, 1.93 if electric else 1.37, 5 if fine else 3)
	if fine:
		var teeth = 8 if shoulder else 4
		for k in teeth:
			var a = (k+.5)*TAU/teeth
			var pos2 = Vector3(cos(a), sin(a), 0.)*r*.852 + Z*.018
			f.box(pos2,Vector3(r*.157,r*(.257 if shoulder else .23),.004),D,0.,Z*a)
			if shoulder:
				f.box(pos2+Z*.003,Vector3(r*.083,r*.164,.004),S if k%4 else glow,0.,Z*a)
	f.trans = old


func impeller(origin, side):
	# Flush intake on the outboard side. The shroud encloses the fins
	# and the short blue light is recessed behind the intake.
	var old = f.trans
	f.trans *= Transform3D(Basis(Quaternion(Z, X*side)), origin)
	f.spindle(.079, [
		[1.,-.006,IVORY], [.934,.006,TITANIUM], [.798,.009,K],
		[.72,.002,D], [.26,.002]
	], 16 if fine else 11)
	f.rod(-Z*.003, Z*.011, .026, IVORY, 10, false, .021)
	f.ring(Z*.004,.038,.007,glow,true,true,-.93,2.51,7)
	for k in 6:
		var a = TAU*k/6.
		var fin = Vector3(cos(a),sin(a),0)*.042 + Z*.005
		f.box(fin,Vector3(.037,.009,.006),S,0.,Z*(a+.51))
	f.trans = old


func piston(a, b, r):
	var d = b - a
	f.rod(a, b, r * .63, S, 8)
	f.rod(a, a + d * .59, r, K, 8)
	for t in [.1, .48]:
		f.rod(a + d * t, a + d * (t + .081), r * 1.14, trim, 8)
	f.rod(a + d * .86, b, r, G, 8)


# Each shell family has its own alloy palette. Paint is applied to replaceable
# panels, leaving structural ceramics, brass and carbon exposed.
const IVORY = "e1ece9"
const CARBON = "101927"
const IRON = "403c39"
const BRONZE = "956037"
const SLATE = "26313b"
const INDIGO = "201c37"
const TITANIUM = "8177ad"
var moving = {}


func tube(path, r, color):
	for i in range(1, path.size()):
		var a = path[i - 1]
		var b = path[i]
		f.rod(a, b, r, color, 7)
		if fine and j == 3:
			f.rod(a.lerp(b, .13), a.lerp(b, .23), r * 1.15, TITANIUM, 6)
		elif fine:
			f.rod(a.lerp(b, .09), a.lerp(b, .22), r * 1.18, IRON, 8)
			f.rod(a.lerp(b, .22), a.lerp(b, .27), r * 1.13, BR, 8)


func vents(where, size, spacing, count, color):
	for i in count:
		f.box(where + Y * spacing * i, size, color)


func sweep(s, rows, color):
	var coords = []
	for row in rows:
		coords.append([row[0], row[1], row[2], row[3] * s, row[4]])
	f.fairing(coords, color, 12)


func moving_panel(parent):
	var blade = f.finish(parent)
	blade.set_meta("armor_panel", true)
	if !moving.has(j):
		moving[j] = []
	moving[j].append(blade)
	return blade


func pelvis(parent):
	start(5)
	match j:
		Spec.SABLE, Spec.RELAY:
			f.rod(-X*.218,X*.218,.101,K,10)
			f.box(Vector3(0,0,.066),Vector3(.357,.164,.147),GUN if j==Spec.SABLE else BLUE,.039)
			for s in [-1,1]:
				f.box(Vector3(.148*s,0,.118),Vector3(.161,.142,.094),p,.029,Z*s*.3)
				bolt(Vector3(.158*s,0,.166),.024)
			f.box(Z*.143,Vector3(.123,.038,.019),trim,.007)
		0:
			f.rod(-X * .276, X * .276, .114, IRON, 10)
			f.box(Vector3(0, 0, .097), Vector3(.289, .169, .116), BRONZE, .027)
			for i in 4:
				f.box(Vector3((i - 1.5) * .056, 0, .16), Vector3(.022, .138, .016), K, 0, Vector3(0, 0, .41))
			for s in [-1, 1]:
				drive_socket(X * s * .27, .097, s * X)
		1:
			f.fairing([[-.1, .068, .073, 0, .053], [0, .248, .156, 0, 0], [.097, .154, .131, 0, 0]], IVORY)
			for s in [-1, 1]:
				sweep(
					s,
					[
						[-.073, .026, .057, .18, 0],
						[.031, .078, .152, .206, -.024],
						[.221, .009, .033, .308, -.227]
					],
					p
				)
		2:
			f.box(Vector3.ZERO, Vector3(.489, .198, .33), SLATE, .058)
			for s in [-1, 1]:
				f.box(
					Vector3(.171 * s, -.044, .141),
					Vector3(.201, .191, .116),
					p,
					.029,
					Vector3(0, s * .24, s * .13)
				)
				f.box(Vector3(.081 * s, .01, .202), Vector3(.029, .064, .022), BR)
		3:
			for s in [-1, 1]:
				f.rod(Vector3.ZERO, Vector3(.216 * s, 0, 0), .082, TITANIUM, 6)
				f.plate([.049 * s, .1, .26 * s, .085, .184 * s, -.122, .084 * s, -.061], .055, .053, INDIGO)
				f.rod(Vector3(.065 * s, .054, .112), Vector3(.196 * s, -.05, .112), .012, glow, 6, true)
			optic(Z * .038, .076)
	f.finish(parent)


func core(parent):
	start(2)
	match j:
		Spec.SABLE, Spec.RELAY:
			powerplant(parent)
		0:
			f.rod(Y * .055, Y * .516, .122, IRON)
			for s in [-1, 1]:
				piston(Vector3(.153 * s, .046, -.036), Vector3(.196 * s, .511, -.05), .057)
				tube(
					[
						Vector3(.083 * s, .084, .013),
						Vector3(.192 * s, .157, .09),
						Vector3(.192 * s, .332, .09),
						Vector3(.13 * s, .471, .075)
					],
					.029,
					CU
				)
			f.rod(Vector3(0, .248, 0), Vector3(0, .248, .172), .161, BRONZE, 14)
			optic(Vector3(0, .248, .164), .142)
			f.finish(parent)
			start(2)
			for i in 12:
				var a = i * TAU / 12
				f.box(
					Vector3(.122 * sin(a), .122 * cos(a), .043),
					Vector3(.018, .049, .026),
					CU,
					0,
					Vector3(0, 0, -a + .53)
				)
		1:
			f.fairing(
				[
					[.022, .123, .082, 0, 0],
					[.182, .117, .127, 0, .017],
					[.33, .166, .14, 0, .0],
					[.536, .206, .145, 0, -.038]
				],
				CARBON
			)
			for s in [-1, 1]:
				sweep(
					s,
					[
						[.068, .011, .029, .099, .085],
						[.244, .052, .091, .139, .043],
						[.482, .071, .151, .17, -.03]
					],
					IVORY
				)
			for i in 5:
				f.rod(
					Vector3(-.097, .13 + i * .057, .147 if fine else .13),
					Vector3(.097, .13 + i * .057, .147 if fine else .13),
					.017,
					glow,
					6,
					true
				)
			f.finish(parent)
			start(2)
			f.box(Vector3.ZERO, Vector3(.186, .024, .018), W, 0, Vector3.ZERO, 1, true)
		2:
			f.box(Y * .278, Vector3(.306, .46, .249), SLATE, .043)
			for i in 4:
				var y = .117 + i * .084
				f.box(Y * y, Vector3(.342 + .043 * i, .084, .351), G if i % 2 else K, .019)
				f.box(Vector3(0, y, .169), Vector3(.323 + .034 * i, .047, .049), p if i == 3 else SLATE, .011)
				for s in [-1, 1]:
					f.box(Vector3(s * (.139 + .019 * i), y, .199), Vector3(.033, .016, .009), BR)
			f.finish(parent)
			start(2)
			for s in [-1, 1]:
				f.rod(Vector3(s * .207, -.13, -.071), Vector3(s * .207, .151, -.071), .037, BR, 8)
				f.box(Vector3(s * .207, 0, -.068), Vector3(.1, .118, .128), SLATE, .021)
		3:
			for s in [-1, 1]:
				tube(
					[
						Vector3(.071 * s, .038, 0),
						Vector3(.185 * s, .167, -.074),
						Vector3(.189 * s, .356, -.06),
						Vector3(.107 * s, .529, 0)
					],
					.034,
					TITANIUM
				)
				f.rod(Vector3(.159 * s, .138, -.05), Vector3(.166 * s, .362, -.031), .013, glow, 7, true)
			for t in [-1, 1]:
				var yoke = Vector3(0., .25+t*.142, .042)
				var stop = Vector3(0., .26+t*.217, 0.)
				f.rod(stop, yoke, .048, INDIGO, 6)
				f.rod(yoke, yoke-Y*t*.013, .059, TITANIUM, 8)
			f.finish(parent)
			start(2)
			# Nested flywheels within the yoke. Expose both crossed
			# trunnions when the drive rolls through its pitch range.
			for i in 2:
				var r = .133-.034*i
				base(Vector3.ZERO, X * i * 1.17)
				f.spindle(r, [[.86,-.016,INDIGO],[1.,-.011,TITANIUM],[1.,.011,p],[.86,.016,K],[.86,-.016]], 21 if fine else 11)
				for t in [-1,1]:
					var d = X*t if i==0 else Y*t
					f.rod(d*(r-.04),d*(r+.002),.016,INDIGO,6)
				f.ring(Z*.016,r*.87,.007,glow,true,true,.14,3.8,12)
			f.rod(-Z*.031,Z*.033,.064,INDIGO,8)
			f.rod(-Z*.019,Z*.019,.069,glow,8,true)
			base()
	actuator = f.finish(parent)
	actuator.position = Vector3(0, .25, .162 if j != 3 else .042)


func head(parent):
	start(0)
	f.shell([[-.128, .074, .094, .019], [.015, .143, .128, 0], [.102, .115, .118, 0]], D, 8)
	for s in [-1, 1]:
		f.box(Vector3(.062 * s, .028, .118), Vector3(.071, .027, .02), glow, 0, Vector3.ZERO, 1, true)
	f.finish(parent)
	start(0)
	match j:
		Spec.SABLE, Spec.RELAY:
			mask()
		0:
			# Recess the rangefinders in a continuous smoked visor.
			if fine:
				# Folded crown over the respirator, with a split heat shield.
				f.box(Vector3(0, .175, .023), Vector3(.136, .066, .239), IRON, .014, X * -.13)
				for s in [-1, 1]:
					f.box(Vector3(s * .111, .162, .027), Vector3(.075, .053, .189), p, .016, Z * -.34 * s)
					f.box(Vector3(s * .117, -.017, .154), Vector3(.035, .109, .058), BRONZE, .01, Z * -.56 * s)
				f.print_plate(Vector3(0, .185, .145), .069, X * -.13, .26, .36)
			f.shell([[-.061, .158, .165, .016], [.132, .188, .18, 0], [.196, .115, .126, -.031]], p, 10)
			f.box(Vector3(0, .123, .131), Vector3(.34, .056, .159), IRON, .019, Vector3(-.16, 0, 0))
			f.box(Vector3(0, .049, .18), Vector3(.322, .098, .075), D, .021)
			f.box(Vector3(0, .021, .211), Vector3(.248, .012, .019), G, .004)
			for s in [-1, 1]:
				var sensor = Vector3(s * .074, .054, .216)
				f.box(sensor, Vector3(.128, .02, .012), glow, .004, Z * s * .077, 1., true)
				f.box(Vector3(s * .083, .103, .196), Vector3(.175, .038, .081),
						IRON, .009, Z * s * .111)
				f.box(Vector3(s * .129, -.011, .194), Vector3(.039, .124, .051),
						G, .009, Z * s * -.62)
				if fine:
					f.rod(sensor, sensor + Z * .011, .024, K, 12)
					f.lens(sensor + Z * .012, Z, .016, glow)
					for k in 3:
						f.box(Vector3(s*(.112+.01*k), .074, .22),Vector3(.005,.007,.006),S)
				bolt(Vector3(s * .125, .122, .231), .015)
				f.rod(X * s * .141, X * s * .196, .082, BRONZE, 10)
				if fine:
					f.rod(X * s * .196, X * s * .209, .066, IRON, 12)
					f.lens(X * s * .21, X * s, .041, glow)
				tube(
					[
						Vector3(.039 * s, -.082, .16),
						Vector3(.144 * s, -.103, .149),
						Vector3(.18 * s, -.08, .067),
						Vector3(.16 * s, .009, .025)
					],
					.028,
					CU
				)
			f.plate([-.097, -.011, .097, -.011, .066, -.153, -.066, -.153], .105, .109, IRON)
			if fine:
				for y in [-.135, -.024]:
					f.box(Vector3(0, y, .218), Vector3(.129, .012, .018), CU)
			for i in 4:
				f.box(Vector3(0, -.048-i*.022, .217),
						Vector3(.134-i*.011, .012, .017), D, .003, X * .32)
		1:
			f.fairing(
				[
					[-.116, .038, .071, 0, .104],
					[-.016, .156, .214, 0, .035],
					[.083, .185, .246, 0, -.029],
					[.167, .106, .236, 0, -.107],
					[.214, .018, .041, 0, -.254]
				],
				IVORY,
				16
			)
			f.fairing(
				[[-.057, .029, .052, 0, .195], [.027, .176, .129, 0, .136], [.091, .139, .079, 0, .148]], D
			)
			for s in [-1, 1]:
				if fine:
					# Follow the curved glass to the temple.
					var brow = Vector3(s * .087, .021, .257)
					f.rod(Vector3(.013 * s, .004, .268), brow, .016, glow, 8, true)
					f.rod(brow, Vector3(.16 * s, .05, .195), .016, glow, 8, true, .009)
					for i in 3:
						f.rod(Vector3(s * .117, .109 + .021 * i, .12 - .052 * i),
							Vector3(s * .166, .089 + .021 * i, .009 - .052 * i), .009, CARBON, 6)
				else:
					f.rod(Vector3(.013 * s, .004, .263), Vector3(.16 * s, .05, .195), .016, glow, 8, true)
				sweep(
					s,
					[
						[-.047, .042, .063, .133, .04],
						[.06, .048, .193, .162, -.056],
						[.163, .027, .126, .169, -.235],
						[.198, .012, .016, .152, -.361]
					],
					p
				)
			f.plate([-.052, -.014, .052, -.014, 0, -.15], .165, .117, IVORY)
			if fine:
				# A carbon keel separates the white ceramic cheek surfaces.
				f.plate([-.014, -.019, .014, -.019, 0, -.132], .278, .009, CARBON, .002)
				for s in [-1, 1]:
					f.rod(Vector3(s * .04, -.043, .225), Vector3(s * .158, .016, .169), .016, TITANIUM, 6, false, .007)
					f.rod(Vector3(s * .144, .031, -.042), Vector3(s * .21, .152, -.258), .026, CARBON, 6, false, .008)
		2:
			# Low pillbox head with a recessed horizontal sensor trench.
			if fine:
				f.box(Vector3(0, .17, -.042), Vector3(.244, .042, .221), IRON)
				f.print_plate(Vector3(0, .12, .236), .093, Vector3.ZERO, .265, .337)
				for s in [-1, 1]:
					f.box(Vector3(s * .169, -.021, .133), Vector3(.068, .132, .14), SLATE, .014, Z * s * -.29)
					for i in 3:
						f.box(Vector3(s * .169, -.046 + i * .023, .204), Vector3(.042, .01, .012), BR)
			f.box(Vector3(0, .045, -.022), Vector3(.393, .283, .338), SLATE, .056)
			f.box(Vector3(0, .117, .061), Vector3(.403, .087, .346), p, .032)
			f.box(Vector3(0, .046, .179), Vector3(.331, .064, .053), D, .012)
			f.box(Vector3(0, .046, .211), Vector3(.29, .017, .013), glow, 0, Vector3.ZERO, 1, true)
			if fine:
				for x in [-.116, -.093, .093, .116]:
					f.box(Vector3(x, .046, .219), Vector3(.007, .043, .008), IRON)
				for s in [-1, 1]:
					f.box(Vector3(.108 * s, -.043, .207), Vector3(.018, .081, .012), BR, 0, Z * -.416 * s)
			f.plate([-.165, .008, .165, .008, .096, -.138, -.096, -.138], .117, .089, G)
			vents(Vector3(0, -.096, .211), Vector3(.134, .014, .017), .029, 3, D)
			for s in [-1, 1]:
				f.box(X * .193 * s, Vector3(.049, .226, .261), IRON, .019)
				bolt(Vector3(.153 * s, .117, .237))
		3:
			# Three faceted shells cradle a single vertical optical slit.
			f.shell(
				[[-.154, .032, .066, .063], [.021, .151, .155, .037], [.213, .072, .089, -.025]], INDIGO, 6
			)
			for s in [-1, 1]:
				base(Vector3(.038 * s, 0, 0), Vector3(0, .21 * s, 0))
				f.plate([.007 * s, .208, .12 * s, .097, .097 * s, -.023, .008 * s, -.153], .093, .084, p)
				f.rod(Vector3(.005 * s, -.107, .181), Vector3(.005 * s, .169, .181), .01, W, 5, true)
				if fine:
					for k in 3:
						f.box(Vector3(s * .055, .029 + k * .024, .179),
							Vector3(.057, .008, .008), INDIGO, 0., Z * s * .54)
			base()
			f.rod(Vector3(0, -.103, .177), Vector3(0, .174, .177), .017, glow, 8, true)
			if fine:
				for s in [-1, 1]:
					f.rod(Vector3(.047 * s, -.061, .197), Vector3(s * .132, .196, .128), .011, TITANIUM, 5, false, .003)
				f.rod(Z * .19, Z * .214, .041, INDIGO, 6)
				f.lens(Z * .215, Z, .032, glow)
			# Independent rotating aperture behind the helmet.
			var shell = f.finish(parent)
			start(0)
			for i in 3:
				var a = TAU * i / 3.
				f.ring(Vector3.ZERO, .244, .023, TITANIUM, false, true, a, 1.79, 22)
				f.ring(Vector3.ZERO, .231, .005, glow, true, true, a, 1.88, 22)
				if fine:
					for k in 6:
						var t = a + .174 + k * .286
						f.box(Vector3(.257 * cos(t), .257 * sin(t), .005), Vector3(.033, .013, .018),
							W if k % 3 == 0 else INDIGO, 0., Z * t)
				f.box(
					Vector3(.253 * cos(a), .253 * sin(a), 0),
					Vector3(.061, .056, .061),
					p,
					.009,
					Vector3(0, 0, a)
				)
			moving_panel(shell).position = Vector3(0, .036, -.142)
			return shell
	return f.finish(parent)


func chest(parent):
	start(1)
	var span = Spec.span[j]
	var y = Spec.socket_y[j]
	var neck = Spec.neck[j]
	f.rod(Y * .047, Y * neck, .086, K, 8)
	for s in [-1, 1]:
		var shoulder = Vector3(s * span, y, 0)
		f.rod(Vector3(0, y - .06, 0), shoulder, .072, G, 8)
		f.rod(Vector3(0, .081, 0), shoulder, .053, trim, 6)
		f.box(Vector3(s * .088, .313, -.101), Vector3(.085, .42, .074), K, .019)
	for i in 3:
		f.rod(Y * (neck - .184 + i * .054), Y * (neck - .162 + i * .054), .102, G, 10)
	f.finish(parent)
	start(1)
	match j:
		Spec.SABLE, Spec.RELAY:
			return breastplate(parent)
		0:
			# The steam chest is arranged around a single pressure vessel.
			f.shell(
				[
					[.006, .139, .109, .016],
					[.221, .298, .188, .024],
					[.441, .351, .193, -.014],
					[.524, .182, .123, 0]
				],
				IRON,
				10
			)
			for s in [-1, 1]:
				base(Vector3.ZERO, Vector3(.07, .24 * s, 0))
				f.plate(
					[.074 * s, .47, .205 * s, .559, .385 * s, .474, .342 * s, .273, .166 * s, .182],
					.094,
					.139,
					p,
					.031
				)
				for k in 3:
					f.box(
						Vector3((.239 + .033 * k) * s, .395, .235),
						Vector3(.018, .114, .014),
						D,
						0,
						Vector3(0, 0, -.213 * s)
					)
				base()
				if fine:
					base(Vector3.ZERO, Vector3(.07, .24 * s, 0))
					for where in [Vector3(.157 * s, .455, .231), Vector3(.195 * s, .269, .231)]:
						bolt(where, .017)
					base()
				# Exhaust stacks and a bent return manifold.
				for k in 2:
					var root = Vector3((.247 + .102 * k) * s, .189, -.192)
					# Keep both collars clear of the floor when a shoulder rolls back.
					var top = root + Vector3(.044 * s, .429 - .067 * k, -.116)
					var up = (top - root).normalized()
					f.rod(root, top, .061 if !k else .045, CU, 10)
					f.rod(top - up * .18, top + up * .032, .068 if !k else .054, p if !k else IRON, 10)
					f.rod(top + up * .032, top + up * .035, .051 if !k else .037, D, 10)
					for h in 3:
						f.rod(
							top - up * (.057 * h),
							top - up * (.057 * h + .017),
							.07 if !k else .056,
							BRONZE,
							10
						)
				tube(
					[
						Vector3(.068 * s, .123, .165),
						Vector3(.253 * s, .161, .186),
						Vector3(.34 * s, .245, .097),
						Vector3(.36 * s, .315, -.167)
					],
					.035,
					CU
				)
			# Rear flywheel and two feed lines between the exhaust stacks.
			for s in [-1, 1]:
				tube(
					[
						Vector3(.05 * s, .169, -.162),
						Vector3(.239 * s, .249, -.196),
						Vector3(.239 * s, .446, -.269)
					],
					.032,
					CU
				)
			f.rod(Vector3(0, .337, -.118), Vector3(0, .337, -.244), .166, BRONZE, 12)
			f.rod(Vector3(0, .337, -.245), Vector3(0, .337, -.265), .142, IRON, 12)
			f.rod(Vector3(0, .307, .14), Vector3(0, .307, .291), .169, BRONZE, 16)
			f.rod(Vector3(0, .307, .292), Vector3(0, .307, .306), .138, D, 16)
			if fine:
				f.rod(Vector3(0, .307, .297), Vector3(0, .307, .305), .159, IRON, 18)
				f.ring(Vector3(0, .307, .307), .129, .007, CU, false, true, 0, TAU, 22)
				for s in [-1, 1]:
					f.box(Vector3(s * .081, .307, .32), Vector3(.011, .232, .014), IRON)
					base(Vector3.ZERO, Vector3(.07, .24 * s, 0))
					if s > 0:
						f.print_plate(Vector3(.267, .311, .233), .104, Z * .29)
					else:
						f.print_plate(Vector3(-.267, .311, .233), .074, Z * -.29, .641, .314)
					base()
			if fine:
				for k in 18:
					var a = k * TAU / 18.
					f.box(Vector3(.169 * cos(a), .307 + .169 * sin(a), .257),
						Vector3(.011, .024, .051), IRON, 0., Z * a)
			for k in 6:
				var a = k * TAU / 6.
				bolt(Vector3(.151 * cos(a), .307 + .151 * sin(a), .29), .014)
			for i in 5:
				f.box(
					Vector3(0, .221 + i * .043, .313),
					Vector3(.244 - .034 * abs(i - 2), .016, .014),
					glow,
					0,
					Vector3.ZERO,
					1,
					true
				)
			var armor = f.finish(parent)
			start(1)
			f.ring(Vector3.ZERO, .121, .018, CU, false, true, 0, TAU, 18)
			for i in 6:
				var a = i * TAU / 6.
				f.rod(Vector3.ZERO, Vector3(.126 * cos(a), .126 * sin(a), 0), .014, CU, 5)
			optic(Vector3.ZERO, .058, -Z)
			moving_panel(armor).position = Vector3(0, .337, -.28)
			return armor
		1:
			f.fairing(
				[
					[.0, .121, .113, 0, 0],
					[.18, .158, .146, 0, .063],
					[.37, .288, .208, 0, .023],
					[.482, .253, .156, 0, -.042],
					[.551, .123, .135, 0, -.036]
				],
				CARBON
			)
			for s in [-1, 1]:
				sweep(
					s,
					[
						[.089, .018, .046, .026, .153],
						[.24, .104, .104, .115, .134],
						[.417, .159, .18, .194, .036],
						[.545, .108, .122, .259, -.093],
						[.625, .01, .025, .305, -.218]
					],
					IVORY
				)
				sweep(
					s,
					[
						[.151, .011, .036, .027, .221],
						[.329, .078, .073, .135, .188],
						[.428, .09, .089, .223, .118],
						[.527, .018, .035, .317, -.014]
					],
					p
				)
				if fine:
					var seam = Vector3(.124 * s, .32, .254)
					f.rod(Vector3(.032 * s, .22, .264), seam, .012, glow, 6, true)
					f.rod(seam, Vector3(.21 * s, .414, .225), .012, glow, 6, true)
					for k in 3:
						var y0 = .341 + .031 * k
						f.rod(Vector3((.176 + .014 * k) * s, y0, .259 - .013 * k),
							Vector3((.215 + .014 * k) * s, y0 + .019, .242 - .013 * k), .006, CARBON, 5)
				else:
					f.rod(Vector3(.032 * s, .22, .264), Vector3(.21 * s, .414, .216), .016, glow, 6, true)
				sweep(
					s,
					[
						[.064, .014, .032, .048, -.124],
						[.285, .092, .127, .121, -.161],
						[.48, .064, .125, .164, -.211],
						[.566, .018, .048, .215, -.286]
					],
					IVORY
				)
				var jet = Vector3(.125 * s, .333, -.29)
				if fine:
					f.rod(Vector3(s * .085, .238, .251), Vector3(s * .237, .441, .168), .022, CARBON, 6, false, .009)
					f.rod(Vector3(s * .114, .271, .252), Vector3(s * .206, .396, .211), .007, W, 6, true)
					# A swept vent and its inset nameplate at the wing root.
					base(Vector3(s * .229, .441, .168), Vector3(-.77, s * .23, s * .41))
					f.box(Vector3.ZERO, Vector3(.114, .044, .049), CARBON, .007)
					f.print_plate(Z * .026, .102)
					base()
				f.rod(jet + Z * .089, jet - Z * .009, .091, CARBON, 12, false, .072)
				f.ring(jet - Z * .011, .043, .017, glow, true, true, 0, TAU, 14)
				f.rod(Vector3(.151 * s, .351, -.071), Vector3(.27 * s, .406, -.259), .081, G, 8)
			var armor = f.finish(parent)
			for s in [-1, 1]:
				start(1)
				# The pivots carry two stepped airfoils. Sweep back below
				# eye level so the fighter can see over the inside vane.
				for k in 2:
					var q = .106 * k
					sweep(
						s,
						[
							[-.023, .053, .085, .013, 0],
							[.117 - q, .108, .117, .171, -.078],
							[.277 - q * 1.6, .061, .082, .303, -.253],
							[.408 - q * 2., .019, .032, .403, -.449]
						],
						IVORY if !k else p
					)
					f.rod(
						Vector3(.173 * s, .104 - q, .034),
						Vector3(.313 * s, .257 - 1.6 * q, -.168),
						.009,
						glow,
						6,
						true
					)
				sweep(
					s,
					[
						[.079, .023, .046, .142, .023],
						[.178, .055, .078, .211, -.025],
						[.355, .012, .032, .361, -.285]
					],
					p
				)
				f.rod(X * s * .069, Vector3(.244*s,.095,-.042),.044,CARBON,9,false,.028)
				f.rod(Vector3(.252*s,.058,-.125), Vector3(.326*s,.058,-.125), .053, IVORY, 9)
				moving_panel(armor).position = Vector3(.221 * s, .408, -.202)
			return armor
		2:
			f.box(Vector3(0, .294, .009), Vector3(.659, .47, .409), SLATE, .059, Vector3(-.14, 0, 0), 1.2)
			for s in [-1, 1]:
				f.box(
					Vector3(.34 * s, .446, -.087),
					Vector3(.176, .283, .432),
					G,
					.034,
					Vector3(-.167, 0, -s * .2)
				)
				base(Vector3.ZERO, Vector3(-.098, .23 * s, 0))
				f.plate(
					[.009 * s, .557, .303 * s, .562, .452 * s, .423, .271 * s, .124, .009 * s, .046],
					.156,
					.128,
					SLATE,
					.024
				)
				f.plate(
					[.016 * s, .543, .299 * s, .545, .42 * s, .42, .362 * s, .331, .016 * s, .409],
					.273,
					.043,
					p,
					.018
				)
				f.plate([.065 * s, .311, .327 * s, .277, .222 * s, .152, .065 * s, .112], .279, .043, IRON)
				f.box(
					Vector3(.212 * s, .407, .316),
					Vector3(.293, .017, .024),
					glow,
					0,
					Vector3(0, 0, -s * .206),
					1,
					true
				)
				bolt(Vector3(.302 * s, .496, .318))
				if fine:
					bolt(Vector3(.062 * s, .494, .314))
					for k in 3:
						f.box(Vector3(s * (.179 + .029 * k), .48, .316),
							Vector3(.014, .06, .012), SLATE, 0., Z * s * -.46)
				vents(Vector3(.182 * s, .204, .323), Vector3(.135, .023, .015), .044, 2, K)
			base()
			f.plate([-.107, .446, .107, .446, .071, .241, 0, .201, -.071, .241], .292, .063, BR)
			f.plate([-.07, .42, .07, .42, .047, .271, 0, .244, -.047, .271], .351, .014, K, .004)
			vents(Vector3(0, .306, .369), Vector3(.081, .014, .006), .037, 3, glow)
			if fine:
				for s in [-1, 1]:
					base(Vector3.ZERO, Vector3(-.098, .23 * s, 0))
					f.box(Vector3(s * .16, .276, .323), Vector3(.122, .007, .01), BR, 0., Z * -.11 * s)
					f.box(Vector3(.307 * s, .235, .297), Vector3(.043, .091, .019), BR, .008, Z * -.53 * s)
				base()
			f.box(Vector3(0, .335, -.21), Vector3(.471, .393, .114), K, .027)
			for s in [-1, 1]:
				f.box(Vector3(.159 * s, .308, -.267), Vector3(.122, .331, .074), BR, .017)
				vents(Vector3(.159 * s, .187, -.304), Vector3(.089, .035, .017), .058, 5, D)
			var armor = f.finish(parent)
			start(1)
			for i in 3:
				f.box(
					Vector3(0, i * .102, 0),
					Vector3(.218 + .092 * i, .116, .089),
					SLATE,
					.014,
					Vector3(-.25, 0, 0)
				)
				for s in [-1, 1]:
					bolt(Vector3(s * (.069 + .045 * i), .102 * i, -.044), .015, -Z)
			f.box(Vector3(0, .209, -.042), Vector3(.18, .026, .016), glow, 0, Vector3.ZERO, 1, true)
			moving_panel(armor).position = Vector3(0, .21, -.307)
			return armor
		3:
			# Open magnetic cage. The painted forks stop short of the iris.
			for s in [-1, 1]:
				f.plate(
					[.055 * s, .041, .117 * s, .067, .324 * s, .438, .284 * s, .62, .18 * s, .478],
					.026,
					.111,
					INDIGO,
					.014
				)
				f.plate([.334 * s, .503, .358 * s, .636, .215 * s, .519, .139 * s, .204], .124, .077, p, .017)
				f.rod(Vector3(.073 * s, .046, .142), Vector3(.286 * s, .509, .209), .014, glow, 6, true)
				f.rod(
					Vector3(.097 * s, .113, -.103),
					Vector3(.323 * s, .714, -.213),
					.038,
					TITANIUM,
					5,
					false,
					.008
				)
				if fine:
					for k in 4:
						f.box(Vector3(s * (.271 + .016 * k), .445 + .032 * k, .201),
							Vector3(.032, .009, .009), INDIGO, 0., Z * s * .36)
				for i in 4:
					f.rod(
						Vector3(.062 * s, .122 + i * .086, -.113),
						Vector3((.126 + i * .04) * s, .161 + i * .1, -.136),
						.019,
						TITANIUM,
						6
					)
			for i in 5:
				var radius = .028 + i * .009
				f.rod(Vector3(0, .11 + i * .09, -.129), Vector3(0, .11 + i * .09, -.173), radius, INDIGO, 6)
				f.rod(
					Vector3(0, .11 + i * .09, -.173),
					Vector3(0, .11 + i * .09, -.178),
					radius * .59,
					glow,
					6,
					true
				)
			base(Vector3(0, .366, .15))
			for k in 3:
				var a = TAU * k / 3.
				f.ring(Vector3.ZERO, .121, .019, TITANIUM, true, true, a, 1.76, 16)
				f.ring(Vector3.ZERO, .093, .009, glow, true, true, a - .36, 1.99, 16)
			f.rod(-Z * .065, Z * .055, .078, INDIGO, 6, false, .048)
			f.rod(Z * .054, Z * .059, .044, glow, 6, true)
			if fine:
				f.lens(Z * .06, Z, .047, glow)
				for k in 3:
					var a = TAU * k / 3.
					f.box(Vector3(.116 * cos(a), .116 * sin(a), .009),
						Vector3(.079, .032, .027), TITANIUM, 0., Z * a)
				base()
				for s in [-1, 1]:
					f.print_plate(Vector3(s * .292, .499, .205), .062, Z * s * 1.1, .27, .33)
	return f.finish(parent)


func strut(parent, index, s):
	var arm = index < 2
	var upper = index % 2 == 0
	start(3 if arm else 5)
	if j in [Spec.SABLE, Spec.RELAY]:
		linkage(index, s)
		f.finish(parent)
		return
	var b = [.078, .066, .094, .069][j] * (1. if arm else 1.14)
	match j:
		0:
			f.rod(-X * b, X * b, b * 1.12, IRON, 12)
			if index != 0:
				drive_socket(X * b * s, b * .976, s * X)
			for t in [-1, 1]:
				piston(Vector3(.055 * t, -.029, -.047), Vector3(.072 * t, -.47, -.051), .031)
			f.rod(-Y * .03, -Y * .478, b * .73, S, 10)
			f.rod(-Y * .086, -Y * .362, b * 1.26, inlay, 12)
			for k in 4:
				f.rod(-Y * (.105 + .064 * k), -Y * (.139 + .064 * k), b * 1.32, [IRON, inlay, inlay, CU][k], 12)
			f.box(Vector3(0, -.214, .095), Vector3(.164, .286, .061), p, .023)
			vents(Vector3(0, -.284, .129), Vector3(.079, .024, .016), .053, 3, IRON)
			if fine and !upper:
				if index == 1:
					f.print_plate(Vector3(0, -.119, .127), .096)
				else:
					f.box(Vector3(0, -.124, .126), Vector3(.125, .012, .012), IRON)
				for i in 3:
					f.box(Vector3(0, -.278 + i * .053, .139), Vector3(.077, .006, .009), CU, 0., X * .38)
			f.rod(-Y * .411, -Y * .46, b * 1.07, IRON, 12)
			if index == 0:
				var axle = X * s
				f.rod(axle*-.133,axle*.11,.139,p,14,false,.163)
				f.rod(axle*.083,axle*.113,.166,IRON,14)
				f.rod(axle*.112,axle*.143,.172,inlay,14,false,.166)
				f.rod(axle*.142,axle*.158,.162,K,14,false,.155)
				drive_socket(axle*.157,.144,axle,true)
				if fine:
					f.rod(axle*.014,axle*.025,.159,CU,14)
					for t in [-1,1]:
						f.box(Vector3(-.052*s,.147,.058*t),Vector3(.171,.025,.048),IRON,.007,X*t*.39)
				for k in 4:
					f.box(
						Vector3(s * (.055 * k - .088), .037, .165),
						Vector3(.022, .115, .016),
						"f5c34b" if k % 2 else D,
						0,
						Vector3(.2, 0, -.397)
					)
			if index == 3:
				f.rod(Vector3(0, -.104, -.098), KNEE_INLET, .09, IRON, 10, false, .061)
				f.rod(KNEE_INLET, KNEE_PORT, .061, BRONZE, 12, false, .068)
				f.rod(KNEE_PORT+Y*.006, KNEE_PORT-Y*.003, .057, K, 12)
				f.ring(KNEE_PORT-Y*.005,.025,.013,glow,true,false,-.32,TAU,12)
				f.rod(Z*.065,Z*.113,.104,K,10,false,.092)
				f.box(Vector3(0.,-.013,.117),Vector3(.144,.153,.041),p,.018,X*-.14)
				vents(Vector3(0.,-.034,.137),Vector3(.091,.011,.014),.026,3,IRON)
		1:
			f.rod(-X * .078, X * .078, b, CARBON, 10)
			f.rod(Vector3.ZERO, -Y * .5, b * .69, G, 10)
			var width = 1. if arm else 1.17
			sweep(
				s,
				[
					[-.439, .042, .054, 0, .014],
					[-.29, .087 * width, .119, .012, .004],
					[-.146, .107 * width, .146, .021, -.021],
					[-.064, .06, .076, .008, 0]
				],
				inlay
			)
			sweep(
				s,
				[
					[-.386, .014, .026, .034, .072],
					[-.215, .066, .064, .061, .061],
					[-.121, .064, .082, .069, .009],
					[-.082, .031, .023, .081, -.038]
				],
				p
			)
			f.rod(Vector3(.043 * s, -.388, .074), Vector3(.097 * s, -.19, .114), .011, glow, 5, true)
			if index == 0:
				sweep(
					s,
					[
						[-.129, .047, .106, 0, .006],
						[.011, .133, .167, .023, 0],
						[.104, .096, .107, .099, -.064],
						[.201, .012, .016, .186, -.18]
					],
					inlay
				)
				f.rod(Vector3(.061 * s, .024, .152), Vector3(.18 * s, .186, -.129), .023, p, 6)
			if !upper:
				var tail = .449 if index == 3 else .294
				sweep(
					s,
					[
						[-.31, .012, .041, .027, -.078],
						[-.15, .077, .131, .054, -.187],
						[.081, .011, .031, .076, -tail]
					],
					p
				)
				f.rod(Vector3(.085 * s, -.142, -.167), Vector3(.079 * s, .079, -tail), .011, glow, 6, true)
				f.rod(Vector3(.052 * s, -.13, -.166), Vector3(.143 * s, -.13, -.166), .082, CARBON, 12)
				impeller(Vector3(.143 * s, -.13, -.166),s)
				if fine:
					for k in 3:
						f.rod(Vector3(.046 * s, -.218 - .028 * k, .13),
							Vector3(.088 * s, -.205 - .028 * k, .12), .006, CARBON, 5)
			f.rod(X*.071*s,X*.094*s,.054,TITANIUM,10,false,.041)
			f.rod(X*.093*s,X*.097*s,.026,CARBON,7)
		2:
			f.rod(-X * .11, X * .11, .097, IRON, 8)
			# Retaining wedge and the armourer's pin on the knee and hip.
			if index != 0:
				var axle = X*s
				f.rod(axle*.109,axle*.123,.079,K,8,false,.067)
				f.rod(axle*.121,axle*.136,.044,BR,6)
				f.box(axle*.136,Vector3(.006,.057,.015),IRON,0.,X*.37)
			f.box(-Y * .241, Vector3(.139, .49, .141), G, .023)
			for t in [-1, 1]:
				f.box(Vector3(.08 * t, -.245, -.061), Vector3(.044, .412, .092), BR, .011)
			for i in 2:
				f.box(
					Vector3(0, -.147 - .136 * i, .009),
					Vector3(b * 2.35, .174, b * 2.22),
					inlay if i else p,
					.026,
					Vector3(.17, 0, 0),
					1.08
				)
				bolt(Vector3(s * b * 1.17, -.146 - i * .131, .037), .024, X * s)
			if index == 3:
				# A swept greave ends clear of the metatarsal plates as
				# the knee drives forward. Recess the radiator into the
				# outer cheek and leave the ram visible below it.
				base(Vector3(.096 * s, -.106, .048), Vector3(.069, s * .89, -s * .038))
				f.plate(
					[-.111,.107, .087,.107, .126,.046, .082,-.182,
					.036,-.236, -.055,-.236, -.105,-.162, -.128,.051],
					-.017, .073, SLATE, .019
				)
				f.plate([-.092,.082, .071,.082, .101,.034, .078,-.061, -.086,-.078, -.105,.031], .052, .033, p, .011)
				f.plate([-.08,-.091, .065,-.076, .042,-.192, -.037,-.192], .054, .009, K, .004)
				for i in 3:
					f.box(Vector3(-.006, -.102 - .032 * i, .067), Vector3(.111 - .019 * i, .012, .017), BR, .002, X * .28)
				if fine:
					for side in [-1,1]:
						bolt(Vector3(.07 * side, .044, .084), .013)
					f.box(Vector3(0., -.211, .053), Vector3(.049, .008, .015), BR)
				base()
			elif !upper:
				# Laminated shield shell wraps around the outside of the forearm.
				base(Vector3(.109 * s, -.141, .061), Vector3(.021, s * .76, -s * .127))
				f.plate(
					[-.146, .161, .163, .161, .202, .079, .153, -.239, 0, -.331, -.131, -.225, -.192, .076],
					0,
					.081,
					SLATE,
					.026
				)
				f.plate([-.13, .132, .148, .132, .166, .064, .128, -.091, -.141, -.031], .078, .031, p)
				for i in 3:
					f.box(Vector3(0, -.108 - i * .044, .09), Vector3(.204 - i * .035, .019, .016), BR)
				base()
			if index == 0:
				f.box(Vector3(.018 * s, -.037, 0), Vector3(.342, .283, .362), SLATE, .045)
				f.box(Vector3(s * .042, .077, -.016), Vector3(.334, .081, .4), p, .023, Z*-.11*s)
				f.box(Vector3(.142 * s, -.049, .007), Vector3(.108, .218, .339), inlay, .026)
				vents(Vector3(0, -.081, .186), Vector3(.179, .017, .02), .046, 3, BR)
				f.print_plate(Vector3(.048 * s, .074, .186), .148, Z*-.11*s)
				vents(Vector3(.197 * s, -.078, -.009), Vector3(.018, .021, .199), .039, 3, SLATE)
				f.box(Vector3(0, .029, -.183), Vector3(.183, .025, .021), BR)
				for t in [-1, 1]:
					bolt(Vector3(.114 * t, .078-.013*t*s, .184))
		3:
			# Open parallelogram of narrow rails, with no central load-bearing post.
			for t in [-1, 1]:
				f.rod(Vector3(.041 * t, 0, 0), Vector3(.095 * t, -.238, -.016), .026, inlay, 6)
				f.rod(Vector3(.095 * t, -.238, -.016), Vector3(.031 * t, -.5, 0), .023, inlay, 6)
				f.rod(Vector3(.042 * t, -.061, .016), Vector3(.054 * t, -.376, .017), .008, glow, 5, true)
				base(Vector3(.077 * t, -.206, .005), Vector3(0, 0, t * .176))
				f.plate(
					[-.028, -.081, .017, -.169, .044, .074, 0, .151, -.039, .109],
					0,
					.068,
					p if t == s else INDIGO,
					.008
				)
				base()
			f.rod(-Y * .07, Y * .054, .063, INDIGO, 6)
			f.rod(-Y * .007, Y * .012, .066, glow, 6, true)
			f.rod(-X*.072,X*.072,.062,INDIGO,8)
			f.rod(X*.071*s,X*.079*s,.044,TITANIUM,8,false,.034)
			f.rod(X*.078*s,X*.082*s,.022,D,6)
			# One offset damper sits behind each open fork. In profile the
			# sleeve and exposed shaft remain visible through the rails.
			var start_pin = Vector3(0.,-.049,-.038)
			var end_pin = Vector3(0.,-.434,-.051)
			var shaft = .022 if arm else .029
			f.rod(start_pin,end_pin,shaft*.66,S,8)
			f.rod(start_pin,start_pin.lerp(end_pin,.56),shaft,INDIGO,8)
			f.rod(start_pin.lerp(end_pin,.5),start_pin.lerp(end_pin,.59),shaft*1.14,TITANIUM,9)
			f.rod(start_pin.lerp(end_pin,.83),end_pin,shaft,INDIGO,7)
			if fine:
				# Exposed paired pivots connect Vector's open rails.
				for t in [-1, 1]:
					var joint = Vector3(.095 * t, -.238, -.016)
					f.rod(joint + Z * .031, joint + Z * .054, .034, INDIGO, 5)
					f.rod(joint + Z * .052, joint + Z * .056, .016, glow, 5, true)
			if index == 0:
				for t in [-1, 1]:
					f.rod(Vector3(0, 0, .066 * t), Vector3(0, 0, .111 * t), .139, INDIGO, 6)
					f.rod(Vector3(0, 0, .112 * t), Vector3(0, 0, .117 * t), .088, p, 6)
					if fine:
						f.lens(Z * t * .119, Z * t, .062, glow)
					else:
						f.rod(Vector3(0, 0, .118 * t), Vector3(0, 0, .123 * t), .044, glow, 6, true)
				# The shoulder fairing follows the rail instead of passing
				# over the visor each time the elbow goes high.
				f.rod(Vector3(.079*s,-.099,-.059),Vector3(.228*s,.138,-.114),.051,TITANIUM,5,false,.023)
				f.rod(Vector3(.118*s,-.008,-.038),Vector3(.229*s,.141,-.111),.046,p,5,false,.021)
				f.rod(Vector3(.091*s,-.016,-.025),Vector3(.19*s,.099,-.073),.011,glow,5,true)
			if !upper:
				f.rod(-Y*.371,-Y*.454,.089,INDIGO,8,false,.074)
				f.rod(-Y*.414,-Y*.434,.082,TITANIUM,8)
				f.rod(-Y*.392,-Y*.401,.086,glow,8,true)
				for t in [-1,1]:
					f.rod(Vector3(.066*t,-.373,.036),Vector3(.033*t,-.466,.028),.02,p,5)
	f.finish(parent)


func glove(parent, s):
	start(4)
	if j in [Spec.SABLE, Spec.RELAY]:
		gauntlet(s)
		return f.finish(parent)
	if j == Spec.FLARE:
		# Forge X. Recessed amber sun behind a split ceramic knuckle.
		f.rod(-Z*.128,Z*.031,.096,IRON,12)
		f.rod(-Z*.065,Z*.055,.119,BRONZE,12)
		f.rod(Z*.021,Z*.184,.13,D,16,false,.118)
		for k in 3:
			var z = -.051+.027*k
			f.rod(Z*z,Z*(z+.011),.126,CU if k==1 else G,16)
		for k in 8:
			var a = k*TAU/8.
			var d = Vector3(cos(a),sin(a),0)
			f.box(d*.126+Z*.092,Vector3(.048,.089,.147),p if k%2==0 else G,.014,Z*a)
			f.box(d*.151+Z*.083,Vector3(.008,.027,.093),inlay,.003,Z*a)
			f.box(d*.123+Z*.173,Vector3(.049,.084,.043),CU,.008,Z*a)
			f.box(d*.122+Z*.198,Vector3(.036,.054,.009),IRON,.003,Z*a)
			if fine:
				bolt(d*.124+Z*.199,.011)
				for m in 3:
					f.box(d*.151+Z*(.048+m*.03),Vector3(.009,.051,.009),"ff6016",0.,Z*a,1,true)
		f.rod(Z*.171,Z*.202,.103,IRON,16)
		f.rod(Z*.2,Z*.205,.084,"ff400d",16,true)
		f.rod(Z*.205,Z*.208,.063,"ffac29",16,true)
		f.rod(Z*.208,Z*Spec.FLARE_PORT,.039,"fff7bc",12,true)
		f.ring(Z*.208,.089,.008,BR,false,true,0.,TAU,24)
		return f.finish(parent)
	f.rod(-Z * .128, Z * .071, [.106, .084, .112, .069][j], [BRONZE, CARBON, SLATE, INDIGO][j], 10)
	if j == 0:
		for i in 3:
			f.rod(-Z * (.029 * i), -Z * (.029 * i + .016), .121, CU if i != 1 else IRON, 10)
	if j in [0, 3]:
		for t in [-1, 1]:
			f.rod(Vector3(t * .056, 0, .031), Vector3(t * .056, 0, .114), .041, S, 8)
		f.finish(parent)
		start(4)
	match j:
		0:
			f.rod(Z * .036, Z * .112, .152, p, 10)
			f.rod(Z * .11, Z * .129, .151, CU, 10)
			if fine:
				for k in 12:
					var a = TAU * k / 12.
					f.box(Vector3(.151 * cos(a), .151 * sin(a), .073),
						Vector3(.011, .038, .058), IRON, 0., Z * a)
			for t in [-1, 1]:
				for q in [-1, 1]:
					f.rod(Vector3(.066 * t, .066 * q, .078), Vector3(.066 * t, .066 * q, .186), .061, G, 8)
					f.rod(Vector3(.066 * t, .066 * q, .184), Vector3(.066 * t, .066 * q, .21), .053, S, 8)
					bolt(Vector3(.066 * t, .066 * q, .207), .02)
					if fine:
						f.ring(Vector3(.066 * t, .066 * q, .211), .032, .007, IRON, false, true, 0., TAU, 12)
		1:
			f.fairing(
				[
					[-.121, .031, .067, 0, .021],
					[-.042, .114, .157, 0, .036],
					[.068, .107, .157, 0, .036],
					[.139, .052, .086, 0, -.062]
				],
				IVORY
			)
			sweep(
				s,
				[
					[-.079, .024, .044, .058, .081],
					[.046, .043, .15, .081, .017],
					[.158, .006, .027, .045, -.128]
				],
				p
			)
			for i in 3:
				f.ring(Vector3(0, 0, .123 - i * .035), .108 + i * .008, .013, glow, true, true, 0, TAU, 20)
			f.rod(Z * .171, Z * .192, .067, CARBON if fine else glow, 10, !fine)
			if fine:
				f.lens(Z * .194, Z, .062, glow)
		2:
			f.box(Vector3(.016 * s, 0, .014), Vector3(.282, .307, .246), SLATE, .039)
			f.box(Vector3(.139 * s, 0, .022), Vector3(.069, .278, .25), p, .028)
			for k in 4:
				var pos = Vector3(0, (k - 1.5) * .074, .146)
				f.box(pos, Vector3(.299, .072, .13), G, .014)
				f.box(pos + Z * .064, Vector3(.187, .048, .02), BR, .008)
				if fine:
					for side in [-1, 1]:
						f.box(pos + Vector3(.117 * side, 0, .065), Vector3(.016, .045, .008), IRON)
			for t in [-1, 1]:
				bolt(Vector3(.171 * s, .089 * t, 0), .026, s * X)
		3:
			for i in 3:
				var a = i * TAU / 3.
				var dir = Vector3(cos(a), sin(a), 0)
				var knuckle = dir * .125 + Z * .1
				f.rod(dir * .053, knuckle, .049, INDIGO, 5)
				f.rod(knuckle, dir * .084 + Z * .235, .047, p, 5, false, .014)
				f.rod(knuckle, dir * .066 + Z * .219, .029, TITANIUM, 5, false, .012)
			f.rod(Z * .069, Z * .169, .061, glow, 8, true, .031)
			f.ring(Z * .169, .063, .01, glow, true, true, 0, TAU, 16)
			if fine:
				f.lens(Z * .17, Z, .035, glow)
	return f.finish(parent)


func boot(parent, s):
	start(5)
	match j:
		Spec.SABLE, Spec.RELAY:
			sole(s)
		0:
			f.box(Vector3(0, -.089, .061), Vector3(.244, .071, .413), IRON, .014)
			for k in 5:
				f.box(Vector3(0, -.091, .23 - .083 * k), Vector3(.252, .05, .043), BRONZE)
			f.rod(-X * .097, X * .097, .094, G, 10)
			f.box(Vector3(0, .006, .177), Vector3(.237, .118, .181), p, .029)
			f.box(Vector3(0, -.031, .252), Vector3(.249, .072, .062), CU, .016)
			for t in [-1, 1]:
				piston(Vector3(.083 * t, .048, .161), Vector3(.089 * t, .092, -.088), .029)
				bolt(Vector3(.084 * t, -.029, .281))
			f.print_plate(Vector3(0, -.028, .285), .061, Vector3.ZERO, .641, .314)
		1:
			f.fairing(
				[[-.124, .069, .205, 0, .063], [-.086, .096, .244, 0, .066], [-.069, .093, .23, 0, .076]],
				CARBON
			)
			f.fairing(
				[
					[-.08, .099, .237, 0, .066],
					[-.009, .101, .21, 0, .071],
					[.043, .08, .124, 0, -.013],
					[.197, .01, .036, 0, -.238]
				],
				IVORY
			)
			sweep(
				s,
				[
					[-.064, .046, .179, .063, .078],
					[.018, .034, .149, .061, .03],
					[.15, .016, .027, .059, -.197]
				],
				p
			)
			f.rod(Vector3(s * .088, -.078, .239), Vector3(s * .091, -.073, -.131), .012, glow, 6, true)
		2:
			f.box(Vector3(0, -.07, .057), Vector3(.292, .099, .46), SLATE, .023)
			for k in 7:
				f.box(Vector3(0, -.087, .247 - .065 * k), Vector3(.306, .074, .042), K)
			for k in 3:
				f.box(
					Vector3(0, .048 - .029 * k, .042 + .089 * k),
					Vector3(.276, .122, .119),
					p if k == 1 else SLATE,
					.019
				)
				f.box(Vector3(.14 * s, .048 - .029 * k, .042 + .089 * k), Vector3(.021, .055, .064), BR, .008)
			f.box(Vector3(0, .024, -.104), Vector3(.247, .148, .118), G, .032)
		3:
			f.rod(-X * .063, X * .063, .081, INDIGO, 6)
			optic(X * .063 * s, .06, X * s)
			f.rod(Vector3(0, 0, -.021), HEEL_PORT, .061, TITANIUM, 5, false, .042)
			for t in [-1, 1]:
				var toe = Vector3(t * .089, -.085, .269)
				f.rod(Vector3(t * .032, .017, .009), toe, .048, INDIGO, 5, false, .028)
				f.rod(Vector3(t * .058, .049, .004), toe, .023, p, 5, false, .009)
				f.rod(Vector3(t * .056, -.102, .08), toe, .011, glow, 6, true)
				f.box(toe - Y * .011, Vector3(.069, .056, .091), TITANIUM, .014)
	f.finish(parent)

# Mantis armor overlaps from the spine out. Current has two hollow nacelles
# around an insulated central column. Local +Z points toward the opponent.
const GUN = "28282d"
const ROSE = "b57e63"
const BLUE = "19334a"
const NICKEL = "abc7ca"


func mask():
	if j == Spec.SABLE:
		f.shell([[-.146,.071,.096,.073],[-.015,.168,.182,.014],[.131,.176,.166,0],[.202,.078,.115,-.024]], GUN, 10)
		f.box(Vector3(0,.039,.18),Vector3(.32,.08,.102),D,.019)
		f.plate([-.162,.092,-.088,.188,.088,.188,.162,.092,0,.052],.105,.111,p)
		f.plate([-.067,.011,.067,.011,.046,-.131,0,-.153,-.046,-.131],.141,.076,G)
		vents(Vector3(0,-.105,.218),Vector3(.077,.009,.009),.023,4,D)
		for s in [-1,1]:
			f.box(Vector3(.083*s,.043,.232),Vector3(.14,.016,.009),glow,.003,Z*s*.16,1,true)
			f.box(Vector3(.082*s,.078,.224),Vector3(.171,.025,.032),ROSE,.006,Z*s*.16)
			f.plate([.166*s,.032,.066*s,-.026,.041*s,-.144,.149*s,-.083],.082,.112,p)
			f.rod(X*s*.143,X*s*.195,.086,GUN,10)
			f.rod(X*s*.195,X*s*.202,.061,ROSE,10)
			bolt(X*s*.202,.037,X*s)
			bolt(Vector3(.104*s,-.059,.194),.014)
			if fine:
				f.lens(Vector3(.053*s,.041,.236),Z,.014,glow)
				for k in 3:
					f.box(Vector3(.167*s,.113,-.066+.042*k),Vector3(.033,.07,.022),G,.006,X*.35)
	else:
		f.fairing([[-.14,.067,.104,0,.038],[-.076,.148,.157,0,.029],[.092,.172,.177,0,-.012],[.173,.148,.157,0,-.024],[.207,.075,.102,0,-.038]],p,16)
		f.box(Vector3(0,.032,.148),Vector3(.275,.161,.103),BLUE,.041)
		f.box(Vector3(0,.026,.186),Vector3(.248,.141,.039),D,.019)
		for s in [-1,1]:
			optic(Vector3(.057*s,.028,.2),.052)
			f.rod(X*.141*s,X*.178*s,.09,BLUE,14)
			f.rod(X*.178*s,X*.19*s,.078,NICKEL,16)
			f.rod(X*.19*s,X*.194*s,.055,K,16)
			f.rod(X*.194*s,X*.199*s,.041,p,14)
			tube([Vector3(.165*s,-.049,0),Vector3(.145*s,-.099,.101),Vector3(.073*s,-.104,.145)],.019,NICKEL)
			f.box(Vector3(.125*s,.117,.091),Vector3(.063,.034,.156),NICKEL,.01,X*.26)
		f.box(Vector3(0,-.086,.164),Vector3(.147,.083,.061),BLUE,.022)
		vents(Vector3(0,-.103,.196),Vector3(.087,.009,.007),.021,3,NICKEL)
	f.print_plate(Vector3(0,.134,.218 if j==Spec.SABLE else .166),.082)


func breastplate(parent):
	if j == Spec.SABLE:
		f.shell([[.025,.146,.114,0],[.23,.287,.178,0],[.39,.369,.197,0],[.545,.214,.143,-.019]],GUN,10)
		for s in [-1,1]:
			for k in 3:
				base(Vector3(0,.31-.091*k,.135-.021*k),Vector3(.09,.17*s,0))
				var w = .338-.044*k
				f.plate([.025*s,.052,w*s,.133,(w-.035)*s,.007,.084*s,-.071,.025*s,-.039],0,.091,p if k!=1 else GUN)
				f.rod(Vector3(.085*s,-.049,.094),Vector3((w-.03)*s,.026,.094),.009,ROSE,6)
				bolt(Vector3((w-.07)*s,.055,.092),.012)
			base()
			f.box(Vector3(.228*s,.452,.089),Vector3(.324,.11,.235),p,.03,Z*s*.216)
			f.box(Vector3(.218*s,.457,.215),Vector3(.238,.044,.024),K,.006,Z*s*.216)
			for k in 5:
				f.box(Vector3((.149+.036*k)*s,.445+k*.007,.23),Vector3(.018,.038,.012),ROSE,.003,Z*s*-.28)
			f.box(Vector3(.226*s,.339,-.152),Vector3(.159,.321,.104),p,.028,Z*s*-.208)
			vents(Vector3(.213*s,.276,-.207),Vector3(.084,.017,.017),.04,5,K)
		f.plate([-.109,.445,.109,.445,.058,.261,0,.215,-.058,.261],.159,.088,GUN)
		f.print_plate(Vector3(0,.362,.249),.123,Vector3.ZERO,.016,.26)
		f.box(Vector3(0,.276,.25),Vector3(.075,.016,.016),glow,.003,Vector3.ZERO,1,true)
	else:
		f.fairing([[.014,.1,.132,0,.015],[.226,.218,.193,0,.019],[.437,.321,.173,0,0],[.549,.192,.141,0,-.02]],BLUE,16)
		for s in [-1,1]:
			sweep(s,[[.073,.045,.086,.128,0],[.208,.095,.173,.181,.022],[.414,.122,.203,.228,.018],[.518,.109,.165,.233,-.016],[.554,.073,.098,.218,-.025]],p)
			f.box(Vector3(.197*s,.366,.201),Vector3(.12,.201,.041),BLUE,.019,Z*s*-.224)
			for k in 4:
				f.box(Vector3((.176+.009*k)*s,.302+.041*k,.223),Vector3(.088,.012,.008),NICKEL,.003,Z*s*-.224)
			tube([Vector3(.105*s,.114,.122),Vector3(.133*s,.189,.189),Vector3(.16*s,.249,.19)],.018,NICKEL)
			f.rod(Vector3(.194*s,.155,-.139),Vector3(.24*s,.467,-.14),.073,NICKEL,12)
			f.rod(Vector3(.194*s,.2,-.146),Vector3(.235*s,.406,-.15),.08,BLUE,12)
			for k in 3:
				f.ring(Vector3((.205+.008*k)*s,.251+.05*k,-.146),.084,.008,glow,true,false,0,TAU,16)
		f.rod(Vector3(0,.322,.11),Vector3(0,.322,.221),.124,NICKEL,16)
		f.rod(Vector3(0,.322,.219),Vector3(0,.322,.247),.109,BLUE,16)
		f.print_plate(Vector3(0,.322,.25),.138,Vector3.ZERO,.016,.26)
	# Put the active leaves under the destructible torso, not the skeleton.
	var shell = f.finish(parent)
	for s in [-1,1]:
		start(1)
		if j == Spec.SABLE:
			f.plate([.134*s,.093,.37*s,.101,.34*s,.008,.176*s,-.078],-.063,.08,GUN)
			f.rod(Vector3(.156*s,.071,.024),Vector3(.347*s,.071,.024),.009,glow,6,true)
			# Rear vanes pivot about a central spine.
			moving_panel(shell).position = Vector3(0,.346,-.205)
		else:
			f.ring(Vector3.ZERO,.092,.01,glow,true,true,s*PI*.5-.99,1.98,18)
			moving_panel(shell).position = Vector3(0,.322,.252)
	return shell


func powerplant(parent):
	f.rod(Y*.029,Y*.51,.113,K,12)
	for s in [-1,1]:
		piston(Vector3(.116*s,.071,-.056),Vector3(.166*s,.455,-.027),.042)
		tube([Vector3(.106*s,.093,.035),Vector3(.153*s,.17,.054),Vector3(.153*s,.326,.047),Vector3(.139*s,.453,.018)],.018,trim)
	f.rod(Y*.25,Y*.25+Z*.153,.139,GUN if j==Spec.SABLE else BLUE,14)
	f.ring(Vector3(0,.25,.154),.131,.016,trim,false,true,0,TAU,24)
	f.finish(parent)
	start(2)
	optic(Vector3.ZERO,.058)
	var n = 6 if j==Spec.SABLE else 3
	for i in n:
		var a = i*TAU/n
		if j==Spec.SABLE:
			f.box(Vector3(.087*cos(a),.087*sin(a),.009),Vector3(.063,.031,.023),ROSE,.007,Z*(a+.42))
		else:
			f.ring(Vector3.ZERO,.092,.017,glow,true,true,a,1.71,14)
			f.ring(Vector3.ZERO,.067,.007,NICKEL,false,true,a+.27,1.71,14)


func linkage(index, s):
	var upper = index%2==0
	var arm = index<2
	var r = .083 if arm else .094
	var axis = X*s
	f.rod(-axis*r,axis*r,r*1.12,K,12)
	f.rod(-Y*.03,-Y*.491,r*.61,G,10)
	piston(Vector3(0,-.034,-.062),Vector3(0,-.455,-.064),.031)
	if j==Spec.SABLE:
		f.rod(axis*r,axis*(r+.034),r,GUN,10)
		f.rod(axis*(r+.034),axis*(r+.046),r*.69,ROSE,10)
		bolt(axis*(r+.047),.03,axis)
		f.box(-Y*.238,Vector3(r*1.97,.319,r*2.),GUN,.024)
		for k in 3:
			var w = r*(1.36-.106*k)
			base(Vector3(0,-.168-.091*k,r*.48),Vector3(-.14,0,0))
			f.plate([-w,.076,w,.076,w*.87,-.022,0,-.083,-w*.87,-.022],0,r*.98,p if k!=1 or !upper else GUN)
			f.rod(Vector3(-w*.74,.039,r),Vector3(w*.74,.039,r),.008,trim if k==1 else K,6)
		base()
		for t in [-1,1]:
			var offset = (.104 + .013*t)*s
			f.rod(Vector3(offset,-.113,.056*t),Vector3(offset,-.37,-.056*t),.013,ROSE,6)
			for end in [-1,1]:
				var y = -.113 if end == 1 else -.37
				var point = Vector3(0.,y,.056*end*t)
				f.rod(point+axis*.077,point+axis*.124,.02,GUN,6)
		var cross_pin = Vector3(0.,-.2415,0.)
		f.rod(cross_pin+axis*.083,cross_pin+axis*.136,.026,GUN,8)
		f.rod(cross_pin+axis*.136,cross_pin+axis*.14,.013,ROSE,6)
		if index==0 or index==3:
			f.box(Vector3(0,0,.066),Vector3(.253,.202,.165),p,.038,X*-.129)
			f.box(Vector3(0,.021,.149),Vector3(.166,.072,.018),GUN,.007)
			f.print_plate(Vector3(0,.021,.16),.14)
	else:
		var axle = .136 if index == 0 or index == 3 else r+.022
		f.rod(axis*r,axis*axle,r*.97,NICKEL,14)
		drive_socket(axis*(axle-.001),r*.76,axis)
		for t in [-1,1]:
			piston(Vector3(.056*t,-.029,.036),Vector3(.07*t,-.476,.03),.029)
		var b = r*(1.29 if upper else 1.18)
		f.fairing([[-.42,b*.6,.06,0,0],[-.353,b,.088,0,.01],[-.212,b*1.03,.124,0,.024],[-.097,b*.88,.098,0,.015],[-.069,b*.51,.068,0,0]],p)
		f.box(Vector3(0,-.233,.131),Vector3(.096,.177,.034),BLUE,.016)
		f.box(Vector3(0,-.229,.149),Vector3(.014,.116,.008),glow,.003,Vector3.ZERO,1,true)
		if index==0 or index==3:
			f.rod(-Z*.031,Z*.096,.134,BLUE,14)
			f.rod(Z*.095,Z*.121,.123,p,16,false,.101)
			f.rod(Z*.121,Z*.127,.081,K,16)
			if index == 0:
				f.ring(Z*.13,.063,.007,glow,true,true,-.6,4.14,18)
				bolt(Z*.128,.036)
			else:
				vents(Vector3(0,-.034,.13),Vector3(.098,.014,.008),.034,3,NICKEL)
		if fine:
			for k in 3:
				f.ring(-Y*(.37+k*.037),.087-.006*k,.008,NICKEL,false,false,0,TAU,16)
	if fine:
		for t in [-1,1]:
			bolt(Vector3(.054*t,-.133,.128),.012)


func gauntlet(s):
	f.rod(-Z*.128,Z*.071,.099,K,12)
	for k in 3:
		f.rod(Z*(-.073+.028*k),Z*(-.057+.028*k),.112,trim if k==1 else G,12)
	if j==Spec.SABLE:
		f.box(Z*.064,Vector3(.26,.253,.211),GUN,.047)
		f.box(Vector3(.054*s,0,.072),Vector3(.186,.293,.211),p,.036,Y*s*.13)
		for k in 4:
			var y = (k-1.5)*.069
			var z = .164-.021*absf(y)/.104
			f.box(Vector3(0,y,z),Vector3(.234,.068,.087),ROSE,.015)
			f.box(Vector3(0,y,z+.04),Vector3(.137,.041,.018),GUN,.008)
		f.box(Vector3(-.114*s,-.04,.061),Vector3(.097,.109,.166),p,.024,X*.43)
	else:
		f.rod(Z*.012,Z*.151,.138,BLUE,16,false,.123)
		f.rod(Z*.144,Z*.178,.127,NICKEL,16,false,.113)
		f.rod(Z*.177,Z*.203,.098,K,14,false,.085)
		for k in 6:
			var a = k*PI/3.
			var d = Vector3(cos(a),sin(a),0)
			f.box(d*.121+Z*.082,Vector3(.048,.102,.136),p,.016,Z*a)
			f.box(d*.144+Z*.083,Vector3(.007,.045,.072),NICKEL,.003,Z*a)
		f.ring(Z*.204,.067,.009,glow,true,true,0,TAU,24)
		bolt(Z*.204,.038)


func sole(s):
	var sable = j==Spec.SABLE
	var w = .243 if sable else .214
	f.box(Vector3(0,-.088,.062),Vector3(w,.052,.408),K,.016)
	for k in 6:
		f.box(Vector3(0,-.111,.238-k*.069),Vector3(w,.028,.049),GUN if sable else BLUE,.006)
	f.rod(-X*.089,X*.089,.085,G,12)
	if sable:
		for k in 3:
			f.box(Vector3(0,.017-.021*k,.058+.081*k),Vector3(w,.129,.117),p if k<2 else ROSE,.021,X*.173)
		f.box(Vector3(0,-.025,-.094),Vector3(w,.135,.117),GUN,.023)
	else:
		f.fairing([[-.083,.101,.203,0,.068],[-.031,.109,.193,0,.072],[.023,.095,.137,0,.038],[.079,.062,.105,0,-.015]],p)
		f.box(Vector3(0,-.039,-.093),Vector3(.216,.104,.104),NICKEL,.018)
		for k in 3:
			f.box(Vector3(0,.023-.018*k,.107+.043*k),Vector3(.163,.029,.021),BLUE,.007,X*.32)
	f.rod(X*.087*s,X*.119*s,.072,trim,12)
	bolt(X*.119*s,.042,X*s)
