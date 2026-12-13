extends SceneTree
# Bake the slopes, beaches and palms into one indexed, opaque draw.
const FILE = "res://tests/ridges.bin"
const COLS = 128
const ROWS = 24
var st = SurfaceTool.new()
var count = 0
var heights = FileAccess.get_file_as_bytes(FILE).to_float32_array()
var rng = RandomNumberGenerator.new()


# A polar lookup lets the water follow the same ridges and shallows as the
# mesh with a single filtered sample. R = coast radius, G = crest angle,
# B = distance to that crest. Empty bearings hold the open-water radius.
const WIDTH = 1024
var chart = Image.create(WIDTH,1,false,Image.FORMAT_RGB8)


func trace(a,b):
	var left = (atan2(a.x,-a.z)+1.4)*WIDTH/3.2-.5
	var right = (atan2(b.x,-b.z)+1.4)*WIDTH/3.2-.5
	for i in range(maxi(0,roundi(minf(left,right))),mini(WIDTH-1,roundi(maxf(left,right)))+1):
		var p = a.lerp(b,clampf((i-left)/(right-left),0.,1.) if absf(right-left)>.001 else 0.)
		var d = Vector2(p.x,p.z).length()
		var old = chart.get_pixel(i,0)
		if p.y<.001:
			old.r = minf(old.r,d/90.)
		if p.y/d > old.g*.22:
			old.g = minf(p.y/d/.22,1.)
			old.b = d/90.
		chart.set_pixel(i,0,old)


# Where the nearest coast switches from reef to mountain, interpolating
# its radius directly would leave a bright spoke across the bay. Filter
# the *water colour* along the coast offline, keeping the crest data.
func bake_lagoon():
	var map = Image.create(WIDTH,128,false,Image.FORMAT_RGBA8)
	# Blur discontinuities where one ridge hides a more distant peak.
	var crests = PackedColorArray()
	for x in WIDTH:
		var tint = Color(0,0,0,0)
		for i in range(-19,20):
			tint += chart.get_pixel(clampi(x+i,0,WIDTH-1),0)*(20.-absf(i))
		crests.append(tint/400.)
	for y in 128:
		var depth = (y+.5)*.5
		var reef = PackedFloat32Array()
		reef.resize(WIDTH)
		for x in WIDTH:
			var p = chart.get_pixel(x,0)
			var delta = absf(depth-90.*p.r)
			reef[x] = 1.-smoothstep(.0,4.7,delta)
		for x in WIDTH:
			var entry = crests[x]
			var sum = 0.
			for i in range(-10,11):
				sum += reef[clampi(x+i,0,WIDTH-1)]*(11.-absf(i))
			entry.r = sum/121.
			entry.a = 1.-smoothstep(51.,64.,depth)
			map.set_pixel(x,y,entry)
	return ImageTexture.create_from_image(map)


func point(p, tint, uv = Vector2.ZERO):
	st.set_color(tint)
	st.set_uv(uv)
	st.add_vertex(p)
	count += 1


func pair(a,b,c,d):
	for i in [a,b,c,a,c,d]:
		st.add_index(i)


func island(tile, bearing, radius, width, elevation, stride = 1, skew = 0.):
	var axis = Basis(Vector3.UP, -bearing)
	var pitch = COLS/stride+1
	for j in range(0, ROWS+1, stride):
		var v = j*.935/22. if j <= 22 else (.974 if j==23 else 1.)
		var previous = Vector3.ZERO
		for i in range(0, COLS+1, stride):
			var k = ((tile*(ROWS+1)+j)*(COLS+1)+i)*2
			var u = i/float(COLS)
			var h = heights[k]
			var p = Vector3((u-.5)*width, h*elevation, -radius+width*heights[k+1])
			p.y *= 1.+skew*(u-.5)
			var uv = Vector2((u*1023.+.5)/1024., (tile*512.+v*511.+.5)/1024.)
			if stride > 1:
				p.y *= .78+.21*sin(u*9.+bearing)
			point(axis*p, Color.WHITE, uv)
			if i:
				trace(previous,axis*p)
			previous = axis*p
			if i and j:
				pair(count-2-pitch,count-1-pitch,count-1,count-2)


