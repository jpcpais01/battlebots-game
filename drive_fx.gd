extends Node3D
# Ribbons track the actual end effector and are rebuilt from replay poses too.
const Hall = preload("res://hall.gd")
const Workshop = preload("res://workshop.gd")
const Spec = preload("res://spec.gd")
const Y = Vector3.UP
const Z = Vector3.BACK
var stage
const Ignition = preload("res://ignition.gd")
var halo
# One tenth of a second of fixed-tick sockets, even in a 120 Hz replay.
const TRAIL = 6
const PULSE = .515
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
	halo = Hall.mist(self, Vector3.ZERO, "ffffffaa", 1.24, 1.24)
	halo.visible = false


func shock(pos, dir, color, stamp, kind = -1):
	# Keep the original drive across interruptions and replay seeks.
	pulse = [stamp, pos, dir.normalized(), Color(color), source >> 1 if kind < 0 else kind,
		1., dir, -1, 0, Vector3.ZERO]


func strike(event, victim, socket, detached):
	# This sample has not yet been added to the replay journal.
	pulse[5] = .47 + .53 * smoothstep(25., 214., event[8] + event[4] * 2.)
	pulse[6] = event[12].normalized()
	pulse[7] = -1 if detached else victim
	pulse[8] = event[10]
	pulse[9] = socket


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


# Pulse paths are analytic in replay time. Sparks leave the actual
# point of contact, coast through drag and lose energy on the first bounce.
func shrapnel(wave, seconds: float, power: float):
	var origin: Vector3 = wave[1]
	var axis: Vector3 = wave[2]
	var kind: int = wave[4]
	var travel: Vector3 = wave[6]
	var color: Color = wave[3]
	var right := axis.cross(Y if absf(axis.y) < .82 else Z).normalized()
	var count := 26 if stage.fine else 13
	var seed1: float = wave[0] * 3.2
	for i in count:
		var noise := cos(7.31 * i + seed1)
		var drift := sin(i * 35.6 + seed1 * 4.7)
		var live := .244 + .132 * noise + .102 * absf(drift)
		var t := seconds - .021 * absf(drift)
		if t < 0. or t > live:
			continue
		var spoke := right.rotated(axis, 2.4 * i + seed1)
		var dir := spoke - axis * (.39 + .32 * drift)
		var warm := .75
		match kind:
			0: # Ram vents back along the ramrod.
				dir = spoke * .64 - axis * (.84 + .39 * noise)
			1: # Eroded electrodes.
				dir = spoke * .87 - axis * .29 + Y * drift * .52
				warm = .26
			2, 12: # Overhead stamp, sharper and wider off the heel.
				dir = spoke.slide(Y) * (.79 if kind == 2 else 1.18) - Y * (.83 + .54 * noise)
			3: # A tight cone on the three guide rails.
				dir = spoke * .34 + axis * (-1.47 if i % 4 else 1.16)
				warm = .43
			4, 10:
				dir = spoke * .61 + Y * (1.09 + .46 * drift)
			5, 9, 11: # Fan metal along the tangent of the cut.
				dir = spoke * .36 + travel * (1.11 + .36 * noise) - axis * .32
				if kind == 11:
					dir.y = absf(dir.y) * .54
				warm = .47
			6:
				dir = spoke * 1.03 + Y * (.075 + .24 * absf(drift))
			7:
				dir = spoke * .87 + axis * (.7 + .28 * noise)
				warm = .48
			Spec.FLARE_FX:
				dir = spoke * .48 + Y * .65 - axis * .23
		var speed := dir * ((5.94 + 3.35 * noise) * power)
		var drag := exp(-4.66 * t)
		var head := origin + speed * ((1. - drag) / 4.66) - Y * (4.905 * t * t)
		var velocity := speed * drag - Y * (9.81 * t)
		var fade := power * (1. - smoothstep(.08, 1., t / live))
		if head.y < .018:
			# One short skid on the mat, then extinguish.
			var below := .018 - head.y
			fade *= .71 * (1. - smoothstep(.0, .34, below))
			if fade < .012:
				continue
			head.y = .018 + minf(.057, below * .27)
			velocity.y *= -.27
		var tail := head - velocity * minf(.049 - .024 * drift, t)
		tail.y = maxf(.012, tail.y)
		var heat := color.lerp(Color("ffaf5d"), warm * (.74 + .26 * drift))
		stage.line(head, tail, .026 + .013 * noise, heat, fade)


