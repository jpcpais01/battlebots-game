extends Node3D
const Forge = preload("res://forge.gd")
const Spec = preload("res://spec.gd")
const Workshop = preload("res://workshop.gd")
const Rig = preload("res://rig.gd")
const SkinBook = preload("res://skin_book.gd")
var paint
var base_paint
var crest
var skin_id := 0
var finish_material: ShaderMaterial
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
var shafts = []
var panels = {}


func node(parent):
	var n = Node3D.new()
	parent.add_child(n)
	return n


func build(spec, ink, detailed := true):
	fine = detailed
	parts = spec.duplicate()
	base_paint = Spec.paints[ink]
	paint = base_paint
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
	finish_material = Forge.alloy
	pose({}, 0.)
	return self


# Hierarchy searches allocate a new array and walk every attachment.
# Only a new skin or a torn plate changes a combat rig's mesh list.
var caster_parts := []


func shadow_parts():
	if caster_parts.is_empty():
		caster_parts = find_children("*", "MeshInstance3D", true, false)
	return caster_parts


# One material per wrapped bot, shared by every armored assembly. On
# mobile GLES this avoids allocating an instance-uniform slot for every
# moving panel, including unwrapped opponents and detached parts.
func apply_skin(id: int):
	if id == skin_id:
		return
	caster_parts.clear()
	if crest:
		crest.free()
		crest = null
	skin_id = id
	paint = base_paint if !id else SkinBook.INKS[id]
	var material = finish_material
	if id:
		if material == Forge.alloy:
			material = Forge.alloy.duplicate()
		material.set_shader_parameter("wrap_tile", SkinBook.coating(id))
		var ink = Color(paint)
		material.set_shader_parameter("wrap_light", Vector3(ink.r, ink.g, ink.b))
		crest = preload("res://skin_crown.gd").build(shields[0], id, paint, material)
	else:
		material = Forge.alloy
	replace_finish(material)


func replace_finish(material):
	if material == finish_material:
		return
	for mesh in find_children("*", "MeshInstance3D", true, false):
		if mesh.material_override == finish_material:
			mesh.material_override = material
	finish_material = material


static func link_frame(begin: Vector3, end: Vector3, axis: Vector3) -> Transform3D:
	var y = (begin - end).normalized()
	var x = axis.slide(y).normalized()
	if x.length_squared() < .2:
		x = Vector3.UP.slide(y).normalized()
	return Transform3D(
		Basis(x, y, x.cross(y)).scaled_local(Vector3(1, begin.distance_to(end) / .5, 1)), begin
	)


func link(obj, begin, end, axis = Vector3.RIGHT):
	obj.transform = link_frame(begin, end, axis)


# Sample a single rigid mount directly from a simulation pose. Vents
# and swinging leads can integrate on the combat clock even when the
# displayed skeleton is paused, interpolated or showing a replay.
func mount_frame(parent: Node3D, a: Dictionary, side: int) -> Transform3D:
	if parent == hips:
		return a.hip
	if parent == core:
		return a.hip * Transform3D(Basis.from_euler(Vector3(0, a.twist, a.lean)), Vector3.ZERO)
	if parent == chest:
		return a.hip * a.chest
	if parent == head:
		return a.hip * a.chest * a.head
	var index: int = limbs[side].find(parent)
	assert(index != -1)
	var k := 8 * side + index + int(index >= 3)
	if index == 2 or index == 5:
		return Transform3D(Basis.from_euler(a[k + 1]), a[k])
	var roll := 16 + 4 * side + index - int(index >= 3)
	return link_frame(a[k], a[k + 1], a.get(roll, Vector3.RIGHT))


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
		Spec.SABLE:
			for i in 2:
				panels[5][i].rotation.z = (2*i-1)*(.04+.15*a.brace+.099*a.charge)
		Spec.RELAY:
			for ring in panels[6]:
				ring.rotation.z = time * 1.6 + a.charge * 1.84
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
		Spec.SABLE, Spec.RELAY:
			actuator.rotation.z = (-2.21 if parts[2]==Spec.SABLE else 3.35)*time + a.charge * 1.7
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
		var roll = 16 + 4 * j
		link(m[0], a[k], a[k + 1], a.get(roll + 0, Vector3.RIGHT))
		link(m[1], a[k + 1], a[k + 2], a.get(roll + 1, Vector3.RIGHT))
		m[2].position = a[k + 2]
		m[2].rotation = a[k + 3]
		link(m[3], a[k + 4], a[k + 5], a.get(roll + 2, Vector3.RIGHT))
		link(m[4], a[k + 5], a[k + 6], a.get(roll + 3, Vector3.RIGHT))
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
		m[3].visible = broken[5] != j
		m[4].visible = m[3].visible
		m[5].visible = m[4].visible


func salute_side():
	if limbs[1][2].visible or !limbs[0][0].visible:
		return 1
	return 0
