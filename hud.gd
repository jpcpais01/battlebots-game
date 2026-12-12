extends Control
const Spec = preload("res://spec.gd")
const ORANGE = Color("ff682e")
const WHITE = Color("f4f8fc")
const SKY = Color("71ebff")
const DIM = Color("a7bbcd")
const LINE = Color("52677893")
const DARK = Color("09111bf2")
const GOLD = Color("ffbc50")
const INK = Color("0a1018")
var game
var w = 1280.
var h = 720.
var mx = 54.
var my = 0.
var mid = 640.
var regions = {}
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
	heavy.variation_embolden = .74
	thick.variation_embolden = 1.46
	normal.variation_embolden = .2
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func txt(label, x, y, sz, col = WHITE, align = 0, weight = 1, italic = false, width = 1.):
	var f = [normal, heavy, thick][weight]
	var text = str(label)
	var ext = f.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, sz)
	var a = Vector2(x - ext.x * width * align * .5, y + sz * .347)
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
	draw_polygon(v, PackedColorArray([c1, c1 if vertical else c2, c2, c2 if vertical else c1]))


func gradient_sides():
	var edge = Color("030911f8")
	var clear = Color("03091100")
	fade(0, 0, w * .352, h, edge, clear)
	var knee = Color("030911ae")
	fade(w, 0, -w * .16, h, edge, knee)
	fade(w * .84, 0, -w * .192, h, knee, clear)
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
			if dragged and pressed == "" and game.garage.visible and !game.choosing:
				game.rotation_target += e.relative.x * .012
	if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
		queue_redraw()
		if e.pressed:
			pressed = under(e.position)
			drag_at = e.position
			dragged = false
		else:
			if pressed != "" and pressed == under(e.position) and !dragged:
				game.action(pressed)
			pressed = ""


func panel(x, y, dx, dy, color, border = LINE, cut = 11.):
	var v = PackedVector2Array(
		[
			Vector2(x, y),
			Vector2(x + dx - cut, y),
			Vector2(x + dx, y + cut),
			Vector2(x + dx, y + dy),
			Vector2(x + cut, y + dy),
			Vector2(x, y + dy - cut),
			Vector2(x, y)
		]
	)
	draw_colored_polygon(v, color)
	if border.a > 0:
		draw_polyline(v, border, 1.3, true)


func icon(kind, x, y, size, color = WHITE):
	draw_set_transform(Vector2(x, y), 0., Vector2.ONE * (size / 32.))
	match kind:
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


func button(id, label, x, y, dx, dy, primary = false, symbol = "", active = false):
	region(id, x, y, dx, dy)
	var hot = hover == id or active
	var color = (
		(Color("ff854e") if hot else ORANGE) if primary else (Color("1a3043f9") if hot else Color("0d1926ed"))
	)
	if pressed == id:
		color = color.lightened(.19)
	panel(x, y, dx, dy, color, Color.TRANSPARENT if primary else (SKY if hot else LINE))
	var ink = INK if primary else WHITE
	if !label:
		icon(symbol, x + dx * .5, y + dy * .5, 28, ink)
		return
	if symbol:
		icon(symbol, x + 37, y + dy * .5, 32, ink if primary else ORANGE)
		txt(label, x + 71, y + dy * .5 - 1, 26 if primary else 23, ink, 0, 2, true, .96)
		icon("next", x + dx - 26, y + dy * .5, 24, ink if primary else DIM)
	else:
		txt(label, x + dx * .5 - 2, y + dy * .5 - 1, 22 if primary else 19, ink, 1, 2, true, .95)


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
	txt("BATTLEBOTS", x + 67, y - 2, 34, WHITE, 0, 2, true, 1.025)


func bar(title = ""):
	if !title:
		brand()
	else:
		button("back", "", mx, my + 22, 61, 58, false, "back")
		txt(title, mx + 83, my + 49, 32, WHITE, 0, 2, true)
	var end = w - mx
	if !title:
		button("settings", "", end - 56, my + 24, 56, 54, false, "gear")
		button("sound", "", end - 123, my + 24, 56, 54, false, "sound")
		end -= 146
	icon("credit", end - 125, my + 51, 27, GOLD)
	txt(comma(game.coins), end - 95, my + 50, 23, WHITE, 0, 1)


func comma(amount):
	if amount < 1000:
		return str(amount)
	return "%d,%03d" % [amount / 1000, amount % 1000]


