extends "res://hall.gd"

const IDS = ["", "praca", "tokyo", "bhutan"]
const NAMES = ["Grand Arena", "Praça do Sol", "Tokyo Bay", "Tiger Ridge"]
const REGIONS = ["INDOOR", "PORTUGAL", "JAPAN", "BHUTAN"]
const INKS = ["ff853e", "ffbc61", "53e7fd", "f7cc85"]
var architecture = ShaderMaterial.new()
var horizon = ShaderMaterial.new()
var dome = MeshInstance3D.new()
var wings = []
var trains = []
var footing


func build(index, detailed):
	location_id = index
	footing = preload("res://venues/footing.gd").new(index,detailed)
	add_child(footing)
	seed_rng.seed = 925 + index
	var city = IDS[index]
	var data = load("res://venues/" + city + (".res" if detailed else "_eco.res"))
	architecture.shader = preload("res://venues/architecture.gdshader")
	surface = ShaderMaterial.new()
	surface.shader = preload("res://venues/surface.gdshader")
	surface.set_shader_parameter("relief",preload("res://venues/relief.jpg"))
	var sun = load("res://venues/" + city + "_sun.res") if index != 2 else null
	for shader in [surface, architecture]:
		shader.set_shader_parameter("place", index)
		shader.set_shader_parameter("shadow_map", sun)
		shader.set_shader_parameter("finish_map", preload("res://finish.png"))
	if index != 2:
		architecture.set_shader_parameter("grove",load("res://venues/grove.res"))
	if index == 2:
		architecture.set_shader_parameter("windows",load("res://facade.res"))
		architecture.set_shader_parameter("waterfront",load("res://venues/harbour.res"))
		make_train()
	for i in 9:
		var key = "sector_" + str(i)
		if !data.has_meta(key):
			continue
		var m = MeshInstance3D.new()
		m.mesh = data.get_meta(key)
		m.material_override = architecture
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(m)
		wings.append(m)
	horizon.shader = preload("res://venues/horizon.gdshader")
	horizon.set_shader_parameter("place", index)
	horizon.set_shader_parameter("clouds", preload("res://weather.png"))
	if index == 3:
		architecture.set_shader_parameter("pine",load("res://venues/pine.res"))
		horizon.set_shader_parameter("ridge",load("res://venues/himalaya.jpg"))
	dome.mesh = BoxMesh.new()
	dome.scale = Vector3.ONE*500.
	dome.material_override = horizon
	dome.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(dome)
	haze_mat = ShaderMaterial.new()
	haze_mat.shader = preload("res://beam.gdshader")
	var metal = ShaderMaterial.new()
	metal.shader = preload("res://cage.gdshader")
	metal.set_shader_parameter("venue", true)
	metal.set_shader_parameter("place",index)
	metal.set_shader_parameter("relief",preload("res://venues/relief.jpg"))
	var deck_mesh = Forge.new()
	deck_mesh.paint("ffffff")
	var rows = []
	var apron = [0., 26., 9.2, 12.][index]
	for j in [0,5,3,3][index]:
		if !detailed and j%2:
			continue
		var radius = 7.07 + j*.627
		rows.append(Vector3(radius, .33+.254*j, int((.82843*radius-.77)/.442)))
	for i in 8:
		var turn = Basis(Vector3.UP, PI*.25*i)
		deck_mesh.tri(Vector3(0,-.006,0),turn*Vector3(.414214*apron,-.006,apron),turn*Vector3(-.414214*apron,-.006,apron))
		bank(i,turn,metal,detailed,rows)
	deck_mesh.finish(self,surface)
	seat_crowd(rows, detailed)
	people.set_shader_parameter("place",index)
	return self


