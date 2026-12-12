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
var p
var f
var glow
var trim
var kit
var actuator
var j


func _init(spec, paint):
	p = paint
	kit = spec


func start(slot):
	j = kit[slot]
	f = Forge.new()
	glow = ["ff922e", "19faff", "ffcd48", "b788ff"][j]
	trim = [CU, W, BR, "b2bed1"][j]


func base(pos = Vector3.ZERO, rot = Vector3.ZERO):
	f.trans = Transform3D(Basis.from_euler(rot), pos)


func bolt(pos, r = .019, axis = Z):
	f.rod(pos, pos + axis * .008, r, D, 8)
	f.rod(pos + axis * .008, pos + axis * .012, r * .61, S, 6)


func optic(pos, r, axis = Z):
	f.rod(pos, pos + axis * .022, r, D, 12)
	f.rod(pos + axis * .022, pos + axis * .029, r * .81, trim, 12)
	f.rod(pos + axis * .029, pos + axis * .038, r * .65, K, 12)
	f.rod(pos + axis * .038, pos + axis * .041, r * .51, glow, 12, true)
	f.rod(pos + axis * .041, pos + axis * .043, r * .28, "f2ffff", 10, true)


func piston(a, b, r):
	var d = b - a
	f.rod(a, b, r * .63, S, 8)
	f.rod(a, a + d * .59, r, K, 8)
	for t in [.1, .48]:
		f.rod(a + d * t, a + d * (t + .081), r * 1.14, trim, 8)
	f.rod(a + d * .86, b, r, G, 8)


func pelvis(parent):
	start(5)
	f.shell(
		[[-.114, .186, .121, .016], [-.038, .267, .172, 0], [.079, .246, .151, 0], [.109, .168, .126, 0]], K
	)
	f.plate([-.129, .065, .129, .065, .078, -.084, -.078, -.084], .142, .052, G)
	for s in [-1, 1]:
		f.box(Vector3(s * .23, .016, 0), Vector3(.082, .154, .253), p, .029, Vector3(0, 0, -s * .13))
		bolt(Vector3(s * .273, .025, .02), .041, X * s)
		f.box(Vector3(s * .067, .026, .197), Vector3(.085, .021, .009), trim)
	f.finish(parent)


func core(parent):
	start(2)
	f.rod(Y * .083, Y * .52, .112, D, 12)
	f.shell([[.317, .138, .117, 0], [.38, .175, .139, 0], [.466, .213, .148, 0], [.519, .218, .153, 0]], K)
	for i in 3:
		f.box(Vector3(0, .369 + i * .053, .145), Vector3(.204 + .048 * i, .036, .034), G, .008)
	for i in 5:
		f.rod(Y * (.133 + i * .059), Y * (.17 + i * .059), .139, G, 12)
	for s in [-1, 1]:
		piston(Vector3(.129 * s, .07, -.069), Vector3(.172 * s, .56, -.058), .039)
		f.rod(Vector3(.124 * s, .134, .038), Vector3(.155 * s, .524, .071), .028, trim, 8)
	match j:
		0:
			optic(Vector3(0, .252, .132), .125)
			f.finish(parent)
			start(2)
			for i in 10:
				var a = i * TAU / 10
				f.box(
					Vector3(.105 * sin(a), .105 * cos(a), 0),
					Vector3(.021, .044, .023),
					CU,
					0,
					Vector3(0, 0, -a + .36)
				)
		1:
			for i in 3:
				var x = (i - 1) * .095
				f.rod(Vector3(x, .153, .143), Vector3(x, .35, .143), .04, G, 8)
				f.rod(Vector3(x, .181, .143), Vector3(x, .322, .143), .042, glow, 8, true)
				for k in 3:
					f.rod(Vector3(x, .196 + .042 * k, .143), Vector3(x, .211 + .042 * k, .143), .046, K, 8)
			f.finish(parent)
			start(2)
			for i in 3:
				f.box(Vector3((i - 1) * .095, 0, .027), Vector3(.073, .017, .02), W, 0, Vector3.ZERO, 1, true)
		2:
			for i in 3:
				f.box(Vector3(0, .168 + i * .077, .136), Vector3(.325 + i * .04, .071, .104), p, .018)
				f.box(Vector3(0, .17 + i * .077, .192), Vector3(.161, .017, .009), D)
				for s in [-1, 1]:
					bolt(Vector3(.124 * s, .17 + i * .077, .19), .012)
			f.finish(parent)
			start(2)
			for i in 2:
				f.box(Vector3(.192 * (2 * i - 1), 0, .045), Vector3(.024, .121, .024), BR, .004)
				f.box(
					Vector3(.192 * (2 * i - 1), .012, .059),
					Vector3(.024, .022, .008),
					glow,
					0,
					Vector3.ZERO,
					1,
					true
				)
		3:
			optic(Vector3(0, .25, .144), .064)
			f.finish(parent)
			start(2)
			for i in 3:
				base(Vector3.ZERO, Vector3(.37 * i, -.44 * i, 0))
				f.ring(Vector3.ZERO, .121 - i * .022, .015, glow if i == 1 else W, true, true, 0, TAU, 24)
	actuator = f.finish(parent)
	actuator.position = Vector3(0, .25, .162)


