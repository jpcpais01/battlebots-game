extends SceneTree
const Bout = preload("res://bout.gd")
const Spec = preload("res://spec.gd")


func _init():
	seed(42877)
	var landed = {}
	var wins = [0, 0]
	var seconds = 0.
	var decisions = 0
	var breaks = 0
	var longest = 0.
	var shortest = 90.
	for n in 200:
		var pair = [Spec.standard if n % 2 == 0 else Spec.random_kit(), Spec.random_kit()]
		var sim = Bout.new(pair, n)
		var frames = 0
		while sim.result == -1:
			if n % 5 == 1 and frames % 360 == 0:
				sim.call_coach(["Attack", "Defend", "Head"].pick_random())
			sim.tick(1. / 60)
			frames += 1
			assert(frames <= 5402)
			for event in sim.events:
				if event[0] == "hit":
					var label = event[2]
					assert(event[6].is_finite() and event[8] > 0. and event[4] > 0.)
					landed[label] = landed.get(label, 0) + 1
			if frames % 20 == 1:
				for a in sim.frame():
					assert(a[0].is_finite() and a[0].length() < 3.8)
		for a in sim.fighters:
			for value in a.parts:
				breaks += int(value <= 0)
		wins[sim.result] += 1
		seconds += sim.seconds
		shortest = minf(sim.seconds, shortest)
		longest = maxf(sim.seconds, longest)
		decisions += int(sim.cause == "DECISION")
	for label in Bout.MOVES.keys():
		assert(landed.has(label.to_upper()))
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
	print(landed)
	quit()
