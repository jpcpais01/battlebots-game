extends SceneTree
const Bout = preload("res://bout.gd")
const KITS = preload("res://tests/footwork.gd").KITS
const DT = 1. / 60.
var delays = []
var overlaps = 0
var switched = 0
var peak = 0.
var live = 0
var crowded = 0
var middle = 0
var starts = 0
var low_energy = 0
var interrupted = 0
var exits = 0
var angle = 0.


func check_spacing():
	var sim = Bout.new([KITS[1], KITS[2]], 42)
	var a = sim.fighters[0]
	var b = sim.fighters[1]
	var gap = a.pos.distance_to(b.pos)
	b.vel = Vector3.RIGHT
	assert(sim.projected_gap(a, b, gap) > gap)
	b.vel = Vector3.LEFT
	assert(sim.projected_gap(a, b, gap) < gap)
	# A tired fighter at the fence should take the open side. Give the
	# opponent no incoming attack or counter opportunity to react to.
	a.pos = Vector3(2.64, 0, .16)
	b.pos = a.pos + Vector3.BACK * 1.87
	b.vel = Vector3.ZERO
	a.energy = 12.
	a.chain = 3
	sim.choose(0, 1.87)
	assert(a.state == "Angle" and a.chain == 0)
	sim.motion(0, DT)
	assert(a.vel.x < 0. and a.guard > 0.)
	# Cover the approach against a longer reach. With the same opponent
	# and distance a matched pair can keep both hands free to lead.
	for k in [1, 3]:
		sim = Bout.new([KITS[k], KITS[3]], 42)
		a = sim.fighters[0]
		a.pos.x = -.62
		for tick in 6:
			sim.motion(0, DT)
		assert((a.guard > .5) == (k == 1))
	# A miss at long range should alter the next approach.
	sim = Bout.new([KITS[1], KITS[2]], 42)
	a = sim.fighters[0]
	sim.attack(0, "Jab")
	a.clock = a.entry + a.exit - DT * .5
	sim.tick(DT)
	assert(!a.connected and a.range_bias < 0.)
	return true


func observe(a, before, tick, last_hit):
	if a.flow and !a.blend_from.is_empty() and a.state in Bout.MOVES:
		assert(a.clock < a.entry)
		# The same blended skeleton is used in contact and recorded video.
		assert(Bout.Rig.shapes(a)[0] == a.vol[0])
	if a.clock > 0.:
		return
	if a.state in ["Stagger", "Down"]:
		assert(a.chain == 0)
		interrupted += 1
	if a.state == "Angle":
		exits += 1
	if a.state not in Bout.MOVES:
		return
	starts += 1
	low_energy += int(before[5] < 18.)
	assert(a.chain < 3)
	if before[0] not in Bout.PUNCHES or a.state not in Bout.PUNCHES:
		return
	if !before[1] or before[2] not in [1, 2]:
		return
	assert(last_hit >= 0 and tick > last_hit)
	delays.append(tick - last_hit)
	switched += int(before[3] != a.side)
	overlaps += int(a.flow and !a.blend_from.is_empty())
	var k = 10 if before[3] > 0 else 2
	peak = maxf(peak, a.pose[k].distance_to(before[4][k]))


func check_bout(n):
	@warning_ignore("integer_division")
	var pair = [KITS[n % 6], KITS[(n + 1 + n / 6) % 6]]
	var sim = Bout.new(pair, 711 + n)
	var last_hit = [-1, -1]
	var a = sim.fighters[0]
	var b = sim.fighters[1]
	# A knockdown before the bell must finish its count. No other
	# state may continue past the round limit.
	for tick in 6050:
		var old = []
		for f in sim.fighters:
			old.append([f.state, f.connected, f.chain, f.side, f.pose, f.energy])
		var line = b.pos - a.pos
		sim.tick(DT)
		if tick >= 5400 and sim.result < 0:
			assert(sim.count and sim.seconds == 90.)
			if tick == 5401:
				print("Count in progress at the bell in seed ", 711 + n)
		for event in sim.events:
			if event[0] == "hit":
				last_hit[event[1]] = tick
		for i in 2:
			observe(sim.fighters[i], old[i], tick, last_hit[i])
		if a.down <= 0. and b.down <= 0. and sim.grip < 0:
			var gap = a.pos.distance_to(b.pos)
			live += 1
			crowded += int(absf(gap - 1.598) < .018)
			middle += int(gap > 1.96 and gap < 2.4)
			angle += line.angle_to(b.pos - a.pos)
		if sim.result != -1:
			return true
	return false


func _init():
	if !check_spacing():
		quit(1)
		return
	for n in 24:
		if !check_bout(n):
			quit(1)
			return
	delays.sort()
	assert(delays.size() > 50 and overlaps > delays.size() * .65)
	assert(switched > delays.size() * .5 and peak < .15)
	assert(interrupted > 0 and exits > 0)
	assert(crowded < live * .10 and middle > live * .22)
	assert(low_energy < starts * .17)
	@warning_ignore("integer_division")
	var median = delays[delays.size() / 2]
	assert(median < 17)
	print("Punch links ", delays.size(), " overlapping ", overlaps, " opposite hand ", switched)
	print("Median ticks ", median, " peak travel ", peak)
	print("Near minimum ", crowded, " middle ", middle, " of ", live, " angle/s ", angle / (live * DT))
	print("Low energy ", low_energy, "/", starts, " interruptions ", interrupted, " exits ", exits)
	print("PASS combinations, range, guard exits and interruptions across 24 full bouts")
	quit()
