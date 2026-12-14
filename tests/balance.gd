extends SceneTree
# Paired seeds with swapped corners. Keep the fixture independent of
# the global random stream and maker IDs (4 is a glove only).
const Bout = preload("res://bout.gd")
const Spec = preload("res://spec.gd")
var wins = {}
var entries = {}
var total = 0


func run(pair, match_seed, factory = true):
	for side in 2:
		var sim = Bout.new([pair[side], pair[1-side]], match_seed)
		for frame in 6100:
			sim.tick(1. / 60.)
			if sim.result >= 0:
				break
		assert(sim.result >= 0)
		total += 1
		var winner = int(sim.result != side)
		if factory:
			wins[pair[winner][0]] += 1
		else:
			for kit in pair:
				for slot in 6:
					var key = Vector2i(slot,kit[slot])
					entries[key] = entries.get(key, 0) + 1
		var a = sim.fighters[side]
		var b = sim.fighters[1-side]
		print("BOUT ", JSON.stringify([pair, match_seed, side, winner, sim.seconds, sim.cause,
			a.hp,b.hp,a.strikes,b.strikes,a.hits,b.hits,a.knocks,b.knocks,a.score,b.score]))


func _init():
	var pool = Spec.FACTORIES
	for maker in pool:
		wins[maker] = 0
	var block = -1 if OS.get_environment("BLOCK").is_empty() else int(OS.get_environment("BLOCK"))
	var offset = int(OS.get_environment("SEED_OFFSET"))
	assert(block in [-1,0,1])
	var count = 0
	for r in 4:
		for i in pool:
			for j in pool:
				if j <= i:
					continue
				count += 1
				if block < 0 or count % 2 == block:
					run([[i,i,i,i,i,i],[j,j,j,j,j,j]], offset + 910 + 37*r + i*7+j)
	# Latin rotation gives every part a turn in each socket.
	for n in 21:
		if block < 0 or n % 2 == block:
			var pair = [[],[]]
			for i in 2:
				for slot in 6:
					var available = Spec.GLOVES if slot == 4 else pool
					pair[i].append(available[((2*n+i)*[1,5,1,5,3,1][slot]+slot+n/3*2)%available.size()])
			run(pair, offset + 1273+n, false)
	if block < 0:
		assert(total == 162 and entries.size() == 37)
		for key in entries:
			assert(entries[key] == (12 if key.x == 4 else 14))
	print("Factory wins ", wins, " across ", total, " bouts including hybrids")
	print("PASS balance block ", block)
	quit()
