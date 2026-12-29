extends RefCounted
# Log each audible contact on its actual simulation frame. During a replay
# reuse that take and world position, panned for the new camera.
const Spec = preload("res://spec.gd")
const KICKS = preload("res://bout.gd").KICKS
const GRABS = preload("res://bout.gd").GRABS
var mix
var camera
var cues = []
var foot = [-1, -1, -1, -1]
var foot_at = [0., 0., 0., 0.]
var shell_down = [false, false, false, false]
var landed = [false, false, false, false]
var flared = [false, false, false, false]
var swung = [false, false, false, false]
var prior_speed = [0., 0., 0., 0.]
var scuff_at = [0., 0., 0., 0.]


func _init(sound, cam):
	mix = sound
	camera = cam


func emit(key, pos, db, pitch, priority = 1):
	if !mix.enabled:
		return
	var cue = [key, pos, db, pitch, priority]
	cues.append(cue)
	trigger(cue, false)


func trigger(cue, slowed):
	# Re-evaluate the perspective for each shot, including handheld AR.
	# Clamp distance rolloff so a far placement remains intelligible.
	var ray = cue[1] - camera.global_position
	var distance = ray.length()
	var side = camera.global_basis.x.dot(ray) * 5. / maxf(2., distance)
	var pitch = cue[3]
	var gain = cue[2] + clampf((6. - distance) * .66, -4., 1.7)
	if slowed:
		pitch *= .63
		gain -= 1.5
	mix.play(cue[0], gain, pitch, side, cue[4])


func replay_frame(frame):
	if !frame:
		return
	for cue in frame:
		if cue[4] > 0:
			trigger(cue, true)


func take():
	if cues.is_empty():
		return null
	var out = cues
	cues = []
	return out


func wind(a, event):
	var i = event[1]
	swung[i] = false
	flared[i] = false
	var name1 = event[2]
	var slot = 5 if name1 in KICKS else 3
	if name1 == "Head ram":
		slot = 0
	elif name1 == "Shoulder drive":
		slot = 1
	var maker = a.kit[slot]
	if event[3] >= 0:
		var rate = clampf(preload("res://bout.gd").MOVES[name1][0] / a.entry, .86, 1.19)
		emit("drive" + str(event[3]), a.pos, -9., rate * mix.noise.randf_range(.97, 1.03), 2)
	else:
		var tension = clampf(a.energy * .01, 0., 1.)
		var pitch = (.83 + tension * .24) * mix.noise.randf_range(.92, 1.08)
		emit("motor" + str(maker), a.pos, -15. - 4. * tension, pitch, 0)


func motion(sim):
	mix.booth.observe(sim, mix.can_comment())
	if !mix.enabled:
		return
	mix.suspense = sim.count.tension() if sim.count else 0.
	for event in sim.events:
		if event[0] == "count":
			mix.call_number(event[2], !sim.team)
		elif event[0] == "up":
			mix.comeback(event[2])
	for i in sim.fighters.size():
		var a = sim.fighters[i]
		var mass = clampf(133. / a.mass, .82, 1.23)
		# Short tread squeaks only on a planted pivot or hard deceleration.
		var speed = a.vel.length()
		var braking = prior_speed[i] - speed
		prior_speed[i] = speed
		if (
			sim.clock > scuff_at[i] and a.down < .02 and a.air <= 0.
			and a.step == -1 and a.state not in KICKS and a.broken[5] < 0
			and (braking > .36 or absf(a.turn_rate) > 2.8)
		):
			emit(mix.variant("skid"), a.pos, -24. + minf(6., speed * 2.2), mass, 0)
			scuff_at[i] = sim.clock + .54
		# The release happens near the end of the windup. Interrupted moves
		# never play the sweep, misses never play the hit.
		if !swung[i] and a.state in sim.MOVES and a.clock >= a.entry - .048:
			swung[i] = true
			var kick = a.state in KICKS
			var whoosh = mix.variant("kick" if kick or a.state == "Shoulder drive" else "fist")
			var pitch = clampf((.213 if kick else .156) / a.exit, .82, 1.23)
			var gain = -18. if a.state in GRABS else (-14. if a.state == "Jab" else -11.)
			if a.state in ["Shoulder drive", "Head ram"]:
				gain -= 5.
				pitch *= .76
			elif a.state == "Elbow":
				pitch *= 1.14
			emit(whoosh, a.pos, gain, pitch * mix.noise.randf_range(.94, 1.04))
		if a.effect == Spec.FLARE_FX and !flared[i] and a.pose.jet > 0.:
			flared[i] = true
			emit("flare",a.vol[0][sim.striking_slot(a)],-6.,clampf(.61/a.exit,.78,1.35),3)
		if a.state == "Down" and a.fall and !shell_down[i] and a.fall.first_pad >= 0:
			# A shoulder can hit either side of the main landing thud.
			shell_down[i] = true
			var closing = a.fall.closing_speed
			if closing > 1.8:
				var slot = a.fall.first_shell
				var point = a.vol[0][0 if slot == 0 else 1]
				emit("shell" + str(a.kit[slot]), point, -22. + minf(9., closing), mass * .81, 1)
		if !landed[i] and a.down >= 1. and a.air <= 0.:
			landed[i] = true
			var speed_y = a.fall.impact_speed if a.fall else 4.5
			var weight = clampf(speed_y * a.mass / 660., .52, 1.16)
			emit(mix.variant("land"), a.pos, -10. + 6. * weight, mass * .97, 3)
			if a.fall and a.fall.skid > 1.1:
				emit(mix.variant("skid"), a.pos, -18. + a.fall.skid, mass * .74, 1)
			mix.reaction(.91)
		if a.state == "Down" and a.fall and a.fall.impact_cue > 0.:
			emit(mix.variant("land"), a.pos, -24. + 27.*a.fall.impact_cue, mass*1.09, 1)
		if a.state == "Down" and a.fall and a.fall.footfall >= 0:
			var j = a.fall.footfall
			var first = j == a.fall.first_boot
			emit(mix.variant("step"), a.feet[j], -17. if first else -20., mass * (.89 if first else 1.))
			foot_at[i] = sim.clock + .16
		if a.down < .1:
			landed[i] = false
			shell_down[i] = false
		if (
			foot[i] >= 0
			and a.step < 0
			and a.down < .05
			and a.air <= 0.
			and sim.clock > foot_at[i]
			and a.broken[5] != foot[i]
			and a.state not in KICKS
		):
			var pace = minf(1., speed * .58)
			var pitch = mass * [.96, 1.12, .91, 1.03, 0., .937, 1.08][a.kit[5]] * mix.noise.randf_range(.95, 1.055)
			var gain = -24. + pace * 6. / mass
			if a.broken[5] >= 0:
				gain += 5. + minf(3., a.sink_speed * 2.)
				pitch *= .88
			emit(mix.variant("step"), a.feet[foot[i]], gain, pitch, 0)
			foot_at[i] = sim.clock + .21
		foot[i] = a.step