func arc(a: Vector3, b: Vector3, tint: Color, strength: float, seed1: float, size: float):
	var axis := b - a
	# Stable world-space paths even if a replay cuts to a different camera.
	var width := axis.cross(Y if absf(axis.normalized().y) < .82 else Z).normalized()
	var depth := width.cross(axis).normalized()
	var start := a
	var count := 8 if stage.fine else 5
	var scale1 := minf(.149, axis.length() * .32)
	for i in range(1, count + 1):
		var u := float(i) / count
		var jitter := sin(17.39 * i + seed1 * 23.8) * .67 + sin(i * 4.58 + seed1) * .33
		var spike := width * jitter + depth * sin(7.51 * i + seed1 * 14.) * .57
		var end := a + axis * u + spike * (scale1 * sin(PI * u))
		var delta := (end - start) * .095
		stage.line(start - delta, end + delta, size * (1.07 - .34 * u), tint, strength, Ignition.WIRE)
		if stage.fine and i == 3 and absf(jitter) > .53:
			var split := end + spike * scale1 * 1.34
			stage.line(end, split, size * .63, tint, strength * .64, Ignition.WIRE)
			stage.line(split, split + delta * 4.3, size * .44, tint, strength * .45, Ignition.WIRE)
		start = end


func discharge(wave, t: float, power: float):
	var receiver: int = wave[7]
	if receiver < 0 or receiver >= stage.bots.size():
		return
	var bot = stage.bots[receiver]
	var plate = stage.wear.attachment(bot, wave[8])
	if !plate.is_visible_in_tree():
		return
	var point: Vector3 = plate.to_global(wave[9])
	var color := Color("58ccff")
	# Electrical breakdown stays on the struck bot as it recoils.
	# Each fork seeks a different terminal on the nearest live side.
	var left := point.distance_squared_to(bot.limbs[0][1].global_position)
	var right := point.distance_squared_to(bot.limbs[1][1].global_position)
	var side := int(left > right)
	var cycle := t * 17.4
	var seed1 := floorf(cycle) + float(wave[0]) * 11.
	var fade := (1. - smoothstep(.103, .43, t)) * power
	if fade < .018:
		return
	var surge := fade * (.84 + .16 * sin(PI * fposmod(cycle, 1.)))
	var visor: Vector3 = bot.head.to_global(Vector3(0., .068, .244))
	var sternum: Vector3 = bot.chest.to_global(Vector3(0., .323, .264))
	var belt: Vector3 = bot.core.to_global(Vector3(0., .18, .209))
	var near := sternum
	# Jump along the exposed bearing caps. Offset out of the guard on
	# each side so the discharge never disappears behind a raised arm.
	for j in 2:
		var local: Array = bot.limbs[j]
		if !local[0].visible:
			continue
		var load := surge * (1. if side == j else smoothstep(.019, .096, t) * .81)
		if load < .014:
			continue
		var outward: Vector3 = bot.chest.global_basis.x * (2 * j - 1)
		var cap: Vector3 = local[0].global_position + outward * .207 + bot.chest.global_basis.y * .09
		var hinge: Vector3 = local[1].global_position + outward * .16
		var sensor := visor + outward * .145
		var phase := seed1 + .68 * j
		arc(sensor, cap, color, load, phase, .12)
		arc(cap, hinge, color, load, phase + .6, .128)
		if local[2].visible:
			var wrist: Vector3 = local[2].global_position + outward * .177
			arc(hinge, wrist, color, load * .92, phase + 1.3, .112)
		stage.glow(cap, .494, color, load, .55)
		if side == j:
			near = hinge if point.distance_to(hinge) < .52 else cap
	if near.distance_squared_to(point) > .004:
		arc(point, near, color, surge, seed1 * .46, .098)
	arc(visor, belt, color, surge * .84, seed1 + 1.7, .096)
	stage.glow(near, .499, color, surge, .72)
	stage.glow(visor, .461, color, surge * .8)
	stage.illuminate(visor, color, surge * .24)


