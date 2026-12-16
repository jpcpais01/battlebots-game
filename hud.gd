extends "res://skin_studio.gd"


const PatchNotes = preload("res://patch_notes.gd")


func open_notes():
	if notes:
		return
	regions.clear()
	notes = PatchNotes.new()
	add_child(notes)
	queue_redraw()


func close_notes():
	notes.hide()
	notes.queue_free()
	notes = null
	pressed = ""
	hover = ""
	regions.clear()
	queue_redraw()


func history():
	regions.clear()
	var width = minf(976., w - 2 * mx)
	var height = minf(810., h - 2 * my - 68.)
	modal("PATCH NOTES", width, height)
	txt("%d  RELEASES" % PatchNotes.RELEASES.size(), mid + width * .5 - 42, (h - height) * .5 + 54, 16, SKY, 2, 2)
	notes.position = Vector2(mid - width * .5 + 34, (h - height) * .5 + 103)
	notes.size = Vector2(width - 54, height - 130)


func home():
	if game.call_time >= 0.:
		region("answer", 0., 0., w, h)
		var bar_height = h * .033 * smoothstep(0., .41, game.call_time)
		rect(0, 0, w, bar_height, INK)
		rect(0, h - bar_height, w, bar_height, INK)
		return
	if game.choosing:
		return
	if game.profile:
		bot_profile()
		return
	fade(0, 0, w, 82 if game.beach else 128, Color("031627b5"), Color("03162700"), true)
	fade(0, h, w, -184, Color("041120cc"), Color("04112000"), true)
	fade(0, 0, mx + 398, h, Color("031226c7"), Color("03122600"))
	brand()
	var edge = w - mx
	for i in 3:
		button(["settings", "sound", "background"][i], "", edge - 60 - i * 70, my + 21, 60, 60,
				false, ["gear", "sound", "scenery"][i])
	var bottom = h - my - 38
	var top = bottom - 242
	var hot = hover == "profile" or pressed == "profile"
	region("profile", mx, top, 258, 69)
	title(Spec.names[game.bot_name], mx, top + 36, 54, Color("07182988"), 0, 205, .96, true)
	title(Spec.names[game.bot_name], mx, top + 33, 54, SKY if hot else WHITE, 0, 205, .96, true)
	for i in 3:
		var length1 = 10 + i * 6
		rect(mx + 222 + 8*i, top + 43 - length1, 5, length1, WHITE if hot else SKY)
	button("play", "PLAY", mx, top + 83, 258, 81, true, "play")
	for i in 4:
		var id = ["garage", "shop", "skins", "world"][i]
		var x = mx + i * 137
		hot = hover == id or pressed == id
		region(id, x, bottom - 58, 130, 58)
		var accent = [SKY, Color("ffa466"), Color("c49cff"), GOLD][i]
		var glass = Color("142b40").lerp(accent, .38 if hot else .065)
		surface(x, bottom - 58, 130, 58, glass, Color("102b40") if hot else DARK)
		fade(x, bottom - 58, 81, 2., accent, Color(accent, 0.))
		icon(id, x + 24, bottom - 29, 25, WHITE if hot else accent)
		title(["GARAGE", "PARTS", "SKINS", "TOUR"][i], x + 44, bottom - 28, 16, WHITE, 0, 75)
	var y = bottom - 22
	hot = hover == "notes" or pressed == "notes"
	region("notes", edge - 207, y - 28, 211, 56)
	txt("v" + PatchNotes.RELEASES[0][0], edge - 143, y, 15, WHITE, 2)
	surface(edge - 130, y - 16, 130, 32, Color("235067") if hot else Color("152f42"), DARK, 6.)
	txt("PATCH NOTES", edge - 119, y, 14, WHITE if hot else SKY, 0, 2)
	icon("next", edge - 14, y, 16, SKY)


func bot_profile():
	modal("BOT PROFILE", 834, 552)
	var x = mid - 371
	var y = h * .5 - 129
	factory_label(game.parts, x, y)
	title(Spec.names[game.bot_name], x, y + 59, 52, WHITE, 0, 234, .88, true)
	button("name", "", x + 250, y + 28, 60, 58, false, "edit")
	txt("%d  WINS     /     %d  FIGHTS" % [game.wins, game.fights], x, y + 114, 18)
	var stats = game.hero.stats
	txt("%.2f m     /     %d kg" % [stats[5] / 100., stats[4]], x, y + 155, 22, SKY, 0, 2)
	icon("credit", x + 13, y + 212, 26, GOLD)
	txt(comma(game.coins), x + 42, y + 211, 22)
	button("garage", "GARAGE", x, y + 273, 310, 64, true, "garage")
	x = mid + 2
	overline("PERFORMANCE", x, y)
	for i in 4:
		var row = y + 43 + i * 45
		# Display the actual garage rating, including factory sets over 100.
		var value = stats[i]
		icon(Spec.focus[i].to_lower(), x + 12, row, 23, DIM)
		txt(Spec.focus[i].to_upper(), x + 34, row, 17)
		txt(value, x + 367, row, 19, WHITE, 2, 2)
		rect(x + 135, row - 3, 170, 6, Color("2a4053"))
		rect(x + 135, row - 3, 170 * value / 120., 6, SKY)
		for j in range(1, 6):
			rect(x + 135 + j * 170. / 6., row - 3, 2, 6, DARK)
	overline("SPECIAL ATTACKS", x, y + 231)
	for i in 2:
		var maker = game.parts[i + 4]
		var row = y + 275 + 47*i
		chassis_icon(i + 4, x + 16, row, 33, Color(Spec.colors[maker]))
		title(Spec.models[i + 4][maker], x + 46, row, 19, WHITE, 0, 298)


const Finisher = preload("res://finisher.gd")


func finisher_picker():
	rect(0, 0, w, h, Color("040b16eb"))
	bar("FINISHERS")
	var width = minf(1050., w - 2 * mx)
	var x0 = mid - width * .5
	var top = h * .5 - 236
	title("CHOOSE YOUR FINISHER", x0, top, 32)
	txt("Clean hits below 30% enemy HP can trigger a finisher. Hard hits to the head or core have the best odds.",
		x0, top + 39, 19, DIM)
	var dx = (width - 16) * .5
	for i in Finisher.NAMES.size():
		var id = "finisher/" + str(i)
		var x = x0 + (i % 2) * (dx + 16)
		var y = top + 80 + (i / 2) * 131
		var tint = Color(Finisher.COLORS[i])
		var active = i == game.finisher
		var hot = hover == id or pressed == id
		region(id, x, y, dx, 117)
		var color = Color("19324a").lerp(tint, .36 if active else .22 if hot else .0)
		surface(x, y, dx, 117, color, Color("091829"))
		rect(x, y, 4, 106, tint)
		txt("0%d" % (i + 1), x + 24, y + 34, 20, tint, 0, 2, true)
		title(Finisher.NAMES[i], x + 66, y + 34, 25, WHITE, 0, dx - 211.)
		if active:
			icon("check", x + dx - 118, y + 34, 19, tint)
			txt("EQUIPPED", x + dx - 18, y + 34, 15, tint, 2, 2)
		txt(Finisher.DESCRIPTIONS[i], x + 24, y + 70, 18, WHITE)
		# Each bar represents one strike in order. Longer bars signal a longer load.
		var at = x + 27
		for step in Finisher.ROUTES[i]:
			var span = 10. + step[3] * 118.
			stripe(at, y + 95, span, 5, tint, 3.)
			at += span + 6
		if active:
			rect(x + 11, y + 115, dx - 11, 2, tint)
	txt("Your bot needs the limbs for the move. The final strike must connect to score a knockout.",
		mid, top + 502, 18, DIM, 1)


