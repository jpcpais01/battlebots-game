extends RefCounted
const Spec = preload("res://spec.gd")
const Integrity = preload("res://integrity.gd")
const Knockdown = preload("res://knockdown.gd")
const Articulation = preload("res://articulation.gd")
const Stance = preload("res://stance.gd")
const Ringcraft = preload("res://ringcraft.gd")
const BodyContact = preload("res://body_contact.gd")
const Interception = preload("res://interception.gd")
const TieUp = preload("res://tie_up.gd")
const Rig = preload("res://rig.gd")
const Y = Vector3.UP
# Load, drive, recover, energy cost, desired engagement range, effective
# striking mass fraction, arc width and vertical dip. Range guides footwork only.
const MOVES = {
	"Jab": [.117, .141, .233, 6, 1.81, .074, .05, 0.],
	"Cross": [.223, .159, .323, 11, 1.83, .116, .08, .04],
	"Hook": [.247, .201, .328, 13, 1.61, .14, .67, .042],
	"Uppercut": [.276, .19, .39, 15, 1.58, .15, .197, .61],
	"Body hook": [.211, .193, .314, 11, 1.485, .124, .547, .29],
	"Overhand": [.315, .212, .399, 16, 1.76, .157, .414, -.36],
	"Low kick": [.246, .212, .348, 13, 1.77, .16, .51, 0.],
	"Body kick": [.29, .226, .406, 16, 1.779, .177, .673, 0.],
	"Push kick": [.249, .198, .376, 12, 1.839, .188, .083, 0.],
	"High kick": [.354, .238, .468, 19, 1.69, .2, .748, 0.],
	"Shoulder drive": [.257, .254, .423, 16, 1.13, .372, 0., 0.],
	"Head ram": [.213, .194, .362, 12, 1.08, .208, 0., 0.],
	"Elbow": [.198, .218, .379, 11, 1.392, .157, 0., 0.],
	"Clinch": [.217, .241, .614, 13, 1.32, .08, 0., 0.],
	"Throw": [.303, .237, .716, 21, 1.34, .173, 0., 0.],
	"Piston Punch": [.295, .166, .437, 21, 2.14, .186, .035, 0.],
	"Arc Flash": [.218, .156, .339, 16, 1.83, .12, .554, .354],
	"Pile Driver": [.398, .252, .513, 24, 1.62, .24, .194, -.609],
	"Lance Strike": [.245, .149, .397, 18, 2.27, .125, 0., 0.],
	"Solar Flare": [.275, .615, .32, 21, 2.45, .029, .116, .0],
	"Rocket Knee": [.284, .221, .436, 20, 1.43, .217, .09, 0.],
	"Cyclone Kick": [.325, .241, .389, 17, 1.8, .18, .943, 0.],
	"Quake Stomp": [.363, .237, .437, 21, 1.75, .244, .09, 0.],
	"Crosscut": [.298, .217, .425, 21, 1.77, .149, .616, -.31],
	"Lift Hook": [.234, .207, .368, 20, 1.58, .135, .274, .514],
	"Reap Kick": [.286, .253, .443, 20, 1.67, .142, .82, 0.],
	"Axe Heel": [.36, .299, .49, 24, 1.51, .197, .22, 0.],
	"Comet Heel": [.345, .217, .471, 19, 1.94, .163, .032, 0.]
}
const KICKS = ["Low kick", "Body kick", "High kick", "Push kick", "Rocket Knee", "Cyclone Kick", "Quake Stomp", "Comet Heel", "Reap Kick", "Axe Heel"]
const PUNCHES = Rig.BOXING
# Existing rig shape indices on the left side. Right-side links are nine
# places later. The single helmet belongs to neither arm.
const INSIDE = {"Shoulder drive": 4, "Head ram": 0, "Elbow": 5}
const GRABS = ["Clinch", "Throw"]
const Finisher = preload("res://finisher.gd")
var finishers = [0, 0]
var fence_radius := Spec.FENCE
var sky
var finishing: Finisher
var finish_rng = RandomNumberGenerator.new()
var finished_by = -1
var fighters = []
# Even slots share the player's corner. Keep intent distinct from the body
# actually intercepted by a sweep, including throughout follow-through.
var targets = [1, 0, 3, 2]
var team
var held_index = -1
const StandingCount = preload("res://standing_count.gd")
var count: StandingCount
var recovery_rng = RandomNumberGenerator.new()
var seconds = 0.
var result = -1
var cause = ""
var finish_move = ""
var finish_zone = -1
var outcomes = RandomNumberGenerator.new()
var events = []
var advice = ""
var rival_advice := ""
var rival_until := 0.
var until = 0.
var rand = RandomNumberGenerator.new()
var clock = 0.
var grip = -1
var grip_time = 0.
var grip_span = 0.
var clearance = 1.598
# Keep footwork choices independent of the hit/decision RNG.
var steps = RandomNumberGenerator.new()
# Independent of decisions and damage. Sample once per intention, never
# once per frame. A replay or a dry pose query consumes no random draws.
var execution = RandomNumberGenerator.new()


func _init(pair, game_seed, upgrade = -1):
	assert(pair.size() == 2 or (pair.size() == 4 and upgrade < 0))
	if pair.size() == 4:
		team = preload("res://teams.gd").new(game_seed)
	if upgrade >= 0:
		sky = preload("res://sky_duel.gd").new(game_seed, upgrade)
		fence_radius = sky.RADIUS
	rand.seed = game_seed
	finish_rng.seed = game_seed ^ 0x47cf1
	finishers[1] = posmod(game_seed, Finisher.NAMES.size())
	recovery_rng.seed = game_seed ^ 0x62cd913
	outcomes.seed = game_seed ^ 0x7d6a53
	steps.seed = game_seed ^ 0x37a6
	execution.seed = game_seed ^ 0x7531ca
	for i in pair.size():
		var kit = pair[i]
		var stats = Spec.stats(kit)
		var hp = []
		for j in 6:
			hp.append(Spec.part_health(j, kit[j]))
		var a = {
			"kit": kit.duplicate(),
			"stats": stats,
			"mass": float(stats[4]),
			"height": stats[5] / 192.,
			"pos": Vector3(-1.75 if !i else 1.75, 0, 0),
			"vel": Vector3.ZERO,
			"yaw": PI * .5 if !i else -PI * .5,
			"spin_vel": 0.,
			"turn_rate": 0.,
			"drive": Vector3.ZERO,
			"pressure": Vector3.ZERO,
			"lean": Vector3.ZERO,
			"lean_vel": Vector3.ZERO,
			"load_rate": Vector3.ZERO,
			"stride_twist": 0.,
			"stride_rate": 0.,
			"turn_lag": 0.,
			"lag": Vector3.ZERO,
			"lag_vel": Vector3.ZERO,
			"last_vel": Vector3.ZERO,
			"slip_rate": 0.,
			"guard_rate": 0.,
			"stroke": Vector3.ZERO,
			"entry_plan": Vector2.ZERO,
			"motor": {},
			"body": Articulation.new(),
			"stance": Stance.new(game_seed ^ (0x4ab79d * (i + 1))),
			"mind": Ringcraft.new(game_seed ^ (0x83a10f * (i + 1))),
			"limp": 0.,
			"preload_time": 0.,
			"hop_wait": 0.,
			"launch": Vector3.ZERO,
			"twist": 0.,
			"air": 0.,
			"vy": 0.,
			"balance": 1.,
			"hp": Integrity.CAPACITY,
			"strain": 0.,
			"score": 0.,
			"mounts": PackedFloat32Array([1., 1., 1., 1., 1., 1.]),
			"energy": 100.,
			"parts": hp,
			"durability": hp.duplicate(),
			"state": "Step",
			"clock": 0.,
			"duration": rand.randf_range(.43, .64),
			"side": -1,
			"zone": 0,
			"aim_side": -1,
			"connected": false,
			"strike_stop": 1.,
			"aim": Vector3.ZERO,
			"sight": Vector3.ZERO,
			"bias": Vector3.ZERO,
			"curve": 1.,
			"effort": 1.,
			"cast": 0.,
			"catch_step": Vector3.ZERO,
			"load_error": 0.,
			"mass_offset": Vector3.ZERO,
			"mass_rate": Vector3.ZERO,
			"stun": 0.,
			"down": 0.,
			"guard": 0.,
			"prev_guard": 0.,
			"slip": 0.,
			"chain": 0,
			"range_bias": 0.,
			"link_at": INF,
			"flow": false,
			"momentum": 0.,
			"knocks": 0,
			"hits": 0,
			"last": -1,
			"counter": 0.,
			"orbit": 1. if steps.randf() > .5 else -1.,
			"advance": steps.randf_range(.58, 1.09),
			"lateral": steps.randf_range(.16, 1.06),
			"opening_delay": steps.randf_range(0., .205),
			"strikes": 0,
			"impact": Vector3.ZERO,
			"impact_vel": Vector3.ZERO,
			"transmitted": Vector3.ZERO,
			"unsteady": 0.,
			"reach_back": Vector3.ZERO,
			"sink": 0.,
			"sink_speed": 0.,
			"guard_flex": Vector3.ZERO,
			"guard_vel": Vector3.ZERO,
			"guard_side": -1,
			"follow": {},
			"stop_time": 0.,
			"rest": 0.,
			"fall_side": 0.,
			"held": false,
			"feet": [],
			"heel": Vector2.ZERO,
			"start_heel": 0.,
			"hoist": Vector2.ZERO,
			"step": -1,
			"phase": 0.,
			"pose": {},
			"vol": [],
			"prev": [],
			"cool": [rand.randf_range(1.3, 3.8), rand.randf_range(1.7, 4.4)],
			"last_move": "",
			"inside_at": 0.,
			"feint_at": 0.,
			"seen_feint": 0.,
			"effect": -1,
			"shock": 0.,
			"seen": 0,
			"blend_from": {},
			"blend_time": 0.,
			"blend_start": 0.,
			"blend_kick": false,
			"carry_boot": Vector3.ZERO,
			"fall_span": 0.,
			"fall": null,
			"down_time": 0.,
			"grabbed": false,
			"wrestle": null,
			"is_counter": false,
			"broken": [-1, -1, -1, -1, -1, -1],
			"entry": 0.,
			"exit": 0.,
			"coast": 0.,
			"recover": 0.
		}
		if team:
			a.pos = Vector3(-2.16 if i % 2 == 0 else 2.16, 0., -1.32 if i < 2 else 1.32)
			a.yaw = (PI * .5 if i % 2 == 0 else -PI * .5) + (.17 if i >= 2 else -.17) * (1 if i % 2 == 0 else -1)
		if sky:
			sky.equip(a, i)
		fighters.append(a)
		Rig.plant(a, 0.)
		a.pose = sample(a)
		a.body.orient(a.pose, 0.)
		a.vol = Rig.shapes(a)
		a.prev = a.vol
		a.mass_offset = Rig.mass_offset(a, a.vol)


func call_coach(text, corner = 0):
	if corner == 1:
		rival_advice = text
		rival_until = seconds + 5.
		return
	advice = text
	until = seconds + 5.


func pick(actions):
	var sum = 0.
	for key in actions:
		sum += actions[key]
	var roll = rand.randf() * sum
	for key in actions:
		roll -= actions[key]
		if roll < 0.:
			return key
	return "Jab"


func transition(a, name1, length):
	# Keep the interrupted pose as the start of the flinch. The collision
	# volumes and replay use the same blended frame as the renderer.
	a.motor.clear()
	a.stroke = Vector3.ZERO
	a.opening_delay = 0.
	if name1 == "Step":
		a.advance = steps.randf_range(.72, 1.12)
		a.lateral = steps.randf_range(.07, .97)
	a.flow = false
	a.link_at = INF
	if name1 == "Down":
		a.body.reset()
	if name1 in ["Stagger", "Down"]:
		a.chain = 0
		a.counter = 0.
	var falling_boot = a.blend_kick and a.clock < a.blend_time
	a.blend_kick = false
	a.blend_start = 0.
	if a.state == "Feint" and a.clock < .36:
		a.blend_from = a.pose
		a.blend_time = .108
	elif (MOVES.has(a.state) or a.state == "Check" or falling_boot) and a.clock < a.duration and name1 == "Stagger":
		a.blend_from = a.pose
		a.blend_time = Rig.STAGGER_BLEND
		a.blend_kick = falling_boot or ((a.state in KICKS or a.state == "Check") and a.clock >= Rig.lift_time(a) and a.clock < Rig.reset_time(a))
		if a.blend_kick:
			var j = 0 if a.side > 0 else 1
			a.blend_pivot = angle_difference(a.foot_yaw[j], a.yaw + a.pose[j * 8 + 7].y)
			# The boot may be grazing the deck a metre from its anchor.
			# Account for the entire return path, including a checked low kick.
			var ankle = a.pose[14 if a.side > 0 else 6]
			var anchor = Basis(Y, -a.yaw) * (a.feet[1 - j] - a.pos) / a.height
			a.blend_time += .066 * smoothstep(.45, 1.91, ankle.distance_to(anchor))
			length = maxf(length, a.blend_time + .005)
	else:
		a.blend_from = {}
		a.blend_time = 0.
	a.carry_boot = Vector3.ZERO
	a.clock = 0.
	a.state = name1
	a.duration = length
	if name1 == "Check":
		# Shift load to one tread, raise the shield, then reserve
		# time for a controlled landing even on a missed read.
		var landing = 0. if a.step < 0 else a.step_time * (1. - a.phase)
		a.entry = maxf(.115, landing / Rig.LIFT_START)
		a.exit = maxf(.086, length - .226 - a.entry)
		a.energy = maxf(0., a.energy - 3.)
	a.connected = false
	a.strike_stop = 1.
	a.coast = 0.
	a.stop_time = 0.
	a.follow.clear()
	a.effect = -1
	a.grabbed = false
	a.wrestle = null


func arm_range(a, distance):
	# A compact arm needs room to close. Cap any extra standoff at the
	# actual length gained across both links, even for long-range moves.
	var scale = Spec.arm_scale[a.kit[3]]
	return minf(distance * a.height * scale, (distance + scale - 1.) * a.height)


# Read the space the opponent is giving up, with a short prediction
# horizon. Neither fighter knows the other's next decision.
func projected_gap(a, b, d):
	var retreat = (b.pos - a.pos).normalized().dot(b.vel - a.vel)
	return d + clampf(retreat * .094, -.19, .24)


# Collapsing the gap is a gamble. Reach and the opponent's movement
# matter more than being nominally within a move's maximum range.
func inside_options(pool, a, b, gap, answer):
	if a.balance < .48 or a.energy < 11. or seconds < a.inside_at or a.broken[5] >= 0:
		return
	var advancing = maxf(0., (a.vel - b.vel).dot((b.pos - a.pos).normalized()))
	var setup = 1.45 if a.state == "Feint" else 1.
	var crowded = 1. - smoothstep(1.56, 2.03, gap / a.height)
	var cornered = smoothstep(fence_radius - 2.43, fence_radius - 1.68, a.pos.length())
	var mass = clampf(a.mass / b.mass, .74, 1.36)
	var arm = a.mounts[0] > 0. or a.mounts[1] > 0.
	if arm and a.parts[1] > 0. and gap < 2.19 * a.height:
		# A braced shoulder can displace a guard or make room off the fence.
		var drive = 7. + 13. * b.guard + 11. * cornered + minf(6., advancing * 3.)
		pool["Shoulder drive"] = drive * mass * setup * a.balance
	if arm and crowded > 0.:
		var cut = 20. + (15. if answer else 0.) + 12. * absf(b.slip)
		pool["Elbow"] = cut * setup * crowded * Spec.arm_scale[a.kit[3]]
	if a.parts[0] > 0. and a.parts[2] > 0. and gap < 1.83 * a.height:
		var shell = a.parts[0] / a.durability[0]
		var opening = 1. - .61 * b.guard
		pool["Head ram"] = (22. + 12. * a.chain) * shell * opening * crowded * setup


