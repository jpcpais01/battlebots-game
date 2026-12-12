extends "res://ui_skin.gd"
# Reuse the printed armor atlas for the swatches and the large finish card.


func swatch(id, x, y, dx, dy):
	var book = game.skins
	var pos = book.cell(id) * 256. + Vector2(16, 16)
	var height = 224. * dy / dx
	draw_texture_rect_region(
		book.ATLAS,
		Rect2(x, y, dx, dy),
		Rect2(pos + Vector2(0, (224. - height) * .5), Vector2(224, height))
	)
	fade(x, y, dx, dy, Color("f6ffff28"), Color("00061942"), true)


func skin_grid(x, top):
	var book = game.skins
	var found = book.COUNT - book.remaining()
	overline("COLLECTION", x, top)
	txt("%d / %d" % [found, book.COUNT], x + 284, top, 18, WHITE, 2, 2)
	rect(x, top + 23, 284, 3, LINE)
	rect(x, top + 23, 284. * found / book.COUNT, 3, SKY)
	for i in book.COUNT:
		var id = i + 1
		var cell = "swatch/" + str(id)
		var xx = x + (i % 4) * 73.
		var yy = top + 44. + floori(i / 4.) * 74.
		var hue = book.HUES[book.RARITY[id]]
		var linked = book.selected == id
		region(cell, xx, yy, 65, 66)
		if linked or hover == cell:
			rect(xx - 2, yy - 2, 69, 70, WHITE if linked else hue)
		rect(xx, yy, 65, 66, DARK)
		swatch(id, xx + 4, yy + 4, 57, 57)
		if !book.has(id):
			rect(xx + 4, yy + 4, 57, 57, Color("030e263a"))
		rect(xx + 4, yy + 60, 57, 4, hue)
		var fitted = id == book.equipped
		surface(xx + 35, yy + 35, 26, 25, SKY if fitted else DARK, SKY if fitted else DARK, 6)
		icon("check" if book.has(id) else "lock", xx + 48, yy + 47, 17, INK if fitted else WHITE)
	button("swatch/0", "BASE PAINT", x, top + 440, 284, 68, false, "skins", book.selected == 0)


func skin_summary(x, top, dx):
	var book = game.skins
	var id = book.selected
	var owned = book.has(id)
	var equipped = book.equipped == id
	var hue = book.HUES[book.RARITY[id]] if id else DIM
	overline(book.TIERS[book.RARITY[id]] if id else "STANDARD", x, top, hue)
	txt("OWNED" if owned else "PREVIEW", x + dx, top, 16, DIM, 2, 2)
	title(book.LABELS[id], x, top + 53, 32, WHITE, 0, dx)
	if id:
		swatch(id, x, top + 93, dx, 83)
	else:
		var base = Color(Spec.paints[game.paint])
		fade(x, top + 93, dx, 83, base.lightened(.18), base.darkened(.41), true)
		for j in 3:
			stripe(x + dx - 92 + j * 20, top + 93, 10, 83, Color(1., 1., 1., .18), 32)
	rect(x, top + 176, dx, 3, hue)
	if owned:
		button(
			"finish",
			"EQUIPPED" if equipped else "EQUIP SKIN",
			x,
			top + 200,
			dx,
			68,
			!equipped,
			"check" if equipped else "",
			equipped
		)
	else:
		surface(x, top + 200, dx, 68, Color("142c40"), DARK)
		icon("lock", x + 28, top + 234, 24, hue)
		txt("Next capsule odds", x + 52, top + 234, 17)
		txt("%.1f%%" % book.odds(book.RARITY[id], true), x + dx - 14, top + 234, 19, hue, 2, 2)
	var left = book.remaining()
	rect(x, top + 307, dx, 1, LINE)
	if left == 0:
		icon("check", x + 23, top + 368, 33, SKY)
		title("COMPLETE", x + 52, top + 369, 25, SKY)
		txt("All %d finishes collected" % book.COUNT, x, top + 419, 19)
		return
	icon("case", x + 19, top + 357, 36, GOLD)
	title("CAPSULE", x + 50, top + 357, 24)
	if book.price():
		icon("credit", x + dx - 64, top + 357, 20, GOLD)
		txt(book.price(), x + dx, top + 357, 21, GOLD, 2, 2)
	else:
		txt("FREE", x + dx, top + 357, 19, GOLD, 2, 2)
	txt("One random skin. No duplicates.", x, top + 402, 17, DIM)
	button(
		"case",
		"VIEW CAPSULE" if book.price() else "FREE CAPSULE",
		x,
		top + 440,
		dx,
		68,
		equipped or !owned,
		"case"
	)


func case_dialog():
	var book = game.skins
	bar("SKIN SHOP")
	var x = w - mx - 420
	var y = h * .5 - 207
	surface(x - 32, y - 34, 452, 522, Color("221d40f7"), Color("080e20fc"), 20)
	overline("NIGHT MARKET", x, y, Color("ff8fc3"))
	title("SKIN CAPSULE", x, y + 52, 36)
	txt("One new skin. No duplicates or stat boosts.", x, y + 96, 18)
	txt("TIER", x, y + 151, 15, DIM, 0, 2)
	txt("LEFT", x + 245, y + 151, 15, DIM, 2, 2)
	txt("CHANCE", x + 384, y + 151, 15, DIM, 2, 2)
	for i in book.TIERS.size():
		var cy = y + 188 + i * 43
		var hue = book.HUES[i]
		var count = book.remaining(i)
		fade(x, cy - 19, 386, 38, Color(hue, .16 if count else .035), Color(hue, .02))
		stripe(x + 10, cy - 8, 5, 16, hue, 4)
		title(book.TIERS[i], x + 28, cy, 17, hue if count else DIM)
		txt(count, x + 245, cy, 18, WHITE if count else DIM, 2)
		txt("%.1f%%" % book.odds(i), x + 384, cy, 20, WHITE if count else DIM, 2, 2)
	txt(
		(
			"Equal odds within a tier. Owned skins leave the pool."
			if book.price()
			else "First capsule free. Then %d fight credits each." % book.PRICE
		),
		x,
		y + 365,
		16,
		DIM
	)
	if game.coins < book.price():
		icon("credit", x + 20, y + 431, 26, GOLD)
		txt("Earn %d more credits in fights" % (book.price() - game.coins), x + 44, y + 431, 19)
		return
	var label = "OPEN FREE" if !book.price() else "SPEND %d" % book.price()
	button("claim", label, x, y + 396, 386, 70, true, "credit" if book.price() else "case")


