extends RefCounted

# Impact strength stays in the original contact units for recoil, audio and
# effects. These fractions describe what gets through to the chassis.
const CAPACITY = 155.
const TRANSFER = [.78, .61, .69, .34, .27, .45]
const LOCAL = [.85, .91, .86, 1.13, 1.13, 1.08]
const VITAL = [1., .48, .72, 0., 0., 0.]
const TOPPLE = [1., .67, .78, .18, .07, 1.1]


# Compress the last fifth of the gauge. Splitting a load over several
# hits gives the same reading. Only an actual failure sets a part to zero.
static func remaining(value: float, load: float, capacity: float) -> float:
	var reserve = capacity * .2
	if value - load >= reserve:
		return value - load
	if value > reserve:
		load -= value - reserve
		value = reserve
	return value / (1. + load * value / (reserve * reserve))


# Wear and vulnerability are sampled BEFORE the blow. Normalized acceleration
# lets a lighter target feel more of the same delivered impulse.
static func power(damage: float, recoil: float) -> float:
	return smoothstep(4., 21., damage * .87 + minf(recoil, 3.47) * 1.38)


static func rupture(wear: float, force: float) -> float:
	return smoothstep(.3, 1., wear) * smoothstep(.025, .86, force)


static func knockout(zone: int, hp: float, wear: float, force: float, strain: float) -> float:
	var fatigue = 1. - clampf(hp / CAPACITY, 0., 1.)
	var risk = .002 + .97 * pow(fatigue, 2.85) + .043 * wear * wear + .14 * strain * fatigue
	# An exhausted frame becomes vulnerable to medium follow-ups, while
	# glancing and fully absorbed contacts still have no finishing power.
	force = lerpf(force, maxf(force, smoothstep(0., .7, force)), smoothstep(.7, 1., fatigue))
	return minf(.94, VITAL[zone] * force * sqrt(force) * risk)


# Conditional on surviving the impact. A foot swept out from underneath
# a kicking bot can drop it even with both head and core in perfect shape.
static func topple(zone: int, balance: float, force: float, strain: float, hp: float) -> float:
	var buckle = (1. - smoothstep(.08, .21, balance)) * smoothstep(.06, .48, force)
	var unstable = 1. - smoothstep(.1, .74, balance)
	var risk = .048 + .155 * unstable + .13 * strain + .077 * (1. - hp / CAPACITY)
	return minf(1., TOPPLE[zone] * maxf(buckle, force * risk))


# Zones 0–2 are sacrificial plates over a solid chassis. A detached arm
# carries its glove with it, even if the glove's own mount was undamaged.
static func attached(broken, zone: int, side: int) -> bool:
	return zone < 3 or (broken[zone] != side and (zone != 4 or broken[3] != side))


# Keep the lost weight and loose part in the same mass units. A glove
# already on the mat cannot leave a second time with its parent arm.
static func loose_mass(kit, zone: int, with_glove: bool) -> float:
	var masses = preload("res://spec.gd").MASS
	var kg = float(masses[zone][kit[zone]])
	if zone == 3 and with_glove:
		kg += masses[4][kit[4]]
	return kg * .5 if zone >= 3 else kg


static func condition(b, zone, side):
	if zone < 3:
		return b.parts[zone] / b.durability[zone]
	if !attached(b.broken, zone, side):
		return 0.
	return b.mounts[(zone - 3) * 2 + side]


static func wear_part(b, zone, side, damage, fails):
	if !attached(b.broken, zone, side):
		return 0.
	var limit = b.durability[zone]
	var value = condition(b, zone, side) * limit
	var left = 0. if fails else remaining(value, damage * LOCAL[zone], limit)
	if zone >= 3:
		# The six-slot equipment readout reports the weaker side. The
		# surviving link keeps its own wear, shape and material response.
		b.mounts[(zone - 3) * 2 + side] = left / limit
	b.parts[zone] = minf(b.parts[zone], left)
	if fails:
		if zone >= 3:
			b.mass -= loose_mass(b.kit, zone, b.broken[4] != side)
		b.broken[zone] = side
	return left
