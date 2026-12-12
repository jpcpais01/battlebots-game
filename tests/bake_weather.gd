extends SceneTree
# Original procedural relief and weather, sampled on the unit sphere so
# longitude wraps cleanly. The coastline comes from the project's map.svg.
const WIDTH = 1024
const HEIGHT = WIDTH / 2


func field(id, frequency, octaves):
	var n = FastNoiseLite.new()
	n.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	n.seed = id
	n.frequency = frequency
	n.fractal_octaves = octaves
	n.fractal_gain = .56
	return n


func _initialize():
	var ridges = field(941, 22., 6)
	var climate = field(701, 3.8, 5)
	var cloud = field(227, 7.8, 6)
	var wind = field(478, 3., 3)
	var tex = Image.create(WIDTH, HEIGHT, false, Image.FORMAT_RGBA8)
	var rng = RandomNumberGenerator.new()
	rng.seed = 4611
	for y in HEIGHT:
		var lat = PI * (.5 - (y + .5) / HEIGHT)
		for x in WIDTH:
			var a = TAU * (x + .5) / WIDTH
			var p = Vector3(sin(a) * cos(lat), sin(lat), cos(a) * cos(lat))
			var wet = climate.get_noise_3dv(p)
			var height = .51 + .49 * ridges.get_noise_3dv(p)
			var bend = wind.get_noise_3dv(p)
			var q = p.rotated(Vector3.UP, bend * .221 + .176 * sin(7.7 * lat))
			q.y = 1.53 * q.y + .178 * wind.get_noise_3dv(q + Vector3.ONE)
			var cover = .468 + .69 * cloud.get_noise_3dv(q)
			var city = smoothstep(.18, .41, wet + .47 * bend) * pow(rng.randf(), 5.)
			tex.set_pixel(x, y, Color(height, .5 + wet * .51, cover, city))
	quit(tex.save_png("res://weather.png"))