func burst(t, hue, tier):
	# A single expanding wave, then foil shards at different depths.
	# Compute each position from show time so slow frames cannot stack bursts.
	var u = t - game.skins.OPEN
	if u < 0.:
		return
	var center = Vector2(mid, h * .54)
	var wave = 1. - pow(1. - clampf(u / .64, 0., 1.), 3.)
	if wave < 1.:
		draw_arc(
			center,
			h * (.18 + .49 * wave),
			0.,
			TAU,
			92,
			Color(hue, .8 * (1. - wave)),
			3. + 7. * (1. - wave),
			true
		)
		draw_arc(
			center, h * (.17 + .45 * wave), 0., TAU, 92, Color(WHITE, .46 * (1. - wave)), 2., true
		)
	var intensity = 1. - smoothstep(.72, 1.87, u)
	for i in 42 + tier * 12:
		var theta = i * 2.39996
		var direction = Vector2.from_angle(theta)
		var k = .5 + .5 * sin(i * 13.47)
		var r = h * (.12 + (.18 + .34 * k) * (1. - exp(-u * 2.6)))
		var p = (
			center + direction * r + Vector2(12. * sin(theta + 4. * u), h * (.23 * u * u - .26 * u))
		)
		var v = Vector2.from_angle(theta + u * (4. + k * 8.))
		var col = Color(WHITE if i % 4 == 0 else hue, intensity * (.46 + .47 * k))
		draw_line(p - v * 6., p + v * 6., col, 1. + k * 3., true)
		if i % 6 == 0:
			draw_line(p - v.orthogonal() * 4., p + v.orthogonal() * 4., col, 2., true)


func prize_view():
	var book = game.skins
	var id = book.last_pull
	var tier = book.RARITY[id]
	var hue = book.HUES[tier]
	if book.reveal > 0.:
		var t = book.SHOW - book.reveal
		var power = smoothstep(.62, book.OPEN, t) * (1. - smoothstep(book.OPEN, 2.45, t))
		if power > 0.:
			for i in 12:
				var x = mid + (1. if i % 2 else -1.) * (103. + 24. * i)
				var dx = (x - mid) * .41
				var tint = Color(hue, power * (.16 + .14 * sin(i * 31.)))
				draw_primitive(
					PackedVector2Array(
						[
							Vector2(x, h),
							Vector2(x + 34, h),
							Vector2(x + dx + 77, 0),
							Vector2(x + dx, 0)
						]
					),
					PackedColorArray([tint, tint, Color(hue, 0), Color(hue, 0)]),
					no_uv
				)
		burst(t, hue, tier)
		var bars = .051 * h * (smoothstep(0., .26, t) - smoothstep(2.62, book.SHOW, t))
		rect(0, 0, w, bars, INK)
		rect(0, h - bars, w, bars, INK)
		button("back", "SKIP", w - mx - 124, my + 43, 124, 56, false, "next")
		return
	fade(0, 0, w * .39, h, Color("080825f7"), Color("11163200"))
	fade(w, 0, -w * .39, h, Color("080825f7"), Color("11163200"))
	var x = mx + 12
	var y = h * .5 - 99
	overline("NEW SKIN", x, y, WHITE)
	title(book.LABELS[id], x, y + 63, 48, WHITE, 0, mid - mx - 248)
	swatch(id, x, y + 116, 304, 80)
	rect(x, y + 196, 304, 4, hue)
	title(book.TIERS[tier], x, y + 236, 24, hue)
	for i in tier + 1:
		stripe(x + 259 + i * 12, y + 225, 7, 21, hue, 5.)
	var edge = w - mx - 274
	var fitted = book.equipped == id
	if fitted:
		icon("check", edge + 28, y + 56, 31, SKY)
		title("EQUIPPED", edge + 55, y + 56, 25, SKY)
	else:
		button("finish", "EQUIP SKIN", edge, y + 21, 274, 70, true, "check")
	button("back", "COLLECTION", edge, y + 111, 274, 70, fitted, "skins")
	txt(
		"%d / %d COLLECTED" % [book.COUNT - book.remaining(), book.COUNT],
		edge + 137,
		y + 221,
		17,
		WHITE,
		1,
		2
	)
	rotate_hint()


func rotate_hint():
	var y = h - my - 45
	icon("rotate", mid - 86, y, 24)
	txt("DRAG TO ROTATE", mid - 63, y, 16, WHITE, 0, 2)


func studio():
	var book = game.skins
	if book.last_pull:
		prize_view()
		return
	gradient_sides()
	if book.confirming:
		case_dialog()
		return
	bar("SKIN SHOP")
	var top = h * .5 - 227
	var x = w - mx - 289
	surface(x - 19, top - 28, 327, 320, Color("191934d9"), Color("050d1ee8"), 14)
	surface(x - 19, top + 307, 327, 220, Color("261c38dc"), Color("050d1ee8"), 14)
	skin_grid(mx, top)
	skin_summary(x, top, 289)
	rotate_hint()