func customize():
	if game.selecting_finisher:
		finisher_picker()
		return
	gradient_sides()
	var shop = game.page == "shop"
	var factory = game.factory
	bar("PARTS SHOP" if shop else "GARAGE")
	if !shop and !factory:
		var col = Color(Finisher.COLORS[game.finisher])
		var cy = my + 51
		region("finishers", mid - 161, cy - 31, 322, 62)
		surface(mid - 161, cy - 31, 322, 62, Color("255170" if hover == "finishers" else "163049"), DARK)
		stripe(mid - 157, cy - 30, 75, 3, col)
		txt("FINISHER", mid - 141, cy, 16, col, 0, 2)
		title(Finisher.NAMES[game.finisher], mid - 48, cy, 21, WHITE, 0, 155)
		icon("next", mid + 135, cy, 22, col)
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
			Color("91401b" if sel else "1d4b69" if hover == id else "152d43ed"),
			Color("331911ef" if sel else "091625cc")
		)
		rect(x, y + 67, dx, 1, ORANGE if sel else LINE)
		if sel:
			rect(x, y, 4, 68, ORANGE)
		chassis_icon(i, x + 33, y + 34, 36, Color("ffb365") if sel else Color("99d2ee"))
		title(Spec.slots[i], x + 68, y + 23, 18)
		txt(Spec.makers[game.parts[i]], x + 68, y + 48, 16, WHITE if sel else DIM)
		marque(game.parts[i], x + dx - 55, y + 34, .87)
		icon("next", x + dx - 19, y + 34, 21, ORANGE if sel else DIM)
	if !shop:
		button("sets", "PARTS" if factory else "FACTORY SETS", x, top + 472, dx, 63, false, "", factory)
	var width = 300.
	var rx = w - mx - width
	overline("FACTORY SETS" if factory else Spec.slots[game.slot].to_upper(), rx, top)
	var choices = Spec.GLOVES if !factory and game.slot == 4 else Spec.FACTORIES
	var step = 55 if choices.size() == 7 else 63
	var tile = step - 3
	for row in choices.size():
		var j = choices[row]
		var y = top + 23 + row * step
		var id = ("setpreview/" if factory else "preview/" if shop else "equip/") + str(j)
		region(id, rx, y, width, tile)
		var active = game.parts.count(j) == 6 if factory else game.parts[game.slot] == j
		var sel = game.preview == j if shop or factory else active
		var col = Color(Spec.fx[j]).lightened(.15)
		var base = Color("244968") if hover == id else Color("192f44ed")
		surface(rx, y, width, tile, base.lerp(col, .26) if sel else base, Color("091626f7"))
		if sel:
			rect(rx, y, 4, tile - 10, col)
			rect(rx + 10, y + tile - 2, width - 10, 2, col)
		marque(j, rx + 30, y + tile*.5, 1.33)
		txt(Spec.makers[j], rx + 58, y + tile*.29, 16, col, 0, 2)
		title(
			Spec.lines[j] if factory else Spec.models[game.slot][j], rx + 58, y + tile*.71, 20, WHITE, 0, width - 70
		)
		if factory:
			txt(Spec.focus[j].to_upper(), rx+width-17, y+tile*.71, 14, col, 2, 1)
		var owned = game.set_owned(j) if factory else int(game.has_part(game.slot, j))
		if active:
			icon("check", rx + width - 104, y + tile*.29, 18, SKY)
			txt("EQUIPPED", rx + width - 17, y + tile*.29, 15, SKY, 2, 2)
		elif j == Spec.FLARE:
			txt("FREE", rx + width - 17, y + tile*.29, 15, col, 2, 2)
		elif owned == (6 if factory else 1):
			txt("OWNED", rx + width - 17, y + tile*.29, 15, DIM, 2, 2)
		elif factory:
			txt("%d / 6" % owned, rx + width - 17, y + tile*.29, 17, GOLD, 2, 2)
		else:
			icon("credit", rx + width - 72, y + tile*.29, 20, GOLD)
			txt(Spec.price(game.slot, j), rx + width - 17, y + tile*.29, 18, GOLD, 2, 2)
	var current = game.hero.parts[game.slot]
	var label = Spec.technology[current] if factory else Spec.talents[game.slot][current]
	fade(rx, top + 411, width, 45, Color("071425f5"), Color("071425a0"))
	icon("power", rx + 24, top + 433, 21, Color(Spec.colors[current]))
	txt(label, rx + 48, top + 433, 18, WHITE)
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
		if i == game.paint and !game.skins.equipped:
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
			rect(x, y, 4, 62, ORANGE)
			rect(x + 10, y + 70, dx - 10, 2, ORANGE)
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


const AR_LIGHTS = ["Full", "Soft", "Adaptive"]


func graphics_row(y, label, hint, action, options, selected):
	var x = mid - 443
	title(label, x, y + 23, 21, WHITE)
	txt(hint, x, y + 54, 17, DIM)
	var dx = 420. / options.size()
	for i in options.size():
		var left = x + 466 + dx * i
		button(action + "/" + str(i), options[i], left + 4, y + 9, dx - 8, 59, false, "", selected == i)


func graphics():
	modal("GRAPHICS", 962, 632)
	var y = h * .5 - 206
	var preset = game.graphics_preset()
	var adaptive = game.ar_light == game.LightMode.ADAPTIVE
	overline(preset + "  /  " + ("ADAPTIVE AR" if adaptive else "FIXED"), mid + 190, y - 56)
	graphics_row(y, "Preset", "Set all four options together.", "preset",
		["Full", "Eco"], ["Full", "Eco"].find(preset))
	rect(mid - 444, y + 85, 888, 1, LINE)
	graphics_row(y + 94, "3D resolution", "Fixed scale. Menus stay sharp.", "resolution",
		["Native  100%", "77%"], int(game.scale_3d < 1.))
	graphics_row(y + 175, "Scene detail", "Models, crowds, reflections and effects.", "detail",
		["High", "Low"], int(!game.full_detail))
	graphics_row(y + 256, "Edge smoothing", "Smooths jagged edges on 3D objects.", "smoothing",
		["2× MSAA", "Off"], int(!game.smoothing))
	rect(mid - 444, y + 342, 888, 1, LINE)
	graphics_row(y + 352, "AR lighting", [
		"Directional shadows and floor sampling.",
		"Ambient light and soft contact shadows.",
		"Simpler shadows and fewer samples under load."
	][game.ar_light], "ar_light", AR_LIGHTS, game.ar_light)
	surface(mid - 445, y + 441, 890, 54, Color("133047"), Color("0d2032"))
	var note = "Only AR lighting responds to performance. Pause a fight to check its status." if adaptive else "Frame rate never changes these settings."
	if game.ar_light == game.LightMode.FULL:
		note += " Directional shadows need a light estimate."
	txt(note, mid, y + 468, 17, SKY, 1)


func settings():
	modal("SETTINGS", 740, 608)
	var x = mid - 332
	var y = h * .5 - 183
	for i in 4:
		var cy = y + i * 89
		var id = ["sound", "graphics", "unlock", "commentary"][i]
		var active = [!game.quiet, true, game.unlock, game.commentary][i]
		icon(["sound", "quality", "garage", "commentary"][i], x + 22, cy + 35, 31, SKY if active else DIM)
		title(["SOUND", "GRAPHICS", "UNLOCK ALL PARTS", "COMMENTARY"][i], x + 65, cy + 20, 20)
		txt(
			[
				"Interface and fight sounds",
				"%d%%  •  %s detail  •  %s AR" % [roundi(game.scale_3d * 100), "High" if game.full_detail else "Low", AR_LIGHTS[game.ar_light]],
				"Unowned parts reset when disabled",
				"Ringside voices pause during voice coaching"
			][i],
			x + 65,
			cy + 52,
			17,
			DIM
		)
		var sx = x + 475
		if i == 1:
			button(id, game.graphics_preset(), sx, cy + 4, 187, 61, false, "next")
			rect(x, cy + 80, 661, 1, LINE)
			continue
		region(id, sx, cy, 187, 69)
		surface(sx, cy + 4, 187, 61, Color("1e3949") if active else Color("1a2939"), Color("101c2a"))
		txt(
			"ON" if active else "OFF",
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
	button("voice", "VOICE COACH", x, y + 378, 287, 68, false, "mic")
	var stats_y = h * .5 - 250 if game.updater else y + 413
	txt("%d WINS    /    %d FIGHTS" % [game.wins, game.fights], x + 663, stats_y, 18, DIM, 2, 2)
	if game.updater:
		button("updates", "CHECK FOR UPDATES", x + 307, y + 378, 355, 68, false, "next")


func updates():
	modal("GAME UPDATES", 740, 448)
	var x = mid - 327.
	var y = h * .5 - 224.
	var data = game.update_status.split("|")
	var state = data[0]
	var version = data[1]
	var total = float(data[2])
	var progress = clampf(float(data[3]) / maxf(total, 1.), 0., 1.)
	var installed = PatchNotes.RELEASES[0][0]
	txt("INSTALLED   " + installed, x + 654, y + 54, 17, SKY, 2, 2)
	var heading = "Checking GitHub"
	var detail = "Looking for the latest Android release…"
	var action = ""
	var label = ""
	var accent = SKY
	match state:
		"current":
			heading = "You’re up to date"
			detail = "This is the latest Android release."
		"offer":
			heading = "Version " + version + " available"
			detail = "Download from GitHub. You decide when to install."
			action = "update_download"
			label = "DOWNLOAD   %.1f MB" % (total / 1000000.)
		"downloading":
			heading = "Downloading   %d%%" % floori(progress * 100.)
			detail = "%.1f of %.1f MB   •   BattleBots %s" % [float(data[3]) / 1000000., total / 1000000., version]
		"verifying":
			heading = "Verifying update"
			detail = "Checking the file and signing certificate…"
		"ready":
			heading = "Version " + version + " verified"
			detail = "Approve the update in Android. Keep the game installed."
			action = "update_install"
			label = "INSTALL UPDATE"
		"permission":
			heading = "Permission needed"
			detail = "Allow installs from BattleBots, then return here."
			action = "update_install"
			label = "OPEN SETTINGS"
		"checking":
			pass
		_:
			accent = ORANGE
			heading = "Update unavailable"
			detail = {
				"storage": "Free up space for the download and installation.",
				"limited": "GitHub is limiting requests. Try again later.",
				"pending": "The release is being prepared. Try again shortly.",
				"invalid": "The update failed verification. Nothing was installed.",
				"installer": "Android could not open the installer. Check device restrictions."
			}.get(state, "Check your internet connection and try again.")
			action = "update_retry"
			label = "TRY AGAIN"
	title(heading, x, y + 163, 34, WHITE, 0, 650.)
	txt(detail, x, y + 215, 19, DIM)
	rect(x, y + 263, 654., 5., LINE)
	rect(x, y + 263, 654. * (progress if state == "downloading" else 1.), 5., accent)
	if action:
		button("leave_updates", "LATER", x, y + 330, 215, 72)
		button(action, label, x + 235, y + 330, 419, 72, true)
	else:
		button("leave_updates", "CLOSE" if state == "current" else "CANCEL", x, y + 330, 654, 72)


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
const HEALTHY = Color("d4f4ff")
const CRITICAL = Color("ff6152")
const HEALTH_TINT = Color("61f5da")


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


func silhouette(center, scale1, ratios, frame, hit = null):
	var broken = frame[4]
	var origin = center - Vector2(64, 100) * scale1
	var crosses = []
	for j in 6:
		for side in SEGMENTS[j].size():
			var source = SEGMENTS[j][side]
			var box = Rect2(origin + source.position * scale1, source.size * scale1)
			var value = ratios[j] if j < 3 else frame[8][(j - 3) * 2 + side]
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
					tint.darkened(.39)
				)
	for pos in crosses:
		var r = Vector2(7., 7.) * scale1
		var m = Vector2(7., -7.) * scale1
		draw_line(pos - r, pos + r, Color("ff8470"), 2.6, true)
		draw_line(pos - m, pos + m, Color("ff8470"), 2.6, true)


