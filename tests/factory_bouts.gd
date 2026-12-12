extends SceneTree
# Diagnostic only. Alternate corners for each pair and compare the results
# with identical seeds when changing footwork, frame geometry or AI timing.
const Bout = preload("res://bout.gd")
const Spec = preload("res://spec.gd")


func _init():
	var records = [0, 0, 0, 0]
	var kits = []
	for i in 4:
		kits.append([i, i, i, i, i, i])
	for i in 4:
		for j in range(i + 1, 4):
			var tally = 0
			for r in 12:
				var p = [i, j] if r % 2 == 0 else [j, i]
				var sim = Bout.new([kits[p[0]], kits[p[1]]], 910 + r)
				while sim.result < 0 and sim.seconds < 91.:
					sim.tick(1. / 60)
				assert(sim.result >= 0)
				var winner = p[sim.result]
				if winner == i:
					tally += 1
				records[winner] += 1
			print(Spec.makers[i], " vs ", Spec.makers[j], "  ", tally, "–", 12 - tally)
	print("Factory set wins ", records)
	quit()
