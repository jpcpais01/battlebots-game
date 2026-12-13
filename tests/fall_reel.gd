extends SceneTree
# Controlled contact drills. Keep the impact calculation, interrupt pose,
# knockdown, collision and mat response live. Bias the injury roll alone.
const Bout = preload("res://bout.gd")
const Chassis = preload("res://chassis.gd")
const Hall = preload("res://hall.gd")
const Ground = preload("res://ground.gd")
# Use --write-movie and --fixed-fps 20 for an uninterrupted 40-second reel.
# With --headless the same trials check the falling trunk at the 60 Hz
# simulation rate. BB_TRAJECTORIES=1 also emits machine-readable tracks.
const DT = 1. / 60.
const KITS = [
	[0, 0, 0, 0, 0, 0], [1, 1, 1, 1, 1, 1], [2, 2, 2, 2, 2, 2], [3, 3, 3, 3, 3, 3],
	[1, 2, 3, 0, 2, 1], [3, 0, 1, 2, 1, 2]
]
const STRIKES = [
	"Cross", "Hook", "Uppercut", "High kick", "Shoulder drive", "Head ram", "Elbow",
	"Low kick", "Piston Punch", "Arc Flash", "Pile Driver", "Lance Strike", "Rocket Knee",
	"Cyclone Kick", "Quake Stomp", "Comet Heel", "Cross", "Hook", "Uppercut", "High kick"
]
var roll_state
var cast = {}
var deck
var cam
var title


func _initialize():
	run.call_deferred()


func drill(index, attempt):
	var move = STRIKES[index]
	var lead = index % 4 if index >= 8 and index < 16 else (index / 4 + index) % 6
	var other = (index * 5 + 2 + index / 4) % 6
	var sim = Bout.new([KITS[lead], KITS[other]], 300 + index + 47 * attempt)
	var a = sim.fighters[0]
	var b = sim.fighters[1]
	var distance = Bout.MOVES[move][4] + [.0, -.18, .16, -.32, .3, -.06][attempt % 6]
	a.pos.x = -.5 * distance
	b.pos.x = .5 * distance
	a.feet.clear()
	b.feet.clear()
	sim.transition(a, "Block", 1.)
	sim.transition(b, "Idle", 2.)
	sim.tick(DT)
	sim.attack(0, move, attempt % 2 == 0)
	b.hp = 53.
	b.balance = .09
	b.strain = 1.
	var history = []
	var hit = -1
	var stats = []
	for t in 170:
		sim.outcomes.state = roll_state
		sim.tick(DT)
		history.append(sim.frame())
		if b.fall != null:
			if hit < 0:
				hit = t
			stats.append([
				b.down_time, b.fall.pitch, b.fall.angular_speed,
				b.vol[0][0].y, b.pos.x, b.pos.z, b.fall.bank
			])
		if hit < 0 and t > 48:
			break
		if hit >= 0 and t >= hit + 93:
			var start = hit - 27
			var motion = []
			for j in range(start, start + 120, 3):
				motion.append(history[maxi(j, 0)])
			return [lead, other, motion, stats]
	return []


# A chassis that has run up against an angular clamp can keep moving
# vertically long after it has stopped turning. Exclude rest, slow shifts
# on the pads and the instantaneous zero crossing in a rebound.
func stalled_ticks(track):
	var run_length = 0
	var longest = 0
	for i in range(1, track.size()):
		var step = track[i]
		if step[0] > .6:
			break
		var dropping = track[i - 1][3] - step[3] > DT
		if dropping and absf(step[2]) < .01:
			run_length += 1
			longest = maxi(longest, run_length)
		else:
			run_length = 0
	return longest


func actor(index, side):
	var key = index * 2 + side
	if not cast.has(key):
		var bot = Chassis.new().build(KITS[index], [0, 1][side], true)
		root.add_child(bot)
		cast[key] = bot
	return cast[key]


func run():
	var rng = RandomNumberGenerator.new()
	rng.seed = 78
	while true:
		roll_state = rng.state
		if rng.randf() < .00001:
			break
	var render = DisplayServer.get_name() != "headless"
	if render:
		root.msaa_3d = Viewport.MSAA_DISABLED
		cam = Camera3D.new()
		root.add_child(cam)
		cam.fov = 31.
		cam.look_at_from_position(Vector3(.75, 2.45, 7.25), Vector3(.66, 1.05, 0.))
		var hall = Hall.new()
		root.add_child(hall)
		hall.deck(true)
		deck = Ground.new()
		root.add_child(deck)
		title = Label.new()
		title.add_theme_font_override("font", preload("res://pitlane.ttf"))
		title.add_theme_font_size_override("font_size", 33)
		title.position = Vector2(30, 21)
		title.add_theme_constant_override("outline_size", 4)
		root.add_child(title)
	var failed = 0
	for i in STRIKES.size():
		var trial = []
		for attempt in 30:
			trial = drill(i, attempt)
			if not trial.is_empty():
				print("DRILL ", i + 1, " ", STRIKES[i], " ", attempt, " ", trial[0], " ", trial[1])
				break
		if trial.is_empty():
			print("MISSED ", STRIKES[i])
			failed += 1
			continue
		if not render:
			if OS.get_environment("BB_TRAJECTORIES") == "1":
				print("TRACK ", i + 1, " ", JSON.stringify(trial[3]))
			var stalled = stalled_ticks(trial[3])
			if trial[3].size() < 54 or stalled > 3:
				printerr("Incomplete or stalled fall ", i + 1, " ticks ", stalled)
				failed += 1
			continue
		title.text = "%02d   /   %s" % [i + 1, STRIKES[i].to_upper()]
		var bots = [actor(trial[0], 0), actor(trial[1], 1)]
		for sample in trial[2]:
			for k in 2:
				var bot = bots[k]
				var data = sample[k]
				bot.show()
				bot.position = data[0]
				bot.rotation.y = data[1]
				bot.pose(data[2], data[5])
				bot.damage(data[3], data[4])
			deck.redraw(cam, bots)
			await process_frame
		for bot in bots:
			bot.hide()
	if failed == 0:
		print("PASS 20 seeded knockdown drills")
	quit(failed)