func fight_panel(x, y, dx, dy, start, end, cut = 8.):
	surface(x, y, dx, dy, start, end, cut)


# The live map sits against the outside edge of each score strip. Show one
# callout at a time, reading only the displayed frame (including slow motion).
func body_status(i, edge, top, col):
	var b = game.bout
	var ratios = part_ratios(i)
	var hit = null
	for k in range(b.wear.cursor - 1, -1, -1):
		var e = b.wear.events[k]
		var age = b.render_time - e.when
		if age > 1.5:
			break
		if age >= 0. and e.source == b.bots[i]:
			hit = e
			break
	var side = 1 if !i else -1
	var cx = edge + side * 40
	var id = "inspect/" + str(i)
	region(id, cx - 40, top, 80, 120)
	var hot = pressed == id or hover == id
	fight_panel(cx - 40, top, 80, 110, Color("133047e8") if hot else Color("0d2032de"), Color("040d18ce"), 9.)
	fade(cx - 40, top, 71, 3., col, Color(col,.42))
	fade(cx - 39, top + 3, 70, 90, Color(col,.19), Color(col,0.), true)
	silhouette(Vector2(cx, top + 55), .47, ratios, b.display[i], hit)
	var weak = ratios.find(ratios.min())
	var zone = hit.zone if hit else weak
	if !hit and ratios[weak] > .65:
		return
	var integrity = ratios[zone]
	var label = Spec.slots[zone].to_upper()
	var missing = false
	if zone >= 3:
		var frame = b.display[i]
		var first = (zone - 3) * 2
		var link = hit.side if hit else int(frame[8][first] > frame[8][first + 1])
		integrity = frame[8][first + link]
		label = ("L " if link == 0 else "R ") + ["ARM", "FIST", "LEG"][zone - 3]
		missing = frame[4][zone] == link or (zone == 4 and frame[4][3] == link)
	var tint = CRITICAL if missing else condition_color(integrity)
	var value = "OFF" if missing else condition_label(integrity)
	var left = cx + 44 if !i else cx - 168
	var y = top + 79
	var alpha = 1.
	if hit and ratios[weak] > .65:
		var age = b.render_time - hit.when
		alpha = smoothstep(0., .09, age) * (1. - smoothstep(1.24, 1.5, age))
	tint.a = alpha
	fight_panel(left, y, 124, 32, Color("102336", .85 * alpha), Color("050c17", .82 * alpha), 6.)
	rect(left + 8, y + 9, 3, 14, tint)
	txt(label, left + 18, y + 16, 15, Color(WHITE, alpha), 0, 1, false, .94)
	txt(value, left + 114, y + 16, 16, tint, 2, 2)


func fighter_name(i):
	if game.room:
		return Spec.names[game.room.entries[i][6]]
	if game.match_type == "team":
		var lineup = game.result_roster if game.page == "result" else game.roster
		return Spec.names[lineup[i]]
	return Spec.names[game.bot_name if !i else game.foe]


func fighter_color(i):
	if game.match_type == "team":
		return Color(preload("res://team_view.gd").INKS[i])
	# Stable broadcast corners stay distinct even for identical paint jobs.
	return SKY if i == 0 else Color("ff8853")


func corner_name(i, x, y, size, ink, align, limit):
	var label = fighter_name(i)
	var local = game.room and game.corner == i
	var available = limit - (58 if local else 0)
	title(label, x, y, size, ink, align, available, .88, true)
	if local:
		var width = minf(available, DISPLAY.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x * .88)
		var center = x + (1 - align) * (width + 34.)
		stripe(center - 24, y - 10, 44, 20, fighter_color(i))
		txt("YOU", center, y, 13, DARK, 1, 2)


func damage_report(i, cy):
	var b = game.bout
	var dx = minf(341., mid - mx - 174)
	var x = mx if !i else w - mx - dx
	var col = fighter_color(i)
	var ratios = part_ratios(i)
	surface(x, cy - 168, dx, 336, Color("142638"), DARK, 18.)
	stripe(x + 21, cy - 168, dx - 42, 4, col)
	corner_name(i, x + 21, cy - 130, 27, col, 0, dx - 85)
	marque(b.bots[i].parts[1], x + dx - 33, cy - 130)
	rect(x + 19, cy - 99, dx - 38, 1, LINE)
	var frame = b.display[i]
	var inset = minf(133., dx - 199.)
	silhouette(Vector2(x + inset * .5, cy + 29), inset / 154., ratios, frame)
	for j in 6:
		var y = cy - 73 + j * 40
		var tint = condition_color(ratios[j])
		txt(Spec.slots[j].to_upper(), x + inset, y, 16, WHITE)
		var width = dx - inset - 18
		if j < 3:
			txt(condition_label(ratios[j]), x + dx - 18, y, 17, tint, 2, 2)
			rect(x + inset, y + 15, width, 4, Color("2d3b49"))
			rect(x + inset, y + 15, width * ratios[j], 4, tint)
		else:
			# Put each link's reading directly above its own gauge.
			var half = (width - 65.) * .5
			for side in 2:
				var ratio = frame[8][(j - 3) * 2 + side]
				var absent = frame[4][j] == side or (j == 4 and frame[4][3] == side)
				var left = x + inset + 57. + side * (half + 8.)
				var value = "×" if absent else condition_label(ratio)
				var color = CRITICAL if absent else condition_color(ratio)
				txt("L" if !side else "R", left, y, 13, DIM, 0, 2)
				txt(value, left + half, y, 15, color, 2, 2)
				rect(left, y + 15, half, 4, Color("2d3b49"))
				if !absent:
					rect(left, y + 15, half * ratio, 4, color)


func shadow_guide(ar):
	region("trace_light", 0, 0, w, h)
	surface(mid-407, hud_top+3, 814, 86, Color("122537ee"), Color("081422e8"))
	title("Drag from the base of a real object to its shadow tip", mid, hud_top+30, 21, WHITE, 1, 770)
	txt("Match the direction. Drag farther for longer shadows.", mid, hud_top+62, 18, DIM, 1)
	if ar.tip.is_finite() and !game.cam.is_position_behind(ar.stroke) and !game.cam.is_position_behind(ar.tip):
		var a = game.cam.unproject_position(ar.stroke)
		var b = game.cam.unproject_position(ar.tip)
		var d = a.direction_to(b)
		draw_line(a,b,INK,7.,true)
		draw_line(a,b,SKY,3.,true)
		draw_circle(a,7.,SKY)
		for j in [-1,1]:
			draw_line(b,b-d.rotated(.5*j)*18.,SKY,4.,true)
	var y = h - hud_bottom - 88
	button("back","Cancel",mid-336,y,200,64)
	button("auto_light","Auto",mid-112,y,224,64,false,"",ar.illumination.override_light == Vector3.ZERO)
	button("apply_light","Apply",mid+136,y,200,64,true)


func pause_screen():
	regions.clear()
	if game.ar and game.ar.matching:
		shadow_guide(game.ar)
		return
	rect(0, 0, w, h, Color("030a15db"))
	var cy = h * .5
	title("PAUSED", mid, cy - 241, 46, WHITE, 1, 540, .88, true)
	var summary = "%d%%  •  %s detail  •  %s" % [roundi(game.scale_3d * 100),
		"High" if game.full_detail else "Low", "2× MSAA" if game.smoothing else "MSAA off"]
	txt(summary, mid, cy - 194, 17, DIM, 1)
	if game.ar:
		var light = game.ar.illumination
		title("AR " + AR_LIGHTS[light.mode] + "  /  " + light.status(), mid, cy - 160, 17, SKY, 1, 475)
	if game.bout.sim.team:
		for i in 4:
			team_report(i, cy)
	else:
		for i in 2:
			damage_report(i, cy)
	if game.ar and game.ar.illumination.mode != game.LightMode.SOFT:
		button("match_shadow", "MATCH SHADOW", mid - 150, cy - 122, 300, 64, false, "quality")
	else:
		overline("COACHING", mid - 77, cy - 119)
		txt("Calls guide both bots for 5 seconds." if game.bout.sim.team else "Calls guide your bot for 5 seconds.", mid, cy - 76, 18, WHITE, 1)
	button("back", "RESUME", mid - 150, cy - 32, 300, 68, true, "play")
	button("home", "LEAVE FIGHT", mid - 150, cy + 52, 300, 65)
	if game.ar:
		button("arena", "NORMAL VIEW", mid - 150, cy + 132, 300, 62)
	txt("%   Integrity remaining", mid - 27, cy + 245, 18, DIM, 2)
	txt("×   Broken part", mid + 27, cy + 245, 18, Color("ff8566"))


const VIEWS = [preload("res://ringside.png"), preload("res://tabletop.png")]


const Flight = preload("res://sky_duel.gd")
const ALPINE = preload("res://skybreak.jpg")


const VENUES = [
	VIEWS[0], preload("res://venues/praca.jpg"),
	preload("res://venues/tokyo.jpg"), preload("res://venues/bhutan.jpg")
]