func stats(x, y, dx):
	var s = game.hero.stats
	for i in 4:
		var cy = y + i * 57
		icon(Spec.focus[i].to_lower(), x + 11, cy, 23, DIM)
		txt(Spec.focus[i].to_upper(), x + 33, cy, 16, WHITE, 0, 1)
		txt(mini(100, s[i]), x + dx, cy - 1, 19, WHITE, 2, 2, true)
		var unit = dx / 20.
		for j in 20:
			rect(x + unit * j, cy + 18, unit - 2, 5, ORANGE if s[i] > 5 * j else Color("304153"))
	txt("HEIGHT", x, y + 241, 16, DIM)
	txt("WEIGHT", x + dx * .54, y + 241, 16, DIM)
	txt("%.2f m" % (s[5] / 100.), x, y + 271, 23, WHITE, 0, 2, true)
	txt("%d kg" % s[4], x + dx * .54, y + 271, 23, WHITE, 0, 2, true)


func home():
	gradient_sides()
	bar()
	var y = h * .5 - 114
	var x = mx
	var dx = clampf(w * .228, 288., 347.)
	for j in 3:
		var id = ["garage", "shop", "world"][j]
		button(id, ["GARAGE", "PARTS SHOP", "WORLD TOUR"][j], x, y + j * 87, dx, 73, false, id)
	button("fight", "QUICK FIGHT", x, h - my - 124, dx, 82, true, "play")
	var rx = w - mx - 218
	var top = h * .5 - 187
	factory_label(game.parts, rx, top)
	txt(Spec.names[game.bot_name], rx - 3, top + 47, 42, WHITE, 0, 2, true, .95)
	region("name", rx - 5, top + 16, 231, 63)
	icon("edit", rx + 208, top + 49, 24, DIM)
	rect(rx, top + 88, 218, 1, LINE)
	stats(rx, top + 122, 218)
	for i in 2:
		var j = game.parts[i + 4]
		var y1 = top + 451 + i * 33
		rect(rx, y1 - 9, 3, 18, Color(Spec.fx[j]))
		txt(Spec.models[i + 4][j].to_upper(), rx + 13, y1, 17, WHITE, 0, 2, true)
	var cy = h - my - 36
	var cx = mid
	draw_arc(Vector2(cx, cy), 11, .4, 5.3, 25, DIM, 2, true)
	path([cx + 2, cy - 13, cx + 8, cy - 9, cx + 2, cy - 6], DIM)
	path([cx - 26, cy, cx - 66, cy], LINE, 1.)
	path([cx + 26, cy, cx + 66, cy], LINE, 1.)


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


