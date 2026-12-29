extends SceneTree
# Test the actual swept helmet, wrist and elbow positions across contrasting
# frames. A good-looking guard in one neutral pose isn't enough.
const Bout = preload("res://bout.gd")
const KITS = preload("res://tests/footwork.gd").KITS
const DT = 1. / 60.


func _init():
	var high = 0.
	var offset = 0.
	var occlusion = 0.
	var checked = 0
	for kit in KITS + [[5, 6, 3, 5, 1, 0], [6, 5, 2, 6, 3, 1]]:
		var sim = Bout.new([kit, kit], 704)
		var a = sim.fighters[0]
		var b = sim.fighters[1]
		for actor in sim.fighters:
			actor.pos.x *= .55
			actor.feet.clear()
			sim.transition(actor, "Block", 3.)
		for i in 64:
			sim.tick(DT)
			if i < 10:
				continue
			for j in [7, 16]:
				var depth = a.vol[1][0] + a.vol[1][j] - a.vol[0][j].distance_to(a.vol[0][0])
				occlusion = maxf(depth, occlusion)
			var head = a.pose.hip * a.pose.chest * a.pose.head
			var ray = Basis(Vector3.UP, a.yaw) * head.basis.z
			var error = rad_to_deg(ray.angle_to(b.vol[0][0] - a.vol[0][0]))
			high = maxf(error, high)
			offset += error
			checked += 1
		# Sampling a pause or the same replay pose must never advance
		# the rhythm or consume the next stance decision.
		var state = a.stance.timing.state
		var tick = a.stance.beat
		var snapshot = sim.sample(a)
		for i in 5:
			var again = sim.sample(a)
			assert(snapshot[2].is_equal_approx(again[2]))
			assert(state == a.stance.timing.state and tick == a.stance.beat)
		var guard = snapshot[2].y
		for i in 66:
			a.stance.advance(a, b, DT, false, true)
		assert(sim.sample(a)[2].y < guard - .46)
	print("Guard mean / peak aim error ", offset / checked, " / ", high, " degrees. Deepest glove overlap ", occlusion)
	assert(occlusion < .05 and offset / checked < 15. and high < 20.)
	print("PASS guard, sight line, relaxed count and dry poses")
	quit()
