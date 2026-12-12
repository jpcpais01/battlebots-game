extends Control
const Spec = preload("res://spec.gd")
const ORANGE = Color("ff652c")
const WHITE = Color("f4f7fb")
const SKY = Color("65f1ff")
const DIM = Color("b1c6d6")
const LINE = Color("7394aa66")
const DARK = Color("091421f7")
const GOLD = Color("ffbc50")
const INK = Color("080f19")
const DISPLAY = preload("res://pitlane.ttf")
var game
var w = 1280.
var h = 720.
var mx = 54.
var my = 0.
var mid = 640.
var regions = {}
var notes
var pressed = ""
var hover = ""
var drag_at = Vector2.ZERO
var dragged = false
var normal = FontVariation.new()
var heavy = FontVariation.new()
var thick = FontVariation.new()


func _ready():
	for f in [normal, heavy, thick]:
		f.base_font = ThemeDB.fallback_font
	heavy.variation_embolden = .52
	thick.variation_embolden = 1.06
	normal.variation_embolden = .2
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func txt(label, x, y, sz, col = WHITE, align = 0, weight = 1, italic = false, width = 1.):
	var f = [normal, heavy, thick][weight]
	var text = str(label)
	var ext = f.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, sz)
	var a = Vector2(roundf(x - ext.x * width * align * .5), roundf(y + sz * .347))
	var tr = Transform2D(Vector2(width, 0), Vector2(-.18 if italic else 0., 1), a)
	draw_set_transform_matrix(tr)
	draw_string(f, Vector2.ZERO, text, HORIZONTAL_ALIGNMENT_LEFT, -1, sz, col)
	draw_set_transform_matrix(Transform2D.IDENTITY)


func rect(x, y, dx, dy, col):
	draw_rect(Rect2(x, y, dx, dy), col)


func path(pts, col, width = 2.):
	var v = PackedVector2Array()
	for i in range(0, pts.size(), 2):
		v.append(Vector2(pts[i], pts[i + 1]))
	draw_polyline(v, col, width, true)


func fade(x, y, dx, dy, c1, c2, vertical = false):
	var v = PackedVector2Array(
		[Vector2(x, y), Vector2(x + dx, y), Vector2(x + dx, y + dy), Vector2(x, y + dy)]
	)
	draw_primitive(v, PackedColorArray([c1, c1 if vertical else c2, c2, c2 if vertical else c1]), no_uv)


func gradient_sides():
	var edge = Color("040912ff")
	var clear = Color("03091100")
	fade(0, 0, w * .395, h, edge, clear)
	var knee = Color("050d19c7")
	fade(w, 0, -w * .16, h, edge, knee)
	fade(w * .84, 0, -w * .221, h, knee, clear)
	fade(0, 0, w, 118, Color("020814ed"), clear, true)
	fade(0, h, w, -110, Color("040916a5"), clear, true)


func region(id, x, y, dx, dy):
	regions[id] = Rect2(x, y, dx, dy)


func under(p):
	var keys = regions.keys()
	keys.reverse()
	for id in keys:
		if regions[id].has_point(p):
			return id
	return ""


func _input(e):
	if notes:
		notes.handle(e)
	if e is InputEventKey and e.pressed and !e.echo and e.keycode == KEY_ESCAPE:
		game.back()
	if e is InputEventMouseMotion:
		var target = under(e.position)
		if target != hover:
			queue_redraw()
		hover = target
		if e.button_mask & MOUSE_BUTTON_MASK_LEFT:
			if drag_at.distance_to(e.position) > 10.:
				dragged = true
			if (dragged and !notes and pressed == "" and (game.garage.visible or game.page == "skins")
					and game.page in ["garage", "home", "shop", "skins"]
					and !game.profile and !game.choosing and !game.skins.confirming and game.skins.reveal <= 0.):
				game.rotation_target += e.relative.x * .012
	if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
		queue_redraw()
		if e.pressed:
			pressed = under(e.position)
			hover = pressed
			drag_at = e.position
			dragged = false
		else:
			if pressed != "" and pressed == under(e.position) and !dragged:
				game.action(pressed)
			pressed = ""
			if OS.has_feature("mobile"):
				hover = ""


