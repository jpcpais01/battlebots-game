extends Node3D
# A broadcast-only sequence. Never move the simulation's feet, consume its
# random streams or write a ceremonial pose to an impact replay.
const Rig = preload("res://rig.gd")
const Spec = preload("res://spec.gd")
const Forge = preload("res://forge.gd")
const DURATION = 8.32
const CUT = 2.12
const WIDE = 4.24
const TOUCH = 6.56
const START = 7.42
const MARK = 3.32
const MEET = 1.035
const TINT = ["29caff","ff632a"]
var time := 0.
var lengths = []
var portals = []
var jets = []
var score


func prepare(b):
	for i in 2:
		# Measure the actual forward face, including the extended knuckle
		# caps. The combat spheres are deliberately less detailed.
		var mesh = b.bots[i].knuckles[i]
		lengths.append(mesh.get_aabb().end.z)
		build_gate(b.venue, i, b.fine)
	score = AudioStreamPlayer.new()
	score.bus = b.sound.MIX
	score.stream = preload("res://procession.wav")
	score.volume_db = -6.
	add_child(score)


# Continuous root, discrete world-space footholds. The blue corner pauses
# on the inside mark while the reverse shot introduces the orange corner.
static func stride(i, t):
	var start = .24 if i == 0 else CUT - .10
	var end = 2.99 if i == 0 else WIDE
	if t < WIDE:
		return 6.*clampf((t-start)/(end-start),0.,1.)
	if t < 6.04:
		return 6.+4.*clampf((t-WIDE)/1.8,0.,1.)
	return 10.+2.*smoothstep(7.01,8.16,t)


static func radius_at(x):
	if x < 6.:
		return lerpf(START, MARK, x/6.)
	if x < 10.:
		return lerpf(MARK, MEET, (x-6.)*.25)
	return lerpf(MEET,1.75,(x-10.)*.5)


static func tread(n, a):
	if n == 11:
		return 1.75-a.pose[14].z*a.height
	if n == 12:
		return 1.75-a.pose[6].z*a.height
	return radius_at(n+.5 if n != 10 else 10.) - (.245*a.height if n == 10 else 0.)


