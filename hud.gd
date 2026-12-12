extends "res://ui_skin.gd"


func home():
	gradient_sides()
	bar()
	var left = mx
	var cy = h * .5
	var dx = clampf(w * .237, 296., 352.)
	factory_label(game.parts, left + 2, cy - 206)
	title(Spec.names[game.bot_name], left, cy - 150, 69, WHITE, 0, dx - 48, 1.)
	region("name", left, cy - 187, dx, 78)
	icon("edit", left + dx - 20, cy - 148, 25, SKY if hover == "name" else DIM)
	txt("%d  WINS" % game.wins, left + 2, cy - 90, 17, WHITE, 0, 2)
	txt("%d  FIGHTS" % game.fights, left + dx * .5, cy - 90, 17, DIM, 0, 2)
	for j in 3:
		var id = ["garage", "shop", "world"][j]
		var y = cy - 42 + j * 72
		var hot = hover == id or pressed == id
		region(id, left, y, dx, 68)
		fade(left, y, dx, 67, Color("22435af9" if hot else "102335ea"), Color("142b4137"))
		rect(left, y + 66, dx, 1, LINE)
		if hot:
			rect(left, y + 6, 3, 55, SKY)
		icon(id, left + 29, y + 33, 31, SKY if hot else ORANGE)
		title(["GARAGE", "PARTS SHOP", "WORLD TOUR"][j], left + 61, y + 34, 22, WHITE, 0, dx - 100)
		icon("next", left + dx - 16, y + 34, 19, SKY if hot else DIM)
	button("fight", "QUICK FIGHT", left, h - my - 121, dx, 82, true, "play")
	var span = clampf(w * .191, 238., 292.)
	var rx = w - mx - span
	var top = cy - 205
	overline("PERFORMANCE", rx, top)
	for i in 4:
		var y = top + 47 + 54 * i
		var value = mini(100, game.hero.stats[i])
		icon(Spec.focus[i].to_lower(), rx + 12, y, 23, DIM)
		txt(Spec.focus[i].to_upper(), rx + 34, y, 17, WHITE, 0, 1)
		txt(value, rx + span, y, 22, WHITE, 2, 2, true)
		var unit = (span - 3) / 10.
		for j in 10:
			var ratio = clampf(value * .1 * reveal() - j, 0., 1.)
			stripe(rx + j * unit, y + 18, unit - 3, 6, Color("2a4053"), 2)
			if ratio > 0:
				stripe(rx + j * unit, y + 18, (unit - 3) * ratio, 6, Color("2ab9cf").lerp(SKY, j / 9.), 2)
	var s = game.hero.stats
	for i in 2:
		var x = rx + i * (span * .53)
		txt(["HEIGHT", "MASS"][i], x, top + 278, 16, DIM)
		txt(["%.2f m" % (s[5] / 100.), "%d kg" % s[4]][i], x, top + 307, 23, WHITE, 0, 2, true)
	overline("SPECIAL ATTACKS", rx, top + 374)
	for i in 2:
		var j = game.parts[i + 4]
		var y = top + 420 + i * 53
		chassis_icon(i + 4, rx + 16, y, 33, Color(Spec.fx[j]))
		title(Spec.models[i + 4][j], rx + 45, y, 19, WHITE, 0, span - 45)
	var y = h - my - 42
	icon("rotate", mid - 82, y, 24, WHITE)
	txt("DRAG TO ROTATE", mid - 60, y, 16, WHITE, 0, 2)


