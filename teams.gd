extends RefCounted
# One clock, four independent perception loops. Slot ^ 2 is the corner
# partner. An attack has a committed aim but no guaranteed recipient.
var counts = [null, null, null, null]
var out = [false, false, false, false]
var receiver = [1, 0, 3, 2]
var scan = [0., 0., 0., 0.]
var commit = [0., 0., 0., 0.]
var hurt = [0., 0., 0., 0.]
var threat = [-1, -1, -1, -1]
var aid = [false, false, false, false]
var spacing = PackedFloat32Array()
var rng = RandomNumberGenerator.new()
var focus = [0, 1]
var struck_at = [-10., -10., -10., -10.]
var striker = [-1, -1, -1, -1]
var next_tag = 0.
var last_number = -1.


func _init(seed_value):
	rng.seed = seed_value ^ 0x4ab582
	spacing.resize(16)
	spacing.fill(1.598)
	for i in 4:
		scan[i] = rng.randf_range(.04, .27)


func recover(i):
	return !out[i] and (!counts[i] or counts[i].rising)


func available(sim, i):
	var a = sim.fighters[i]
	return !out[i] and !counts[i] and a.down <= .001 and a.state != "Down"


func contact(sim, i, j, damage, knocked, danger):
	receiver[i] = j
	focus[i % 2] = i
	focus[j % 2] = j
	hurt[j] = minf(1., hurt[j] + damage * .078)
	threat[j] = i
	# A teammate can physically break a hold. Never drop the pair halfway
	# through the thrower's own release.
	if sim.grip >= 0 and i != sim.grip and j in [sim.grip, sim.held_index]:
		if knocked or damage >= 5. or sim.fighters[sim.grip].state not in sim.GRABS:
			danger = j == sim.grip
			var owner = sim.fighters[sim.grip]
			sim.release_grip()
			if owner.state in sim.GRABS:
				sim.transition(owner, "Stagger", .22)

	var tag = ""
	if danger and sim.fighters[j].state in ["Down", "Stagger"]:
		tag = "SAVE"
	elif striker[j] == (i ^ 2) and sim.clock - struck_at[j] < 1.05:
		tag = "TEAM COMBO"
	if damage > 2.:
		struck_at[j] = sim.clock
		striker[j] = i
		if tag and sim.clock >= next_tag:
			next_tag = sim.clock + 3.
			sim.events.back().append(tag)


func update_counts(sim, dt):
	# The oldest count gets the PA. Other recoveries continue independently
	# on their own score strips, even while the remaining bots are trading.
	sim.count = null
	for timer in counts:
		if timer and (!sim.count or timer.elapsed > sim.count.elapsed):
			sim.count = timer
	for timer in counts:
		if !timer:
			continue
		var j = timer.target
		if timer.advance(sim.fighters[j], dt, sim.recovery_rng):
			if timer == sim.count and sim.clock - last_number > .81:
				sim.events.append(["count", j, timer.number])
				last_number = sim.clock
			if timer.number == timer.LIMIT:
				out[j] = true
				counts[j] = null
				sim.events.append(["out", j, timer.number])
				if out[j ^ 2]:
					sim.finish_zone = timer.zone
					sim.finish_move = timer.move
					sim.cause = "KNOCKOUT"
					sim.result = 1 - j % 2
					return
				if sim.count == timer:
					sim.count = null


