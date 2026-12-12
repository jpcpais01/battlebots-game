extends Node3D
# The simulation stays in its original units. Move only the spectator camera
# into the anchor's coordinate system, including during slow-motion replay.
enum State { BUSY, SCAN, SMALL, PREVIEW, LOCKED, LOST, ASSISTED, DARK, FAST, FEATURES, STEADY }
const WIDTHS = [45, 90, 300] # centimetres across the full 9-unit footprint
const LABELS = ["45 CM", "90 CM", "3 M"]
var size_index = 0
var coverage = 0
var state = State.BUSY
var place = false
var started = false
var bridge
var external: ExternalTexture
var screen: MeshInstance3D
var light = Vector3.ONE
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


func ready_to_place():
	return state == State.PREVIEW or state == State.ASSISTED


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
	if state == State.ASSISTED:
		return "Check for %s of clear space. Amber is unverified." % LABELS[size_index].to_lower()
	if state == State.SCAN and scanning >= 4.:
		if size_index == 2:
			return "Look for textured ground away from traffic."
		return "Try a patterned placemat on the table."
	if state == State.SCAN and size_index == 2:
		return "Aim at clear ground a few metres ahead. Pan slowly."
	return MESSAGE.get(state, "Finding a surface…")


func open():
	if !Engine.has_singleton("BattleAR"):
		state = -1
		return
	bridge = Engine.get_singleton("BattleAR")
	external = ExternalTexture.new()
	external.size = Vector2(get_window().size)
	make_screen(external)
	bridge.begin()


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
	RenderingServer.global_shader_parameter_set(&"room_light", Vector3.ONE)


func _exit_tree():
	close()


func poll(cam, dt):
	if !bridge or state < 0:
		return
	var size = get_window().size
	var data = bridge.sample(external.get_external_texture_id(), size.x, size.y, WIDTHS[size_index], place)
	place = false
	if data == null or data.size() != 31:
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
	var units = 900. / WIDTHS[size_index]
	var near_clip = .02 * units
	var half_height = near_clip / data[7]
	var offset = Vector2(data[8] * float(size.x) / size.y, data[9]) * half_height
	cam.set_frustum(2. * half_height, offset, near_clip, 60. * units)
	var basis1 = Basis(Vector3(data[13], data[14], data[15]), Vector3(data[17], data[18], data[19]),
			Vector3(data[21], data[22], data[23]))
	cam.transform = Transform3D(basis1, Vector3(data[25], data[26], data[27]) * units)
	light = light.lerp(Vector3(data[10], data[11], data[12]), 1. - exp(-dt * 3.))
	RenderingServer.global_shader_parameter_set(&"room_light", light)
