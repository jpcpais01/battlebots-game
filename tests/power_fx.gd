extends SceneTree
# Exercise all 13 drives against a real articulated receiver. Seek in
# reverse, then replay each contact at a different density of time samples.
const Bout = preload("res://bout.gd")
const Spec = Bout.Spec
const Drive = preload("res://drive_fx.gd")
const Chassis = preload("res://chassis.gd")
const Damage = preload("res://damage.gd")
const DT := 1. / 60.
const CAMERA := Transform3D(Basis.IDENTITY, Vector3(0., 1.53, 5.))
var hits := 0
var peak := Vector2i.ZERO


class Inspector extends "res://ignition.gd":
	var fingerprint: Array = []

	func quad(point: Vector3, frame: Basis, tint: Color, data: Color):
		assert(point.is_finite() and frame.is_finite())
		assert(data.r >= 0. and data.r <= 1.)
		if data.r == SPARK:
			assert(point.y - absf(frame.y.y) * .5 >= .01)
		fingerprint.append([point, frame, tint, data])
		super.quad(point, frame, tint, data)

	func puff(pos: Vector3, diameter: float, tint: Color, seed1: float, age: float, aspect := 1.):
		assert(pos.is_finite() and diameter > 0.)
		fingerprint.append([pos, diameter, tint, seed1, age, aspect])
		super.puff(pos, diameter, tint, seed1, age, aspect)


func _initialize():
	run.call_deferred()


func apply(bots, key):
	for i in 2:
		bots[i].position = key[i][0]
		bots[i].rotation.y = key[i][1]
		bots[i].pose(key[i][2], key[i][5])


func snapshot(fx, stage, journal, index, fraction):
	var key = journal[index]
	var clock = key[0][0][5] + fraction * DT
	apply(stage.bots, key[0])
	fx.seek(key[1], journal[mini(journal.size()-1, index+1)][1], fraction)
	stage.begin(CAMERA)
	stage.fingerprint.clear()
	# Consume both corners' budgets at once, as in a simultaneous hit.
	for j in 2:
		fx.render(stage.bots[0], key[0][0][2], clock, CAMERA.origin)
	stage.finish()
	assert(stage.overflow == 0)
	assert(stage.lit == stage.radiant.visible_instance_count)
	assert(stage.gas == stage.air.visible_instance_count)
	assert(stage.light.is_finite() and stage.hue.is_finite())
	peak = peak.max(Vector2i(stage.lit, stage.gas))
	return hash([stage.fingerprint, stage.light, stage.hue])


func trial(kind, side, fine):
	var owner = Spec.FX_OWNER[kind]
	var item = 4 if kind in Spec.HAND_FX else 5
	var kit = [0, 0, 0, 0, 0, 0]
	kit[item] = owner
	var kits = [kit, [5, 5, 5, 5, 5, 5]]
	var move: String = Spec.models[item][owner]
	var sim = Bout.new(kits, 9)
	var stage = Inspector.new()
	root.add_child(stage)
	var rigs = []
	for i in 2:
		var bot = Chassis.new().build(kits[i], i, fine)
		stage.add_child(bot)
		rigs.append(bot)
		var a = sim.fighters[i]
		a.pos.x = 1.83 * (i-.5)
		a.feet.clear()
		sim.transition(a, "Hold", 4.)
	stage.setup(rigs, Damage.new(), fine)
	var fx = Drive.new(kind == Spec.FLARE_FX, fine)
	stage.add_child(fx)
	fx.stage = stage
	var journal = []
	var marks = {}
	var scored = false
	var charged = false
	var discharged = false
	for tick in 96:
		if tick == 6:
			sim.attack(0, move)
			sim.fighters[0].side = side
		sim.tick(DT)
		var key = sim.frame()
		for e in sim.events:
			if e[0] != "hit" or e[1] != 0 or e[7] != kind:
				continue
			apply(rigs, key)
			var plate = stage.wear.attachment(rigs[1], e[10])
			fx.shock(e[6], -e[11], Spec.fx[owner], sim.clock, kind)
			fx.strike(e, 1, plate.to_local(e[6]), false)
			assert(!scored)
			scored = true
			hits += 1
		journal.append([key, fx.record(key[0], rigs[0].scale.y)])
	for tick in journal.size():
		marks[tick] = snapshot(fx, stage, journal, tick, 0.)
		if fx.sample and fx.sample[0] >= 0 and stage.lit > 0:
			charged = true
		if fx.sample and fx.sample[2] and stage.lit > 0 and stage.gas > 0:
			discharged = true
	assert(charged and (!scored or discharged), move)
	for tick in range(journal.size()-1, -1, -2):
		snapshot(fx, stage, journal, tick, .5)
		assert(marks[tick] == snapshot(fx, stage, journal, tick, 0.))
	snapshot(fx, stage, journal, 0, 0.)
	assert(stage.lit == 0 and stage.gas == 0 and stage.light.w == 0.)
	assert(!fx.halo.visible)
	stage.free()


func run():
	for fine in [false, true]:
		peak = Vector2i.ZERO
		for kind in Spec.FX_OWNER.size():
			for side in [-1, 1]:
				trial(kind, side, fine)
		print("Fine ", fine, " peak concurrent lit and gas ", peak)
	assert(hits >= 48)
	print("PASS ", hits, " drive hits, both limbs, doubled emissions, seek and idle reset")
	quit()