func customize():
	gradient_sides()
	var shop = game.page == "shop"
	var factory = game.factory
	bar("PARTS SHOP" if shop else "GARAGE")
	var x = mx
	var top = h * .5 - 230
	var dx = 245.
	overline("EQUIPPED", x, top)
	for i in 6:
		var y = top + 26 + i * 71
		var sel = !factory and game.slot == i
		var id = "slot/" + str(i)
		region(id, x, y, dx, 68)
		fade(
			x,
			y,
			dx,
			68,
			Color("88341b" if sel else "1a3448" if hover == id else "0e1e30ed"),
			Color("6025148c" if sel else "0713239a")
		)
		rect(x, y + 67, dx, 1, ORANGE if sel else LINE)
		if sel:
			rect(x, y, 4, 68, ORANGE)
		chassis_icon(i, x + 33, y + 34, 36, Color("ff9454") if sel else DIM)
		title(Spec.slots[i], x + 68, y + 23, 18)
		txt(Spec.makers[game.parts[i]], x + 68, y + 48, 16, WHITE if sel else DIM)
		icon("next", x + dx - 19, y + 34, 21, ORANGE if sel else DIM)
	if !shop:
		button("sets", "PARTS" if factory else "FACTORY SETS", x, top + 472, dx, 63, false, "", factory)
	var width = 300.
	var rx = w - mx - width
	overline("FACTORY SETS" if factory else Spec.slots[game.slot].to_upper(), rx, top)
	for j in 4:
		var y = top + 26 + j * 91
		var id = ("setpreview/" if factory else "preview/" if shop else "equip/") + str(j)
		region(id, rx, y, width, 83)
		var active = game.parts.count(j) == 6 if factory else game.parts[game.slot] == j
		var sel = game.preview == j if shop or factory else active
		var col = Color(Spec.fx[j])
		var base = Color("192c3e") if hover == id else Color("101e2df5")
		surface(rx, y, width, 83, base.lerp(col, .19) if sel else base, Color("071220f7"))
		if sel:
			rect(rx, y + 12, 4, 71, col)
			rect(rx, y + 81, width - 10, 2, col)
		marque(j, rx + 29, y + 25)
		txt(Spec.makers[j], rx + 53, y + 24, 16, col, 0, 2)
		title(
			Spec.lines[j] if factory else Spec.models[game.slot][j], rx + 18, y + 57, 21, WHITE, 0, width - 36
		)
		var owned = game.set_owned(j) if factory else int(game.has_part(game.slot, j))
		if active:
			icon("check", rx + width - 111, y + 24, 18, SKY)
			txt("EQUIPPED", rx + width - 17, y + 24, 15, SKY, 2, 2)
		elif owned == (6 if factory else 1):
			txt("OWNED", rx + width - 17, y + 24, 15, DIM, 2, 2)
		elif factory:
			txt("%d / 6" % owned, rx + width - 17, y + 24, 17, GOLD, 2, 2)
		else:
			icon("credit", rx + width - 72, y + 24, 20, GOLD)
			txt(Spec.price(game.slot, j), rx + width - 17, y + 24, 18, GOLD, 2, 2)
	var current = game.hero.parts[game.slot]
	var label = Spec.technology[current] if factory else Spec.talents[game.slot][current]
	fade(rx, top + 399, width, 49, Color("071425f5"), Color("071425a0"))
	icon("power", rx + 24, top + 423, 21, Color(Spec.fx[current]))
	txt(label, rx + 48, top + 423, 18, WHITE)
	if factory:
		var ready = game.set_owned(game.preview) == 6
		var fitted = game.parts.count(game.preview) == 6
		button(
			"fitset" if ready else "findpart",
			("EQUIPPED" if fitted else "FIT SET") if ready else "PARTS SHOP",
			rx,
			top + 469,
			width,
			68,
			!fitted
		)
	elif shop:
		var owned = game.has_part(game.slot, game.preview)
		var active = game.preview == game.parts[game.slot]
		button(
			"buy",
			("EQUIPPED" if active else "EQUIP") if owned else "BUY & EQUIP",
			rx,
			top + 469,
			width,
			68,
			!active
		)
	else:
		button("shop", "PARTS SHOP", rx, top + 469, width, 68, true, "shop")
	if shop or factory:
		var old = Spec.stats(game.parts)
		var changes = []
		for j in 6:
			var diff = game.hero.stats[j] - old[j]
			if diff:
				changes.append([["PWR", "SPD", "ARM", "RCH", "kg", "cm"][j], diff])
		if changes:
			var step1 = minf(96., (w - 2 * mx - 530) / changes.size())
			var start = mid + 45 - step1 * changes.size() * .5
			surface(start - 8, my + 23, changes.size() * step1 + 16, 57, Color("132537"), DARK)
			for j in changes.size():
				var p = changes[j]
				var x1 = start + j * step1 + step1 * .5
				txt(p[0] + "  %+d" % p[1], x1, my + 51, 17, SKY if p[1] > 0 else ORANGE, 1, 2, false, .94)
	var py = h - my - 53
	surface(mid - 244, py - 33, 470, 67, Color("192939"), DARK)
	txt("PAINT", mid - 221, py, 16, DIM)
	for i in Spec.paints.size():
		var px = mid + 25 + (i - 3) * 55
		region("paint/" + str(i), px - 27, py - 30, 54, 60)
		var tint = Color(Spec.paints[i])
		stripe(px - 20, py - 17, 34, 34, tint, 7.)
		stripe(px - 14, py - 16, 34, 9, tint.lightened(.23), 2.)
		if i == game.paint:
			path(
				[px - 25, py + 21, px - 16, py - 21, px + 26, py - 21, px + 17, py + 21, px - 25, py + 21],
				WHITE,
				2.4
			)
			icon("check", px, py, 20, INK)


