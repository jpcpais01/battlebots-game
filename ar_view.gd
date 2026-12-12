extends Node3D
# The simulation stays in its original units. Move only the spectator camera
# into the anchor's coordinate system, including during slow-motion replay.
enum State { BUSY, SCAN, SMALL, PREVIEW, LOCKED, LOST, ASSISTED, DARK, FAST, FEATURES, STEADY, FAR_PREVIEW, EXTENDED }
const FAR = 3
const WIDTHS = [45, 90, 300, 0] # footprint in cm, zero requests a local observer anchor
const LABELS = ["45 CM", "90 CM", "3 M", "FAR"]
const DISTANCES = [10, 15, 20, 25, 30, 35, 40, 50, 60, 75, 100]
const HEIGHTS = [2, 3, 4, 5, 6, 7, 8]
const AIM_Y = .62
var ground_range = 0.
var distance_index = 3
var height_index = 2
var far_target = Transform3D.IDENTITY
var size_index = 0
var coverage = 0
var state = State.BUSY
var place = false
var started = false
var bridge
var external: ExternalTexture
var screen: MeshInstance3D
var illumination = preload("res://ar_illumination.gd").new()
var waiting = 0.
var scanning = 0.
var top_left = Vector2.INF
var top_right = Vector2.INF
var bottom_left = Vector2.INF

const MESSAGE = {
	-1: "AR needs a compatible Android phone.",
	-2: "Allow camera access in Android settings, then retry.",
	-3: "Install or update Google Play Services for AR.",
	-4: "Camera unavailable. Close other camera apps and retry.",
	-5: "Anchor lost. Continue this fight in the arena.",
	State.BUSY: "Opening camera…",
	State.SCAN: "Aim down and move slowly side to side.",
	State.DARK: "More light needed. Try a brighter spot.",
	State.FAST: "Slow down so the camera can track the surface.",
	State.FEATURES: "Try a patterned placemat or textured ground.",
	State.STEADY: "Hold still for a moment to check the surface.",
	State.SMALL: "Aim farther inside the surface, away from edges.",
	State.PREVIEW: "Surface found. Check the marked area is clear.",
	State.LOST: "Fight paused. Point back at the original surface."
}


func needs_confirmation():
	return state == State.ASSISTED or state == State.EXTENDED


func ready_to_place():
	return state == State.PREVIEW or needs_confirmation() or state == State.FAR_PREVIEW


func needs_distance(cam, bots):
	if !ready_to_place():
		return false
	var view = cam.get_viewport().get_visible_rect()
	var safe = view.grow_individual(-.035 * view.size.x, -.115 * view.size.y,
			-.035 * view.size.x, -.135 * view.size.y)
	for bot in bots:
		var head = bot.head.global_position
		if cam.is_position_behind(head) or !safe.has_point(cam.unproject_position(head)):
			return true
	return false


func guidance():
	if size_index == FAR:
		match state:
			State.FAR_PREVIEW:
				return "Aim at distant ground. Estimate distance and bot height."
			State.SCAN, State.FEATURES:
				return "Pan slowly near a well-lit edge to start tracking."
			State.LOST:
				return "Fight paused. Point back toward the original view."
	if state == State.EXTENDED:
		return "About %.1f m away. Check the ground stays level." % ground_range
	if state == State.ASSISTED:
		return "Check for %s of clear space. Amber is unverified." % LABELS[size_index].to_lower()
	if state == State.SCAN and scanning >= 4.:
		if size_index == 2:
			return "Scan near your feet, then tilt up to aim."
		return "Scan nearby ground or a patterned tabletop."
	if state == State.SCAN and size_index == 2:
		return "Scan nearby ground. Move slowly side to side."
	return MESSAGE.get(state, "Finding a surface…")


func open(full = true):
	if !Engine.has_singleton("BattleAR"):
		state = -1
		return
	bridge = Engine.get_singleton("BattleAR")
	external = ExternalTexture.new()
	external.size = Vector2(get_window().size)
	make_screen(external)
	bridge.begin(full)