func venue_picker():
	modal("CHOOSE ARENA", 1084, 606)
	var y = h*.5-184
	txt("Your selection is saved on this device", mid+506, y-64, 18, DIM, 2)
	for i in VENUES.size():
		var id = "stage/" + str(i)
		var x = mid-508 + (i%2)*516
		var top = y + (i>>1)*229
		var image = VENUES[i]
		var col = Color(game.Outdoor.INKS[i])
		var selected = i == game.location_id
		var hot = hover == id or pressed == id
		var card = Rect2(x,top,500,214)
		var height = image.get_width() * card.size.y / card.size.x
		var crop = Rect2(0, (image.get_height()-height)*.37, image.get_width(),height)
		draw_texture_rect_region(image,card,crop)
		fade(x,top+99,500,115,Color("06122100"),Color("030b15fa"),true)
		if selected or hot:
			draw_rect(card, col if selected else WHITE, false, 3.)
		if selected:
			surface(x+15,top+14,124,30,Color("071526"),DARK,5.)
			path([x+26,top+29,x+31,top+34,x+41,top+23],col,3.)
			title("SELECTED",x+50,top+29,15,WHITE)
		rect(x+19,top+145,4,50,col)
		title(game.Outdoor.REGIONS[i],x+34,top+153,16,col,0,292,1.)
		title(game.Outdoor.NAMES[i],x+34,top+182,30,WHITE,0,385,.98)
		icon("next",x+465,top+175,27,col)
		region(id,x,top,500,214)


func launch_picker():
	var adjust = game.choosing == "sky"
	modal("SKYBREAK" if adjust else "PLAY", 1084, 578)
	var y = h*.5-166
	var x = mid-508
	if adjust:
		overline("SUMMIT    /    OPEN AIR",mid+246, y-70, GOLD)
		draw_texture_rect_region(ALPINE,Rect2(x,y,447,306),Rect2(154,22,988,676))
		fade(x,y+187,447,119,Color("03111d00"),Color("03111df5"),true)
		title("CHOOSE A BOOST",x+19,y+274,30,WHITE,0,395,.91,true)
		var info = ["Launch and dive into counter range", "Fire arcing missiles from the shoulder", "Burst sideways to evade a strike"]
		for i in 3:
			var id = "boost/" + str(i)
			var left = x + 468
			var row = y + i*106
			var col = Color(Flight.TINT[i])
			var chosen = i == game.boost
			var hot = hover == id or pressed == id
			region(id,left,row,548,94)
			surface(left,row,548,94, Color("132537").lerp(col, .24 if chosen else .105 if hot else 0.), DARK)
			rect(left,row+9,4,76,col if chosen else LINE)
			var px = left+52
			var py = row+46
			if i == 0:
				for side in [-1,1]:
					for k in 3:
						path([px+side*5,py+k*7-4,px+side*(31-k*6),py-19+k*10],col,4.)
			elif i == 1:
				for k in 3:
					path([px-23+k*10, py+11+k*5, px+3+k*10, py-18+k*5],col,4.)
					draw_circle(Vector2(px+3+k*10,py-18+k*5),4.,col)
			else:
				for k in 3:
					path([px-23+k*17,py-15,px-10+k*17,py,px-23+k*17,py+15],col,4.)
			title(["KESTREL  /  FLIGHT CORE","COMET  /  MISSILE PODS","MIRAGE  /  LEG JETS"][i],left+98,row+30,22,col)
			txt(info[i],left+98,row+64,18,WHITE)
			draw_arc(Vector2(left+512,py),11.,0.,TAU,32,col if chosen else DIM,2.,true)
			if chosen:
				draw_circle(Vector2(left+512,py),6.,col)
		txt("All three parts are fitted for this fight.",x+2,y+354,19,WHITE)
		txt("Your boosted part recharges 36% sooner.",x+2,y+384,18,DIM)
		button("deploy","SUMMIT",x+468,y+330,265,74,true,"play")
		button("sky_ar","AUGMENTED REALITY",x+749,y+330,267,74,false,"",true)
		return
	# Keep the solo routes together. Group the two social modes at the
	# same visual weight, with space for readable labels at phone scale.
	button("venues","ARENAS",x+179,y-99,221,59,false,"scenery",true)
	button("team", "2V2 TEAM FIGHT", x + 416, y - 99, 284, 59, false, "duo")
	button("duel", "MULTIPLAYER", x + 716, y - 99, 300, 59, false, "link")
	for i in 3:
		var id = ["normal", "sky", "augmented"][i]
		var col = [ORANGE, GOLD, SKY][i]
		var left = x + i * 344
		region(id, left, y, 328, 327)
		var hot = hover == id or pressed == id
		var base = Color("0d1d2c")
		var image = [VENUES[game.location_id], ALPINE, VIEWS[1]][i]
		var width = image.get_height() * 328. / 217.
		draw_texture_rect_region(image, Rect2(left, y, 328, 217),
				Rect2((image.get_width() - width) * .5, 0, width, image.get_height()))
		fade(left, y + 137, 328, 80, Color(base, 0.), base, true)
		fade(left, y + 217, 328, 110, base, base.lerp(col, .24 if hot else .07), true)
		surface(left + 15, y + 14, 108, 30, Color("102538ed"), Color("040e1cf5"), 6.)
		rect(left + 15, y + 14, 3, 24, col)
		title(["1V1", "OPEN AIR", "CAMERA"][i], left + 69, y + 29, 15, WHITE, 1)
		title(["ARENA", "SKYBREAK", "AUGMENTED REALITY"][i], left + 19, y + 234, 27, col, 0, 255, .94, true)
		txt([game.Outdoor.NAMES[game.location_id], "Flight, missiles and evasion", "Fight on a real surface"][i], left + 19, y + 279, 18, WHITE)
		icon("next", left + 301, y + 234, 23, WHITE if hot else col)
		fade(left, y + 324, 328, 3, col, Color(col, .4))
		if hot:
			draw_rect(Rect2(left, y, 328, 327), col, false, 2.)
	txt("AR uses your rear camera and Google Play Services for AR (ARCore).", mid, y + 365, 17, WHITE, 1)
	txt("Google’s Privacy Policy applies. Choose a safe area away from traffic.", mid, y + 395, 17, DIM, 1)


func team_picker():
	modal("2V2   TEAM FIGHT", 1084, 578)
	var y = h*.5-166
	var x = mid-508
	button("venues","ARENAS",x+523,y-99,224,59,false,"scenery",true)
	button("shuffle","SHUFFLE LINEUP",x+763,y-99,253,59)
	for side in 2:
		var start = x+side*534
		overline("YOUR CORNER" if !side else "RIVALS",start,y+15,SKY if !side else ORANGE)
		for slot in 2:
			var i = slot*2+side
			var kit = game.lineup[i]
			var cy = y+90+slot*107
			var color = Color(preload("res://team_view.gd").INKS[i])
			surface(start,cy-48,482,96,Color("193145").lerp(color,.11),Color("0a1726"),9.)
			rect(start,cy-43,4,81,color)
			marque(kit[1],start+47,cy,1.4)
			title(Spec.names[game.roster[i]],start+96,cy-17,28,WHITE,0,191,.92,true)
			txt("YOU" if i == 0 else Spec.makers[kit[1]],start+457,cy-17,16,color,2,2)
			txt(Spec.models[4][kit[4]]+"   /   "+Spec.models[5][kit[5]],start+96,cy+18,18,WHITE)
	title("VS",mid,y+142,21,DIM,1)
	txt("Both bots hear your calls. Knock out both rivals or lead on points at the bell.",mid,y+279,19,WHITE,1)
	button("normal",game.Outdoor.NAMES[game.location_id],x,y+313,492,64,true)
	button("augmented","AUGMENTED REALITY",x+524,y+313,492,64,false,"",true)
	txt("AR uses your camera and ARCore. Choose a safe area away from traffic.",mid,y+401,16,DIM,1)


func code_strip(code, x, y):
	for i in 8:
		var left = x + i * 54 + (15 if i >= 4 else 0)
		var present = i < code.length()
		var focus = i == code.length()
		var tint = SKY if present else ORANGE if focus else LINE
		var face = Color("142c40").lerp(tint, .16) if present or focus else Color("14283b")
		surface(left, y, 47, 68, face, DARK, 6.)
		rect(left + 6, y + 65, 41, 3, tint)
		if present:
			title(code[i], left + 23, y + 32, 36, WHITE, 1, 39, 1., true)
		elif focus:
			rect(left + 22, y + 21, 3, 25, ORANGE)


func code_pad(x, y):
	for i in 12:
		var edit = i in [9, 11]
		var label = ["DEL", "0", "CLEAR"][i - 9] if i >= 9 else str(i + 1)
		var action = "erase" if i == 9 else "clear_pin" if i == 11 else "digit/" + label
		var enabled = !game.digits.is_empty() if edit else game.digits.length() < 8
		var hot = enabled and (hover == action or pressed == action)
		var left = x + (i % 3) * 157
		var row = y + int(i / 3) * 99
		if enabled:
			region(action, left, row, 144, 86)
		var base = Color("173147") if hot else Color("0c1b2b")
		var face = Color("275071") if hot else Color("18354d") if !edit else Color("102338")
		surface(left, row, 144, 86, face, base)
		var ink = (ORANGE if edit else WHITE) if enabled else Color("778fa4")
		title(label, left + 72, row + 43, 18 if edit else 32, ink, 1, 110, .94, !edit)
		if hot:
			fade(left + 10, row + 83, 134, 3, ORANGE if edit else SKY, Color("00000000"))


