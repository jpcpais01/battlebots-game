extends RefCounted
# Build the whole sloop in one surface. Local X runs aft to forward.
const Forge = preload("res://forge.gd")
const X = Vector3.RIGHT
const Y = Vector3.UP
const Z = Vector3.BACK
const IVORY = "fff4dc"
const SPAR = "253a48"
const WIRE = "c1cbd0"
const TEAK = "bd7940"
# Stations along the sheer line (length, deck height, half beam).
const STATIONS = [
	Vector3(-.72,.15,.113), Vector3(-.59,.143,.161), Vector3(-.38,.139,.194),
	Vector3(-.14,.137,.205), Vector3(.10,.141,.19), Vector3(.31,.151,.152),
	Vector3(.50,.166,.101), Vector3(.66,.181,.045), Vector3(.77,.194,.003)
]
var f = Forge.new()


func build(parent):
	# A negative UV selects hard surfaces. The sails use normalised
	# chord and height coordinates with a separate offset for each cloth.
	f.st.set_uv(Vector2(-1,0))
	hull()
	cabin()
	rigging()
	sail(false)
	sail(true)
	for i in 7:
		var u = i/7.
		var v = (i+1)/7.
		for point in [Vector2(u,0),Vector2(v,0),Vector2(v,1),Vector2(u,0),Vector2(v,1),Vector2(u,1)]:
			f.st.set_uv(Vector2(4.+point.x,point.y))
			f.st.set_normal(Z)
			f.st.add_vertex(Vector3(.043-.255*point.x,1.827-.085*point.y*(1.-.84*point.x),0.))
			f.vertices += 1
	var material = ShaderMaterial.new()
	material.shader = preload("res://sloop.gdshader")
	return f.finish(parent, material)


func hull():
	# At each station build the underwater run, boot stripe, topsides,
	# gold cove line, rub rail and teak deck from the same boundary.
	var last = []
	var colors = ["103141","e6eee8","0c2747","194164","f4b65d","0e2842",IVORY,TEAK]
	for s in STATIONS:
		var ring = []
		for side in [-1,1]:
			var z = s.z*side
			var rows = [
				Vector3(s.x*.81,-.117,z*.46), Vector3(s.x*.927,.015,z*.86),
				Vector3(s.x*.946,.031,z*.90), Vector3(s.x*.987,s.y-.054,z*.987),
				Vector3(s.x,s.y-.039,z), Vector3(s.x,s.y-.031,z),
				Vector3(s.x,s.y-.021,z), Vector3(s.x,s.y,z), Vector3(s.x,s.y,z*.83)
			]
			ring.append(rows)
			if not last.is_empty():
				var prev = last[ring.size()-1]
				for j in colors.size():
					f.paint(colors[j])
					f.quad(prev[j], rows[j], rows[j+1], prev[j+1])
		if not last.is_empty():
			f.paint("d99a58")
			f.quad(last[0][-1],last[1][-1],ring[1][-1],ring[0][-1])
		if s == STATIONS.front() or s == STATIONS.back():
			for j in colors.size():
				f.paint(colors[j])
				f.quad(ring[0][j],ring[1][j],ring[1][j+1],ring[0][j+1])
		last = ring
	# Stainless lifelines curve with the deck, raised pulpit at the bow.
	for side in [-1,1]:
		var aft = Vector3.ZERO
		for s in STATIONS:
			var base = Vector3(s.x,s.y,s.z*.96*side)
			var rail = base+Y*(.095 if s.x>.59 else .073)
			f.rod(base,rail,.0035,WIRE,3)
			if s != STATIONS.front():
				f.rod(aft,rail,.003,WIRE,3)
			aft = rail


