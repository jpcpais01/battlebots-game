extends Node3D
# Ribbons track the actual end effector and are rebuilt from replay poses too.
const Hall = preload("res://hall.gd")
const Workshop = preload("res://workshop.gd")
const Spec = preload("res://spec.gd")
const Y = Vector3.UP
const Z = Vector3.BACK
var beam = ImmediateMesh.new()
var mesh = MeshInstance3D.new()
var halo
# One tenth of a second of fixed-tick sockets, even in a 120 Hz replay.
const TRAIL = 6
const PULSE = .32
var trail := PackedVector3Array()
var source := -1
var pulse
var plume
# Per-tick immutable tuple of origin, axis, scale, ignition time, last
# emission time, extension and distance to the first obstructing surface.
var burst
const Flare = preload("res://flare.gd")
var sample
var following
var blend := 0.


func _init(has_flare = false, fine = true):
	if has_flare:
		plume = Flare.new(fine)
		add_child(plume)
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
	halo = Hall.mist(self, Vector3.ZERO, "ffffffaa", 1.24, 1.24)
	halo.visible = false


func shock(pos, dir, color, stamp, kind = -1):
	# Keep the original drive across interruptions and replay seeks.
	pulse = [stamp, pos, dir, Color(color), source >> 1 if kind < 0 else kind]


# The replay buffer needs its own snapshot. Packed arrays are shared by reference.
# No history allocation for the common case of an unpowered exchange.
func record(frame, height: float):
	if pulse and frame[5] - pulse[0] >= PULSE:
		pulse = null
	var pose = frame[2]
	var kind = pose.effect
	var j = 1 if pose.side == 1 else 0
	var broken = frame[4]
	var hand = kind in Spec.HAND_FX
	var missing = (broken[3] == j or broken[4] == j) if hand else broken[5] >= 0
	if missing:
		kind = -1
	# Retain the last emission pose through recovery or interruption.
	# Each frame owns an immutable sample, including the time of ignition.
	if burst and frame[5]-burst[4] > Flare.AFTER+1./60.:
		burst = null
	if kind == Spec.FLARE_FX and pose.jet > 0.:
		var rot = Basis(Y,frame[1])
		var axis = rot*Basis.from_euler(pose[j*8+3]).z
		var point = frame[0]+(rot*pose[j*8+2]+axis*Spec.FLARE_PORT)*height
		var start = burst[3] if burst else frame[5]
		var extent = maxf(pose.jet,burst[5] if burst else 0.)
		var limit = pose.obstruction
		if burst:
			limit = lerpf(burst[6],limit,.64 if limit < burst[6] else .19)
		burst = [point,axis,height,start,frame[5],extent,limit]
	var id = kind * 2 + j if kind >= 0 else -1
	if source != id:
		source = id
		trail = PackedVector3Array()
	if kind < 0 and !pulse and !burst:
		return null
	if kind >= 0 and kind != Spec.FLARE_FX:
		var k = j * 8
		var point: Vector3
		if hand:
			point = pose[k + 2] + Basis.from_euler(pose[k + 3]).z * (pose.ram + .095)
		else:
			point = pose[k + (5 if kind == 4 else 6)]
		trail.insert(0, frame[0] + Basis(Y, frame[1]) * (point * height))
		if trail.size() > TRAIL + 1:
			trail.resize(TRAIL + 1)
	return [source, trail.duplicate(), pulse, burst]


func seek(a, b, fraction: float):
	sample = a
	following = b if a and b and a[0] == b[0] else a
	blend = fraction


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


func discharge(origin, camera, tint, phase, radius, fade):
	# A stepped corona with a hot filament. Quantise the noise to the
	# simulation timeline so tendrils don't flicker quicker at 120 Hz.
	var step = floorf(phase * 11.)
	for i in 6:
		var theta = i * TAU / 6.
		var dir = Vector3(sin(theta), cos(theta), sin(i * 4.7)).normalized()
		var branch = dir.cross(camera - origin).normalized()
		var prev = origin
		for j in range(1, 6):
			var t = j / 5.
			var jitter = sin(i * 18.5 + j * 3.78 + step * 4.62)
			var p = origin + dir * (t * radius) + branch * (.127 * jitter * radius)
			var w = branch * (.021 - t * .013)
			strip(prev, p, w, Color(tint, .71 * fade))
			strip(prev, p, w * .38, Color(Color.WHITE, fade))
			prev = p