func impact(hit, defender, broken):
	if !mix.enabled:
		return
	var point = hit[6]
	var zone = hit[3]
	var move = hit[9]
	var blocked = hit[2] in ["BLOCK", "CHECK"]
	var clash = hit[2] == "CLASH"
	var force = clampf(hit[8] / 260., 0., 1.)
	# Shear can be high on a long brush with little normal impulse.
	var shear = 0.
	if hit.size() > 12:
		shear = hit[12].slide(hit[11]).length() / maxf(.01, hit[12].length())
	var pitch = mix.noise.randf_range(.94, 1.07) * (1.13 - force * .24)
	if move in GRABS:
		emit("grip", point, -7. if move == "Throw" else -10., pitch, 2)
	else:
		var group = "strike"
		if blocked:
			group = "block"
		elif clash:
			group = "clash"
		elif shear > .84 and force < .49:
			group = "skim"
		elif hit[5] or hit[4] > 11. or force > .74:
			group = "heavy"
		var gain = -13. + 9. * sqrt(force) - (1.7 if blocked else 0.)
		emit(mix.variant(group), point, gain, pitch * (.91 if move in KICKS else 1.), 3)
		# Couple the shoulder into the chassis, or ring the shell of
		# the helmet. Only a physical impact excites this second layer.
		if move == "Shoulder drive":
			emit(mix.variant("land"), point, gain - 6., pitch * .86, 1)
		elif move == "Head ram":
			emit(mix.variant("clash"), point, gain - 6., pitch * 1.16, 1)
		# A cracked panel rings less brightly. A lost panel exposes a
		# shorter, higher frame resonance and no longer sustains a note.
		var resonator = "shell" + str(defender.kit[zone] if defender.kit[zone] != Spec.FLARE else 0)
		var remaining = hit[14] if hit.size() > 14 else defender.parts[zone]
		var intact = clampf(remaining / defender.durability[zone], 0., 1.)
		var ring = pitch * [1.23, .87, .79, 1.04, 1.18, .97][zone]
		if intact <= 0. and !broken:
			emit(mix.variant("clash"), point, gain - 7., ring * 1.12, 1)
		else:
			var tone = -17. + intact * 4. + force * 3. - (3. if zone == 2 else 0.)
			emit(resonator, point, tone, ring * (.9 + .1 * intact), 2)
	# Keep mechanical actuation in windup and discharge at contact. A
	# guarded Arc Flash or Pile Driver still transfers power to the guard.
	if hit[7] >= 0 and (!blocked or hit[7] in [1, 2, 9, Spec.FLARE_FX]):
		var level = -14. + 4. * force - (4. if blocked else 0.)
		emit("release" + str(hit[7]), point, level, pitch, 2)
	if broken:
		emit(mix.variant("tear", 3), point, -7., pitch, 3)
	var roar = 1. if hit[5] or broken else clampf(hit[4] / 20., .07, .89)
	mix.reaction(roar)