func palm(axis, base, size):
	var lean = rng.randf_range(-.41,.41)
	var tip = base + Vector3(lean,1.,0)*size
	var trunk = Color("59443a")
	var last = base
	for j in 3:
		var t = (j+1)/3.
		var top = base.lerp(tip,t)+Vector3.RIGHT*size*lean*.26*sin(PI*t)
		var r = size*.028
		for p in [last-Vector3.RIGHT*r, last+Vector3.RIGHT*r, top+Vector3.RIGHT*r, top-Vector3.RIGHT*r]:
			point(axis*p,trunk)
		pair(count-4,count-3,count-2,count-1)
		last = top
	for j in 8:
		var a = j*2.4
		var d = Vector3(sin(a),0,cos(a))
		var span = size*rng.randf_range(.31,.52)
		var rise = rng.randf_range(.1,.45)
		var crown = tip+(d*.47+Vector3.UP*rise)*span
		var col = Color("123934").lerp(Color("437532"), rng.randf()*.84)
		var edge = Vector3.UP*span*.092
		var end = tip+(d+Vector3.UP*(rise-.36))*span
		for p in [tip, crown+edge, end, crown-edge]:
			point(axis*p,col)
		st.add_index(count-4)
		st.add_index(count-3)
		st.add_index(count-1)
		st.add_index(count-3)
		st.add_index(count-2)
		st.add_index(count-1)
		if j%2==0:
			var leaflet = crown.lerp(end,.48)-edge*1.41
			point(axis*leaflet,col.darkened(.13))
			st.add_index(count-1)
			st.add_index(count-2)
			st.add_index(count-3)


func cay(bearing, radius, width, scale):
	var axis = Basis(Vector3.UP, -bearing)
	var row = []
	var previous = Vector3.ZERO
	for i in 65:
		var u = i/64.
		var mass = pow(sin(PI*u) if i<64 else 0.,.61)
		var center = Vector3(width*(u-.5),0.,-radius+width*(.094*sin(u*7.7)+.031*cos(u*3.1)))
		var top = center+Vector3.UP*mass*scale*.136
		var canopy = scale*mass*(.157+.153*rng.randf()+.076*sin(u*16.)+.037*cos(u*34.))
		var treeline = top+Vector3.UP*canopy
		var front = center+Vector3.BACK*mass*(.72+sin(u*18.)*.33)
		var last = count
		var green = Color("123e29").lerp(Color("6f9028"), rng.randf())
		if i:
			trace(previous,axis*front)
		previous = axis*front
		point(axis*front,Color("c7efde"))
		point(axis*front.lerp(top,.28),Color("fff3db"))
		point(axis*top,Color("edcc8f"))
		point(axis*top,Color("163c32"))
		point(axis*treeline,green)
		point(axis*(treeline+Vector3.UP*(.023+.048*sin(i*1.4)*cos(i*2.7))*mass),green.lightened(.13))
		if i:
			for j in [0,1,3,4]:
				pair(last+j-6,last+j-5,last+j+1,last+j)
		row.append(top)
	# Clumps of palms with breaks between them, small crowns at the edges.
	for center in [13,26,34,52]:
		for i in 5:
			var t = center+rng.randi_range(-5,5)
			palm(axis,row[t],rng.randf_range(.44,.94)*scale)


func _initialize():
	if heights.size() != 4*(COLS+1)*(ROWS+1):
		push_error("Run tools/bake_ridges.py before baking the headlands")
		quit(1)
		return
	chart.fill(Color(1.,0.,1.))
	rng.seed = 28569
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	island(0,-.608,35.,21.1,5.34)
	island(1,.405,38.,23.9,5.24)
	island(1,-.432,66.,32.,5.98,4,-1.51)
	island(0,.813,64.,44.,6.38,4,1.3)
	island(1,1.48,58.,26.,4.51,4,-1.6)
	cay(-.685,21.,9.2,.82)
	cay(.487,23.,10.1,.82)
	cay(1.09,26.,6.8,.62)
	var mesh = st.commit()
	if mesh.get_surface_count() != 1 or mesh.surface_get_array_len(0) != count:
		quit(1)
		return
	var err = ResourceSaver.save(mesh,"res://headlands.res",ResourceSaver.FLAG_COMPRESS)
	print(count," vertices, ",mesh.surface_get_array_index_len(0)/3," triangles")
	if err == OK:
		err = ResourceSaver.save(bake_lagoon(),"res://reef.res",ResourceSaver.FLAG_COMPRESS)
	if err == OK:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(FILE))
	quit(int(err))