func striking_slot(a):
	var side = 9 if a.side > 0 else 0
	if a.state in INSIDE:
		return INSIDE[a.state] + (0 if a.state == "Head ram" else side)
	return 7 + side


func working_fist(a):
	# A missing arm and the opposite missing glove leave only a bare cuff.
	return Integrity.attached(a.broken, 4, 0) or Integrity.attached(a.broken, 4, 1)


func can_execute(a, move, side = -1):
	if move in KICKS:
		return a.broken[5] < 0
	if move in GRABS:
		return a.broken[5] < 0 and a.broken[3] < 0 and a.broken[4] < 0
	if move == "Head ram":
		return true
	var joint = 3 if move in PUNCHES or move in INSIDE else 4
	if side < 0:
		return joint == 3 or working_fist(a)
	return Integrity.attached(a.broken, joint, side)


func choose(i, d):
	if sky and sky.think(self, i, d):
		return
	var a = fighters[i]
	var b = fighters[targets[i]]
	var s = a.stats
	if team and team.prepare(self, i, d):
		return
	var instruction = advice if i % 2 == 0 else rival_advice
	var active = seconds < (until if i % 2 == 0 else rival_until)
	var aggression = 1.22 if active and instruction == "Attack" else 1.
	var defense = 1.28 if active and instruction == "Defend" else 1.
	var mind: Ringcraft = a.mind
	var threat = mind.warning
	var danger = .091 + (.47 if threat else 0.) + (.115 if a.hp < 42 else 0.) + .19 * (1. - a.balance)
	danger += .21 * a.strain
	var answer = a.counter > 0
	var follow = a.chain in [1, 2] and a.energy > 16
	var pressure = aggression + .16 * b.strain + a.momentum * .132 + (.118 if b.energy < 20 else 0.)
	# Late urgency comes from the actual score gap, never a hidden
	# damage bonus. Chasing a deficit can leave an opening.
	var urgency = smoothstep(65., 89., seconds) * smoothstep(0., 25., b.score - a.score)
	pressure = clampf(pressure + .29 * urgency + .318 * mind.challenge, .62, 1.77)
	var option = "Step"
	var length = rand.randf_range(.188, .43)
	mind.parry = 0
	mind.protect = 0.
	var range1 = arm_range(a, 1.96)
	var advantage = range1 - arm_range(b, 1.96)
	var gap = projected_gap(a, b, d)
	var single = a.broken[5] >= 0
	var landing = (1. - a.phase) * a.step_time if single and a.step >= 0 else 0.
	if single and !threat and gap <= range1 and a.balance > .38:
		# An incoming opponent is a chance to hit without chasing.
		# Pressure is useful only if we can actually arrest the hop.
		var planting = smoothstep(.0, .094, a.hop_wait) if a.step < 0 else 1. - smoothstep(.015, .104, landing)
		pressure += .44 * planting * (1. - a.load_error)
	var breaking = follow and !mind.intent.keep_punching(a, b, gap)
	if breaking:
		follow = false
		a.chain = 0
	# Judge the coverage that's still there. A raised cuff can intercept
	# a strike, but covers less of the head than an intact glove.
	var coverage = b.guard
	if b.broken[3] >= 0:
		coverage *= .5
	if b.broken[4] >= 0 and b.broken[4] != b.broken[3]:
		coverage *= .68
	var tired = a.energy < 17. or a.balance < .31
	var finish = a.chain >= 3
	if finish:
		a.chain = 0
	if mind.intent.ready and absf(mind.intent.angle) > .27:
		a.orbit = signf(mind.intent.angle)
	elif rand.randf() < .16:
		a.orbit *= -1
	if a.pos.length_squared() > 2.47 * 2.47:
		# Take the open side when backing toward the fence.
		var outside = (b.pos - a.pos).normalized().cross(Y).dot(a.pos)
		if absf(outside) > .38:
			a.orbit = -signf(outside)
	if single and landing <= .056 and a.preload_time <= 0. and !count and b.down <= 0. and b.rest <= 0.:
		var post = mind.exposed_hand(self, a, b, gap, range1, pressure)
		if post >= 0:
			attack(i, "Jab", false, false, post)
			return
	if single and (landing > .065 or a.preload_time > 0. or a.load_error > .54):
		# Read again just before touchdown. Loading the shoulder late
		# in the descent gets the hand moving from a planted base.
		option = "Block"
		length = maxf(.048, landing - .044) if a.step >= 0 else .094
	elif (count and !team) or b.down > 0. or b.rest > 0:
		option = "Circle"
	elif threat and !follow and rand.randf() < (.826 if mind.react else .52) * defense / pressure:
		option = mind.defend(self, a, d)
		length = mind.response
	elif (mind.pause > 0. or breaking) and !answer and !threat and gap <= 2.45 and urgency < .61:
		# Once the exchange breaks, step out at an angle and face the
		# return. Another cue can still interrupt the reset.
		option = "Circle" if gap > 2.05 else "Angle"
		length = clampf(maxf(mind.pause, mind.intent.breath), .203, .513)
	elif (
		!threat and !answer and gap < 2.48
		and (tired or (finish and rand.randf() > .24 * pressure))
	):
		# Breathe behind a moving guard. A fresh threat can interrupt
		# this exit through the same sensor delay as an approach.
		option = "Angle"
		length = rand.randf_range(.29, .48) + (.17 if tired else 0.)
		# Giving ground against much longer arms leaves the shorter bot
		# in a one-sided striking lane. Sometimes smother the return.
		if advantage < -.24 and d < 1.9 and rand.randf() < .58:
			option = "Block"
		if b.state == "Angle" and a.energy > b.energy and a.balance > .54:
			option = "Step"
			length *= .62
	elif (
		a.kit[4] == Spec.FLARE and a.cool[0] <= 0. and d > 2.12 and gap < 2.84
		and a.energy >= MOVES["Solar Flare"][3] and a.balance > .55
		and working_fist(a)
		and rand.randf() < .61 * pressure
	):
		attack(i,"Solar Flare",active and instruction == "Head")
		return
	elif (
		d < 2.41
		and (
			a.energy < 11
			or a.shock > .32
			or (!answer and !follow and rand.randf() < danger * defense / pressure)
		)
	):
		option = pick(
			{
				"Block": s[2] * (1.1 if b.last == 0 else .7),
				"Slip": s[1] * .72,
				"Retreat": 96 if a.energy < 23 else 23
			}
		)
		if a.pos.length() > 2.72 and option == "Retreat":
			option = "Circle"
		length = rand.randf_range(.355, .652)
		if option == "Slip":
			# Get outside a straight, or roll away from a sweeping glove.
			# Facing axes are mirrored. Leave room for a bad read.
			if threat:
				a.side = mind.outside
			else:
				a.side = 1 if rand.randf() < .5 else -1
	elif (
		a.energy >= MOVES["Jab"][3] and d < maxf(2.15, range1 + .14)
		and (answer or follow or mind.engage(a, b, pressure, advantage, gap))
	):
		var close = gap < 1.891
		var fast = s[1] / 68.
		var strength = s[0] / 75.
		var mobility = 0. if single else 1.
		var pool = {
			"Jab": 18 * fast,
			"Cross": (15 + 9 * a.chain) * strength,
			"Hook": 19 * strength if close else 4.,
			"Uppercut": 13 * strength if close else 1.,
			"Low kick": 12 * mobility,
			"High kick": (7 if close else 13) * mobility,
			"Clinch": 10 if close else 0,
			"Throw": 10 * a.mass / 130. if close else 0
		}
		var charging = smoothstep(.44, 1.94, b.vel.dot((a.pos - b.pos).normalized()))
		var extended = smoothstep(1.43, 2.03, gap)
		pool["Push kick"] = (3. + 24. * charging + 7. * (1. - b.balance)) * extended * mobility
		pool["Body kick"] = (5. + 12. * coverage) * (.49 + .65 * extended) * mobility
		pool["Body hook"] = (9. + 17. * coverage) * (1. - extended) * strength
		pool["Overhand"] = 6. * strength * (1. + coverage + charging) if gap > 1.43 and gap < 2.09 else 0.
		# Use straight shots to exploit an open lane at the edge of reach.
		if d > 1.90 and advantage > .17:
			pool["Jab"] *= 1.72
			pool["Cross"] *= 1.63
		if coverage > .32:
			pool["Low kick"] *= 1.83
			pool["Throw"] *= 1.54
		# When the opponent is rocked, exploit an exposed high line.
		# An intact guard still invites a change of level or tie-up.
		var opening = maxf(b.strain, 1. - smoothstep(12., 65., b.hp)) * (1. - coverage)
		pool["Hook"] *= 1. + opening
		pool["Uppercut"] *= 1. + opening
		pool["High kick"] *= 1. + .65 * opening
		pool["Throw"] *= .8 - .47 * opening
		pool["Low kick"] *= 1. - .48 * opening
		if b.last == 0:
			pool["Low kick"] *= 1.24
		# Heavy kicks require enough time and support to move the
		# free boot back under the torso. A probe is easier on a bad base.
		var footing = 1. - .76 * a.load_error
		pool["High kick"] *= footing
		pool["Body kick"] *= footing
		pool["Push kick"] *= footing
		pool["Low kick"] *= sqrt(footing)
		pool["Jab"] *= 1. + .43 * a.load_error
		if single:
			pool["Jab"] *= 1.56
			pool["Overhand"] *= .55
		if b.balance < .5:
			pool["Low kick"] *= 1.65
		if abs(b.slip) > .3:
			pool["Hook"] *= 1.7
		# Choose the next line from reach, guard, weight and the free
		# hand. Loaded hips can drive a cut inside or a long straight.
		if follow:
			if gap > range1 - .12:
				pool["Cross"] *= 1.85
				pool["High kick"] *= 1.46
			else:
				pool["Hook"] *= 1.42 + absf(b.slip)
				pool["Uppercut"] *= 1.33 + coverage
			if int(a.side > 0) == a.stance.front and a.broken[3] < 0:
				pool["Jab"] *= .32
			if a.last_move == "Clinch":
				pool["Throw"] *= 2.8
		if gap > range1 + .07:
			pool["Hook"] *= .32
			pool["Uppercut"] *= .24
			pool["Low kick"] *= 1.6
		# Show a short lead, then step off the center line. Read the
		# opponent again on arrival. No strike event or guaranteed follow-up.
		if (
			!answer and !follow and !threat and !tired and a.energy > 23.
			and a.broken[5] < 0 and a.broken[3] < 0 and a.broken[4] < 0
			and seconds > a.feint_at and gap > 1.73 and gap < 2.27
			and steps.randf() < .157 + .16 * coverage + .12 * mind.shell_habit
		):
			transition(a, "Feint", mind.intent.show(a, b))
			a.chain = 0
			a.feint_at = seconds + steps.randf_range(2.83, 4.12)
			a.energy -= 3.
			return
		inside_options(pool, a, b, gap, answer)
		mind.scan(a, b)
		mind.weigh(pool, a, b, gap)
		if a.last_move in pool:
			pool[a.last_move] *= .38
		if !can_execute(a, "Throw"):
			pool["Throw"] = 0.
			pool["Clinch"] = 0.
		for j in 2:
			var slot = j + 4
			var special = Spec.models[slot][a.kit[slot]]
			if special == "Solar Flare" and d < 1.49:
				continue
			if (
				a.cool[j] <= 0
				and can_execute(a, special)
				and a.energy >= MOVES[special][3]
				and d < MOVES[special][4] + .51
			):
				var fit = 1.
				match special:
					"Crosscut":
						fit = .77 + .81*b.guard
					"Lift Hook":
						fit = 1.45 if a.energy < 55. else .89
					"Reap Kick":
						fit = 1.37 if b.step < 0 and b.balance > .55 else .7
					"Axe Heel":
						fit = 1.29 if b.vel.length() < 1. and b.guard < .39 else .62
				# Spend the drive on a real opening. At the end of a
				# string a powered shot is especially dangerous, but a
				# fresh counter often needs a quicker, ordinary return.
				var window = b.stun > 0. or mind.intent.bait > 0. or b.balance < .58 or a.chain == 2
				var cost = .61 if answer or threat else 1.
				var weight = 81. if window else (42. if follow else 47.)
				pool[special] = fit * weight * cost * (1.15 if b.energy < 28 else 1.)
		# Sample only affordable strokes. Redirecting every expensive
		# choice to a jab made late exchanges mechanically repetitive.
		if a.energy < 22.:
			for move in pool:
				if MOVES[move][3] > a.energy:
					pool[move] = 0.
		option = pick(pool)
		attack(i, option, active and instruction == "Head", true)
		return
	elif mind.intent.drawing > 0. and d < range1 + .26 and !threat:
		option = "Circle" if gap > range1 - .24 else "Angle"
		length = clampf(mind.intent.drawing, .172, .357)
	elif d < range1 and rand.randf() < .56 and mind.intent.pressure < .31:
		option = "Circle" if d > 1.55 else "Retreat"
	a.chain = 0
	transition(a, option, length)