func icon(kind, x, y, size, color = WHITE):
	draw_set_transform(Vector2(x, y), 0., Vector2.ONE * (size / 32.))
	match kind:
		"scenery":
			draw_circle(Vector2(7,-8), 4, color)
			path([-14,10,-4,-7,4,5,8,0,15,10,-14,10], color, 2.5)
		"skins":
			for i in 3:
				stripe(-15 + 10 * i, -11, 7, 22, Color(color, .48 + i * .26), 6)
		"case":
			path([-14,-7, 0,-14, 14,-7, 14,8, 0,15, -14,8, -14,-7, 0,0, 14,-7], color, 2.3)
			path([0,0, 0,15], color, 2.3)
			path([-7,-10, 7,-4, 7,3], color, 2.3)
		"lock":
			path([-7,-3, -7,-9, -4,-13, 4,-13, 7,-9, 7,-3], color, 2.7)
			path([-11,-3, 11,-3, 11,12, -11,12, -11,-3], color, 2.7)
			rect(-1.5, 2, 3, 6, color)
		"commentary":
			path([-13,1, -13,-4, -10,-10, -5,-14, 5,-14, 10,-10, 13,-4, 13,7, 7,7, 7,-2, 13,-2], color, 2.3)
			path([-13,-2, -7,-2, -7,7, -13,7, -13,-2], color, 2.3)
			path([13,7, 7,13, -2,13], color, 2.3)
		"check":
			path([-11, 0, -3, 8, 12, -9], color, 3.5)
		"attack":
			for j in [-5, 5]:
				path([j - 5, -10, j + 4, 0, j - 5, 10], color, 3.)
		"target":
			draw_arc(Vector2.ZERO, 10, 0, TAU, 30, color, 2.2, true)
			for i in 4:
				var p = Vector2.from_angle(PI * i * .5)
				draw_line(p * 7, p * 15, color, 2., true)
			draw_circle(Vector2.ZERO, 2.5, color)
		"cup":
			path([-9, -12, 9, -12, 8, -2, 4, 4, 0, 6, -4, 4, -8, -2, -9, -12], color, 2.4)
			for i in [-1, 1]:
				path([i * 9, -9, i * 15, -9, i * 13, -2, i * 7, 1], color)
			path([0, 5, 0, 12], color, 3.)
			path([-8, 13, 8, 13], color, 3.)
		"mic":
			path([-5, -9, -2, -13, 2, -13, 5, -9, 5, 0, 2, 4, -2, 4, -5, 0, -5, -9], color)
			path([-10, -1, -10, 2, -5, 8, 5, 8, 10, 2, 10, -1], color)
			path([0, 8, 0, 14], color, 3.)
		"rotate":
			draw_arc(Vector2.ZERO, 12, -.75, 4.65, 36, color, 2.5, true)
			path([2, -7, 11, -7, 11, -16], color, 2.5)
		"quality":
			path([-14, 1, -14, -10, -3, -10, 0, -14, 5, -14, 8, -10, 14, -10, 14, 9, 7, 9], color)
			path([-14, 7, -9, 7, -9, 12, -14, 12, -14, 7], color)
			path([-5, 1, 1, 1, 1, 7, -5, 7, -5, 1], color)
		"garage":
			path(
				[-14, -2, -14, -8, 0, -15, 14, -8, 14, 12, 9, 12, 9, -3, -9, -3, -9, 12, -14, 12, -14, -3],
				color,
				2.4
			)
			for i in 3:
				rect(-6, i * 5, 12, 2.4, color)
		"shop":
			path([-15, -8, -7, -8, -4, -12, 5, -12, 8, -8, 15, -8, 14, 12, -14, 12, -15, -8], color, 2.3)
			path([-14, -1, -3, 1, -3, 5, 3, 5, 3, 1, 14, -1], color, 2.3)
		"world":
			draw_arc(Vector2.ZERO, 14, 0, TAU, 40, color, 2, true)
			path([-13, -5, 13, -5], color)
			path([-13, 5, 13, 5], color)
			for s in [-1, 1]:
				path([0, -14, 5 * s, -8, 7 * s, 0, 5 * s, 8, 0, 14], color)
		"gear":
			draw_arc(Vector2.ZERO, 10, 0, TAU, 32, color, 3., true)
			draw_arc(Vector2.ZERO, 4, 0, TAU, 24, color, 2., true)
			for i in 8:
				var p = Vector2.from_angle(i * PI / 4.)
				draw_line(p * 10, p * 14, color, 4., true)
		"credit":
			path([-13, -7, 0, -14, 13, -7, 13, 7, 0, 14, -13, 7, -13, -7], color, 2.7)
			path([5, -5, -3, -5, -6, 0, -3, 5, 5, 5], color, 3.3)
		"next":
			path([-4, -8, 4, 0, -4, 8], color, 3)
		"back":
			path([3, -9, -6, 0, 3, 9], color, 3)
		"pause":
			rect(-9, -11, 6, 22, color)
			rect(3, -11, 6, 22, color)
		"play":
			draw_colored_polygon(
				PackedVector2Array([Vector2(-9, -13), Vector2(12, 0), Vector2(-9, 13)]), color
			)
		"sound":
			path([-13, -5, -7, -5, 0, -11, 0, 11, -7, 5, -13, 5, -13, -5], color, 2.4)
			if game.quiet:
				path([6, -4, 14, 4], color, 2.4)
				path([6, 4, 14, -4], color, 2.4)
			else:
				for j in 2:
					draw_arc(Vector2.ZERO, 7 + j * 6, -.84, .84, 20, color, 2.5, true)
		"edit":
			path([-10, 5, 6, -11, 11, -6, -5, 10, -11, 11, -10, 5], color, 2.5)
			path([3, -8, 8, -3], color, 2.)
		"power":
			path([2, -13, -10, 2, -1, 2, -3, 13, 10, -3, 1, -3, 2, -13], color, 2.3)
		"speed":
			path([-12, 9, 0, -8, 12, 9], color, 2.6)
			path([-6, 11, 0, 2, 6, 11], color, 2.6)
		"armor":
			path([-10, -8, 0, -12, 10, -8, 9, 4, 0, 12, -9, 4, -10, -8], color, 2.5)
		"reach":
			path([-7, -6, -13, 0, -7, 6], color, 2.3)
			path([7, -6, 13, 0, 7, 6], color, 2.3)
			path([-12, 0, 12, 0], color, 2.3)
	draw_set_transform_matrix(Transform2D.IDENTITY)


