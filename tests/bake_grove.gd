extends SceneTree
# Original, indexed grove for the two detail settings. UVs follow each blade,
# trunk and petal. Vertex alpha selects the surface response in grove.gdshader.
const X = Vector3.RIGHT
const Y = Vector3.UP
const Z = Vector3.BACK
var rng = RandomNumberGenerator.new()
var st = SurfaceTool.new()
var count = 0
var full = true


func point(p, n, x, y, col, kind):
	st.set_uv(Vector2(x,y))
	st.set_normal(n.normalized())
	st.set_color(Color(col,kind))
	st.add_vertex(p)
	count += 1


func quad(i, pitch):
	for k in [i-pitch-1,i-1,i,i-pitch-1,i,i-pitch]:
		st.add_index(k)


func stalk(a, b, r, end, tint, kind, sides = 5):
	var axis = (b-a).normalized()
	var across = axis.cross(Z if absf(axis.z)<.87 else X).normalized()
	for j in 2:
		for i in sides+1:
			var u = i/float(sides)
			var n = across.rotated(axis,TAU*u)
			point((a+n*r) if !j else (b+n*end), n, u, j, Color(tint),kind)
			if i and j:
				quad(count-1,sides+1)


func palm(base, height, lean, seed_value):
	rng.seed = seed_value
	var loops = 35 if full else 17
	var sides = 14 if full else 9
	var top = base
	for j in loops+1:
		var t = j/float(loops)
		top = base+Vector3(lean*t*(1.71-.71*t),height*t,.14*sin(PI*t))
		var r = height*(.021+.025*pow(1.-t,5.)+.007*smoothstep(.86,1.,t))
		var axis = Vector3(lean*(1.71-1.42*t),height,.14*PI*cos(t*PI)).normalized()
		var right = axis.cross(Z).normalized()
		for i in sides+1:
			var u = i/float(sides)
			var n = right.rotated(axis,TAU*u)
			point(top+n*r*(1.+.037*sin(j*4.+u*TAU)),n,u,t,Color("947158"),.1)
			if i and j:
				quad(count-1,sides+1)
	# Drooping old fans below, nearly upright younger fans inside.
	for i in 15:
		var angle = 2.4*i + seed_value*.015
		var dir = Z.rotated(Y,angle)
		var side = dir.cross(Y)
		var length = height*rng.randf_range(.53,.71)
		var lift = .59+.059*i
		if seed_value == 304 and dir.x < -.52:
			lift += .138
		var sag = rng.randf_range(.91,1.125)
		var curl = rng.randf_range(-.18,.18)
		var sway = rng.randf_range(-.26,.26)
		var tint = Color(["478535","72a938","36743a","8db73a","4e982e"][i%5])
		var last = top
		var steps = 37 if full else 22
		for j in steps:
			var t = (j+1.)/steps
			var tip = top+length*(dir*(t-.135*t*t)+Y*(lift*t-sag*t*t)+side*curl*t*t)
			var vein = side*length*(.008-.006*t)
			for s in [-1,1]:
				point(last+vein*s,Y,s,t,Color("a3ae4c"),.57)
				point(tip+vein*s,Y,s,t,Color("b8bf5a"),.57)
			quad(count-1,2)
			var width = length*(.026+.162*pow(maxf(0.,sin(PI*t)),.69))
			for s in [-1,1]:
				# Preserve a few natural gaps and torn, shorter leaflets.
				var span = width*rng.randf_range(.83,1.16)
				if rng.randf()<.063:
					span *= .46
				var offset = span*(side*s+dir*(.25+.83*t)-Y*(.63+sway*s+.35*t))
				var end = last.lerp(tip,.57)+offset
				var tangent = (tip-last).normalized()
				var normal = tangent.cross(offset).normalized()*s
				if normal.y<0.: normal = -normal
				var tone = tint.lerp(Color("a7b84b"),rng.randf_range(.0,.19))
				for k in 2:
					for edge in [-1,1]:
						var p = last.lerp(tip,.51+edge*(.57-k*.17))
						p += offset*.56*k+Y*(.11*span*k)
						point(p,normal+Y*(.54-k*.42)+tangent*edge*.22,edge,k*.56,tone,.6)
				quad(count-1,2)
				point(end,normal-Y*.11,0.,1.,tone,.6)
				for k in [3,2,1]:
					st.add_index(count-k)
			last = tip
	# Leaf scars under the crown, then nuts of different ages.
	for i in 10:
		var dir = Z.rotated(Y,i*2.4)
		stalk(top-Y*.122, top+dir*.112+Y*.021,.049,.027,"80703c",.22)
	for i in 7:
		var center = top+Z.rotated(Y,i*2.4)*.117-Y*(.044+.022*(i%3))
		var axis = (center-top).normalized()
		var col = ["ab862c","77652b","69752d"][i%3]
		stalk(center-axis*.089,center-axis*.018,.028,.072,col,.22,8)
		stalk(center-axis*.018,center+axis*.05,.072,.061,col,.22,8)
		stalk(center+axis*.05,center+axis*.093,.061,.002,col,.22,8)