func customize():
	gradient_sides()
	var shop = game.page == "shop"
	var factory = game.factory
	bar("PARTS SHOP" if shop else "GARAGE")
	var x = mx
	var top = h * .5 - 218
	var dx = 267
	for i in 6:
		var y = top + i * 74
		var sel = !factory and game.slot == i
		region("slot/" + str(i), x, y, dx, 65)
		panel(x, y, dx, 65, Color("1a2e3e") if sel else DARK, ORANGE if sel else LINE)
		if sel:
			rect(x, y + 7, 4, 46, ORANGE)
		txt(Spec.slots[i].to_upper(), x + 21, y + 21, 18, WHITE, 0, 2, true)
		txt(Spec.makers[game.parts[i]], x + 22, y + 45, 16, DIM)
		icon("next", x + dx - 26, y + 32, 23, ORANGE if sel else DIM)
	if factory:
		txt("EQUIPPED", x, top - 23, 17, DIM)
	if !shop:
		button("sets", "FACTORY SETS", x, top + 447, dx, 65, false, "", factory)
	var rx = w - mx - 273
	txt("FACTORY SETS" if factory else Spec.slots[game.slot].to_upper(), rx, top + 10, 23, WHITE, 0, 2, true)
	for j in 4:
		var y = top + 43 + j * 87
		var id = ("setpreview/" if factory else "preview/" if shop else "equip/") + str(j)
		region(id, rx, y, 273, 76)
		var active = game.parts.count(j) == 6 if factory else game.parts[game.slot] == j
		var sel = game.preview == j if shop or factory else active
		panel(rx, y, 273, 76, Color("182a3bf4") if sel else DARK, SKY if sel else LINE)
		marque(j, rx + 23, y + 37)
		txt(Spec.makers[j], rx + 45, y + 19, 15, Color(Spec.fx[j]), 0, 1)
		txt(
			Spec.lines[j] if factory else Spec.models[game.slot][j].to_upper(),
			rx + 44,
			y + 46,
			17,
			WHITE,
			0,
			2,
			true,
			.83
		)
		if factory and !active:
			var count = game.set_owned(j)
			txt(
				"OWNED" if count == 6 else "%d / 6" % count,
				rx + 257,
				y + 38,
				16,
				DIM if count == 6 else GOLD,
				2
			)
		elif game.has_part(game.slot, j):
			txt("EQUIPPED" if active else "OWNED", rx + 257, y + 38, 14, SKY if active else DIM, 2)
		else:
			icon("credit", rx + 196, y + 38, 20, GOLD)
			txt(Spec.price(game.slot, j), rx + 257, y + 38, 17, GOLD, 2)
	if factory:
		var ready = game.set_owned(game.preview) == 6
		var fitted = game.parts.count(game.preview) == 6
		button(
			"fitset" if ready else "findpart",
			("EQUIPPED" if fitted else "FIT SET") if ready else "PARTS SHOP",
			rx,
			top + 403,
			273,
			66,
			!fitted
		)
	elif shop:
		var owned = game.has_part(game.slot, game.preview)
		button(
			"buy",
			("EQUIPPED" if game.preview == game.parts[game.slot] else "EQUIP") if owned else "BUY & EQUIP",
			rx,
			top + 403,
			273,
			66,
			true
		)
	else:
		button("shop", "PARTS SHOP", rx, top + 403, 273, 66, true, "shop")
	if shop or factory:
		var old = Spec.stats(game.parts)
		var fresh = game.hero.stats
		var changes = []
		for j in 6:
			var diff = fresh[j] - old[j]
			if diff != 0:
				changes.append([["PWR", "SPD", "ARM", "RCH", "kg", "cm"][j], diff])
		if changes:
			var width1 = changes.size() * 100.
			panel(mid - width1 * .5 - 10, my + 26, width1 + 20, 50, DARK)
			for j in changes.size():
				var p = changes[j]
				var x1 = mid - width1 * .5 + j * 100. + 50
				txt(p[0] + "  %+d" % p[1], x1, my + 50, 16, SKY if p[1] > 0 else ORANGE, 1)
	var current = game.hero.parts[game.slot]
	var label = Spec.technology[current] if factory else Spec.talents[game.slot][current]
	panel(rx, top + 481, 273, 40, DARK)
	txt(label, rx + 136, top + 500, 17, Color(Spec.fx[current]), 1)
	var py = h - my - 52
	panel(mid - 207, py - 33, 414, 66, DARK)
	for i in Spec.paints.size():
		var px = mid + (i - 3) * 56
		region("paint/" + str(i), px - 27, py - 28, 54, 56)
		draw_circle(Vector2(px, py), 17, Color(Spec.paints[i]), true, -1, true)
		if i == game.paint:
			draw_arc(Vector2(px, py), 22, 0, TAU, 40, WHITE, 2.4, true)
	txt("PAINT", mid - 223, py, 17, DIM, 2)


func world():
	bar("WORLD TOUR")
	var x = w * .634
	var dx = w - x - mx
	var top = h * .5 - 229
	for i in 5:
		var pos = game.globe.pin(i)
		if (pos - game.globe.position).dot(game.cam.position - pos) > 0:
			var p = game.cam.unproject_position(pos)
			draw_circle(p, 7, ORANGE if i == game.cup else WHITE)
			draw_arc(p, 11 + 3 * sin(game.time * 4.), 0., TAU, 40, ORANGE, 2., true)
			panel(p.x - 64, p.y + 22, 128, 34, DARK)
			txt(Spec.venues[i], p.x, p.y + 38, 16, WHITE, 1)
			region("venue/" + str(i), p.x - 57, p.y - 22, 114, 80)
		var y = top + i * 79
		var active = i == game.cup
		panel(x, y, dx, 69, Color("15293b") if active else DARK, ORANGE if active else LINE)
		txt("%02d" % (i + 1), x + 29, y + 34, 20, ORANGE if active else DIM, 1, 2, true)
		txt(Spec.cups[i].to_upper(), x + 63, y + 22, 20, WHITE, 0, 2, true)
		txt(
			(
				Spec.venues[i]
				+ "    /    "
				+ str(game.cups[i])
				+ " titles"
				+ ("    /    %d of 3 wins" % game.runs[i] if game.runs[i] else "")
			),
			x + 63,
			y + 48,
			15,
			DIM
		)
		icon("next", x + dx - 29, y + 35, 24)
		region("venue/" + str(i), x, y, dx, 69)
	button("cup", "RESUME CUP" if game.runs[game.cup] else "ENTER CUP", x, top + 422, dx, 73, true, "play")
	txt("WIN 3 IN A ROW TO TAKE THE CUP", x + dx * .5, top + 406, 15, DIM, 1, 1)