func cabin():
	# Sloping coachroof with a wraparound glass band.
	var last = []
	for row in [[.135,-.342,.34,.15,IVORY],[.176,-.335,.292,.143,IVORY],
			[.231,-.298,.177,.121,"12304a"],[.247,-.309,.188,.127,IVORY]]:
		var v = Vector3(row[1],row[0],row[3])
		var w = Vector3(row[2],row[0],row[3]*.71)
		var deck = [v,w,w*Vector3(1,1,-1),v*Vector3(1,1,-1)]
		f.paint(row[4])
		if not last.is_empty():
			for j in 4:
				f.quad(last[j-1],last[j],deck[j],deck[j-1])
		last = deck
	f.quad(last[0],last[1],last[2],last[3])
	for side in [-1,1]:
		for i in 3:
			var x = -.309 + .227*i
			var z = (.144-.067*(x+.309))*side
			f.rod(Vector3(x,.174,z),Vector3(x-.014,.232,z-.019*side),.008,IVORY,4)
		f.box(Vector3(-.487,.157,.104*side),Vector3(.228,.041,.06),IVORY)
		f.rod(Vector3(-.481,.178,.1*side),Vector3(-.481,.207,.1*side),.018,SPAR,6)
	f.box(Vector3(-.168,.252,0),Vector3(.133,.015,.15),"345469")
	f.rod(Vector3(-.584,.14,0),Vector3(-.584,.236,0),.014,WIRE,5)
	# Life buoy on the stern rail.
	var center = Vector3(-.628,.221,.159)
	for i in 16:
		f.rod(center+Y.rotated(Z,i*TAU/16.)*.048,center+Y.rotated(Z,(i+1)*TAU/16.)*.048,
				.012,IVORY if i%4==0 else "ff551d",4)


func rigging():
	var head = Vector3(.06,1.73,0)
	f.rod(Vector3(.06,.211,0),head+Y*.105,.015,SPAR,7,false,.009)
	f.rod(Vector3(.056,.335,0),Vector3(-.65,.388,.043),.016,SPAR,5)
	f.rod(Vector3(-.702,.15,0),head,.0038,WIRE,3)
	f.rod(Vector3(.748,.193,0),head-Y*.175,.0045,WIRE,3)
	f.rod(Vector3(-.17,.348,0),Vector3(.06,.248,0),.005,WIRE,4)
	f.rod(Vector3(-.528,.378,.035),Vector3(-.408,.153,0),.004,TEAK,3)
	for side in [-1,1]:
		var point = Vector3(.06,.925,side*.138)
		f.rod(point,point*Vector3(1,1,0),.007,SPAR,4)
		f.rod(point,Vector3(-.038,.14,.18*side),.0037,WIRE,3)
		f.rod(point,head,.003,WIRE,3)


func cloth(jib, u, v):
	# The jib is tensioned along the forestay. The main has a convex
	# trailing edge, with more draft low down near the boom.
	var width = (1.-v)*(.598 if jib else .652)
	var x = .748-.688*v if jib else .039
	var y = lerpf(.221,1.55,v) if jib else lerpf(.364,1.709,v)
	var foot = .142 if jib else .052
	var twist = -.063 if jib else .053
	if not jib:
		width += .095*sin(v*PI)
	return Vector3(x-u*width,y+u*foot*(1.-v)-.021*sin(PI*u)*(1.-v),
			(1.-v)*(twist*u+.119*sin(PI*u)*(1.-.33*u)))


func sail(jib):
	var cols = 10
	var rows = 12
	f.paint(IVORY)
	var prev = []
	for j in rows+1:
		var row = []
		for i in cols+1:
			var u = float(i)/cols
			var v = float(j)/rows
			row.append([cloth(jib,u,v),Vector2(u+(2. if jib else 0.),v)])
			if i and j:
				var a = prev[i-1]
				var b = prev[i]
				var c = row[i-1]
				var d = row[i]
				for point in ([a,b,c] if j==rows else [a,b,c,b,d,c]):
					f.st.set_uv(point[1])
					f.st.set_normal(Z)
					f.st.add_vertex(point[0])
					f.vertices += 1
		prev = row
