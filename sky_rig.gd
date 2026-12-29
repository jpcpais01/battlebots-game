extends Node3D
const Y = Vector3.UP
const Z = Vector3.BACK
const Hall = preload("res://hall.gd")
var beam = ImmediateMesh.new()
# One additive batch for both suits and all live wakes. The clip stores
# emitter strength and positions, so pausing or seeking needs no simulation.
const Forge = preload("res://forge.gd")
const Duel = preload("res://sky_duel.gd")
var wings = []
var pods = []
var bolts = []
var engines = []
var frames = []
var trails = []
var vapor
var effects = []
var cinema = 0.


func _init():
	var mesh = MeshInstance3D.new()
	var mat = StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.vertex_color_use_as_albedo = true
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mesh.mesh = beam
	mesh.material_override = mat
	add_child(mesh)


func vertex(point, color):
	beam.surface_set_color(color)
	beam.surface_add_vertex(point)


func strip(a, b, w, col):
	vertex(a - w, col)
	vertex(a + w, col)
	vertex(b + w, col)
	vertex(a - w, col)
	vertex(b + w, col)
	vertex(b - w, col)


func circle(center, axis, r, w, col):
	var right = axis.cross(Y if absf(axis.y) < .82 else Z).normalized()
	var back = axis.cross(right)
	var prev = right
	for i in range(1, 29):
		var angle = TAU * i / 28
		var d = right * cos(angle) + back * sin(angle)
		strip(center + prev * r, center + d * r, (d + prev) * .5 * w, col)
		prev = d


func streak(a, b, camera, width, tint, power):
	var w = (b - a).cross(camera - a).normalized() * width
	var hot = Color(tint.lerp(Color.WHITE, .48), power)
	var edge = Color(tint, .21 * power)
	vertex(a - w, edge)
	vertex(a + w, edge)
	vertex(b, Color(tint, 0.))
	vertex(a - w * .24, hot)
	vertex(a + w * .24, hot)
	vertex(b, Color(tint, 0.))


func fit(actors, focus, detailed):
	vapor = preload("res://sky_cloud.gd").new(detailed)
	add_child(vapor)
	for i in 2:
		var bot = actors[i]
		var accent = Duel.TINT[focus[i]]
		var pack = Forge.new()
		pack.box(Vector3(0,.27,-.294),Vector3(.58,.42,.196),"26313b",.053)
		for j in 2:
			var s = j*2-1
			var pivot = Vector3(s*.23,.41,-.398)
			pack.box(pivot,Vector3(.21,.32,.195),"a4b7c8",.047)
			var wing = Forge.new()
			# A double spar carries the outer vane back to its pivot.
			wing.rod(Z*.12,-Z*.105,.131,"26313b",12)
			wing.rod(-Z*.107,-Z*.127,.084,accent,12,true)
			wing.plate([-.062*s,-.093, .074*s,.116, 1.064*s,.449, .652*s,.092, .19*s,-.129],-.018,.099,"26313b")
			wing.plate([.038*s,.07, .194*s,.203, 1.208*s,.505,.629*s,.157,.22*s,.036],.049,.077,"d8e6e9")
			wing.plate([.188*s,.063,.723*s,.219,.46*s,.02,.17*s,-.103],-.066,.053,"81919f")
			for face in [-1,1]:
				var offset = .129 if face > 0 else -.074
				wing.rod(Vector3(.19*s,.149,offset),Vector3(.88*s,.369,offset),.021,accent,6,true)
				wing.rod(Vector3(.17*s,.063,offset),Vector3(.38*s,.127,offset),.032,"26313b",6)
			if detailed:
				for k in 5:
					var f = .18+.082*k
					var z = .127
					wing.rod(Vector3(s*f,.26*f-.067,z), Vector3(s*(f+.096),.26*f+.038,z),.013,"405468",5)
				wing.plate([.34*s,.0,.63*s,.12,1.04*s,.219,.62*s,-.013],-.14,.052,"506371")
				wing.rod(Vector3(.5*s,.136,-.144),Vector3(1.04*s,.219,-.144),.02,"7ffaff",5,true)
			var fin = wing.finish(bot.chest)
			fin.position = pivot
			wings.append(fin)
			var c = Vector3(.233*s,.094,-.416)
			pack.rod(c-Y*.088,c+Y*.23,.13,"26313b",12,false,.097)
			pack.rod(c-Y*.09,c-Y*.012,.141,"81919f",12,false,.122)
			pack.rod(c-Y*.093,c,.101,"71faff",12,true)
			if detailed:
				for k in 3:
					pack.rod(c+Y*(.022+k*.051),c+Y*(.045+k*.051),.129,"403c39",12)
			var mount = Forge.new()
			mount.box(Vector3.ZERO,Vector3(.249,.203,.47),"26313b",.032)
			mount.box(Y*.062,Vector3(.258,.114,.392),"e1ece9",.025)
			mount.box(Y*.123,Vector3(.064,.012,.331),accent,0.,Vector3.ZERO,1.,true)
			for k in [-1,1]:
				var bore = Z*.228 + Vector3(.059*k,-.012,0)
				mount.rod(bore,bore+Z*.038,.057,"080c12",8)
				mount.rod(bore,bore+Z*.042,.036,"ff9033",8,true)
			var pod = mount.finish(bot.chest)
			pod.position = Vector3(.43*s,.57,-.16)
			pods.append(pod)
			var heel = Forge.new()
			heel.box(Vector3(.099*s,-.307,-.084),Vector3(.108,.32,.172),"26313b",.023,Vector3(.28,0,0))
			for k in 3:
				heel.box(Vector3(.156*s,-.21-.071*k,-.06-.021*k),Vector3(.017,.036,.145),"bc94ff",.006,Vector3(-.26,0,0),1.,true)
			engines.append(heel.finish(bot.limbs[j][4]))
		pack.finish(bot.chest)
		var comet = Forge.new()
		comet.rod(-Z*.21,Z*.12,.079,"26313b",10)
		comet.rod(Z*.12,Z*.235,.078,"ffad53",10,true,.014)
		for k in 4:
			comet.trans = Transform3D(Basis(Z,k*PI*.5),Vector3.ZERO)
			comet.box(Vector3(0,.078,-.084),Vector3(.03,.095,.244),"e1ece9",.008,Vector3(-.26,0,0))
		var core = comet.finish(self)
		core.visible = false
		bolts.append(core)
		var light = Hall.mist(self,Vector3.ZERO,"ff8839ee",1.56,1.56)
		light.visible = false
		trails.append(light)
	for i in 2:
		var twin = bolts[i].duplicate()
		add_child(twin)
		bolts.append(twin)
		var tail = trails[i].duplicate()
		add_child(tail)
		trails.append(tail)
	frames = [Vector4.ZERO, Vector4.ZERO]


