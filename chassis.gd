extends Node3D
const Forge = preload("res://forge.gd")
const Spec = preload("res://spec.gd")
const Workshop = preload("res://workshop.gd")
const Rig = preload("res://rig.gd")
var paint
var fine: bool
var parts
var stats
var chest
var head
var hips
var core
var actuator
var limbs = []
var shields = []
var knuckles = []
var fingers
var shafts = []
var panels = {}


func node(parent):
	var n = Node3D.new()
	parent.add_child(n)
	return n


func build(spec, ink, detailed := true):
	fine = detailed
	parts = spec.duplicate()
	paint = Spec.paints[ink]
	stats = Spec.stats(parts)
	scale = Vector3.ONE * stats[5] / 192.
	hips = node(self)
	core = node(hips)
	chest = node(hips)
	head = node(chest)
	var w = Workshop.new(parts, paint, detailed)
	w.pelvis(hips)
	w.core(core)
	actuator = w.actuator
	shields = [w.head(head), w.chest(chest)]
	panels = w.moving
	for s in [-1, 1]:
		var pieces = []
		for j in 6:
			pieces.append(node(self))
		limbs.append(pieces)
		for j in 4:
			w.strut(pieces[[0, 1, 3, 4][j]], j, s)
		knuckles.append(w.glove(pieces[2], s))
		w.boot(pieces[5], s)
		var piston = Forge.new(-1, detailed)
		for q in [-1, 1]:
			piston.rod(Vector3(.052 * q, 0, 0), Vector3(.052 * q, 0, 1), .03, "a4b7c8", 8)
		shafts.append(piston.finish(pieces[2]))
	pose({}, 0.)
	return self


func link(obj, begin, end):
	var y = (begin - end).normalized()
	var x = Vector3.RIGHT.slide(y).normalized()
	if x.length_squared() < .2:
		x = Vector3.UP.slide(y).normalized()
	obj.transform = Transform3D(
		Basis(x, y, x.cross(y)).scaled_local(Vector3(1, begin.distance_to(end) / .5, 1)), begin
	)


func pose(state, time):
	var a = state if state.has("hip") else Rig.solve(parts, state, time)
	hips.transform = a.hip
	chest.transform = a.chest
	head.transform = a.head
	core.rotation = Vector3(0, a.twist, a.lean)
	# The helmet and cuirass are independently swappable. Extra mechanisms
	# inherit their own armor mesh's visibility when a plate is torn off.
	if panels.has(3):
		panels[3][0].rotation.z = time * .56 + a.charge * .45
	match parts[1]:
		0:
			panels[0][0].rotation.z = -time * 3.1 - a.charge
		1:
			# Fold the vanes clear of the deck as the spine rolls back.
			# The pose drives this even during replay and evacuation.
			var fold = 1. - smoothstep(.25, .75, a.hip.basis.y.y)
			for panel in panels[1]:
				var sweep = .077 * sin(time * 2.6) + a.charge * .24
				panel.rotation.z = -signf(panel.position.x) * sweep * (1. - fold)
				var lift = .062 * sin(time * 2.6 + .5) - .18 * a.charge
				panel.rotation.x = lerpf(lift, .58, fold)
		2:
			var retract = 1. - smoothstep(.25, .75, a.hip.basis.y.y)
			panels[2][0].position.y = .21 + .009 * sin(time * 1.6) + a.brace * .087
			panels[2][0].position.z = -.307 + .071 * retract
	match parts[2]:
		0:
			actuator.rotation.z = time * 2.7 + 1.3 * a.charge
		1:
			actuator.position.y = .247 + .071 * sin(time * 5.2)
		2:
			actuator.position.y = .252 - .059 * a.charge + .011 * sin(time * 3.1)
		3:
			actuator.rotation = Vector3(.39 * sin(time * 2.1), time * 2.46, time * 1.7)
	for j in 2:
		var k = j * 8
		var m = limbs[j]
		link(m[0], a[k], a[k + 1])
		link(m[1], a[k + 1], a[k + 2])
		m[2].position = a[k + 2]
		m[2].rotation = a[k + 3]
		link(m[3], a[k + 4], a[k + 5])
		link(m[4], a[k + 5], a[k + 6])
		m[5].position = a[k + 6]
		m[5].rotation = a[k + 7]
		var ram = a.ram if a.side == 2 * j - 1 else 0.
		knuckles[j].position.z = ram
		shafts[j].visible = ram > .001
		if ram > .001:
			shafts[j].scale.z = ram + .049


func damage(values, broken):
	for i in 2:
		shields[i].visible = values[i] > 0.
	for j in 2:
		var m = limbs[j]
		m[0].visible = broken[3] != j
		m[1].visible = m[0].visible
		m[2].visible = broken[4] != j and m[0].visible
		m[4].visible = broken[5] != j
		m[5].visible = m[4].visible


func salute_side():
	if limbs[1][2].visible or !limbs[0][0].visible:
		return 1
	return 0


func salute(extension: float, t: float):
	# A service fork telescopes out of the knuckle housing. The wrist
	# keeps the solved bearing throughout, even on an amputated cuff.
	var j = salute_side()
	var hand = limbs[j][2]
	if !fingers:
		var f = Forge.new(-1, fine)
		f.rod(Vector3.ZERO, Vector3.UP * .135, .068, "364865", 10, false, .049)
		for s in [-1, 1]:
			var joint = Vector3(s * .109, .268, 0)
			var tip = Vector3(s * .176, .42, 0)
			f.rod(Vector3(0, .092, 0), joint, .042, "e6f4ff", 8)
			f.rod(joint, tip, .035, "31edff", 8, true)
			f.rod(tip, tip + Vector3(s * .009, .021, 0), .035, "e6f4ff", 8, true, .021)
		fingers = f.finish(self)
	# Roll the gesture slightly without twisting the forearm. The support
	# root is still posed when the glove has been detached.
	fingers.position = hand.position
	if hand.visible:
		fingers.position += hand.basis.z * .134
	var side = 2 * j - 1
	var wave = .103 * sin(t * 7.4) * extension
	fingers.basis = (Basis(Vector3.UP, side * 1.23) * Basis(Vector3.BACK, wave)).scaled_local(
		Vector3(lerpf(.18, 1., extension), maxf(.001, extension), 1.)
	)
