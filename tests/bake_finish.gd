extends SceneTree
# Original seamless process map. R is rolled grain and oxidation, G is
# directional abrasion, B is woven laminate and A is scored lacquer.
const SIZE = 512
var rng = RandomNumberGenerator.new()
var grids = []


func noise_grid(w):
	var grid = PackedFloat32Array()
	for i in w * w:
		grid.append(rng.randf() - .5)
	grids.append([w, grid])


func sample_grid(level, x, y):
	var w = grids[level][0]
	var grid = grids[level][1]
	var a = float(x * w) / SIZE
	var b = float(y * w) / SIZE
	var u = int(a)
	var v = int(b)
	var i = (u + 1) % w
	var j = (v + 1) % w
	var t = smoothstep(0., 1., a - u)
	return lerpf(lerpf(grid[u + v*w], grid[i + v*w], t), lerpf(grid[u + j*w], grid[i + j*w], t),
		smoothstep(0., 1., b - v))


func _initialize():
	rng.seed = 73817
	var tex = Image.create(SIZE, SIZE, false, Image.FORMAT_RGBA8)
	for size in [4, 16, 64, 128]:
		noise_grid(size)
	for y in SIZE:
		var lathe = rng.randf_range(-.23, .23)
		for x in SIZE:
			var speck = rng.randf_range(-.5, .5)
			var patina = .5 + .31 * sample_grid(0,x,y) + .36 * sample_grid(1,x,y)
			patina += .23 * sample_grid(2,x,y) + .31 * sample_grid(3,x,y) + speck * .29
			var grain = .5 + lathe + sample_grid(0, x, (y * 23) % SIZE) * .32 + .39 * speck
			var u = (x + y) * TAU / 16.
			var v = (y - x) * TAU / 16.
			var warp = sin(u) * sin(v) > 0.
			var weave = .5 + .37 * cos((v if warp else u) * 2.) + .16 * speck
			tex.set_pixel(x, y, Color(patina, grain, weave, .5))
	# Short gouges have both a dark trough and a thin reflective lip.
	for i in 1150:
		var p = Vector2(rng.randf(), rng.randf()) * SIZE
		var length = rng.randf_range(3., 66.)
		var d = Vector2.RIGHT.rotated(rng.randf_range(-.38, .38) + PI * .5 * int(i % 5 == 0))
		var strength = rng.randf_range(.13, .5)
		for j in int(length):
			var q = Vector2i(p + d * j)
			for k in 2:
				var pos = (q + Vector2i(-roundi(d.y), roundi(d.x)) * k + Vector2i.ONE * SIZE) % SIZE
				var c = tex.get_pixelv(pos)
				c.a = .5 + strength * sin(PI * j / length) * (1. if k else -1.)
				tex.set_pixelv(pos, c)
	quit(tex.save_png("res://finish.png"))