func room_corner(x, y, side, entry):
	var col = fighter_color(side)
	var you = game.corner == side
	surface(x, y, 440, 117, Color("162c41").lerp(col, .09), DARK)
	rect(x, y+8, 4, 101, col)
	marque(entry[1], x+53, y+53, 2.15)
	title(Spec.names[entry[6]], x+101, y+41, 34, WHITE, 0, 213, .9, true)
	if you:
		txt("YOU", x+414, y+38, 17, col, 2, 2)
	txt(Spec.makers[entry[1]] + "   /   " + Finisher.NAMES[entry[9]].to_upper(), x+102, y+81, 16, col, 0, 2)


func room_picker():
	modal("MULTIPLAYER", 1032, 570)
	var y = h*.5-285
	var x = mid-480
	var room = game.room
	if room and room.paired():
		button("venues","ARENAS",mid+244,y+25,228,58,false,"scenery",true)
	else:
		txt("1V1    /    FRIENDLY",mid+474,y+55,17,SKY,2,2)
	if game.choosing == "join":
		title("ENTER ROOM CODE",x+4,y+179,31,WHITE,0,410,.88,true)
		code_strip(game.digits,x+4,y+220)
		txt("Use the code on your friend's screen.",x+5,y+338,19,WHITE)
		txt("Both phones need the same Wi-Fi or hotspot.",x+5,y+375,17,DIM)
		if game.digits.length() == 8:
			button("connect","JOIN FIGHT",x+4,y+438,438,71,true,"play")
		else:
			surface(x + 4, y + 438, 438, 71, Color("172b40"), Color("0d2032"))
			title("JOIN FIGHT", x + 32, y + 474, 20, DIM)
			txt("%d / 8" % game.digits.length(), x + 416, y + 474, 20, SKY, 2, 2)
		code_pad(mid + 28, y + 139)
		return
	if !room:
		draw_texture_rect(VENUES[game.location_id],Rect2(x,y+130,453,220),false)
		fade(x,y+226,453,124,Color("06101b00"),Color("06101bf5"),true)
		title("YOUR CORNER",x+20,y+314,30,WHITE,0,393,.88,true)
		room_corner(x+5,y+370,0,game.Duel.profile(game))
		title("FIGHT A FRIEND",mid+15,y+170,34,SKY,0,450,.88,true)
		txt("Connect both phones to the same Wi-Fi",mid+16,y+221,19,WHITE)
		txt("or hotspot. Each of you can choose AR.",mid+16,y+252,19,WHITE)
		button("host","CREATE ROOM",mid+16,y+298,460,79,true,"play")
		button("join","JOIN WITH CODE",mid+16,y+398,460,79,false,"next",true)
		txt(game.room_note if game.room_note else "Friendly fights do not change credits or career records.",mid,y+526,18,ORANGE if game.room_note else DIM,1)
		return
	if !room.paired():
		title("ROOM CODE" if !room.side else "CONNECTING",mid,y+177,33,WHITE,1,700,.9,true)
		code_strip(room.code,mid-220,y+221)
		txt("Share this code with one friend." if !room.side else "Looking for the host on this network…",mid,y+345,22,WHITE,1)
		if room.version_mismatch:
			txt("Versions differ. Update both phones and try again.",mid,y+388,18,ORANGE,1)
		else:
			txt("Use the same Wi-Fi or hotspot and keep this screen open.",mid,y+388,18,DIM,1)
		for i in 3:
			draw_circle(Vector2(mid-24+i*24,y+457),5,Color(SKY,.6+.4*sin(game.time*4.-i)))
		return
	room_corner(x+3,y+122,0,room.entries[0])
	room_corner(mid+36,y+122,1,room.entries[1])
	title("VS",mid,y+180,24,GOLD,1)
	txt("Opponent ready  •  Choose your view" if room.peer_ready else "Choose your view  •  The bell waits for both players",mid,y+275,19,WHITE,1)
	for i in 2:
		var left = x+3+i*513
		var col = SKY if i else ORANGE
		var id = "tabletop" if i else "ringside"
		var picture = VIEWS[1] if i else VENUES[game.location_id]
		draw_texture_rect_region(picture,Rect2(left,y+310,440,165), Rect2(0,20,picture.get_width(),picture.get_width()*.375))
		fade(left,y+370,440,105,Color("07142600"),Color("051120f9"),true)
		title("AUGMENTED REALITY" if i else game.Outdoor.NAMES[game.location_id],left+22,y+442,27,col,0,366,.9,true)
		icon("next",left+405,y+442,24,col)
		rect(left,y+475,440,3,col)
		region(id,left,y+310,440,168)
		if hover == id or pressed == id:
			draw_rect(Rect2(left,y+310,440,168),col,false,2.)
	txt("AR uses your rear camera and ARCore. Camera images stay on your phone.",mid,y+509,16,WHITE,1)
	txt("Google’s Privacy Policy applies. Choose a safe area away from traffic.",mid,y+535,16,DIM,1)


func view_picker():
	regions.clear()
	if game.selecting_venue:
		venue_picker()
		return
	if game.choosing in ["duel","join","lobby"]:
		room_picker()
		return
	if game.choosing == "team":
		team_picker()
		return
	if game.choosing in ["quick", "sky"]:
		launch_picker()
		return
	modal("CHOOSE YOUR VIEW", 1012, 552)
	button("venues","ARENAS",mid+244,h*.5-251,228,58,false,"scenery",true)
	var y = h * .5 - 150
	for i in 2:
		var x = mid - 472 + i * 481
		var id = "normal" if !i else "augmented"
		var col = ORANGE if !i else SKY
		var hot = hover == id or pressed == id
		region(id, x, y, 463, 306)
		draw_texture_rect(VIEWS[1] if i else VENUES[game.location_id], Rect2(x, y, 463, 216), false)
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
		txt(game.Outdoor.NAMES[game.location_id] if !i else "Place bots on a real surface", x + 24, y + 269, 19, WHITE)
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
			var edge = SKY if verified else Color(SKY, .68)
			var end = next if verified else last.lerp(next, .69)
			draw_line(last, end, Color("02111e8f"), 5., true)
			draw_line(last, end, edge, 2.4, true)
		last = next


func ar_control(id, label, values, index, x, y, cm = false):
	surface(x, y, 268, 68, Color("162b40"), DARK)
	txt(label, x + 134, y + 18, 14, DIM, 1)
	title(game.ar.length_label(values[index] if cm else values[index] * 100), x + 134, y + 45, 22, SKY, 1)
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
	if msg:
		fade(0, 0, w, 165, Color("020814fa"), Color("05091000"), true)
		surface(mid - 293, my + 26, 586, 59, Color("172e43"), DARK)
		txt(msg, mid, my + 55, 19, WHITE, 1)
	fade(0, h, w, -154, Color("020611d6"), Color("05091000"), true)
	button("arena", "NORMAL VIEW", w - mx - 182, my + 26, 182, 59)
	if ar.started:
		return
	button("back", "", mx, my + 26, 62, 59, false, "back")
	var target = game.cam.unproject_position(Vector3.ZERO) if ready else Vector2(mid, h * ar.AIM_Y)
	var color = SKY if ready else WHITE
	draw_circle(target, 32, Color("0813217a"))
	draw_circle(target, 4, color)
	for k in 4:
		draw_arc(target, 26, k * PI / 2. + .24, (k + 1) * PI / 2. - .24, 16, color, 3., true)
	var y = h - my - 96
	if distant:
		ar_control("distance", "DISTANCE", ar.DISTANCES, ar.distance_index, mx, y - 86)
		ar_control("height", "BOT HEIGHT", ar.HEIGHTS, ar.height_index, w - mx - 268, y - 86)
	else:
		# One real scale for both bots, the camera and the surface check.
		var left = mx
		surface(left, y - 86, 220, 68, Color("162b40"), DARK)
		txt("FIGHT AREA", left + 110, y - 68, 14, DIM, 1)
		title(ar.length_label(ar.diameter_cm()) + " WIDE", left + 110, y - 41, 20, WHITE, 1)
		ar_control("height", "BOT HEIGHT", ar.LOCAL_CM, ar.local_index, w - mx - 268, y - 86, true)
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
			distant if i == ar.FAR else !distant and ar.LOCAL_CM[ar.local_index] == ar.PRESETS[i]
		)
	if ready:
		var label = "CONFIRM & FIGHT" if ar.needs_confirmation() else "PLACE & FIGHT"
		button("place", label, mid + 104, y, 296, 65, true)
	else:
		surface(mid + 104, y, 296, 65, Color("162b40"), DARK)
		var label = "FINDING SURFACE" if ar.state else "CONNECTING"
		if distant and ar.state:
			label = "TRACKING CAMERA"
		if ar.state == ar.State.STEADY:
			label = "CHECKING LEVEL"
		title(label, mid + 252, y + 32, 18, DIM, 1)


func team_report(i, cy):
	var dx = minf(341., mid - mx - 174.)
	var x = mx if i % 2 == 0 else w - mx - dx
	var y = cy - 88 + 174 * int(i / 2)
	var col = fighter_color(i)
	var frame = game.bout.display[i]
	var ratios = part_ratios(i)
	surface(x,y-81,dx,162,Color("142638"),DARK,11.)
	stripe(x+13,y-81,dx-26,3,col)
	silhouette(Vector2(x+46,y),.65,ratios,frame)
	title(fighter_name(i),x+95,y-54,22,col)
	for j in 6:
		var px = x+95+(j%2)*(dx-100)*.5
		var py = y-17+30*int(j/2)
		txt(Spec.slots[j].to_upper(),px,py,13,DIM)
		var lost = frame[4][j] >= 0 or (j == 4 and frame[4][3] >= 0)
		var tint = CRITICAL if lost else condition_color(ratios[j])
		txt("×" if lost else condition_label(ratios[j]), px+(dx-100)*.5-12, py, 15, tint, 2, 2)


