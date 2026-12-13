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
const slots = ["Head", "Chest", "Core", "Arms", "Fists", "Legs"]
const makers = ["FORGE", "KITE", "BASTION", "VECTOR", "FORGE X"]
const lines = ["FOUNDRY", "ALPINE", "RAMPART", "ORBITAL"]
const technology = ["Twin hydraulics", "Active aerofoils", "Layered armor", "Magnetic suspension"]
const colors = ["f69466", "86d4d0", "e5c27c", "b6b7dd", "ff8152"]
const focus = ["Power", "Speed", "Armor", "Reach"]
const paints = ["c95a31", "247787", "c89842", "595985", "a42735", "bdc6c9", "67755a"]
const names = [
	"TITAN", "RIFT", "ONYX", "ECHO", "NOVA", "VOLT", "HAVOC", "COBALT", "AXIOM", "VIPER", "CINDER", "NITRO"
]
const venues = ["Lisbon", "New York", "Tokyo", "Cape Town", "Sydney"]
const coords = [Vector2(-9, 39), Vector2(-74, 41), Vector2(140, 36), Vector2(18, -34), Vector2(151, -34)]
const cups = ["Atlantic Cup", "Metro Classic", "Pacific Cup", "Cape Masters", "World Finals"]
const standard = [0, 0, 0, 0, 0, 0]


static func part_health(slot, maker):
	return [65., 82., 57., 60., 58., 61.][slot] * [1., .89, 1.27, .95, .93][maker]


static func price(i, j):
	return 150 + i * 35 + j * 45


static func stats(parts):
	var s = [57, 62, 60, 61]
	var kg = 114
	var height = 192
	for i in 6:
		var j = parts[i]
		var boost = [4, 8, 7, 6, 6, 8][i]
		if j == FLARE:
			s[0] += 2
			s[3] += 4
		else:
			s[j] += boost
		kg += [4, -2, 7, 1, 5][j]
		height += [0, -1, 1, 2, 0][j] * (3 if i == 5 else 1)
		if i == 5:
			s[1] += 5
		if i == 4:
			s[0] += 4
		if i == 3:
			s[3] += 4
		if i == 1:
			s[2] += 4
	s[1] += int((135 - kg) * .39)
	s[0] += int((kg - 135) * .15)
	return s + [kg, height]


static func random_kit():
	var parts = []
	for i in 6:
		parts.append(randi() % 4)
	return parts


# Keep a recognizable chassis on most rivals. The remaining sockets are
# randomized independently, with more matching parts in later cup rounds.
static func rival_kit(player, theme = -1, stage = 0):
	var kit = random_kit()
	if theme < 0 and randf() < .18:
		return kit
	var maker = theme
	if maker < 0:
		maker = randi() % 4
		if maker == player[1] and player.count(maker) >= 4:
			maker = (maker + 1 + randi() % 3) % 4
	kit[0] = maker
	kit[1] = maker
	var sockets = [2, 3, 4, 5]
	sockets.shuffle()
	for i in randi_range(2, 4) if theme < 0 else 2 + stage:
		kit[sockets[i]] = maker
	return kit


# Rows follow the six garage slots, with an extra experimental column for fists.
const models = [
	["Furnace", "Kestrel", "Citadel", "Prism"],
	["Blast shield", "Slipstream", "Rampart", "Split keel"],
	["Turbine", "Flux cells", "Pressure stack", "Gyroscope"],
	["Twin ram", "Aerofoil", "Bulwark", "Longstroke"],
	["Piston Punch", "Arc Flash", "Pile Driver", "Lance Strike", "Solar Flare"],
	["Rocket Knee", "Cyclone Kick", "Quake Stomp", "Comet Heel"]
]
const talents = [
	["Heavy brow", "Fast reads", "Reinforced shell", "Long sight"],
	["Body torque", "Fast weave", "Thick plating", "Deep guard"],
	["Harder bursts", "Fast recharge", "Shock absorber", "Short cooldown"],
	["Strong hooks", "Fast hands", "Brace blocks", "Extra extension"],
	["Ram extends on impact", "Drains energy", "Breaks guards", "Long-range thrust", "Experimental flame burst"],
	["Rising knee thrust", "Sweeping high kick", "Buckles stance", "Jet-assisted push"]
]
const fx = ["ff7722", "43eeff", "ffce53", "ce80ff", "ff5421"]
# Chests set the location of their shoulder sockets. Arms and legs set
# extension and gait independently so hybrid builds retain their mechanics.
const span = [.466, .373, .519, .398]
const socket_y = [.411, .392, .464, .416]
const idle_height = [1.177, 1.144, 1.131, 1.256]
const neck = [.697, .763, .623, .796]
const arm_scale = [1.035, .955, .99, 1.205]
const leg_scale = [1., 1.06, .969, 1.102]
const glove_size = [.15, .122, .167, .127, .149]
const leg_size = [.111, .099, .134, .097]