func pose(frame, a, i, level):
	var s = 2*i-1
	var x = stride(i,time)
	var radius = radius_at(x)
	frame[0] = Vector3(s*radius,0,0)
	var base = frame[2]
	var p = base.duplicate()
	frame[2] = p
	var u = fmod(x,1.)
	var swing = sin(PI*u)
	var wave = sin(PI*x)
	var ready = smoothstep(5.1,6.12,time)
	var retreat = smoothstep(7.03,8.28,time)
	var reach = smoothstep(6.09,TOUCH,time)*(1.-smoothstep(6.75,7.17,time))
	var recoil = sin(PI*smoothstep(TOUCH,6.78,time))
	var hero = time-i*CUT
	var salute = smoothstep(.5,1.22,hero)*(1.-smoothstep(1.47,2.1,hero))
	var breath = sin(time*4.8+i*1.6)
	var height = .595*Spec.leg_scale[a.kit[5]]*1.84
	var hip_y = height-.045+.049*swing+.012*breath-.052*reach
	var roll = .047*wave
	var pelvis = Transform3D(Basis.from_euler(Vector3(.047,-.093*cos(PI*x),roll)),Vector3(-.055*wave,hip_y,.045*reach))
	p.hip = pelvis.interpolate_with(base.hip,retreat)
	var turn = .174*cos(PI*x)-s*(.24*reach+.19*salute)
	p.chest.basis = Basis.from_euler(Vector3(.062+.1*ready+.065*reach,turn,-roll)).slerp(base.chest.basis,retreat)
	var nod = .27 if a.kit[1] in [1,2,Spec.SABLE] else -.17
	p.head.basis = Basis.from_euler(Vector3(.04+.14*reach+nod*salute,-turn*.77-s*.34*salute,-roll*.43)).slerp(base.head.basis,retreat)
	p.twist = lerpf(turn*.36,base.twist,retreat)
	var torso = p.hip*p.chest
	for j in 2:
		var k = 8*j
		var side = 2*j-1
		var n = int(floor(x))
		var moving = n%2 != j and n < 12
		var foot = tread(n if !moving else n-1,a)
		var lift = 0.
		if moving:
			foot = lerpf(foot,tread(n+1,a),smoothstep(.05,.95,u))
			lift = .143*swing*swing
		# After step 11 the rear boot is already in its live plant.
		if n >= 12:
			foot = tread(12-j,a)
		var set_boot = smoothstep(11.-j,12.-j,x)
		p[k+6] = Vector3(lerpf(side*.206,base[k+6].x,set_boot),.125+lift,(radius-foot)/a.height)
		p[k+7] = Vector3(lift*1.52*cos(PI*u),lerpf(side*.12,base[k+7].y,set_boot),0.)
		p[k+4] = p.hip * Vector3(.166*side,0,0)
		p[k+5] = Rig.joint(p[k+4],p[k+6],Vector3(.28*side,0,1),height/1.84)
		var shoulder = torso*Vector3(Spec.span[a.kit[1]]*side,Spec.socket_y[a.kit[1]],0)
		var span = Spec.arm_scale[a.kit[3]]*.499
		var pendulum = side*cos(PI*x)
		var hand = shoulder + Vector3(.115*side,-.72+.095*pendulum,.24+.37*pendulum)*span*2.
		# Alternate the crowd salute with a two-handed guard and a nod.
		if a.kit[1] in [1,2,Spec.SABLE]:
			hand = hand.lerp(shoulder+Vector3(-.21*side,.13+.11*side,.56),salute)
		elif i == j:
			hand = hand.lerp(shoulder+Vector3(.13*side,.51,.44),salute)
		hand = hand.lerp(base[k+2],ready)
		# Ease the free glove down during the greeting. With large
		# knuckles, a full guard hides both visors in the close two-shot.
		if i != j:
			var yield_guard = smoothstep(5.43,6.12,time) * (1.-smoothstep(6.88,7.46,time))
			hand = hand.lerp(shoulder+Vector3(-.06*side,-.23,.43),yield_guard)
		var axis = base[k+3]
		if i == j:
			# Both faces meet on the same vertical plane. Shorter builds
			# reach slightly higher, taller ones dip to their opponent.
			var goal = Vector3(.343*s/a.height,(level-.022*recoil)/a.height,radius/a.height-lengths[i])
			hand = hand.lerp(goal,reach)
			axis = Basis.from_euler(axis).slerp(Basis.IDENTITY,reach).get_euler()
		hand = shoulder+(hand-shoulder).limit_length(span*1.995)
		var elbow = Rig.joint(shoulder,hand,Vector3(.43*side,-1.,-.44),span)
		p[k] = shoulder
		p[k+1] = elbow.lerp(base[k+1],retreat)
		p[k+2] = hand
		p[k+3] = Rig.seat_wrist(elbow,hand,axis,.39).lerp(axis,maxf(ready,retreat))
	# Keep the boot bottoms on the floor even on the shortest leg kit.
	Rig.settle_legs(p,a,-1)
	if reach > .96:
		p[8*i+3] *= 1.-smoothstep(.96,1.,reach)
	if retreat >= 1.:
		frame[2] = base


func cues(b, old):
	var mix = b.sound
	if mix.enabled and !score.playing and time < DURATION-.2:
		score.play(time)
	for i in 2:
		var pan = 2*i-1
		if int(stride(i,old)) < int(stride(i,time)):
			var kg = b.bots[i].stats[4]
			mix.play(mix.variant("step"),-13.,clampf(1.51-.005*kg,.74,1.1),pan)
		var hit = i*CUT+.36
		if old < hit and time >= hit:
			mix.play("motor1",-12.,.81+i*.17,pan)
			mix.reaction(.91)
	if old < 4.7 and time >= 4.7:
		mix.play("pip_ready",-10.)
	if old < TOUCH and time >= TOUCH:
		mix.play(mix.variant("block"),-6.,1.24,0.,3)
		mix.reaction(1.)


