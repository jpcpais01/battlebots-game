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
	var floors = 8 if eco else 16
	var facets = 12 if eco else 18
	for k in floors+1:
		var t = float(k)/floors
		var row = []
		var radius = 1.17 - .36*sin(PI*t) - .21*t
		for j in facets:
			var a = TAU*j/facets
			var d = Z.rotated(Y, a + 3.16*t + .42)
			var crest = .36*cos(a*3.)*pow(t,5.)
			row.append(base + Y*(h*t + crest) + d*radius*(1.+.105*cos(a*3.)))
		if k:
			course(previous,row,"355d88")
			for j in range(0,facets,4 if eco else 3):
				f.rod(previous[j],row[j],.084 if eco or j%6 == 0 else .026,PORCELAIN,4 if eco else 6)
			if k*(2 if eco else 1) in [2,8,14,15,16]:
				rim(row,.033,PORCELAIN if k != 15 else BRASS)
		previous = row
	crown(previous)


# The moon gate is a habitable loop. Cut two banks of suites around a
# circular courtyard, set the glazing back behind the bronze reveals.
func gate(base):
	var center = base + Y*3.48
	var axis = Basis(Y, .37)
	var count = 28 if eco else 64
	var last = []
	for i in count+1:
		var a = TAU*i/count
		var d = Vector3(sin(a),cos(a),0)
		var row = []
		for z in [-.48,.48]:
			for r in [1.01,1.125,1.53,1.64]:
				row.append(center+axis*(d*(r+.09*cos(a)) + Z*z))
		if i:
			for j in [0,4]:
				f.paint("e9be81")
				f.quad(last[j],last[j+1],row[j+1],row[j])
				f.quad(last[j+2],last[j+3],row[j+3],row[j+2])
				# Use world-space floors around the opening.
				pane(last[j+1],last[j+2],row[j+2],row[j+1],last[j+1].x,.38*sin(a),"125a73")
				if i%2==0 and j==4:
					f.rod(row[j],row[j+3],.019,BRASS,4)
			for j in [0,3]:
				pane(last[j],last[j+4],row[j+4],row[j],0.,.96,"41607a")
				f.rod(last[j+4],row[j+4],.037,PORCELAIN,4)
		last = row
	for s in [-1,1]:
		var foot = base + axis*X*s*1.12
		office(foot,.88,1.02,2.77,"296281",.37,false)
		f.rod(foot+axis*Z*.54,foot+axis*Z*.54+Y*2.7,.045,BRASS,5)
	office(base,3.8,1.54,1.15,"244560",.37,false)
	for k in 4:
		f.box(base+Y*(.3+k*.29),Vector3(3.92,.048,1.68),PORCELAIN,0.,Y*.37)


# Continuous rounded balconies step away from the water. Raised planters
# trace the outer lip of each floor, with a second curve for the soffit.
func terraces(base, levels, radius, height, shift):
	for i in levels:
		var t = float(i)/levels
		var p = base + Y*height*i + X*(shift*t + .17*sin(t*4.))
		var w = radius*(1.-.39*t)
		var bottom = []
		var top = []
		var lip = []
		var count = 9 if eco else 22
		for j in count:
			var a = j*TAU/count
			var d = Vector3(cos(a)*w,0,sin(a)*.69)
			bottom.append(p+d*.86)
			top.append(p+d*.86+Y*height)
			lip.append(p+d+Y*height)
		course(bottom,top,"246579")
		crown(lip)
		for j in count:
			var a = lip[j-1]
			var b = lip[j]
			f.paint(PORCELAIN)
			f.quad(a,b,b-Y*.056,a-Y*.056)
			f.paint("634b43")
			f.quad(a-Y*.056,b-Y*.056,top[j]-Y*.09,top[j-1]-Y*.09)
			if !eco and j%2==1:
				f.rod(bottom[j],top[j],.014,BRASS,4)
			if j > 0 and j <= count/2:
				var ledge = .062+.029*sin(j*2.35+i)
				f.paint("204830")
				f.quad(a,b,b+Y*ledge,a+Y*ledge)
				var plants = 1 if eco else 3
				for m in plants:
					var v = j*plants+m
					var r = .067+.028*sin(i*3.41+v*1.35)
					grove(a.lerp(b,m/float(plants)),r,v+i)
				if (j+2*i)%5 == 0:
					grove(a.lerp(b,.5),.124,i+j)
		if i == levels-1:
			f.rod(p+Y*height,p+Y*(height+.17),w*.46,"506e73",16)
			f.rod(p+Y*(height+.17),p+Y*(height+.21),w*.51,BRASS,16)


