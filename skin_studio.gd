extends "res://ui_skin.gd"
# Reuse the printed armor atlas for the swatches and the large finish card.


func swatch(id, x, y, dx, dy):
	var book = game.skins
	var pos = book.cell(id) * 256. + Vector2(16, 16)
	var height = 224. * dy / dx
	draw_texture_rect_region(
		book.ATLAS, Rect2(x, y, dx, dy), Rect2(pos + Vector2(0, (224. - height) * .5), Vector2(224, height))
	)
	fade(x, y, dx, dy, Color("f6ffff28"), Color("00061942"), true)


func skin_grid(x, top):
	var book = game.skins
	var found = book.COUNT - book.remaining()
	overline("COLLECTION", x, top)
	txt("%d / %d" % [found, book.COUNT], x + 278, top, 18, WHITE, 2, 2)
	rect(x, top + 23, 278, 3, LINE)
	rect(x, top + 23, 278. * found / book.COUNT, 3, SKY)
	for i in book.COUNT:
		var id = i + 1
		var cell = "swatch/" + str(id)
		var xx = x + (i % 3) * 96.
		var yy = top + 45. + floori(i / 3.) * 96.
		var hue = book.HUES[book.RARITY[id]]
		var linked = book.selected == id
		region(cell, xx, yy, 86, 86)
		if linked or hover == cell:
			rect(xx - 2, yy - 2, 90, 90, WHITE if linked else hue)
		rect(xx, yy, 86, 86, DARK)
		swatch(id, xx + 4, yy + 4, 78, 76)
		if !book.has(id):
			rect(xx + 4, yy + 4, 78, 76, Color("030e263a"))
		rect(xx + 4, yy + 79, 78, 4, hue)
		var fitted = id == book.equipped
		surface(xx + 50, yy + 48, 32, 31, SKY if fitted else DARK, SKY if fitted else DARK, 6)
		icon("check" if book.has(id) else "lock", xx + 66, yy + 63, 21, INK if fitted else WHITE)
	button("swatch/0", "BASE PAINT", x, top + 440, 278, 68, false, "skins", book.selected == 0)


func skin_summary(x, top, dx):
	var book = game.skins
	var id = book.selected
	var owned = book.has(id)
	var equipped = book.equipped == id
	var hue = book.HUES[book.RARITY[id]] if id else DIM
	var fresh = id and id == book.last_pull and !equipped
	overline(book.TIERS[book.RARITY[id]] if id else "STANDARD", x, top, hue)
	txt("NEW" if fresh else "OWNED" if owned else "PREVIEW", x + dx, top, 16, SKY if fresh else DIM, 2, 2)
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
		button("finish", "EQUIPPED" if equipped else "EQUIP SKIN", x, top + 200, dx, 68,
				!equipped, "check" if equipped else "", equipped)
	else:
		surface(x, top + 200, dx, 68, Color("142c40"), DARK)
		icon("lock", x + 28, top + 234, 24, hue)
		txt("Next case chance", x + 52, top + 234, 17)
		txt("%.1f%%" % book.odds(book.RARITY[id], true), x + dx - 14, top + 234, 19, hue, 2, 2)
	var left = book.remaining()
	rect(x, top + 307, dx, 1, LINE)
	if left == 0:
		icon("check", x + 23, top + 368, 33, SKY)
		title("COMPLETE", x + 52, top + 369, 25, SKY)
		txt("All %d finishes collected" % book.COUNT, x, top + 419, 19)
		return
	icon("case", x + 19, top + 357, 36, GOLD)
	title("SKIN CASE", x + 50, top + 357, 24)
	if book.price():
		icon("credit", x + dx - 64, top + 357, 20, GOLD)
		txt(book.price(), x + dx, top + 357, 21, GOLD, 2, 2)
	else:
		txt("FREE", x + dx, top + 357, 19, GOLD, 2, 2)
	txt("One random skin. No duplicates.", x, top + 402, 17, DIM)
	button("case", "VIEW CASE" if book.price() else "FREE CASE", x, top + 440, dx, 68, equipped or !owned, "case")