func attack(i, option, head_call = false, scanned = false, post = -1):
	var a = fighters[i]
	var b = fighters[targets[i]]
	if !can_execute(a, option):
		return
	var m = MOVES[option]
	var is_kick = option in KICKS
	var pace = clampf(1.326 - a.stats[1] * .0043, .83, 1.13)
	if a.kit[3] == 1 and !is_kick and option not in ["Shoulder drive", "Head ram"]:
		pace *= .926
	a.is_counter = a.counter > 0
	if a.is_counter:
		pace *= .857
		a.counter = 0.
	# Execution varies with footing, fatigue and lateral motion. Fast
	# probes cost less rotation. A loaded swing takes longer to unwind.
	var lateral = (b.vel - a.vel).dot(Basis(Y, a.yaw).x)
	var fatigue = 1. - smoothstep(7., 67., a.energy)
	var strain = clampf((1. - a.balance) + .38 * fatigue + a.load_error * .46, 0., 1.)
	var effort = execution.randf_range(-1., 1.)
	a.effort = 1. + .115 * effort - .16 * strain
	a.curve = execution.randf_range(.85, 1.14) - .08 * strain
	a.cast = execution.randf_range(-.075, .075) + clampf(lateral * .033, -.074, .074)
	var spread = .047 + strain * .12 + minf(.079, absf(lateral) * .037) + a.shock * .11
	a.bias = Basis(Y, a.yaw) * Vector3(
		execution.randf_range(-spread, spread), execution.randf_range(-spread, spread) * .79,
		execution.randf_range(-.07, .081) - strain * .072
	)
	if option not in GRABS:
		pace *= 1. + .072 * strain + execution.randf_range(-.055, .061)
	var entry = m[0] * pace
	var previous = a.side
	var chaining = a.state in PUNCHES and a.connected and a.chain in [1, 2] and option in PUNCHES
	var sweep = m[1] * pace
	var recover = m[2] * pace
	if !is_kick and option not in GRABS and a.kit[3] == Spec.RELAY:
		recover *= .946
	if option not in GRABS:
		sweep *= 1. - .47 * (a.effort - 1.)
		recover *= 1. + .13 * strain + .073 * effort
	transition(a, option, entry + sweep + recover)
	a.entry = entry
	a.exit = sweep
	a.recover = recover
	a.side = -a.side if option != "Jab" else 2 * a.stance.front - 1
	if option == "Push kick":
		a.side = 2 * (a.step if a.step >= 0 else a.stance.front) - 1
	for slot in [5] if is_kick else [3, 4]:
		if a.broken[slot] >= 0:
			a.side = 1 - a.broken[slot] * 2
	if is_kick and a.step >= 0:
		var wait = a.step_time * (1. - a.phase)
		var freeing = a.step == int(a.side > 0) and a.body.scuff == Vector3.ZERO
		if freeing and (option in Rig.ROUND_KICKS or option == "Push kick") and wait > .045 and a.phase <= .74:
			# Swing directly into a folded knee. The tread under the
			# other leg stays loaded until this kick actually comes back.
			a.carry_boot = a.pose[6 + 8 * a.step]
			var behind = a.pose[4 + 8 * a.step].z - a.carry_boot.z
			var draw = smoothstep(.19, .81, behind) * (.108 if option == "Push kick" else .049)
			a.entry += draw
			a.duration += draw
		else:
			# Finish the supporting step without rushing a long stride
			# into a fraction of the normal time for a quick counter.
			var gather = maxf(0., wait * .95 / Rig.LIFT_START - a.entry)
			a.entry += gather
			a.duration += gather
	# An uncovered cheek invites a shot from the opposite hand.
	# Pick the lane before the swing, while the target can still slip.
	var open_side = b.broken[3] if b.broken[3] >= 0 else b.broken[4]
	if open_side >= 0 and option in PUNCHES and a.broken[3] < 0 and a.broken[4] < 0:
		if execution.randf() < .36 + .42 * b.guard:
			a.side = 1 - 2 * open_side
	# A stripped gauntlet leaves a usable wrist. Strike with the
	# remaining arm even when it has lost its knuckle assembly.
	if !is_kick and a.broken[3] >= 0:
		a.side = 1 - a.broken[3] * 2
	var weights = {0: 41. if head_call else 28., 1: 23., 2: 16.}
	if a.chain > 0 and option in ["Jab", "Cross"]:
		# Change levels around a raised guard, without ignoring coaching.
		weights[2] += 24. * b.guard
		if a.last in weights:
			weights[a.last] *= .72
	if scanned and a.mind.intent.bait > 0.:
		if a.mind.intent.opening == 1:
			weights[0] *= 2.17
		elif a.mind.intent.opening == -1:
			weights[2] *= 2.64
	for j in 3:
		if b.parts[j] < 23:
			weights[j] *= 1.44
		if scanned and option in PUNCHES:
			weights[j] *= .23 + 1.33 * a.mind.opening[j]
	a.zone = pick(weights)
	if post >= 0:
		a.zone = 4
		a.effort *= .86
		# Use the hand already on this side of the line if present.
		if Integrity.attached(a.broken, 4, 1 - post):
			a.side = 1 - 2 * post
	if option in ["Low kick", "Quake Stomp", "Reap Kick"]:
		a.zone = 5
	if option in ["High kick", "Uppercut", "Cyclone Kick", "Pile Driver", "Hook", "Overhand", "Crosscut"]:
		a.zone = 0
	if option in ["Body kick", "Push kick", "Body hook", "Rocket Knee", "Lift Hook"]:
		a.zone = 2
	if option in ["Comet Heel", "Axe Heel"] or option in GRABS:
		a.zone = 1
	if option in INSIDE:
		a.inside_at = seconds + 1.76
		a.zone = 1 if option == "Shoulder drive" else 0
	a.entry_plan = Vector2.ZERO
	if scanned and option in PUNCHES:
		a.entry_plan = Vector2(a.mind.intent.angle, a.mind.intent.pressure)
		a.side = a.mind.choose_hand(a, a.zone, option, a.side, a.chain > 0)
		a.bias += a.mind.aim_offset(a, b, a.zone)
	if chaining and previous != a.side:
		# A change of hand can spend the outgoing shoulder turn on
		# the next load. Check the actual firing side after sighting.
		var saved = a.entry * .18 * a.balance
		a.entry -= saved
		a.duration -= saved
	if !is_kick:
		# A new link can take the previous covering hand. The arm is
		# still in position but is no longer braced to receive a blow.
		var active_arm = int(a.side > 0)
		a.stance.cover[active_arm] = 0.
		if a.mind.shell_arm == active_arm:
			a.mind.shell_arm = -1
	if open_side >= 0 and a.zone in [0, 1] and option in PUNCHES:
		a.bias += Basis(Y, b.yaw).x * (2 * open_side - 1) * (.04 + .057 * b.guard)
	a.last = a.zone
	a.last_move = option
	a.strikes += 1
	a.energy = maxf(0., a.energy - m[3])
	for j in 2:
		if option == Spec.models[4 + j][a.kit[4 + j]]:
			a.effect = (Spec.HAND_FX if j == 0 else Spec.FOOT_FX)[a.kit[j + 4]]
			a.cool[j] = [7., 6., 8., 5.3, 0., 8., 7.5][a.kit[2]]
	a.sight = b.vel
	# Follow one limb through the load. Switching to the opposite
	# knee on every footfall produces an impossible sideways snap.
	a.aim_side = -1
	if a.zone >= 3:
		a.aim_side = int(target_slot(b, a.zone, post) >= 12)
	a.aim = aim_at(a, b)
	events.append(["wind", i, option, a.effect])


# Track the chosen piece of moving armor, including motion relative to
# the hips. A planted knee and a swinging knee have different leads.
func target_slot(b, zone, preferred = -1):
	if zone < 3:
		return zone
	var base = [4, 7, 9][zone - 3]
	var lead = preferred
	if lead < 0:
		lead = 1 - b.step if zone == 5 and b.step >= 0 else b.stance.front
	for j in [lead, 1 - lead]:
		var k = base + j * 9
		if Integrity.attached(b.broken, zone, j) and b.vol[1][k] > 0. and b.vol[2][k] == zone:
			return k
	return 2


func aim_at(a, b, dt = 0.):
	var idx = target_slot(b, a.zone, a.aim_side)
	var point = b.vol[0][idx]
	if a.state in GRABS:
		return point + b.vel.limit_length(1.8) * [.063, .09, .032, .115, 0., .099, .078][a.kit[0]]
	var response = [16., 21., 12., 18., 0., 15., 20.][a.kit[0]]
	if a.kit[0] == Spec.SABLE and a.zone == 5:
		response *= 1.72
	if dt > 0.:
		var observed = (point - b.prev[0][idx]) / dt
		var trend = b.vel + (observed - b.vel).limit_length(2.6) * .64
		a.sight = a.sight.lerp(trend, 1. - exp(-response * dt))
	var ahead = clampf((a.entry - a.clock) * .49 + a.exit * .59, .06, .204)
	return point + a.sight.limit_length(2.5) * ahead + a.bias


func sample(a, dt = 0.):
	if a.down > 0. and !a.fall.rising:
		return a.fall.working_pose(a) if a.fall.working else a.fall.sample(a)
	var inv = Basis(Y, -a.yaw)
	var p = {
		"deep_guard": a.kit[1] == 3,
		"support": 1. - 2. * maxi(0, a.broken[5]),
		"side": a.side,
		"guard": a.guard,
		"down": a.down,
		"slip": a.slip,
		"twist": a.twist,
		"recoil": inv * a.impact,
		"sink": a.sink,
		"guard_side": a.guard_side,
		"guard_flex": inv * a.guard_flex,
		"limp": a.limp,
		"stride": minf(1., a.vel.length()),
		"transfer": a.transfer,
		"stride_twist": a.stride_twist,
		"turn_lag": a.turn_lag,
		"lean": inv * a.lean,
		"lag": inv * a.lag,
		"missing": a.broken[5],
		"fall_side": a.fall_side
	}
	if a.down > 0.:
		a.fall.recovery(a, p, inv)
		# The unweighted arm is already returning to the live guard
		# as the support arm finishes the press.
		p.stance = a.stance
	else:
		if !sky or !a.sky.fly:
			p.stance = a.stance
		if a.reach_back != Vector3.ZERO:
			p.counterweight = inv * a.reach_back
	for j in 2:
		p[j] = inv * (a.feet[j] - a.pos) / a.height
		p[j].y += a.hoist[j]
		var yaw = angle_difference(a.yaw, a.foot_yaw[j])
		var pitch = a.roll if j == a.step else 0.
		if a.heel[j] > 0.:
			p[j] += Rig.heel_offset(a.kit[5], yaw, a.heel[j])
			pitch += a.heel[j]
		if a.carry_boot.y > 0. and j == int(a.side > 0) and a.clock <= a.entry + .14 * a.exit:
			# Retain the lift at the top of the stride and let its
			# forward travel die away as the hip takes over. Summing
			# both paths doubles the speed of a trailing boot.
			if dt > 0.:
				a.carry_boot.y = maxf(a.carry_boot.y, p[j].y)
			var travel = (p[j] - a.carry_boot).slide(Y)
			var span = travel.length()
			if span > .01:
				var carried = .01 + .11 * (1. - exp(- (span - .01) / .11))
				p[j] -= travel * (1. - carried / span)
			p[j].y = maxf(p[j].y, a.carry_boot.y)
		p[2 + j] = Vector3(pitch, yaw, 0.)
	if a.state == "Feint":
		a.mind.intent.pose(p, a.clock / a.duration)
	if a.state == "Check":
		var start = a.entry * Rig.LIFT_START
		var raised = smoothstep(start, start + .17, a.clock)
		p.shield = raised * (1. - smoothstep(Rig.swing_end(a), Rig.reset_time(a), a.clock))
		p.hip_turn = a.side * -.17 * p.shield
		p.chest_turn = a.side * .11 * p.shield
		p.load = .063 * p.shield
	if MOVES.has(a.state):
		var m = MOVES[a.state]
		var t = a.clock
		p.move = a.state
		p.target = inv * (a.aim - a.pos - Y*a.air) / a.height
		p.target.z += .064
		if a.stroke != Vector3.ZERO:
			# The line travels with the chassis. Getting knocked sideways
			# during extension takes the glove off its intended line.
			p.target = inv * a.stroke
		p.effect = a.effect
		if a.state in INSIDE:
			Rig.inside_sequence(a, p)
		elif a.state in GRABS:
			var drive = clampf((t - a.entry) / a.exit, 0., 1.)
			var release = smoothstep(a.entry + a.exit, a.duration - .025, t)
			p.wind = smoothstep(0., a.entry, t) * (1. - smoothstep(0., .71, drive))
			p.charge = smoothstep(0., a.entry, t) * (1. - release)
			p.grab = smoothstep(0., 1., drive) * (1. - release)
			if a.wrestle:
				a.wrestle.lead(a, p)
		else:
			Rig.sequence(a, p, a.state in KICKS)
			if a.follow.has("stroke"):
				var settle = smoothstep(0., a.follow.span, t - a.stop_time)
				p.ram = minf(p.ram, a.follow.stroke + settle * .024)
			if a.effect == Spec.FLARE_FX and int(a.side > 0) in [a.broken[3],a.broken[4]]:
				p.jet = 0.
			if dt > 0. or a.stop_time > 0.:
				p.motor = a.motor
				p.dt = dt
				p.rate = [31., 36., 28., 30., 34., 30., 35.][a.kit[5 if a.state in KICKS else 4]]
			p.arc = m[6] * a.curve
			p.dip = m[7] * a.curve
			# One continuous arc from the loaded shoulder or hip, with
			# transverse momentum past the intended point of contact.
			p.cast = a.cast
			if a.state not in PUNCHES and a.state not in Rig.ROUND_KICKS and a.state != "Push kick":
				# Powered guides constrain lateral play, especially on the
				# initial bypass around the guard.
				p.cast *= .14
				p.arc = maxf(m[6], p.arc)
				p.dip = m[7] * lerpf(1., a.curve, .22)
			p.hip_turn *= a.effort
			p.chest_turn *= a.effort
			if a.state not in KICKS and a.stop_time > 0. and t < a.stop_time + .15:
				p.checked = true
			# Leave room for the lead arm to accelerate at short range.
			if a.state in ["Jab", "Cross", "Lance Strike"]:
				p.draw_back = (
					clampf((arm_range(a, 1.96) - p.target.z * a.height) * .68, 0., .39) * p.wind
				)
	if a.held:
		fighters[grip].wrestle.resist(p)
	if a.blend_kick and a.clock < a.blend_time:
		p.pivot = a.blend_pivot * (1. - smoothstep(0., a.blend_time, a.clock))
	if finishing and a.state == "Stagger":
		p.open_guard = smoothstep(0., .24, finishing.elapsed)
	# Only advance the drives in the fixed physics tick. Resolving a
	# swept contact reuses this tick's torso and hinge plane. Dry pose
	# queries remain independent of the live solver.
	if a.down == 0. and (dt > 0. or a.stop_time > 0.):
		p.body = a.body
		a.body.dt = dt
		a.body.response = clampf(sqrt(135. / a.mass) * (.89 + .11 * a.balance), .82, 1.12)
	if sky and a.down == 0.:
		sky.pose(a, p)
	var pose = Rig.solve(a.kit, p, clock)
	if a.down > 0.:
		a.fall.join_rise(a, pose, dt)
	if a.down == 0. and a.state in KICKS and a.clock > Rig.swing_end(a):
		if dt > 0.:
			Rig.gather(a, pose, dt, p[int(a.side > 0)])
		elif a.stop_time > 0.:
			# A same-tick suspension correction can move the hip again.
			# Transport the folded leg instead of replaying the old motor.
			var k = 12 if a.side > 0 else 4
			var shift = pose[k] - a.pose[k]
			pose[k+1] = a.pose[k+1] + shift
			pose[k+2] = a.pose[k+2] + shift
	if !a.blend_from.is_empty():
		var age = a.clock - a.blend_start
		if age >= a.blend_time:
			a.blend_from = {}
			a.blend_kick = false
			a.flow = false
		else:
			var free_leg = int(a.side > 0) if a.blend_kick else -1
			var blend = 1. - smoothstep(0., a.blend_time, age)
			if a.flow:
				# Start with a moving hand, then reach the new pose with
				# zero residual speed before the next strike can score.
				var x = age / a.blend_time
				blend = (1. - x) * (1. - x) * (1. + .92 * x)
			Rig.mix_pose(pose, a.blend_from, blend, a.state != "Down", free_leg)
			if a.down <= 0.:
				Rig.settle_legs(pose, a, free_leg)
				if free_leg >= 0 and dt > 0.:
					Rig.gather(a, pose, dt, p[free_leg], true)
	if dt > 0. and a.down == 0. and !a.held and (a.state in KICKS or a.state not in MOVES):
		Rig.guide_guard(a, pose)
	if (dt > 0. or a.stop_time > 0. and a.state in INSIDE) and a.down == 0. and !a.held and !a.grabbed:
		var striking = a.state in MOVES and a.state not in KICKS and a.state not in ["Shoulder drive", "Head ram"]
		Rig.guard_clearance(a, pose, striking)
	if a.down == 0. and a.air <= 0. and (a.state in KICKS or a.state == "Check" or a.blend_kick):
		var j = int(a.side > 0)
		var step_up = Rig.seat_boot(pose, j, a.kit[5])
		if dt > 0. and step_up > 0.:
			Rig.accept_bend(a, pose, 4 + 8 * j, j, true)
			if a.motor.has("pos") and a.state in KICKS and a.state != "Rocket Knee":
				a.motor.pos = pose[6 + 8 * j]
				a.motor.velocity.y = maxf(0., a.motor.velocity.y)
	if sky and (a.sky.fly or a.sky.blur > 0.):
		sky.tuck(a, pose)
	return pose