# Five original venue marks at a common 44-unit scale.
func landmark(index, x, y, col):
	draw_set_transform(Vector2(x, y))
	match index:
		0:  # Lisbon suspension bridge
			for i in [-1, 1]:
				path([i * 13, 14, i * 13, -14], col, 3.)
				path([i * 22, 3, i * 13, -11, i * 7, -5, 0, -3], col)
				path([i * 6, -4, i * 6, 5], col, 1.5)
			path([-22, 5, 22, 5], col, 2.7)
		1:  # New York skyline
			path(
				[
					-20,
					15,
					-20,
					-3,
					-12,
					-3,
					-12,
					9,
					-7,
					9,
					-7,
					-9,
					-3,
					-9,
					-3,
					-15,
					3,
					-15,
					3,
					-9,
					7,
					-9,
					7,
					5,
					11,
					5,
					11,
					-4,
					18,
					-8,
					18,
					15,
					-20,
					15
				],
				col
			)
			path([0, -15, 0, -21], col)
			for i in 4:
				rect(-3, -6 + i * 5, 6, 2, col)
		2:  # Tokyo tower
			for i in [-1, 1]:
				path([i * 15, 16, i * 8, 6, i * 5, -3, 0, -21], col, 2.3)
			path([-15, 16, -6, 9, 6, 9, 15, 16], col)
			path([-11, 4, 11, 4], col, 3.)
			path([-6, -5, 6, -5], col, 2.5)
		3:  # Table Mountain
			path([-22, 10, -16, 1, -10, 4, -4, -10, 10, -10, 15, -2, 21, 6], col, 2.6)
			path([-17, 10, -6, 10, 5, 0, 9, 3, 14, 0], col)
			path([-14, 15, 16, 15], col, 2.6)
		4:  # Sydney harbour
			path([-22, 12, 22, 12], col, 2.7)
			path([-14, 8, -20, -2, -12, 0, -7, 5, -11, -13, -1, -10, 5, -3], col)
			path([-5, 8, 2, -4, 10, -12, 18, -15, 12, 3, 20, 1, 16, 8, -14, 8], col, 2.4)
			path([1, 8, 9, 4, 13, 3], col)
	draw_set_transform_matrix(Transform2D.IDENTITY)


func world():
	fade(w, 0, -w * .46, h, Color("071526"), Color("08132300"))
	bar("WORLD TOUR")
	var x = w * .622
	var dx = w - x - mx
	var top = h * .5 - 231
	overline("CHAMPIONSHIPS", x, top)
	var labels = []
	# Visible pins have separate regions from their corresponding event rows.
	for i in 5:
		var pos = game.globe.pin(i)
		if (pos - game.globe.position).dot(game.cam.position - pos) <= 0:
			continue
		var point = game.cam.unproject_position(pos)
		var active = i == game.cup
		var col = ORANGE if active else WHITE
		draw_circle(point, 9, INK)
		draw_circle(point, 6, col)
		draw_arc(point, 13 + 2 * sin(game.time * 3.), 0., TAU, 32, col, 2., true)
		var label_x = clampf(point.x, mx + 64, x - 80)
		var label_y = clampf(point.y + 39, my + 115, h - my - 30)
		var r = Rect2(label_x - 65, label_y - 18, 130, 36)
		for other in labels:
			if r.intersects(other):
				r.position.y = other.position.y - 40
		labels.append(r)
		surface(
			r.position.x,
			r.position.y,
			130,
			36,
			Color("ff883c") if active else Color("152839"),
			ORANGE if active else DARK,
			6.
		)
		txt(Spec.venues[i], label_x, r.get_center().y, 17, INK if active else WHITE, 1, 2)
		region(
			"pin/" + str(i),
			r.position.x,
			minf(point.y - 13, r.position.y),
			130,
			absf(r.position.y - point.y) + 58
		)
	for i in 5:
		var y = top + 26 + i * 78
		var active = i == game.cup
		var id = "venue/" + str(i)
		var col = ORANGE if active else DIM
		surface(
			x,
			y,
			dx,
			72,
			Color("283d50") if active or hover == id else Color("132437"),
			Color("0f1b28") if active else Color("091320")
		)
		if active:
			rect(x, y + 12, 4, 60, ORANGE)
			rect(x, y + 70, dx - 10, 2, ORANGE)
		landmark(i, x + 36, y + 36, col)
		title(Spec.cups[i], x + 69, y + 24, 20, WHITE, 0, dx - 146)
		txt(Spec.venues[i], x + 70, y + 51, 17, DIM)
		for j in 3:
			stripe(x + dx - 137 + j * 19, y + 48, 15, 7, SKY if game.runs[i] > j else Color("354d60"), 2)
		icon("cup", x + dx - 51, y + 35, 24, GOLD if game.cups[i] else DIM)
		txt(game.cups[i], x + dx - 15, y + 35, 17, WHITE, 2, 2)
		region(id, x, y, dx, 72)
	var wins = game.runs[game.cup]
	txt("%d / 3 wins   •   Win three in a row" % wins, x + dx * .5, top + 441, 17, WHITE, 1)
	button("cup", "RESUME CUP" if wins else "ENTER CUP", x, top + 469, dx, 71, true, "play")