func settings():
	rect(0, 0, w, h, Color("040a12d9"))
	var x = mid - 265
	var y = h * .5 - 249
	panel(x, y, 530, 498, DARK)
	txt("SETTINGS", x + 36, y + 54, 29, WHITE, 0, 2, true)
	button("back", "", x + 439, y + 25, 59, 57, false, "back")
	for i in 3:
		var cy = y + 104 + i * 85
		var id = ["sound", "quality", "unlock"][i]
		txt(["Sound", "Resolution", "Unlock all parts"][i], x + 35, cy + 32, 22)
		button(
			id,
			[
				"OFF" if game.quiet else "ON",
				"NATIVE" if game.scale_3d == 1. else "ECO",
				"ON" if game.unlock else "OFF"
			][i],
			x + 326,
			cy,
			169,
			61,
			false,
			"",
			i == 2 and game.unlock
		)
	txt("Test parts return to stock when disabled.", mid, y + 365, 17, DIM, 1, 0)
	rect(x + 34, y + 397, 462, 1, LINE)
	button("voice", "VOICE COACH", x + 35, y + 417, 221, 58)
	txt("WINS %d  /  FIGHTS %d" % [game.wins, game.fights], x + 376, y + 446, 16, SKY, 1, 2, true)


func voice_settings():
	var mic = game.voice
	rect(0, 0, w, h, Color("040a12d9"))
	var x = mid - 330
	var y = h * .5 - 296
	panel(x, y, 660, 592, DARK)
	txt("VOICE COACH", x + 36, y + 51, 28, WHITE, 0, 2, true)
	button("back", "", x + 563, y + 23, 61, 57, false, "back")
	txt("Train each call once in a quiet room. Use headphones in fights.", mid, y + 110, 18, WHITE, 1, 0)
	txt("The mic runs during training and enabled bouts. Only sound", mid, y + 148, 17, DIM, 1, 0)
	txt("patterns are saved, on this device. No recordings are kept.", mid, y + 171, 17, DIM, 1, 0)
	for i in 3:
		var top = y + 200 + i * 76
		txt(mic.PROMPTS[i], x + 44, top + 29, 22, WHITE, 0, 1)
		var status = "TRAIN" if mic.templates[i].is_empty() else "RETRAIN"
		button(
			"train/" + str(i),
			"LISTENING" if mic.training == i else status,
			x + 423,
			top,
			190,
			58,
			false,
			"",
			mic.training == i
		)
	txt(mic.hint, mid, y + 455, 18, SKY, 1)
	button("clear", "CLEAR SAMPLES", x + 44, y + 499, 241, 61)
	if mic.complete():
		button("listen", "VOICE ON" if mic.enabled else "VOICE OFF", x + 371, y + 499, 241, 61, mic.enabled)
	else:
		txt("Train all 3 to enable", x + 492, y + 529, 17, DIM, 1)


# Atlas rectangles in 128 x 200 design units. The paired slots have two
# regions so an actual detachment can be marked on the correct side.
const BODY = preload("res://integrity.svg")
const SEGMENTS = [
	[Rect2(48, 0, 32, 27)],
	[Rect2(35, 28, 58, 39)],
	[Rect2(43, 68, 42, 36)],
	[Rect2(0, 29, 33, 74), Rect2(95, 29, 33, 74)],
	[Rect2(0, 105, 27, 24), Rect2(101, 105, 27, 24)],
	[Rect2(27, 105, 35, 95), Rect2(66, 105, 35, 95)]
]
const HEALTHY = Color("c4e6f4")
const CRITICAL = Color("ff5747")
const HEALTH_TINT = Color("76e6d6")


func condition_color(value):
	if value <= .25:
		return CRITICAL
	if value < .55:
		return Color("ff973b")
	if value < .8:
		return GOLD
	if value < 1.:
		return HEALTH_TINT
	return HEALTHY


