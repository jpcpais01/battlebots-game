extends SceneTree
# Contact recovery, a parked chassis, neck motion and damage cache invalidation.
const Bout = preload("res://bout.gd")
const KITS = preload("res://tests/footwork.gd").KITS
const DT = 1. / 60.


func _init():
	var sim = Bout.new([KITS[1], KITS[2]], 712)
	var a = sim.fighters[0]
	var b = sim.fighters[1]
	var travel = 0.
	for tick in 739:
		sim.tick(DT)
		if tick == 736:
			assert(a.state == "Cyclone Kick" and a.connected)
		if tick >= 736:
			travel = maxf(travel, a.vol[0][20].distance_to(a.prev[0][20]))
	assert(a.state == "Stagger" and travel < .23)
	print("Checked kick, peak boot travel through interruption ", travel)
	var before = a.vol
	a.broken[3] = 1
	var after = Bout.Rig.shapes(a)
	assert(before[1][16] > 0. and after[1][16] == 0.)
	assert(before[2][16] == 4 and after[2][16] == 3)
	a.state = "Down"
	a.down = 1.
	b.down = 0.
	b.state = "Step"
	b.pos = a.pos + Vector3.RIGHT * .54
	b.vel = Vector3.LEFT * 2.
	var anchor = a.pos
	sim.constrain_pair(a,b,DT,false)
	assert(a.pos == anchor and b.pos.distance_to(anchor) > .54)
	var drive = Bout.Articulation.new()
	drive.track(Vector3.BACK, DT, 1.)
	drive.angular = Vector3(7., 4., -1.)
	drive.track(Vector3.RIGHT, DT, 1.)
	assert(drive.shock.x > .05 and drive.look.value.y < .1)
	for i in 60:
		drive.track(Vector3.RIGHT, DT, 1.)
	assert(drive.shock.length() < .001 and absf(drive.look.value.y - .74) < .001)
	print("PASS recovery, previous volumes, floor contact and independent helmet motion")
	quit()