# Display type has a 700-unit cap on a 1000-unit em. Fit long labels by
# changing their width, so every label in a column shares the same cap height.
func title(label, x, y, size, color = WHITE, align = 0, limit = 999., stretch = .88):
	var text = str(label).to_upper()
	var length = DISPLAY.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	var sx = minf(stretch, limit / maxf(length, 1.))
	var pos = Vector2(roundf(x - length * sx * align * .5), roundf(y + size * .35))
	draw_set_transform_matrix(Transform2D(Vector2(sx, 0), Vector2(-.18, 1), pos))
	draw_string(DISPLAY, Vector2.ZERO, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, color)
	draw_set_transform_matrix(Transform2D.IDENTITY)


func reveal():
	# Share the page fade clock so idle menus can keep their draw cache.
	return 1. - smoothstep(0., .69, game.fade)


# Keep the gauge segments as adjacent canvas primitives so GLES can batch
# them. Arbitrary polygons otherwise cost a separate draw for every tick.
var no_uv = PackedVector2Array()


func stripe(x, y, dx, dy, color, shift = 4.):
	draw_primitive(
		PackedVector2Array(
			[Vector2(x + shift, y), Vector2(x + dx + shift, y), Vector2(x + dx, y + dy), Vector2(x, y + dy)]
		),
		PackedColorArray([color]),
		no_uv
	)


func ticks(x, y, color, count = 3, size = 14.):
	for j in count:
		stripe(x + j * 7., y - size * .5, 4, size, Color(color, .32 + .68 * (j + 1.) / count), size * .32)


func surface(x, y, dx, dy, top, base, inset = 10.):
	# A single beveled color ramp. The clipped lower corner identifies actions.
	var v = PackedVector2Array(
		[
			Vector2(x + inset, y),
			Vector2(x + dx, y),
			Vector2(x + dx, y + dy - inset),
			Vector2(x + dx - inset, y + dy),
			Vector2(x, y + dy),
			Vector2(x, y + inset)
		]
	)
	draw_polygon(v, PackedColorArray([top, top, base, base, base, top]))
	rect(x + inset, y, dx - inset, 1., Color(1, 1, 1, .16))


func overline(label, x, y, color = SKY):
	ticks(x, y, color)
	txt(label, x + 32, y, 16, color, 0, 2, false, .98)


func button(id, label, x, y, dx, dy, primary = false, symbol = "", active = false):
	region(id, x, y, dx, dy)
	var hot = hover == id or pressed == id
	var top = Color("21364b") if hot else Color("182838f5")
	var base = Color("102231") if hot else Color("0d1926f5")
	var ink = WHITE
	if primary:
		top = Color("ffac60") if hot else Color("ff8742")
		base = Color("ff7026") if hot else Color("ff501a")
		ink = INK
	elif active:
		top = Color("145264")
		base = Color("103245")
		ink = SKY
	if pressed == id:
		y += 2
		dy -= 2
		top = top.lightened(.13)
	surface(x, y, dx, dy, top, base)
	var cy = y + dy * .5
	if primary:
		if game.fade > 0.:
			var sweep = x + 8 + (dx - 67) * reveal()
			stripe(sweep, y + 3, 22, dy - 8, Color(1, 1, 1, .13 * sin(PI * reveal())), 25.)
		path([x + 2, y + dy - 1, x + dx - 10, y + dy - 1, x + dx - 1, y + dy - 10], Color("ffb064"), 1.7)
		for j in 3:
			stripe(x + dx - 39 + 8 * j, y + dy - 19, 4, 14, Color("62180658"), 6)
	elif hot or active:
		rect(x, y + 12, 3, dy - 12, SKY)
	if !label:
		icon(symbol, x + dx * .5, cy, 29, SKY if hot else ink)
	elif symbol:
		icon(symbol, x + 36, cy, 32, ink if primary else SKY)
		title(label, x + 65, cy, 25 if primary else 21, ink, 0, dx - 92)
	else:
		title(label, x + dx * .5 - 2, cy, 22 if primary else 18, ink, 1, dx - 32)