func blast(wave, seconds: float, power: float):
	var kind: int = wave[4]
	var point: Vector3 = wave[1]
	var axis: Vector3 = wave[2]
	var color: Color = wave[3]
	var travel: Vector3 = wave[6]
	var step := 1. - exp(-6.31 * seconds)
	var cool := 1. - smoothstep(.04, PULSE, seconds)
	var flash := 1. - smoothstep(.0, .14, seconds)
	var floor_hit := kind == 6 or kind == 11
	var gain := power * flash
	if gain > .005:
		var flint := point - axis * .061
		if floor_hit:
			flint.y = .104
		stage.glow(flint, .86 + .94 * step, color, gain, .73)
		stage.glow(flint, .439, Color.WHITE, gain)
		stage.illuminate(flint, color, gain * .436)
	if kind == 1:
		discharge(wave, seconds, power)
	shrapnel(wave, seconds, power)
	var count := 9 if stage.fine else 5
	var right := axis.cross(Y if absf(axis.y) < .87 else Z).normalized()
	var white := Color("bacddd") if kind in [0, 3, 5, 7] else Color("8c837a")
	if kind == Spec.FLARE_FX:
		white = Color("4c4146")
	var size := .173 + .64 * step
	var alpha := (.46 if kind in [0, 6, 2, Spec.FLARE_FX] else .318) * power * cool
	if kind == 1:
		alpha *= .46
	for i in count:
		var theta := TAU * float(i) / count + float(wave[0])
		var spoke := right.rotated(axis, theta)
		var noise := sin(37.8 * i + float(wave[0]))
		var dir := spoke * (.51 + .19 * noise) - axis * .259
		var center: Vector3
		var tint := white.lerp(color, flash * .54)
		if floor_hit:
			var across := Vector3(sin(theta), 0., cos(theta))
			dir = across * (1.27 + .254 * noise) if kind == 6 else travel.slide(Y) * .865 + across * .49
			center = point + dir * step
			center.y = .017 + step * (.113 + .053 * noise)
			if kind == 6 and seconds < .165:
				var pos := point + dir * step
				var tangent := dir.cross(Y) * .25
				stage.line(pos - tangent, pos + tangent, .103 * step, color, gain * .55, Ignition.WAKE, .27, .7, .7)
		else:
			if kind in [2, 4, 9, 10, 12]:
				dir += travel * .316
			if kind == Spec.FLARE_FX:
				dir = dir * .86 + Y * .62
			center = point + dir * step + Y * (.119 * seconds + .313 * seconds * seconds)
			center.y = maxf(.039, center.y)
		stage.puff(center, size * (1. + .39 * noise), Color(tint, alpha), 3.79 * i + float(wave[0]), seconds, .847)


func socket(index: int) -> Vector3:
	return sample[1][index].lerp(following[1][index], blend)


# Short-lived pressure wakes over the actual motion of the boot or ram,
# rather than a fixed crescent drawn in front of the fighter.
func ribbon(point: Vector3, color: Color, power: float, kind: int, clock: float):
	var prev := point
	var count := mini(sample[1].size(), following[1].size())
	var wide := kind in [5, 7, 9, 11, 12]
	var thickness := .475 if wide else .226
	var tint := color.lerp(Color("bdcddd"), .3)
	var seed1 := fposmod(clock * .38, 1.)
	var old := 1.
	for q in range(1, count):
		var pos := socket(q)
		var delta := prev - pos
		var freshness := 1. - q / float(TRAIL + 1)
		var speed := smoothstep(.042, .2, delta.length())
		if speed > .013:
			var width := thickness * (.79 + .26 * freshness)
			var strength := power * speed * (.71 if wide else .48)
			stage.line(prev + delta * .089, pos - delta * .067, width, tint, strength,
					Ignition.WAKE, seed1, old, freshness)
			if wide and q % 2:
				var spread := 1. - freshness
				var mist := Color("bdcddd", speed * power * .264 * freshness)
				stage.puff(pos - delta * .54, thickness * (1. + spread), mist, q * 1.04, spread * .3)
		prev = pos
		old = freshness


