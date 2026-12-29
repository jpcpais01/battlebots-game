extends SceneTree
const Bout = preload("res://bout.gd")
const PAIRS = [
	[[0, 0, 0, 0, 0, 0], [1, 1, 1, 1, 1, 1]],
	[[1, 1, 1, 1, 1, 1], [2, 2, 2, 2, 2, 2]],
	[[2, 2, 2, 2, 2, 2], [3, 3, 3, 3, 3, 3]],
	[[3, 3, 3, 3, 3, 3], [0, 0, 0, 0, 0, 0]],
	[[1, 3, 2, 0, 1, 0], [3, 1, 0, 3, 2, 1]],
	[[0, 1, 2, 0, 3, 2], [2, 3, 1, 3, 0, 0]]
]


static func prepare(sim, id, owner = 0, gap_adjustment = 0.):
	var a = sim.fighters[owner]
	var b = sim.fighters[1 - owner]
	sim.finishers[owner] = id
	# Keep the trigger roll independent of the motion being exercised.
	# A swept, damaging opening hit is still required by the simulation.
	sim.finish_rng.seed = 1638
	# Start near the end of the actual cross. A fixed gap jams a long
	# forearm on the guard before its knuckles have picked up speed.
	var reach = sim.arm_range(a, 1.9) + gap_adjustment
	for j in 2:
		var f = sim.fighters[j]
		f.pos.x = reach * (j - .5)
		f.feet = []
		Bout.Rig.plant(f, 0.)
		f.pose = sim.sample(f)
		f.vol = Bout.Rig.shapes(f)
		f.prev = f.vol
	b.hp = 22.
	b.stun = .50
	b.duration = .48
	sim.attack(owner, "Cross")
	a.zone = 0
	a.bias = Vector3.ZERO
	a.aim = b.vol[0][0]

const Finisher = Bout.Finisher
# These seed the fighters' motion at the final bell.
const SEEDS = [197, 0, 0, 7, 13, 63]
var game


func _initialize():
	if !OS.get_environment("XDG_DATA_HOME").begins_with("/tmp/bb-test-"):
		quit(2)
		return
	test.call_deferred()


func check_rules():
	var limit = Bout.Integrity.CAPACITY * .3
	for zone in 6:
		assert(Finisher.chance(limit, zone, 1.) == 0.)
		assert(Finisher.chance(limit + .1, zone, 1.) == 0.)
		assert(Finisher.chance(20., zone, 0.) == 0.)
		assert(Finisher.chance(20., zone, .4) < Finisher.chance(20., zone, .91))
		assert(Finisher.chance(20., zone, .8) > Finisher.chance(limit - .1, zone, .8))
	for order in [[0, 2], [2, 1], [1, 5], [5, 3], [3, 4]]:
		assert(Finisher.chance(20., order[0], .9) > Finisher.chance(20., order[1], .9))
	var sim = Bout.new(PAIRS[0], 13)
	var a = sim.fighters[0]
	a.broken[3] = 0
	assert(!Finisher.available(sim, a, 0) and !Finisher.available(sim, a, 3))
	assert(Finisher.available(sim, a, 5))
	a.broken[5] = 1
	assert(!Finisher.available(sim, a, 5) and !Finisher.available(sim, a, 1))
	a.broken[3] = -1
	a.broken[4] = 1
	assert(!Finisher.available(sim, a, 2) and !Finisher.available(sim, a, 0))
	assert(Finisher.available(sim, a, 3))
	# Repeat a glove contact with the same roll. Nine centimeters of
	# extra distance turns a solid drive into a brush. Only the former
	# should start Helix, even on a target with just 22 HP.
	for gap in [0., .09]:
		sim = Bout.new(PAIRS[Finisher.HELIX], 13)
		prepare(sim, Finisher.HELIX, 0, gap)
		sim.seconds = 89.5
		sim.clock = sim.seconds
		var contact = false
		for tick in 29:
			sim.tick(1. / 60.)
			for event in sim.events:
				if event[0] == "hit" and event[1] == 0:
					assert(event[3] == 4)
					assert(event[4] < 2. if gap > 0. else event[4] > 6.)
					contact = true
			if gap > 0.:
				assert(!sim.finishing)
			elif contact:
				assert(sim.finishing and sim.finishing.index == Finisher.HELIX)
				break
		assert(contact)
	# A final swing across empty space must not produce an automatic KO.
	sim = Bout.new(PAIRS[0], 13)
	prepare(sim, 0)
	var missed = false
	for i in 270:
		sim.tick(1. / 60.)
		if sim.finishing and sim.finishing.final_blow():
			if !missed:
				sim.fighters[0].pos.x = -3.
				sim.fighters[1].pos.x = 3.
			missed = true
		elif missed:
			break
	assert(missed and !sim.finishing and sim.result < 0 and !sim.count)
	# Opponents can also close the fight with their own equipped move.
	sim = Bout.new(PAIRS[0], 7)
	prepare(sim, 0, 1)
	for i in 270:
		sim.tick(1. / 60.)
		if sim.result >= 0:
			break
	assert(sim.result == 1 and sim.finished_by == 0)


func run_case(id, hz):
	if game.bout:
		game.bout.visible = false
		game.bout.queue_free()
	var b = game.Broadcast.new(game.cam, game.audio, game.arena, PAIRS[id], [0, 1], SEEDS[id])
	game.bout = b
	game.add_child(b)
	game.go("fight")
	b.delay = 0.
	var sim = b.sim
	prepare(sim, id)
	# Start Redline earlier so the swept cross meets the helmet before the bell.
	sim.seconds = 89.1 if id == 0 else 89.5
	sim.clock = sim.seconds
	var peak = 0.
	var sequence = []
	for frame in 7 * hz:
		b.update(1. / hz)
		var target = sim.fighters[1]
		peak = maxf(peak, target.air)
		if sim.finishing:
			assert(!sim.count and b.slow < 0 and b.replay_delay < 0)
			if sequence.is_empty() or sequence.back() != sim.finishing.beat:
				sequence.append(sim.finishing.beat)
		if b.slow >= 0:
			break
	assert(sim.seconds == 90. and sim.finished_by == id and sim.result == 0 and !sim.count)
	assert(sim.cause == "KNOCKOUT" and sim.finish_move == Finisher.NAMES[id].to_upper())
	assert(sequence.size() == Finisher.ROUTES[id].size() + 1)
	assert(sim.fighters[1].down == 1. and b.slow >= 0.)
	assert(id != 0 or peak > .95)
	var pulse = false
	for tick in b.highlight:
		var fx = tick[7]
		if fx and fx[2] and fx[2][4] == Finisher.PULSES[id]:
			pulse = true
	assert(pulse)
	var clock = sim.clock
	b.update(.11)
	assert(sim.clock == clock)
	b.end_replay()
	return [sim.finish_zone, sim.fighters[0].hits, sim.fighters[1].hp, sim.fighters[1].pos]


func test():
	check_rules()
	game = preload("res://main.tscn").instantiate()
	root.add_child(game)
	game.set_process(false)
	game.audio.enabled = false
	game.start("quick")
	for id in 6:
		var fast = run_case(id, 60)
		var slow = run_case(id, 30)
		assert(fast == slow)
		print(Finisher.NAMES[id], " landed ", fast[1], " including opener")
	game.queue_free()
	await process_frame
	print("PASS six finishers, both corners, odds, limbs, missed KO, bell, landing and 30/60 Hz replay")
	quit()
