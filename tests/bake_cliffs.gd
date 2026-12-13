extends SceneTree
# Bake the slopes, beaches and palms into one indexed, opaque draw.
const FILE = "res://tests/ridges.bin"
const COLS = 192
const ROWS = 8
# Match tools/bake_ridges.py. UV height is the unskewed elevation
# of this vertex, so adjacent strips agree on the height of a ledge.
const ATLAS = Vector2(2048., 1536.)
const TILE_Y = [0., 512., 1024., 1280.]
const HEADROOM = 1.12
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
		var previous = Vector3.ZERO
		for i in range(0, COLS+1, stride):
			var k = ((tile*(ROWS+1)+j)*(COLS+1)+i)*2
			var u = i/float(COLS)
			var h = heights[k]
			var p = Vector3((u-.5)*width, h*elevation, -radius+width*heights[k+1])
			p.y *= 1.+skew*(u-.5)
			var height = 512. if tile < 2 else 256.
			var texel = Vector2(u*(ATLAS.x-1.), TILE_Y[tile]+(1.-h/HEADROOM)*(height-1.))
			var uv = (texel+Vector2(.5,.5))/ATLAS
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
		var r = size*.019
		for p in [last-Vector3.RIGHT*r, last+Vector3.RIGHT*r, top+Vector3.RIGHT*r, top-Vector3.RIGHT*r]:
			point(axis*p,trunk)
		pair(count-4,count-3,count-2,count-1)
		last = top
	for j in 9:
		var a = j*2.4 + lean
		var d = Vector3(sin(a),0,cos(a))
		var span = size*rng.randf_range(.38,.62)
		var rise = rng.randf_range(.1,.45)
		var col = Color("174333").lerp(Color("618b31"),rng.randf()*.86)
		var prev = tip
		for k in range(1,4):
			var t = k/3.
			var end = tip+(d*t+Vector3.UP*((rise+ .42)*t-.89*t*t))*span
			var edge = Vector3.UP*span*(.079-.018*k)
			for p in [prev-edge,prev+edge,end+edge,end-edge]:
				point(axis*p,col if p.y < prev.y else col.lightened(.053))
			pair(count-4,count-3,count-2,count-1)
			prev = end


func cay(bearing, radius, width, scale):
	var axis = Basis(Vector3.UP, -bearing)
	var row = []
	var previous = Vector3.ZERO
	for i in 193:
		var u = i/192.
		var mass = pow(sin(PI*u) if i<192 else 0.,.61)
		var center = Vector3(width*(u-.5),0.,-radius+width*(.094*sin(u*7.7)+.031*cos(u*3.1)))
		var top = center+Vector3.UP*mass*scale*(.109+.025*sin(u*28.)+.01*rng.randf())
		var canopy = scale*mass*(.205+.113*rng.randf()+.049*sin(u*16.)+.045*cos(u*34.)+.038*sin(u*105.))
		var treeline = top+Vector3.UP*canopy
		var front = center+Vector3.BACK*mass*(.72+sin(u*18.)*.33)
		var last = count
		var green = Color("1c5237").lerp(Color("588a36"), rng.randf())
		if i:
			trace(previous,axis*front)
		previous = axis*front
		point(axis*front,Color("c7efde"))
		point(axis*front.lerp(top,.28),Color("fae3c2"))
		point(axis*top,Color("c7ab7c"))
		point(axis*top,Color("203d30"))
		point(axis*treeline,green,Vector2(.5,-.5))
		point(axis*(treeline+Vector3.UP*(.023+.048*sin(i*1.4)*cos(i*2.7))*mass),green.lerp(Color("98ae4b"),.36),Vector2(.5,-.75))
		if i:
			for j in [0,1,3,4]:
				pair(last+j-6,last+j-5,last+j+1,last+j)
		row.append(top)
	# Clumps of palms with breaks between them, small crowns at the edges.
	for center in [16,49,67,92,113]:
		for i in 4:
			var t = roundi(1.5*center)+rng.randi_range(-10,10)
			palm(axis,row[t],rng.randf_range(.48,1.17)*scale)


func _initialize():
	if heights.size() != 8*(COLS+1)*(ROWS+1):
		push_error("Run tools/bake_ridges.py before baking the headlands")
		quit(1)
		return
	chart.fill(Color(1.,0.,1.))
	rng.seed = 28569
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	# Keep the distant volcanic plugs behind independent, wooded spurs.
	island(0,-.614,39.,25.7,6.99)
	island(1,.404,42.,27.3,6.65)
	island(2,-.567,30.5,17.4,2.52)
	island(3,.413,32.5,20.8,2.72)
	island(1,-.432,66.,32.,6.38,2,-1.51)
	island(0,.813,64.,44.,6.38,2,1.3)
	island(3,1.48,58.,26.,4.51,2,-1.6)
	cay(-.705,21.,8.55,.73)
	cay(.51,23.,9.4,.74)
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
