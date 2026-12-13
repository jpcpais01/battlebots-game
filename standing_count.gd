extends RefCounted
# A count belongs to one particular fall. Keep its injury estimate fixed
# while transient impact strain and motor feedback decay on the mat.
const Integrity = preload("res://integrity.gd")
const LIMIT := 10
var target: int
var move: String
var zone: int
var critical: bool
var burden: float
var elapsed: float
var number := 0
var rising := false


func _init(index: int, bot, strike: String, slot: int, force: float, severe: bool):
	target = index
	move = strike
	zone = slot
	critical = severe
	elapsed = -bot.fall_span
	var fatigue = 1. - bot.hp / Integrity.CAPACITY
	var damage = 1. - minf(Integrity.condition(bot, 0, 0), Integrity.condition(bot, 2, 0))
	var legs = 1. - minf(bot.mounts[4], bot.mounts[5])
	burden = clampf(.33 * fatigue + .16 * damage + .14 * legs + .09 * (1. - bot.energy / 100.)
		+ .055 * mini(4, bot.knocks - 1) + force * (.10 + .18 * Integrity.VITAL[slot]), 0., 1.)


# Presentation only. Hold the tension until the bot has actually stood up.
func tension() -> float:
	return smoothstep(1., 9.5, elapsed) if number < LIMIT else 0.


func chance(beat: int) -> float:
	if beat < 1 or beat >= LIMIT:
		return 0.
	# Every second buys some recovery, with diminishing returns for a
	# badly hurt bot. Even a critical hit leaves a chance to beat nine.
	var reserve = 1. - burden
	var rally = smoothstep(1., 9., float(beat))
	if critical:
		return .007 + .050 * reserve + rally * (.046 + .18 * reserve)
	return .055 + .64 * reserve * reserve + rally * (.15 + .35 * reserve)


func advance(bot, dt: float, random: RandomNumberGenerator) -> bool:
	elapsed += dt
	if rising or number == LIMIT or elapsed + .000001 < number + 1.:
		return false
	number += 1
	if number < LIMIT:
		var roll = random.randf()
		var odds = chance(number)
		rising = roll < odds
		if !rising:
			# A near miss gets farther onto the bracing arm. Reuse this
			# beat's draw so sampling the motion never changes the result.
			var effort = 1. - (roll - odds) / (1. - odds)
			bot.fall.brace(bot, .055 + .174 * effort * effort)
	return true