func settings():
	modal("SETTINGS", 740, 536)
	var x = mid - 332
	var y = h * .5 - 143
	for i in 3:
		var cy = y + i * 93
		var id = ["sound", "quality", "unlock"][i]
		var active = [!game.quiet, game.scale_3d == 1., game.unlock][i]
		icon(["sound", "quality", "garage"][i], x + 22, cy + 35, 31, SKY if active else DIM)
		title(["SOUND", "RESOLUTION", "UNLOCK ALL PARTS"][i], x + 65, cy + 20, 20)
		txt(
			[
				"Interface and fight sounds",
				"Native detail or lower power use",
				"Unowned parts reset when disabled"
			][i],
			x + 65,
			cy + 52,
			17,
			DIM
		)
		var sx = x + 475
		region(id, sx, cy, 187, 69)
		surface(sx, cy + 4, 187, 61, Color("1e3949") if active else Color("1a2939"), Color("101c2a"))
		txt(
			("NATIVE" if active else "ECO") if i == 1 else ("ON" if active else "OFF"),
			sx + 18,
			cy + 34,
			18,
			WHITE,
			0,
			2
		)
		stripe(sx + 109, cy + 23, 58, 23, Color("287f8f") if active else Color("374653"), 5)
		stripe(sx + (137 if active else 109), cy + 20, 29, 29, SKY if active else DIM, 6)
		rect(x, cy + 80, 661, 1, LINE)
	button("voice", "VOICE COACH", x, y + 296, 287, 68, false, "mic")
	txt("%d WINS    /    %d FIGHTS" % [game.wins, game.fights], x + 663, y + 331, 18, DIM, 2, 2)


func voice_settings():
	var mic = game.voice
	modal("VOICE COACH", 804, 594)
	var x = mid - 362
	var y = h * .5 - 297
	txt("Train each call in a quiet room. Use headphones during fights.", x, y + 134, 19, WHITE)
	txt(
		"The mic runs during training and enabled fights. Only patterns stay on this device.",
		x,
		y + 166,
		17,
		DIM,
		0,
		0
	)
	for i in 3:
		var cy = y + 196 + i * 79
		var saved = !mic.templates[i].is_empty()
		var recording = mic.training == i
		icon(["attack", "armor", "target"][i], x + 24, cy + 32, 32, SKY if saved else ORANGE)
		title(mic.PROMPTS[i], x + 65, cy + 32, 22, WHITE, 0, 300)
		if recording:
			for k in 12:
				var level = 6 + 19 * absf(sin(game.time * 6. + k * .72))
				rect(x + 380 + 8 * k, cy + 32 - level * .5, 4, level, SKY)
		elif saved:
			icon("check", x + 463, cy + 32, 24, SKY)
		button(
			"train/" + str(i),
			"LISTENING" if recording else "RETRAIN" if saved else "TRAIN",
			x + 501,
			cy,
			223,
			63,
			false,
			"",
			recording
		)
		rect(x, cy + 71, 724, 1, LINE)
	txt(mic.hint if mic.hint else "Tap Train, then speak when prompted.", mid, y + 461, 18, SKY, 1)
	button("clear", "CLEAR SAMPLES", x, y + 503, 294, 62)
	if mic.complete():
		button("listen", "VOICE ON" if mic.enabled else "VOICE OFF", x + 440, y + 503, 284, 62, mic.enabled)
	else:
		txt("Train all three calls to enable", x + 724, y + 534, 18, DIM, 2)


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


const MARK_SIDE = [-1, 1, 1, -1, -1, 1]
const MARK_Y = [22, 35, 81, 56, 100, 136]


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
	fade(cx - 94, top, 188, 170, Color("05101ded"), Color("05101d80"), true)
	rect(cx - 94, top, 188, 1, LINE)
	stripe(cx - 25, top, 50, 3, col)
	for s in [-1, 1]:
		stripe(cx + s * 93, top + 153, 2, 15, LINE, 0.)
		stripe(cx + s * 93, top + 167, -s * 15, 2, LINE, 0.)
	silhouette(Vector2(cx, cy), .72, ratios, values[4], hit)
	# Only damaged plates need a readout in the live view.
	for j in 6:
		var amount = ratios[j]
		if amount >= 1.:
			continue
		var side = MARK_SIDE[j]
		var y = top + MARK_Y[j]
		var stem = [14, 22, 18, 42, 46, 24][j]
		var tint = condition_color(amount)
		var dy = [0, 12, -5, 0, 0, 0][j]
		var line = Color(tint, .76)
		if dy:
			stripe(cx + side * (stem + abs(dy)), y + dy, side * 2, -dy, line, -side * abs(dy))
		stripe(cx + side * (stem + abs(dy)), y - 1, side * (51 - stem - abs(dy)), 2, line, 0.)
	for j in 6:
		var amount = ratios[j]
		if amount >= 1.:
			continue
		var side = MARK_SIDE[j]
		var y = top + MARK_Y[j]
		var tint = condition_color(amount)
		txt(condition_label(amount), cx + side * 71, y, 17, tint, 1, 2, false, .86)