func condition_label(value):
	if value >= 1.:
		return "100%"
	if value <= 0.:
		return "0%"
	return "%d%%" % clampi(roundi(100. * value), 1, 99)


func part_ratios(i):
	var b = game.bout
	var limits = b.sim.fighters[i].durability
	var ratios = []
	for j in 6:
		ratios.append(clampf(b.display[i][3][j] / limits[j], 0., 1.))
	return ratios


func silhouette(center, scale1, ratios, broken, hit = null):
	var origin = center - Vector2(64, 100) * scale1
	var crosses = []
	for j in 6:
		for side in SEGMENTS[j].size():
			var source = SEGMENTS[j][side]
			var box = Rect2(origin + source.position * scale1, source.size * scale1)
			var value = ratios[j]
			var failed = broken[j] == side
			var missing = failed or (j == 4 and broken[3] == side)
			var tint = condition_color(value)
			if missing:
				tint = Color("72333c")
				crosses.append(box.get_center())
			elif value <= 0.:
				tint = Color("7891a2")
			elif hit and hit.zone == j and (j < 3 or side == hit.side):
				var age = game.bout.render_time - hit.when
				tint = tint.lightened(.55 * (1. - smoothstep(0., .39, age)))
			draw_texture_rect_region(BODY, box, Rect2(source.position * 3., source.size * 3.), tint)
			# Shade the depleted portion of the plate for a non-color cue.
			if !missing and value > 0. and value < 1.:
				var crop = Vector2(1., 1. - value)
				draw_texture_rect_region(
					BODY,
					Rect2(box.position, box.size * crop),
					Rect2(source.position * 3., source.size * 3. * crop),
					tint.darkened(.56)
				)
	for pos in crosses:
		var r = Vector2(6., 6.) * scale1
		var m = Vector2(6., -6.) * scale1
		draw_line(pos - r, pos + r, Color("ff8470"), 2.6, true)
		draw_line(pos - m, pos + m, Color("ff8470"), 2.6, true)


func body_status(i, top, col):
	var b = game.bout
	var values = b.display[i]
	var ratios = part_ratios(i)
	var hit = null
	for k in range(b.wear.cursor - 1, -1, -1):
		var e = b.wear.events[k]
		if b.render_time - e.when > .39:
			break
		if e.source == b.bots[i]:
			hit = e
			break
	var cx = mx + 94 if i == 0 else w - mx - 94
	var cy = top + 85
	panel(cx - 94, top, 188, 170, Color("06101ccc"), Color("60788b80"), 10.)
	rect(cx - 27, top, 54, 2, col)
	silhouette(Vector2(cx, cy), .72, ratios, values[4], hit)
	# Only damaged plates need a readout in the live view.
	for j in 6:
		var amount = ratios[j]
		if amount >= 1.:
			continue
		var side = [-1, 1, 1, -1, -1, 1][j]
		var y = top + [22, 35, 81, 56, 100, 136][j]
		var stem = [14, 22, 18, 42, 46, 24][j]
		var tint = condition_color(amount)
		var dy = [0, 12, -5, 0, 0, 0][j]
		path(
			[cx + side * stem, y + dy, cx + side * (stem + abs(dy)), y, cx + side * 51, y],
			Color(tint, .76),
			1.6
		)
		txt(condition_label(amount), cx + side * 71, y, 17, tint, 1, 2, false, .86)


func damage_report(i, cy):
	var b = game.bout
	var values = b.display[i]
	var x = mx if !i else w - mx - 263
	var col = Color(b.bots[i].paint).lightened(.15)
	var ratios = part_ratios(i)
	panel(x, cy - 147, 263, 294, DARK, LINE)
	txt(Spec.names[game.bot_name if !i else game.foe], x + 19, cy - 117, 23, col, 0, 2, true)
	rect(x + 17, cy - 94, 229, 1, LINE)
	silhouette(Vector2(x + 65, cy + 18), .82, ratios, values[4])
	for j in 6:
		var y = cy - 71 + j * 36
		var tint = condition_color(ratios[j])
		txt(Spec.slots[j].to_upper(), x + 127, y, 16, WHITE, 0, 1, false, .91)
		txt(condition_label(ratios[j]), x + 245, y, 17, tint, 2, 2)
		rect(x + 127, y + 14, 118, 3, Color("2d3b49"))
		rect(x + 127, y + 14, 118 * ratios[j], 3, tint)