# Only a loaded boot can push. Estimate the center of pressure along
# the planted sole pair, then limit horizontal force by friction and the
# angle of the supporting leg. The motor cannot brake midair or switch
# the load from heel to toe instantaneously.
func traction(a, desired: Vector3, busy: bool, dt: float):
	if a.feet.is_empty():
		Rig.plant(a, 0.)
	if a.broken[5] >= 0 and a.step == 1 - a.broken[5]:
		a.drive = Vector3.ZERO
		a.pressure = Vector3.ZERO
		return
	var load = 1.
	var free_leg = a.broken[5]
	if a.step >= 0 and a.broken[5] < 0:
		free_leg = a.step
		load = 1. - .32 * sin(PI * a.phase)
	elif (a.state in KICKS or a.state == "Check") and a.broken[5] < 0 and a.clock >= Rig.lift_time(a) and a.clock < Rig.reset_time(a):
		free_leg = int(a.side > 0)
		load = .78
	elif a.blend_kick and a.clock < a.blend_time and a.broken[5] < 0:
		free_leg = int(a.side > 0)
	# Brake in the direction of the tipping motion. The existing
	# traction limit still applies while a supporting leg is stretched.
	var brake = a.catch_step * minf(4.6, a.vel.length() * 3.)
	var force = (desired - brake - a.vel) * (6. if busy else 10.)
	var axis = force.normalized()
	var center = a.pos + a.lean * .38
	var feet = a.feet
	var pressure: Vector3
	if free_leg >= 0:
		pressure = feet[1 - free_leg]
	else:
		var span = feet[1] - feet[0]
		var bias = (center - feet[0] - axis * .47).dot(span) / maxf(.001, span.length_squared())
		pressure = feet[0] + span * clampf(bias, 0., 1.)
	var offset = (center - pressure).slide(Y)
	a.pressure = offset
	# At full stretch, give the free leg time to catch the falling mass.
	# Force capacity scales with motor torque, tire grip and remaining balance.
	var leverage = clampf(.75 + .78 * offset.dot(axis), .38, 1.)
	var torque = (7. if busy else 15.) * 135. / a.mass
	var capacity = minf(1.34 * 9.81, torque) * (.66 + .34 * a.balance)
	if a.broken[5] >= 0:
		capacity *= .64
	var limit = capacity * load
	var push = force.limit_length(limit * leverage)
	a.drive = a.drive.move_toward(push, dt * capacity * 9.).limit_length(limit)
	a.vel += a.drive * dt


# Exact damped spring step with an exponentially decaying contact force.
# The pending impulse U applies 47 U exp(-47 t) to the plates. Subtract
# the forced solution first, then advance the free oscillation. This keeps
# the first few milliseconds of a check consistent at different tick rates.
func recoil_step(a, dt: float):
	if a.transmitted != Vector3.ZERO or a.impact_vel != Vector3.ZERO or a.impact != Vector3.ZERO:
		const RATE = 47.
		const SPRING = 208.
		const DAMPING = 10.5
		const OMEGA = sqrt(SPRING - DAMPING * DAMPING)
		const RESPONSE = RATE / (RATE * RATE - 2. * DAMPING * RATE + SPRING)
		var offset = a.transmitted * RESPONSE
		var x = a.impact - offset
		var v = a.impact_vel + RATE * offset
		var decay = exp(-DAMPING * dt)
		var c = decay * cos(OMEGA * dt)
		var s = decay * sin(OMEGA * dt) / OMEGA
		a.transmitted *= exp(-RATE * dt)
		offset = a.transmitted * RESPONSE
		a.impact = (c * x + s * (v + DAMPING * x) + offset).limit_length(.43)
		a.impact_vel = c * v - s * (SPRING * x + DAMPING * v) - RATE * offset
		var energy = a.impact_vel.length_squared() + SPRING * a.impact.length_squared()
		if a.transmitted.length_squared() + energy < .000001:
			a.impact = Vector3.ZERO
			a.impact_vel = Vector3.ZERO
			a.transmitted = Vector3.ZERO
	if a.twist != 0. or a.spin_vel != 0.:
		const OMEGA = sqrt(62. - 5.5 * 5.5)
		var decay = exp(-5.5 * dt)
		var c = decay * cos(OMEGA * dt)
		var s = decay * sin(OMEGA * dt) / OMEGA
		var angle = a.twist
		a.twist = clampf(c * angle + s * (a.spin_vel + 5.5 * angle), -.65, .65)
		a.spin_vel = c * a.spin_vel - s * (62. * angle + 5.5 * a.spin_vel)
		if a.spin_vel * a.spin_vel + 62. * a.twist * a.twist < .000001:
			a.spin_vel = 0.
			a.twist = 0.


func motion(i, dt):
	var a = fighters[i]
	var b = fighters[targets[i]]
	var delta = b.pos - a.pos
	var d = delta.length()
	var dir = delta.normalized()
	if a.down <= 0.:
		a.body.release(dt)
		var ray = Basis(Y, -a.yaw) * (b.vol[0][0] - a.vol[0][0])
		var lock = .85 if a.stun <= 0. and a.state != "Head ram" else .28
		a.body.track(ray, dt, lock)
		if a.state in KICKS and a.connected:
			Rig.reserve_landing(a, dt)
	a.clock += dt
	if a.broken[5] >= 0:
		a.limp = move_toward(a.limp, 1., dt * 5.2)
	a.counter = maxf(0, a.counter - dt)
	a.stun = maxf(0, a.stun - dt)
	a.rest = maxf(0, a.rest - dt)
	a.shock = maxf(0, a.shock - dt)
	a.momentum = maxf(0, a.momentum - dt * .17)
	recoil_step(a, dt)
	if a.guard_side >= 0:
		a.guard_vel -= (a.guard_flex * 390. + a.guard_vel * 27.) * dt
		a.guard_flex = (a.guard_flex + a.guard_vel * dt).limit_length(.168)
		if a.guard_vel.length_squared() + a.guard_flex.length_squared() < .0001:
			a.guard_side = -1
			a.guard_flex = Vector3.ZERO
			a.guard_vel = Vector3.ZERO
	for j in 2:
		a.cool[j] -= dt
	a.strain = move_toward(a.strain, 0., dt * .34)
	if a.state == "Down":
		a.fall.advance(a, dt, result < 0 and (team.recover(i) if team else (!count or count.rising)))
	var busy = finishing != null or a.stun > 0 or a.held or a.down > 0 or result != -1 or i == grip
	if sky and a.sky.fly and a.state == "Stagger":
		busy = true
	var moving = MOVES.has(a.state)
	if !busy:
		var regen = (4.4 if moving else 14.6) * (1. if a.parts[2] > 0 else .68)
		a.energy = minf(100., a.energy + dt * regen * (1.25 if a.kit[2] == 1 else 1.))
		if a.broken[5] < 0 or a.step < 0:
			var recovery = (.174 if moving else .39) * (1. - a.load_error)
			# Fast legs catch a stumble sooner with both treads on the mat.
			if a.kit[5] == 1 and a.broken[5] < 0 and a.step < 0 and !moving and a.air <= 0.:
				recovery *= 1.32
			a.balance = minf(1., a.balance + dt * recovery)
		# The read happened on a completed frame. A committed strike
		# cannot be cancelled by a cue seen during its wind-up.
		if a.mind.abort and a.state in PUNCHES and a.clock < a.entry:
			# Cut a preparation short. The incomplete turn and glove
			# velocity still drive the return. Never refund a spent shot.
			a.chain = 0
			transition(a, "Block", a.mind.response)
			moving = false
		elif a.mind.react and a.state in Ringcraft.MOBILE:
			a.duration = a.clock
		elif a.mind.flinch and a.state in Ringcraft.MOBILE:
			transition(a, "Block", .36)
		var ready = a.clock >= a.duration
		var link = a.connected and a.chain in [1, 2] and a.energy > 18.
		if link and a.clock >= a.link_at and a.balance > .43 and b.rest <= 0.:
			ready = projected_gap(a, b, d) < arm_range(a, 2.02) + .14
		if ready or (link and a.clock >= a.duration * Rig.CHAIN_AT):
			# Only ordinary punches can overlap the next preparation.
			# Kicks keep their full landing and powered hands fully retract.
			var carry = 0.
			var returning = moving and a.state not in GRABS and a.state not in KICKS
			if moving and !a.connected:
				a.chain = 0
			elif link and a.state in PUNCHES:
				carry = Rig.reset_time(a) - a.clock
			choose(i, d)
			moving = MOVES.has(a.state)
			if returning:
				a.blend_from = a.pose
				a.blend_start = -dt * .42
				# Leave the outgoing glove time to fold, even on a late link.
				a.blend_time = clampf(carry + dt, .108, .14)
				if moving:
					var limit = a.entry * Rig.LIFT_START if a.state in KICKS else a.entry
					a.blend_time = minf(a.blend_time, limit - a.blend_start)
				a.flow = carry > 0.
	var walk = 0.
	var circle = 0.
	var tracking = false
	if finishing:
		tracking = true
		if i == finishing.owner:
			walk = finishing.approach(self, a, b, d)
	if !busy:
		if moving:
			var m = MOVES[a.state]
			if a.clock <= a.entry:
				# Sensors can refine an estimate during preparation. Stop
				# correcting for last-moment slips as the shoulder fires.
				var track = 1. - smoothstep(.54, 1., a.clock / a.entry)
				var aim = aim_at(a, b, dt)
				var turn_in = 1. - exp(-dt * (14. + 12. * a.balance))
				a.aim += ((aim - a.aim) * turn_in).limit_length(dt * 5.2) * track
				var reach = m[4] * a.height
				if a.state == "Rocket Knee":
					reach -= .41
				if a.state == "Quake Stomp":
					reach -= .283
				if a.state not in KICKS and a.state not in GRABS and a.state not in INSIDE:
					reach = arm_range(a, m[4])
				walk = clampf((projected_gap(a, b, d) - reach + .045) * 4.6, -.49, 2.32)
				if a.entry_plan != Vector2.ZERO:
					# Keep turning the flank as the glove loads, then
					# commit to a straight launch line at extension.
					var line = a.entry_plan.x
					var push = a.entry_plan.y
					circle = line * (.51 + .49 * smoothstep(.1, .84, absf(a.vel.dot(dir.cross(Y)))))
					walk += .67 * push * smoothstep(1.63, 2.12, d)
			elif a.state == "Solar Flare":
				walk = -.47 * (1.-smoothstep(1.47,2.46,d))
			elif a.clock < a.entry + a.exit and !a.connected:
				walk = .48
				if a.state in INSIDE:
					walk = 2.74 if a.state == "Shoulder drive" else 1.36
				elif a.state in ["Lance Strike", "Rocket Knee", "Comet Heel"]:
					walk = 2.53
			elif a.state in INSIDE:
				# Carry a missed charge through, circle off a jammed elbow.
				var chase = .58 if !a.connected else -.67
				walk = chase * (1. - smoothstep(a.entry + a.exit, a.duration, a.clock))
				circle = a.orbit * (1.14 if a.connected else .38)
			elif a.connected and a.state == "Rocket Knee":
				walk = -1.52
			elif a.connected and a.state == "Push kick":
				walk = -.69
				circle = a.orbit * .47
			elif (
				a.connected
				and a.state in ["Jab", "Cross", "Lance Strike"]
				and arm_range(a, 1.96) > arm_range(b, 1.96) + .17
			):
				# Angle off after landing a straight to preserve the reach advantage.
				walk = clampf((d - 1.96 * a.height) * 3., -1.64, 0.)
				circle = .92 * a.orbit
			elif a.connected and a.state in PUNCHES:
				# Follow a retreat or turn off a jammed line during recovery.
				walk = clampf((d - arm_range(a, 1.78) - a.range_bias) * 3.4, -.96, 1.4)
				circle = a.orbit * (.46 + 2.4 * maxf(a.range_bias, 0.))
		elif a.state == "Feint":
			var beat = a.clock / a.duration
			var intent = a.mind.intent
			var advance = smoothstep(.03, intent.sell, beat)
			walk = clampf((d - 1.46) * 4.8, 0., 1.68) * advance
			if intent.bait <= 0. and intent.pressure < .23:
				walk -= 1.45 * smoothstep(intent.sell, .84, beat)
			circle = a.orbit * (1.47 if intent.bait > 0. else .95) * sin(PI * beat)
		elif a.state == "Step":
			var pocket = arm_range(a, 1.79) + a.range_bias + a.mind.range_goal
			var intent = a.mind.intent
			if intent.ready:
				pocket -= .159 * intent.pressure
				if intent.drawing > 0.:
					pocket += .214
			# Close in bursts. Start braking for the combined closing
			# speed, then allow a pocket of space without chasing every sway.
			var closing = (a.vel - b.vel).dot(dir)
			var space = d - pocket - clampf(closing * .107, -.18, .41)
			var stride = smoothstep(a.opening_delay, a.opening_delay + .115, a.clock)
			var approach = maxf(0., absf(space) - .085)
			var pace = minf(sqrt(13. * approach), approach * 5.8)
			walk = clampf(signf(space) * pace, -1.48, 2.55 * a.advance) * stride
			var pressure = smoothstep(-.31, .6, a.mind.challenge)
			# Cut across a retreating opponent's path instead of tracing
			# a curve directly behind them.
			circle = lerpf(a.lateral * a.orbit, a.mind.drift * 1.34, pressure * .74) * (.35 + .65 * stride)
			if intent.ready:
				circle = intent.lateral(a, a.mind.drift, stride)
			if a.broken[5] >= 0:
				# Settle the one remaining contact when already within
				# reach. Repeated lateral hops waste the available opening.
				var settle = smoothstep(.06, .46, approach)
				walk *= .34 + .66 * settle
				circle *= .18 + .63 * settle
		elif a.state == "Angle":
			var room = minf(2.62, maxf(arm_range(a, 2.17) + .16, arm_range(b, 1.96) + .13))
			walk = clampf((d - room) * 4.7, -1.76, .32)
			circle = a.orbit * (1.22 + .62 * smoothstep(fence_radius - 2.85, fence_radius - 1.59, a.pos.length()))
		elif a.state == "Circle":
			walk = clampf((d - 2.23 - a.mind.range_goal * .57) * 3.2, -1.21, .79)
			circle = 1.38 * a.orbit
			if count and !team:
				# Yield the floor, then wait near the neutral side instead
				# of orbiting the downed bot or starting a combination.
				walk = clampf((d - 2.96) * 2.8, -1.56, 0.)
				circle = a.orbit * .28 * smoothstep(.35, 1.18, 3.22 - d)
		elif a.state == "Retreat":
			walk = -1.52 if d < 2.41 else 0.
			circle = .87 * a.orbit
		elif a.state == "Slip":
			# The orbit axis is -local X. Step with the head.
			circle = -.99 * a.side
		elif a.state == "Roll":
			circle = -a.side * 1.36 * smoothstep(.08, .55, a.clock / a.duration)
			walk = .573 if d > 1.66 else 0.
		elif a.state == "Pull":
			walk = -1.32 * (1. - smoothstep(.42, .89, a.clock / a.duration))
			circle = -.48 * a.side
		elif a.state == "Block" and a.mind.warning:
			# Set the treads to absorb a blow. Only a reaching parry
			# actively steps into the approaching arm. A low cover can
			# pivot away as the ribs close over the elbow.
			if a.mind.parry != 0:
				walk = clampf((d - 1.48) * 1.36, 0., .59)
				circle = -.46 * a.mind.parry
			elif a.mind.protect > 0.:
				walk = clampf((d - 1.84) * 1.84, -.36, 0.)
				circle = a.orbit * .62 * a.mind.protect
		if !moving or a.clock < a.entry or a.clock > a.entry + a.exit:
			tracking = true
		if a.broken[5] >= 0 and a.state in Rig.ARM_DRIVES and a.clock < a.entry + a.exit:
			# Shorten the lunge over one foot. The remaining travel
			# must come from the hip and shoulder or the punch misses.
			walk = clampf(walk, -.24, .38)
			circle *= .18
	# A torque-limited turn settles onto the line to the opponent. Keep
	# the existing commitment window during the actual strike.
	var error = angle_difference(a.yaw, atan2(dir.x, dir.z))
	var turn = clampf(error * 13., -4.85, 4.85)
	var turning = tracking or a.held or a.grabbed
	if a.down > 0. and a.air == 0.:
		var brake = 3.2 if a.down_time < a.fall_span else 16.
		a.turn_rate = move_toward(a.turn_rate, 0., brake * dt)
	elif a.air <= 0. and (a.broken[5] < 0 or a.step < 0):
		var rate = (32. if turning else 19.) * 135. / a.mass
		if a.broken[5] >= 0:
			rate *= .63
		a.turn_rate = move_toward(a.turn_rate, turn if turning else 0., rate * dt)
	a.yaw += a.turn_rate * dt
	var desired = (
		(dir * walk + dir.cross(Y) * circle) * (.55 + a.stats[1] * .006) * (1. if a.broken[5] < 0 else .57)
	)
	if team and !busy and !moving:
		desired = team.steer(self, i, desired, dir, d)
	if moving and !busy and a.clock >= a.entry and a.clock < a.entry + a.exit and !a.connected:
		if a.stroke == Vector3.ZERO:
			a.launch = Basis(Y, a.yaw).z
			var reach = .118 + .104 * (a.effort - 1.)
			a.stroke = (a.aim - a.pos - Y*a.air) / a.height + a.launch * reach
		# A lunge pushes along the planted line even if the opponent
		# circles away. Retain the transverse momentum of the approach.
		desired = a.launch * desired.length() + a.vel.slide(a.launch) * .78
	# Brake before the octagon edge and keep the tangential component.
	# External impulses still resolve against the physical wall in constrain().
	var edge = fence_radius - Spec.APRON
	if a.pos.length_squared() > (edge - .6) * (edge - .6):
		for j in 8:
			var angle = j * PI * .25
			var normal = Vector3(sin(angle), 0, cos(angle))
			var approach = smoothstep(edge - .55, edge - .05, a.pos.dot(normal))
			desired -= normal * maxf(0., desired.dot(normal)) * approach
	if a.down > 0.:
		a.drive = Vector3.ZERO
		a.fall.coast(a, dt)
	else:
		if sky and a.state == "Veer":
			a.drive = Vector3.ZERO
		elif a.air == 0.:
			traction(a, desired, busy and !finishing, dt)
		else:
			a.drive = Vector3.ZERO
		a.pos += a.vel * dt
	a.prev_guard = a.guard
	var cover = 1. if a.state in ["Block", "Check"] else .46 if a.state == "Angle" else 0.
	if a.state in ["Step", "Angle"] and d < 2.67:
		# Cover the exposed approach when the opponent has a long reach.
		var deficit = arm_range(b, 1.96) - arm_range(a, 1.96)
		cover = maxf(cover, .79 * smoothstep(.24, .44, deficit))
	var lift = 0. if busy else cover
	a.guard_rate += ((lift - a.guard) * 484. - 38. * a.guard_rate) * dt
	a.guard = clampf(a.guard + a.guard_rate * dt, 0., 1.)
	var dodge = a.side if !busy and a.state == "Slip" else 0.
	if !busy and a.state == "Roll":
		dodge = a.side * lerpf(-.45, .74, smoothstep(.16, .63, a.clock / a.duration))
	var speed = 18. if a.kit[1] == 1 else 15.
	if a.kit[1] == Spec.RELAY and dodge == 0.:
		speed = 20.
	a.slip_rate += ((dodge - a.slip) * speed - a.slip_rate * 1.64) * speed * dt
	a.slip = clampf(a.slip + a.slip_rate * dt, -1., 1.)


