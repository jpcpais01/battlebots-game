extends Node3D
# One light batch and one vapor batch for every powered fighter in the ring.
# Rebuild from the current broadcast time, including on a backward seek.
const Z := Vector3.BACK
const Y := Vector3.UP
const SPARK := 0.
const WIRE := .2
const LIGHT := .4
const THROAT := .6
const WAKE := .8
const VENT := 1.
var radiant: MultiMesh
var air: MultiMesh
var view: Transform3D
var lit := 0
var gas := 0
var fine := true
var bots: Array
var wear
var light := Vector4.ZERO
var hue := Vector3.ZERO
var overflow := 0


func batch(shader: Shader, capacity: int, priority: int) -> MultiMesh:
	var node := MultiMeshInstance3D.new()
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.use_custom_data = true
	mm.mesh = QuadMesh.new()
	mm.instance_count = capacity
	mm.visible_instance_count = 0
	node.multimesh = mm
	node.custom_aabb = AABB(Vector3(-12, -3, -12), Vector3(24, 21, 24))
	var mat := ShaderMaterial.new()
	mat.shader = shader
	mat.set_shader_parameter("detail" if priority == 3 else "turbulence", preload("res://wear.png"))
	if priority == 1:
		mat.set_shader_parameter("plume_atlas", preload("res://vapor.png"))
	mat.render_priority = priority
	node.material_override = mat
	add_child(node)
	return mm


func setup(fighters: Array, damage, quality: bool):
	fine = quality
	bots = fighters
	wear = damage
	var count := fighters.size()
	# All four fighters can discharge coils in the very same frame. Include
	# both sets of feeds, receiver forks, sparks, trail and terminal glows.
	radiant = batch(preload("res://ignition.gdshader"), count * (208 if fine else 100), 3)
	air = batch(preload("res://vapor.gdshader"), count * (24 if fine else 16), 1)


func begin(camera: Transform3D):
	view = camera
	light = Vector4.ZERO
	hue = Vector3.ZERO
	lit = 0
	gas = 0


func finish():
	radiant.visible_instance_count = lit
	air.visible_instance_count = gas


func illuminate(pos: Vector3, tint: Color, strength: float):
	if strength <= light.w:
		return
	light = Vector4(pos.x, pos.y, pos.z, strength)
	hue = Vector3(tint.r, tint.g, tint.b)


func puff(pos: Vector3, diameter: float, tint: Color, seed1: float, age: float, aspect := 1.):
	if tint.a < .012:
		return
	if gas >= air.instance_count:
		overflow += 1
		return
	var angle := seed1 * 15. + age * cos(seed1 * 34.) * 2.4
	var billboard := (view.basis * Basis(Z, angle)).scaled_local(Vector3(diameter, diameter * aspect, 1.))
	air.set_instance_transform(gas, Transform3D(billboard, pos))
	air.set_instance_color(gas, tint)
	air.set_instance_custom_data(gas, Color(0., fposmod(seed1, 1.), fposmod(seed1 * 3.1, 1.), age))
	gas += 1


func quad(point: Vector3, frame: Basis, tint: Color, data: Color):
	if lit >= radiant.instance_count:
		overflow += 1
		return
	radiant.set_instance_transform(lit, Transform3D(frame, point))
	radiant.set_instance_color(lit, tint)
	radiant.set_instance_custom_data(lit, data)
	lit += 1


func glow(point: Vector3, diameter: float, tint: Color, strength: float, glint := 0.):
	if strength < .012:
		return
	var shape := Vector3(diameter * (1. + glint), diameter, 1.)
	quad(point, view.basis.scaled_local(shape), Color(tint, strength), Color(LIGHT, 0., 0., glint))


func line(start: Vector3, end: Vector3, width: float, tint: Color, strength: float,
		kind := SPARK, phase := 0., head := 0., tail := 0.):
	if strength < .012 or width < .001:
		return
	# Reap Kick sheds filings within centimeters of a planted sole.
	# Clip the segment itself. AR has no solid floor to hide the tail.
	if kind == SPARK and minf(start.y, end.y) < .012:
		if maxf(start.y, end.y) <= .012:
			return
		var cut := start.lerp(end, (.012 - start.y) / (end.y - start.y))
		if start.y < .012:
			start = cut
		else:
			end = cut
	var delta := start - end
	if delta.length_squared() < .000001:
		return
	var axis := delta.cross(view.origin - start).normalized()
	if axis.length_squared() < .1:
		axis = view.basis.x
	var basis := Basis(axis * width, delta, axis.cross(delta).normalized())
	quad((start + end) * .5, basis, Color(tint, strength), Color(kind, phase, head, tail))