func view_picker():
	regions.clear()
	rect(0, 0, w, h, Color("020811cd"))
	var cy = h * .5
	panel(mid - 421, cy - 219, 842, 438, DARK, LINE, 21.)
	button("back", "", mid - 396, cy - 197, 58, 55, false, "back")
	txt("CHOOSE YOUR VIEW", mid, cy - 163, 34, WHITE, 1, 2, true)
	for i in 2:
		var x = mid - 191 + 382 * i
		var id = "normal" if i == 0 else "augmented"
		var col = ORANGE if i == 0 else SKY
		var active = hover == id or pressed == id
		region(id, x - 182, cy - 105, 364, 212)
		panel(x - 182, cy - 105, 364, 212, Color("1b3142" if active else "102031"), col if active else LINE)
		rect(x - 154, cy - 105, 83, 3, col)
		draw_set_transform(Vector2(x, cy - 43))
		if i == 0:
			for z in [0, 15]:
				path([-48,z-6,-23,z-19,23,z-19,48,z-6,48,z+6,23,z+19,-23,z+19,-48,z+6,-48,z-6], col, 3.)
			for k in [-48,-23,23,48]:
				var y = 6 if abs(k) == 48 else 19
				path([k,y,k,y+15], col, 3.)
		else:
			for sx in [-1,1]:
				for sy in [-1,1]:
					path([sx*27,sy*30,sx*43,sy*30,sx*43,sy*15], col, 3.)
			path([-22,-10,0,-21,22,-10,22,10,0,22,-22,10,-22,-10,0,1,22,-10], col, 3.)
			path([0,1,0,22], col, 3.)
		draw_set_transform_matrix(Transform2D.IDENTITY)
		txt("NORMAL" if !i else "AUGMENTED REALITY", x, cy + 29, 26, col, 1, 2, true)
		txt("Watch from the arena" if !i else "Place bots on a real surface", x, cy + 70, 18, WHITE, 1)
	txt("AR uses your rear camera and Google Play Services for AR (ARCore).", mid, cy + 146, 17, DIM, 1)
	txt("Google’s Privacy Policy applies. Choose a safe area away from traffic.", mid, cy + 174, 17, DIM, 1)


func placement():
	var ar = game.ar
	var msg = ar.MESSAGE.get(ar.state, "Finding a surface…")
	if ar.state < 0:
		panel(mid - 357, h * .5 - 141, 714, 282, DARK, LINE)
		txt("AR UNAVAILABLE", mid, h * .5 - 81, 31, WHITE, 1, 2, true)
		txt(msg, mid, h * .5 - 19, 20, DIM, 1)
		button("arena", "NORMAL VIEW", mid - 132, h * .5 + 41, 264, 65, true)
		if !ar.started:
			button("back", "BACK", mid - 321, h * .5 + 41, 165, 65)
			if ar.state != -1:
				button("retry", "RETRY", mid + 156, h * .5 + 41, 165, 65)
		return
	fade(0, 0, w, 165, Color("020814fa"), Color("05091000"), true)
	fade(0, h, w, -154, Color("020611d6"), Color("05091000"), true)
	panel(mid - 293, my + 26, 586, 59, DARK)
	txt(msg, mid, my + 55, 19, WHITE, 1)
	button("arena", "NORMAL VIEW", w - mx - 182, my + 26, 182, 59)
	if ar.started:
		return
	button("back", "", mx, my + 26, 62, 59, false, "back")
	var ready = ar.state == ar.State.PREVIEW
	var target = Vector2(mid, h * .62)
	var color = SKY if ready else WHITE
	draw_circle(target, 4, color)
	for k in 4:
		draw_arc(target, 26, k * PI / 2. + .24, (k + 1) * PI / 2. - .24, 16, color, 3., true)
	var y = h - my - 96
	for i in 3:
		button("size/" + str(i), ["45 CM", "90 CM", "3 M"][i], mid - 370 + i * 139, y, 128, 65, false, "", ar.size_index == i)
	if ready:
		button("place", "PLACE & FIGHT", mid + 66, y, 304, 65, true)
	else:
		panel(mid + 66, y, 304, 65, DARK)
		txt("FINDING SURFACE" if ar.state else "CONNECTING", mid + 218, y + 32, 18, DIM, 1, 2, true)