func broadleaf(p, dir, span, reach, height, arch, tone):
	var side = dir.cross(Y)
	var steps = 8 if full else 5
	var curl = rng.randf_range(-.4,.4)
	var twist = rng.randf_range(-.55,.55)
	for k in steps+1:
		var t = k/float(steps)
		var depth = reach*t*(.46+.54*t)
		var rib = p+dir*depth+Y*(height*t+arch*sin(PI*t))+side*curl*depth*t
		var tangent = dir*reach*(.46+1.08*t)+Y*(height+arch*PI*cos(PI*t))+side*curl*depth*2.
		var width = span*pow(maxf(.0001,sin(PI*pow(t,1.35))),.76)
		var n = side.cross(tangent).normalized()
		var cross_axis = side.rotated(tangent.normalized(),twist*t)
		for j in range(-1,2):
			var lip = width*(.33+.073*sin(k*2.+j))
			var at = rib+j*width*cross_axis-n*lip*abs(j)
			point(at,n+cross_axis*j*.42,j,t,tone,.46)
			if k and j>-1:
				quad(count-1,3)


func blossom(p, face, size, angle, pale):
	var right = Y.cross(face).normalized()
	var rings = 5 if full else 4
	var across = 6 if full else 4
	for i in 5:
		var dir = right.rotated(face,angle+i*TAU/5.)
		var side = face.cross(dir)
		var depth = rng.randf_range(.32,.54)
		var shade = Color("fff7db" if pale else ["fb4525","ff5539","f63735"][i%3])
		for j in rings+1:
			var t = j/float(rings)
			var spread = .54*pow(maxf(.0001,sin(PI*t*.84)),.78)
			for k in across+1:
				var u = 2.*k/across-1.
				var edge = 1.-.24*u*u*t+.036*sin(8.*u+i)*t*t
				var z = depth*sin(t*2.24)+.14*u*t+.1*u*u*t + .036*cos(9.*u+i)*t*t
				var at = dir*t*edge+side*(spread*u+.16*t*t)+face*z
				var n = face-dir*(2.24*depth*cos(t*2.24))-side*(.24+.32*u)
				point(p+size*at,n,u,t,shade,.81 if pale else .73)
				if k and j:
					quad(count-1,across+1)
	if pale: return
	var tip = p+face*size*.84+Y*size*.12
	stalk(p,tip,.004,.0028,"ffa722",.94)
	for i in 7:
		var n = right.rotated(face,i*2.4)
		var end = tip+n*.009-face*.005*(i%4)
		stalk(end-n*.006,end+n*.004,.004,.003,"ffdb4b",.94,4)


func grove(detail):
	full = detail
	count = 0
	st = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	palm(Vector3(2.31,-.1,-.44),2.48,-.48,304)
	palm(Vector3(-3.31,-.1,-1.76),2.72,.4,98)
	palm(Vector3(4.05,-.08,-.96),2.75,.78,522)
	# Group plants at the edges of the camera path, leaving the phone,
	# chair and the opening between the headlands clear.
	for side in [-1,1]:
		for i in 12:
			rng.seed = 1920+i*13+side
			var root_pos = Vector3(side*rng.randf_range(1.93,2.77),.006,rng.randf_range(-.99,1.46))
			for j in (10 if full else 7):
				var dir = Z.rotated(Y,j*2.4+i)
				var tint = Color(["24643a","4b8429","698c23","145d42","377936"][rng.randi_range(0,4)])
				var broad = i%3>0
				broadleaf(root_pos,dir,rng.randf_range(.069,.136) if broad else .032,
					rng.randf_range(.22,.67),rng.randf_range(.21,.6),rng.randf_range(.11,.29),tint)
		# A low fringe hides the bases of the taller plants. Radial
		# growth leaves gaps in the sand, avoiding a continuous hedge.
		for i in 12:
			rng.seed = 3982+i*41+side
			var foot = Vector3(side*(1.89+.19*sin(i*3.1)),.013,-.67+i*.193)
			for k in (6 if full else 4):
				var dir = Z.rotated(Y,2.4*k+i)
				broadleaf(foot,dir,rng.randf_range(.036,.073),rng.randf_range(.19,.35),
					rng.randf_range(.054,.26),.086,Color(["315926","49882a","46783f"][k%3]))
		var anchors = [
			Vector3(1.88,.59,.16),Vector3(2.05,.46,.54),Vector3(2.44,.68,-.46),
			Vector3(1.97,.41,1.36),Vector3(2.56,.5,-.05),Vector3(2.67,.43,1.38)]
		for i in anchors.size():
			rng.seed = 442+i*25+side
			var pos = anchors[i]*Vector3(side,1,1)
			if side>0: pos += Vector3(-.205,.023,-.15)
			var base = Vector3(pos.x+side*.21,.014,pos.z-.16)
			stalk(base,pos,.009,.005,"448136",.23)
			var pale = (i+int(side>0))%2==1
			var size = .069 if pale else .111
			for j in (4 if pale else 2):
				var at = pos
				if j:
					var d = j*2.4+i*1.38
					at += Vector3(sin(d)*.138,cos(d)*.117,.038*j)
					stalk(pos,at,.004,.002,"548132",.23)
				var face = Vector3(-.36*side+rng.randf_range(-.54,.54),rng.randf_range(.1,.78),1.).normalized()
				blossom(at,face,size*rng.randf_range(.77,1.12),rng.randf_range(0.,TAU),pale)
	var mesh = st.commit()
	print("Full " if full else "Eco ",count," vertices, ",mesh.surface_get_array_index_len(0)/3," triangles")
	return ResourceSaver.save(mesh,"res://grove.res" if full else "res://grove_eco.res",ResourceSaver.FLAG_COMPRESS)


func _initialize():
	if grove(true)!=OK or grove(false)!=OK:
		quit(1)
		return
	quit()
