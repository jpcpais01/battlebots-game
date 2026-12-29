extends SceneTree
# A change of lead is a real two-foot transition. Check delivered
# geometry, choice of striking hand, interrupted steps and recovery.
const Bout = preload("res://bout.gd")
const Rig = Bout.Rig
const KITS = preload("res://tests/footwork.gd").KITS + [
	[5, 5, 5, 5, 5, 5], [6, 6, 6, 6, 6, 6], [1, 5, 3, 0, 4, 6], [5, 3, 6, 1, 2, 0]
]
const DT = 1. / 60.
var travel := 0.
var switched := 0


func step(sim, a, b):
	a.clock += DT
	a.stance.advance(a, b, DT, false, false)
	Rig.plant(a, DT)
	a.prev = a.vol
	a.pose = sim.sample(a, DT)
	a.vol = Rig.shapes(a)


func change(sim, front):
	var a = sim.fighters[0]
	var b = sim.fighters[1]
	var body = a.stance
	var axis := Basis(Vector3.UP, a.yaw).z
	var sign1 = 1 - 2*front
	var lifted := Vector2.ZERO
	var landings := 0
	body.plan = front
	body.switch_time = 0.
	body.look_again = 4.
	var old = body.frame
	for tick in 46:
		var old_front = body.front
		var carried = a.step
		step(sim, a, b)
		if a.step < 0 and carried >= 0:
			landings += 1
		if a.step >= 0:
			lifted[a.step] += 1
		if body.front != old_front:
			assert(carried < 0 and body.front == front)
			assert((a.feet[front] - a.feet[1-front]).dot(axis) > .12 * a.height)
			switched += 1
		assert(sign1 * (body.frame - old) >= -.0001)
		old = body.frame
		for i in [0, 7, 16]:
			travel = maxf(travel, a.vol[0][i].distance_to(a.prev[0][i]))
	assert(landings == 2 and lifted.x >= 5 and lifted.y >= 5)
	assert(body.front == front and body.frame == float(sign1))
	assert((a.pose[6].z - a.pose[14].z) * sign1 > .225)
	assert((a.pose[2].z - a.pose[10].z) * sign1 > .055)
	assert((a.pose.hip * a.pose.chest).basis.z.x * sign1 > .02)
	assert(a.mind.choose_hand(a, 0, "Cross", -sign1, false) == sign1)
	var intent = a.mind.intent
	intent.show(a, b)
	intent.mode = intent.LEAD
	var p := {}
	intent.pose(p, .5)
	assert(p.feint_hand == -sign1 and p.feint.x * sign1 > .03)
	assert(sim.target_slot(a, 5) == 9 + 9 * front)
	# Opposing low kick tracks the committed limb even if a lift
	# changes support between readings. Losing it permits a retarget.
	sim.attack(1, "Low kick")
	b.bias = Vector3.ZERO
	b.sight = Vector3.ZERO
	assert(b.aim_side == front)
	a.step = front
	assert(sim.aim_at(b, a).is_equal_approx(a.vol[0][9 + 9*front]))
	a.step = -1
	sim.transition(b, "Hold", 4.)
	sim.attack(0, "Jab")
	assert(a.side == -sign1)
	sim.transition(a, "Circle", 3.)


func _init():
	for kit in KITS:
		var sim = Bout.new([kit, KITS[2]], 923)
		var a = sim.fighters[0]
		var b = sim.fighters[1]
		sim.transition(a, "Circle", 3.)
		change(sim, 1)
		change(sim, 0)
		var body = a.stance
		body.plan = 1
		body.switch_time = 0.
		# A cover before liftoff must retain the previous stance.
		body.advance(a, b, DT, true, false)
		assert(body.plan == 0 and body.frame == 1.)
		a.broken[5] = 0
		body.plan = 1
		body.advance(a, b, DT, false, false)
		assert(body.plan == 0 and body.front == 0)
	print("Planted switches ", switched, ", peak wrist or helmet travel ", travel)
	assert(switched == KITS.size() * 2 and travel < .13)
	print("PASS mirrored lead, hand, feint, knee tracking and interrupted foot change")
	quit()