func live():
	if game.ar and game.ar.state != game.AR.State.LOCKED:
		placement()
		return
	var b = game.bout
	var sim = b.sim
	if b.exiting > 0 and !game.paused:
		return
	var top = my + 23
	fade(0, 0, w, 176, Color("020814fa"), Color("05091000"), true)
	fade(0, h, w, -128, Color("020611d6"), Color("05091000"), true)
	for i in 2:
		var s = b.display[i]
		var col = Color(b.bots[i].paint).lightened(.1)
		var dx = minf(w * .32, mid - mx - 163.)
		var x = mid - 94 - dx if i == 0 else mid + 94
		var label = Spec.names[game.bot_name if !i else game.foe]
		txt(label, x if !i else x + dx, top + 14, 24, WHITE, i * 2, 2, true)
		var stamina_x = x + dx if i == 0 else x
		txt("HP  %d%%" % ceili(s[6] / 1.55), stamina_x, top + 16, 18, col, 2 - i * 2)
		var hp = dx * maxf(0, s[6] / 155.)
		rect(x, top + 38, dx, 12, Color("233042"))
		rect(x if !i else x + dx - hp, top + 38, hp, 12, col)
		var energy = (dx - 87) * minf(1, s[7] / 100.)
		txt("ENERGY", stamina_x, top + 64, 16, DIM, 2 - i * 2)
		rect(x if !i else x + 87, top + 62, dx - 87, 5, Color("263544"))
		rect(x if !i else x + dx - energy, top + 62, energy, 5, WHITE)
		if !game.paused:
			body_status(i, top + 93, col)
	panel(mid - 74, top, 148, 69, DARK)
	var remain = ceili(90. - minf(b.render_time, sim.seconds))
	txt("%d:%02d" % [remain / 60, remain % 60], mid, top + 23, 26, WHITE, 1, 2, true)
	# Keep move names in the clock panel, clear of visors and high kicks.
	var info = "1 V 1" if game.match_type == "quick" else "BOUT " + str(game.round_no + 1)
	var tint = DIM
	if b.slow < 0 and b.delay <= 0 and sim.result == -1 and !game.paused:
		if b.special_clock > 0:
			info = b.special
			tint = DIM.lerp(b.accent, smoothstep(0., .16, b.special_clock))
		elif b.banner > 0 and b.caption:
			info = b.caption
			tint = DIM.lerp(GOLD, smoothstep(0., .16, b.banner))
	var width = 1.
	if info.length() > 10:
		width = minf(1., 132. / heavy.get_string_size(info, HORIZONTAL_ALIGNMENT_LEFT, -1, 17).x)
	txt(info, mid, top + 52, 17, tint, 1, 1, false, width)
	button("back", "", w - mx - 43, top, 55, 55, false, "pause")
	if b.slow >= 0:
		panel(mid - 104, h - my - 87, 208, 54, DARK)
		draw_circle(Vector2(mid - 81, h - my - 60), 5, ORANGE)
		txt("REPLAY   ×0.4", mid + 7, h - my - 61, 19, WHITE, 1, 2, true)
		button("skip", "SKIP", w - mx - 124, h - my - 91, 125, 62)
	elif b.delay > 0:
		for i in 2:
			var x = mx if i == 0 else w - mx - 246
			panel(x, h - my - 85, 246, 52, DARK)
			factory_label(b.bots[i].parts, x + 15, h - my - 59)
		txt(
			"QUICK FIGHT" if game.match_type == "quick" else Spec.cups[game.cup].to_upper(),
			mid,
			h - my - 75,
			29,
			WHITE,
			1,
			2,
			true
		)
		txt("Tap a call to guide your bot for 5 seconds.", mid, h - my - 36, 18, WHITE, 1)
	elif b.exiting <= 0 and sim.result == -1:
		var active = sim.seconds < sim.until
		var recovering = sim.fighters[0].down > .18 or sim.fighters[0].rest > .1
		if recovering:
			panel(mid - 174, h - my - 83, 348, 58, DARK)
			txt("RECOVERING", mid, h - my - 57, 21, ORANGE, 1, 2, true)
			rect(mid - 146, h - my - 33, 292 * (1. - sim.fighters[0].rest / 1.49), 3, ORANGE)
		for i in 0 if recovering else 3:
			var x = mid - 310 + i * 211
			var sel = active and sim.advice == ["Attack", "Defend", "Head"][i]
			button(
				"coach/" + str(i),
				["ATTACK", "DEFEND", "TARGET HEAD"][i],
				x,
				h - my - 86,
				198,
				62,
				false,
				"",
				sel
			)
			if sel:
				rect(x + 11, h - my - 28, 176 * (sim.until - sim.seconds) / 5., 4, SKY)
		if !recovering:
			var title = (
				("MIC ON" if game.voice.listening else "COACH")
				if !active
				else "%ds" % ceili(sim.until - sim.seconds)
			)
			txt(title, mid - 330, h - my - 55, 17, SKY if active else WHITE, 2, 2, true)
	if game.paused:
		regions.clear()
		rect(0, 0, w, h, Color("020711d7"))
		txt("PAUSED", mid, h * .5 - 184, 39, WHITE, 1, 2, true)
		txt("Coach calls guide your bot for 5 seconds.", mid, h * .5 - 111, 19, WHITE, 1, 0)
		for i in 2:
			damage_report(i, h * .5)
		txt("%   Integrity left", mid - 112, h * .5 - 70, 17, GOLD, 1)
		txt("×   Broken part", mid + 112, h * .5 - 70, 17, Color("ff704a"), 1)
		button("back", "RESUME", mid - 146, h * .5 - 42, 292, 69, true)
		button("home", "LEAVE FIGHT", mid - 146, h * .5 + 46, 292, 69)
		if game.ar:
			button("arena", "NORMAL VIEW", mid - 146, h * .5 + 134, 292, 60)


