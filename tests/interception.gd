extends SceneTree

const Bout = preload("res://bout.gd")
const Interception = preload("res://interception.gd")
const KITS = preload("res://tests/footwork.gd").KITS
const DT = 1. / 60.


class Probe extends Bout:
	var skims := 0
	var follow_on := 0
	var scored := 0

	func impact(i, hit, dt, clash = false, bolt = null, victim = -1):
		var a = fighters[i]
		var b = fighters[1 - i]
		var hp = b.hp
		var parts = b.parts.duplicate()
		var speed = a.mass * a.vel + b.mass * b.vel
		var size = events.size()
		super(i, hit, dt, clash, bolt, victim)
		if size == events.size():
			return
		if events.back()[0] == "glance":
			skims += 1
			assert(skims == 1 and !a.connected and b.hp == hp and b.parts == parts)
			assert((speed - a.mass * a.vel - b.mass * b.vel).length() < .00015)
			var j = hit[4]
			var k = hit[5]
			var dist = b.vol[0][j].distance_to(a.vol[0][k])
			assert(dist > a.vol[1][k] + b.vol[1][j] - .006)
			assert(b.vol[0][j].is_equal_approx(Rig.shapes(b)[0][j]))
		elif events.back()[0] == "hit":
			scored += 1
			follow_on += skims
			assert(scored == 1)


func crosses():
	# Tangential contacts do not magically tunnel to the intended face.
	# Follow-up contact requires a new sweep of the actual geometry.
	var skims := 0
	var landed := 0
	for n in 24:
		@warning_ignore("integer_division")
		var sim := Probe.new([KITS[n % 6], KITS[(n * 5 + 2 + n / 6) % 6]], 342 + n)
		for i in 2:
			var bot = sim.fighters[i]
			bot.pos.x = (1.61 + n % 5 * .082) * (i - .5)
			bot.feet.clear()
			sim.transition(bot, "Block" if n % 3 == 1 else "Hold", 2.)
		sim.tick(DT)
		sim.attack(0, "Cross")
		for tick in 35:
			sim.tick(DT)
		if n % 3 == 1:
			assert(sim.skims == 0)
		skims += sim.skims
		landed += sim.follow_on
	assert(skims >= 2 and landed > 0)
	print("Deflected ", skims, " with ", landed, " later contacts")


func compressed():
	for arriving in [true, false]:
		var sim := Bout.new([KITS[0], KITS[1]], 12)
		var b = sim.fighters[1]
		var line := Vector3.RIGHT
		var gap: float = b.vol[1][0] + b.vol[1][7]
		b.prev = b.vol.duplicate(true)
		# The resting cuff is 5 mm outside the face. Only the closing
		# case should change the local angular velocity of the head.
		b.vol[0][7] = b.vol[0][0] - line * (gap + .005)
		b.prev[0][7] = b.vol[0][0] - line * (gap + (.081 if arriving else .002))
		assert(Interception.backing(b, 7, line) == 0)
		assert(Interception.backing(b, 7, -line) < 0)
		b.body.compression = {"slot": 7, "zone": 4, "time": .04, "line": line,
			"load": 66., "support": .42, "guarded": false}
		var chassis = b.vel
		var reserve = b.hp
		Interception.settle(sim, b, DT)
		assert(b.body.compression.is_empty())
		assert(b.hp == reserve and b.vel == chassis)
		assert(b.body.angular.length() > 1. if arriving else b.body.angular.is_zero_approx())
		assert(sim.events.is_empty())


func _init():
	compressed()
	crosses()
	print("PASS glancing strokes, real second surfaces and internal recoil")
	quit()