# Slender fans rising out of a shared low podium. Their blade profiles
# tilt in different directions across the inlet.
func blade(p,h,w,lean,tone):
	var last = []
	var facets = 8 if eco else 16
	var steps = 4 if eco else 8
	for k in steps+1:
		var t = float(k)/steps
		var row = []
		for j in facets:
			var a = TAU*j/facets
			var q = Vector3(cos(a)*w,0,sin(a)*.74).rotated(Y,.69*t)
			var cut = (.76*q.x+.46*q.z)*pow(t,5.)
			row.append(p+q*(1.-.42*t*t)+Vector3(lean*t*t,h*t+cut,0.))
		if k:
			course(last,row,tone)
			for j in range(0,facets,4 if eco else 2):
				f.rod(last[j],row[j],.047 if j%4==0 else .015,PORCELAIN,4)
			if k == steps or (!eco and k in [4,7]):
				rim(row,.035,BRASS)
		last = row
	crown(last)


func districts():
	# Rows follow the river. Keep a low notch for the sun over the inlet.
	for layer in 3:
		var distance = [36.,48.,66.][layer]
		var x = -distance*1.36
		while x < distance*1.4:
			var width = rng.randf_range(.85,2.07) + layer*.21
			var z = -distance + rng.randf_range(-2.,2.)
			var angle = x/(6.2-z)
			var notch = smoothstep(.015,.17,absf(angle+.092))
			var h = rng.randf_range(1.41,4.17) + notch*rng.randf_range(.31,4.56) + layer*.64
			var p = Vector3(x,SEA,z)
			# Leave sky visible through the courtyard of the moon gate.
			h *= lerpf(.37,1.,smoothstep(.032,.077,absf(angle+.304)))
			var yaw = rng.randf_range(-.71,.71)
			var tone = GLASS[rng.randi()%6]
			if h > 5.2 and rng.randf() > .57:
				for k in 4:
					var tier = 1.-k*.178
					office(p+Y*h*k*.25,width*tier,width*tier*.8,h*.25,tone,yaw,false)
				f.rod(p+Y*h,p+Y*(h+1.62),.068,PORCELAIN,5,false,.009)
			else:
				office(p,width,width*.75,h,tone,yaw,false)
			if h < 5.2 and rng.randf() > .56:
				office(p+Y*h,width*.71,width*.52,rng.randf_range(.29,1.32),"496a80",.03,false)
			elif layer == 0 and h < 5.2:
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


# Original leaf clusters. Crossed cutouts preserve gaps and filigree
# branches at the small screen size of the elevated gardens.
func canopy():
	var image = Image.create(256,256,false,Image.FORMAT_RGBA8)
	image.fill(Color(.24,.36,.33,0.))
	for j in 21:
		var angle = j*2.4
		var v = sqrt(j/21.)
		var p = Vector2(128+87*cos(angle)*v,101-52*sin(angle)*v-16*cos(3.*angle))
		var foot = Vector2(127,248)
		var fork = Vector2(128+24*cos(angle)*v,176+12*sin(angle))
		for k in 100:
			var line = foot.lerp(fork,k/40.) if k<40 else fork.lerp(p,(k-40)/60.)
			image.fill_rect(Rect2i(int(line.x),int(line.y),2,3),Color("513829"))
	for j in 67:
		var angle = j*2.4
		var v = sqrt(j/67.)
		var p = Vector2(128+87*cos(angle)*v,101-52*sin(angle)*v-16*cos(3.*angle))
		var tone = rng.randf_range(.62,1.)
		for i in 117:
			var offset = Vector2.RIGHT.rotated(rng.randf()*TAU)*sqrt(rng.randf())*rng.randf_range(13.,35.)
			var spot = p+offset
			var light = clampf((1.13-spot.y*.003-offset.y*.014-offset.x*.012)*tone,.05,1.)
			var col = Color("102c35").lerp(Color("97bc58"),light*light)
			image.fill_rect(Rect2i(int(spot.x),int(spot.y),rng.randi_range(2,6),rng.randi_range(2,5)),col)
	image.generate_mipmaps()
	if ResourceSaver.save(ImageTexture.create_from_image(image),"res://canopy.res",ResourceSaver.FLAG_COMPRESS)!=OK:
		failed = true