func head(parent):
	start(0)
	f.shell(
		[
			[-.143, .085, .102, .013],
			[-.088, .151, .142, .017],
			[.073, .166, .164, .015],
			[.15, .122, .125, 0]
		],
		K
	)
	f.box(Vector3(0, .023, .127), Vector3(.265, .093, .092), D, .025)
	for s in [-1, 1]:
		bolt(Vector3(.151 * s, .026, 0), .049, X * s)
	f.finish(parent)
	start(0)
	match j:
		0:
			f.shell([[.063, .192, .208, 0], [.142, .174, .194, -.01], [.199, .116, .147, -.026]], p, 10)
			f.box(Vector3(0, .18, -.034), Vector3(.073, .057, .322), G, .014, Vector3(.11, 0, 0))
			for s in [-1, 1]:
				f.box(
					Vector3(s * .089, .071, .178),
					Vector3(.18, .044, .072),
					p,
					.013,
					Vector3(0, .19 * s, .143 * s)
				)
				f.box(
					Vector3(s * .072, .03, .184),
					Vector3(.128, .025, .018),
					"55efff",
					0,
					Vector3(0, 0, .114 * s),
					1,
					true
				)
				optic(Vector3(.152 * s, .021, -.021), .083, s * X)
				f.rod(Vector3(s * .14, -.024, .063), Vector3(s * .081, -.126, .165), .027, CU, 8)
			f.plate([-.105, -.019, .105, -.019, .07, -.147, -.07, -.147], .121, .072, G)
			for i in 5:
				f.box(Vector3(.032 * (i - 2), -.079, .194), Vector3(.015, .083, .01), D)
		1:
			f.shell([[.057, .154, .206, -.024], [.137, .163, .199, -.05], [.212, .064, .147, -.098]], p, 14)
			f.plate([-.166, .081, 0, .041, .166, .081, .123, .001, 0, -.061, -.123, .001], .16, .031, D)
			for s in [-1, 1]:
				f.box(
					Vector3(.078 * s, .016, .196),
					Vector3(.156, .032, .018),
					glow,
					0,
					Vector3(0, 0, s * .351),
					1,
					true
				)
				f.rod(Vector3(.157 * s, .038, -.015), Vector3(.227 * s, .262, -.304), .054, W, 6, false, .009)
				f.rod(Vector3(.165 * s, -.045, .074), Vector3(.155 * s, .051, -.32), .077, p, 6, false, .023)
			f.plate([-.065, -.028, .065, -.028, 0, -.158], .15, .092, W)
		2:
			f.box(Vector3(0, .057, -.019), Vector3(.408, .29, .357), G, .056)
			f.plate(
				[-.188, .124, -.109, .217, .109, .217, .188, .124, .126, -.142, 0, -.185, -.126, -.142],
				.152,
				.061,
				p
			)
			f.plate(
				[
					-.143,
					.097,
					.143,
					.097,
					.113,
					.034,
					.027,
					.014,
					.023,
					-.113,
					-.023,
					-.113,
					-.027,
					.014,
					-.113,
					.034
				],
				.213,
				.016,
				D,
				.004
			)
			f.box(Vector3(0, .064, .232), Vector3(.203, .023, .012), glow, 0, Vector3.ZERO, 1, true)
			for s in [-1, 1]:
				f.box(
					Vector3(s * .183, .025, 0), Vector3(.083, .32, .271), p, .026, Vector3(.075, 0, -.16 * s)
				)
				for i in 3:
					bolt(Vector3(s * .22, .099 - i * .087, 0), .022, s * X)
				bolt(Vector3(.111 * s, .135, .215), .015)
		3:
			f.rod(-Z * .185 + Y * .037, Z * .165 + Y * .037, .16, G, 10, false, .135)
			optic(Vector3(0, .043, .169), .126)
			for s in [-1, 1]:
				f.box(
					Vector3(.15 * s, .049, -.059),
					Vector3(.061, .291, .322),
					p,
					.021,
					Vector3(-.25, 0, .103 * s)
				)
				f.rod(
					Vector3(.152 * s, .143, -.115), Vector3(.217 * s, .305, -.203), .016, trim, 6, false, .006
				)
				f.box(
					Vector3(.145 * s, -.04, .132),
					Vector3(.035, .158, .061),
					glow,
					0,
					Vector3(0, 0, -s * .414),
					1,
					true
				)
	return f.finish(parent)