func present(b, dt):
	var old = time
	time = minf(time+dt,DURATION)
	var a = b.sim.fighters
	var level = 1.645*(a[0].height+a[1].height)*.5
	var frame = b.sim.frame()
	for i in 2:
		pose(frame[i],a[i],i,level)
	b.apply(frame,b.WALKOUT+time-DURATION)
	cues(b,old)
	var i = int(time>=CUT)
	var s = 2*i-1
	var c = b.cam
	var gate = time-i*CUT
	if time < WIDE:
		var f = gate/CUT
		var center = frame[i][0]
		var eye = Vector3(-s*lerpf(5.24,4.14,f),.47+f*.79,1.21+f*1.54)
		c.position = center+eye*a[i].height
		c.fov = 38.
		c.look_at(center+Vector3(-s*.45,1.31+.048*f,0.)*a[i].height)
		b.set_light(Vector4(center.x+s*.67,1.97,-.65,.83),Vector3(.1,.66,1.) if !i else Vector3(1.,.32,.08))
	else:
		var wide = smoothstep(WIDE,6.13,time)
		var settle = smoothstep(6.78,DURATION,time)
		var outdoor = b.venue.location_id != 0
		var h = lerpf(5.3 if outdoor else 4.66,2.18,wide)
		var r = lerpf(10.3,3.57*maxf(a[0].height,a[1].height),wide)
		var angle = lerpf([-.39, -.22, .19, -.58][b.venue.location_id],.02,wide)
		b.angle = lerpf(angle,.27,settle)
		r = lerpf(r,7.24*maxf(1.,maxf(a[0].height,a[1].height)*.995)+.19,settle)
		c.position = Vector3(sin(b.angle)*r,lerpf(h,1.24,settle),cos(b.angle)*r)
		c.fov = lerpf(61.,36.,wide) if outdoor else 36.
		var target = [1.11,4.41,3.54,2.88][b.venue.location_id]
		c.look_at(Vector3(0,lerpf(lerpf(target,level+.163,wide),1.31,settle),0))
		var glint = 1.-smoothstep(.0,.21,absf(time-TOUCH))
		b.set_light(Vector4(0.,level,.5,.122*glint), Vector3(.88,.96,1.))
	var pip = b.referee
	pip.visible = time >= WIDE
	var fly = smoothstep(5.18,7.74,time)
	pip.position = Vector3(0.,2.83-.43*fly+.09*sin(time*5.)*(1.-fly),-1.42-.94*fly)
	pip.rotation.y = b.angle*(1.-fly)
	pip.animate(time-DURATION,0.,sin(time*5.),0.,0.,.21,.04)
	var roar = .27+.59*exp(-absf(gate-1.19)*1.75)+.77*exp(-absf(time-TOUCH)*2.3)
	var focus = frame[i][0] if time < WIDE else Vector3(0.,level,0.)
	b.venue.sight(c,roar,time-DURATION,c.position.distance_to(focus))
	b.venue.people.set_shader_parameter("tunnels",time < WIDE)
	for j in 2:
		var open = time < WIDE
		portals[j].visible = open
		if open:
			b.venue.fence[6 if !j else 2].visible = false
			jets[j].set_shader_parameter("age",time-CUT*j)
	b.venue.surface.set_shader_parameter("procession",Vector2(absf(frame[0][0].x),frame[1][0].x) if time < WIDE else Vector2.ZERO)


func finish(b):
	visible = false
	score.stop()
	b.referee.visible = true
	b.venue.people.set_shader_parameter("tunnels",false)
	b.venue.surface.set_shader_parameter("procession",Vector2.ZERO)
	b.set_light(Vector4.ZERO,Vector3.ZERO)
	b.angle = .27
	b.cut = 4.2
	b.cheer = .66
	b.stand_response = b.cheer
	b.apply(b.sim.frame(),b.WALKOUT)
	b.sound.play("bell",-6.)
	b.sound.reaction(.87)


