extends RefCounted

const slots = ["Head", "Chest", "Core", "Arms", "Fists", "Legs"]
const makers = ["FORGE", "KITE", "BASTION", "VECTOR"]
const lines = ["MK I", "RUSH", "HAUL", "AXIS"]
const colors = ["ff6827", "20dfdb", "ffc336", "ab8aff"]
const focus = ["Power", "Speed", "Armor", "Reach"]
const paints = ["ff5515", "02c5cc", "ffb706", "9562ff", "e92736", "b9d1e0", "81dd31"]
const names = [
	"TITAN", "RIFT", "ONYX", "ECHO", "NOVA", "VOLT", "HAVOC", "COBALT", "AXIOM", "VIPER", "CINDER", "NITRO"
]
const venues = ["Lisbon", "New York", "Tokyo", "Cape Town", "Sydney"]
const coords = [Vector2(-9, 39), Vector2(-74, 41), Vector2(140, 36), Vector2(18, -34), Vector2(151, -34)]
const cups = ["Atlantic Cup", "Metro Classic", "Pacific Cup", "Cape Masters", "World Finals"]
const standard = [0, 0, 0, 0, 0, 0]


static func price(i, j):
	return 150 + i * 35 + j * 45


static func stats(parts):
	var s = [57, 62, 60, 61]
	var kg = 114
	var height = 192
	for i in 6:
		var j = parts[i]
		var boost = [4, 8, 7, 6, 6, 8][i]
		s[j] += boost
		kg += [4, -2, 7, 1][j]
		height += [0, -1, 1, 2][j] * (3 if i == 5 else 1)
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
