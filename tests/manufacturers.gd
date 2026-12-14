extends SceneTree
# Move, effect and save IDs are independent. Exercise the new specials in
# actual AI bouts, including playback of recorded hand and foot trails.
const Bout = preload("res://bout.gd")
const Drive = preload("res://drive_fx.gd")
const Spec = Bout.Spec
const PAIRS = [
	[[5,5,5,5,5,5],[6,6,6,6,6,6]],
	[[3,5,2,6,6,5],[5,1,6,5,5,6]],
	[[6,0,5,3,5,5],[1,6,1,0,6,6]]
]


func _init():
	seed(9583)
	for n in 200:
		var kit = Spec.rival_kit(Spec.standard)
		for j in kit:
			assert(j in Spec.FACTORIES)
	var hits = {}
	var seen = {}
	for n in 6:
		var sim = Bout.new(PAIRS[n%3], 240+n, -1 if n<3 else n%3)
		var streams = [Drive.new(), Drive.new()]
		for tick in 6100:
			sim.tick(1./60.)
			for e in sim.events:
				if e[0] == "hit" and e[7] >= 9:
					hits[e[9]] = hits.get(e[9],0)+1
			for i in 2:
				var a = sim.fighters[i]
				var fx = a.effect
				if fx < 9:
					continue
				var sample = streams[i].record(sim.frame()[i],a.height)
				if !sample:
					continue
				var limb = 8*int(a.side>0)
				var hand = fx in Spec.HAND_FX
				var slot = 4 if hand else 5
				assert(Spec.FX_OWNER[fx] == a.kit[slot])
				assert(Spec.models[slot][a.kit[slot]] == a.state)
				var local = a.pose[limb + (2 if hand else 6)]
				if hand:
					local += Basis.from_euler(a.pose[limb+3]).z * .095
				var tip = a.pos + Basis(Vector3.UP,a.yaw)*(local*a.height)
				assert(tip.distance_to(sample[1][0]) < .001)
				seen[fx] = true
			if sim.result >= 0:
				break
		assert(sim.result >= 0)
		for stream in streams:
			stream.free()
	print("Special hits ", hits)
	assert(hits.size() == 4 and seen.size() == 4)
	print("PASS six mixed and factory fights including Skybreak, four AI specials and socket trails")
	quit()