func impact(wave, age, camera):
	var center = wave[1]
	var axis = wave[2]
	var tint = wave[3]
	var kind = wave[4]
	var right = axis.cross(Y if absf(axis.y) < .82 else Z).normalized()
	var fade = 1. - age
	var radius = .11 + .843 * sqrt(age)
	match kind:
		9, 11:
			# Thin shears peel off the diagonal glove or skim the deck.
			var cut = (right + Y*.65).normalized() if kind == 9 else right
			var edge = Y if kind == 11 else axis
			for i in 14:
				var lane = cut*(1.-2.*(i%2)) + edge*(.34*sin(i*2.4)) + axis*.28
				var head = center + lane*radius*(.68+.21*cos(i*4.))
				head.y = maxf(.039,head.y-.29*age*age)
				streak(head,head-lane*.23*fade,camera,.017,tint,fade)
		10, 12:
			# Paired induction rings rise with the hook or collapse down.
			var dir = Y if kind == 10 else -Y
			for i in 2:
				var pos = center + dir*(radius*.52-.065*i)
				circle(pos, (dir+.34*axis).normalized(),radius*(.69-i*.25),.018*fade,Color(tint,fade*.78))
			for i in 10:
				var ray = dir*.76 + right.rotated(Y,TAU*i/10.)*.42
				var pos = center + ray*radius*(.84+.25*sin(2.4*i))
				streak(pos,pos-ray*.29,camera,.023,tint,fade)
		Spec.FLARE_FX:
			for i in 16:
				var spoke = right.rotated(axis,2.4*i)
				var drift = spoke*(.23+.24*sin(i*7.)) + Y*.42 - axis*.11
				var p = center + drift * radius
				streak(p,p-drift*.19,camera,.013,Color("ffb745"),fade)
		0:
			# Pressure front and six jets venting back along the ram.
			circle(center, axis, radius * .78, fade * .031, Color(tint, .68 * fade))
			for i in 6:
				var spoke = right.rotated(axis, i * TAU / 6. + .24)
				var p = center + spoke * radius * .52
				streak(p, p + (spoke - axis) * .58, camera, .075, tint, fade)
		1:
			discharge(center, camera, tint, age, radius, fade)
		2, 4:
			# Sheared fragments fan downward under the hammer. The jet knee
			# throws a narrower fountain of incandescent particles upward.
			var drop = kind == 2
			for i in 15:
				var spoke = Vector3(sin(2.4 * i), 0., cos(2.4 * i))
				var speed = .81 + .31 * sin(i * 4.1)
				var dir = spoke * (.77 if drop else .41) + Y * (-.88 if drop else 1.21)
				var p = center + dir * radius * speed - Y * (.25 * age * age)
				streak(p, p - dir * (.38 if drop else .61), camera, .048, tint, fade)
		3:
			# Staggered axial wake from the three guide rails.
			for i in 9:
				var spoke = right.rotated(axis, i * TAU / 9.)
				var p = center + spoke * (.13 + radius * .34)
				var trail_axis = -axis if i % 3 else axis
				streak(p, p + trail_axis * (1.36 - .33 * sin(i * 2.4)), camera, .049, tint, fade)
		5:
			# The boot cuts across the body. Two offset crescent wakes roll
			# outward instead of a head-on pressure ring.
			for side in [-1, 1]:
				var prev = center + right * radius * side
				for i in range(1, 13):
					var t = i / 12.
					var angle = 2.66 * t
					var dir = right * cos(angle) + (axis * .85 + Y * .52) * sin(angle)
					var p = center + dir * radius * side
					var w = dir * (.052 * sin(t * PI))
					strip(prev, p, w, Color(tint, .68 * fade))
					strip(prev, p, w * .15, Color(Color.WHITE, fade))
					prev = p
		6:
			# The pulse travels along the floor, with broken radial seams.
			circle(center, Y, radius * 1.47, .024 * fade, Color(tint, .67 * fade))
			for i in 9:
				var dir = right.rotated(Y, i * TAU / 9.)
				var width = Y.cross(dir)
				var prev = center
				for j in range(1, 5):
					var offset = dir * (.33 * j) + width * sin(i * 3.4 + j * 2.7) * .139
					var p = center + offset * radius
					strip(prev, p, width * (.031 - .006 * j), Color(tint, fade))
					prev = p
				streak(prev, prev + (Y + dir) * .214, camera, .041, tint, fade)
		7:
			# The heel splinters into a widening cone of violet facets.
			for i in 16:
				var spoke = right.rotated(axis, i * TAU / 16.)
				var dir = spoke + axis * (.42 + .35 * sin(i * 2.4))
				var p = center + dir * radius
				streak(p, p - dir * .506, camera, .083, tint, fade)
		_:
			circle(center, axis, radius, .023 * fade, Color(tint, fade))