func jet(root: Vector3, flow: Vector3, width: float, length1: float,
		tint: Color, power: float, clock: float, salt: float, vapor := false):
	if power < .014:
		return
	var flick := sin(clock * 33. + salt * 14.)
	var span := length1 * (.83 + .13 * flick) * power
	if flow.y < -.02:
		span = minf(span, (root.y - .008) / -flow.y)
	if span <= .012:
		return
	var flame := fposmod(clock * 2.67 + salt, 1.)
	var tip := root + flow * span
	stage.line(root, tip, width, tint, power, Ignition.VENT if vapor else Ignition.THROAT, salt, flame)
	stage.glow(root + flow * .037, width * (1.06 if vapor else 1.71), tint, power, .3)
	if stage.fine and !vapor:
		stage.line(root, root + flow * span * .694, width * .43,
				tint.lerp(Color.WHITE, .46), power, Ignition.THROAT, salt + .125, flame)
	# Expanding exhaust retains its momentum for a moment, then lifts.
	for i in (3 if stage.fine else 2):
		var travel := fposmod(clock * 3.13 + salt * .687 + float(i) / 3., 1.)
		var pos := root.lerp(tip, .194 + travel * .983) + Y * (.147 * travel * travel)
		pos.y = maxf(.031, pos.y)
		var steam := Color("aac3d3").lerp(tint, .69 * (1. - travel))
		stage.puff(pos, width * (.63 + 1.13 * travel),
				Color(steam, (.84 if vapor else .54) * (1. - travel) * power), salt + .1 * i, travel)


func exhaust(bone, knee: bool, power: float, clock: float, color: Color):
	var port := Workshop.KNEE_PORT if knee else Workshop.HEEL_PORT
	var origin: Vector3 = bone.to_global(port)
	var axis: Vector3 = origin - bone.to_global(Workshop.KNEE_INLET) if knee else -bone.global_basis.z
	var line := axis.normalized()
	var length1 := 1.34 if knee else 1.14
	var tint := color.lerp(Color("ffae35") if knee else Color("7368ff"), .5)
	jet(origin, line, .434 if knee else .328, length1, tint, power, clock, .22)
	var spill := origin + line * minf(.12, maxf(0., origin.y - .04))
	stage.illuminate(spill, tint, power * .192)
	# Catch the downwash on the deck only when the jet actually reaches it.
	if line.y < -.19 and origin.y < -line.y * length1 * power:
		var dust := origin + line * ((origin.y - .021) / -line.y)
		stage.glow(dust, .893, tint, .56 * power)
		for i in 4:
			var pulse1 := fposmod(clock * 1.97 + .41 * i, 1.)
			var offset := Z.rotated(Y, i * 2.4) * .62 * pulse1
			stage.puff(dust + offset, .27 + pulse1 * .453,
					Color(.77, .742, .689, .47 * power * (1. - pulse1)), 4.77 * i, pulse1 * .45)