func playback(first, second, weight, current, next):
	effects = current
	cinema = maxf(current[1][2],current[2][2])
	cinema = lerpf(cinema,maxf(next[1][2],next[2][2]),weight)
	frames = first.duplicate()
	for i in 2:
		frames[i] = first[i].lerp(second[i],weight)
	for j in range(2,first.size()):
		var bolt = first[j]
		for k in range(2,second.size()):
			if second[k][0] == bolt[0]:
				var trace = bolt[2].duplicate()
				trace.append(trace[-1].lerp(second[k][2][-1],weight))
				frames[j] = [bolt[0],bolt[1],trace]


func show_suits(actors, clock, camera, departing):
	beam.clear_surfaces()
	for i in bolts.size():
		bolts[i].visible = false
		trails[i].visible = false
	vapor.visible = !departing and !effects.is_empty()
	var ambient = vapor.visible and (effects[0] or effects[1][0][0].size() > 1 or effects[2][0][0].size() > 1)
	if vapor.visible:
		vapor.paint(effects,frames,camera,clock)
	var active = !departing and (ambient or frames.size()>2 or frames[0] != Vector4.ZERO or frames[1] != Vector4.ZERO)
	if active:
		beam.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 2:
		var bot = actors[i]
		var f = frames[i] if active else Vector4.ZERO
		var bank = effects[i+1][3] if active else 0.
		var pitch = effects[i+1][2] if active else 0.
		if active and effects[i+1][0][0].size() > 1:
			for path in effects[i+1][0]:
				contrail(path,camera,f.z)
		for j in 2:
			var k = i*2+j
			var side = j*2-1
			var fold = 1.-smoothstep(.24,.83,bot.hips.global_basis.y.normalized().y)
			wings[k].rotation = Vector3(-.34+.57*pitch,side*(.91-.68*f.w+.49*pitch),side*(.62-.94*f.w-.23*f.x)+bank*.55)
			wings[k].scale = Vector3.ONE*(.67+.52*f.w-.48*fold)
			pods[k].visible = bot.limbs[j][0].visible and bot.shields[1].visible
			pods[k].rotation.x = lerpf(-.45,-.04,f.y)
			engines[k].visible = bot.limbs[j][4].visible
			if f.x > 0.:
				var p = bot.chest.to_global(Vector3(side*.233,-.004,-.416))
				var axis = (bot.chest.global_basis.y.normalized()+effects[i+1][1]*.82).normalized()
				var end = p - axis * f.x*(1.92+.19*sin(clock*71.+i))
				end.y = maxf(.012,end.y)
				var width = (end-p).cross(camera-p).normalized()
				var hot = Color(.24,.91,1.,.86*f.x)
				var cold = Color(.06,.53,1.,0.)
				for edge in [-1,1]:
					var prev = p
					var span = width*.096*edge
					for q in 6:
						var u = (q+1)/6.
						var plume = p.lerp(end,u) + width*.024*sin(51.*clock+q)*u
						var flare = width*edge*(.098+.096*sin(PI*u)+.026*sin(71.*clock+q))
						var c = hot.lerp(cold,u)
						vertex(prev,hot.lerp(cold,u-.1667))
						vertex(prev+span,cold)
						vertex(plume+flare,cold)
						vertex(prev,hot.lerp(cold,u-.1667))
						vertex(plume+flare,cold)
						vertex(plume,c)
						prev = plume
						span = flare
				streak(p,p.lerp(end,.64),camera,.099,Color("adfaff"),f.x)
				if f.x > .46 and p.y < 2.45:
					var wash = Vector3(p.x,.032,p.z)
					for a in 6:
						var radial = Vector3(sin(a*1.047),0,cos(a*1.047))
						streak(wash,wash+radial*.89,camera,.15,Color("98efff"),f.x*.42)
			if f.y > 0. and pods[k].visible:
				var p = pods[k].to_global(Z*.28)
				streak(p,p+pods[k].global_basis.z*.38*f.y,camera,.174,Color("ff9422"),f.y)
			if f.z > 0. and engines[k].visible:
				var p = engines[k].to_global(Vector3(0,-.3,-.129))
				var d = bot.global_basis.z - bot.global_basis.x * side*.18
				for n in 3:
					streak(p+Y*.086*n,p+Y*.086*n-d*f.z*(.8+.16*n),camera,.067,Color("ae87ff"),f.z)
	if !active:
		return
	for record in effects[0]:
		blast(record,clock,camera)
	for k in range(2,frames.size()):
		var trace = frames[k][2]
		if trace.size() < 2:
			continue
		var owner = frames[k][1]
		var p = trace[-1]
		var axis = (p-trace[maxi(0,trace.size()-3)]).normalized()
		if axis.length_squared() < .9:
			continue
		var dart = bolts[owner]
		dart.visible = true
		dart.position = p
		dart.basis = Basis.looking_at(axis,Y,true)
		var glow = trails[owner]
		glow.visible = true
		glow.position = p-axis*.21
		streak(glow.position,p-axis*1.24,camera,.18,Color("ff7425"),1.)
		for n in range(1,trace.size()):
			var power = n / float(trace.size())
			var width = (trace[n]-trace[n-1]).cross(camera-trace[n]).normalized()
			var w = .034+.117*(1.-power)
			strip(trace[n-1],trace[n],width*w,Color(1.,.26,.04,.57*power*power))
			strip(trace[n-1],trace[n],width*.021,Color(1.,.84,.46,power*power))
			streak(trace[n],trace[n-1]+Y*.19*(1.-power),camera,.112,Color("ffb380"),.24*power)
	# Even the exact first tick of a projectile can have a zero-length trace.
	strip(Vector3.ZERO,Vector3.ZERO,Vector3.ZERO,Color.TRANSPARENT)
	beam.surface_end()