func loss_trail(i, hp, x, y, span, height):
	# Read the loss trail at the replay cursor, never from a future impact.
	var b = game.bout
	var timeline = b.highlight if b.slow >= 0 else b.history
	var cursor = int(b.slow) if b.slow >= 0 else timeline.size() - 1
	if cursor <= 0:
		return
	var old = timeline[maxi(0, cursor - 16)][0][i][6]
	var loss = maxf(0., old / 155. - hp) * span
	if loss > 0:
		rect(x + span * hp if i % 2 == 0 else x + span * (1. - hp) - loss, y, loss, height, Color("fff5cb"))


func team_strip(i, top):
	var frame = game.bout.display[i]
	var tint = fighter_color(i)
	var dx = minf(328.,mid-hud_x-100.)
	var right = i % 2
	var x = hud_x if !right else w-hud_x-dx
	var y = top + 55 * int(i/2)
	var hp = clampf(frame[6]/155.,0.,1.)
	var count = frame[9]
	var label = condition_label(hp)
	if count:
		label = "OUT" if count < 0 else "DOWN" if count == 1 else "COUNT  "+str(count-1)
	var color = DIM if count < 0 else GOLD if count else tint
	fight_panel(x,y,dx,51,Color("102437ee"),Color("050e1dd4"),7.)
	region("inspect/"+str(i),x,y-1,dx,54)
	silhouette(Vector2(x+dx-24 if right else x+24,y+25),.216,part_ratios(i),frame)
	var left = x+14 if right else x+47
	var span = dx-61
	var name_edge = left + span * right
	var inward = 1 - 2 * right
	for j in 1 + int(i / 2):
		draw_circle(Vector2(name_edge + inward * (4 + 9 * j), y + 16), 3.2, color)
	title(fighter_name(i), name_edge + inward * 24, y+16, 18, WHITE if count>=0 else DIM, 2*right, span-120, .92, true)
	txt(label,left+span*(1-right),y+16,16,color,2*(1-right),2)
	rect(left,y+31,span,6,Color("2a4259"))
	if count >= 0:
		loss_trail(i, hp, left, y+31, span, 6)
		var start = left+span*(1.-hp)*right
		if hp > 0:
			fade(start, y+31, span*hp, 6, tint.lightened(.14), tint.darkened(.24), true)
			rect(start, y+31, span*hp, 1, tint.lightened(.43))
		var energy = frame[7]*.01
		rect(left+span*(1.-energy)*right,y+41,span*energy,2,WHITE)


func score_strip(i, top):
	var b = game.bout
	var s = b.display[i]
	var col = fighter_color(i)
	var side = 1 if !i else -1
	var edge = hud_x if !i else w - hud_x
	var dx = minf(306., mid - hud_x - 186.)
	var outer = edge + side * 96
	var inner = outer + side * dx
	var x = minf(outer, inner)
	var hp = clampf(s[6] / 155., 0., 1.)
	var charge = clampf(s[7] / 100., 0., 1.)
	fight_panel(x - 12, top, dx + 24, 68, Color("0d1f30e8"), Color("050d1bba"), 9.)
	fade(outer, top + 1, side * dx * .77, 34, Color(col,.21), Color(col,0.))
	stripe(outer + (0 if !i else -4), top + 10, 4, 19, col, 3.)
	corner_name(i, outer + side * 14, top + 20, 20, WHITE, i*2, dx - 93)
	txt(condition_label(hp), inner, top + 20, 18, col if hp > .25 else CRITICAL, 2 - i*2, 2, true)
	var y = top + 37
	rect(x, y, dx, 8, Color("344658"))
	var fill = dx * hp
	loss_trail(i, hp, x, y, dx, 8)
	if fill > 0:
		var start = x if !i else x + dx - fill
		fade(start, y, fill, 8, col.lightened(.12), col.darkened(.27), true)
		rect(start, y, fill, 1, col.lightened(.48))
	for j in range(1, 5):
		stripe(x + dx * j * .2, y, 2, 8, Color("04101cd9"), 3.)
	var power = Color("d4e5f5") if charge > .2 else GOLD
	var energy = dx - 20
	var ex = x + 20 if !i else x
	icon("power", outer + side * 7, top + 54, 14, power)
	rect(ex, top + 53, energy, 4, Color("354559"))
	rect(ex if !i else ex + energy * (1. - charge), top + 53, energy * charge, 4, power)
	body_status(i, edge, top, col)