func fighter_name(i):
	return Spec.names[game.bot_name if !i else game.foe]


func fighter_color(i):
	# A brighter readout preserves contrast for the red and violet paints.
	return Color(game.bout.bots[i].paint).lightened(.22)


func damage_report(i, cy):
	var b = game.bout
	var dx = minf(341., mid - mx - 174)
	var x = mx if !i else w - mx - dx
	var col = fighter_color(i)
	var ratios = part_ratios(i)
	surface(x, cy - 168, dx, 336, Color("142638"), DARK, 18.)
	stripe(x + 21, cy - 168, dx - 42, 4, col)
	title(fighter_name(i), x + 21, cy - 130, 27, col, 0, dx - 85)
	marque(b.bots[i].parts[1], x + dx - 33, cy - 130)
	rect(x + 19, cy - 99, dx - 38, 1, LINE)
	silhouette(Vector2(x + 73, cy + 29), .9, ratios, b.display[i][4])
	for j in 6:
		var y = cy - 73 + j * 40
		var tint = condition_color(ratios[j])
		txt(Spec.slots[j].to_upper(), x + 144, y, 16, WHITE)
		txt(condition_label(ratios[j]), x + dx - 18, y, 17, tint, 2, 2)
		rect(x + 144, y + 15, dx - 162, 4, Color("2d3b49"))
		rect(x + 144, y + 15, (dx - 162) * ratios[j], 4, tint)


func pause_screen():
	regions.clear()
	rect(0, 0, w, h, Color("030a15db"))
	var cy = h * .5
	title("PAUSED", mid, cy - 241, 46, WHITE, 1)
	for i in 2:
		damage_report(i, cy)
	overline("COACHING", mid - 77, cy - 119)
	txt("Calls guide your bot for 5 seconds.", mid, cy - 76, 18, WHITE, 1)
	button("back", "RESUME", mid - 150, cy - 32, 300, 68, true, "play")
	button("home", "LEAVE FIGHT", mid - 150, cy + 52, 300, 65)
	if game.ar:
		button("arena", "NORMAL VIEW", mid - 150, cy + 132, 300, 62)
	txt("%   Integrity remaining", mid - 27, cy + 245, 18, DIM, 2)
	txt("×   Broken part", mid + 27, cy + 245, 18, Color("ff8566"))


const VIEWS = [preload("res://ringside.png"), preload("res://tabletop.png")]


func view_picker():
	regions.clear()
	modal("CHOOSE YOUR VIEW", 1012, 552)
	var y = h * .5 - 150
	for i in 2:
		var x = mid - 472 + i * 481
		var id = "normal" if !i else "augmented"
		var col = ORANGE if !i else SKY
		var hot = hover == id or pressed == id
		region(id, x, y, 463, 306)
		draw_texture_rect(VIEWS[i], Rect2(x, y, 463, 216), false)
		fade(x, y + 124, 463, 92, Color("06111e00"), Color("081322"), true)
		fade(x, y + 216, 463, 90, Color("081322"), Color("0e1e2d") if !hot else Color("20374b"), true)
		if i:
			for sx in [-1, 1]:
				for sy in [-1, 1]:
					var px = x + 231 + sx * 185
					var py = y + 102 + sy * 76
					path([px - sx * 22, py, px, py, px, py - sy * 22], col, 3.)
		else:
			rect(x + 21, y + 20, 83, 29, DARK)
			draw_circle(Vector2(x + 36, y + 35), 5, ORANGE)
			txt("LIVE", x + 49, y + 34, 16, WHITE, 0, 2)
		title("NORMAL" if !i else "AUGMENTED REALITY", x + 23, y + 227, 27, col, 0, 371)
		txt("Watch from the arena" if !i else "Place bots on a real surface", x + 24, y + 269, 19, WHITE)
		icon("next", x + 421, y + 249, 29, col)
		rect(x, y + 303, 463, 3, col)
		if hot:
			draw_rect(Rect2(x, y, 463, 306), col, false, 2.)
	txt("AR uses your rear camera and Google Play Services for AR (ARCore).", mid, y + 347, 17, WHITE, 1)
	txt("Google’s Privacy Policy applies. Choose a safe area away from traffic.", mid, y + 376, 17, DIM, 1)


# Preview only. Project the same 9-unit circle the Android bridge tests.
# Break the outline at the near plane instead of wrapping behind the camera.
func area_guide(ar):
	var cam = game.cam
	var first = Vector3.RIGHT * 4.5
	var last = Vector2.ZERO if cam.is_position_behind(first) else cam.unproject_position(first)
	for k in 64:
		var angle = (k + 1) * TAU / 64.
		var point = Vector3(cos(angle), 0, sin(angle)) * 4.5
		var next = Vector2.ZERO if cam.is_position_behind(point) else cam.unproject_position(point)
		if last != Vector2.ZERO and next != Vector2.ZERO:
			var verified = ar.coverage & (1 << (k >> 1))
			var edge = SKY if verified else GOLD
			var end = next if verified else last.lerp(next, .69)
			draw_line(last, end, Color("02111e8f"), 5., true)
			draw_line(last, end, edge, 2.4, true)
		last = next