func constrain(dt = 1. / 60.):
	if team:
		team.space(self, dt)
	else:
		constrain_pair(fighters[0], fighters[1], dt, grip >= 0)
	confine()


# A fallen chassis no longer occupies a standing cylinder. Project the
# shoulders, pelvis and intact treads onto the mat. The remaining fighter
# can circle the wreck but cannot scoot it along with an invisible spacer.
func floor_contact(prone, walker, dt):
	if walker.down > 0. or walker.air > .52:
		return
	var edge = walker.pos - prone.pos
	if edge.length_squared() > 10.24:
		return
	var normal = edge.normalized() if edge.length_squared() > .0001 else Vector3.RIGHT
	var separation = minf(1.16, 1.03 * prone.height) - edge.length()
	if prone.down > .48:
		var root = prone.vol[0][2]
		for k in [0, 11, 20]:
			if prone.vol[1][k] <= 0.:
				continue
			var axis = (prone.vol[0][k] - root).slide(Y)
			var delta = (walker.pos - root).slide(Y)
			delta -= axis * clampf(delta.dot(axis) / maxf(.001, axis.length_squared()), 0., 1.)
			var radius = .43 * walker.height + (.38 if k == 0 else .19) * prone.height
			var depth = radius - delta.length()
			if depth > separation and delta.length_squared() > .0001:
				separation = depth
				normal = delta.normalized()
	if separation > -.16:
		# Brake the closing component only. Save tangential momentum.
		var closing = maxf(0., -walker.vel.dot(normal))
		var brake = smoothstep(-.16, .0, separation)
		walker.vel += normal * closing * brake
		walker.pos += normal * clampf(separation, 0., dt * 2.64)


func constrain_pair(a, b, dt, tied):
	if !tied and (a.state == "Down" or b.state == "Down"):
		var prone = a if a.state == "Down" else b
		floor_contact(prone, b if a.state == "Down" else a, dt)
		clearance = minf(1.598, a.pos.distance_to(b.pos))
		return
	var delta = b.pos - a.pos
	var d = delta.length()
	var dir = delta.normalized() if d > .0001 else Vector3.RIGHT
	var grapple = a.state in GRABS or b.state in GRABS
	var min_gap = 1.207 if grapple else 1.598
	var mobile = !tied and !grapple and a.broken[5] < 0 and b.broken[5] < 0 and !sky
	if mobile and d < 1.98:
		min_gap = minf(min_gap, BodyContact.stance(a, dir) + BodyContact.stance(b, -dir))
	for actor in [a, b]:
		if actor.state in INSIDE:
			# Relax the engagement buffer, never pull either fighter into range.
			var fold = smoothstep(0., actor.entry, actor.clock)
			var return_at = actor.entry + actor.exit * actor.strike_stop
			var release = smoothstep(return_at, actor.duration, actor.clock)
			var gap = 1.18 if actor.state == "Elbow" else .97
			min_gap = minf(min_gap, lerpf(1.598, gap, fold * (1. - release)))
		elif actor.state == "Feint":
			min_gap = minf(min_gap, 1.598 - .207 * sin(PI * actor.clock / actor.duration))
		elif actor.state == "Rocket Knee":
			var entry = smoothstep(.03, actor.entry, actor.clock)
			var release = smoothstep(actor.entry + actor.exit, actor.duration, actor.clock)
			min_gap = minf(min_gap, 1.598 - .52 * entry * (1. - release))
	if tied:
		min_gap = fighters[grip].wrestle.couple(a, b, dir, d, dt)
	# Leave room for both fighters to step out of the pocket on release.
	if finishing:
		min_gap = minf(min_gap, .81 if finishing.index in [Finisher.FREIGHT_TRAIN, Finisher.BLACKOUT] else 1.13)
	var inv_mass = 1. / a.mass + 1. / b.mass
	if mobile and !finishing and d < min_gap + .194 and d > min_gap:
		# Brake progressively as supporting shins converge. No impulse
		# across the lane, and no discontinuity when the stance narrows.
		var closing = (a.vel - b.vel).dot(dir)
		var space = d - min_gap
		var brake = minf(13.4 * dt, maxf(0., closing - space * 8.3))
		brake *= 1. - smoothstep(.09, .194, space)
		a.vel -= dir * (brake / (a.mass * inv_mass))
		b.vel += dir * (brake / (b.mass * inv_mass))
	# After a tie-up or a body check the stance widens only as quickly
	# as the roots actually move apart. Let each chassis accelerate
	# out of the pocket according to its mass.
	if min_gap > clearance and d < min_gap and !tied:
		var opening = (b.vel - a.vel).dot(dir)
		var pace = minf(1.96, (min_gap - d) * 9.)
		var change = clampf(pace - opening, 0., 12. * dt)
		a.vel -= dir * (change / (a.mass * inv_mass))
		b.vel += dir * (change / (b.mass * inv_mass))
	clearance = minf(min_gap, maxf(clearance, d))
	if d < clearance:
		var c = dir * (clearance - d) / inv_mass
		a.pos -= c / a.mass
		b.pos += c / b.mass
		var impulse = maxf(0., (a.vel - b.vel).dot(dir)) / inv_mass
		a.vel -= dir * impulse / a.mass
		b.vel += dir * impulse / b.mass


func confine():
	for body in fighters:
		var helmet = Vector3.ZERO
		if body.down > 0.:
			helmet = Basis(Y, body.yaw) * body.fall.head_offset
		for j in 8:
			var angle = j * PI * .25
			var normal = Vector3(sin(angle), 0, cos(angle))
			# Leave space for the falling helmet inside the active fence.
			var limit = fence_radius - Spec.APRON
			if body.down > 0.:
				var room = fence_radius - .34 - helmet.dot(normal)
				limit = lerpf(limit, minf(limit, room), smoothstep(.14, .77, body.down))
			var depth = body.pos.dot(normal) - limit
			if depth > 0:
				body.pos -= depth * normal
				body.vel -= 1.23 * maxf(0., body.vel.dot(normal)) * normal


# The luminous core expands from the solved wrist. Test the nearest
# exposed sphere along that short cone, including a shielding forearm.
# Hot gas transfers heat once per burst, never a remote punch or grip.
func flame_contact(a,b,k):
	var j = int(a.side > 0)
	if a.pose.jet <= 0. or a.broken[3] == j or a.broken[4] == j:
		return []
	var axis = Basis(Y,a.yaw)*Basis.from_euler(a.pose[8*j+3]).z
	var origin = a.vol[0][k]+axis*((Spec.FLARE_PORT-.063)*a.height)
	var best = Spec.FLARE_REACH*a.height*(1. if a.connected else a.pose.jet)
	var result_hit = []
	for link in b.vol[0].size():
		var r = b.vol[1][link]
		if r <= 0.:
			continue
		var delta = b.vol[0][link]-origin
		var along = delta.dot(axis)
		if along < -r:
			continue
		var radial = delta-axis*along
		var width = .061*a.height + .115*maxf(0.,along)
		var miss = maxf(0.,radial.length()-width)
		if miss >= r:
			continue
		var entry = maxf(0.,along-sqrt(r*r-miss*miss))
		if entry >= best:
			continue
		best = entry
		a.pose.obstruction = best / a.height
		if a.connected:
			continue
		var spot = origin+axis*entry+radial.limit_length(width)
		result_hit = [b.vol[2][link],spot,axis,0.,link,k,1.]
	return result_hit


# The drive clock orders the arm to brake. Inertia can keep the knuckles
# moving through the target for a few more ticks. Leave the sweep live
# only while that motion can reach real metal. Once the arm clears or
# starts withdrawing it cannot land a second, backwards hit.
func coast(a, b, dt: float):
	var past: float = a.clock - (a.entry + a.exit)
	if past < 0. or past - dt >= a.coast or a.state in KICKS:
		return
	var limit: float = minf(.061, a.exit * .29)
	if a.coast >= limit:
		return
	var k = striking_slot(a)
	var point: Vector3 = a.prev[0][k]
	var speed: Vector3 = (a.vol[0][k] - point) / dt
	if speed.length_squared() < 2.25 or speed.dot(a.launch) < -.93:
		return
	var span := minf(limit - past + dt, .044)
	for slot in 21:
		var radius: float = b.vol[1][slot]
		if radius <= 0.:
			continue
		var offset: Vector3 = b.prev[0][slot] - point
		var reach: float = radius + a.vol[1][k] + .18
		if offset.length_squared() >= reach * reach or speed.dot(offset) <= .51 * offset.length():
			continue
		var path: Vector3 = speed - (b.vol[0][slot] - b.prev[0][slot]) / dt
		if Rig.sweep(offset, -path * span, radius + a.vol[1][k] + .067) <= 1.:
			a.coast = minf(past + .001, limit)
			return


func collision(i, dt, receiver = -1):
	var a = fighters[i]
	var b = fighters[targets[i] if receiver < 0 else receiver]
	# After first contact only the visual front follows moving armor.
	if a.connected and a.effect == Spec.FLARE_FX and a.pose.jet > 0.:
		flame_contact(a,b,striking_slot(a))
	if !MOVES.has(a.state) or a.connected or a.held or b.down > 0. or (b.air > .04 and (!sky or a.state in GRABS)):
		return []
	if !can_execute(a, a.state, int(a.side > 0)):
		return []
	var previous = a.clock - dt
	if a.clock < a.entry or previous >= a.entry + a.exit + a.coast:
		return []
	var start = maxf(0., (a.entry - previous) / dt)
	var finish = minf(1., (a.entry + a.exit + a.coast - previous) / dt)
	var k = 9 if a.side == 1 else 0
	var indices = [striking_slot(a)]
	if a.effect == Spec.FLARE_FX:
		return flame_contact(a,b,indices[0])
	if a.state in GRABS:
		if b.down > 0.:
			return []
		indices = [7, 16]
	elif a.state == "Rocket Knee":
		indices = [k + 9]
	elif a.state in KICKS:
		indices = [k + 11, k + 10]
	var hit = Rig.contact(a, b, indices, dt, start, finish, a.state in GRABS)
	if !hit.is_empty() and previous + dt * hit[6] > a.entry + a.exit:
		var strike: Vector3 = a.vol[0][hit[5]] - a.prev[0][hit[5]]
		if hit[3] < 1. or strike.dot(hit[2]) < dt * .63:
			return []
	return hit


