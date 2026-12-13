extends SceneTree
# Original Pearl Bay geometry. Bake once so opening the shop on a phone
# only loads indexed buffers. The scene uses metres relative to the podium.
const Forge = preload("res://forge.gd")
const X = Vector3.RIGHT
const Y = Vector3.UP
const Z = Vector3.BACK
const SEA = -3.32
const PORCELAIN = "eee8d7"
const BRASS = "e8ac55"
const STEEL = "536881"
const GLASS = ["255271", "3e7994", "25636c", "4d647c", "728b9b", "906353"]
var rng = RandomNumberGenerator.new()
var f
var eco = false
var failed = false


# The red channel is the mullion and slab mask, green is a variation in
# glazing and blue carries sunlit blinds and occasional warm interiors.
func windows():
	var image = Image.create(512, 512, false, Image.FORMAT_RGB8)
	for i in 32:
		for j in 32:
			var pane = rng.randf_range(.15, .95)
			var blind = rng.randi_range(-12, 7)
			var lamp = rng.randf() > .88
			for y in 16:
				for x in 16:
					var light = rng.randf_range(.45,.94) if lamp and y in [4,5] else .0
					var glass = pane * (.72 if x < 3 else 1.) * (1. if y > 3 else .65)
					if y < blind:
						glass = .76
						light = .14
					var mask = 1. if y == 0 else .66 if y <= 3 else .59 if x < 2 else .0
					image.set_pixel(i*16+x,j*16+y,Color(mask,glass,light))
	image.generate_mipmaps()
	return ImageTexture.create_from_image(image)


func begin():
	f = Forge.new()
	f.st.set_uv(Vector2.ZERO)


func save_mesh(path):
	if eco:
		path = path.replace(".res","_eco.res")
	f.st.index()
	var mesh = f.st.commit()
	print(path, " triangles ", f.vertices / 3, " bounds ", mesh.get_aabb())
	if ResourceSaver.save(mesh, path, ResourceSaver.FLAG_COMPRESS) != OK:
		push_error(path)
		failed = true


func pane(a, b, c, d, offset, width, tint):
	var n = (b-a).cross(d-a).normalized()
	f.st.set_normal(n)
	f.st.set_color(Color(Color(tint), .71))
	for p in [a,b,c,a,c,d]:
		var u = offset + (width if p == b or p == c else 0.)
		f.st.set_uv(Vector2(u,p.y) * Vector2(.287,.206))
		f.st.add_vertex(p)
	f.vertices += 6


func office(base, width, depth, h, tone, yaw, trim = true):
	f.trans = Transform3D(Basis(Y, yaw), base)
	var u = rng.randf()
	var a = Vector3(-width*.5,0,-depth*.5)
	var corners = [a,a+X*width,-a,a+Z*depth]
	for i in 4:
		var b = f.trans * corners[i]
		var c = f.trans * corners[(i+1)%4]
		var length = b.distance_to(c)
		pane(b,c,c+Y*h,b+Y*h,u,length,tone)
		u += length
	f.paint(STEEL)
	f.quad(f.trans * corners[0]+Y*h,f.trans * corners[1]+Y*h,
			f.trans * corners[2]+Y*h,f.trans * corners[3]+Y*h)
	if trim and !eco:
		f.box(Y*h, Vector3(width+.034,.045,depth+.034), "dbd1ad")
		f.box(Y*(h+.081), Vector3(width*.58,.16,depth*.62), "586773")
		if h > 3.:
			f.rod(Y*h, Y*(h+.4), .012, STEEL, 4)
			for corner in corners:
				f.box(corner+Y*h*.5,Vector3(.034,h,.034),"b1b8b8")
			for y in range(1,int(h)):
				f.box(Y*y, Vector3(width+.01,.055,depth+.01), "98adba")
	f.trans = Transform3D.IDENTITY


# A ring of flat or slightly twisted glass panels. Local perimeter distance
# keeps the windows continuous around the tower even through a taper.
func course(previous, row, tone):
	var offset = 0.
	for i in row.size():
		var j = (i+1) % row.size()
		var width = previous[i].distance_to(previous[j])
		pane(previous[i], previous[j], row[j], row[i], offset, width, tone)
		offset += width


func rim(row, radius, color):
	for j in row.size():
		f.rod(row[j-1],row[j],radius,color,4)


func crown(row):
	f.paint("526977")
	for j in range(2,row.size()):
		f.tri(row[0], row[j-1], row[j])


