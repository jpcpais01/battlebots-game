extends SceneTree
const Bout = preload("res://bout.gd")
const Spec = preload("res://spec.gd")
const Drive = preload("res://drive_fx.gd")
const DT = 1./60.
const KIT = [0,0,0,0,4,0]


func _initialize():
	if !OS.get_environment("XDG_DATA_HOME").begins_with("/tmp/bb-test-"):
		quit(2)
		return
	test.call_deferred()


func exchange(maker, distance, missing):
	var kit = [maker,2,1,maker,4,3]
	var sim = Bout.new([kit,Spec.standard],1)
	for i in 2:
		var actor = sim.fighters[i]
		actor.pos.x = (i-.5)*distance
		actor.feet.clear()
		sim.transition(actor,"Block",2.5)
	sim.tick(DT)
	sim.attack(0,"Solar Flare")
	var a = sim.fighters[0]
	var b = sim.fighters[1]
	if missing:
		a.broken[4] = int(a.side>0)
	assert(a.effect == Spec.FLARE_FX and a.cool[0] > 4. and a.cool[1] < 4.5)
	var drive = Drive.new(true,false)
	var hits = 0
	var snapshot
	var origin
	for step in 133:
		if step == 72:
			sim.transition(a,"Block",2.)
		sim.tick(DT)
		var sample = drive.record(sim.frame()[0],a.height)
		if sample and sample[3] and !snapshot:
			snapshot = sample
			origin = sample[3][0]
		for e in sim.events:
			if e[0] == "hit" and e[9] == "Solar Flare":
				assert(e[2] == "BLOCK" and e[7] == 8 and e[8] == 0.)
				assert(e[3] in [3,4] and e[4] > 0. and e[4] < 5.)
				assert(sample and sample[3])
				assert(e[6].distance_to(sample[3][0]) <= a.height*Spec.FLARE_REACH+.04)
				assert(a.pose.obstruction < Spec.FLARE_REACH)
				hits += 1
		if step == 132:
			assert(!sample or !sample[3])
	if missing:
		assert(snapshot == null)
	else:
		assert(snapshot and snapshot[3][0] == origin)
	if missing or distance > 4.:
		assert(hits == 0 and b.hp == 155.)
	else:
		assert(hits == 1 and b.hp < 155.)
	drive.free()


func test():
	# Check selection separately, without depending on the exact time
	# of the first attack in a particular broadcast.
	var sim = Bout.new([KIT, Spec.standard], 27)
	for i in 5400:
		sim.tick(DT)
		if sim.fighters[0].state == "Solar Flare" or sim.result >= 0:
			break
	assert(sim.fighters[0].state == "Solar Flare")
	for maker in 4:
		exchange(maker,2.4,false)
		exchange(maker,5.6,false)
		exchange(maker,2.,true)
	var game = preload("res://main.tscn").instantiate()
	root.add_child(game)
	game.set_process(false)
	game.audio.enabled = false
	var coins = game.coins
	game.action("garage")
	game.action("slot/4")
	game.action("equip/4")
	assert(game.hero.parts == KIT and game.has_part(4,4) and game.coins == coins)
	game.action("sets")
	assert(game.hero.parts == Spec.standard)
	game.action("sets")
	assert(game.hero.parts == KIT)
	game.queue_free()
	await process_frame
	game = preload("res://main.tscn").instantiate()
	root.add_child(game)
	game.set_process(false)
	game.audio.enabled = false
	assert(game.parts == KIT and game.coins == coins and !game.unlock)
	for hz in [30,60,120]:
		seed(27)
		game.start("quick")
		var bout = game.bout
		bout.delay = 0.
		# Isolate plume playback from changes in the AI's opening move.
		for actor in bout.sim.fighters:
			bout.sim.transition(actor, "Block", 5.)
		bout.sim.attack(0, "Solar Flare")
		assert(bout.sim.fighters[0].state == "Solar Flare")
		var release = false
		var smoke = false
		var first = []
		for i in hz*4:
			game._process(1./hz)
			var sample = bout.fx[0].sample
			if sample and sample[3] and bout.render_time-sample[3][4] < .81:
				assert(bout.fx[0].plume.visible)
				if !release:
					first = bout.history[-2]
				release = true
				smoke = smoke or sample[3][4]+.3 < bout.render_time
		assert(release and smoke and !bout.fx[0].plume.visible)
		bout.show_frame(first,first,0.)
		bout.fx[0].render(bout.bots[0],bout.poses[0],bout.render_time,game.cam.global_position)
		assert(bout.fx[0].plume.visible)
		game.go("home")
		await process_frame
	game.queue_free()
	await process_frame
	print("PASS Solar Flare hybrid guards, misses, broken hand, one hit, free equip, save, AI, smoke and replay seek at 30/60/120 Hz")
	quit()
