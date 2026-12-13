extends RefCounted

const Integrity = preload("res://integrity.gd")
enum { REDLINE, HELIX, HAMMERFALL, FREIGHT_TRAIN, BLACKOUT, UNDERTOW }
const NAMES = ["Redline", "Helix", "Hammerfall", "Freight Train", "Blackout", "Undertow"]
const DESCRIPTIONS = [
	"Six rapid punches into a launch uppercut",
	"Low sweep, reverse hook, spinning high kick",
	"Double body shot into an overhead smash",
	"Lead elbow, head ram, full shoulder charge",
	"Rising knee into a wide knockout hook",
	"High kick into a crushing heel stamp"
]
# Upward jet, crescent, falling fragments, pressure front, discharge, ground wave.
const PULSES = [4, 5, 2, 0, 1, 6]
const COLORS = ["ff9056", "5be5fc", "ffca63", "a6cdff", "ca9aff", "65e3b2"]
# Motion, aim zone, side, load, drive, reset, closing distance. Timings
# run on the simulation clock. The contact frame is never preselected.
const ROUTES = [
	[
		["Jab", 1, -1, .10, .105, .055, 1.41],
		["Cross", 2, 1, .06, .095, .045, 1.36],
		["Jab", 0, -1, .05, .095, .04, 1.36],
		["Cross", 1, 1, .05, .095, .04, 1.36],
		["Jab", 2, -1, .05, .09, .04, 1.36],
		["Cross", 1, 1, .05, .095, .055, 1.36],
		["Uppercut", 0, -1, .315, .167, .47, 1.23]
	], [
		["Low kick", 5, 1, .15, .16, .225, 1.53],
		["Hook", 1, -1, .12, .15, .125, 1.29],
		["Cyclone Kick", 0, 1, .37, .23, .51, 1.39]
	], [
		["Hook", 2, 1, .14, .16, .11, 1.28],
		["Hook", 2, -1, .105, .145, .105, 1.28],
		["Pile Driver", 0, 1, .42, .20, .48, 1.26]
	], [
		["Elbow", 1, -1, .14, .16, .12, 1.12],
		["Head ram", 0, 1, .13, .16, .13, .93],
		["Shoulder drive", 1, 1, .34, .25, .48, .82]
	], [
		["Rocket Knee", 2, -1, .24, .20, .26, .85],
		["Hook", 0, 1, .32, .195, .49, 1.24]
	], [
		["High kick", 0, 1, .25, .17, .27, 1.48],
		["Quake Stomp", 5, -1, .38, .22, .45, 1.29]
	]
]
# Forward, lateral, vertical exit speeds. Negative vertical impulses
# collapse the suspension, positive ones use the ballistic fall solver.
const EXIT = [
	Vector3(2.64, .12, 4.93), Vector3(1.64, -3.74, 1.84),
	Vector3(1.17, .25, -5.2), Vector3(5.1, -.53, 1.43),
	Vector3(2.1, -3.42, 0.), Vector3(.69, 1.54, -3.83)
]
var owner: int
var index: int
var beat := -1
var wait_time: float
var elapsed := 0.
var landed := 0


static func chance(hp: float, zone: int, force: float) -> float:
	var threshold = Integrity.CAPACITY * .3
	if hp >= threshold:
		return 0.
	var danger = 1. - hp / threshold
	var priority = [.99, .61, .82, .22, .13, .31][zone]
	return priority * (.42 + .48 * danger) * pow(clampf(force, 0., 1.), 1.14)


static func available(sim, a, id):
	for step in ROUTES[id]:
		var side = int(step[2] > 0)
		if !sim.can_execute(a, step[0], side):
			return false
		if step[0] in sim.PUNCHES and !Integrity.attached(a.broken, 4, side):
			return false
	return true


func _init(sim, who, id):
	owner = who
	index = id
	var a = sim.fighters[owner]
	var b = sim.fighters[1 - owner]
	wait_time = .34 if a.state in sim.KICKS else .205
	# Allow a long range opener to retract while the attacker steps in.
	wait_time += .24 if index == BLACKOUT else 0.
	wait_time += clampf((a.pos.distance_to(b.pos) - 1.7) * .32, 0., .45)
	if b.state != "Stagger":
		sim.transition(b, "Stagger", 4.)
	b.counter = 0.
	a.counter = 0.


func final_blow():
	return beat == ROUTES[index].size() - 1


func advance(sim, dt):
	var a = sim.fighters[owner]
	elapsed += dt
	wait_time -= dt
	if beat < 0:
		# Don't start punching through empty air after a hard opening
		# hit. Let traction brake the recoil and power the pursuit.
		var gap = a.pos.distance_to(sim.fighters[1 - owner].pos)
		var ready = ROUTES[index][0][6] * a.height + .31
		if wait_time > .00001 or (gap > ready and elapsed < 1.15):
			return
	if beat >= 0 and a.clock + .00001 < a.duration:
		return
	if final_blow():
		# The final sweep missed. Leave both participants free to respond.
		var b = sim.fighters[1 - owner]
		sim.transition(b, "Step", .18)
		b.blend_from = b.pose
		b.blend_time = .16
		sim.finishing = null
		return
	beat += 1
	var step = ROUTES[index][beat]
	sim.attack(owner, step[0])
	a.zone = step[1]
	a.side = step[2]
	a.entry = step[3]
	a.exit = step[4]
	a.recover = step[5]
	a.duration = a.entry + a.exit + a.recover
	a.blend_from = a.pose
	a.blend_time = minf(a.entry, .103)
	a.flow = true
	a.effort = 1.12 if final_blow() else .96
	a.curve = 1.19 if final_blow() else 1.
	a.cast = 0.
	a.bias = Vector3.ZERO


func approach(sim, a, b, distance):
	var step = ROUTES[index][maxi(0, beat)]
	var gap = step[6] * a.height
	if beat >= 0 and !a.connected:
		a.aim = b.vol[0][sim.target_slot(b, a.zone)]
		if final_blow() and index == FREIGHT_TRAIN:
			# Load the rear foot, then close the pocket on the drive.
			gap += .27 * (1. - smoothstep(.02, a.entry * .64, a.clock))
	# Give the boots time to brake on the approach and to follow the
	# target after an impact. An undamped gap controller drives past
	# the target, then reverses direction halfway through the combo.
	var axis = (b.pos - a.pos).normalized()
	var closing = (a.vel - b.vel).dot(axis)
	var brake = clampf(closing * .089, -.12, .29)
	return clampf((distance - gap - brake) * 9.5, -1.85, 3.65)


func launch(a, b, fence_radius):
	var axis = (b.pos - a.pos).normalized()
	var exit = EXIT[index] * clampf(sqrt(a.mass / b.mass), .88, 1.13)
	var lateral = axis.cross(Vector3.UP)
	# If the shoulder would send the opponent directly into the fence,
	# carry some of the horizontal energy along it instead.
	var out = axis * exit.x + lateral * exit.y
	var edge = b.pos.normalized()
	if b.pos.length() > fence_radius - 2.4 and out.dot(edge) > 0.:
		var tangent = edge.cross(Vector3.UP)
		out = out.slide(edge) + tangent * (.7 if out.dot(tangent) >= 0. else -.7) * out.dot(edge)
	b.vel = out
	b.sink_speed = maxf(0., -exit.z)
	return out + Vector3.UP * exit.z