func make_screen(feed: Texture2D):
	# Android only. Let ARCore write directly to the GLES external texture.
	var material = ShaderMaterial.new()
	material.shader = preload("res://passthrough.gdshader")
	material.set_shader_parameter("camera_feed", feed)
	material.render_priority = -127
	screen = MeshInstance3D.new()
	screen.mesh = QuadMesh.new()
	screen.mesh.size = Vector2(2, 2)
	screen.material_override = material
	screen.ignore_occlusion_culling = true
	screen.extra_cull_margin = 4096.
	screen.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	screen.visible = false
	add_child(screen)


func close():
	if bridge:
		bridge.end()
		bridge = null
	visible = false
	illumination.clear()


func _exit_tree():
	close()


func poll(cam, dt):
	if !bridge or state < 0:
		return
	var size = get_window().size
	var data = bridge.sample(external.get_external_texture_id(), size.x, size.y, WIDTHS[size_index], place)
	place = false
	if data == null or data.size() != 50:
		state = -4
		close()
		return
	apply_frame(cam, data, size, dt)
	if state < 0:
		close()


func apply_frame(cam, data, size, dt):
	state = int(data[0])
	waiting = waiting + dt if state == State.BUSY else 0.
	scanning = scanning + dt if state == State.SCAN else 0.
	if waiting > 20.:
		state = -4
	if screen:
		screen.visible = state > State.BUSY
		var a = Vector2(data[1], data[2])
		var b = Vector2(data[3], data[4])
		var c = Vector2(data[5], data[6])
		if screen.visible and (a != top_left or b != top_right or c != bottom_left):
			top_left = a
			top_right = b
			bottom_left = c
			screen.material_override.set_shader_parameter("corner", a)
			screen.material_override.set_shader_parameter("across", b - a)
			screen.material_override.set_shader_parameter("down", c - a)
	if !ready_to_place() and state != State.LOCKED:
		return
	coverage = int(data[29]) | (int(data[30]) << 16)
	var distant = size_index == FAR
	# A standing chassis is roughly 2.4 game units tall. Scale both together
	# so mixed builds retain their relative height, reach and movement.
	var units = 2.4 / HEIGHTS[height_index] if distant else 900. / WIDTHS[size_index]
	var near_clip = (.1 if distant else .02) * units
	var half_height = near_clip / data[7]
	var offset = Vector2(data[8] * float(size.x) / size.y, data[9]) * half_height
	cam.set_frustum(2. * half_height, offset, near_clip, (160. if distant else 60.) * units)
	var basis1 = Basis(Vector3(data[13], data[14], data[15]), Vector3(data[17], data[18], data[19]),
			Vector3(data[21], data[22], data[23]))
	var eye = Transform3D(basis1, Vector3(data[25], data[26], data[27]))
	if state == State.EXTENDED:
		ground_range = Vector2(eye.origin.x, eye.origin.z).length()
	if distant:
		if state == State.FAR_PREVIEW:
			# Invert the off-centre frustum at the reticle. Only the preview
			# follows the phone. Keep the last displayed target on confirmation.
			var aim = offset + Vector2(0, (1. - 2. * AIM_Y) * half_height)
			var ray = (basis1 * Vector3(aim.x, aim.y, -near_clip)).normalized()
			var flat = Vector3(ray.x, 0, ray.z)
			if flat.length_squared() < .001:
				flat = Vector3.UP.cross(basis1.x)
			far_target = Transform3D(Basis.looking_at(flat.normalized(), Vector3.UP),
					eye.origin + ray * DISTANCES[distance_index])
		eye = far_target.inverse() * eye
	eye.origin *= units
	cam.transform = eye
	illumination.update(cam, data, far_target.basis.inverse() if distant else Basis.IDENTITY,
			dt, bridge if state == State.LOCKED else null)