func stop_strike(a, b, hit, dt, clash = false, block = false):
	# The sweep locates contact inside the fixed tick. Re-sample at that
	# extension before recording damage, live display and replay.
	var when = a.clock - dt * (1. - hit[6])
	a.strike_stop = clampf((when - a.entry) / a.exit, 0., 1.)
	# A braced surface returns momentum. A yielding or glancing contact
	# leaves time for the distal link and torso to finish their arcs.
	var k = hit[5]
	var j = hit[4]
	var incoming = (a.vol[0][k] - a.prev[0][k]) / dt
	var relative = incoming - (b.vol[0][j] - b.prev[0][j]) / dt
	var shear = relative.slide(hit[2]).length() / maxf(.01, relative.length())
	var give = clampf((a.mass / b.mass) * (.79 + .32 * shear) * (.72 + .28 * a.balance), .46, 1.18)
	if block or clash:
		give *= .26 if block else .12
	var span = minf(.09, a.exit * .40) * give
	# Reserve time to gather the leg or fold the arm after a late contact.
	var reset = a.clock + span + (.29 if a.state in KICKS else .191)
	if !finishing or finishing.final_blow() or a.state in KICKS:
		a.duration = maxf(a.duration, reset / Rig.CHAIN_AT)
	a.stop_time = a.clock
	a.follow = {"source": k, "normal": hit[2], "span": span,
		"carry": minf(1. - a.strike_stop, span / a.exit * (.34 + .16 * shear))}
	if a.state in INSIDE:
		# The belt and spine have integrated the *whole* tick. Rewind
		# their angular travel to time of impact too, or a fast shoulder
		# can rotate through the block even after the hips have stopped.
		var remaining = dt * (1. - hit[6])
		a.body.belt.value -= a.body.belt.velocity * remaining
		a.body.spine.value -= a.body.spine.velocity * remaining
		a.pose = sample(a)
		a.vol = Rig.shapes(a)
		# The shoulder, helmet and elbow have no independent endpoint
		# motor. The legs can still yield as the root carries through
		# the last fraction of the tick. Keep the planted soles fixed.
		var surface = a.vol[0][k] + hit[2] * a.vol[1][k]
		var correction = (hit[1] - surface).limit_length(.095 * a.height)
		if correction.length_squared() > .000016:
			a.body.center.value += Basis(Y, -a.yaw) * correction / a.height
			a.pose = sample(a)
			a.vol = Rig.shapes(a)
		return
	if a.state not in KICKS:
		var inv = Basis(Y, -a.yaw)
		var radii = b.vol[1][j] + a.vol[1][hit[5]]
		var center = b.vol[0][j] - hit[2] * radii
		if clash:
			# Both active surfaces stop at the same swept point.
			center = hit[1] - hit[2] * a.vol[1][hit[5]]
		Rig.seat_contact(a, int(a.side > 0), inv * (center - a.pos - Y*a.air) / a.height)
	elif !a.motor.is_empty():
		# Back the striking foot up to its actual swept contact. A knee
		# strike is driven by the thigh and does not use this motor.
		var correction = a.prev[0][k].lerp(a.vol[0][k], hit[6]) - a.vol[0][k]
		a.motor.contact = a.motor.pos + Basis(Y, -a.yaw) * correction / a.height
	if a.state in KICKS:
		a.pose = sample(a)
	if a.motor.has("velocity"):
		var normal = Basis(Y, -a.yaw) * hit[2]
		var inward = maxf(0., a.motor.velocity.dot(normal))
		var rebound = -.21 if clash or block else .29 * give
		a.motor.velocity = a.motor.velocity.slide(normal) * .71 + normal * inward * rebound
		a.motor.erase("contact")
		if a.state not in KICKS:
			a.body.guard[int(a.side > 0)].velocity = a.motor.velocity
	a.vol = Rig.shapes(a)


# Non-scoring contact can migrate across plates after an impact.
# A loose guard gives at the wrist and elbow while the attacking chain
# checks against it. Preserve both hinge planes on the next motor tick.
func move_guard(b, index: int, n: Vector3, depth: float) -> float:
	var side = b.vol[3][index]
	if side < 0 or b.held or b.down > 0. or b.state in GRABS:
		return 0.
	if b.state in MOVES and b.state not in KICKS and int(b.side > 0) == side:
		return 0.
	var old = b.vol[0][index]
	var slot = 7 + 9 * side
	# A glove already braced against the helmet or chest has no
	# room to yield farther. Leave the residual to the other chain.
	for bone in [0, 1]:
		var away = b.vol[0][slot] - b.vol[0][bone]
		var inward = -n.dot(away.normalized())
		if inward > .02:
			var room = away.length() - b.vol[1][bone] - b.vol[1][slot] + .014
			depth = minf(depth, room / inward)
	if depth <= .001:
		return 0.
	var local = Basis(Y, -b.yaw) * -n
	var link = side * 8
	Rig.project_chain(b.pose, link, false, .499 * Spec.arm_scale[b.kit[3]], slot - index, local, depth / b.height)
	Rig.brace_arm(b, b.pose, side)
	Rig.accept_bend(b, b.pose, link, side, false)
	b.body.guard[side].constrain(b.pose[link + 2])
	b.vol = Rig.shapes(b)
	return maxf(0., n.dot(b.vol[0][index] - old))


func separate_links(a, b, dt, before_sweep = false):
	if !before_sweep and (a.follow.is_empty() or !a.connected or a.state in INSIDE):
		return
	var leg = a.state in KICKS
	if !before_sweep:
		var age = a.clock - a.stop_time
		if age > (.345 if leg else .244) or a.clock >= Rig.reset_time(a):
			return
		# The standing guard takes over on withdrawal. During a fall
		# there is no opposing guard and no standing pressure solve.
		if !leg and b.down <= 0. and b.air <= .04 and !Rig.loaded_glove(a):
			return
	var side = int(a.side > 0)
	var base = 9 * side
	var tip = base + (11 if leg else 7)
	# After contact the elbow can get wedged behind a raised glove.
	# Resolve it with the forearm, so clearing it later cannot push
	# a braced hand back through a strike that has already stopped.
	var first = tip - (2 if leg or !before_sweep else 1)
	var link = 8 * side + (4 if leg else 0)
	var inv = Basis(Y, -a.yaw)
	var p = a.pose
	var length = .595 * Spec.leg_scale[a.kit[5]] if leg else .499 * Spec.arm_scale[a.kit[3]]
	var start = p[link + 2]
	var changed = false
	var best_depth = INF
	var best_pose = []
	var room = lerpf(.081, .029, b.guard) * b.height
	# A boot inside a layered guard may need to clear several links.
	# Most contacts exit as soon as the surface is free.
	const MAX_PASSES = 10
	for pass_index in MAX_PASSES:
		var depth = .003
		var axis = Vector3.ZERO
		var joint = -1
		var plate = -1
		var surface_speed = 0.
		for k in range(first, first + 1 if before_sweep else tip + 1):
			var radius = a.vol[1][k]
			if radius <= 0.:
				continue
			var center = a.vol[0][k]
			for j in b.vol[1].size():
				var extent = b.vol[1][j]
				if extent <= 0.:
					continue
				var delta = b.vol[0][j] - center
				var limit = extent + radius - depth
				if limit <= 0. or delta.length_squared() >= limit * limit:
					continue
				# Keep the approach side even if a fast tip has already
				# crossed the middle of a small, moving guard sphere.
				var old = b.prev[0][j] - a.prev[0][k]
				var n = delta.normalized()
				if old.length_squared() > .0001 and old.distance_squared_to(delta) > .0009:
					# A grazing shin can travel a substantial fraction of
					# its diameter within one tick. Resolve along the entry
					# normal, not through the far side of the other boot.
					var toi = Rig.sweep(old, delta - old, radius + extent)
					if toi < 1.:
						n = old.lerp(delta, toi).normalized()
					elif old.dot(delta) <= 0.:
						n = old.normalized()
				if n == Vector3.ZERO:
					n = (b.pos - a.pos).normalized() if before_sweep else a.follow.normal
				depth = extent + radius - delta.dot(n)
				axis = inv * n
				joint = k
				plate = j
				var drift = b.vol[0][j] - b.prev[0][j]
				surface_speed = (drift / dt - a.vel).dot(n) / a.height
		if joint < 0:
			break
		if room > .003 and depth > .009 and plate in [5, 6, 7, 14, 15, 16]:
			var share = lerpf(.66, .22, b.guard)
			if before_sweep:
				# A fast, loaded forearm can clear a loose hand on the
				# way in. Let the effective mass and closing speed decide
				# how much of the correction the defender must absorb.
				var path = (a.vol[0][joint] - a.prev[0][joint]) / dt - a.vel
				var approach = path.dot(Basis(Y, a.yaw) * axis) / a.height
				var speed = maxf(0., approach - surface_speed)
				var weight = strike_mass(a, joint) / b.mass
				share += (.308 - .063 * b.guard) * smoothstep(.067, .66, speed * weight)
			var amount = minf(room, depth * share)
			var give = move_guard(b, plate, Basis(Y, a.yaw) * axis, amount)
			room -= amount
			if give > .001:
				depth = maxf(.003, depth - give)
				best_depth = INF
		# A folded knee or elbow cannot shorten its upper link. Let
		# the suspension give before turning the limb away.
		if !before_sweep and pass_index == 0 and joint == tip - 2 and depth > .018:
			var upper = (p[link + 1] - p[link]).normalized()
			var load = smoothstep(.47, .93, axis.dot(upper))
			if load > 0.:
				a.body.center.value -= axis.slide(Y) * minf(.035, depth / a.height) * load
				a.pose = sample(a)
				p = a.pose
				a.vol = Rig.shapes(a)
				continue
		# A boot can get caught between the guard and chest. Bias
		# opposing constraints back toward the approach side and
		# retain the least embedded solution if they cannot agree.
		if depth < best_depth:
			best_depth = depth
			best_pose = [p[link + 1], p[link + 2], p[link + 3]]
		if pass_index == MAX_PASSES - 1:
			p[link + 1] = best_pose[0]
			p[link + 2] = best_pose[1]
			p[link + 3] = best_pose[2]
			a.vol = Rig.shapes(a)
			break
		if pass_index >= 2:
			var toward = inv * (b.pos - a.pos).normalized()
			axis = (axis + toward * .68).normalized()
		changed = true
		var correction = minf(.143, (depth - .002) / a.height)
		if !leg and joint == tip - 1 and pass_index < 2:
			# A bent elbow can roll around the line to the glove before
			# the collision has to divert the whole punch.
			var chord = (p[link + 2] - p[link]).normalized()
			var radial = p[link + 1] - (p[link] + p[link + 2]) * .5
			var leverage = chord.cross(radial).dot(axis) * .47
			if absf(leverage) > .041:
				var turn = clampf(-correction / leverage, -.134, .134)
				var adjust = radial.rotated(chord, turn) - radial
				p[link + 1] += adjust
				p[link + 3] = Rig.seat_wrist(p[link + 1], p[link + 2], p[link + 3], .37)
				correction = maxf(0., correction + adjust.dot(axis) * .47)
		Rig.project_chain(p, link, leg, length, tip - joint, axis, correction)
		if leg:
			Rig.seat_boot(p, side, a.kit[5])
		if a.motor.has("velocity"):
			# Remove closing speed only. Never drag a hand after an
			# escaping opponent or add energy to a withdrawing kick.
			var closing = a.motor.velocity.dot(axis) - maxf(0., surface_speed)
			a.motor.velocity -= axis * maxf(0., closing)
		a.vol = Rig.shapes(a)
	if changed:
		Rig.accept_bend(a, p, link, side, leg)
		if a.motor.has("pos"):
			a.motor.pos += p[link + 2] - start
		if !leg:
			a.body.guard[side].constrain(p[link + 2])


# How well can the current stance resist a horizontal impulse? Project
# the moving mass a short way along the shove, then measure how far a
# supporting tread is from that line. A heel pivot changes the load point.
func brace_at(a, center: Vector3, direction: Vector3) -> float:
	if a.down > 0. or a.air > 0. or a.feet.is_empty():
		return 0.
	var load = center + .12 * (a.vel + a.mass_rate) + .36 * a.height * direction.slide(Y)
	var support: Vector3
	var contacts = 0
	for j in 2:
		if j == a.broken[5] or j == a.step:
			continue
		if (a.state in KICKS or a.state == "Check" or a.blend_kick) and j == int(a.side > 0) and a.pose[6 + 8 * j].y > .15:
			continue
		var foot = Rig.foot_pressure(a, j)
		if contacts == 0:
			support = foot
		else:
			support = Geometry3D.get_closest_point_to_segment(load, support, foot)
		contacts += 1
	if contacts == 0:
		return 0.
	var reach = (load - support).slide(Y).length() / a.height
	return (1. - smoothstep(.10, .71, reach)) * (1. - .32 * a.load_error)


# Squared radius of gyration about the vertical axis. Narrow frames
# turn more readily. Arms disconnected at the shoulder lose their share.
func yaw_radius_squared(a) -> float:
	var width = Spec.span[a.kit[1]]
	var arms = .29 if a.broken[3] < 0 else .145
	return (.098 + width * width * arms) * a.height * a.height


func strike_mass(a, slot):
	# Outside of body checks only part of the frame couples to a strike.
	# Faster actuators carry a little more of the limb
	# through contact. Losing a limb still removes its full contribution.
	var coupling = a.mass
	if a.state not in INSIDE and a.state not in GRABS:
		coupling += (132. - a.stats[4]) * .72
		coupling *= 1. + .003 * (a.stats[1] - 68)
	var drive = coupling * MOVES[a.state][5] * (.695 + a.stats[0] * .004)
	drive *= 1.14 if a.effect >= 0 and a.kit[2] == 0 else 1.
	drive *= 1.1 if a.kit[3] == 0 and a.state == "Hook" else 1.
	if a.kit[3] == Spec.SABLE and a.state in ["Hook", "Crosscut", "Lift Hook"]:
		drive *= 1.08
	if a.kit[1] == 0 and a.state in ["Hook", "Cross", "Uppercut"]:
		drive *= 1.115
	if a.broken[4] >= 0 and slot == 7 + 9 * a.broken[4]:
		drive *= .64
	if a.state in INSIDE:
		var zone = 0 if a.state == "Head ram" else 1 if a.state == "Shoulder drive" else 3
		drive *= .61 + .39 * Integrity.condition(a, zone, int(a.side > 0))
	if a.broken[5] >= 0:
		drive *= .58 if a.step >= 0 else .84
	drive *= .75 + .25 * a.balance
	return drive


func clash_strikes(hits, dt, left = 0, right = 1):
	# Both sweeps saw the same pair of attacking limbs. Resolve the pair
	# once. The strike bringing more normal momentum carries through.
	var pressure = []
	for i in 2:
		var a = fighters[left if i == 0 else right]
		var slot = hits[i][5]
		var advance = (a.vol[0][slot] - a.prev[0][slot]).dot(hits[i][2])
		pressure.append(strike_mass(a, slot) * advance)
	var winner = int(pressure[1] > pressure[0])
	var first = right if winner else left
	var other = left if winner else right
	if team:
		team.receiver[other] = first
	var b = fighters[other]
	b.connected = true
	b.chain = 0
	stop_strike(b, fighters[first], hits[1 - winner], dt, true)
	impact(first, hits[winner], dt, true, null, other)


func catch_grip(i, victim):
	var a = fighters[i]
	var b = fighters[victim]
	held_index = victim
	targets[i] = victim
	targets[victim] = i
	grip = i
	grip_time = 0.
	a.wrestle = TieUp.new(a, b)
	grip_span = a.wrestle.span
	a.grabbed = true
	a.duration = maxf(a.duration, a.clock + grip_span + .336)
	b.held = true
	transition(b, "Stagger", grip_span + .19)