func contrail(path,camera,blur):
	var last = path.size()-1
	if last < 1:
		return
	var hue = Color("57dcff").lerp(Color("ac74ff"),blur)
	for j in range(1,path.size()):
		var f = float(j)/last
		var w = (path[j]-path[j-1]).cross(camera-path[j]).normalized()
		var opacity = .6*f*minf(1.,last*.18)
		strip(path[j-1],path[j],w*(.016+.056*(1.-f)),Color(hue,opacity))


func blast(record,clock,camera):
	var age = clock-record[0]
	if age < 0. or age > .4 or record[3] == 3:
		return
	var p = record[1]
	var axis = record[2]
	var dust = record[3] == 0
	var fade = 1.-smoothstep(.01,.32,age)
	var t = 1.-exp(-age*9.)
	var heat = Color("7bd9ff") if dust else Color("ff8426")
	var reach = 2.04 if dust else 1.24
	circle(p,axis,.11+t*reach,.042*fade,Color(heat,.81*fade))
	if !dust:
		var d = (camera-p).normalized()
		var right = d.cross(Y).normalized()
		var core = 1.-smoothstep(.025,.175,age)
		streak(p,p+right*(1.86+t),camera,.133,heat,core)
		streak(p,p-right*(1.86+t),camera,.133,heat,core)
	for k in (12 if dust else 20):
		var ph = k*2.39996
		var ray = Vector3(cos(ph),.04 if dust else sin(k*4.13),sin(ph))
		if !dust:
			ray = (ray+axis*.88).normalized()
		var vel = ray*(3.74+1.53*sin(float(k)*1.32))
		var pos = p+vel*t*.36
		if !dust:
			pos.y -= 4.9*age*age
		if pos.y > .012:
			streak(pos,pos-vel*(.041+.042*fade),camera,.027,heat,fade)