func ribbon(point, color, power, camera, kind):
	var prev = point
	var last_axis := Vector3.ZERO
	for q in range(1, sample[1].size()):
		var p = sample[1][q].lerp(following[1][q], blend)
		var delta = prev - p
		var axis = delta.cross(camera - prev).normalized()
		if axis.dot(last_axis) < 0.:
			axis = -axis
		var f = 1. - q / float(TRAIL + 1)
		var strength = f * power * smoothstep(.003, .064, delta.length())
		if strength > .005:
			var width = .209 if kind == 5 else (.149 if kind == 7 else .092)
			strip(prev, p, axis * width * f, Color(color, strength * .44))
			if kind == 5 or kind == 7:
				var outer = axis * width * f
				strip(prev + outer, p + outer, axis * .012 * f, Color(color, strength * .94))
				strip(prev - outer, p - outer, axis * .012 * f, Color(color, strength * .94))
			strip(prev, p, axis * .012 * f, Color(Color.WHITE, strength * .84))
			last_axis = axis
		prev = p


func exhaust(bone, knee: bool, power: float, clock: float, color: Color):
	# A rotating, tapered plume seated on the actual outlet. The shin is
	# scaled along its length, so transform both ends of the port.
	var port = Workshop.KNEE_PORT if knee else Workshop.HEEL_PORT
	var origin = bone.to_global(port)
	var axis = origin - bone.to_global(Workshop.KNEE_INLET) if knee else -bone.global_basis.z
	axis = axis.normalized()
	var right = bone.global_basis.x.normalized()
	var up = right.cross(axis)
	var reach = power * ((.76 if knee else .59) + .09 * sin(clock * 41.))
	if axis.y < -.01:
		reach = minf(reach, maxf(0., origin.y - .012) / -axis.y)
	for k in 8:
		var theta = TAU * k / 8. + clock * 5.
		var radial = right * cos(theta) + up * sin(theta)
		var edge = origin + radial * (.074 if knee else .046)
		var wing = radial.cross(axis) * (.041 if knee else .03)
		var tip = origin + axis * reach * (.91 + .21 * sin(clock * 54. + k * 2.4))
		tip.y = maxf(.009, tip.y)
		vertex(edge - wing, Color(color, power * .66))
		vertex(edge + wing, Color(color, power * .66))
		vertex(tip + radial * .014, Color(color, 0.))
		var flare = edge.lerp(tip, .49)
		vertex(edge - wing * .61, Color(Color.WHITE, power * .78))
		vertex(edge + wing * .61, Color(Color.WHITE, power * .78))
		vertex(flare, Color(color, .19 * power))
		if knee:
			# Secondary flame expands downstream of the bright throat.
			vertex(flare, Color(Color.WHITE, .77 * power))
			vertex(tip - wing + radial * .061, Color(color, 0.))
			vertex(tip + wing + radial * .061, Color(color, 0.))