func sail(base, h, width, sign_x):
	# A concave cut through the bronze roof exposes the upper ribs.
	var previous = []
	var facets = 10 if eco else 16
	for k in 13:
		var t = k / 12.
		var row = []
		for i in facets:
			var angle = TAU*i/facets
			var x = cos(angle)
			var z = sin(angle)
			var r = width*(1. - .43*t*t)
			var bend = sign_x*(.82*t*t - .28*t)
			var cut = (.57*x*sign_x + .17*x*x + .18*z)*t*t*t
			row.append(base + Vector3(bend + x*r, h*t+cut, z*r*.78))
		if k:
			course(previous,row,"20697d")
			for i in facets:
				var broad = i%4 == 0
				if eco and !broad:
					continue
				f.rod(previous[i],row[i],.039 if broad else .012,BRASS if broad else "e5d6ab",5)
			if k in [3,7,10,12]:
				rim(row,.052 if k == 12 else .026,BRASS)
		previous = row
	crown(previous)
	for i in facets:
		f.rod(previous[i],previous[i]+Y*(.22+.025*i),.019,BRASS,4)
	rim(previous,.022,PORCELAIN)


func twist(base, h):
	# Rounded triangular floor plates turn around a fixed service core.
	var previous = []
	for k in 17:
		var t = k/16.
		var row = []
		var radius = .94 - .22*sin(PI*t)
		for j in 18:
			var a = TAU*j/18.
			var d = Z.rotated(Y, a + 1.94*t + .42)
			var crest = .36*cos(a*3.)*pow(t,5.)
			row.append(base + Y*(h*t + crest) + d*radius*(1.+.105*cos(a*3.)))
		if k:
			course(previous,row,"355d88")
			for j in range(0,18,6 if eco else 3):
				f.rod(previous[j],row[j],.055 if j%6 == 0 else .016,PORCELAIN,6)
			if k%4 == 0 or k == 15:
				rim(row,.033,PORCELAIN if k != 15 else BRASS)
		previous = row
	crown(previous)
	for k in [6,12]:
		var p = base + Y*(h*k/16.)
		f.rod(p-Y*.11,p,1.05,STEEL,28,false,1.18)
		f.rod(p,p+Y*.05,1.18,PORCELAIN,28)
		f.rod(p+Y*.05,p+Y*.087,1.14,BRASS,28)


func sky_garden(base, levels, yaw):
	var axis = Basis(Y,yaw)
	for i in levels:
		var p = base+Y*i*.67 + axis*X*(.15*sin(1.4*i))
		var r = 1.66 - .054*i
		office(p,r,1.17,.65,"36777c",yaw,false)
		f.trans = Transform3D(axis,p)
		f.box(Y*.65,Vector3(r+.31,.085,1.54),PORCELAIN)
		f.box(Y*.735+Z*.676,Vector3(r+.18,.115,.14),"3b743f")
		f.box(X*(r*.5+.092)+Y*.716,Vector3(.11,.115,1.32),"6b922f")
		f.box(Y*.32+Z*.617-X*.24,Vector3(.13,.64,.12),"b37545")
		f.trans = Transform3D.IDENTITY


func districts():
	# Rows follow the river. Keep a low notch for the sun over the inlet.
	for layer in 3:
		var distance = [36.,48.,66.][layer]
		var x = -distance*1.36
		while x < distance*1.4:
			var width = rng.randf_range(1.1,2.4) + layer*.35
			var z = -distance + rng.randf_range(-2.,2.)
			var angle = x/(6.2-z)
			var notch = smoothstep(.015,.17,absf(angle+.092))
			var h = rng.randf_range(2.05,4.81) + notch*rng.randf_range(.7,4.1) + layer*.42
			var p = Vector3(x,SEA,z)
			office(p,width,width*.75,h, GLASS[rng.randi()%5],rng.randf_range(-.71,.71),layer==0)
			if layer < 2 and rng.randf() > .56:
				office(p+Y*h,width*.71,width*.52,rng.randf_range(.29,1.32),"496a80",.03,false)
			elif layer == 0:
				var tall = .41 + .33*(1.+sin(x*15.3))
				f.box(p+Y*(h+tall*.5),Vector3(width*.48,tall,width*.44),"52687d")
				f.box(p+Y*(h+tall),Vector3(width*.52,.056,width*.47),BRASS)
				f.rod(p+Y*(h+tall),p+Y*(h+tall*1.6),.022,PORCELAIN,4)
			x += width + .58
	var bank = Vector3(0,SEA,-30.)
	f.box(bank-Y*.1,Vector3(92,.42,2.),STEEL)
	f.box(bank+Y*.132,Vector3(92,.046,2.12),PORCELAIN)
	for i in range(-23,24):
		var p = bank + Vector3(i*1.79,.15,-.13)
		var h = rng.randf_range(.55,1.82)
		office(p,1.44,.95,h,GLASS[rng.randi()%6],.04,true)
		for j in range(0,5,2 if eco else 1):
			var v = p+Vector3((j-2)*.34,.017,.82)
			grove(v,.13+.04*sin(i*7.+j), i+j)
	save_mesh("res://east_bank.res")


