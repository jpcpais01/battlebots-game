extends SceneTree
# Two real TCP endpoints with separate games, clocks and cameras.
const Duel = preload("res://duel.gd")
const Main = preload("res://main.tscn")
var a
var b
var pose = PackedFloat32Array([
	4, 0,1, 1,1, 0,0, 2.0, .04,-.03, .8,.96,1.1,
	1,0,0,0, 0,.92388,-.382683,0, 0,.382683,.92388,0, 0,.21,.38,1, 65535,65535
])


func _initialize():
	if !OS.get_environment("XDG_DATA_HOME").begins_with("/tmp/bb-test-"):
		quit(2)
		return
	test.call_deferred()


func make_game():
	var g = Main.instantiate()
	root.add_child(g)
	g.set_process(false)
	g.audio.enabled = false
	g.beach = false
	g.go("home")
	g.action("fight")
	g.action("duel")
	return g


func step():
	a._process(.05)
	b._process(.016)
	b._process(.034)
	assert(a.room and b.room, a.room_note + " / " + b.room_note)


func protocol():
	var sender = Duel.new()
	var reader = Duel.new()
	for link in [sender,reader]:
		link.code = "00123798"
		link.match_seed = 259
		link.ready = true
	sender.entries[0] = [0,1,2,3,4,5,0,1,0,3]
	reader.side = 1
	var first = sender.packet()
	var old_rules = first.duplicate()
	old_rules[0] = Duel.VERSION - 1
	assert(!reader.receive(old_rules) and reader.version_mismatch)
	assert(reader.receive(first))
	# A second input in the same frame cannot rewrite an advertised tick.
	sender.pending = 2
	assert(reader.receive(sender.packet()) and reader.logbook[0].is_empty())
	sender.tick += 1
	var cmd = sender.packet()
	assert(reader.receive(cmd) and reader.logbook[0].size() == 1)
	cmd[-1] -= 1
	assert(!reader.receive(cmd))
	assert(!reader.receive(first))
	reader.tick = 17
	reader.peer_tick = 17
	reader.remote_result = 1
	reader.check(17)
	assert(reader.error)
	print("PASS committed inputs, stale messages and differing results")


func test():
	protocol()
	a = make_game()
	var buses = AudioServer.bus_count
	b = make_game()
	assert(AudioServer.bus_count == buses)
	a.parts = [1,3,0,2,4,0]
	b.parts = [6,2,5,0,6,3]
	a.skins.equipped = 19
	b.skins.equipped = 4
	b.finisher = 5
	b.bot_name = 6
	a.action("host")
	assert(a.room and !a.room.error, a.room.error)
	a.room.match_seed = 573
	var code = a.room.code
	var bad = Duel.new()
	bad.open(Duel.profile(b),code.left(7) + str((int(code.right(1))+1)%10))
	for i in 200:
		a._process(.03)
		bad.poll(.03)
		if bad.error:
			break
	assert(bad.error and !a.room.paired())
	b.action("join")
	for c in code:
		b.action("digit/" + c)
	assert(b.digits == code)
	b.action("connect")
	for i in 200:
		step()
		if a.room.paired() and b.room.paired():
			break
	assert(a.room.paired() and a.room.entries == b.room.entries)
	assert(a.room.match_seed == b.room.match_seed)
	assert(a.corner == 0 and b.corner == 1)
	assert(!Duel.valid([4,1,1,1,1,1,0,0,0,0]))
	assert(!Duel.valid([0,1,1,1,1,1,0,0,0,6]))
	assert(!a.room.receive(PackedInt32Array([1,2])))
	print("PASS invalid invite, lobby, profile validation and pairing")
	a.action("venues")
	a.action("stage/2")
	b.action("venues")
	b.action("stage/1")
	a.action("ringside")
	for n in 50:
		step()
	assert(a.bout.elapsed == 0. and a.audio.paused)
	b.action("tabletop")
	b.back()
	assert(!b.ar and !b.bout and b.choosing == "lobby" and b.room.paired() and b.corner == 1)
	for i in 12:
		step()
	assert(a.room.tick == 0 and a.audio.paused and !a.room.peer_ready)
	b.action("tabletop")
	for n in 12:
		step()
	assert(a.bout.elapsed == 0. and b.bout.elapsed == 0.)
	b.ar.apply_frame(b.cam,pose,root.get_visible_rect().size,.033)
	assert(a.bout.sim.fence_radius == b.bout.sim.fence_radius)
	assert(a.bout.bots[1].skin_id == 4 and b.bout.bots[0].skin_id == 19)
	assert(b.bout.sim.finishers == [0,5])
	for n in 90:
		step()
	assert(a.room.tick > 60 and b.room.tick > 60)
	a.action("coach/0")
	b.action("coach/1")
	for i in 14:
		step()
	for g in [a,b]:
		assert(g.bout.sim.advice == "Attack" and g.bout.sim.rival_advice == "Defend")
	pose[0] = 5.
	b.ar.apply_frame(b.cam,pose,root.get_visible_rect().size,.033)
	for i in 15:
		step()
	var before = a.room.tick
	for i in 20:
		step()
	assert(before == a.room.tick and a.room.peer_held and a.audio.paused and b.audio.paused)
	b.action("arena")
	assert(a.arena.location_id == 2 and b.arena.location_id == 1)
	for i in 20:
		step()
	assert(a.room.tick > before and b.bout.sim.fence_radius == a.bout.sim.fence_radius)
	a.back()
	for i in 10:
		step()
	before = b.room.tick
	for i in 20:
		step()
	assert(b.room.tick == before and b.audio.paused and a.audio.paused)
	b.back()
	a.back()
	for i in 12:
		step()
	assert(a.audio.paused and b.audio.paused and b.room.tick == before)
	b.back()
	for i in 12:
		step()
	assert(!a.audio.paused and !b.audio.paused and b.room.tick > before)
	print("PASS mixed AR readiness, coaching, tracking loss, arena fallback and shared pause")
	for i in 3300:
		step()
		if a.page == "result" and b.page == "result":
			break
	assert(a.page == "result" and b.page == "result")
	assert(a.room.confirmed() and b.room.confirmed())
	assert(a.room.signatures == b.room.signatures)
	assert(a.bout.damage_chart == b.bout.damage_chart)
	assert(a.payout == 0 and b.payout == 0 and a.fights == 0 and b.fights == 0)
	print("PASS same winner ",a.bout.sim.result," verified ticks ", a.room.tick, " charts and friendly rewards")
	a.action("rematch")
	for i in 12:
		step()
	assert(b.room.peer_again and a.page == "result")
	b.action("rematch")
	for i in 15:
		step()
	assert(a.choosing == "lobby" and b.choosing == "lobby")
	assert(a.room.round_id == 1 and b.room.round_id == 1)
	for g in [a,b]:
		g.action("tabletop")
		pose[0] = 4.
		g.ar.apply_frame(g.cam,pose,root.get_visible_rect().size,.033)
	for i in 100:
		step()
	assert(a.room.tick > 120 and b.room.tick > 120)
	assert(a.room.signatures[120] == b.room.signatures[120])
	assert(a.ar.started and b.ar.started)
	print("PASS two AR viewpoints with the same combat state")
	b.action("home")
	for i in 50:
		a._process(.05)
	assert(!a.room and !b.room and a.choosing == "duel" and a.room_note)
	a.queue_free()
	b.queue_free()
	await process_frame
	await create_timer(.55).timeout
	print("PASS mutual rematch, disconnect and cleanup")
	quit()