func far_control(id, label, values, index, x, y):
	surface(x, y, 268, 68, Color("162b40"), DARK)
	txt(label, x + 134, y + 18, 14, DIM, 1)
	title("%d M" % values[index], x + 134, y + 45, 22, SKY, 1)
	if index > 0:
		button(id + "/-1", "", x, y, 64, 68, false, "back")
	if index < values.size() - 1:
		button(id + "/1", "", x + 204, y, 64, 68, false, "next")


func placement():
	var ar = game.ar
	var msg = ar.guidance()
	if ar.state < 0:
		surface(mid - 357, h * .5 - 141, 714, 282, Color("172e43"), DARK, 20.)
		title("AR UNAVAILABLE", mid, h * .5 - 81, 32, ORANGE, 1)
		txt(msg, mid, h * .5 - 19, 20, DIM, 1)
		button("arena", "NORMAL VIEW", mid - 132, h * .5 + 41, 264, 65, true)
		if !ar.started:
			button("back", "BACK", mid - 321, h * .5 + 41, 165, 65)
			if ar.state != -1:
				button("retry", "RETRY", mid + 156, h * .5 + 41, 165, 65)
		return
	var ready = ar.ready_to_place()
	var distant = ar.size_index == ar.FAR
	if ready and !distant:
		area_guide(ar)
	fade(0, 0, w, 165, Color("020814fa"), Color("05091000"), true)
	fade(0, h, w, -154, Color("020611d6"), Color("05091000"), true)
	surface(mid - 293, my + 26, 586, 59, Color("172e43"), DARK)
	txt(msg, mid, my + 55, 19, WHITE, 1)
	if ar.needs_distance(game.cam, game.bout.bots):
		var notice = "Aim farther ahead to see both bots." if ar.size_index == 2 else "Raise the phone to see both bots."
		if distant:
			notice = "Increase distance or reduce bot height."
		surface(mid - 229, my + 92, 458, 47, Color("152839"), DARK)
		txt(notice, mid, my + 115, 18, GOLD, 1)
	button("arena", "NORMAL VIEW", w - mx - 182, my + 26, 182, 59)
	if ar.started:
		return
	button("back", "", mx, my + 26, 62, 59, false, "back")
	var target = game.cam.unproject_position(Vector3.ZERO) if ready else Vector2(mid, h * ar.AIM_Y)
	var color = GOLD if ar.state == ar.State.ASSISTED else SKY if ready else WHITE
	draw_circle(target, 32, Color("0813217a"))
	draw_circle(target, 4, color)
	for k in 4:
		draw_arc(target, 26, k * PI / 2. + .24, (k + 1) * PI / 2. - .24, 16, color, 3., true)
	var y = h - my - 96
	if distant:
		far_control("distance", "DISTANCE", ar.DISTANCES, ar.distance_index, mx, y - 86)
		far_control("height", "BOT HEIGHT", ar.HEIGHTS, ar.height_index, w - mx - 268, y - 86)
	for i in ar.LABELS.size():
		button(
			"size/" + str(i),
			ar.LABELS[i],
			mid - 400 + i * 126,
			y,
			115,
			65,
			false,
			"",
			ar.size_index == i
		)
	if ready:
		var label = "CONFIRM & FIGHT" if ar.state == ar.State.ASSISTED else "PLACE & FIGHT"
		button("place", label, mid + 104, y, 296, 65, true)
	else:
		surface(mid + 104, y, 296, 65, Color("162b40"), DARK)
		var label = "FINDING SURFACE" if ar.state else "CONNECTING"
		if distant and ar.state:
			label = "TRACKING CAMERA"
		if ar.state == ar.State.STEADY:
			label = "CHECKING LEVEL"
		title(label, mid + 252, y + 32, 18, DIM, 1)