func chest(parent):
	start(1)
	f.shell(
		[[.045, .148, .131, 0], [.214, .274, .18, 0], [.438, .361, .201, -.012], [.562, .246, .141, -.017]], K
	)
	f.rod(Y * .462, Y * .793, .096, G, 12)
	for k in 5:
		f.box(Vector3(0, .232 + k * .06, -.21), Vector3(.128, .047, .046), G, .011)
	for s in [-1, 1]:
		f.rod(Vector3(s * .098, .509, -.105), Vector3(s * .299, .47, -.137), .026, trim, 8)
		for y in [.29, .42]:
			f.box(Vector3(s * .192, y, -.217), Vector3(.073, .021, .022), glow, 0, Vector3.ZERO, 1, true)
	for i in 4:
		f.rod(Y * (.557 + i * .043), Y * (.577 + i * .043), .11, D, 12)
	for s in [-1, 1]:
		piston(Vector3(s * .163, .35, 0), Vector3(s * .49, .413, 0), .091)
		piston(Vector3(.162 * s, .102, .086), Vector3(s * .317, .399, .063), .043)
		f.box(Vector3(.16 * s, .341, -.152), Vector3(.133, .351, .122), G, .037, Vector3(0, 0, -s * .26))
		for q in 5:
			f.box(Vector3(s * (.139 + q * .012), .248 + q * .049, -.222), Vector3(.118, .026, .025), D)
	f.finish(parent)
	start(1)
	for s in [-1, 1]:
		base(Vector3(0, 0, 0), Vector3(0, .18 * s, 0))
		match j:
			0:
				f.plate(
					[
						s * .036,
						.487,
						s * .142,
						.56,
						s * .382,
						.529,
						s * .39,
						.381,
						s * .14,
						.283,
						s * .036,
						.333
					],
					.103,
					.159,
					p,
					.032
				)
				for k in 4:
					f.box(
						Vector3(s * (.176 + k * .041), .445, .267),
						Vector3(.021, .112, .014),
						D,
						0,
						Vector3(0, 0, -.364 * s)
					)
				f.box(
					Vector3(s * .213, .334, .257),
					Vector3(.215, .023, .014),
					"86faff",
					0,
					Vector3(0, 0, .349 * s),
					1,
					true
				)
				for k in 2:
					f.rod(
						Vector3(.252 * s, .334, -.161 - k * .065),
						Vector3(.252 * s, .612, -.226 - k * .065),
						.041,
						CU,
						10
					)
					f.rod(
						Vector3(.252 * s, .613, -.226 - k * .065),
						Vector3(.252 * s, .638, -.232 - k * .065),
						.038,
						D,
						10
					)
				bolt(Vector3(.106 * s, .444, .264))
			1:
				for i in 3:
					base(Vector3(0, -.085 * i, -.027 * i), Vector3(0, .215 * s, 0))
					f.plate(
						[s * .023, .337, s * .375, .593, s * .463, .561, s * .337, .39, s * .051, .249],
						.188,
						.07,
						p if i != 1 else W,
						.015
					)
					f.box(
						Vector3(.211 * s, .364, .26),
						Vector3(.248, .014, .014),
						glow,
						0,
						Vector3(0, 0, .485 * s),
						1,
						true
					)
				base()
				f.rod(Vector3(.205 * s, .361, -.161), Vector3(.41 * s, .657, -.24), .074, W, 5, false, .012)
			2:
				f.box(
					Vector3(.224 * s, .414, .129),
					Vector3(.33, .311, .294),
					p,
					.041,
					Vector3(0, .12 * s, .059 * s)
				)
				for i in 3:
					f.box(Vector3(.233 * s, .365 + i * .049, .293), Vector3(.214, .035, .038), K, .008)
				for k in [-1, 1]:
					bolt(Vector3(.343 * s, .403 + k * .116, .272), .021)
				f.box(Vector3(.229 * s, .563, .037), Vector3(.287, .062, .293), trim, .016)
			3:
				f.plate(
					[s * .059, .233, s * .242, .561, s * .386, .563, s * .329, .305, s * .167, .103],
					.114,
					.122,
					p,
					.027
				)
				for q in 2:
					f.box(
						Vector3((.162 + .066 * q) * s, .357, .245),
						Vector3(.032, .326, .032),
						glow if !q else W,
						0,
						Vector3(0, 0, -.456 * s),
						1,
						true
					)
				optic(Vector3(.257 * s, .454, -.247), .097, -Z)
	base()
	match j:
		0:
			f.box(Vector3(0, .364, .23), Vector3(.135, .288, .089), G, .031)
			for i in 4:
				f.box(Vector3(0, .289 + i * .049, .278), Vector3(.091, .023, .016), CU)
		1:
			optic(Vector3(0, .331, .181), .067)
		2:
			f.plate([-.139, .458, 0, .579, .139, .458, .106, .23, 0, .143, -.106, .23], .223, .092, G)
			optic(Vector3(0, .377, .317), .087)
		3:
			f.rod(Vector3(0, .15, .182), Vector3(0, .525, .182), .052, glow, 8, true)
	return f.finish(parent)


