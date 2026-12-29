extends MeshInstance3D
# One small, isolated depth-tested pass for the entire light. Share the
# displayed vertex buffers, including moving panels and loose assemblies.
# Only transforms and changed dent materials cross into the light's world.
const SIDE = 384
const DENTS = [&"dent", &"axis_grade", &"shear", &"prior_dent", &"prior_axis",
	&"prior_shear", &"deep_dent", &"deep_axis", &"deep_shear", &"scar_modes"]
var mask = SubViewport.new()
var stage = Node3D.new()
var plain = ShaderMaterial.new()
var copies: Array[MeshInstance3D] = []
var finishes: Array[Material] = []
var used := 0
var bounds: AABB
var projection: Basis
var dirty := false


func _init():
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mesh = QuadMesh.new()
	material_override = ShaderMaterial.new()
	material_override.shader = preload("res://ar_shadow.gdshader")
	material_override.render_priority = -9
	plain.shader = preload("res://shadow_mask.gdshader")
	mask.size = Vector2i(SIDE, SIDE)
	mask.own_world_3d = true
	mask.transparent_bg = true
	mask.render_target_update_mode = SubViewport.UPDATE_DISABLED
	mask.gui_disable_input = true
	mask.msaa_3d = Viewport.MSAA_2X
	add_child(mask)
	var light = Camera3D.new()
	light.set_orthogonal(2., .1, 16.)
	light.position.z = 4.
	mask.add_child(light)
	mask.add_child(stage)
	material_override.set_shader_parameter("silhouette", mask.get_texture())


# Damage and replay swap whole materials. The three stored dents are
# immutable within each one, so ordinary frames need no uniform copies.
func caster_material(source: Material) -> ShaderMaterial:
	if source is ShaderMaterial:
		if source.has_meta(&"harness"):
			return plain.duplicate()
		var dent = source.get_shader_parameter(&"dent")
		if dent != null and dent.w > 0.:
			var worn = ShaderMaterial.new()
			worn.shader = plain.shader
			for key in DENTS:
				var value = source.get_shader_parameter(key)
				if value != null:
					worn.set_shader_parameter(key, value)
			return worn
	return plain


func include_mesh(part: MeshInstance3D):
	if !part.is_visible_in_tree() or !part.mesh:
		return
	if used == copies.size():
		var item = MeshInstance3D.new()
		item.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		item.material_override = plain
		stage.add_child(item)
		copies.append(item)
		finishes.append(null)
	var copy = copies[used]
	if part.mesh != copy.mesh:
		copy.mesh = part.mesh
		dirty = true
	if finishes[used] != part.material_override:
		finishes[used] = part.material_override
		copy.material_override = caster_material(part.material_override)
		dirty = true
	if part.has_meta(&"base") and part.material_override.has_meta(&"harness"):
		var flex = part.material_override.get_shader_parameter(&"leads")
		if copy.material_override.get_shader_parameter(&"leads") != flex:
			copy.material_override.set_shader_parameter(&"leads", flex)
			dirty = true
	copy.visible = true
	var pose = part.global_transform
	if copy.transform != pose:
		copy.transform = pose
		dirty = true
	var box = Transform3D(projection * pose.basis, projection * pose.origin) * part.get_aabb()
	bounds = box if used == 0 else bounds.merge(box)
	used += 1


func include_rig(rig: Node3D):
	if rig and rig.visible:
		var parts = rig.shadow_parts() if rig.has_method("shadow_parts") else rig.find_children("*", "MeshInstance3D", true, false)
		for part in parts:
			include_mesh(part)


func project(actors, referee, carrier, debris, axis: Vector3, softness: float, power: float, room: bool):
	# View from the floor towards the source. Depth retains the lowest
	# blocker along a ray, keeping the penumbra tight under planted feet.
	projection = Basis(Vector3.RIGHT, Vector3(axis.x, -axis.z, -1.), Vector3.DOWN)
	var previous = used
	dirty = !visible
	used = 0
	for bot in actors:
		include_rig(bot)
	include_rig(referee)
	if carrier:
		include_mesh(carrier)
	for item in debris:
		include_rig(item.node)
	for i in range(used, previous):
		copies[i].visible = false
		copies[i].mesh = null
		finishes[i] = null
		copies[i].material_override = plain
	visible = used > 0
	if !visible:
		return
	# Fit the complete silhouette, with room for the widest filter tap.
	# Quantize the texel pitch and snap the center to the floor grid so
	# another fighter's motion cannot crawl across a stationary tread.
	var margin = .06 + minf(.28, maxf(0., -bounds.position.z) * softness)
	var extent = Vector2(bounds.size.x, bounds.size.y) + Vector2.ONE * (margin * 2.)
	var span = (extent * 4.).ceil() * .25
	var center = Vector2(bounds.get_center().x, bounds.get_center().y).snapped(span / SIDE)
	var zoom = Vector3(2. / span.x, 2. / span.y, 1.)
	var view = Transform3D(projection.scaled(zoom), -Vector3(center.x, center.y, 0.) * zoom)
	# A paused match can still move in the AR camera. Reuse its mask
	# while the light direction and the actual scene remain unchanged.
	if dirty or used != previous or view != stage.transform:
		stage.transform = view
		mask.render_target_update_mode = SubViewport.UPDATE_ONCE
	global_transform = Transform3D(Basis(Vector3.RIGHT * span.x, Vector3.FORWARD * span.y, Vector3.UP),
		Vector3(center.x, .009, -center.y))
	material_override.set_shader_parameter("density", power)
	material_override.set_shader_parameter("ar", room)
	material_override.set_shader_parameter("softness", softness)
	material_override.set_shader_parameter("inverse_span", Vector2.ONE / span)