func bank(side, turn, metal, detailed, rows):
	var f = Forge.new()
	var glow = Forge.new()
	f.trans = Transform3D(turn,turn.z*RADIUS)
	glow.trans = f.trans
	var neon = location_id == 2
	var plaza = location_id == 1
	var trim = ["","ffdc94","41e4ff" if side%2 else "fb587d","edaf4b"][location_id]
	var frame = ["","862519","12243a","4e3023"][location_id]
	var span = HALF*2.
	var wall = .68 if plaza else .36
	# The rail sections disappear individually on reverse camera moves.
	f.box(Vector3(0,wall*.5,.087),Vector3(span+.09,wall,.174),frame,.024)
	for y in [.083,wall-.075]:
		f.box(Vector3(0,y,-.012),Vector3(span,.024,.021),trim,0,Vector3.ZERO,1,true)
	if !plaza:
		for y in [.59,.83]:
			f.box(Vector3(0,y,.034),Vector3(span+.046,.05,.068),frame)
		f.box(Vector3(0,.866,.033),Vector3(span,.02,.081),trim,0,Vector3.ZERO,1,true)
	for j in range(-2,2):
		var x = HALF*j*.5
		f.box(Vector3(x,.46,.046),Vector3(.114,.94,.18),frame,.009)
		f.box(Vector3(x,.927,.046),Vector3(.157,.071,.21),trim,.009)
		if plaza:
			for h in [.184,.498]:
				f.box(Vector3(x+.63,h,-.013),Vector3(1.122,.011,.012),"481917")
			for s in [-1,1]:
				f.box(Vector3(x+s*.092,.38,-.019),Vector3(.046,.511,.047),"39191a")
				f.box(Vector3(x+s*.092,.384,-.048),Vector3(.013,.476,.016),"d8a968")
		elif !neon:
			for k in range(-1,2):
				f.box(Vector3(x+.628+k*.292,.48,.009),Vector3(.052,.227,.054),trim)
			f.box(Vector3(x,.812,-.035),Vector3(.137,.099,.063),"ab5429")
		else:
			for k in 6:
				f.box(Vector3(x+.128+k*.046,.258,-.029),Vector3(.019,.084,.013),trim,0.,Vector3(0,0,-.39),1.,true)
		if detailed:
			for h in [.14,.59,.79]:
				f.rod(Vector3(x,h,-.052),Vector3(x,h,-.071),.021,trim,6)
		if neon:
			f.box(Vector3(x,.59,-.055),Vector3(.043,.58,.019),trim,0,Vector3.ZERO,1,true)
			halo(glow,Vector3(x,.63,-.079),Vector2(.94,1.43),trim,11.)
		elif !plaza:
			for s in [-1,1]:
				f.box(Vector3(x+.63,.59,.031),Vector3(.064,.55,.067),frame,0.,Vector3(0,0,s*.97))
	# Cap the apron and tie the steps to the ground. Keep the entrances open.
	if !neon or side%2:
		var riser = "532524" if plaza else "161e2c" if neon else "321e1c"
		var top = rows.back()
		var end = top.x-RADIUS+.33
		f.box(Vector3(0,top.y*.5,end),Vector3(top.x*.83,top.y+.55,.16),riser)
		f.box(Vector3(0,top.y+.29,end),Vector3(top.x*.83,.067,.19),trim)
		for row in rows:
			var width = row.x*.82843
			f.box(Vector3(0,row.y*.5-.088,row.x-RADIUS),Vector3(width,row.y+.146,.624 if detailed else 1.24),
				"64332a" if plaza else "242532" if neon else "503426")
			f.box(Vector3(0,row.y-.032,row.x-RADIUS-.29),Vector3(width,.049,.107),"998779" if !neon else "434d69")
			for sign_pos in [-1,1]:
				var x = (width*.5-.165)*sign_pos
				var z = row.x-RADIUS
				f.box(Vector3(x,row.y+.032,z),Vector3(.32,.107,.52),riser)
				f.box(Vector3(x,row.y+.072,z-.27),Vector3(.304,.027,.039),trim,0.,Vector3.ZERO,1.,true)
				f.box(Vector3(x,row.y+.376,z+.12),Vector3(.046,.729,.052),frame)
				f.box(Vector3(x,row.y+.74,z+.12),Vector3(.08,.069,.089),trim)
		for s in [-1,1]:
			var a = Vector3(s*(rows[0].x*.4142-.164),rows[0].y+.73,rows[0].x-RADIUS+.12)
			var b = Vector3(s*(top.x*.4142-.164),top.y+.73,top.x-RADIUS+.12)
			f.rod(a,b,.032,trim,6)
			f.rod(a-Vector3.UP*.326,b-Vector3.UP*.326,.019,frame,5)
	if neon:
		halo(glow,Vector3(0,.876,.02),Vector2(span,.49),trim,9.)
		halo(glow,Vector3(0,.29,-.026),Vector2(span,.32),trim,9.)
		for s in [-1,1]:
			var loc = Vector3(s*2.08,1.21,.35)
			f.box(loc,Vector3(.32,.23,.26),"0a111c")
			f.box(loc-Vector3.BACK*.14,Vector3(.287,.127,.03),"d6f5ff",0.,Vector3.ZERO,1,true)
			halo(glow,loc-Vector3.BACK*.19,Vector2(1.86,.97),"96e5ff",7.)
	if !neon:
		# Individual lamps follow the catenary of the suspended festival cables.
		if plaza and side%2==0:
			for j in range(-14,15):
				var x = j*.819
				var y = 4.73+.94*pow(x/12.,2.)
				halo(glow,Vector3(x,y,10.896-RADIUS),Vector2(.78,.74),"ffbe6c",7.)
	else:
		for x in [-7.3,7.3]:
			halo(glow,Vector3(x,6.21,13.55-RADIUS),Vector2(4.8,2.3),"78c5ff",7.)
		if side%2:
			halo(glow,Vector3(0,6.14,13.58-RADIUS),Vector2(15.,2.4),"539afe",9.)
		if side==2:
			for j in 32:
				var a = j*PI/16.
				var p = Vector3(4.+11.31*cos(a),12.+11.31*sin(a),42.9-RADIUS)
				halo(glow,p,Vector2(3.1,3.1),"5bceff" if j%2 else "fb7491",7.)
		if side%2==0:
			for j in range(-10,11):
				halo(glow,Vector3(j*10.,5.56,57.59-RADIUS),Vector2(4.86,3.86),"ffd492",7.)
	var section = f.finish(self,metal)
	fence.append(section)
	if glow.vertices:
		glow.finish(section,haze_mat)
	var sign = Label3D.new()
	sign.font = preload("res://pitlane.ttf")
	sign.position = turn * Vector3(0,wall*.5,RADIUS-.05)
	sign.rotation.y = side*PI*.25+PI
	sign.font_size = 48
	sign.pixel_size = .00295 if plaza else .00241
	sign.outline_size = 0
	section.add_child(sign)
	banners.append(sign)