func score_strip(i, top):
	var b = game.bout
	var s = b.display[i]
	var col = fighter_color(i)
	var dx = minf(495., mid - mx - 187.)
	var x = mid - 101 - dx if !i else mid + 101
	var edge = x if !i else x + dx
	var inner = x + dx if !i else x
	var sign1 = 1 if !i else -1
	var align = i * 2
	var hp = clampf(s[6] / 155., 0., 1.)
	var charge = clampf(s[7] / 100., 0., 1.)
	fade(x - 10, top - 5, dx + 20, 82, Color("03101ef2"), Color("0208148e"), true)
	stripe(edge + (1 if !i else -10), top + 2, 7, 23, col, 5.)
	title(fighter_name(i), edge + sign1 * 26, top + 14, 26, WHITE, align, dx - 137)
	txt("%d%%" % ceili(hp * 100.), inner, top + 14, 22, col if hp > .25 else CRITICAL, 2 - align, 2, true)
	txt("HP", inner - sign1 * 72, top + 14, 16, DIM, 2 - align, 1)
	var bar_y = top + 35
	rect(x, bar_y, dx, 14, Color("304052"))
	# Sample the visible timeline. During replays, live health would
	# show the outcome of an impact before the strike has landed.
	var timeline = b.highlight if b.slow >= 0 else b.history
	var cursor = int(b.slow) if b.slow >= 0 else timeline.size() - 1
	if cursor > 0:
		var old = timeline[maxi(0, cursor - 16)][0][i][6]
		var loss = maxf(0., old / 155. - hp) * dx
		if loss > 0:
			rect(x + dx * hp if !i else x + dx * (1. - hp) - loss, bar_y, loss, 14, Color("ffb55b"))
	var fill = dx * hp
	var start = x if !i else x + dx - fill
	if fill > 0:
		fade(start, bar_y, fill, 14, col, col.darkened(.24), true)
		rect(start, bar_y, fill, 2, col.lightened(.37))
	for j in range(1, 10):
		stripe(x + dx * j * .1 - 2, bar_y, 2, 14, Color("051122a0"), 4.)
	var energy = dx - 88
	var ex = x if !i else x + 88
	txt("ENERGY", inner, top + 63, 15, DIM, 2 - align, 2)
	rect(ex, top + 60, energy, 6, Color("2f4154"))
	rect(
		ex if !i else ex + energy * (1. - charge),
		top + 60,
		energy * charge,
		6,
		WHITE if charge > .2 else GOLD
	)
	body_status(i, top + 90, col)


func clock_plate(top):
	var b = game.bout
	var sim = b.sim
	surface(mid - 89, top - 7, 178, 88, Color("1a3045"), Color("060d16"), 14.)
	var remain = ceili(90. - minf(b.render_time, sim.seconds))
	txt(
		"%d:%02d" % [remain / 60, remain % 60],
		mid,
		top + 19,
		33,
		WHITE if remain > 10 else ORANGE,
		1,
		2,
		true
	)
	var info = "1 V 1" if game.match_type == "quick" else "BOUT " + str(game.round_no + 1)
	var tint = DIM
	if b.slow >= 0:
		info = "REPLAY"
		tint = ORANGE
	elif b.delay <= 0 and sim.result == -1:
		if b.special_clock > 0:
			info = b.special
			tint = DIM.lerp(b.accent, smoothstep(0., .16, b.special_clock))
		elif b.banner > 0 and b.caption:
			info = b.caption
			tint = DIM.lerp(GOLD, smoothstep(0., .16, b.banner))
	var length = heavy.get_string_size(info, HORIZONTAL_ALIGNMENT_LEFT, -1, 17).x
	txt(info, mid, top + 55, 17, tint, 1, 1, false, minf(1., 154. / maxf(length, 1.)))
	stripe(mid - 32, top + 78, 64, 3, tint, 2.)


func coaching():
	var sim = game.bout.sim
	var active = sim.seconds < sim.until
	var y = h - my - 88
	if sim.fighters[0].down > .18 or sim.fighters[0].rest > .1:
		surface(mid - 172, y, 344, 62, Color("17293a"), DARK)
		title("RECOVERING", mid, y + 28, 21, ORANGE, 1)
		rect(mid - 164, y + 56, 322 * clampf(1. - sim.fighters[0].rest / 1.49, 0., 1.), 4, ORANGE)
		return
	var prompt = "MIC ON" if game.voice.listening else "COACH"
	var remaining = clampf(sim.until - sim.seconds, 0., 5.)
	txt(
		"%ds" % ceili(remaining) if active else prompt,
		mid - 358,
		y + 32,
		18,
		SKY if active else WHITE,
		2,
		2,
		true
	)
	for i in 3:
		var x = mid - 337 + i * 228
		var sel = active and sim.advice == ["Attack", "Defend", "Head"][i]
		var id = "coach/" + str(i)
		var hot = hover == id or pressed == id
		var col = SKY if sel else WHITE
		region(id, x, y, 218, 65)
		surface(
			x, y, 218, 65, Color("175368") if sel else Color("20394c") if hot else Color("15283bec"), DARK
		)
		icon(["attack", "armor", "target"][i], x + 29, y + 32, 27, SKY if sel else ORANGE)
		title(["ATTACK", "DEFEND", "TARGET HEAD"][i], x + 54, y + 33, 19, col, 0, 149)
		if sel:
			stripe(x + 5, y + 59, 202 * remaining / 5., 4, SKY, 1.)