func modal(label, dx, dy):
	var x = mid - dx * .5
	var y = h * .5 - dy * .5
	rect(0, 0, w, h, Color("030814d7"))
	surface(x, y, dx, dy, Color("15293bf9"), Color("060d18fc"), 22.)
	stripe(x + 25, y, 87, 4, ORANGE)
	ticks(x + 118, y + 2, ORANGE, 3, 4.)
	button("back", "", x + 26, y + 25, 62, 58, false, "back")
	title(label, x + 112, y + 54, 32, WHITE, 0, dx - 183)
	rect(x + 28, y + 101, dx - 56, 1, LINE)


func chassis_icon(index, x, y, size, ink):
	var source = [
		Rect2(48, 0, 32, 27),
		Rect2(35, 28, 58, 39),
		Rect2(43, 68, 42, 36),
		Rect2(95, 29, 33, 74),
		Rect2(101, 105, 27, 24),
		Rect2(66, 105, 35, 95)
	][index]
	var dims = source.size * size / maxf(source.size.x, source.size.y)
	draw_texture_rect_region(
		preload("res://integrity.svg"),
		Rect2(Vector2(x, y) - dims * .5, dims),
		Rect2(source.position * 3., source.size * 3.),
		ink
	)


func brand():
	var x = mx
	var y = my + 51
	draw_set_transform(Vector2(x, y - 22), 0., Vector2(.75, .75))
	draw_colored_polygon(
		PackedVector2Array(
			[
				Vector2(12, 0),
				Vector2(61, 0),
				Vector2(72, 10),
				Vector2(70, 23),
				Vector2(61, 29),
				Vector2(67, 36),
				Vector2(63, 50),
				Vector2(52, 58),
				Vector2(0, 58),
				Vector2(6, 31),
				Vector2(22, 23),
				Vector2(18, 43),
				Vector2(46, 43),
				Vector2(50, 36),
				Vector2(26, 36),
				Vector2(29, 22),
				Vector2(53, 22),
				Vector2(56, 15),
				Vector2(9, 15)
			]
		),
		ORANGE
	)
	draw_set_transform_matrix(Transform2D.IDENTITY)
	title("BATTLEBOTS", x + 67, y, 32, WHITE, 0, 242, .98)


func bar(label = ""):
	fade(0, 0, w, 109, Color("040912ae"), Color("04091200"), true)
	if !label:
		brand()
	else:
		button("back", "", mx, my + 21, 64, 61, false, "back")
		title(label, mx + 88, my + 51, 32, WHITE, 0, 237)
	var end = w - mx
	if !label:
		button("settings", "", end - 60, my + 21, 60, 60, false, "gear")
		button("sound", "", end - 129, my + 21, 60, 60, false, "sound")
		end -= 152
	var amount = comma(game.coins)
	var width = heavy.get_string_size(amount, HORIZONTAL_ALIGNMENT_LEFT, -1, 22).x
	icon("credit", end - width - 43, my + 51, 27, GOLD)
	txt(amount, end - 10, my + 50, 22, WHITE, 2, 2)


func comma(amount):
	if amount < 1000:
		return str(amount)
	return "%d,%03d" % [amount / 1000, amount % 1000]


func factory_label(kit, x, y):
	var maker = kit[1]
	var model = Spec.lines[maker] if kit.count(maker) == 6 else "HYBRID"
	marque(maker, x + 12, y)
	txt(Spec.makers[maker] + "  /  " + model, x + 34, y, 17, Color(Spec.fx[maker]), 0, 1, false, .91)


func marque(j, x, y):
	var color = Color(Spec.fx[j])
	draw_set_transform(Vector2(x, y))
	match j:
		0:
			path([-10, 9, -7, -9, 10, -9, 6, -3, -1, -3, -2, 2, 4, 2], color, 3.8)
		1:
			path([-12, -8, 0, 0, 12, -8, 0, 10, -12, -8], color, 2.6)
		2:
			path([-10, -8, 10, -8, 8, 4, 0, 10, -8, 4, -10, -8], color, 2.6)
			path([-5, -2, 5, -2], color, 3.)
		3:
			path([-11, -7, -3, 8, 10, -8], color, 3.4)
			path([-2, -7, 1, -2, 5, -7], color, 2.3)
	draw_set_transform(Vector2.ZERO)
