extends RefCounted

# A fighter keeps working between strikes. The two sides have independent
# timing, and the weight shift begins before the shoulder and searching
# glove follow it. All distances here are in chassis space. No render
# clock, random draw in a sample, or extra pose just for the camera.
const Spec = preload("res://spec.gd")
var timing := RandomNumberGenerator.new()
var breath := 0.
var breath_rate := 0.
var beat := 0.
var period := 0.
var aim := Vector3.ZERO
var weight := Vector3.ZERO
var compression := 0.
var roll := 0.
var turn := 0.
var pitch := 0.
var chin := 0.
var lift := 0.
var reach := 0.
var tired := 0.
var opening := 0.
var relax := 0.
var slack := 0.
var off_line := 0.
var paw := 0.
var loaded := 0.
var swing := 0.
var shoulder := 0.
var duck := 0.
var pull := 0.
var rib_cover := 0.
var parry := 0.
var cover := Vector2.ZERO
var prev_cover := Vector2.ZERO
var lower := 0.
var shift := 0.
var recovering := false
# Requested foot, supporting geometry and the rotating upper body do not
# change together. Front is the *last planted* lead, 0 left or 1 right.
var front := 0
var plan := 0
var frame := 1.
var switch_time := 0.
var look_again := 0.
var pivot := RandomNumberGenerator.new()


func _init(seed_value: int):
	pivot.seed = seed_value ^ 0x1596ed
	look_again = pivot.randf_range(.83, 2.45)
	timing.seed = seed_value
	breath = timing.randf_range(-PI, PI)
	breath_rate = timing.randf_range(2.44, 3.43)
	period = timing.randf_range(.27, .61)
	beat = timing.randf_range(0., period)
	off_line = timing.randf_range(-.9, .9)
	shoulder = timing.randf_range(-1., 1.)
	paw = timing.randf()


func read_feet(a, facing: Basis, dt: float, danger: bool, dist: float):
	if a.broken[5] >= 0 or a.down > 0. or a.air > .001 or a.held or a.grabbed or a.feet.is_empty():
		plan = front
		look_again = maxf(.77, look_again)
		return
	look_again = maxf(0., look_again - dt)
	var moving: bool = a.state in ["Angle", "Retreat", "Circle", "Step"]
	var free: bool = moving and !a.blend_kick and a.stun <= 0. and a.balance > .55 and a.unsteady < .42
	if plan != front:
		switch_time += dt
		# A change of lead is earned when the first landing actually
		# passes the other tread. A jam or early counter can spoil it.
		var stagger: float = facing.z.dot(a.feet[plan] - a.feet[front]) / a.height
		if a.step < 0 and stagger > .12:
			front = plan
			look_again = pivot.randf_range(2.42, 4.65)
		elif switch_time > .81 or (a.step < 0 and (!free or danger)):
			plan = front
			look_again = .83
	elif free and !danger and look_again <= 0. and a.step < 0:
		# Favour a change of lane on an exit, behind a turn, or to
		# shelter a damaged shin. A missing arm calls for the surviving
		# hand to take the lead. Re-evaluate only on clean double support.
		var drive: float = facing.z.dot(a.vel)
		var lateral: float = facing.x.dot(a.vel)
		var width := absf(lateral)
		var margin := smoothstep(1.71, 2.22, dist)
		var weak: int = a.broken[3] if a.broken[3] >= 0 else a.broken[4]
		var shin: float = a.mounts[5 - front] - a.mounts[4 + front]
		var open := .16 + .28 * smoothstep(.44, 1.77, width) + .23 * float(drive < -.38)
		open += .23 * float(lateral * (1 - 2*front) > .63) + .53 * shin
		open *= margin * (.49 + .51 * smoothstep(.36, 1.42, a.vel.length()))
		if weak >= 0:
			open = margin if weak == front else 0.
		if pivot.randf() < open:
			plan = 1 - front
			switch_time = 0.
		look_again = pivot.randf_range(.414, .999)
	# The shoulders follow the hips across the line and carry on
	# turning after touchdown. Keep the two hands independent through
	# square instead of instantly swapping poses on this frame.
	var goal := float(1 - 2*front)
	if plan != front:
		# A second step can be needed to clear square. Carry the turn
		# through that pickup without winding the chest back a second time.
		var phase: float = a.phase if a.step >= 0 else 0.
		goal *= minf(absf(frame), 1. - .94 * smoothstep(.17, .94, phase))
	frame = move_toward(frame, goal, dt * 6.7 * clampf(sqrt(135. / a.mass), .83, 1.14))