func strut(parent, index, s):
	var arm = index < 2
	var upper = index % 2 == 0
	start(3 if arm else 5)
	var b = [.079, .066, .094, .069][j] * (1. if arm else 1.14)
	# Exposed steel links and a small coaxial bearing remain visible between plates.
	f.rod(Vector3.ZERO, -Y * .49, b * .74, D, 10)
	for t in [-1, 1]:
		piston(Vector3(.047 * t, -.046, -.036), Vector3(.069 * t, -.461, -.041), .027)
	f.rod(-X * b, X * b, b * 1.14, G, 12)
	optic(X * b * s, b * .892, s * X)
	for q in [1, 2]:
		f.rod(-Y * (.421 + q * .029), -Y * (.438 + q * .029), b * 1.01, S if q == 1 else K, 10)
	match j:
		0:
			f.rod(-Y * .101, -Y * .385, b * 1.09, G, 10)
			for k in 4:
				f.rod(-Y * (.116 + .069 * k), -Y * (.144 + .069 * k), b * 1.17, CU, 10)
			f.plate(
				[-.063, -.102, .069, -.102, .092, -.198, .062, -.383, -.061, -.368, -.084, -.194],
				.058,
				.064,
				p
			)
			f.box(Vector3(0, -.244, .125), Vector3(.052, .15, .014), D)
			for k in 3:
				f.box(Vector3(0, -.219 - .034 * k, .136), Vector3(.038, .013, .012), S)
			if index == 3:
				f.rod(Vector3(0, -.115, -.098), Vector3(0, -.339, -.148), .079, G, 10, false, .065)
				f.rod(Vector3(0, -.34, -.148), Vector3(0, -.379, -.157), .065, glow, 10, true)
		1:
			f.shell(
				[
					[-.423, .05, .058, .02],
					[-.27, b * 1.24, .117, .016],
					[-.128, b * 1.49, .128, 0],
					[-.073, .06, .076, 0]
				],
				p
			)
			for t in [-1, 1]:
				f.rod(Vector3(.066 * t, -.214, 0), Vector3(.141 * t, -.062, -.162), .055, W, 5, false, .009)
				f.rod(Vector3(.038 * t, -.374, .086), Vector3(.059 * t, -.185, .127), .012, glow, 5, true)
		2:
			for k in 3:
				var y = -.149 - .099 * k
				f.box(
					Vector3(0, y, .031),
					Vector3(b * 2.35, .116, b * 2.),
					p if k != 1 else G,
					.025,
					Vector3(.14, 0, 0),
					1.18
				)
				bolt(Vector3(s * b * 1.17, y, .044), .019, X * s)
			if !upper:
				base(Vector3(s * .121, -.241, 0), Vector3(0, s * PI / 2, 0))
				f.plate([-.13, .202, .13, .202, .091, -.122, 0, -.208, -.091, -.122], 0, .052, p)
				for k in 3:
					f.box(Vector3(0, .053 - k * .044, .054), Vector3(.147, .022, .013), trim)
				base()
		3:
			for t in [-1, 1]:
				f.box(Vector3(.08 * t, -.253, 0), Vector3(.043, .329, .136), p, .015, Vector3(0, 0, .074 * t))
				f.rod(Vector3(.063 * t, -.364, .086), Vector3(.08 * t, -.098, .086), .012, glow, 6, true)
			f.rod(-Y * .133, -Y * .307, .057, trim, 10)
			for k in 3:
				f.rod(-Y * (.159 + k * .051), -Y * (.174 + k * .051), .059, D, 10)
	if index == 0:
		match j:
			0:
				f.shell(
					[
						[-.093, .138, .136, 0],
						[.049, .171, .172, 0],
						[.139, .132, .146, 0],
						[.17, .064, .083, 0]
					],
					p,
					10
				)
				optic(X * .155 * s, .088, X * s)
				for k in 2:
					f.box(
						Vector3(s * (.012 + k * .045), .024, .164 - k * .01),
						Vector3(.022, .143, .014),
						W,
						0,
						Vector3(.06, .18 * s, 0)
					)
			1:
				base(Vector3(0, .04, 0), Vector3(-.571, 0, -s * .525))
				f.shell([[-.145, .076, .133, .012], [.051, .138, .174, 0], [.244, .022, .06, -.113]], p)
				f.rod(Vector3(0, .01, .169), Vector3(0, .213, -.013), .018, W, 6)
			2:
				f.box(Vector3(s * .018, .02, 0), Vector3(.331, .311, .374), p, .057, Vector3(0, 0, -s * .119))
				f.box(Vector3(.165 * s, -.056, 0), Vector3(.053, .277, .318), G, .021)
				optic(.192 * s * X, .096, X * s)
				for k in 3:
					f.box(Vector3(0, .081 - .052 * k, .187), Vector3(.199, .023, .023), D)
			3:
				for t in [-1, 1]:
					f.box(
						Vector3(0, .055, t * .116),
						Vector3(.263, .25, .063),
						p,
						.021,
						Vector3(.31 * t, 0, -s * .49)
					)
				f.rod(Vector3(0, 0, -.134), Vector3(0, 0, .134), .113, G, 12)
				optic(Z * .135, .074)
	if index == 3:
		base()
		match j:
			0:
				optic(Vector3(0, 0, .099), .103)
			1:
				f.plate([-.093, .073, 0, .206, .093, .073, 0, -.107], .071, .058, W)
			2:
				f.box(Vector3(0, .012, .082), Vector3(.267, .203, .156), G, .039, Vector3.ZERO, 1.21)
			3:
				f.rod(Vector3(0, -.12, .1), Vector3(0, .135, .1), .027, glow, 8, true)
	f.finish(parent)


