extends SceneTree
# Original procedural material masks. R is turbulent density, G is flaked
# enamel, B stores the branching splits around the center of the impact.
const SIZE = 256
var rand = RandomNumberGenerator.new()
var field = []
var splits = []


func sample_grid(p: Vector2):
	var base = p.floor()
	var f = p - base
	f = f * f * (Vector2.ONE * 3. - 2. * f)
	var i = int(base.x) + int(base.y) * SIZE
	return lerpf(lerpf(field[i], field[i + 1], f.x), lerpf(field[i + SIZE], field[i + SIZE + 1], f.x), f.y)


func crack(start, angle, length, width, fork):
	var a = start
	for j in length:
		var b = a + Vector2.from_angle(angle + rand.randf_range(-.55, .55)) * rand.randf_range(3., 7.)
		for y in range(int(a.y) - 10, int(a.y) + 11):
			for x in range(int(a.x) - 10, int(a.x) + 11):
				if x < 1 or y < 1 or x >= SIZE - 1 or y >= SIZE - 1:
					continue
				var p = Vector2(x, y)
				var d = Geometry2D.get_closest_point_to_segment(p, a, b).distance_to(p)
				var line = 1. - smoothstep(.2, width * (1. - .78 * j / length) + .63, d)
				splits[y * SIZE + x] = maxf(splits[y * SIZE + x], line)
		if fork and j == length / 2:
			crack(b, angle + rand.randf_range(.39, .92), 6, 1.3, false)
		angle += rand.randf_range(-.28, .28)
		a = b


func _initialize():
	rand.seed = 1573
	for i in SIZE * SIZE:
		field.append(rand.randf())
		splits.append(0.)
	for k in 11:
		crack(
			Vector2.ONE * SIZE * .5, TAU * k / 11., rand.randi_range(10, 22), rand.randf_range(2., 4.), true
		)
	var image = Image.create(SIZE, SIZE, false, Image.FORMAT_RGB8)
	for y in SIZE:
		for x in SIZE:
			var p = Vector2(x, y) / SIZE
			var cloud = 0.
			for i in 6:
				cloud += sample_grid(p * (4 << i)) * .5 * pow(.505, i)
			var flake = sample_grid(p * 31) * .39 + sample_grid(p * 89) * .37 + field[y * SIZE + x] * .24
			image.set_pixel(x, y, Color(cloud, flake, splits[y * SIZE + x]))
	quit(image.save_png("res://wear.png"))