func charge(bone, point: Vector3, aim: Vector3, color: Color, power: float,
		kind: int, pose, clock: float, scale1: float):
	if power < .018:
		return
	var basis: Basis = bone.global_basis.orthonormalized()
	var across := basis.x
	var cycle := fposmod(clock * 1.78, 1.)
	var ramp := power * power
	var port := point + aim * (.101 * scale1)
	stage.illuminate(point + aim * .067, color, ramp * (.102 if kind in [1, 3, 10, 12] else .067))
	match kind:
		0:
			# Paired relief valves tucked under the copper band.
			var pressure := (.46 + .54 * smoothstep(.016, .093, pose.ram)) * power
			for i in [-1, 1]:
				var vent: Vector3 = point + (across * (.142 * i) - aim * (.014 + pose.ram)) * scale1
				var flow: Vector3 = (across * (.82 * i) - aim + basis.y * .38).normalized()
				jet(vent, flow, .31, .895, Color("ffcb98"), pressure, clock, .24 + i * .12, true)
		1:
			# Four coil feeds terminate at the lens. Opposite pairs
			# alternate load on an eased, fixed-clock charge.
			var seed1 := floorf(clock * 16.) + power
			for k in (4 if stage.fine else 3):
				var r := across.rotated(aim, k * 2.4 + clock * 5.)
				var foot := point + (r * .138 - aim * .043) * scale1
				var node := point + (r * .237 + aim * .125) * scale1
				arc(foot, node, color, power, seed1 + .31 * k, .056)
				arc(node, port, color, power, seed1 - .5 * k, .063)
			stage.glow(port, .506, color, power, .66)
		2:
			# Hammer plate vents out of the side rails on the way down.
			for i in [-1, 1]:
				var vent: Vector3 = point + across * (.202 * i) * scale1
				var flow: Vector3 = (Y * .73 - aim + across * (i * .23)).normalized()
				jet(vent, flow, .276, .88, Color("ffd597"), ramp, clock, .31 * i + .52, true)
		3:
			for i in 3:
				var radial := across.rotated(aim, TAU * i / 3. + .37)
				var tip := point + radial * .115 * scale1 + aim * .116 * scale1
				var rear: Vector3 = point + radial * .228 * scale1 - aim * (.112 + pose.ram)
				stage.line(tip, rear, .052, color, power, Ignition.WIRE)
				jet(rear, (-aim + radial * .137).normalized(), .141,
						.88 + pose.ram, color, power, clock, .31 * i)
			stage.glow(port, .39, color, ramp, .52)
		4, 7:
			exhaust(bone, kind == 4, power, clock, color)
		5:
			# Thin vortices around the instep before it breaks through.
			for i in 5:
				var u := cycle * TAU + float(i) * 2.4
				var edge := basis.x * sin(u) + basis.y * cos(u)
				var tail := point + edge * .232 + basis.z * .107
				var tangent := basis.z.cross(edge)
				stage.line(tail, tail + tangent * .156 - edge * .08, .104, color,
						ramp * .77, Ignition.WAKE, cycle, .8, .15)
		6:
			# Small rearward pneumatic jets launch the stamp.
			for i in [-1, 1]:
				var port1: Vector3 = point + (basis.x * (.118 * i) - basis.z * .079) * scale1
				var flow: Vector3 = (basis.y - basis.z * .62 + across * (.49 * i)).normalized()
				jet(port1, flow, .243, .732, Color("f5e1b5"), ramp, clock, .5 + i * .19, true)
		Spec.FLARE_FX:
			var mouth: Vector3 = bone.to_global(Z * Spec.FLARE_PORT)
			stage.glow(mouth, .562, Color("ff8624"), power, .297)
			if sample[3] and pose.jet > 0.:
				var age: float = clock - sample[3][3]
				var far := minf(Spec.FLARE_REACH, sample[3][6] + .28)
				for i in (25 if stage.fine else 12):
					var t := fposmod(age * 2.35 + i * .618, 1.)
					if t > age * 2.35:
						continue
					var spoke := across.rotated(aim, i * 2.4)
					var v := (aim * far + spoke * (.4 + .22 * sin(i * 17.))) * scale1
					var spark := mouth + v * t + Y * (.41 * t * t)
					stage.line(spark, spark - v * .068, .028, Color("ff9026"), 1. - t * t)
		9, 11:
			# Sable's shearing edges throw off fine incandescent filings.
			for i in 8:
				var u := fposmod(clock * 3.41 + .618 * i, 1.)
				var tooth := across * (.154 * sin(i * 4.6)) + basis.z * .145
				var drift := (across * (.216 * sin(7.4 * i)) - aim * .49 + basis.y * (.31 * cos(4.5 * i)))
				var start := point + (tooth + drift * u) * scale1
				stage.line(start, start - drift * .314, .037, color, power * (1. - u))
			stage.line(point + basis.y * .16, point - basis.y * .16, .15, color, ramp, Ignition.WIRE)
		10, 12:
			# Relay's induction coils vent in sequence along the housing.
			for i in 3:
				var u := fposmod(clock * 2.14 + i / 3., 1.)
				var radial := across.rotated(basis.z, TAU * u)
				var start := point + radial * .171
				var vent: Vector3 = start - basis.z * (.252 + u * .259)
				stage.line(start, vent, .142, color, power * (1.-u), Ignition.THROAT, cycle, u)
				stage.glow(start, .164, color, power * .73)


func render(bot, pose, clock: float, camera: Vector3):
	halo.visible = false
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
	if age < 1.:
		blast(wave, maxf(0., age * PULSE), wave[5])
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
		halo.visible = true
		halo.position = point
		halo.modulate = Color(color, power * .36)
		ribbon(point, color, power, kind, clock)
		charge(bone, point, aim, color, power, kind, pose, clock, bot.scale.y)