func glove(parent, s):
	start(4)
	f.box(Vector3(0, 0, -.033), Vector3(.197, .211, .183), K, .038)
	f.rod(-Z * .128, Z * .071, .108, G, 10)
	if j in [0, 3]:
		for t in [-1, 1]:
			f.rod(Vector3(t * .056, 0, .031), Vector3(t * .056, 0, .114), .041, S, 8)
		f.finish(parent)
		start(4)
	match j:
		0:
			f.rod(Z * .036, Z * .112, .152, p, 10)
			f.rod(Z * .11, Z * .129, .151, CU, 10)
			for t in [-1, 1]:
				for q in [-1, 1]:
					f.rod(Vector3(.066 * t, .066 * q, .078), Vector3(.066 * t, .066 * q, .186), .061, G, 8)
					f.rod(Vector3(.066 * t, .066 * q, .184), Vector3(.066 * t, .066 * q, .21), .053, S, 8)
					bolt(Vector3(.066 * t, .066 * q, .207), .02)
		1:
			f.shell([[-.125, .089, .092, 0], [0, .145, .145, .014], [.124, .077, .087, .02]], p, 10)
			for k in 4:
				f.rod(
					Vector3(.078 * s, (k - 1.5) * .05, .049),
					Vector3(-.103 * s, (k - 1.5) * .05, .12),
					.027,
					W,
					6
				)
			for i in 3:
				f.ring(Vector3(0, 0, .067 - i * .052), .129, .017, glow, true, true, 0, TAU, 20)
		2:
			f.box(Vector3(.046 * s, 0, .014), Vector3(.249, .312, .285), p, .045)
			for k in 4:
				f.box(Vector3(0, (k - 1.5) * .077, .137), Vector3(.287, .075, .137), G, .021)
				f.box(Vector3(.061 * s, (k - 1.5) * .077, .209), Vector3(.108, .045, .02), trim)
			optic(.162 * s * X, .099, s * X)
		3:
			for t in [-1, 1]:
				f.box(
					Vector3(t * .091, 0, .104), Vector3(.062, .186, .201), p, .024, Vector3(0, -t * .136, 0)
				)
				f.rod(Vector3(t * .057, 0, .043), Vector3(t * .057, 0, .208), .023, glow, 6, true)
			optic(Vector3(0, 0, .145), .059)
	f.box(Vector3(-.123 * s, .061, .009), Vector3(.083, .136, .11), G, .022, Vector3(.31, 0, 0))
	return f.finish(parent)


