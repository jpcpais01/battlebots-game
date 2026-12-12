extends RefCounted
# Log each audible contact on its actual simulation frame. During a replay
# reuse that take and world position, panned for the new camera.
const KICKS = preload("res://bout.gd").KICKS
const GRABS = preload("res://bout.gd").GRABS
var mix
var camera
var cues = []
var foot = [-1, -1]
var foot_at = [0., 0.]
var landed = [false, false]
var swung = [false, false]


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
	var side = camera.global_basis.x.dot(cue[1] - camera.global_position)
	var pitch = cue[3]
	var gain = cue[2]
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
	var name1 = event[2]
	var maker = a.kit[5 if name1 in KICKS else 3]
	if event[3] >= 0:
		emit("drive" + str(event[3]), a.pos, -9., mix.noise.randf_range(.94, 1.05), 2)
	else:
		emit("motor" + str(maker), a.pos, -18., mix.noise.randf_range(.91, 1.16), 0)


func motion(sim):
	if !mix.enabled:
		return
	for i in 2:
		var a = sim.fighters[i]
		var mass = clampf(133. / a.mass, .82, 1.23)
		# The release happens near the end of the windup. Interrupted moves
		# never play the sweep, misses never play the hit.
		if !swung[i] and a.state in sim.MOVES and a.clock >= a.entry - .048:
			swung[i] = true
			var kick = a.state in KICKS
			var whoosh = mix.variant("kick" if kick else "fist")
			var pitch = clampf((.213 if kick else .156) / a.exit, .82, 1.23)
			emit(whoosh, a.pos, -16. if a.state in GRABS else -12., pitch * mix.noise.randf_range(.94, 1.04))
		if !landed[i] and a.down >= 1. and a.air <= 0.:
			landed[i] = true
			emit(mix.variant("land"), a.pos, -4., mass * .97, 3)
			mix.reaction(.91)
		if a.state == "Down" and a.fall and a.fall.footfall >= 0:
			var j = a.fall.footfall
			var first = j == a.fall.first_boot
			emit(mix.variant("step"), a.feet[j], -17. if first else -20., mass * (.89 if first else 1.))
			foot_at[i] = sim.clock + .16
		if a.down < .1:
			landed[i] = false
		if (
			foot[i] >= 0
			and a.step < 0
			and a.down < .05
			and a.air <= 0.
			and sim.clock > foot_at[i]
			and a.broken[5] != foot[i]
			and a.state not in KICKS
		):
			var pace = minf(1., a.vel.length() * .58)
			var pitch = mass * [.96, 1.12, .91, 1.03][a.kit[5]] * mix.noise.randf_range(.95, 1.055)
			emit(mix.variant("step"), a.feet[foot[i]], -24. + pace * 6., pitch, 0)
			foot_at[i] = sim.clock + .21
		foot[i] = a.step


func impact(hit, defender, broken):
	if !mix.enabled:
		return
	var point = hit[6]
	var zone = hit[3]
	var move = hit[9]
	var blocked = hit[2] == "BLOCK"
	var force = clampf(hit[8] / 235., 0., 1.)
	var pitch = mix.noise.randf_range(.94, 1.07) * (1.13 - force * .24)
	if move in GRABS:
		emit("grip", point, -7., pitch, 2)
	else:
		var group = "block" if blocked else ("heavy" if hit[5] or hit[4] > 11. or force > .74 else "strike")
		emit(mix.variant(group), point, -8. + 4.8 * force, pitch, 3)
		# Resonance follows the actual part on a mixed build. Smaller plates
		# ring higher. A protected core sounds more muffled than a visor.
		var resonator = "shell" + str(defender.kit[zone])
		emit(
			resonator, point, -14. if zone == 2 else -10., pitch * [1.23, .87, .79, 1.04, 1.18, .97][zone], 2
		)
	# A powered hit discharges at the contact point. A miss only plays the drive.
	if !blocked:
		match hit[7]:
			0, 2:
				emit("fit", point, -13., .76, 1)
			1, 3:
				emit(mix.variant("snap", 3), point, -12., pitch, 1)
			4, 7:
				emit(mix.variant("vent", 3), point, -13., .79, 1)
			6:
				emit(mix.variant("land"), point, -10., .79, 2)
	if broken:
		emit(mix.variant("tear", 3), point, -6., pitch, 3)
	var roar = 1. if hit[5] or broken else clampf(hit[4] / 20., .07, .89)
	mix.reaction(roar)