func case_dialog():
	regions.clear()
	var book = game.skins
	modal("SKIN CASE", 674, 596)
	var x = mid - 294
	var y = h * .5 - 160
	txt("Unlock one random cosmetic. Bot stats stay the same.", x, y, 19)
	overline("NEXT CASE ODDS", x, y + 56)
	txt("Skins left", x + 408, y + 56, 16, DIM, 2)
	txt("Chance", x + 582, y + 56, 16, DIM, 2)
	for i in book.TIERS.size():
		var cy = y + 101 + i * 48
		var hue = book.HUES[i]
		var count = book.remaining(i)
		fade(x, cy - 21, 584, 42, Color(hue, .13 if count else .035), Color(hue, .01))
		stripe(x + 13, cy - 9, 6, 18, hue, 4)
		title(book.TIERS[i], x + 35, cy, 17, hue if count else DIM)
		txt(count, x + 406, cy, 18, WHITE if count else DIM, 2)
		txt("%.1f%%" % book.odds(i), x + 581, cy, 20, WHITE if count else DIM, 2, 2)
	txt("Each remaining skin in a tier has the same chance.", x, y + 302, 18, DIM)
	txt("Owned skins leave the pool after every draw." if book.price() else
			"First case free. Later cases cost %d credits." % book.PRICE, x, y + 332, 18, DIM)
	if game.coins < book.price():
		surface(x, y + 356, 584, 68, Color("172c40"), DARK)
		icon("credit", x + 36, y + 390, 26, GOLD)
		txt("Earn %d more credits in fights" % (book.price() - game.coins), x + 65, y + 390, 20)
		return
	var label = "OPEN FREE" if !book.price() else "SPEND %d" % book.price()
	button("claim", label, x, y + 356, 584, 68, true, "credit" if book.price() else "case")


func skin_reveal(hue, remaining):
	# A short arc of glints follows the turntable. No full-screen flash.
	var phase = 1. - remaining / 1.32
	var span = minf(258., (w - 2. * mx - 622.) * .45)
	var alpha = sin(PI * phase)
	for i in 28:
		var theta = i * 2.4 + phase * .71
		var r = span * (.72 + .11 * sin(i * 5.) + .3 * phase)
		var p = Vector2(mid + cos(theta) * r, h * .5 + sin(theta) * r * 1.07 - phase * 14)
		var a = alpha * (.5 + .47 * sin(i + phase * 14.))
		var extent = 3. + a * 11.
		var tint = Color(hue, a)
		draw_line(p - Vector2.UP * extent, p + Vector2.UP * extent, tint, 2., true)
		draw_line(p - Vector2.RIGHT * extent * .62, p + Vector2.RIGHT * extent * .62, tint, 2., true)


func studio():
	gradient_sides()
	bar("SKIN STUDIO")
	var top = h * .5 - 227
	skin_grid(mx, top)
	skin_summary(w - mx - 289, top, 289)
	var y = h - my - 55
	var book = game.skins
	if book.last_pull and (book.reveal > 0. or book.last_pull != book.equipped):
		var hue = book.HUES[book.RARITY[book.last_pull]]
		if book.reveal > 0.:
			skin_reveal(hue, book.reveal)
		surface(mid - 166, y - 28, 332, 56, DARK.lerp(hue, .22), DARK)
		icon("check", mid - 124, y, 29, hue)
		title("SKIN EQUIPPED" if book.last_pull == book.equipped else "SKIN UNLOCKED", mid - 91, y, 20, WHITE, 0, 238)
	else:
		icon("rotate", mid - 82, y, 24)
		txt("DRAG TO ROTATE", mid - 60, y, 16, WHITE, 0, 2)
	if book.confirming:
		case_dialog()
