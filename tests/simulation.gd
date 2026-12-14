extends SceneTree
const Bout = preload("res://bout.gd")
const Spec = preload("res://spec.gd")


func _init():
	seed(42877)
	var landed = {}
	var moves = {}
	var wins = [0, 0]
	var seconds = 0.
	var decisions = 0
	var recoverable = 0
	var finishers = 0
	var finishes = [0, 0, 0, 0, 0, 0]
	var breaks = 0
	var longest = 0.
	var shortest = 90.
	for n in 200:
		var pair = [Spec.standard if n % 2 == 0 else Spec.random_kit(), Spec.random_kit()]
		# A player can equip the experimental fist. It is intentionally
		# absent from the random factory pool and has no other sockets.
		if n % 14 == 1:
			pair[0][4] = Spec.FLARE
		var sim = Bout.new(pair, n)
		var frames = 0
		while sim.result == -1:
			if n % 5 == 1 and frames % 360 == 0:
				sim.call_coach(["Attack", "Defend", "Head"].pick_random())
			sim.tick(1. / 60)
			frames += 1
			assert(frames <= 6050 and (frames <= 5402 or sim.count or sim.finishing or sim.result >= 0))
			for event in sim.events:
				if event[0] == "hit":
					# Counters and knockdowns replace the HUD label, but the
					# source technique is retained separately in the hit.
					var move = event[9]
					assert(event[6].is_finite() and event[4] > 0.)
					# Heat damages plating without a mechanical impulse.
					assert(event[8] == 0. if move == "Solar Flare" else event[8] > 0.)
					moves[move] = moves.get(move, 0) + 1
					var label = event[2]
					landed[label] = landed.get(label, 0) + 1
					if sim.finished_by >= 0:
						assert(event[5] and sim.result == event[1] and !sim.count)
						assert(sim.finish_move == Bout.Finisher.NAMES[sim.finished_by].to_upper())
						finishers += 1
					elif event[5]:
						recoverable += 1
				elif event[0] == "count" and event[2] == 10:
					assert(sim.result == 1 - event[1] and sim.cause == "KNOCKOUT")
					assert(sim.finish_move == sim.count.move and sim.finish_zone == sim.count.zone)
					finishes[sim.finish_zone] += 1
					recoverable -= 1
			if frames % 20 == 1:
				for a in sim.frame():
					# Airborne height is independent of the horizontal
					# boundary. Check all eight faces of the active ring.
					var pos = a[0]
					assert(pos.is_finite() and pos.y >= 0.)
					for edge in 8:
						var angle = edge * PI * .25
						var normal = Vector3(sin(angle), 0, cos(angle))
						assert(pos.dot(normal) <= sim.fence_radius - Spec.APRON + .001)
		for a in sim.fighters:
			assert(a.hp > 0. and a.hp <= Bout.Integrity.CAPACITY)
			for value in a.parts:
				breaks += int(value <= 0)
		wins[sim.result] += 1
		seconds += sim.seconds
		shortest = minf(sim.seconds, shortest)
		longest = maxf(sim.seconds, longest)
		decisions += int(sim.cause == "DECISION")
	print("Scoring techniques ", moves)
	for move in Bout.MOVES:
		assert(moves.has(move), "No scored hit for " + move)
	for label in ["BLOCK", "COUNTER", "KNOCKDOWN"]:
		assert(landed.has(label))
	print(
		"200 bouts. Wins ",
		wins,
		" elapsed ",
		seconds / 200,
		"s avg ",
		shortest,
		"s min ",
		longest,
		"s max. Decisions ",
		decisions,
		" broken parts ",
		breaks
	)
	var kos = finishes.reduce(func(x, y): return x + y, 0)
	assert(kos + finishers + decisions == 200 and recoverable > kos)
	print("Finishers ", finishers, " count-outs by zone ", finishes, " recoverable knockdowns ", recoverable)
	print(landed)
	quit()
