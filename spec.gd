extends RefCounted

# Perpendicular distance to each face of the octagon. AR retains the
# footprint used for plane placement and the calibrated physical scale.
const FENCE := 6.05
const ROOM_FENCE := 4.85
const APRON := 1.49

# The experimental fifth fist shares Forge finishes, but occupies its own
# saved part index. The original eight move IDs stay stable in replays.
const FLARE = 4
const FLARE_FX = 8
const FLARE_PORT = .211
const FLARE_REACH = 1.73
# Save IDs are stable. Forge X has a fist only, never roll it as a chassis.
const SABLE = 5
const RELAY = 6
const FACTORIES = [0, 1, 2, 3, SABLE, RELAY]
const GLOVES = [0, 1, 2, 3, SABLE, RELAY, FLARE]
const HAND_FX = [0, 1, 2, 3, FLARE_FX, 9, 10]
const FOOT_FX = [4, 5, 6, 7, -1, 11, 12]
const FX_OWNER = [0, 1, 2, 3, 0, 1, 2, 3, FLARE, SABLE, RELAY, SABLE, RELAY]
const slots = ["Head", "Chest", "Core", "Arms", "Fists", "Legs"]
const makers = ["FORGE", "KITE", "BASTION", "VECTOR", "FORGE X", "SABLE", "RELAY"]
const lines = ["FOUNDRY", "ALPINE", "RAMPART", "ORBITAL", "", "MANTIS", "CURRENT"]
const technology = ["Twin hydraulics", "Active aerofoils", "Layered armor", "Magnetic suspension", "", "Torsion armor", "Regenerative drives"]
const colors = ["f69466", "86d4d0", "e5c27c", "b6b7dd", "ff8152", "ff8b89", "74f7bc"]
const focus = ["Power", "Speed", "Armor", "Reach", "", "Torque", "Recovery"]
const paints = ["c95a31", "247787", "c89842", "595985", "a42735", "bdc6c9", "67755a"]
const names = [
	"TITAN", "RIFT", "ONYX", "ECHO", "NOVA", "VOLT", "HAVOC", "COBALT", "AXIOM", "VIPER", "CINDER", "NITRO"
]
const venues = ["Lisbon", "New York", "Tokyo", "Cape Town", "Sydney"]
const coords = [Vector2(-9, 39), Vector2(-74, 41), Vector2(140, 36), Vector2(18, -34), Vector2(151, -34)]
const cups = ["Atlantic Cup", "Metro Classic", "Pacific Cup", "Cape Masters", "World Finals"]
const standard = [0, 0, 0, 0, 0, 0]


# Columns follow the persistent part IDs, including the glove-only slot.
# Start with the shared internal frame. A helmet swap should not change
# inertia as much as swapping both legs or the torso shell.
const MASS = [
	[6, 5, 7, 5, 0, 6, 5],
	[25, 21, 28, 22, 0, 26, 23],
	[17, 15, 19, 16, 0, 17, 16],
	[20, 17, 21, 20, 0, 20, 19],
	[12, 10, 14, 11, 12, 11, 11],
	[28, 27, 30, 27, 0, 28, 28]
]
const PLATING = [
	[66, 62, 74, 64, 0, 62, 65],
	[82, 77, 94, 80, 0, 84, 81],
	[57, 55, 63, 54, 0, 58, 60],
	[60, 58, 69, 58, 0, 61, 59],
	[58, 55, 66, 55, 50, 57, 58],
	[61, 60, 69, 62, 0, 61, 61]
]


static func part_health(slot, maker):
	return float(PLATING[slot][maker])


static func price(i, j):
	return 150 + i * 35 + j * 45


