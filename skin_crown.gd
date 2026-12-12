extends RefCounted
# Small bolt-on ornaments share the helmet's visibility, including when
# detached. No new collision shapes, bones or dependence on a factory kit.
const Forge = preload("res://forge.gd")
const X = Vector3.RIGHT
const Y = Vector3.UP
const Z = Vector3.BACK
const BLACK = "101927"
const GOLD = "deb15e"
const SILVER = "d8e6e9"


static func build(shell, id, ink, material):
	var f = Forge.new()
	var gold = GOLD if id in [5, 7, 10, 12, 13, 16, 18, 20] else SILVER
	var trim = Color(ink)
	trim.a = .59
	var glow = Color(ink)
	glow.a = 1.
	for s in [-1, 1]:
		f.trans = Transform3D(Basis.IDENTITY.scaled(Vector3(s, 1, 1)), Vector3.ZERO)
		var root = Vector3(.141, .124, .041)
		f.rod(root - X * .05, root + X * .053, .067, BLACK, 10)
		f.rod(root + X * .053, root + X * .067, .055, gold, 10)
		f.rod(root + X * .067, root + X * .073, .034, ink, 8, true)
		match id:
			3, 13:
				# Folded ears with a light inset and a second inner bevel.
				var tip = .342 if id == 13 else .30
				f.plate([.045, .174, .198, tip, .206, .137, .161, .102], -.014, .101, gold, .009)
				f.plate(
					[.063, .177, .188, tip - .024, .193, .147, .162, .13], .086, .014, BLACK, .003
				)
				f.plate([.095, .179, .176, tip - .062, .179, .162], .10, .009, glow, .002)
				if id == 13:
					f.rod(Vector3(.206, .095, .047), Vector3(.228, .095, .047), .041, GOLD, 12)
					f.rod(
						Vector3(.228, .095, .047),
						Vector3(.233, .095, .047),
						.026,
						"fa295a",
						8,
						true
					)
			10, 16, 20:
				var elbow = Vector3(.252, .205, .083)
				var turn = Vector3(.296, .324, -.022)
				var tip = Vector3(.256, .409, -.165)
				if id == 10:
					turn = Vector3(.357, .182, .056)
					tip = Vector3(.4, .226, .016)
				if id == 16:
					turn = Vector3(.265, .294, .105)
					tip = Vector3(.214, .39, .11)
				f.rod(root, elbow, .067, trim, 8, false, .054)
				f.rod(elbow, turn, .055, gold, 8, false, .029)
				f.rod(turn, tip, .03, gold, 8, false, .001)
				f.rod(elbow, elbow.lerp(turn, .21), .056, ink, 8, true, .049)
				if id == 20:
					f.rod(elbow, Vector3(.36, .304, .107), .031, GOLD, 7, false, .002)
					f.rod(turn, Vector3(.387, .358, -.049), .024, GOLD, 7, false, .001)
					f.plate(
						[.099, .091, .267, .044, .369, .109, .183, .135], -.043, .063, trim, .006
					)
			8, 17:
				for i in 3:
					var v = Vector3(.26 - i * .09, .279 + .074 * i, -.028 * i)
					if id == 8:
						v.y -= .09
					f.rod(root, root.lerp(v, .52), .029, trim, 5, false, .058)
					f.rod(root.lerp(v, .52), v, .058, glow if i == 1 else SILVER, 5, false, .001)
			12:
				# Stepped imperial diadem with an inlaid stone.
				f.plate(
					[.0, .162, .186, .121, .226, .312, .107, .253, 0., .367], .065, .047, GOLD, .008
				)
				f.plate(
					[.012, .192, .172, .158, .2, .26, .103, .222, .012, .311],
					.112,
					.022,
					"101927",
					.003
				)
				f.rod(Vector3(.19, .254, .123), Vector3(.19, .254, .143), .021, ink, 6, true)
			18:
				for i in 5:
					var d = Vector3(sin(.18 + i * .337), cos(.18 + i * .337), 0)
					var c = Vector3(0, .103, -.154)
					f.rod(c + d * .175, c + d * (.341 - .013 * i), .032, gold, 5, false, .003)
					f.rod(c + d * .22, c + d * .238, .021, ink, 6, true)
				f.rod(root, Vector3(.206, .148, -.154), .023, gold)
			19:
				f.plate(
					[.086, .139, .129, .421, .219, .449, .209, .204, .152, .113],
					-.077,
					.093,
					BLACK,
					.012
				)
				f.plate([.12, .18, .148, .394, .196, .413, .18, .213], .014, .016, glow, .004)
				for k in 3:
					f.box(Vector3(.163, .241 + k * .056, .032), Vector3(.079, .012, .014), BLACK)
			2, 7, 9, 14:
				for i in 3:
					f.plate(
						[.123, .133, .224, .183, .297, .307, .185, .254], -.12, .046, trim, .005
					)
					f.rod(
						Vector3(.191, .25, -.081),
						Vector3(.297, .307, -.081),
						.011,
						ink,
						5,
						true,
						.002
					)
					f.trans.origin += Vector3(.016 * s, -.056, .058)
			_:
				var angle = [.19, .61, .26, .79, .45][id % 5]
				f.box(
					Vector3(.188, .201, -.033),
					Vector3(.039, .24, .082),
					BLACK,
					.008,
					Vector3(-angle, 0, -.26)
				)
				f.rod(root, Vector3(.222, .315, -.033 - angle * .12), .016, ink, 6, true, .006)
	f.trans = Transform3D.IDENTITY
	if id == 12:
		f.box(Vector3(0, .248, .139), Vector3(.101, .101, .031), GOLD, .009, Z * .785)
		f.box(Vector3(0, .248, .155), Vector3(.074, .074, .022), "01c88a", .008, Z * .785, 1, true)
	if id == 18:
		f.ring(Vector3(0, .103, -.154), .224, .019, gold, false, true)
		f.ring(Vector3(0, .103, -.143), .26, .008, ink, true, true)
	if id in [14, 15]:
		f.rod(Y * .131, Y * .239, .075, BLACK, 6, false, .058)
		f.rod(Y * .239, Vector3(0, .346, -.191), .058, ink, 5, true, .002)
	var ornament = f.finish(shell, material)
	ornament.name = "Crest"
	return ornament