# Small clustered crowns give the promenades scale from the roof.
func grove(p, r, index):
	var leaves = ["30764d","78a633","52742f","e16874","187054","b2b547","348450"]
	var color = leaves[posmod(index,leaves.size())]
	if !eco:
		f.rod(p,p+Y*r*1.35,.014,"533f38",4)
	var count = 1 if eco else 3
	for j in count:
		var mid = p + Y*r*(1.37 + .31*cos(index+j*5.)) + X*r*(j-(count-1)*.5)*.62
		var radius = r * (1.14 if eco else .71+.17*sin(index*3.+j))
		f.paint(Color(Color(color).lightened(.053*j),.34))
		var last = mid + X*radius
		for k in range(1,6):
			var b = mid + X.rotated(Y, k*TAU/5.)*radius*(1.+.14*sin(index+k+j*17.))
			# Use rounded, overlapping canopies near the viewing deck.
			if r > .15:
				var upper_a = mid+(last-mid)*.75+Y*radius*.68
				var upper_b = mid+(b-mid)*.75+Y*radius*.68
				f.quad(last,upper_a,upper_b,b)
				f.tri(upper_a,mid+Y*radius*.94,upper_b)
			else:
				f.tri(last,mid+Y*radius*.77,b)
			f.tri(last,b,mid-Y*radius*.71)
			last = b


func gardens():
	# A lower sky park just beyond the foreground rail. The access tower
	# and planted setbacks move past the more distant bridge on a turn.
	for step in 3:
		var p = Vector3(-3.04-.134*step,-2.36+.77*step,-6.14)
		var extent = 1.99 - step*.167
		office(p, extent,1.52,.68,"1f6772",.0,false)
		f.box(p+Y*.694,Vector3(extent+.24,.081,1.66),PORCELAIN)
		f.box(p+Y*.76+Z*.67,Vector3(extent+.17,.095,.24),"467539")
		for i in 9:
			grove(p+Y*.767+Z*.71+X*(i-4)*extent*.12,.063+.025*sin(i+step),i+step)
	# Copper pavilion and flowering jacarandas on the top deck.
	var roof = Vector3(-3.28,-.056,-6.14)
	for k in [-1,1]:
		f.box(roof+X*k*.38+Y*.14,Vector3(.028,.3,.03),BRASS)
	f.box(roof+Y*.29,Vector3(1.02,.022,.46),STEEL)
	for j in 9:
		f.box(roof+Y*.314+X*(j-4)*.123,Vector3(.044,.033,.52),BRASS)
	for i in 5:
		grove(roof+Vector3((i-2)*.38,.01,.38*sin(i*1.32)),.203-.041*cos(i),3 if i%2==0 else 4)


func pavilion(origin):
	# A folded porcelain canopy, lower at the water's edge. Each petal
	# carries a thin gold standing seam up to the circular skylight.
	var last = []
	for j in 6:
		var t = j/5.
		var row = []
		for i in 48:
			var a = TAU*i/48.
			var shell = .5+.5*cos(a*6.)
			var rise = .49 + .65*t + (.083+.31*t)*shell + .19*cos(a*2.)
			var radius = 1. + .24*sin(a*3.) - .67*t
			var q = origin + Vector3(cos(a)*radius*1.43,rise,sin(a)*radius*.76)
			row.append(q)
		if j:
			f.paint(PORCELAIN if j%2 else "cdd2d8")
			for i in 48:
				f.quad(last[i-1],last[i],row[i],row[i-1])
			for i in range(0,48,8):
				f.rod(last[i],row[i],.023,BRASS,4)
		else:
			var low = []
			for q in row:
				low.append(Vector3(q.x,origin.y,q.z))
			course(low,row,"216083")
			rim(row,.026,BRASS)
		last = row
	crown(last)


func quay(side):
	var base = Vector3(5.64*side,SEA,-20.4)
	f.box(base,Vector3(6.52,.46,7.1),"2c4347")
	f.box(base+Y*.25,Vector3(6.6,.05,7.18),"ceb78f")
	var terrace = base + Vector3(0,.28,2.88)
	office(terrace,6.45,.82,.39,"154b53",0.,false)
	f.box(terrace+Y*.431, Vector3(6.55,.064,.95), PORCELAIN)
	f.box(terrace+Y*.48, Vector3(6.48,.06,.82), "629544")
	for i in range(0,23,2 if eco else 1):
		var spot = terrace + Vector3((i-11)*.265,.48,.166*cos(i*7.))
		grove(spot,.127+.061*cos(i*1.72),i)
	if side < 0:
		pavilion(terrace+Vector3(1.22,.47,-.82))
	else:
		var p = terrace+Vector3(-1.35,.48,-.4)
		office(p,2.38,1.14,.91,"255064",-.1)
		for j in 3:
			f.box(p+Y*(.279+j*.292),Vector3(2.46,.036,1.32),BRASS,0.,Y*-.1)
		for j in 10:
			grove(p+Y*.97+X*(j-4.5)*.216,.127,j)