func think(sim, dt):
	update_counts(sim, dt)
	if sim.result >= 0:
		return
	for i in 4:
		hurt[i] = move_toward(hurt[i], 0., dt * .38)
		var a = sim.fighters[i]
		if !available(sim, i) or a.held or a.grabbed or a.stun > 0.:
			continue
		if a.state in sim.MOVES and a.clock < a.duration - dt:
			continue
		var current = sim.targets[i]
		var stale = !available(sim, current)
		if !stale and (sim.clock < scan[i] or sim.clock < commit[i]):
			continue
		scan[i] = sim.clock + rng.randf_range(.16, .34)
		var friend = i ^ 2
		var mate = sim.fighters[friend]
		var best = -INF
		var target = -1
		var cover = false
		for j in [current, current ^ 2]:
			if !available(sim, j):
				continue
			var b = sim.fighters[j]
			var delta = b.pos - a.pos + (b.vel - a.vel) * .17
			var gap = delta.length()
			var facing = Basis(Vector3.UP, a.yaw).z.dot(delta.normalized())
			var attacking = b.state in sim.MOVES and !b.connected
			var committed = attacking and b.clock > .10
			var score = -gap * .79 + .38 * facing + rng.randf_range(-.21, .21)
			if j == current:
				score += .51 + .24 * minf(a.chain, 2.)
			if sim.targets[j] == i and gap < 2.45:
				score += 1.38 if committed else .48
			if threat[i] == j:
				score += .67 * hurt[i]
			# Spot a failing guard, an exhausted opponent or an exposed back.
			score += .64 * hurt[j] + .55 * (1. - b.balance) + .28 * (1. - b.hp / 155.)
			var helping = false
			if available(sim, friend):
				var to_mate = b.pos.distance_to(mate.pos)
				var presses = sim.targets[j] == friend and to_mate < 2.65
				var risk = hurt[friend] + .56 * (1. - mate.balance) + .31 * (1. - mate.hp / 155.)
				if presses and (risk > .69 or mate.held or (committed and mate.energy < 30.)):
					score += 1.04 + risk * .81 + (1.65 if mate.held else 0.)
					helping = true
				if sim.targets[friend] == j:
					# Prefer a second angle over lining up behind the partner.
					var angle = (mate.pos - b.pos).normalized().dot(-delta.normalized())
					score -= maxf(0., angle - .30) * 2.25
					if to_mate < 2.36 and gap < 3.7:
						score += .87 * hurt[j] + (.68 if committed and presses else .0)
					if !helping and hurt[j] < .55 and b.balance > .48:
						score -= .88
					# Don't leave a fresh opponent an uncontested run at our
					# partner's back simply because our last hit landed.
					var rival = j ^ 2
					if available(sim, rival) and sim.targets[rival] == friend and !helping:
						score -= .62 * (1. - hurt[j])
			if score > best:
				best = score
				target = j
				cover = helping
		aid[i] = cover
		if target >= 0 and target != current:
			sim.targets[i] = target
			a.chain = 0
			a.counter = 0.
			a.seen = sim.fighters[target].strikes - 1
			a.seen_feint = -1.
			commit[i] = sim.clock + rng.randf_range(.62, 1.19)
			# Give the feet time to turn before attacking the new line.
			a.duration = minf(a.duration, a.clock + rng.randf_range(.075, .18))


func prepare(sim, i, gap):
	var a = sim.fighters[i]
	var j = sim.targets[i]
	var b = sim.fighters[j]
	if !available(sim, j) or sim.seconds >= 90.:
		sim.transition(a, "Circle", .22)
		return true
	var dir = a.pos.direction_to(b.pos)
	if Basis(Vector3.UP, a.yaw).z.dot(dir) < .78:
		sim.transition(a, "Step", .18)
		return true
	var mate = sim.fighters[i ^ 2]
	if aid[i] and sim.targets[j] == (i ^ 2) and gap < 2.26 and b.state in sim.MOVES:
		# A short check may beat a longer wind-up. It still has to land
		# before the rival connects, and can miss the moving shoulder.
		if !b.connected and a.balance > .52 and a.energy > 16. and rng.randf() < .68:
			sim.attack(i, "Jab")
			return true
	if available(sim, i ^ 2):
		var rel = mate.pos - a.pos
		if rel.dot(dir) > .0 and rel.dot(dir) < gap and rel.slide(dir).length() < .84:
			a.orbit = -1. if rel.dot(dir.cross(Vector3.UP)) >= 0. else 1.
			sim.transition(a, "Circle", .29)
			return true
		if sim.targets[i ^ 2] == j and mate.state in sim.MOVES and mate.clock < mate.entry:
			# Stagger a follow-up when the partner is winding up into this lane.
			if !aid[i] and gap < 2.34 and rng.randf() < .59:
				sim.transition(a, "Block", .16)
				return true
	return false


func steer(sim, i, wish, dir, d):
	var a = sim.fighters[i]
	var j = sim.targets[i]
	var mate = sim.fighters[i ^ 2]
	var b = sim.fighters[j]
	if !available(sim, j) or sim.seconds >= 90.:
		return -dir * clampf((2.72 - d) * 2., 0., 1.25)
	var tangent = dir.cross(Vector3.UP)
	if available(sim, i ^ 2):
		var across = (mate.pos - a.pos).dot(tangent)
		var side = -signf(across) if absf(across) > .05 else a.orbit
		var along = (mate.pos - a.pos).dot(dir)
		if sim.targets[i ^ 2] == j:
			var opening = dir.dot(mate.pos.direction_to(b.pos))
			wish += tangent * side * smoothstep(-.35, .65, opening) * 1.42
		if along > 0. and along < d and absf(across) < 1.25:
			wish = wish.slide(dir) + tangent * side * 1.91
		elif aid[i] and d > 2.04:
			# Close across the attacker's route, shoulder to shoulder with
			# the bot being covered. The same traction limits still apply.
			var intercept = b.pos + b.vel * .21 + b.pos.direction_to(mate.pos) * .64
			wish = wish.lerp(a.pos.direction_to(intercept) * 2.93, .69)
	var other = j ^ 2
	if available(sim, other) and sim.targets[other] == i and sim.targets[j] == i:
		var away = a.pos - sim.fighters[other].pos
		if away.length_squared() < 7.84:
			# Escape the pincer across its open side, not straight back into
			# the second rival. Bias the route away from the fence.
			var escape = away.normalized() - dir - a.pos * .25
			if escape.length_squared() < .42:
				escape = tangent * a.orbit
			wish += escape.normalized() * (1.42 if d < 2. else .66)
	for k in 4:
		if k == i or k == j:
			continue
		var offset = a.pos - sim.fighters[k].pos
		var room = 2.33 if k == (i ^ 2) else 1.71
		wish += offset.normalized() * clampf((room - offset.length()) * 2.37, 0., 1.87)
	return wish.limit_length(3.12 if a.broken[5] < 0 else 1.56)