func live():
	if game.ar and game.ar.state != game.AR.State.LOCKED:
		placement()
		return
	var b = game.bout
	if game.paused:
		pause_screen()
		return
	if b.exiting > 0:
		return
	var top = my + 20
	fade(0, 0, w, 159, Color("030913f9"), Color("03091300"), true)
	fade(0, h, w, -128, Color("020611df"), Color("05091000"), true)
	for i in 2:
		score_strip(i, top)
	clock_plate(top)
	button("back", "", w - mx - 58, top, 58, 58, false, "pause")
	if b.slow >= 0:
		surface(mid - 143, h - my - 85, 286, 59, Color("1c3044"), DARK)
		ticks(mid - 118, h - my - 55, ORANGE, 3, 20)
		title("REPLAY", mid - 78, h - my - 55, 21, WHITE)
		txt("×0.4", mid + 92, h - my - 55, 20, ORANGE, 1, 2, true)
		var track = clampf(b.slow / maxi(1, b.highlight.size()), 0., 1.)
		rect(mid - 135, h - my - 30, 262, 3, LINE)
		rect(mid - 135, h - my - 30, 262 * track, 3, ORANGE)
		button("skip", "SKIP", w - mx - 140, h - my - 88, 140, 64)
	elif b.delay > 0:
		var bottom = h - my - 61
		for i in 2:
			var x = mx if !i else w - mx - 247
			surface(x, bottom - 30, 247, 60, Color("132539"), DARK)
			factory_label(b.bots[i].parts, x + 15, bottom)
		title(
			"QUICK FIGHT" if game.match_type == "quick" else Spec.cups[game.cup],
			mid,
			bottom - 14,
			31,
			WHITE,
			1,
			448
		)
		txt("Tap a call to guide your bot for 5 seconds.", mid, bottom + 23, 18, WHITE, 1)
	elif b.sim.result == -1:
		coaching()


func results():
	rect(0, 0, w, h, Color("020915bc"))
	var sim = game.bout.sim
	var won = sim.result == 0
	var cup = game.match_type == "cup"
	var next = cup and won and game.round_no < 3
	var top = h * .5 - 275
	var accent = SKY if won else ORANGE
	surface(mid - 406, top, 812, 550, Color("14283bf9"), Color("06101bf9"), 23.)
	stripe(mid - 125, top, 250, 5, accent)
	var event = "QUICK FIGHT"
	if cup:
		event = (
			Spec.cups[game.cup].to_upper()
			+ ("    /    %d OF 3 WINS" % game.round_no if won else "    /    RUN OVER")
		)
	txt(event, mid, top + 45, 18, WHITE, 1, 2)
	title(
		"CUP WON" if cup and won and !next else "VICTORY" if won else "DEFEAT",
		mid - 4,
		top + 105,
		69,
		accent,
		1,
		634,
		1.
	)
	txt(sim.cause + "     /     %.1f s" % sim.seconds, mid, top + 163, 19, WHITE, 1, 1)
	for i in 2:
		title(fighter_name(i), mid - 351 + 702 * i, top + 225, 24, fighter_color(i), i * 2, 216)
	for j in 3:
		var y = top + 272 + j * 39
		var a = sim.fighters[0]
		var b = sim.fighters[1]
		var values = [[a.hits, b.hits], [a.strikes, b.strikes], [b.knocks, a.knocks]][j]
		txt(["HITS", "STRIKES", "KNOCKDOWNS"][j], mid, y, 16, DIM, 1, 2)
		for i in 2:
			var dx = 190. * reveal() * values[i] / maxf(1., values[0] + values[1])
			var x = mid - 280 + i * 370
			txt(values[i], mid - 350 + 700 * i, y, 21, WHITE, i * 2, 2, true)
			rect(x, y - 4, 190, 8, Color("243649"))
			rect(x + 190 - dx if !i else x, y - 4, dx, 8, fighter_color(i))
	rect(mid - 350, top + 386, 700, 1, LINE)
	icon("credit", mid - 54, top + 423, 32, GOLD)
	txt("+" + str(game.payout), mid + 22, top + 423, 29, GOLD, 1, 2, true)
	button("back", "WORLD TOUR" if cup else "HOME", mid - 354, top + 463, 329, 65)
	button(
		"again" if next or !cup else "cup",
		"NEXT BOUT" if next else "NEW CUP" if cup else "FIGHT AGAIN",
		mid - 8,
		top + 463,
		362,
		65,
		true,
		"play"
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
		var y = my + 95 + 12 * smoothstep(0., .18, game.bubble)
		surface(mid - 172, y, 344, 52, Color("1a3b4e"), DARK)
		stripe(mid - 165, y + 48, 330 * clampf(game.bubble / 2.15, 0., 1.), 3, SKY)
		txt(game.notice, mid, y + 26, 18, WHITE, 1)
	if game.fade > 0:
		rect(0, 0, w, h, Color(.018, .034, .057, game.fade))