func clock_plate(top):
	var b = game.bout
	var sim = b.sim
	var remain = ceili(90. - minf(b.render_time, sim.seconds))
	var info = "" if game.match_type != "cup" else "BOUT " + str(game.round_no + 1)
	var tint = DIM
	var opacity = 1.
	if b.slow >= 0:
		info = "REPLAY  ×0.4"
		tint = ORANGE
	elif b.delay > 0.:
		info = "MULTIPLAYER" if game.room else "2V2" if sim.team else "SKYBREAK" if game.match_type == "sky" else "QUICK FIGHT" if game.match_type == "quick" else Spec.cups[game.cup].to_upper()
		opacity = smoothstep(0., .18, b.delay)
	elif sim.finishing:
		info = Finisher.NAMES[sim.finishing.index].to_upper()
		tint = Color(Finisher.COLORS[sim.finishing.index])
	elif sim.result >= 0:
		info = sim.cause
		tint = GOLD
	elif b.banner > 0 and b.caption == "KNOCKDOWN" and !sim.count:
		info = b.caption
		tint = GOLD
		opacity = smoothstep(0., .16, b.banner)
	else:
		if sim.count and !sim.team:
			info = ""
		elif b.special_clock > 0:
			info = b.special
			opacity = smoothstep(0., .16, b.special_clock)
			tint = b.accent
		elif b.banner > 0 and b.caption:
			info = b.caption
			opacity = smoothstep(0., .16, b.banner)
			tint = GOLD
	fight_panel(mid - 60, top, 120, 45, Color("122539eb"), Color("050e1ddc"), 9.)
	fade(mid - 47, top + 42, 94, 2., SKY, ORANGE)
	txt("%d:%02d" % [remain / 60, remain % 60], mid, top + 22, 27,
			WHITE if remain > 10 else ORANGE, 1, 2, true)
	if info:
		var length = heavy.get_string_size(info, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x
		var dx = clampf(length + 24, 98., 172.)
		tint.a = opacity
		fight_panel(mid - dx*.5, top + 47, dx, 28, Color("0a192b", .9 * opacity), Color("060d19", .78 * opacity), 5.)
		txt(info, mid, top + 61, 16, tint, 1, 1, false, minf(1., (dx - 20.) / maxf(length, 1.)))
		if b.slow >= 0:
			var progress = clampf(b.slow / maxi(1, b.highlight.size()), 0., 1.)
			rect(mid - dx*.5 + 5, top + 74, (dx - 10) * progress, 2, ORANGE)


# The referee takes the coaching strip so the numeral remains legible
# against both the arena floor and a bright real-world camera feed.
func count_plate(y, count):
	var beat = count.number
	var age = maxf(0., count.elapsed - beat)
	var danger = smoothstep(5., 9., float(beat))
	var pulse = 1. - smoothstep(.02, .38, age) if beat else 0.
	var tint = GOLD.lerp(Color("ff6846"), danger)
	var label = "REF COUNT" if beat else "KNOCKDOWN"
	if beat == count.LIMIT:
		label = "KNOCKOUT"
	elif count.rising:
		label = "RISING"
		tint = SKY
	var left = mid - 143
	var center = y - 16
	var dial = Vector2(left + 44, center)
	var corner = fighter_color(count.target)
	fight_panel(left, center - 43, 286, 86, Color("122639f7"), Color("040b15f5"), 12.)
	rect(left, center - 27, 3, 54, corner)
	draw_circle(dial, 31., Color("08131e"))
	draw_arc(dial, 31., 0., TAU, 48, Color("304356"), 3., true)
	var phase = clampf(age, .0, 1.)
	if count.rising:
		phase = game.bout.sim.fighters[count.target].fall.rise_time
	elif beat == count.LIMIT:
		phase = 1.
	draw_arc(dial, 31., -PI * .5, TAU * phase - PI * .5, 48, tint, 3., true)
	if pulse > .0:
		draw_arc(dial, 32. + 5. * (1. - pulse), 0., TAU, 48, Color(tint, .42 * pulse), 2., true)
	txt(str(beat) if beat else "–", dial.x, center, 35 + roundi(5 * pulse), WHITE, 1, 2, true)
	corner_name(count.target, left + 92, center - 22, 16, corner, 0, 175)
	title(label, left + 92, center + 2, 23, tint, 0, 174)
	for i in count.LIMIT:
		var color = tint if i < beat else Color("344658")
		rect(left + 92 + i * 18, center + 23, 15, 5, color)


func coaching(y):
	var sim = game.bout.sim
	var advice = sim.advice if !game.corner else sim.rival_advice
	var remaining = clampf((sim.until if !game.corner else sim.rival_until) - sim.seconds, 0., 5.)
	if !sim.team and (sim.fighters[game.corner].down > .18 or sim.fighters[game.corner].rest > .1):
		fight_panel(hud_x, y - 23, 182, 46, Color("102336df"), Color("050d19d9"))
		title("RECOVERING", hud_x + 91, y, 17, ORANGE, 1)
		rect(hud_x + 8, y + 20, 162 * clampf(1. - sim.fighters[game.corner].rest / 1.49, 0., 1.), 3, ORANGE)
		return
	for i in 3:
		var x = hud_x + i * 139
		var sel = remaining > 0. and advice == ["Attack", "Defend", "Head"][i]
		var id = "coach/" + str(i)
		var hot = hover == id or pressed == id
		# Keep thumb targets generous while the visible controls hug the edge.
		region(id, x, y - 35, 136, 70)
		var accent = [ORANGE, SKY, GOLD][i]
		var base = Color("152f46ed").lerp(accent, .52 if sel else .28 if hot else .0)
		fight_panel(x, y - 23, 132, 46, base, Color("0b1928ed"), 8.)
		icon(["attack", "armor", "target"][i], x + 21, y, 23, WHITE if sel else accent)
		title(["ATTACK", "DEFEND", "HEAD"][i], x + 41, y, 16, WHITE, 0, 79)
		if sel:
			stripe(x + 8, y + 19, 122 * remaining / 5., 4, accent, 1.)
	if game.voice.listening:
		fight_panel(hud_x + 418, y - 21, 44, 42, Color("102336d9"), Color("050d19d9"), 7.)
		icon("mic", hud_x + 440, y, 23, SKY)


# Original helmet stickers. Project from the live head socket so a moving
# AR camera and the broadcast camera see the same little send-off.
func goodbye(b):
	var t = b.exiting - 1.08
	if t <= 0. or t >= 2.21:
		return
	var bot = b.bots[1 - b.sim.result]
	var cam = game.cam
	var head = bot.head.global_position
	if cam.is_position_behind(head):
		return
	var origin = cam.unproject_position(head)
	if !get_viewport_rect().has_point(origin):
		return
	var radius = origin.distance_to(cam.unproject_position(head + cam.global_basis.x * .165 * bot.scale.y))
	var unit = clampf(radius, 12., 37.)
	# Drift toward the foot of the stretcher, away from the waving
	# glove. Project the bed axis continuously through an AR orbit.
	var side = clampf(cam.global_basis.x.dot(bot.global_basis.z.normalized()) * 1.5, -1., 1.)
	for i in 3:
		var age = t - [.0, .24, .45][i]
		var u = age / [2.05, 1.54, 1.76][i]
		if u <= 0. or u >= 1.:
			continue
		var fade_out = 1. - smoothstep(.74, 1., u)
		var pop = smoothstep(0., .14, u) * (1. + .115 * sin(PI * minf(u / .32, 1.)))
		var lift = 1.08 + 1.53 * (1. - pow(1. - u, 4)) + 2.48 * u
		var spread = smoothstep(.0, .17, u)
		var drift = (side * 3.87 + [0., -1.54, 1.58][i]) * spread + .13 * sin(6. * u + i)
		var pos = origin + Vector2(drift, -lift + [0., .98, 1.21][i]) * unit
		var zoom = [.97, .44, .59][i] * pop * (.77 + .23 * fade_out)
		draw_set_transform(pos, .19 * sin(6. * u + i * 2.), Vector2.ONE * unit * zoom / 32.)
		sticker(i, minf(pop, 1.) * fade_out)
	draw_set_transform(Vector2.ZERO)


func sticker(kind, alpha):
	var ink = Color(INK, alpha)
	var gleam = Color(WHITE, alpha)
	if kind == 0:
		# A punch-drunk grin, crossed eyes and a tongue.
		draw_circle(Vector2.ZERO, 34., ink, true, -1., true)
		draw_circle(Vector2.ZERO, 30., Color(Color("ff962e"), alpha), true, -1., true)
		draw_circle(Vector2(0, -3), 27., Color(Color("ffdb47"), alpha), true, -1., true)
		draw_arc(Vector2.ZERO, 26., 3.94, 4.77, 12, gleam, 2.6, true)
		for x in [-12, 12]:
			for d in [-5, 5]:
				draw_line(Vector2(x - 5, -7 - d), Vector2(x + 5, -7 + d), ink, 4.5, true)
		draw_arc(Vector2(0, 3), 12., 0., PI, 16, ink, 4.5, true)
		draw_line(Vector2(6, 12), Vector2(9, 18), ink, 14., true)
		draw_circle(Vector2(9, 18), 7., ink, true, -1., true)
		draw_line(Vector2(6, 13), Vector2(9, 18), Color(Color("ff5276"), alpha), 9., true)
		draw_circle(Vector2(9, 18), 4.5, Color(Color("ff5276"), alpha), true, -1., true)
		return
	var outline = PackedVector2Array()
	if kind == 1:
		for i in 8:
			outline.append(Vector2.UP.rotated(i * PI / 4.) * (33. if i % 2 == 0 else 12.))
	else:
		for i in 40:
			var a = TAU * i / 40.
			var y = -13. * cos(a) + 5. * cos(2. * a) + 2. * cos(3. * a) + cos(4. * a)
			outline.append(Vector2(30. * pow(sin(a), 3.), y * 1.8 - 3.))
	draw_colored_polygon(outline, Color(SKY if kind == 1 else Color("ff4067"), alpha))
	outline.append(outline[0])
	draw_polyline(outline, ink, 5., true)
	if kind == 2:
		draw_arc(Vector2(-14, -10), 8., 3.45, 4.96, 7, gleam, 4., true)


func introductions(b, y):
	var show = b.entrance
	var t = show.time
	var right = w - hud_x
	var label = "MULTIPLAYER" if game.room else Spec.venues[game.cup].to_upper() if game.match_type == "cup" else "QUICK FIGHT"
	if game.location_id:
		label = game.Outdoor.NAMES[game.location_id]
	fight_panel(hud_x,hud_top+4,236,36,Color("132537db"),Color("060d18ec"))
	stripe(hud_x,hud_top+4,4,36,ORANGE,0.)
	txt("LIVE",hud_x+17,hud_top+22,16,ORANGE,0,2)
	title(label,hud_x+73,hud_top+22,17,WHITE,0,149)
	if t < show.WIDE:
		var i = int(t >= show.CUT)
		var u = t-i*show.CUT
		var amount = smoothstep(.08,.38,u)*(1.-smoothstep(1.86,show.CUT,u))
		var x = lerpf(-402.,hud_x,amount)
		var color = fighter_color(i)
		var stats = b.bots[i].stats
		fight_panel(x,y-98,355,114,Color("122942f3"),Color("030913f9"),14.)
		stripe(x,y-98,5,114,color,0.)
		stripe(x+5,y-98,247,2,color)
		txt("BLUE CORNER" if !i else "ORANGE CORNER",x+22,y-78,16,color,0,2)
		txt("%d KG   /   %d CM" % [stats[4],stats[5]],x+333,y-78,16,WHITE,2,1)
		corner_name(i, x + 20, y - 43, 42, WHITE, 0, 293)
		factory_label(b.bots[i].parts,x+22,y-5)
	elif t < 5.94:
		var rise = smoothstep(show.WIDE,show.WIDE+.26,t)*(1.-smoothstep(5.58,5.94,t))
		var top = y+84.-rise*88.
		fight_panel(mid-266,top-28,532,56,Color("122942ee"),Color("030913f4"))
		corner_name(0, mid - 42, top, 27, fighter_color(0), 2, 204)
		title("VS",mid,top,18,WHITE,1)
		corner_name(1, mid + 42, top, 27, fighter_color(1), 0, 204)
	region("skip",right-210,y-35,132,70)
	fight_panel(right-201,y-22,119,44,Color("102336cf"),Color("050d19c9"))
	title("SKIP",right-158,y,17,WHITE,1)
	icon("next",right-111,y,22,ORANGE)
	region("back",right-70,y-35,70,70)
	fight_panel(right-50,y-25,50,50,Color("102336dc"),Color("050d19dc"),9.)
	icon("pause",right-25,y,22,WHITE)


# When both players use the same finish, keep their corners identifiable
# through camera cuts and AR orbits without recoloring either player's kit.
func duel_markers(b):
	var entries = game.room.entries
	if entries[0][8] != entries[1][8] or (entries[0][8] == 0 and entries[0][7] != entries[1][7]):
		return
	var camera = game.cam
	var up = camera.global_basis.y
	for i in 2:
		var bot = b.bots[i]
		var head = bot.head.global_position
		if camera.is_position_behind(head):
			continue
		var roof = b.crown(bot, b.helmets[i], up)
		var point = camera.unproject_position(head + up * (roof - head.dot(up)))
		var x = point.x
		var y = point.y - 17.
		var clear = minf(y - hud_top - 99., h - hud_bottom - 88. - y)
		clear = minf(clear, minf(x, w - x) - hud_x)
		if clear <= 0.:
			continue
		var alpha = smoothstep(0., 22., clear)
		var shape = [x - 11, y - 4, x, y + 2, x + 11, y - 4]
		path(shape, Color("04101b", .86 * alpha), 9.)
		path(shape, Color(fighter_color(i), alpha), 5.)


func live():
	if game.ar and game.ar.state != game.AR.State.LOCKED:
		placement()
		return
	var b = game.bout
	if game.paused:
		pause_screen()
		return
	if b.exiting > 0:
		goodbye(b)
		return
	var top = hud_top
	var y = h - hud_bottom - 35
	if b.entrance:
		introductions(b,y)
		return
	if game.room:
		duel_markers(b)
	if b.sim.team:
		for i in 4:
			team_strip(i, top)
	else:
		for i in 2:
			score_strip(i, top)
	clock_plate(top)
	var right = w - hud_x
	region("back", right - 70, y - 35, 70, 70)
	var hot = hover == "back" or pressed == "back"
	fight_panel(right - 50, y - 25, 50, 50, Color("233d55ee") if hot else Color("102336dc"), Color("050d19dc"), 9.)
	icon("pause", right - 25, y, 22, WHITE)
	if game.room:
		var room = game.room
		var status = ""
		if !room.peer_ready:
			status = "WAITING FOR OPPONENT"
		elif room.peer_held:
			status = "OPPONENT PAUSED"
		elif room.blocked > .44 or room.idle > 1.8:
			status = "SYNCING FIGHT"
		if status:
			fight_panel(mid-223, y-28, 446, 56, Color("152f46ed"), Color("050d19d9"))
			title(status, mid, y, 21, SKY, 1)
			return
	if b.slow >= 0:
		region("skip", right - 196, y - 35, 120, 70)
		fight_panel(right - 188, y - 23, 115, 46, Color("102336df"), Color("050d19d9"))
		title("SKIP", right - 148, y, 17, WHITE, 1)
		icon("next", right - 98, y, 23, ORANGE)
	elif b.delay > 0 and b.sim.team:
		fight_panel(mid-226,y-22,452,44,Color("102336df"),Color("050d19d9"))
		txt("Your corner is blue. Calls guide both bots.",mid,y,18,WHITE,1)
	elif b.delay > 0:
		for i in 2:
			var x = hud_x if !i else right - 310
			fight_panel(x, y - 22, 224, 44, Color("102336df"), Color("050d19d9"))
			factory_label(b.bots[i].parts, x + 12, y)
		fight_panel(mid - 204, y - 22, 408, 44, Color("102336df"), Color("050d19d9"))
		txt("Tap a call to guide your bot for 5 seconds.", mid, y, 17, WHITE, 1)
	elif b.sim.count and !b.sim.team:
		count_plate(y, b.sim.count)
	elif b.sim.team and b.sim.result >= 0:
		var won = b.sim.result == 0
		fight_panel(mid-154,y-24,308,48,Color("102336df"),Color("050d19d9"))
		title("BLUE CORNER WINS" if won else "ORANGE CORNER WINS",mid,y,21,SKY if won else ORANGE,1)
	elif b.sim.finishing:
		var seq = b.sim.finishing
		var tint = Color(Finisher.COLORS[seq.index])
		fight_panel(mid - 112, y - 22, 224, 44, Color("152f46db"), Color("050e1ddc"))
		var hits = seq.landed
		title("FINISHER", mid - (44 if hits else 0), y, 18, tint, 1)
		if hits:
			txt("1 HIT" if hits == 1 else "%d HITS" % hits, mid + 58, y, 17, WHITE, 1, 2)
	elif b.sim.result == -1:
		coaching(y)


func damage_timeline(y):
	# All rounds have the same time scale. Aggregate both teammates in the
	# appropriate corner and normalize once, so heights are comparable.
	var chart = game.bout.damage_chart
	var peak := 1.
	for damage in chart:
		peak = maxf(peak, maxf(damage.x, damage.y))
	var x = mid - 348.
	var duration = minf(90., game.bout.sim.seconds)
	var cursor = duration * reveal()
	txt("DAMAGE DEALT", x + 245, y - 45, 16, WHITE, 1, 2)
	txt("0 s", x, y - 45, 15, DIM)
	txt("90 s", x + 490, y - 45, 15, DIM, 2)
	rect(x, y, 490., 1., LINE)
	rect(x, y, cursor * 490. / 90., 1., WHITE)
	for j in 7:
		rect(x + j * 490. / 6., y - 4, 1., 9., DIM)
	for j in mini(chart.size(), ceili(cursor)):
		var pos = x + j * 490. / 90.
		for side in 2:
			var value = chart[j][side]
			if value <= 0.:
				continue
			var height = maxf(3., 25. * value / peak)
			var col = fighter_color(side)
			rect(pos, y - height - 1 if !side else y + 2, 4., height, col)
	rect(x + 516, y - 41, 1, 62, LINE)
	if game.room:
		txt("FRIENDLY",x+609,y-21,16,DIM,1,2)
		title("1V1",x+609,y+8,24,WHITE,1)
		return
	if game.pending_reward:
		txt("+%d UNSAVED" % game.payout, x + 609, y - 42, 16, ORANGE, 1, 2)
		button("retry_save", "RETRY SAVE", x + 523, y - 26, 176, 54)
		return
	txt("EARNINGS", x + 609, y - 40, 16, DIM, 1, 2)
	icon("credit", x + 563, y + 1, 30, GOLD)
	txt("+" + str(game.payout), x + 630, y + 1, 27, GOLD, 1, 2, true)


func results():
	rect(0, 0, w, h, Color("020915bc"))
	var sim = game.bout.sim
	var won = sim.result == game.corner
	var cup = game.match_type == "cup"
	var next = cup and won and game.round_no < 3
	var top = h * .5 - 307
	var accent = SKY if won else ORANGE
	surface(mid - 406, top, 812, 614, Color("14283bf9"), Color("06101bf9"), 23.)
	stripe(mid - 125, top, 250, 5, accent)
	var event = "MULTIPLAYER   /   FRIENDLY" if game.room else "2V2    /    TEAM FIGHT" if sim.team else "SKYBREAK" if sim.sky else "QUICK FIGHT"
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
		1.,
		true
	)
	var finish = sim.cause
	if sim.finish_zone >= 0:
		finish += "    /    %s TO %s" % [sim.finish_move.to_upper(), Spec.slots[sim.finish_zone].to_upper()]
	elif sim.cause == "DECISION":
		var score = [sim.fighters[0].score, sim.fighters[1].score]
		if sim.team:
			score = [sim.team.totals(sim,0,"score"), sim.team.totals(sim,1,"score")]
		finish += "    /    %.1f  –  %.1f PTS" % score
	txt(finish + "    /    %.1f s" % sim.seconds, mid, top + 163, 19, WHITE, 1, 1)
	for i in 2:
		if sim.team:
			txt(fighter_name(i)+"  +  "+fighter_name(i+2),mid-351+702*i,top+225,23,fighter_color(i),i*2,2,true)
		else:
			corner_name(i, mid - 351 + 702 * i, top + 225, 24, fighter_color(i), i * 2, 216)
	for j in 3:
		var y = top + 272 + j * 39
		var a = sim.fighters[0]
		var b = sim.fighters[1]
		var values = [[a.hits, b.hits], [a.strikes, b.strikes], [b.knocks, a.knocks]][j]
		if sim.team:
			var key = ["hits", "strikes", "knocks"][j]
			var side = int(j == 2)
			values = [sim.team.totals(sim,side,key),sim.team.totals(sim,1-side,key)]
		txt(["HITS", "STRIKES", "KNOCKDOWNS"][j], mid, y, 16, DIM, 1, 2)
		for i in 2:
			var dx = 190. * reveal() * values[i] / maxf(1., values[0] + values[1])
			var x = mid - 280 + i * 370
			txt(values[i], mid - 350 + 700 * i, y, 21, WHITE, i * 2, 2, true)
			rect(x, y - 4, 190, 8, Color("243649"))
			rect(x + 190 - dx if !i else x, y - 4, dx, 8, fighter_color(i))
	rect(mid - 350, top + 386, 700, 1, LINE)
	damage_timeline(top + 467)
	button("back", "WORLD TOUR" if cup else "HOME", mid - 354, top + 527, 329, 65)
	if game.room:
		var label = "NEW ROOM" if game.room.error else "WAITING" if game.room.again else "ACCEPT REMATCH" if game.room.peer_again else "REMATCH"
		button("rematch",label,mid-8,top+527,362,65,true,"play")
		return
	button(
		"again" if next or !cup else "cup",
		"NEXT BOUT" if next else "NEW CUP" if cup else "FIGHT AGAIN",
		mid - 8,
		top + 527,
		362,
		65,
		true,
		"play"
	)


