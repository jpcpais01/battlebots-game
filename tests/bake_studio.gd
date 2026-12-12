extends SceneTree
# Original lighting lookup, authored in direction space. The runtime samples
# roughness from the mip chain without rendering a second view of the arena.
const SIZE = 512
const WHITE = Vector3(.88, .96, 1.)
const ICE = Vector3(.32, .68, 1.)
const FIRE = Vector3(1., .345, .094)


func direction(x, y):
	var p = Vector2(x + .5, y + .5) * 2. / SIZE - Vector2.ONE
	var d = Vector3(p.x, 1. - absf(p.x) - absf(p.y), p.y)
	if d.y < 0.:
		d.x = (1. - absf(p.y)) * signf(p.x)
		d.z = (1. - absf(p.x)) * signf(p.y)
	return d.normalized()


func strip_light(x, w):
	return 1. - smoothstep(w, w + .024, absf(x))


func radiance(d):
	var h = d.y
	var e = Vector3(.009, .014, .028) + ICE * (.028 + .12 * maxf(0., h))
	var angle = atan2(d.z, d.x)
	var sector = absf(sin(angle * 4.))
	# Segmented LED fascia, cool fill from camera right, warm from the left.
	e += (
		ICE
		* (
			.26 * strip_light(h - .102, .095)
			+ 3.52 * strip_light(h - .156, .013) * (1. - smoothstep(.88, .96, sector))
		)
	)
	e += FIRE * strip_light(h - .011, .016) * smoothstep(.42, .51, sector)
	var rim = ICE if d.x > 0 else FIRE
	e += rim * strip_light(absf(d.z) - .295, .062) * strip_light(h - .23, .48) * 2.45
	# Octagonal bank of overhead softboxes and a tighter row of bulbs.
	e += WHITE * strip_light(h - .761, .086) * strip_light(sector, .746) * 2.86
	e += WHITE * strip_light(h - .63, .022) * strip_light(sin(angle * 28.), .682) * 4.12
	e += ICE * strip_light(h - .96, .035) * .72
	e += WHITE * pow(maxf(0., d.dot(Vector3(-.43, .67, .614).normalized())), 68.) * 4.8
	e += Vector3(.18, .24, .33) * smoothstep(.02, .85, -h)
	e += Vector3(.27, .34, .47) * strip_light(h + .27, .021)
	# Break up the reflection of the dark lower bowl with work lights
	# and a warm, narrow return below the painted deck.
	e += ICE * strip_light(h + .36, .061) * strip_light(sin(angle * 7.), .48) * 1.17
	e += FIRE * strip_light(h + .47, .015) * strip_light(sector, .28) * .74
	e += WHITE * strip_light(h - .43, .127) * strip_light(sin(angle * 6.), .071) * 1.9
	return Color(sqrt(e.x / 8.), sqrt(e.y / 8.), sqrt(e.z / 8.))


func _initialize():
	var tex = Image.create(SIZE, SIZE, false, Image.FORMAT_RGB8)
	for y in SIZE:
		for x in SIZE:
			tex.set_pixel(x, y, radiance(direction(x, y)))
	var error = tex.save_png("res://studio.png")
	quit(error)