func set_event(label, color):
	super.set_event(label, color)
	footing.reset()
	for i in banners.size():
		if i%2:
			banners[i].text = NAMES[location_id].to_upper().replace("Ç","C") + "      " + REGIONS[location_id]
			banners[i].modulate = Color(INKS[location_id])


func make_train():
	var rail = Forge.new()
	for i in 6:
		var x = (i-2.5)*7.57
		rail.box(Vector3(x,0,0),Vector3(7.43,1.38,1.79),"6f879c",.156)
		rail.box(Vector3(x,.01,0),Vector3(7.49,.31,1.81),"178295")
		for j in 8:
			rail.box(Vector3(x+.837*(j-3.5),.18,0),Vector3(.679,.45,1.83),
				"ffdda2" if (j+3*i)%4 else "b7ced2",0.,Vector3.ZERO,1.,true)
	rail.box(Vector3(22.64,-.11,0),Vector3(.14,.28,1.83),"fffdda",0.,Vector3.ZERO,1.,true)
	var first = rail.finish(self,mat)
	var other = first.duplicate()
	add_child(other)
	trains = [first,other]


func sight(cam,cheer,clock=0.,focus_distance:=6.6):
	super.sight(cam,cheer,clock,focus_distance)
	footing.present(clock)
	dome.position = cam.position
	for material in [architecture,horizon]:
		material.set_shader_parameter("clock",clock)
	for i in 8:
		var radial = Vector3(sin(PI*.25*i),0.,cos(PI*.25*i))
		wings[i].visible = cam.global_basis.z.dot(radial) < .57
	# A foreground camera cut removes the seats with the fence. Their
	# two halves share the same visibility, including on the crane shot.
	for i in terraces.size():
		if terraces[i] and !fence[((i+1)>>1)%8].visible:
			terraces[i].hide()
	for i in trains.size():
		var s = 1 if !i else -1
		trains[i].position = Vector3(s*(fposmod(clock*6.92+91.+i*133.,253.)-126.),4.19,s*-60.)
		trains[i].rotation.y = PI*i