func build_gate(hall, i, detailed):
	var s = 2*i-1
	var portal = Node3D.new()
	add_child(portal)
	portals.append(portal)
	portal.position.x = s*hall.RADIUS
	portal.rotation.y = -s*PI*.5
	var tint = TINT[i]
	# Keep the corner signals, but match the staging to its surroundings.
	var arch = ["1b2839","793120","14233d","642b23"][hall.location_id]
	var trim = ["24354a","d19854","28456c","d7a044"][hall.location_id]
	var f = Forge.new()
	var light = Forge.new()
	if !hall.location_id:
		f.box(Vector3(0,-.071,-1.23),Vector3(4.44,.115,1.66),"141d2a")
	f.box(Vector3(0,1.97,-1.96),Vector3(4.44,4.2,.09),"060c14")
	for j in 17:
		f.box(Vector3(.207*(j-8),1.69,-1.91),Vector3(.036,3.22,.04),"1d3043")
	for k in 4:
		var z = .08-.586*k
		for side in [-1,1]:
			var foot = Vector3(1.69*side,0,z)
			f.box(foot+Vector3.UP*1.41,Vector3(.33,2.82,.33),arch,.038)
			f.box(foot+Vector3(0.,1.44,.175),Vector3(.244,2.81,.036),"0c121c")
			for h in 6:
				var pos = foot+Vector3(-.052*side,.289+h*.426,.208)
				f.box(pos,Vector3(.057,.402,.052),tint,0.,Vector3.ZERO,1,true)
				f.box(pos+Vector3(.097*side,.12,0.),Vector3(.02,.102,.049),"dae8ff",0.,Vector3.ZERO,1,true)
			f.box(foot+Vector3(-.181*side,1.39,0.),Vector3(.024,2.63,.081),tint,0.,Vector3.ZERO,1,true)
			var corner = foot+Vector3(-.264*side,2.963,0)
			f.box(corner,Vector3(.334,.781,.319),trim,.026,Vector3(0,0,.785*side))
			f.box(corner+Vector3(0.,0.,.174),Vector3(.058,.743,.023),tint,0.,Vector3(0,0,.785*side),1,true)
			hall.halo(light,foot+Vector3(0,1.45,.31),Vector2(.86,3.44),tint,11.)
		f.box(Vector3(0,3.214,z),Vector3(2.42,.352,.33),arch)
		f.box(Vector3(0,3.23,z+.18),Vector3(2.32,.055,.04),tint,0.,Vector3.ZERO,1,true)
		for j in 5:
			var lamp = Vector3((j-2)*.438,3.087,z+.183)
			f.box(lamp,Vector3(.27,.073,.06),"ffecce",0.,Vector3.ZERO,1,true)
			hall.halo(light,lamp+Vector3.BACK*.06,Vector2(1.86,1.17),tint,7.)
	for side in [-1,1]:
		f.box(Vector3(side*2.15,1.,0),Vector3(.68,2.,.28),"101b28")
		for k in 7:
			f.box(Vector3(side*2.14,k*.215+.37,.168),Vector3(.41,.084,.043),tint,0.,Vector3(0,0,side*.4),1,true)
		for j in 12:
			var pad = Vector3(1.04*side,.011,.259*j-1.6)
			f.box(pad,Vector3(.093,.008,.207),tint,0.,Vector3.ZERO,1,true)
		f.box(Vector3(side*1.45,.084,.53),Vector3(.32,.174,.35),"303747",.035)
		hall.halo(light,Vector3(1.44*side,.31,.57),Vector2(1.69,1.46),"ff9944",7.)
	f.finish(portal,hall.mat)
	light.finish(portal,hall.haze_mat)
	# One static batch of ballistic streaks, animated by the cut clock.
	var fountain = Forge.new()
	var rng = RandomNumberGenerator.new()
	rng.seed = 181+i
	for side in [-1,1]:
		for j in (236 if detailed else 102):
			var seed_v = Vector3(rng.randf(),rng.randf(),rng.randf())
			fountain.paint("fff2bc" if j%3 else "ff9934",true)
			for index in [0,1,2,2,1,3]:
				fountain.st.set_uv(Vector2(index%2,index>>1))
				fountain.st.set_uv2(Vector2(seed_v.x,seed_v.y))
				fountain.st.set_normal(Vector3.UP)
				fountain.st.add_vertex(Vector3(side*1.45,.174,.51+.16*seed_v.z))
				fountain.vertices += 1
	var shader = ShaderMaterial.new()
	shader.shader = preload("res://fountain.gdshader")
	jets.append(shader)
	fountain.finish(portal,shader).extra_cull_margin = 4.