func resolve_grip(dt):
	var a = fighters[grip]
	var b = fighters[held_index]
	a.wrestle.observe(b, dt)
	var weight = a.wrestle.pull
	Rig.bind_arms(a, b, weight, true)
	Rig.bind_arms(b, a, weight, false)
	a.vol = Rig.shapes(a)
	b.vol = Rig.shapes(b)
	if grip_time < grip_span:
		return
	# Contact on a reaching glove can start a tie-up, but the lift needs
	# purchase on the shoulder girdle. Check both hands after reach limits.
	var contact = []
	var grips = 0
	for j in 2:
		if j == a.broken[3] or j == a.broken[4]:
			continue
		var k = 7 + j * 9
		var slot = Rig.socket(b, 1 - j)
		var offset = b.vol[0][slot] - a.vol[0][k]
		if offset.length() > a.vol[1][k] + b.vol[1][slot] + .042:
			continue
		grips += 1
		if !contact.is_empty() and 2 * j - 1 != a.side:
			continue
		var normal = offset.normalized()
		var point = b.vol[0][slot] - normal * b.vol[1][slot]
		contact = [b.vol[2][slot], point, normal, 1., slot, k, 1.]
	if grips == 2 or (grips == 1 and a.state == "Clinch"):
		impact(grip, contact, dt)
	else:
		a.chain = 0
		b.counter = .36
	release_grip()


func release_grip():
	var a = fighters[grip]
	var b = fighters[held_index]
	a.grabbed = false
	if a.wrestle:
		a.wrestle.released = a.clock
	b.held = false
	grip = -1
	held_index = -1
	# Carry the paired pose into follow-through without freezing the feet.
	for actor in [a, b]:
		if actor.state == "Down":
			continue
		actor.blend_from = actor.pose
		actor.blend_time = .15
		actor.blend_start = actor.clock


func impact(i, hit, dt, clash = false, bolt = null, victim = -1):
	if victim < 0:
		victim = targets[i]
	var a = fighters[i]
	var b = fighters[victim]
	var danger = team and targets[victim] == (i ^ 2) and b.state in MOVES and !b.connected and b.clock < b.entry + b.exit
	# A launched Comet can arrive after its owner starts another
	# action. Keep that action and its contact window independent.
	var remote = bolt != null
	var move = "Comet" if remote else a.state
	var effect = -1 if remote else a.effect
	var counter = !remote and a.is_counter
	var zone = hit[0]
	# Refuse stale contacts after a joint fails, including a glove that
	# has just been replaced by an exposed wrist at the same array index.
	var target_side = b.vol[3][hit[4]]
	if b.vol[1][hit[4]] <= 0. or a.vol[1][hit[5]] <= 0.:
		return
	if target_side >= 0 and !Integrity.attached(b.broken, zone, target_side):
		return
	var p = hit[1]
	var n = hit[2]
	# Keep both velocities before stopping the strike at the swept surface.
	# Grazing motion strips paint along the plate. A detached piece also
	# carries the local velocity of the link it was torn from.
	var carried = (b.vol[0][hit[4]] - b.prev[0][hit[4]]) / dt
	var travel = (a.vol[0][hit[5]] - a.prev[0][hit[5]]) / dt - carried
	if remote:
		travel = bolt - carried
	var speed = minf(13., hit[3])
	# A glancing strike transfers some tangential momentum along
	# the plating. Use the actual swept direction, including the motion
	# of the target. A stationary or perfectly square impact has no drag.
	var burning = effect == Spec.FLARE_FX
	var grab = move in GRABS
	if !burning and !clash and !grab:
		var drag = .23 if move in KICKS else .16
		if effect >= 0:
			drag = Interception.DRAG[effect]
		var tangent = travel.slide(n) / maxf(1., travel.length())
		n = (n + tangent * drag).normalized()
	if grab and grip < 0:
		catch_grip(i, victim)
		return
	# The shoulder plate is exposed even with the hands up. Only an
	# elbow, forearm or glove intercepting in front of the torso can block.
	var guard_link = hit[4] in [5, 6, 7, 14, 15, 16]
	var in_front = (p - b.pos).dot(Basis(Y, b.yaw).z) > .105 * b.height
	var brace = lerpf(b.prev_guard, b.guard, hit[6])
	var using_hand = b.state in MOVES and b.state not in KICKS and int(b.side > 0) == target_side
	if guard_link and !using_hand and b.state not in GRABS:
		var active_guard = lerpf(b.stance.prev_cover[target_side], b.stance.cover[target_side], hit[6])
		if active_guard > .37:
			# A reaching hand is vulnerable until it has physically
			# returned near the helmet or chest. Only the braced side
			# can claim a block, including during a combination.
			var wrist = b.vol[0][7 + 9 * target_side]
			var near = minf(wrist.distance_squared_to(b.vol[0][0]), wrist.distance_squared_to(b.vol[0][1]))
			brace = maxf(brace, active_guard * (1. - smoothstep(.235, .412, near / (b.height * b.height))))
	var block = !clash and !grab and guard_link and in_front and brace > .37
	# Only credit a real interception by the shield, never a state flag.
	# Catching the support leg or the torso scores normally.
	var check = false
	if b.state == "Check" and move in KICKS and !clash and in_front and b.broken[5] < 0:
		var foot = int(b.side > 0)
		check = hit[4] in [9 + foot * 9, 10 + foot * 9]
		check = check and b.pose[6 + foot * 8].y > .31 and b.pose[14 - foot * 8].y <= .145
		block = block or check
	var backing := -1
	if guard_link and !using_hand and !clash and !remote and !burning and !grab and !finishing:
		if !block and brace < .27 and move not in INSIDE and Interception.glance(self, a, b, hit, travel, dt):
			return
		backing = Interception.backing(b, hit[4], n)
	if !remote:
		a.connected = true
	if !remote and !grab and !burning:
		stop_strike(a, b, hit, dt, clash, block)
	# Resolve about the moving mass centers of the two assemblies.
	# Off-axis hits can turn the target at the contact point. That adds
	# r²/I to inverse effective mass along the line of impact.
	var source = a.vol[0][2] + Rig.mass_offset(a, a.vol)
	var target = b.vol[0][2] + Rig.mass_offset(b, b.vol)
	var brace_a = brace_at(a, source, -n)
	var brace_b = brace_at(b, target, n)
	var arm = p - target
	var radius = yaw_radius_squared(b)
	var drive = 13. if remote else strike_mass(a, hit[5])
	if sky and !remote and a.sky.fly and a.sky.commit and a.state == a.sky.attack:
		# Carry a share of the chassis into a square diving hit.
		drive += a.mass*.078*smoothstep(1.,7.,a.vel.dot((b.pos-a.pos).normalized()))
	var target_mass = strike_mass(b, hit[4]) if clash else b.mass
	if !clash and !grab:
		drive *= .9 + .13 * brace_a
		var offset = arm.cross(n).y
		target_mass /= 1. + offset * offset / radius
	var impulse = (1. + .13) * speed / (1. / drive + 1. / target_mass)
	var push = (n + (b.pos - a.pos).normalized() * .51).slide(Y).normalized()
	var absorb = .25 if block else 1.
	if check:
		absorb = .30
	elif block and b.kit[3] == 2:
		absorb = .19
	if block and move == "Pile Driver":
		absorb = .91
	var armor = 1.175 - b.stats[2] * .0024
	var damage = clampf(.012 * impulse * sqrt(speed) * 2.31, 1., 27.) * armor
	if burning:
		var distance = p.distance_to(a.vol[0][hit[5]]) / a.height
		damage = lerpf(15.5,9.5,smoothstep(.36,1.96,distance)) * armor
		b.energy = maxf(0.,b.energy-(2. if block else 7.))
	if clash:
		damage *= .43
	elif counter:
		damage *= 1.18
	if move == "Arc Flash":
		b.energy = maxf(0., b.energy - (12. if block else 27.))
		b.shock = .56
	if move == "Quake Stomp":
		b.balance = maxf(0., b.balance - .56 * smoothstep(0., 7., speed))
	var lift_speed = 0.
	if grab:
		b.energy = maxf(0., b.energy - 13)
		damage = 5. if move == "Clinch" else 13. * a.mass / b.mass
		var launch = a.wrestle.launch(a, b)
		lift_speed = launch.y
		push = launch.slide(Y).normalized()
		impulse = launch.slide(Y).length() / (1. / a.mass + 1. / b.mass)
	if check:
		b.energy = maxf(0., b.energy - 2.)
		b.counter = .636
		a.unsteady = maxf(a.unsteady, .56 * smoothstep(25., 142., impulse))
	elif block:
		b.energy = maxf(0., b.energy - 6.)
		b.counter = .51
		if b.state == "Block":
			b.duration = minf(b.duration, b.clock + .11)
		var j = b.vol[3][hit[4]]
		if b.guard_side != j:
			b.guard_flex = Vector3.ZERO
			b.guard_vel = Vector3.ZERO
		b.guard_side = j
		b.guard_vel += (n + push * .58).normalized() * minf(7.8, impulse * .045)
	if zone in [3, 4] and !block:
		damage *= .775
		# A loose arm gives at the hinge before the chassis takes the load.
		if guard_link and !clash and b.state not in MOVES:
			var arm_side = b.vol[3][hit[4]]
			if arm_side != b.guard_side:
				b.guard_flex = Vector3.ZERO
				b.guard_vel = Vector3.ZERO
			b.guard_side = arm_side
			b.guard_vel += n * minf(7.4, impulse * .047)
	var side = maxi(0, b.vol[3][hit[4]])
	var wear = 1. - Integrity.condition(b, zone, side)
	if wear >= 1.:
		damage *= 1.22
	damage *= absorb * .84
	if b.kit[2] == 2:
		impulse *= .925
	if move == "Comet Heel":
		impulse *= 1.24
	var finale = finishing != null and finishing.final_blow()
	if finishing:
		finishing.landed += 1
		if finale:
			damage = maxf(24., damage * 1.36)
			impulse = maxf(impulse, 3.4 * b.mass)
		else:
			damage *= .52
			impulse *= .31 if finishing.index == Finisher.REDLINE else .55
	var recoil = minf(3.47, impulse / b.mass) * (lerpf(.72, .33, brace_b) if block else 1.)
	if move == "Shoulder drive" and !clash:
		# The broad plate transfers more momentum through a guard than
		# a glove does. Guard still protects the defender from damage.
		if block:
			recoil *= 1.94
		b.balance = maxf(0., b.balance - .19 * minf(1., recoil))
		damage *= .74
	elif move == "Push kick" and !clash:
		# A broad sole distributes the same impulse across more surface.
		# The primary benefit is recovering space, not breaking a plate.
		damage *= .63
		if block:
			recoil *= 1.45
	elif move == "Head ram":
		a.transmitted -= n * minf(3.6, impulse / a.mass * 2.1)
		a.balance = maxf(0., a.balance - .12 * recoil)
	# Apply one impulse at the shared contact. The horizontal exchange
	# is equal and opposite. The vertical component loads the suspension.
	var exchange = push * impulse if grab else n * (recoil * b.mass)
	b.vel += exchange.slide(Y) / b.mass
	if !remote:
		a.vel -= exchange.slide(Y) / a.mass
	var torque = arm.cross(exchange) / b.mass
	# The torsion mount diverts rotation into the supports. Without
	# a planted base that same leverage can pull the bot off balance.
	var damping = 1.
	if b.kit[1] == Spec.SABLE:
		damping = lerpf(1.37, .85, smoothstep(.08, .53, brace_b))
	b.spin_vel += clampf(torque.y / radius, -5., 5.) * damping
	var tip = torque.cross(Y) / b.height
	var upset = (.12 * recoil + .122 * tip.length()) * lerpf(1.48, .91, brace_b)
	b.balance = maxf(0., b.balance - upset * damping)
	if !remote and !grab and !burning:
		# The striking arm absorbs part of the reaction as it folds.
		# A glancing blow can still wrench the shoulder past its balance.
		var reaction = (source - p).cross(exchange) / a.mass
		var give = lerpf(.55, .26, brace_a)
		var spin = clampf(give * reaction.y / yaw_radius_squared(a), -3.4, 3.4)
		a.spin_vel += spin
		a.transmitted += (reaction.cross(Y) * (2.6 * give / a.height)).limit_length(2.7)
		a.balance = maxf(0., a.balance - .032 * absf(spin) * (1. - brace_a))
	a.hits += int(!block and !clash)
	if !remote:
		a.chain = 0 if block or clash else mini(3, a.chain + 1)
	if move in PUNCHES:
		# Short interceptions call for space on the next approach.
		# A clean extension lets the learned offset decay.
		var room = clampf((.6 - a.strike_stop) * .57, -.08, .23)
		a.range_bias = lerpf(a.range_bias, room, .66)
		if a.chain in [1, 2]:
			var contact = a.entry + a.exit * a.strike_stop
			var fraction = .73 - .13 * a.balance + .08 * (1. - a.energy / 100.) + .06 * a.load_error
			a.link_at = lerpf(contact, Rig.reset_time(a), fraction)
	# Resolve a single graded reaction using the actual swept contact. A
	# successful grip, intercepted blow or clash cannot score a knockout.
	var clean = !block and !clash and !grab
	# Scale secondary effects by contact quality. A glance or a miss
	# cannot buy the same recovery as landing a solid strike.
	var transfer = smoothstep(.18, 1.73, recoil)
	if clean and !remote and !finishing:
		var regen = 2. if a.kit[2] == Spec.RELAY and a.parts[2] > 0. else 0.
		if move == "Lift Hook":
			regen += 8.
		a.energy = minf(100., a.energy + transfer * regen)
		if move == "Reap Kick" and zone == 5:
			var planted = b.step != side and b.pose[6+side*8].y < .22
			b.balance = maxf(0., b.balance - transfer * (.39 if planted else .12))
			b.unsteady = maxf(b.unsteady, transfer)
	if block and b.kit[2] == Spec.SABLE and b.parts[2] > 0.:
		b.energy = minf(100., b.energy + 4. * smoothstep(0., 125., impulse))
	if block and move == "Crosscut":
		var pry = smoothstep(12., 149., impulse)
		b.guard_rate -= pry * 8.
		b.guard *= 1. - .55 * pry
		b.counter *= 1. - .8 * pry
		b.guard_vel += Basis(Y,b.yaw).x * (2*b.guard_side-1) * 4.1 * pry
	var force = Integrity.power(damage, recoil)
	if !finishing and !remote:
		a.mind.land(block or clash, force)
		if targets[victim] == i:
			b.mind.receive(zone, block or clash, force, grab)
	var ko = Integrity.knockout(zone, b.hp, wear, force, b.strain) if clean else 0.
	var drop = Integrity.topple(zone, b.balance, force, b.strain, b.hp) if clean else 0.
	if clean and b.broken[5] >= 0:
		# An impulse across the narrow tread or during free flight is
		# harder to catch than a shove along the planted sole.
		var boot = 1 - b.broken[5]
		var lateral = absf(n.dot(Basis(Y, b.foot_yaw[boot]).x))
		var exposure = 1. if b.step == boot else .34 + .4 * lateral
		drop += (1. - drop) * exposure * smoothstep(.39, 2.45, recoil) * (.44 + .34 * b.load_error)
	# Test the pre-impact reserve once. The sequence cannot trigger
	# itself, interrupt a count or borrow a missing assembly.
	var trigger = false
	if !team and clean and !remote and !finishing and !count and (!sky or (!a.sky.fly and !b.sky.fly)) and b.down == 0. and result < 0:
		var odds = Finisher.chance(b.hp, zone, force)
		trigger = odds > 0. and Finisher.available(self, a, finishers[i]) and finish_rng.randf() < odds
	var roll = outcomes.randf()
	var critical = roll < ko
	var knocked = move == "Throw" or roll < ko + (1. - ko) * drop
	# A joint can fail independently of a fall. Preserve one working
	# limb per pair so an injured fighter can still move or strike.
	var fails = (
		clean and b.broken[zone] < 0 and outcomes.randf() < Integrity.rupture(wear, force)
	)
	var left = Integrity.wear_part(b, zone, side, damage, fails)
	if fails and zone == 5:
		var boot = 1 - side
		# A raised kick cannot suddenly become a planted support.
		var high = b.pose[6 + 8 * boot].y > .32
		var loaded = b.step == boot or (b.state in KICKS and int(b.side > 0) == boot)
		knocked = knocked or high or (loaded and force > .52)
		b.balance *= .41 if loaded else .64
		b.unsteady = 1.
		b.step = -1
		b.preload_time = 0.
		b.hop_wait = 0.
		b.sink_speed += 1.2
	if fails and zone >= 3:
		# A second sweep this tick must see the exposed wrist or missing limb.
		b.vol = Rig.shapes(b)
		# Losing a segment changes the center of mass instantly. It does
		# not give the attached segments a spurious internal velocity.
		b.mass_offset = Rig.mass_offset(b, b.vol)
		b.mass_rate = Vector3.ZERO
		if b.guard_side == side and zone == 3:
			b.guard_side = -1
	if sky and b.sky.fly and b.air > 0.:
		# A hit takes thrust away. The pilot has to land before
		# entering the ground-based count and recovery solver.
		b.sky.vy = minf(b.sky.vy, .18)
		knocked = false
		if !block:
			transition(b, "Stagger", 1.1)
	if trigger or finishing:
		knocked = finale
	var load = damage * Integrity.TRANSFER[zone]
	if block or clash:
		load *= .22
	elif grab:
		load = damage * (.18 if move == "Clinch" else .62)
	if clean:
		b.strain = minf(1., b.strain + force * Integrity.TRANSFER[zone] * .88)
	b.hp = Integrity.remaining(b.hp, load, Integrity.CAPACITY)
	if !block and !clash:
		a.score = snappedf(a.score + load + (8. if knocked else 0.), .1)
	if clash:
		a.impact_vel -= n * minf(4., impulse / a.mass * 3.)
	elif block:
		b.momentum = minf(1., b.momentum + .12)
		a.momentum = maxf(0., a.momentum - .16)
	else:
		a.momentum = minf(1., a.momentum + .23)
		b.momentum = maxf(0., b.momentum - .46)
	# Contact height changes the leverage. A low shot folds the body,
	# an uppercut lifts the chin, and a hook carries the head sideways.
	var direction = (n + push * .42 + tip * (.76 / maxf(.01, recoil))).normalized()
	var response = [1., .68, .59, .46, .42, .24][zone]
	if zone == 2:
		direction = -push * .7 + Y * .31
	elif zone == 5:
		# The leg goes with a sweep while the shoulders tip the other way.
		direction = (tip + n * (.16 * recoil)).normalized()
	# A short local jolt precedes the slower load through the frame.
	# Gloves and a braced guard cushion more of that leading edge.
	var shock = direction * minf(12., recoil * 7.) * response
	var direct = .12 if block or clash else (.41 if zone == 0 else .30)
	if !knocked and !grab:
		var active = b.state in MOVES and int(b.side > 0) == target_side
		var striking_link = active and ((b.state in KICKS) == (zone == 5))
		var direct_load = exchange
		if backing >= 0:
			b.body.compression.clear()
			direct_load = Interception.transmit(b, hit[4], backing, exchange, brace_b, block)
		elif !remote and !burning and !using_hand and !clash and hit[4] in [6, 7, 15, 16]:
			b.body.compression = {"slot": hit[4], "zone": zone, "time": .087, "line": n,
				"load": exchange.length() * .54, "support": brace_b, "guarded": block}
		b.body.absorb(b, hit[4], p, direct_load, brace_b, block, striking_link)
		if zone == 5 and clean and !remote and !burning and !fails:
			Rig.buckle(b, side, p, direct_load, b.state in KICKS or b.state == "Check")
		var local = Basis(Y, -b.yaw)
		var blow = local * shock
		var eccentric = (local * (p - b.vol[0][0])).cross(blow)
		var snap = Vector3(blow.z - .46 * blow.y, eccentric.y * 1.65, -blow.x)
		if backing != 0:
			b.body.angular += snap.limit_length(12.) * (.93 if zone == 0 else -.42)
	b.impact_vel += shock * direct
	b.transmitted += shock * (1. - direct)
	var prior_sink = b.sink_speed
	if !grab:
		var lateral = n.slide(Y).length()
		var crush = maxf(0., lateral - n.y * .61)
		if move == "Axe Heel" and clean:
			crush += 1.6 * maxf(0., -travel.y) / maxf(1., travel.length())
		var flex = .83 + .52 * (1. - b.balance)
		var instability = smoothstep(.76, 2.85, recoil * lateral * lerpf(1.3, .92, brace_b))
		b.unsteady = maxf(b.unsteady, instability)
		b.sink_speed = minf(4.8, b.sink_speed + crush * recoil * flex / b.height)
	if knocked:
		if sky:
			b.sky.fly = false
		b.knocks += 1
		b.rest = 1.47
		b.down_time = 0.
		var lift = lift_speed
		var knock = exchange
		if !remote and !grab and !finale and !burning:
			# The initial collision uses the effective mass of the
			# striking link. Once support fails, some of the remaining
			# closing speed of the drive goes into carrying both bodies
			# apart. Share this impulse too, without scoring it twice.
			var line = (b.pos - a.pos).normalized()
			var through = travel.slide(Y)
			var path = (n.slide(Y) + .52 * through.normalized() + .39 * line).normalized()
			var behind = maxf(0., through.dot(path) - recoil)
			var coupling = (.081 + .084 * a.balance) * (1. - .48 * brace_b)
			if zone == 5:
				coupling *= .45
			var carry = minf(1.52, minf(recoil * 1.08, behind * coupling))
			var extra = path * carry * 2. / (1. / b.mass + 1. / a.mass)
			b.vel += extra / b.mass
			a.vel -= extra / a.mass
			knock += extra
			# An unloaded suspension no longer continues to drive the
			# pelvis down. Preserve rising velocity for a lifting blow.
			b.sink_speed = prior_sink
			if zone != 5:
				var rising = clampf(travel.y * .18, 0., 1.2)
				knock.y += b.mass * minf(recoil, rising + .32 * carry)
		if finale:
			var exit = finishing.launch(a, b, fence_radius)
			lift = maxf(0., exit.y)
			knock = exit * b.mass
			finished_by = finishing.index
			finish_move = Finisher.NAMES[finished_by].to_upper()
			finish_zone = zone
			cause = "KNOCKOUT"
			result = i
			finishing = null
		b.fall = Knockdown.new(b, p, knock, lift, dt)
		b.stun = b.fall.wake + b.fall.rise_span
		transition(b, "Down", b.stun + .024)
		if !grab and !finale:
			var timer = StandingCount.new(victim, b, move, zone, force, critical)
			b.fall.begin_count(hash([recovery_rng.seed, victim, b.knocks, move, zone]), timer.burden)
			if team:
				team.counts[victim] = timer
			else:
				count = timer
		b.energy = minf(100., b.energy + 21.)
	elif fails and zone >= 3 and (zone == 5 or (
		b.state in MOVES and (!can_execute(b, b.state, int(b.side > 0))
			or (zone == 4 and b.state in PUNCHES and int(b.side > 0) == side))
	)):
		b.stun = .19
		transition(b, "Stagger", .32)
	elif !block and !clash and (grab or damage > 12. or (force > .2 and b.strain > .57)):
		var stagger = .135 + .095 * force + .083 * b.strain
		b.stun = stagger * .7
		transition(b, "Stagger", stagger)
	var label = move.to_upper()
	if block:
		label = "CHECK" if check else "BLOCK"
	elif finale:
		label = finish_move
	elif knocked and move != "Throw":
		label = "KNOCKDOWN"
	elif clash:
		label = "CLASH"
	elif counter and move != "Throw":
		label = "COUNTER"
	events.append([
		"hit", i, label, zone, damage, knocked, p, effect, impulse, move, hit[4], -hit[2],
		travel, carried, left, victim
	])
	if team:
		team.contact(self, i, victim, damage, knocked, danger)
	if trigger:
		finishing = Finisher.new(self, i, finishers[i])