func boot(parent, s):
	start(5)
	var w = [.238, .197, .278, .215][j]
	f.box(Vector3(0, -.084, .055), Vector3(w, .081, .423), D, .023)
	f.box(Vector3(0, -.023, .053), Vector3(w * .94, .106, .355), G, .032)
	for k in 5:
		f.box(Vector3(0, -.084, .226 - .084 * k), Vector3(w + .009, .05, .036), K)
	match j:
		0:
			f.box(Vector3(0, .008, .181), Vector3(w, .116, .159), p, .031)
			for t in [-1, 1]:
				piston(Vector3(.079 * t, .042, .131), Vector3(.08 * t, .087, -.098), .025)
		1:
			f.shell([[-.069, .106, .217, .078], [.016, .098, .189, .071], [.089, .061, .097, .022]], p, 10)
			f.rod(Vector3(.097 * s, -.018, .184), Vector3(.116 * s, .053, -.23), .019, glow, 6, true)
		2:
			for k in 3:
				f.box(
					Vector3(0, .048 - .024 * k, .049 + .079 * k),
					Vector3(w, .119, .099),
					p if k != 1 else trim,
					.022
				)
		3:
			for t in [-1, 1]:
				f.box(Vector3(.069 * t, .006, .173), Vector3(.087, .132, .247), p, .017)
			optic(Vector3(0, 0, -.143), .087, -Z)
	f.finish(parent)
