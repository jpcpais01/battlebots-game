extends RefCounted
# Small equipment pods bolt to the temples. Mirror in the helmet frame so
# armor damage, the loose shell and replay share one rigid attachment.
const Forge = preload("res://forge.gd")
const X = Vector3.RIGHT
const Y = Vector3.UP
const Z = Vector3.BACK
const BLACK = "101927"
const STEEL = "81919f"


static func build(shell, id, ink, material):
	var f = Forge.new()
	f.st.set_uv(Vector2.ZERO)
	var edge = "deb15e" if id in [3, 10, 12, 13, 16, 18, 20] else STEEL
	var enamel = Color(Color(ink), .20)
	for s in [-1, 1]:
		f.trans = Transform3D(Basis.IDENTITY.scaled(Vector3(s, 1, 1)), Vector3.ZERO)
		var pin = Vector3(.191, .061, .003)
		f.rod(pin - X * .083, pin + X * .022, .064, BLACK, 12)
		f.rod(pin + X * .022, pin + X * .028, .047, edge, 12)
		f.rod(pin + X * .028, pin + X * .033, .037, BLACK, 12)
		match id:
			1, 4, 9, 15:
				# Swept, slotted wind deflectors.
				var fin = Vector3(.184, .097, -.078)
				f.box(fin, Vector3(.048, .073, .237), enamel, .012, X * .24, .69)
				for k in 3:
					f.box(
						fin + Vector3(.022, .01, -.004 - .026 * k),
						Vector3(.009, .051, .011),
						BLACK,
						.003,
						X * -.29
					)
			2, 8, 11, 14:
				# Sealed optical range pod with a recessed sapphire window.
				var eye = Vector3(.193, .081, .092)
				f.box(eye - Z * .042, Vector3(.069, .082, .177), enamel, .016, X * .11)
				f.rod(eye + Z * .041, eye + Z * .059, .037, BLACK, 12)
				f.lens(eye + Z * .06, Z, .022, ink)
			5, 6, 10, 19:
				var base = pin - Z * .079
				f.box(base, Vector3(.051, .114, .082), BLACK, .012)
				f.rod(base + Y * .05, base + Vector3(0, .098, -.018), .019, edge, 8)
				if s == 1 or id == 10:
					f.rod(
						base + Vector3(0, .098, -.018),
						base + Vector3(0, .187, -.055),
						.011,
						BLACK,
						8,
						false,
						.005
					)
			3, 7, 13, 16:
				# Vented cheek guards follow the underside of the sensor.
				f.plate(
					[.144, .058, .209, .081, .224, .014, .134, -.102, .112, -.088],
					.039,
					.094,
					enamel,
					.009
				)
				for k in 3:
					f.box(
						Vector3(.171 - .014 * k, .019 - .017 * k, .135),
						Vector3(.048, .007, .006),
						edge,
						.002,
						Z * .23
					)
			12, 17, 18, 20:
				# Split machined vanes behind the collar, gold edge on jade.
				for k in 2:
					var v = Vector3(.166 + .021 * k, .128 - .037 * k, -.102)
					var angle = .62 - .26 * k
					f.box(v, Vector3(.062, .066, .247), enamel, .009, X * angle, .56)
					f.box(
						v + Vector3(.028, .014, -.011),
						Vector3(.009, .014, .208),
						edge,
						.003,
						X * angle
					)
		f.rod(pin + X * .033, pin + X * .036, .013, STEEL, 6)
	var ornament = f.finish(shell, material)
	ornament.name = "Crest"
	return ornament