func tick(dt):
	advance(dt)
	for i in fighters.size():
		var a = fighters[i]
		if !a.follow.is_empty():
			separate_links(a, fighters[team.receiver[i] if team else targets[i]], dt)
	if grip >= 0:
		BodyContact.pair(self, fighters[grip], fighters[held_index])
	for i in fighters.size():
		if i != grip:
			BodyContact.pair(self, fighters[i], fighters[targets[i]])
	# A responding hand may be on either side of the pairing. Commit
	# shaft orientation and velocity only after all contacts are final.
	for a in fighters:
		# A settled fall can reuse its rest dictionary across many ticks.
		if a.down > 0.:
			a.pose = a.pose.duplicate()
		a.body.orient(a.pose, dt)


func advance(dt):
	events.clear()
	clock += dt
	if result == -1:
		seconds = minf(90., seconds + dt)
		if finishing:
			finishing.advance(self, dt)
		if team:
			team.think(self, dt)
		elif count:
			if count.advance(dt, recovery_rng):
				events.append(["count", count.target, count.number])
				if count.number == StandingCount.LIMIT:
					finish_move = count.move
					finish_zone = count.zone
					result = 1 - count.target
					cause = "KNOCKOUT"
	if sky:
		sky.advance(self, dt)
	for i in fighters.size():
		fighters[i].mind.observe(self, i, dt)
	for i in fighters.size():
		motion(i, dt)
	if grip >= 0:
		grip_time += dt
		fighters[grip].wrestle.advance(grip_time)
		fighters[grip].wrestle.unweight(fighters[grip], fighters[held_index], dt)
	constrain(dt)
	for i in fighters.size():
		var a = fighters[i]
		var b = fighters[targets[i]]
		a.stance.advance(a, b, dt, a.mind.warning, (count != null and !count.rising) or result >= 0)
	for a in fighters:
		var tie = fighters[grip].wrestle if a.held or a.grabbed else null
		if !a.held and a.hoist != Vector2.ZERO:
			a.hoist = a.hoist.move_toward(Vector2.ZERO, 1.54 * dt)
		Rig.plant(a, dt, a.state in KICKS or a.state == "Check", tie, fighters)
		a.prev = a.vol
		a.pose = sample(a, dt)
		a.vol = Rig.shapes(a)
		if !a.body.compression.is_empty():
			Interception.settle(self, a, dt)
	for i in fighters.size() - 1:
		for j in range(i + 1, fighters.size()):
			BodyContact.press(self, fighters[i], fighters[j])
	# A raised glove can intercept the forearm of a hook before the
	# knuckles touch the helmet. Resolve the non-scoring link first, or
	# the hand can jump back outside the guard on the scoring tick.
	# The same goes for the knee ahead of a swinging shin or boot.
	for i in fighters.size():
		var a = fighters[i]
		if a.connected or a.state not in MOVES or a.state in GRABS or a.state in INSIDE:
			continue
		if a.effect == Spec.FLARE_FX or a.state == "Rocket Knee" or a.held:
			continue
		if a.clock >= a.entry - .09 and a.clock <= a.entry + a.exit + a.coast + dt:
			separate_links(a, fighters[targets[i]], dt, true)
			coast(a, fighters[targets[i]], dt)
	if result != -1:
		return
	if team:
		team.resolve(self, dt)
		return
	if count:
		# Protect the entire stand-up, including the last few degrees
		# where the usual down threshold would allow a follow-up.
		var bot = fighters[count.target]
		if count.rising and bot.down == 0.:
			events.append(["up", count.target, count.number])
			bot.rest = .26
			count = null
	else:
		if finishing:
			var owner = finishing.owner
			if finishing.beat >= 0:
				var hit = collision(owner, dt)
				if !hit.is_empty():
					impact(owner, hit, dt)
		elif grip >= 0:
			resolve_grip(dt)
		else:
			resolve_strikes(dt)
		if sky:
			sky.sweep(self, dt)
	# Resolve a standing count or committed finisher even after the bell.
	if seconds >= 90. - .000001 and result == -1 and !count and !finishing:
		seconds = 90.
		var margin = fighters[0].score - fighters[1].score
		if is_zero_approx(margin):
			margin = fighters[0].hp - fighters[1].hp
		result = outcomes.randi_range(0, 1) if is_zero_approx(margin) else int(margin < 0.)
		cause = "DECISION"


func resolve_strikes(dt):
	# Test both swings against the same snapshot. Within a tick the
	# earlier contact can interrupt the later one. Only true ties use a draw.
	var hits = [collision(0, dt), collision(1, dt)]
	if hits[0].is_empty() and hits[1].is_empty():
		pass
	elif hits[0].is_empty():
		impact(1, hits[1], dt)
	elif hits[1].is_empty():
		impact(0, hits[0], dt)
	elif (
		hits[0][4] == hits[1][5] and hits[1][4] == hits[0][5]
		and fighters[0].effect != Spec.FLARE_FX and fighters[1].effect != Spec.FLARE_FX
		and fighters[0].state not in GRABS and fighters[1].state not in GRABS
	):
		clash_strikes(hits, dt)
	else:
		var first = rand.randi() % 2 if hits[0][6] == hits[1][6] else int(hits[1][6] < hits[0][6])
		impact(first, hits[first], dt)
		# The first glove may have stopped short of the second strike.
		# Discard the old prediction and sweep against the resolved pose.
		if result == -1 and !finishing and MOVES.has(fighters[1 - first].state):
			var second = collision(1 - first, dt)
			if !second.is_empty():
				impact(1 - first, second, dt)
	whiffs(dt)


func whiffs(dt):
	# A whiff leaves an opening during recovery, not after it. A timed
	# slip can come back early, but a committed strike still has to finish.
	for i in fighters.size():
		var a = fighters[i]
		var b = fighters[targets[i]]
		if !MOVES.has(a.state) or a.connected or a.held or a.grabbed:
			continue
		var past = a.clock - (a.entry + a.exit + a.coast)
		if past < 0. or past >= dt:
			continue
		var gap = a.pos.distance_to(b.pos)
		if a.state not in GRABS:
			# No opponent impulse to check this swing. Carry the remaining
			# angular momentum into the loaded boot and open the free arm.
			var arc = MOVES[a.state][6] * a.curve
			var leverage = clampf(a.load_error + .57 * arc, .0, 1.)
			var overrun = leverage * a.effort * (.64 if a.state == "Jab" else 1.)
			a.turn_rate -= a.side * overrun * 1.74
			a.unsteady = maxf(a.unsteady, .87 * overrun)
			a.balance = maxf(0., a.balance - .185 * overrun)
		if a.state in PUNCHES and gap > arm_range(a, 1.81):
			a.range_bias = lerpf(a.range_bias, -.17, .72)
		if b.down == 0. and gap < 2.42:
			b.counter = maxf(b.counter, .36)
			if b.state == "Slip" and absf(b.slip) > .55:
				b.duration = minf(b.duration, b.clock + .06)
			elif b.state in ["Roll", "Pull"] and b.clock > b.duration * .38:
				b.duration = minf(b.duration, b.clock + .107)


func frame():
	var out = []
	for a in fighters:
		out.append(
			[
				a.pos + Y * a.air,
				a.yaw,
				a.pose,
				a.parts.duplicate(),
				a.broken.duplicate(),
				clock,
				a.hp,
				a.energy,
				a.mounts.duplicate(),
				team.status(out.size()) if team else 0
			]
		)
	return out
