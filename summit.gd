extends Node3D
# A low rim keeps the whole free camera arc clear. The distant lift
# stations and moving passenger craft give the panorama parallax.
const Forge = preload("res://forge.gd")
const Duel = preload("res://sky_duel.gd")
const EDGE = Duel.RADIUS
const Y = Vector3.UP
var surface = ShaderMaterial.new()
var sky = ShaderMaterial.new()
var dome = MeshInstance3D.new()
var shuttles = []


func _init(fine):
	dome.mesh = BoxMesh.new()
	dome.scale = Vector3.ONE * 320.
	sky.render_priority = -100
	sky.shader = preload("res://summit.gdshader")
	sky.set_shader_parameter("horizon",load("res://summit.jpg"))
	dome.material_override = sky
	dome.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(dome)
	var deck = Forge.new()
	surface.shader = preload("res://flight_deck.gdshader")
	surface.set_shader_parameter("finish_map", preload("res://finish.png"))
	var metal = Forge.new()
	var x = EDGE * .414214
	deck.paint("ffffff")
	for i in 8:
		var rot = Basis(Y, i*PI*.25)
		deck.tri(Vector3(0,-.006,0), rot*Vector3(-x,-.006,EDGE), rot*Vector3(x,-.006,EDGE))
		metal.trans = Transform3D(rot,rot.z*EDGE)
		metal.box(Vector3(0,-.34,.04),Vector3(x*2.,.66,.35),"26313b",.04)
		for j in 7:
			var p = Vector3((j-3)*.95,.016,.026)
			metal.box(p,Vector3(.932,.106,.326),"b2bed1" if j != 3 else "dd6b27",.017)
			metal.box(p+Y*.055,Vector3(.77,.009,.118),"17222c")
			metal.box(p+Y*.061,Vector3(.64,.006,.04),"85edff",0.,Vector3.ZERO,1.,true)
			if fine:
				for side in [-1,1]:
					metal.box(p+Vector3(.321*side,-.037,-.23),Vector3(.07,.021,.15),"192732")
		for side in [-1,1]:
			var p = Vector3(3.21*side,0.,.04)
			metal.box(p,Vector3(.35,.29,.55),"3b4e60",.042)
			metal.box(p+Y*.158,Vector3(.24,.044,.36),"ff8b38",.016,Vector3.ZERO,1.,true)
	deck.finish(self,surface)
	# Outlying research platforms rise from the inversion layer.
	for i in [0,2,5,7,9,12]:
		var rot = Basis(Y,i*.48+.23)
		var pos = rot.z * (37.+float(i%3)*16.)
		pos.y = -4.7 - (i%2)*4.3
		metal.trans = Transform3D(rot,pos)
		metal.rod(-Y*38.,Vector3.ZERO,4.6,"566d80",12,false,2.1)
		for j in 4:
			metal.rod(-Y*(j*.78+.32),-Y*j*.78,3.8-.34*j,"adc5d3",16)
		metal.rod(-Y*.53,Vector3.ZERO,3.56,"344559",24)
		metal.rod(-Y*.37,-Y*.26,3.6,"85f6ff",24,true)
		var cap = Vector3(.9,.62,.35)
		metal.box(cap,Vector3(3.25,1.36,2.4),"e1ece9",.17)
		metal.box(cap+Y*.16,Vector3(3.32,.56,2.52),"224052",.084)
		metal.rod(cap,cap+Y*(5+i%4),.15,"536778",8,false,.058)
		metal.rod(cap+Y*(5+i%4),cap+Y*(5.23+i%4),.084,"ff6039",6,true)
		if fine:
			for j in 6:
				metal.rod(Vector3(-2.,-3.,0),Vector3(-2.,2.+.9*sin(j),j*.51-1.25),.049,"9caebb",6)
			for j in 9:
				metal.box(Vector3(-.45+.32*j,.8,-.928),Vector3(.028,.48,.042),"d8e6e9")
	metal.finish(self)
	var jet = Forge.new()
	jet.rod(Vector3(0,0,-1.46),Vector3(0,0,1.66),.48,"e1ece9",10,false,.23)
	jet.box(Vector3(0,.29,.28),Vector3(.59,.38,1.32),"25435b",.12)
	for side in [-1,1]:
		jet.box(Vector3(side*1.1,0.,-.25),Vector3(2.37,.115,.61),"a4b7c8",.04,Vector3(0,side*.34,side*.13))
		jet.box(Vector3(side*.43,.36,-1.33),Vector3(.11,1.,.64),"c47740",.04,Vector3(-.26,0,-side*.41))
		jet.rod(Vector3(.72*side,0,-1.27),Vector3(.72*side,0,.49),.24,"26313b")
		jet.rod(Vector3(.72*side,0,-1.31),Vector3(.72*side,0,-1.27),.18,"8cfaff",8,true)
	var ship = jet.finish(self)
	shuttles.append(ship)
	if fine:
		for i in 3:
			var copy = ship.duplicate()
			add_child(copy)
			shuttles.append(copy)


func sight(cam, _response, clock, _focus_distance := 6.6):
	dome.position = cam.position
	sky.set_shader_parameter("wind",clock)
	surface.set_shader_parameter("beat",clock)
	for i in shuttles.size():
		var pair = i/2
		var phi = .067*clock + .15*i + 3.48*pair
		var r = 62. + 14.*i
		shuttles[i].position = Vector3(sin(phi)*r,5.8+3.3*sin(phi*4.)-i*.83,-cos(phi)*r)
		shuttles[i].rotation = Vector3(-.14*cos(4.*phi),PI*.5-phi,.23)