static func stats(parts):
	var s = [61, 67, 64, 65]
	var kg = 26
	var height = 192
	for i in 6:
		var j = parts[i]
		var boost = [4, 8, 7, 6, 6, 8][i]
		if j == FLARE:
			s[0] += 2
			s[3] += 4
		elif j == SABLE:
			# The torsion drive trades cycle speed for peak torque.
			s[1] -= 2 if i in [1, 3, 5] else 1
			s[0] += ceili(boost * .55)
			s[2] += floori(boost * .45)
		elif j == RELAY:
			s[1] += floori(boost * .53)
			s[3] += ceili(boost * .47)
		else:
			s[j] += boost
		kg += MASS[i][j]
		height += [0, -1, 1, 2, 0, 0, 1][j] * (3 if i == 5 else 1)
	s[1] += int((135 - kg) * .39)
	s[0] += int((kg - 135) * .15)
	return s + [kg, height]


static func random_kit():
	var parts = []
	for i in 6:
		parts.append(FACTORIES.pick_random())
	return parts


# Keep a recognizable chassis on most rivals. The remaining sockets are
# randomized independently, with more matching parts in later cup rounds.
static func rival_kit(player, theme = -1, stage = 0):
	var kit = random_kit()
	if theme < 0 and randf() < .18:
		return kit
	var maker = theme
	if maker < 0:
		maker = FACTORIES.pick_random()
		if maker == player[1] and player.count(maker) >= 4:
			maker = FACTORIES[(FACTORIES.find(maker) + randi_range(1, FACTORIES.size()-1)) % FACTORIES.size()]
	kit[0] = maker
	kit[1] = maker
	var sockets = [2, 3, 4, 5]
	sockets.shuffle()
	for i in randi_range(2, 4) if theme < 0 else 2 + stage:
		kit[sockets[i]] = maker
	return kit


# Rows use saved part IDs. Only the glove row has an entry at FLARE.
const models = [
	["Furnace", "Kestrel", "Citadel", "Prism", "", "Shroud", "Beacon"],
	["Blast shield", "Slipstream", "Rampart", "Split keel", "", "Lamella", "Pontoon"],
	["Turbine", "Flux cells", "Pressure stack", "Gyroscope", "", "Flywheel", "Dynamo"],
	["Twin ram", "Aerofoil", "Bulwark", "Longstroke", "", "Scissor", "Linkage"],
	["Piston Punch", "Arc Flash", "Pile Driver", "Lance Strike", "Solar Flare", "Crosscut", "Lift Hook"],
	["Rocket Knee", "Cyclone Kick", "Quake Stomp", "Comet Heel", "", "Reap Kick", "Axe Heel"]
]
const talents = [
	["Heavy brow", "Fast reads", "Reinforced shell", "Long sight", "", "Tracks footwork", "Fast tracking"],
	["Body torque", "Fast weave", "Thick plating", "Deep guard", "", "Braced rotation", "Quick reset"],
	["Harder bursts", "Fast recharge", "Shock absorber", "Short cooldown", "", "Stores block energy", "Recovers on hits"],
	["Strong hooks", "Fast hands", "Brace blocks", "Extra extension", "", "Torqued hooks", "Quick return"],
	["Ram extends on impact", "Drains energy", "Breaks guards", "Long-range thrust", "Experimental flame burst", "Twists the guard open", "Recovers energy"],
	["Rising knee thrust", "Sweeping high kick", "Buckles stance", "Jet-assisted push", "", "Sweeps loaded legs", "Drives the body down"]
]
const fx = ["ff7722", "43eeff", "ffce53", "ce80ff", "ff5421", "ff5262", "39f5ad"]
# Chests set the location of their shoulder sockets. Arms and legs set
# extension and gait independently so hybrid builds retain their mechanics.
const span = [.466, .373, .519, .398, 0., .456, .413]
const socket_y = [.411, .392, .464, .416, 0., .425, .403]
const idle_height = [1.177, 1.144, 1.131, 1.256, 0., 1.142, 1.19]
const neck = [.697, .763, .623, .796, 0., .689, .732]
const arm_scale = [1.035, .955, .99, 1.205, 0., 1.008, 1.104]
const leg_scale = [1., 1.06, .969, 1.102, 0., .993, 1.04]
const glove_size = [.15, .122, .167, .127, .149, .15, .135]
const leg_size = [.111, .099, .134, .097, 0., .119, .108]