func space(sim, dt):
	for i in 3:
		var a = sim.fighters[i]
		for j in range(i + 1, 4):
			var b = sim.fighters[j]
			var key = 4*i + j
			var tied = (i == sim.grip and j == sim.held_index) or (j == sim.grip and i == sim.held_index)
			if a.state == "Down" or b.state == "Down":
				# Never displace a resting wreck to make room for a walker.
				spacing[key] = 1.18
				if a.state == b.state:
					continue
				var prone = a if a.state == "Down" else b
				var walker = b if a.state == "Down" else a
				var edge = walker.pos - prone.pos
				if edge.length_squared() < 1.30:
					var n = edge.normalized()
					walker.vel -= n * minf(0., walker.vel.dot(n))
					walker.pos += n * minf(dt * 3., 1.15 - edge.length())
				continue
			sim.clearance = spacing[key]
			sim.constrain_pair(a, b, dt, tied)
			spacing[key] = sim.clearance


func earliest(sim, i, dt):
	var a = sim.fighters[i]
	if a.state not in sim.MOVES or a.held or a.grabbed:
		return []
	var grab = a.state in sim.GRABS
	if grab and sim.grip >= 0:
		return []
	var flame = a.effect == sim.Spec.FLARE_FX
	if a.connected and !flame:
		return []
	var first = INF
	var answer = []
	for j in 4:
		if j == i or !available(sim, j):
			continue
		if a.pos.distance_squared_to(sim.fighters[j].pos) > (18. if flame else 12.25):
			continue
		if flame:
			a.pose.obstruction = sim.Spec.FLARE_REACH
		var hit = sim.collision(i, dt, j)
		if hit.is_empty():
			if flame and a.connected:
				first = minf(first, a.pose.obstruction)
			continue
		var at = a.pose.obstruction if flame else hit[6]
		if at < first:
			answer = [hit, j]
			first = at
	if flame:
		a.pose.obstruction = minf(first, sim.Spec.FLARE_REACH)
	return answer


func resolve(sim, dt):
	for timer in counts:
		if timer and timer.rising and sim.fighters[timer.target].down == 0.:
			sim.events.append(["up", timer.target, timer.number])
			sim.fighters[timer.target].rest = .26
			counts[timer.target] = null
			if sim.count == timer:
				sim.count = null
	if sim.seconds >= 90. - .000001:
		if !counts.any(func(c): return c != null):
			var diff = totals(sim, 0, "score") - totals(sim, 1, "score")
			if is_zero_approx(diff):
				diff = totals(sim, 0, "hp") - totals(sim, 1, "hp")
			sim.result = int(diff < 0.) if !is_zero_approx(diff) else rng.randi_range(0, 1)
			sim.cause = "DECISION"
		return
	if sim.grip >= 0:
		sim.resolve_grip(dt)
	# Re-sweep after every impact. Interposed armor can receive a hit meant
	# for a teammate. A friendly obstruction checks the swing without damage.
	var done = 0
	for pass_id in 4:
		var at = INF
		var first = -1
		var victim = -1
		var hit = []
		for i in 4:
			if done & (1 << i):
				continue
			var candidate = earliest(sim, i, dt)
			if candidate and candidate[0][6] < at:
				at = candidate[0][6]
				hit = candidate[0]
				first = i
				victim = candidate[1]
		if first < 0:
			break
		done |= 1 << first
		var a = sim.fighters[first]
		if victim == (first ^ 2):
			a.connected = true
			a.chain = 0
			receiver[first] = victim
			if a.state not in sim.GRABS and a.effect != sim.Spec.FLARE_FX:
				sim.stop_strike(a, sim.fighters[victim], hit, dt, false, true)
			continue
		# When the same two attacking links collide, use their normal
		# momenta just as in singles, even across a change of target.
		var b = sim.fighters[victim]
		if !(done & (1 << victim)) and a.effect != sim.Spec.FLARE_FX and b.effect != sim.Spec.FLARE_FX and a.state not in sim.GRABS and b.state not in sim.GRABS:
			var reverse = earliest(sim, victim, dt)
			if reverse and reverse[1] == first and hit[4] == reverse[0][5] and hit[5] == reverse[0][4]:
				done |= 1 << victim
				sim.clash_strikes([hit, reverse[0]], dt, first, victim)
				continue
		sim.impact(first, hit, dt, false, null, victim)
	sim.whiffs(dt)


func totals(sim, side, key):
	return sim.fighters[side][key] + sim.fighters[side + 2][key]


func status(i):
	if out[i]:
		return -1
	return counts[i].number + 1 if counts[i] else 0
