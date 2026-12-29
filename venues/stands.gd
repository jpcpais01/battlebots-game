extends MeshInstance3D
# Photograph the seating bowl from exactly the broadcast lens. Isolating
# it lets the light from the distant signs spread behind a glove without
# ever softening the glove, wire fence, arena floor or the fight HUD.
var bowl := SubViewport.new()
var lens := Camera3D.new()
var full: bool
var sections: Array[Node3D] = []


func _init(detailed: bool):
	full = detailed
	mesh = QuadMesh.new()
	mesh.size = Vector2(2., 2.)
	custom_aabb = AABB(Vector3(-32., -16., -32.), Vector3(64., 48., 64.))
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	bowl.own_world_3d = true
	bowl.render_target_update_mode = SubViewport.UPDATE_DISABLED
	bowl.gui_disable_input = true
	bowl.size = Vector2i(16, 9)
	add_child(bowl)
	bowl.add_child(lens)
	lens.current = true
	var coating := ShaderMaterial.new()
	coating.shader = preload("res://venues/stands.gdshader")
	coating.set_shader_parameter(&"seats", bowl.get_texture())
	coating.set_shader_parameter(&"fine", full)
	material_override = coating
	visibility_changed.connect(sync)


func sync():
	# Don't keep rendering an identical plate while the match is paused,
	# in the result overlay or when an AR view is active.
	bowl.render_target_update_mode = SubViewport.UPDATE_ONCE if is_visible_in_tree() else SubViewport.UPDATE_DISABLED


func section() -> Node3D:
	var group := Node3D.new()
	bowl.add_child(group)
	sections.append(group)
	return group


func expose(cam: Camera3D, focus_distance: float):
	if !is_visible_in_tree() or !cam.is_inside_tree():
		return
	# A fixed optical plate per quality setting. Preserve the true phone
	# aspect ratio on ultrawide displays and after a size change.
	var pixels := cam.get_viewport().get_texture().get_size()
	var resolution := Vector2i((pixels * (.76 if full else .56)).round()).max(Vector2i(2, 2))
	if bowl.size != resolution:
		bowl.size = resolution
	lens.keep_aspect = cam.keep_aspect
	lens.set_perspective(cam.fov, cam.near, cam.far)
	lens.transform = cam.global_transform
	# Use subject distance. Trucking past centre with the fighters should
	# never pump focus just because the camera approaches the cage wall.
	material_override.set_shader_parameter(&"defocus", clampf(6.6 / maxf(2.6, focus_distance), .79, 1.42))
	bowl.render_target_update_mode = SubViewport.UPDATE_ONCE
