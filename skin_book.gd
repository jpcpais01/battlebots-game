extends RefCounted
# Entries start at one. Zero always restores the freely selectable paint.
# Keep these IDs append-only because the save stores one bit per wrap.
const LABELS = [
	"BASE PAINT", "OVERDRIVE", "TIDAL", "TUNGSTEN", "RALLY", "SIGNAL", "FIELD TEST",
	"ROSE ALLOY", "FROSTLINE", "HEAT TREAT", "AFTERSHOCK", "POLARIS", "IMPERIAL",
	"PORCELAIN", "RIPTIDE", "ENDURANCE", "RED OXIDE", "GEODE", "AUREATE", "TWILL", "JADE VEIN"
]
const INKS = [
	"", "e56143", "63bdba", "e1b572", "b3cde3", "ffc05c", "acbe85", "d68e87",
	"acdaed", "f09454", "ee8b45", "8ca4de", "e5c783", "e6b588", "77c9ec", "d0d5d6",
	"ff7056", "b6c1de", "edc992", "c6a9c5", "78ccb4"
]
const RARITY = [-1, 0, 0, 0, 0, 0, 1, 1, 1, 1, 2, 2, 3, 0, 0, 0, 1, 1, 2, 2, 3]
const TIERS = ["SPORT", "RARE", "EPIC", "LEGENDARY"]
const HUES = [Color("becdcf"), Color("83b7d9"), Color("baa6d0"), Color("e9be78")]
# Full collection odds stay at 60/28/10/2 across 8/6/4/2 designs.
const WEIGHT = [45, 28, 15, 6]
const SHOW = 3.35
const OPEN = 1.46
const PRICE = 250
const COUNT = 20
const ALL = (1 << COUNT) - 1
const ATLAS = preload("res://skin_prints.png")
var owned := 0
var equipped := 0
var selected := 0
var confirming := false
var reveal := 0.
var last_pull := 0
var rng := RandomNumberGenerator.new()


func _init():
	rng.randomize()


func restore(cfg):
	owned = maxi(0, int(cfg.get_value("skins", "owned", 0))) & ALL
	var id = int(cfg.get_value("skins", "equipped", 0))
	equipped = id if has(id) else 0
	reset()


func store(cfg):
	cfg.set_value("skins", "owned", owned)
	cfg.set_value("skins", "equipped", equipped)


func reset():
	selected = equipped
	confirming = false
	reveal = 0.
	last_pull = 0


func has(id: int) -> bool:
	return id == 0 or (id > 0 and id <= COUNT and (owned & (1 << (id - 1))) != 0)


func price() -> int:
	return 0 if owned == 0 else PRICE


func remaining(tier := -1) -> int:
	var total := 0
	for id in range(1, COUNT + 1):
		if !has(id) and (tier < 0 or RARITY[id] == tier):
			total += 1
	return total


func pool() -> int:
	var total := 0
	for tier in WEIGHT.size():
		total += WEIGHT[tier] * remaining(tier)
	return total


func odds(tier: int, single := false) -> float:
	var left := remaining(tier)
	if left == 0:
		return 0.
	return 100. * WEIGHT[tier] * (1 if single else left) / pool()


# Draw from the same weighted pool shown in the confirmation. The last
# remaining finish is guaranteed. Cosmetics never consume a combat RNG draw.
func pick() -> int:
	var total := pool()
	if total == 0:
		return 0
	var roll := rng.randi_range(0, total - 1)
	for id in range(1, COUNT + 1):
		if has(id):
			continue
		roll -= WEIGHT[RARITY[id]]
		if roll < 0:
			return id
	return 0


static func cell(id: int) -> Vector2:
	return Vector2((id - 1) % 4, floori((id - 1) / 4.))


static func coating(id: int) -> Vector4:
	if id <= 0 or id > COUNT:
		return Vector4.ZERO
	var tile := cell(id)
	var tier: int = RARITY[id]
	return Vector4(tile.x, tile.y, tier + 1, [.16, .43, .76, 1.][tier])