func grove(p, r, index):
	var leaves = ["85d4be","f1d980","bdd798","acd5b7","7ad1f3","d1eb94","8cdba8"]
	f.st.set_color(Color(Color(leaves[posmod(index,leaves.size())]),.34))
	for j in (1 if eco or p.z < -27. else 2):
		var span = X.rotated(Y,sin(index*4.7)*.43+1.47*j)*r*1.64
		var points = [p-span,p+span,p+span+Y*r*3.12,p-span+Y*r*3.12]
		var uv = [Vector2(0,1),Vector2.ONE,Vector2(1,0),Vector2.ZERO]
		f.st.set_normal(span.cross(Y).normalized())
		for i in [0,1,2,0,2,3]:
			f.st.set_uv(uv[i])
			f.st.add_vertex(points[i])
		f.vertices+=6
	f.st.set_uv(Vector2.ZERO)


func gardens():
	var base = Vector3(-3.59,SEA,-6.8)
	terraces(base,6,1.65,.53,-.42)
	var roof = base+Y*3.18-X*.55
	for i in 6:
		grove(roof+X*(i-2.5)*.317+Z*(.27*sin(i*2.26)),.19+.108*cos(i*3.7),i*2)
	for side in [-1,1]:
		f.box(roof+X*.59*side+Y*.165-Z*.27,Vector3(.034,.33,.041),BRASS)
	for j in 13:
		f.box(roof+X*(j-6)*.108+Y*.33-Z*.27,Vector3(.052,.026,.55),BRASS)


func pavilion(origin):
	# A folded porcelain canopy, lower at the water's edge. Each petal
	# carries a thin gold standing seam up to the circular skylight.
	var last = []
	var facets = 24 if eco else 48
	for j in 6:
		var t = j/5.
		var row = []
		for i in facets:
			var a = TAU*i/facets
			var shell = .5+.5*cos(a*6.)
			var rise = .49 + .65*t + (.083+.31*t)*shell + .19*cos(a*2.)
			var radius = 1. + .24*sin(a*3.) - .67*t
			var q = origin + Vector3(cos(a)*radius*1.43,rise,sin(a)*radius*.76)
			row.append(q)
		if j:
			f.paint(PORCELAIN if j%2 else "cdd2d8")
			for i in facets:
				f.quad(last[i-1],last[i],row[i],row[i-1])
			for i in range(0,facets,4 if eco else 8):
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


func lift():
	var pad = Vector3(2.03,.18,-5.27)
	var base = Vector3(pad.x,SEA,pad.z)
	office(base,.66,.68,3.35,"184959",0.,false)
	for j in 6:
		f.box(base+Y*(.37+j*.52),Vector3(.694,.017,.716),"b7cfd5")
	for s in [-1,1]:
		f.box(base+Vector3(s*.326,1.675,.345),Vector3(.036,3.35,.052),PORCELAIN)
		f.rod(base+Vector3(s*.326,0.,.35),base+Vector3(s*.326,3.35,.35),.016,BRASS,4)


func landmarks():
	lift()
	sail(Vector3(-4.37,SEA,-19.7),8.36,.824,-1.)
	sail(Vector3(-5.65,SEA,-21.3),6.32,.68,-1.)
	twist(Vector3(5.1,SEA,-22.3),8.94)
	gate(Vector3(-7.59,SEA+.28,-19.46))
	terraces(Vector3(7.23,SEA,-19.8),12,1.53,.47,.81)
	# A glazed footbridge follows the tangent of the helix.
	var start = Vector3(5.41,1.26,-22.)
	var end = Vector3(7.86,1.26,-19.8)
	for s in [-1,1]:
		f.rod(start+Y*.12*s,end+Y*.12*s,.058,PORCELAIN,6)
		f.rod(start+Y*.074*s,end+Y*.074*s,.042,BRASS,6)
	f.rod(start,end,.118,"1d4754",8)
	for side in [-1,1]:
		var p = Vector3(side*12.32,SEA,-19.5)
		f.box(p+Y*.12,Vector3(7.3,.46,6.6),"466570")
		office(p+Z*2.+Y*.23,6.4,1.65,.91,"256175",0,false)
		for j in 3:
			f.box(p+Z*2.+Y*(.56+.31*j),Vector3(6.54,.063,1.76),PORCELAIN)
		f.box(p+Z*2.52+Y*1.25,Vector3(6.51,.086,.51),"2b5741")
		for j in range(0,20,2 if eco else 1):
			grove(p+Z*2.52+X*(j-9.5)*.32+Y*1.22,.148+.065*sin(j*4.),j)
		blade(p,7.23+side*.78,1.46,side*1.17,"22778a")
		blade(p-X*side*1.99,6.2-side*.95,.94,side*.19,"63575e")
		for k in 3:
			office(Vector3(side*(11.7+k*3.64),SEA,-24.),1.81,1.51,4.7+k*1.17,GLASS[k],.38)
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
	canopy()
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