var hud_x: float
var hud_top: float
var hud_bottom: float


func _draw():
	var size1 = get_viewport_rect().size
	w = size1.x
	h = size1.y
	mid = w * .5
	mx = maxf(52., w * .042)
	my = maxf(0., (h - 720) * .32)
	hud_x = 20.
	hud_top = 14.
	hud_bottom = 4.
	if OS.has_feature("mobile"):
		var safe = DisplayServer.get_display_safe_area()
		var screen = DisplayServer.screen_get_size()
		hud_x = maxf(hud_x, maxf(safe.position.x, screen.x - safe.end.x) * w / screen.x + 14.)
		hud_top = maxf(hud_top, safe.position.y * h / screen.y + 6.)
		hud_bottom = maxf(hud_bottom, (screen.y - safe.end.y) * h / screen.y)
		mx = maxf(mx, hud_x)
		my = maxf(my, maxf(safe.position.y, screen.y - safe.end.y) * h / screen.y)
	regions.clear()
	match game.page:
		"home":
			home()
		"garage", "shop":
			customize()
		"skins":
			studio()
		"world":
			world()
		"settings":
			settings()
		"updates":
			updates()
		"graphics":
			graphics()
		"voice":
			voice_settings()
		"fight":
			live()
		"result":
			# The next lineup can already have replaced the completed bout's roster.
			if !game.choosing:
				results()
	if notes:
		history()
	elif game.choosing:
		view_picker()
	elif game.bubble > 0:
		var y = my + 95 + 12 * smoothstep(0., .18, game.bubble)
		var length = heavy.get_string_size(game.notice, HORIZONTAL_ALIGNMENT_LEFT, -1, 18).x
		var width = clampf(length + 44, 344., w - 2. * mx)
		var left = mid - width * .5
		surface(left, y, width, 52, Color("1a3b4e"), DARK)
		stripe(left + 7, y + 48, (width - 14) * clampf(game.bubble / 2.15, 0., 1.), 3, SKY)
		txt(game.notice, mid, y + 26, 18, WHITE, 1, 1, false, minf(1., (width - 30.) / maxf(length, 1.)))
	if game.fade > 0:
		rect(0, 0, w, h, Color(.018, .034, .057, game.fade))