func advance(a, b, dt: float, threatening: bool, waiting: bool):
	prev_cover = cover
	if (a.down > 0. and (!a.fall or !a.fall.rising)) or a.air > .04:
		cover = Vector2.ZERO
		shift = 0.
		lower = 0.
		recovering = true
		return
	if recovering:
		weight = Vector3.ZERO
		opening = 0.
		roll = 0.
		turn = 0.
		pitch = 0.
		chin = 0.
		reach = 0.
		lift = 0.
		slack = 0.
		relax = 0.
		loaded = 0.
		duck = 0.
		pull = 0.
		rib_cover = 0.
		parry = 0.
		recovering = false
	var facing := Basis(Vector3.UP, a.yaw)
	var range_ratio: float = a.pos.distance_to(b.pos) / a.height
	read_feet(a, facing, dt, threatening or waiting, range_ratio)
	var close := 1. - smoothstep(1.63, 2.45, range_ratio)
	var pressure := smoothstep(.3, 2.4, -b.vel.dot(facing.z))
	var forward := clampf(a.vel.dot(facing.z) * .59, -1., 1.)
	var across := clampf(a.vel.dot(facing.x) * .63, -1., 1.)
	var demand := 1. - smoothstep(5., 74., a.energy)
	demand += .34 * (1. - smoothstep(0., 105., a.hp))
	tired = lerpf(tired, minf(1., demand), 1. - exp(-2.7 * dt))
	breath += breath_rate * (1. + .53 * tired) * dt
	beat += dt
	if beat >= period:
		beat -= period
		var quick := 1. if threatening or pressure > .61 else 0.
		period = timing.randf_range(.26, .64) * clampf(sqrt(a.mass / 134.) + .18 * tired - .14 * quick, .71, 1.34)
		# Change lanes without alternating mechanically. Prefer to clear
		# the line of an approaching shoulder, more so after a clean hit.
		var change := -.54 * off_line + timing.randf_range(-.84, .84)
		var away := -signf((b.vol[0][0] - a.pos).dot(facing.x))
		off_line = clampf(change + away * (.37 * pressure + .28 * a.strain), -1., 1.)
		shoulder = timing.randf_range(-1., 1.)
		paw = timing.randf() * (1. - .51 * tired)
	var phase := beat / period
	var spring := sin(PI * phase)
	var reset := float(waiting and !a.held and !a.grabbed)
	relax = lerpf(relax, reset, 1. - exp(-dt * (3.4 if waiting else 10.)))
	var ready: float = (1. - relax) * (1. - .86 * a.limp) * (1. - .7 * a.guard)
	var action := 1. if a.state in ["Step", "Angle", "Retreat", "Circle", "Block", "Feint"] else 0.
	opening = lerpf(opening, action, 1. - exp(-13. * dt))
	var free := opening * ready
	var urgency := minf(1., float(threatening) * .65 + pressure * .43 + a.strain * .52)
	var settle := 1. - exp(-9. * dt)
	var tension := clampf(close * .58 + urgency * .55 + a.guard * .85, 0., 1.)
	loaded = lerpf(loaded, tension, settle)
	var inhale := sin(breath)
	var pulse := spring * spring
	# A roll goes under the striking arm and comes out across the
	# opponent. A pull takes the head back over the rear heel. Residual
	# travel decays through the next pose, even on an early counter.
	var time: float = a.clock / maxf(.001, a.duration)
	var beat_out := smoothstep(.0, .34, time) * (1. - smoothstep(.55, 1., time))
	var respond := 1. - exp(-27. * dt)
	# Keep the free forearm between a returning blow and the visor
	# even as the driving arm folds back into the stance. The actual
	# glove still has to get there before the contact to make a block.
	var shield := Vector2.ZERO
	var bracing: bool = a.mind.shell_time > 0. and a.stun <= 0. and !a.held and !a.grabbed
	if bracing and a.mind.shell_arm >= 0:
		shield[a.mind.shell_arm] = 1.
	var snap := 1. - exp(-dt * (18. if bracing else 13.))
	cover = cover.lerp(shield, snap)
	shift = lerpf(shift, a.mind.evade if bracing else 0., snap)
	lower = lerpf(lower, a.mind.fold if bracing else 0., respond)
	duck = lerpf(duck, beat_out if a.state == "Roll" else 0., respond)
	pull = lerpf(pull, beat_out if a.state == "Pull" else 0., respond)
	var checking: bool = a.state == "Block"
	rib_cover = lerpf(rib_cover, a.mind.protect if checking else 0., respond)
	var catch := smoothstep(.0, .28, time) * (1. - smoothstep(.46, .83, time))
	parry = lerpf(parry, a.mind.parry * catch if checking else 0., respond)
	# Load the legs on entry and breathe out behind a high guard. In
	# the pocket the head can travel farther than the center of mass.
	aim = Vector3(
		(.083 * off_line + .052 * across) * free,
		(-.037 - .059 * loaded + .046 * pulse * (1. - .41 * tired)) * free - .253 * duck - .064 * pull,
		(.075 * forward + .074 * shoulder - .087 * pressure) * free - .218 * pull + .091 * duck
	)
	aim.x += shift * .087
	aim.y -= absf(shift) * .064
	weight = weight.lerp(aim, settle)
	compression = .034 * tired + a.strain * .043 - .015 * inhale * (1. + tired)
	roll = lerpf(roll, (-off_line * .136 - .092 * across) * free - .227 * shift, settle)
	turn = lerpf(turn, (.073 * frame + .192 * shoulder - .12 * across) * free, settle)
	var bow := (.085 + .087 * loaded + .072 * forward) * free + .098 * tired - .103 * relax
	pitch = lerpf(pitch, bow + .41 * duck - .529 * pull, lerpf(settle, respond, maxf(duck, pull)))
	chin = lerpf(chin, .083 * loaded - .051 * forward + .019 * inhale, settle)
	# The lead measures range and withdraws as the pocket collapses.
	# The other glove comes up to protect the open side.
	var showing := smoothstep(1.71, 2.24, range_ratio) * (1. - smoothstep(2.67, 3.6, range_ratio))
	var reach_aim := showing * (.08 + .197 * paw * pulse) - .102 * close
	reach = lerpf(reach, reach_aim * free, 1. - exp(-16. * dt))
	lift = lerpf(lift, (.13 * loaded - .117 * tired + .093 * shoulder) * free, settle)
	swing = lerpf(swing, .081 * sin(breath - 1.) + .078 * across, settle)
	slack = lerpf(slack, relax * (1. - .14 * pulse), settle)