func results():
	rect(0, 0, w, h, Color("040916ba"))
	var b = game.bout
	var won = b.sim.result == 0
	var cup = game.match_type == "cup"
	var next = cup and won and game.round_no < 3
	var top = h * .5 - 212
	panel(mid - 293, top, 586, 424, DARK)
	txt(
		(
			(
				Spec.cups[game.cup].to_upper()
				+ ("    /    %d OF 3 WINS" % game.round_no if won else "    /    RUN OVER")
			)
			if cup
			else "QUICK FIGHT"
		),
		mid,
		top + 42,
		19,
		DIM,
		1,
		2,
		true
	)
	txt(
		("CUP WON" if cup and game.round_no == 3 else "VICTORY") if won else "DEFEAT",
		mid - 5,
		top + 105,
		58,
		SKY if won else ORANGE,
		1,
		2,
		true
	)
	txt(b.sim.cause + "    /    %.1f s" % b.sim.seconds, mid, top + 164, 20, WHITE, 1)
	var s = b.sim.fighters[0]
	txt(
		"%d HITS     %d STRIKES     %d KNOCKDOWNS" % [s.hits, s.strikes, b.sim.fighters[1].knocks],
		mid,
		top + 219,
		17,
		DIM,
		1
	)
	icon("credit", mid - 58, top + 278, 31, GOLD)
	txt("+" + str(game.payout), mid + 22, top + 277, 28, GOLD, 1, 2, true)
	button("back", "WORLD TOUR" if cup else "HOME", mid - 254, top + 330, 223, 63)
	button(
		"again" if next or !cup else "cup",
		"NEXT BOUT" if next else "NEW CUP" if cup else "FIGHT AGAIN",
		mid - 12,
		top + 330,
		265,
		63,
		true
	)


func _draw():
	var size1 = get_viewport_rect().size
	w = size1.x
	h = size1.y
	mid = w * .5
	mx = maxf(52., w * .042)
	my = maxf(0., (h - 720) * .32)
	if OS.has_feature("mobile"):
		var safe = DisplayServer.get_display_safe_area()
		var screen = DisplayServer.screen_get_size()
		mx = maxf(mx, maxf(safe.position.x, screen.x - safe.end.x) * w / screen.x + 14.)
		my = maxf(my, maxf(safe.position.y, screen.y - safe.end.y) * h / screen.y)
	regions.clear()
	match game.page:
		"home":
			home()
		"garage", "shop":
			customize()
		"world":
			world()
		"settings":
			settings()
		"voice":
			voice_settings()
		"fight":
			live()
		"result":
			results()
	if game.choosing:
		view_picker()
	elif game.bubble > 0:
		panel(mid - 153, my + 24, 306, 52, DARK, SKY)
		txt(game.notice, mid, my + 50, 17, WHITE, 1)
	if game.fade > 0:
		rect(0, 0, w, h, Color(.018, .034, .057, game.fade))
