extends Node3D
# The simulation stays in its original units. Move only the spectator camera
# into the anchor's coordinate system, including during slow-motion replay.
enum State { BUSY, SCAN, SMALL, PREVIEW, LOCKED, LOST, ASSISTED, DARK, FAST, FEATURES, STEADY, FAR_PREVIEW, EXTENDED }
const FAR = 3
const LABELS = ["MINI", "TABLE", "FLOOR", "FAR"]
# Height of a 2.4-unit reference bot. A 9-unit circle encloses the fight.
const LOCAL_CM = [8, 12, 16, 20, 24, 30, 40, 50, 60, 80, 100, 125, 150, 175, 200, 250, 300, 400, 500, 600, 700, 800]
const PRESETS = [12, 24, 80]
var local_index = LOCAL_CM.find(PRESETS[0])
const DISTANCES = [10, 15, 20, 25, 30, 35, 40, 50, 60, 75, 100]
const HEIGHTS = [2, 3, 4, 5, 6, 7, 8]
const AIM_Y = .62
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
var matching = false
var previous_light = Vector3.ZERO
var stroke = Vector3.INF
var tip = Vector3.INF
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
	State.LOST: "Fight paused. Point back at the original surface."
}


func diameter_cm():
	if size_index == FAR:
		return 0
	return roundi(LOCAL_CM[local_index] * 9. / 2.4)


static func length_label(cm: int):
	if cm < 100:
		return "%d CM" % cm
	return String.num(cm * .01, 2) + " M"


func adjust(control, value):
	if started:
		return
	if control == "size" and value >= 0 and value <= FAR:
		size_index = value
		if value != FAR:
			local_index = LOCAL_CM.find(PRESETS[value])
	elif control == "height":
		if size_index == FAR:
			height_index = clampi(height_index + value, 0, HEIGHTS.size() - 1)
		else:
			local_index = clampi(local_index + value, 0, LOCAL_CM.size() - 1)
	elif control == "distance" and size_index == FAR:
		distance_index = clampi(distance_index + value, 0, DISTANCES.size() - 1)
	else:
		return
	# Never confirm an old preview or its coverage after changing scale.
	place = false
	scanning = 0.
	coverage = 0
	state = State.SCAN


func needs_confirmation():
	return state == State.ASSISTED or state == State.EXTENDED


func ready_to_place():
	return state == State.PREVIEW or needs_confirmation() or state == State.FAR_PREVIEW


func guidance():
	if ready_to_place():
		return ""
	if size_index == FAR:
		match state:
			State.SCAN, State.FEATURES:
				return "Pan slowly near a well-lit edge to start tracking."
			State.LOST:
				return "Fight paused. Point back toward the original view."
	if state == State.SCAN and scanning >= 4.:
		if diameter_cm() >= 300:
			return "Scan near your feet, then tilt up to aim."
		return "Scan nearby ground or a patterned tabletop."
	if state == State.SCAN and diameter_cm() >= 300:
		return "Scan nearby ground. Move slowly side to side."
	return MESSAGE.get(state, "Finding a surface…")


# Unproject against the tracked floor, including the phone's off-axis
# frustum. Keeping the first point in world space allows hand movement.
func floor_point(cam, at):
	var ndc = at / cam.get_viewport().get_visible_rect().size * 2. - Vector2.ONE
	var ray = cam.get_camera_projection().inverse() * Vector4(ndc.x, -ndc.y, 0., 1.)
	var axis = cam.global_basis * Vector3(ray.x,ray.y,ray.z).normalized()
	if axis.y >= -.015 or cam.global_position.y <= 0.:
		return Vector3.INF
	return cam.global_position - axis * (cam.global_position.y / axis.y)


func match_shadow(cam, at, begin):
	var p = floor_point(cam, at)
	if begin:
		stroke = p
		tip = Vector3.INF
	elif stroke.is_finite() and p.is_finite():
		var length = (p - stroke).limit_length(6.)
		if length.length_squared() > .015:
			tip = stroke + length
			illumination.override_light = (Vector3.UP * 2.4 - length).normalized()


func open(mode = illumination.Mode.FULL):
	illumination.mode = mode
	if !Engine.has_singleton("BattleAR"):
		state = -1
		return
	bridge = Engine.get_singleton("BattleAR")
	external = ExternalTexture.new()
	external.size = Vector2(get_window().size)
	make_screen(external)
	bridge.begin(mode != illumination.Mode.SOFT)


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
	var data = bridge.sample(external.get_external_texture_id(), size.x, size.y, diameter_cm(), place)
	place = false
	if data == null or data.size() != 50:
		state = -4
		close()
		return
	apply_frame(cam, data, size, dt)
	if state < 0:
		close()


func apply_frame(cam, data, size, dt):
	# A missing or invalid pose is a tracking hold, never a camera jump.
	if data.size() < 31 or !is_finite(data[0]) or size.x <= 0 or size.y <= 0:
		state = State.LOST if started else State.SCAN
		place = false
		coverage = 0
		return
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
	var basis1 = Basis(Vector3(data[13], data[14], data[15]), Vector3(data[17], data[18], data[19]),
			Vector3(data[21], data[22], data[23]))
	var eye = Transform3D(basis1, Vector3(data[25], data[26], data[27]))
	if !eye.is_finite() or absf(basis1.determinant() - 1.) > .05 or !is_finite(data[7]) or data[7] <= .01 or !Vector2(data[8], data[9]).is_finite():
		state = State.LOST if started else State.SCAN
		place = false
		coverage = 0
		return
	coverage = int(data[29]) | (int(data[30]) << 16)
	var distant = size_index == FAR
	# A standing chassis is roughly 2.4 game units tall. Scale both together
	# so mixed builds retain their relative height, reach and movement.
	var units = 2.4 / HEIGHTS[height_index] if distant else 900. / diameter_cm()
	var near_clip = (.1 if distant else .02) * units
	var half_height = near_clip / data[7]
	var offset = Vector2(data[8] * float(size.x) / size.y, data[9]) * half_height
	cam.set_frustum(2. * half_height, offset, near_clip, (160. if distant else 60.) * units)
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