# Use the actual helmet and socket, including compression, roll, slip and
# recoil. A fixed world-height guard leaves a ducking head behind its hands.
func glove(kit, face: Vector3, socket: Vector3, side: int, guard: float) -> Vector3:
	var lead := .5 - .5 * side * frame
	var arm: float = Spec.arm_scale[kit[3]]
	var pad: float = Spec.glove_size[kit[4]]
	var width := .141 + pad + lerpf(.024, .04, lead)
	# Rest the rear glove by the chin. The lead can hover lower
	# to probe the body line, then both rise when a threat arrives.
	var height := lerpf(-.264, -.386, lead)
	var depth := lerpf(.204, .405 + reach + .63 * (arm - 1.), lead)
	var goal := face + Vector3(side * width, height + lift * lerpf(.57, 1., lead), depth)
	# When the torso turns, let the upper arm follow the plate. A
	# jammed hand must stay in front of its own advancing shoulder.
	var elbow_room := socket + Vector3(-side * .128, lerpf(.138, .039, lead), arm * lerpf(.415, .56, lead))
	goal = goal.lerp(elbow_room, .27)
	var shell := face + Vector3(side * (.065 + .82 * pad), lerpf(-.093, -.061, lead), .319 + .031 * lead)
	if rib_cover > .001:
		shell += Vector3(.126 * side, -.495, -.083) * rib_cover
	if parry * side > 0.:
		# Meet the approaching wrist before it reaches the face. The
		# opposite glove stays home to catch a change of line.
		shell += Vector3(-.106 * side, -.056, .304 * arm) * absf(parry)
	if kit[1] == 3:
		shell.z += .063
	goal = goal.lerp(shell, guard)
	goal.z = maxf(goal.z, socket.z + .249 * arm)
	if slack > .001:
		# During the count keep eyes on the opponent but drop the elbows,
		# letting the hands hang and swing with the walk to neutral.
		var hang := socket + Vector3(side * (.139 + swing), -arm * (.78 - side * swing), .29 + side * swing)
		goal = goal.lerp(hang, slack)
	return goal


func cover_hand(kit, face: Vector3, socket: Vector3, side: int) -> Vector3:
	var pad: float = Spec.glove_size[kit[4]]
	var shield = face + Vector3(side * (pad + .028), -.016, .302)
	shield += Vector3(.105 * side, -.567, -.069) * lower
	shield.z = maxf(shield.z, socket.z + .216)
	return shield