func landmarks():
	sail(Vector3(-4.37,SEA,-19.7),8.36,.824,-1.)
	sail(Vector3(-5.65,SEA,-21.3),6.32,.68,-1.)
	twist(Vector3(5.1,SEA,-22.3),8.94)
	sky_garden(Vector3(7.21,SEA,-20.4),9,-.27)
	sky_garden(Vector3(-7.3,SEA,-18.46),8,.44)
	# Sky lobby between the helix and the terraced hotel.
	f.rod(Vector3(5.34,1.61,-22.),Vector3(7.3,1.61,-20.38),.117,PORCELAIN,8)
	for side in [-1,1]:
		var p = Vector3(side*11.74,SEA,-18.5)
		office(p,1.38,1.81,7.48,"237890",side*.36)
		office(p+X*2.15,1.46,1.41,6.09,"336389",side*.36)
		f.box(p+Vector3(1.,5.6,0),Vector3(3.43,.34,.68), "edb56b")
		f.box(p+Vector3(1.,5.6,.34),Vector3(1.59,.22,.02), "295166")
		for k in 3:
			office(Vector3(side*(9.+k*3.83),SEA,-24.),1.81,1.51,4.7+k*1.17,GLASS[k],.38)
		quay(side)
	gardens()
	# A compass-shaped observation lounge on the far side of the water.
	var p = Vector3(3.43,SEA,-31.2)
	f.rod(p,p+Y*6.93,.18,"e1d9cb",10,false,.076)
	f.rod(p+Y*6.88,p+Y*7.62,.029,BRASS,6)
	for i in 2:
		var deck = p+Y*(5.68+i*.46)
		f.rod(deck,deck+Y*.19,.22,PORCELAIN,18,false,.6-i*.15)
		f.rod(deck+Y*.19,deck+Y*.36,.6-i*.15,"195478",18)
		f.rod(deck+Y*.36,deck+Y*.4,.65-i*.15,BRASS,18)
	save_mesh("res://pearl_towers.res")


func crossing():
	# A curving ivory bow carries the elevated two-track crossing.
	var span = Vector3(1.,0.,-.19)
	var origin = Vector3(0.,-2.09,-14.5)
	for y in [-.09,.035,.11]:
		var deck = origin+Y*y
		f.box(deck,Vector3(42,.084,.61),PORCELAIN if y>0. else STEEL,0.,Y*.18776)
	for side in [-1,1]:
		var curb = origin + Z*side*.315
		f.box(curb+Y*.13,Vector3(42,.032,.041),STEEL,0.,Y*.18776)
		f.box(curb+Y*.017,Vector3(42,.041,.045),BRASS,0.,Y*.18776)
		if !eco:
			for j in range(-37,38):
				f.box(curb+span*.43*j+Y*.179,Vector3(.021,.147,.024),PORCELAIN)
		f.box(curb+Y*.234,Vector3(42,.019,.023),PORCELAIN,0.,Y*.18776)
	for i in range(-5,6):
		var p = origin + span*i*3.35
		f.rod(p-Y*1.25,p,.117,"637387",6,false,.19)
		for side in [-1,1]:
			f.rod(p-Y*.65,p+X*.57*side,.052,PORCELAIN,5)
	for side in [-1,1]:
		var start = origin + Z*.364*side
		var last = start - span*6.82
		for i in range(1,45):
			var t = i/44.
			var x = -6.82 + 10.77*t
			var anchor = start + x*span
			var height = 1.49*sin(t*PI)*(1.77-1.6*t)
			var peak = anchor + Y*height - Z*.102*height*side
			f.rod(last,peak,.054,PORCELAIN,6)
			if i%(4 if eco else 2) == 0 and height > .22:
				f.rod(peak,anchor+Y*.09,.009,"c99046",4)
			last = peak
	save_mesh("res://crossing.res")


func _initialize():
	rng.seed = 870032
	var win = windows()
	if ResourceSaver.save(win,"res://facade.res",ResourceSaver.FLAG_COMPRESS) != OK:
		quit(1)
		return
	var sequence = rng.state
	for lite in [false,true]:
		eco = lite
		rng.state = sequence
		begin()
		districts()
		begin()
		landmarks()
		begin()
		crossing()
	quit(int(failed))