func render(bot, pose, clock: float, camera: Vector3):
	halo.visible = false
	beam.clear_surfaces()
	if plume:
		plume.visible = false
		if sample and sample[3]:
			var puff = sample[3]
			if following[3] and puff[4] != following[3][4]:
				puff = puff.duplicate()
				for index in [0,1,4,5,6]:
					puff[index] = lerp(puff[index],following[3][index],blend)
				puff[1] = puff[1].normalized()
			plume.display(puff,clock,camera)
	if !sample:
		return
	var kind = pose.effect if sample[0] >= 0 else -1
	var wave = sample[2]
	var age = (clock - wave[0]) / PULSE if wave else 1.
	if kind < 0 and age >= 1.:
		return
	beam.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	if age < 1.:
		impact(wave, maxf(0., age), camera)
	if kind >= 0:
		var power = pose.charge
		var j = 1 if pose.side == 1 else 0
		var hand = kind in Spec.HAND_FX
		var bone = bot.limbs[j][2 if hand else (4 if kind == 4 else 5)]
		var point = bone.global_position
		var aim = bot.global_basis.z.normalized()
		if hand:
			aim = bone.global_basis.z.normalized()
			point += bone.global_basis.z * (pose.ram + .095)
		var color = Color(Spec.fx[Spec.FX_OWNER[kind]])
		var col = Color(color, power * .85)
		halo.visible = true
		halo.position = point
		halo.modulate = Color(color, power * .63)
		ribbon(point, color, power, camera, kind)
		match kind:
			9, 11:
				var across = bone.global_basis.x.normalized()
				var along = bone.global_basis.z.normalized()
				for i in 3:
					var v = point + across*.157*(i-1) + Y*.036*i
					streak(v,v-along*(.12+power*.22),camera,.025,color,power)
			10, 12:
				var axis = aim if hand else bone.global_basis.y.normalized()
				for i in 2:
					var u = fposmod(clock*3.+i*.5,1.)
					circle(point-axis*(.032+u*.16),axis,.159+.048*u,.011,Color(color,power*(1.-u)))
			Spec.FLARE_FX:
				point += aim*.11
				halo.position = point
				halo.modulate = Color("ff5516",power*.49)
				circle(point,aim,.087,.009,Color("ffd074",power))
				if sample[3] and pose.jet > 0.:
					var age1 = clock-sample[3][3]
					var far = minf(Spec.FLARE_REACH,sample[3][6]+.28)
					for i in (27 if bot.fine else 11):
						var t = fposmod(age1*2.35+i*.618,1.)
						if t > age1*2.35:
							continue
						var spoke = bone.global_basis.x.rotated(aim,i*2.4)
						var v = (aim*far+spoke*(.4+.22*sin(i*17.))) * bot.scale.y
						var spark = point + v*t + Y*(.41*t*t)
						streak(spark,spark-v*.068,camera,.009,Color("ff9026"),1.-t*t)
			0:
				for side in [-1, 1]:
					var vent = point - aim * (.099 + pose.ram)
					circle(vent + aim * .079 * side, aim, .187, .014, col)
					vent += bone.global_basis.x * .167 * side
					streak(vent, vent - aim * (.28 + pose.ram * 2.), camera, .073, color, power)
			3:
				var radial = bone.global_basis.x.normalized() * .134
				for i in 3:
					var v = radial.rotated(aim, i * TAU / 3. + clock * 6.)
					var tip = point + v + aim * .12
					streak(tip, tip - aim * (.617 + pose.ram), camera, .051, color, power)
			1:
				# Discharge from the four sides of the coil to its central lens.
				var basis = bone.global_basis.orthonormalized()
				for k in 4:
					var v = point + aim * .1
					for q in range(1, 8):
						var t = q / 7.
						var angle = clock * 8. + k * PI * .5 + sin(clock * 32. + q * 2.4) * .39
						var radial = basis.x * sin(angle) + basis.y * cos(angle)
						var arc = sin(PI * t)
						var spike = arc * (.133 + .063 * sin(t * 43. + clock * 31. + k))
						var w = point + radial * (.113 * t + spike) + aim * (.1 - .12 * t + spike)
						var width = (w - v).cross(camera - v).normalized()
						strip(v, w, width * .014, col)
						strip(v, w, width * .004, Color(Color.WHITE, power))
						v = w
			2:
				# Square rails co-moving with the edges of the striking plate.
				var edge = bone.global_basis.x.normalized() * .214
				for i in 4:
					var v = edge.rotated(aim, i * PI * .5)
					var half = aim.cross(v) * .84
					strip(point + v - half, point + v + half, v * .075, col)
					streak(point + v, point + v + Y * .41, camera, .054, color, power)
			6:
				# A travel line under the tread marks the descending boot.
				var foot = Vector3(point.x, .038, point.z)
				circle(foot, Y, .18 + .19 * power, .017, col)
				for i in 4:
					var v = Vector3(.25, 0., 0.).rotated(Y, i * PI * .5)
					streak(point + v, foot + v, camera, .046, color, power)
			4, 7:
				exhaust(bone, kind == 4, power, clock, color)
			5:
				var axis = (Y + aim * .49).normalized()
				for q in 5:
					var v = aim.cross(Y).rotated(axis, clock * 12. + q * TAU / 5.)
					streak(point + v * .22, point + axis.cross(v) * .49, camera, .059, color, power)
	beam.surface_end()
