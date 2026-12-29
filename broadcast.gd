extends Node3D
const Spec = preload("res://spec.gd")
const Chassis = preload("res://chassis.gd")
const Hall = preload("res://hall.gd")
const Forge = preload("res://forge.gd")
const Drive = preload("res://drive_fx.gd")
var fx = []
var ignition = preload("res://ignition.gd").new()
var light_level := 0.
var poses = []
var special = ""
var special_clock = 0.
var accent = Color.WHITE
const Bout = preload("res://bout.gd")
var venue
var bots = []
var sim
var cam
var sound
var elapsed = 0.
const WALKOUT = 1.84
var delay = WALKOUT
var entrance
var flash = Vector4.ZERO
var exiting = 0.
var accumulator = 0.
var cheer = 0.
var stand_response = 0.
var audience_drive = 0.
var audience_pose = 0.
var shake := 0.
var last_impact := -1.
var lit := false
var caption = ""
var hit_pause = 0.
var banner = 0.
var highlight = []
# Keep one short copy of the actual impact. A full count runs much
# longer than the rolling replay window, and must stay live throughout.
var counted_hit = []
var review_on_rise := false
var history = []
var slow = -1.
# One pair of damage totals per second of regulation. Unlike the
# rolling replay buffer this survives counts, skips and the final bell.
var damage_chart := PackedVector2Array()
var replay_width = 0.
var replay_side := -1.
var replay_lift := 0.
var live_angle := 0.
var replay_cooldown = 5.
var replay_delay = -1.
var stretch
var pickup: Vector3
var destination: Vector3
var angle = 0.
var cut = 0.
var style = 0
var framing := Vector2.ZERO
const HEIGHTS = [1.24, 1.91, 3.14, 1.04]
const BASE_MARGIN = .158
var frame_margin := BASE_MARGIN
var previous_shot := -1
var helmets: Array[AABB] = []
var completed = false
var loss = []
var wear = preload("res://damage.gd").new()
var impacts = preload("res://damage_fx.gd").new()
var render_time = 0.
var display = []
var flash_rgb = Vector3.ZERO
var foley
var referee
var duel
var tracked_camera = false:
	set(value):
		tracked_camera = value
		if sim:
			sim.fence_radius = Bout.Spec.ROOM_FENCE if value or duel else (sim.sky.RADIUS if sim.sky else Bout.Spec.FENCE)
			if sim.sky:
				venue.visible = !value
				RenderingServer.global_shader_parameter_set(&"summit_light", !value)
			wear.fence_radius = sim.fence_radius
			for item in wear.debris:
				item.body.fence_radius = sim.fence_radius
var fine: bool
var suit
var director
var decision_time = 0.
var boom = 0.
var sweep_height = 0.


func _init(camera, audio, stage, pair, inks, match_seed, detailed := true, upgrade := -1):
	fine = detailed
	referee = preload("res://referee.gd").new(fine)
	cam = camera
	sound = audio
	foley = preload("res://ring_audio.gd").new(audio, cam)
	venue = stage
	sim = Bout.new(pair, match_seed, upgrade)
	if sim.sky:
		sound.clips["kestrel"] = load("res://kestrel.wav")
		sound.clips["skyburst"] = load("res://skyburst.wav")
		sound.clips["skydive"] = load("res://skydive.wav")
		sound.clips["comet"] = load("res://comet.wav")
		sound.clips["mirage"] = load("res://mirage.wav")
		venue = preload("res://summit.gd").new(fine)
		add_child(venue)
		wear.fence_radius = sim.fence_radius
	if sim.team:
		director = preload("res://team_view.gd").new()
		add_child(director)
	for i in pair.size():
		var bot = Chassis.new().build(pair[i], inks[i], fine)
		add_child(bot)
		bots.append(bot)
		helmets.append(bot.shields[0].get_aabb())
		var drive = Drive.new(pair[i][4] == Spec.FLARE,fine)
		drive.stage = ignition
		add_child(drive)
		fx.append(drive)
		poses.append({})
		loss.append([false, false, false, false, false, false])
	add_child(ignition)
	ignition.setup(bots, wear, fine)
	if sim.sky:
		suit = preload("res://sky_rig.gd").new()
		add_child(suit)
		suit.fit(bots, sim.sky.boost, fine)
	set_light(Vector4.ZERO, Vector3.ZERO)
	impacts.eco = !fine
	add_child(impacts)
	add_child(referee)


func react(event):
	if event[0] == "glance":
		var maker = 0 if event[3] == Spec.FLARE else event[3]
		foley.emit("shell" + str(maker), event[1], -22. + minf(9., event[2] * .18), 1.26, 0)
		return
	if event[0] == "sky":
		var kind = event[2]
		var point = event[3]
		if kind < 3:
			special = ["LIFTOFF", "COMET", "MIRAGE"][kind]
			special_clock = .73
			accent = Color(sim.sky.TINT[kind])
		if kind == 6:
			foley.emit("skydive",point,-7.,1.02,2)
			special = "DIVE"
			special_clock = .52
			accent = Color("7bd9ff")
		elif kind == 7:
			foley.emit("skyburst",point,-9.,.88,2)
			if flash.w < .11:
				flash = Vector4(point.x,point.y+.23,point.z,.28)
				flash_rgb = Vector3(1.,.37,.094)
		elif kind == 3:
			foley.emit(sound.variant("land"),point,-10.,.79,2)
		elif kind == 4:
			foley.emit("comet",point,-7.,1.03,2)
		elif kind < 3:
			foley.emit(["kestrel","motor1","mirage"][kind],point,-9.,[1.,1.28,1.01][kind],2)
		return
	if event[0] == "out":
		caption = "KNOCKOUT"
		banner = 1.1
		cheer = 1.3
		if sim.result >= 0:
			director.focus(event[1])
			counted_hit = director.falls[event[1]]
			replay_delay = -1.
		return
	if event[0] == "count":
		var beat = event[2]
		cheer = maxf(cheer, .17 + beat * .055)
		if sim.result != -1 and !director:
			replay_delay = .94
		return
	if event[0] == "up":
		cheer = 1.5 if event[2] >= 8 else 1.
		banner = .78
		caption = "BACK UP"
		if review_on_rise and sim.result < 0:
			replay_delay = .34
		else:
			counted_hit = []
		return
	if event[0] == "wind":
		foley.wind(sim.fighters[event[1]], event)
		if event[3] >= 0:
			var style_id = Spec.FX_OWNER[event[3]]
			special_clock = .96
			accent = Color(Spec.fx[style_id])
			special = event[2].to_upper()
		return
	var i = event[15] if event.size() > 15 else 1 - event[1]
	var zone = event[3]
	var a = sim.fighters[i]
	var p = event[6]
	var finale = sim.finished_by >= 0 and event[5]
	if finale:
		var kind = Bout.Finisher.PULSES[sim.finished_by]
		var point = Vector3(p.x, .047, p.z) if kind == 6 else p
		fx[event[1]].shock(point, Vector3.UP if kind == 6 else -event[11],
			Bout.Finisher.COLORS[sim.finished_by], sim.clock, kind)
		cheer = 1.5
	elif event[9] == "Comet":
		fx[event[1]].shock(p, -event[11], "ff8625", sim.clock, 0)
		foley.emit("skyburst",p,-6.,1.08,2)
	elif event[7] >= 0:
		var flat = event[7] == 6
		fx[event[1]].shock(
			Vector3(p.x, .047, p.z) if flat else p,
			Vector3.UP if flat else -event[11],
			Spec.fx[Spec.FX_OWNER[event[7]]], sim.clock, event[7]
		)
	var damage = event[4]
	var second := clampi(int(sim.seconds), 0, 89)
	if damage_chart.size() <= second:
		damage_chart.resize(second + 1)
	var bar := damage_chart[second]
	bar[event[1] % 2] += damage
	damage_chart[second] = bar
	if director and event[5]:
		director.dropped_by[i] = event[1]
	var light = Color(Spec.fx[Spec.FX_OWNER[event[7]]]) if event[7] >= 0 else Color("ff9f4e")
	if finale:
		light = Color(Bout.Finisher.COLORS[sim.finished_by])
	flash_rgb = Vector3(light.r, light.g, light.b)
	flash = Vector4(p.x, p.y, p.z, minf(.41, .12 + damage * .015))
	var large = event[5] or damage > 17
	if large or damage > 11:
		cheer = maxf(cheer, 1.)
	shake = minf(.054, damage * .0028)
	last_impact = sim.clock
	# Only the heaviest contacts get a brief dip in playback speed.
	if large:
		hit_pause = .016 + .022 * smoothstep(13., 26., damage)
	banner = .69
	caption = event[2]
	var remaining = event[14] if event.size() > 14 else a.parts[zone]
	var broken = remaining <= 0 and !loss[i][zone]
	foley.impact(event, a, broken)
	if broken:
		loss[i][zone] = true
	# Trace the struck assembly in this simulation tick's pose, even if
	# several fixed steps occur between two displayed frames.
	var bot = bots[i]
	bot.position = a.pos + Vector3.UP * a.air
	bot.rotation.y = a.yaw
	bot.pose(a.pose, WALKOUT + sim.clock)
	wear.record(bot, event, remaining, broken, sim.clock, self, i)
	if finale or event[7] >= 0 or event[9] == "Comet":
		# Save the material point here, before interpolation or a
		# second strike can move the assembly to another pose.
		var part = wear.attachment(bot, event[10])
		fx[event[1]].strike(event, i, part.to_local(p), broken)
	# A second hit can finish the bout while an earlier replay is pending.
	# Never cut that final fall short, even on a fast combination.
	if sim.finishing:
		# Hold the live camera through the whole chain, even if an earlier
		# hit had already queued a replay.
		replay_delay = -1.
		counted_hit = []
		cheer = maxf(cheer, .82 + .05 * sim.finishing.landed)
		return
	if director and event.size() > 16 and event[16]:
		special = event[16]
		special_clock = 1.05
		accent = Color(director.INKS[event[1]])
	if director and (event[5] or sim.count):
		# Don't rewind a live count while the other fighters are trading.
		replay_delay = -1.
		return
	if event[5] and sim.count:
		counted_hit = []
		review_on_rise = replay_cooldown <= 0.
		replay_delay = -1.
		return
	var highlight_hit = event[5] or broken or (damage > 17. and zone < 3)
	if director and event.size() > 16:
		highlight_hit = highlight_hit or event[16] == "SAVE" or damage >= 7.
	if suit and event[2] not in ["BLOCK", "CHECK"] and damage > 8.:
		var pilot = sim.fighters[event[1]]
		highlight_hit = highlight_hit or event[9] == "Comet" or pilot.sky.fly
	if sim.result != -1 or (highlight_hit and replay_cooldown <= 0 and replay_delay < 0):
		if director:
			director.focus_mask = (1 << event[1]) | (1 << i)
		replay_delay = maxf(replay_delay, a.fall_span + a.fall.settle_time if event[5] else .35)


func apply(frame, t):
	display = frame
	render_time = frame[0][5]
	wear.seek(render_time)
	for i in bots.size():
		var bot = bots[i]
		var data = frame[i]
		bot.position = data[0]
		bot.rotation.y = data[1]
		poses[i] = data[2]
		bot.pose(data[2], t)
		bot.damage(data[3], data[4])
	if !sim.sky:
		# Use the actual displayed positions even on a replay or during walkouts.
		var focus = Vector3.ZERO
		var watching = 0
		for i in bots.size():
			if !director or frame[i][9] >= 0:
				focus += bots[i].position
				watching += 1
		venue.people.set_shader_parameter("focus",Vector2(focus.x,focus.z)/maxi(1,watching))
	if director:
		director.label_bots(bots, frame)


# Measure the visible kit against the top and bottom of the broadcast
# window. The support of a transformed box along n is its projected center
# plus the absolute contributions of its three local half axes.
func crown(bot, box: AABB, n: Vector3) -> float:
	var head = bot.head.global_transform
	var axis = head.basis.transposed() * n
	var limit = head.origin.dot(n) + .14 * axis.length()
	if bot.shields[0].visible:
		limit = (head * box.get_center()).dot(n) + .5 * axis.abs().dot(box.size)
		if bot.crest:
			var ornament: AABB = bot.crest.get_aabb()
			limit = maxf(limit, (head * ornament.get_center()).dot(n) + .5 * axis.abs().dot(ornament.size))
		if bot.parts[0] == 3:
			# The rotating aperture sweeps a disk, not a rotating square.
			var center = bot.panels[3][0].global_position
			var rim = .326 * Vector2(axis.x, axis.y).length() + .031 * absf(axis.z)
			limit = maxf(limit, center.dot(n) + rim)
	if bot.parts[1] == 1 and bot.shields[1].visible:
		for wing in bot.panels[1]:
			var tip = wing.to_global(Vector3(.59 * signf(wing.position.x), .619, -.44))
			limit = maxf(limit, tip.dot(n) + .012)
	return limit


func lower_edge(bot, floor_plane: Vector3) -> float:
	var low = bot.hips.global_position.dot(floor_plane) + .14
	for limb in bot.limbs:
		if limb[5].visible:
			var boot = limb[5].global_transform
			var toe = boot * Vector3(0, -.124, .27)
			var heel = boot * Vector3(0, -.124, -.145)
			low = maxf(low, maxf(toe.dot(floor_plane), heel.dot(floor_plane)))
	return low


func frame_fighters(dt: float, cut_now: bool):
	# In camera space, y + slope*z <= 0 is the upper safe plane.
	# Translate the camera up first. Only back away if the two bounds
	# cannot fit together. Neither the focal length nor the tilt changes.
	var up = cam.basis.y
	var back = cam.basis.z
	var slope = tan(deg_to_rad(cam.fov * .5)) * (1. - 2. * frame_margin)
	var ceiling = up + back * slope
	var floor_plane = -up + back * slope
	var high = -INF
	var low = -INF
	for i in bots.size():
		var bot = bots[i]
		high = maxf(high, crown(bot, helmets[i], ceiling))
		low = maxf(low, lower_edge(bot, floor_plane))
	# Reserve the visor under the clock, but keep the fighters dominant
	# on screens that already have a large safe-area inset.
	if suit:
		for j in range(2,suit.frames.size()):
			var tip = suit.frames[j][2][-1]
			if tip.y < 7.:
				high = maxf(high,tip.dot(ceiling)+.22)
	if referee.visible:
		var visor = referee.position.dot(ceiling) + .127
		var budget = lerpf(.79, .29, smoothstep(BASE_MARGIN, .205, frame_margin))
		high += clampf(visor - high, 0., budget)
		# Pip flew this route against the live lens. A replay can move
		# that same pass much closer to the lens over a crouching pair.
		# Protect the visor under the clock without moving the drone.
		if slow >= 0. and !suit:
			high = maxf(high, visor - .169)
	high -= cam.position.dot(ceiling)
	low -= cam.position.dot(floor_plane)
	# Leave boot clearance for the coach strip during fast recoveries.
	if !suit:
		low += .055
	var lift = clampf((high - low) * .5, minf(0., -low), maxf(0., high))
	var retreat = maxf(0., (high + low) * .5 / slope)
	# On a launch the apex can arrive sooner than the dolly can move.
	# Reserve space during the wind-up according to the incoming vertical
	# impulse, then let the actual posed bounds take over on contact.
	if sim.finishing and sim.finishing.final_blow() and slow < 0.:
		var driver = sim.fighters[sim.finishing.owner]
		var vertical = maxf(0., Bout.Finisher.EXIT[sim.finishing.index].z)
		var rise = vertical * vertical / 19.62
		retreat += rise * smoothstep(0., driver.entry, driver.clock)
	# Release spare room slowly between strikes. Start a new shot already
	# framed, including when replay is skipped.
	var last = framing
	var speed = 15. if retreat > framing.y else 2.4
	var weight = 1. if cut_now else 1. - exp(-dt * speed)
	framing.y = lerpf(framing.y, retreat, weight)
	var remaining = maxf(high - framing.x, low + framing.x) - slope * framing.y
	var follow = 16. if remaining > 0. else 3.
	framing.x = lerpf(framing.x, lift, 1. if cut_now else 1. - exp(-dt * follow))
	# A fast rising knee can outrun the eased pan. Use free space at
	# the other edge of the shot before the lens has finished pulling back.
	var slack = slope * framing.y + (.054 if suit else .028)
	var center = (high - low) * .5
	framing.x = clampf(framing.x, minf(center, high - slack), maxf(center, slack - low))
	if !cut_now:
		framing = last.move_toward(framing, 5.4 * dt)
	cam.position += up * framing.x + back * framing.y


# Pick one of two arcs before the replay starts. Both stay on the
# broadcast side of the line. Compare the projected lanes every 100 ms,
# including the approach, so a moving referee cannot flip the shot.
func replay_cost(side: float) -> Vector2:
	var cost = 0.
	var clearance = 0.
	for k in range(0, highlight.size(), 6):
		var frame = highlight[k][0]
		var mid = (frame[0][0] + frame[1][0]) * .5
		var axis = (frame[1][0] - frame[0][0]).slide(Vector3.UP).normalized()
		var sweep = smoothstep(0., float(highlight.size()), float(k))
		var yaw = side * (.24 + .28 * replay_width - .21 * sweep)
		var right = axis.rotated(Vector3.UP, yaw)
		var toward = right.cross(Vector3.UP)
		var pip = highlight[k][3][0] - mid
		var depth = 6. - pip.dot(toward)
		var screen_x = pip.dot(right)
		# A high pass under the replay clock competes with the caption.
		if pip.y > 2.8:
			cost += .45 * maxf(0., .91 - absf(screen_x))
			# Prefer the angle putting a high patrol on the far side.
			# Keep this penalty out of the crane lift. Rising makes a
			# drone behind the fighters project even higher on screen.
			clearance += .095 * maxf(0., 8.3 - depth) * (pip.y - 2.8)
		# Protect the spark origin as well as both helmets. A forearm
		# block or a rising knee can be well away from either head.
		var flash_at = highlight[k][5]
		if flash_at.w > 0.:
			var point = Vector3(flash_at.x, flash_at.y, flash_at.z) - mid
			var ratio = depth / maxf(1., 6. - point.dot(toward))
			var dx = screen_x - point.dot(right) * ratio
			var dy = pip.y - 1.7 - (point.y - 1.7) * ratio
			cost += 5. * maxf(0., 1. - dx * dx - dy * dy)
		for i in bots.size():
			var pose = frame[i][2]
			var head = pose.hip * (pose.chest * pose.head.origin)
			head = frame[i][0] - mid + head.rotated(Vector3.UP, frame[i][1]) * bots[i].scale.y
			var scale_ratio = depth / maxf(1., 6. - head.dot(toward))
			var x = screen_x - head.dot(right) * scale_ratio
			var y = pip.y - 1.7 - (head.y - 1.7) * scale_ratio
			cost += maxf(0., 1. - x * x - y * y * 1.68)
	return Vector2(cost, clearance)


func select_replay_angle():
	var left = replay_cost(-1.)
	var right = replay_cost(1.)
	replay_side = 1. if right.x + right.y < left.x + left.y else -1.
	replay_lift = 1.12 * smoothstep(.1, 2.45, right.x if replay_side > 0 else left.x)


func return_to_arena():
	tracked_camera = false
	referee.visible = true
	if slow >= 0. and !director:
		select_replay_angle()
	camera(0.)
	if exiting > 0.:
		referee.escort(exiting, bots[1 - sim.result], cam)
	elif history.is_empty():
		referee.introduce(delay, cam)


func can_cut() -> bool:
	if suit and (sim.sky.shots or sim.fighters[0].sky.fly or sim.fighters[1].sky.fly):
		return false
	if sim.finishing:
		return false
	# Keep the release, contact and first beat of recoil in the same shot.
	for i in bots.size():
		var a = sim.fighters[i]
		if a.effect >= 0 or poses[i].get("effect", -1) >= 0 or a.state in ["Throw", "Down", "Clinch"]:
			return false
		if Bout.MOVES.has(a.state) and a.clock <= a.entry + a.exit + .095:
			return false
	return true


func camera(dt):
	if director:
		director.compose(self, dt)
		return
	var mid = (bots[0].position + bots[1].position) * .5
	var diff = bots[1].position - bots[0].position
	var heading = atan2(-diff.z, diff.x)
	if delay > 0:
		angle = heading + .35 * delay
	elif slow >= 0:
		# Stay nearly side-on for a tie-up. Choose one arc for the
		# whole highlight so a sudden change of range cannot whip the lens.
		var sweep = smoothstep(0., float(highlight.size()), slow)
		angle = heading + replay_side * (.24 + .28 * replay_width - .21 * sweep)
	else:
		cut -= dt
		if cut <= 0. and render_time - last_impact > .16 and can_cut():
			style = (style + 1) % 4
			cut = randf_range(4., 6.)
			angle = heading + [.27, -.28, .05, .38][style]
		angle = lerp_angle(angle, heading + [.31, -.23, -.16, .22][style], 1. - exp(-dt * 2.76))
		# Constrain the drift continuously when the fighters pivot past
		# the camera. Snapping straight to the new heading hides the turn.
		angle = heading + clampf(angle_difference(heading, angle), -.66, .66)
	var dist = diff.length()
	var radius = maxf(6.09, 4.23 + dist * .86) + delay * .83
	var h = HEIGHTS[style]
	if sim.count and slow < 0. and exiting <= 0.:
		# Ease toward the mat without losing the standing bot or pulling
		# the camera away from a tracked AR viewpoint.
		var focus = smoothstep(.02, 1.24, sim.count.elapsed) * sim.fighters[sim.count.target].down
		mid = mid.lerp(bots[sim.count.target].position, .22 * focus)
		h = lerpf(h, 1.84, focus)
		radius -= .43 * focus
	if slow >= 0:
		h = lerpf(1.96, 1.57, replay_width) + replay_lift
		radius = 5.87
	if exiting > 0:
		var patient = bots[1 - sim.result]
		mid = patient.position
		radius = 5.46 * maxf(1., patient.scale.y)
		var sweep = smoothstep(0., 3.37, exiting)
		h = lerpf(2.84, 2.22, sweep)
		angle = patient.rotation.y + (2 * patient.salute_side() - 1) * lerpf(1.47, 1.07, sweep)
	if exiting <= 0:
		# Establish the base distance before accounting for the posed kit.
		radius *= maxf(1., maxf(bots[0].scale.y, bots[1].scale.y) * .995)
		radius += .19 if slow < 0 else .13
		if !suit:
			# Leave travel for a recoiling head or a thrown boot. Damp rapid
			# closures so the camera never chases the body into contact.
			var reset = boom <= 0. or dt <= 0. or (4 if slow >= 0. else style) != previous_shot
			boom = lerpf(boom, radius, 1. if reset else 1. - exp(-dt * (10. if radius > boom else 4.7)))
			radius = maxf(radius, boom)
	if delay > 0. and !tracked_camera:
		# Open above the rail, then settle into the live two-shot.
		var wide = smoothstep(.1, WALKOUT, delay)
		radius += 2.85 * wide
		h += 3.15 * wide
	# Apply the aerial offset to the lens once. Feeding it back into
	# the pan filter made the view rotate farther at higher frame rates.
	var lens_angle = angle
	if suit and exiting <= 0.:
		# Widen into the climb, then look back across the rim on descent.
		var lift = absf(diff.y)
		var air = smoothstep(.08,1.8,lift)
		# Slow the dolly on a rapid closure. Keep vertical movement in
		# the shot instead of riding the fighter's exact altitude.
		var zoom = maxf(radius,4.1+dist*.83)+lift*.48
		var reset = boom <= 0. or dt <= 0. or (4 if slow >= 0. else style) != previous_shot
		boom = lerpf(boom,zoom,1. if reset else 1.-exp(-dt*(9. if zoom>boom else 6.1)))
		radius = maxf(zoom-.37,boom)
		sweep_height = lerpf(sweep_height,mid.y,1. if reset else 1.-exp(-dt*6.))
		mid.y = sweep_height
		h = lerpf(h,.32 if style%2==0 else 3.14,air)
		if slow < 0.:
			lens_angle += clampf(suit.cinema,-.34,.73)*.19*air
		if delay > 0.:
			var opening = smoothstep(.0,WALKOUT,delay)
			h += opening*2.15
			lens_angle -= opening*1.14
	cam.fov = 36.
	cam.position = mid + Vector3(sin(lens_angle) * radius, h, cos(lens_angle) * radius)
	var aim = mid + Vector3.UP * (1.31 if exiting == 0 else .87)
	# One short impulse and a smaller settling motion. The previous free
	# running oscillator aliased at 30 Hz and could reverse on contact.
	var u = (render_time - last_impact) / .16
	if slow < 0. and exiting <= 0. and u > 0. and u < 1.:
		aim.y += shake * sin(TAU * u) * (1. - u) * (1. - u)
	cam.look_at(aim)
	if exiting <= 0. and delay <= 0.:
		var shot = 4 if slow >= 0. else style
		frame_fighters(dt, shot != previous_shot)
		previous_shot = shot
	# Keep the arena reaction on the same recorded tick as the robots.
	var crowd_clock = render_time - delay
	if exiting > 0.:
		crowd_clock = sim.clock + exiting
		stand_response = maxf(0., cheer - exiting * .63)
	venue.sight(cam, stand_response, crowd_clock, cam.position.distance_to(aim))


func build_carrier(bot):
	var f = Forge.new(-1, fine)
	# Recessed carbon bed, segmented pads and a pair of illuminated rails.
	# Pods, skids and trim share the bed's one rigid surface.
	f.box(Vector3.ZERO, Vector3(1.48, .163, 2.98), "18283a", .06)
	for j in range(-2, 3):
		f.box(Vector3(0, .091, j * .558), Vector3(1.38, .074, .546), "718697", .031)
	for s in [-1, 1]:
		f.box(Vector3(.728 * s, .027, 0), Vector3(.057, .109, 2.51), "587491", .016)
		f.box(Vector3(.76 * s, .045, 0), Vector3(.014, .022, 2.39), "50edff", 0., Vector3.ZERO, 1., true)
		for j in [-1, 1]:
			var mount = Vector3(.566 * s, -.071, j * 1.11)
			var y = Vector3.DOWN
			f.rod(mount, mount + y * .065, .188, "536a7d", 12, false, .218)
			f.rod(mount + y * .065, mount + y * .152, .218, "142133", 12, false, .165)
			f.rod(mount + y * .136, mount + y * .168, .18, "53faff", 12, true, .153)
			if fine:
				for k in 3:
					f.box(Vector3(.762 * s, -.006, j * (.84 + .084 * k)),
						Vector3(.018, .06, .041), "ff8931", 0., Vector3(.31 * j, 0, 0))
	stretch = f.finish(self)
	stretch.rotation.y = bot.rotation.y
	stretch.scale = bot.scale
	for s in [-1, 1]:
		Hall.mist(stretch, Vector3(0, -.24, s * 1.11), "46ffffae", 1.38, .43)


func stretcher(dt):
	var bot = bots[1 - sim.result]
	if !stretch:
		build_carrier(bot)
		pickup = bot.position
		# Steer towards the middle when the knockout leaves the stretcher
		# near the fence. In AR the load must stay inside the anchor area.
		var forward = bot.basis.z.normalized()
		destination = (pickup + forward * 2.52).limit_length(2.64)
		if pickup.distance_to(destination) < 1.36:
			destination = pickup.move_toward(Vector3.ZERO, 2.32)
		sound.play("bell", -10., .91)
		sound.play("lift", -12.)
	var before = exiting
	exiting = minf(3.37, exiting + dt)
	var lift = smoothstep(.075, .98, exiting)
	var u = clampf((exiting - .57) / 2.8, 0., 1.)
	# Absolute time keeps travel identical through skipped frames and
	# lets the load settle onto its suspension before forward motion.
	bot.position = pickup.lerp(destination, u * u * (2. - u))
	bot.position.y += lift * (.603 + .032 * sin(exiting * 4.8))
	var carried = Bout.Rig.solve(bot.parts, {
		"down": 1., "salute_side": bot.salute_side(), "wave_time": exiting
	}, sim.clock + exiting)
	if exiting < .54:
		Bout.Rig.mix_pose(carried, poses[1 - sim.result], 1. - smoothstep(0., .54, exiting))
	bot.pose(carried, WALKOUT + sim.clock + exiting)
	if before < 1.12 and exiting >= 1.12:
		sound.play("pip_salute", -13.)
	stretch.position = bot.position - Vector3.UP * (.128 * bot.scale.y)
	bots[sim.result].visible = false
	completed = exiting >= 3.37


func interpolate(key, next, fraction):
	var frame = []
	for i in bots.size():
		var data = key[i].duplicate()
		data[0] = data[0].lerp(next[i][0], fraction)
		data[1] = lerp_angle(data[1], next[i][1], fraction)
		data[5] = lerpf(data[5], next[i][5], fraction)
		data[2] = data[2].duplicate()
		Bout.Rig.mix_pose(data[2], next[i][2], fraction)
		frame.append(data)
	return frame


func show_frame(key, next, fraction):
	var frame = interpolate(key[0], next[0], fraction)
	apply(frame, lerpf(key[1], next[1], fraction))
	stand_response = lerpf(key[4], next[4], fraction)
	# Seek the same light as the contact sparks and shock wave. Never
	# illuminate a contact one tick early or blend unrelated hits.
	var glow = key[5]
	if lit or glow.w > 0.:
		if glow.w > 0. and next[5].w <= glow.w and key[6] == next[6] and (
			glow.x == next[5].x and glow.y == next[5].y and glow.z == next[5].z
		):
			glow.w = lerpf(glow.w, next[5].w, fraction)
		set_light(glow, key[6])
	for i in bots.size():
		fx[i].seek(key[7 + i], next[7 + i], fraction)
		var burst = key[7+i]
		if burst and burst[3] and glow.w < .18:
			var fire = burst[3]
			var strength = fire[5]*(1.-smoothstep(.0,.24,render_time-fire[4]))
			if strength > 0.:
				var point = fire[0]+fire[1]*(minf(.72,fire[6])*fire[2]*fire[5])
				var intensity = strength*(.68+.093*sin(render_time*47.))
				set_light(Vector4(point.x,point.y,point.z,intensity),Vector3(1.,.276,.046))
	if suit:
		suit.playback(key[9], next[9], fraction, key[10], next[10])
		if glow.w < .075 and suit.frames.size() > 2:
			var p = suit.frames[2][2][-1]
			set_light(Vector4(p.x,p.y,p.z,.154),Vector3(1.,.42,.09))
	referee.patrol(key[3], next[3], fraction, render_time, bots)


func set_light(glow, color):
	light_level = glow.w
	lit = glow.w > 0.
	Forge.alloy.set_shader_parameter("flash", glow)
	Forge.alloy.set_shader_parameter("flash_color", color)
	for bot in bots:
		if bot.skin_id:
			bot.finish_material.set_shader_parameter("flash", glow)
			bot.finish_material.set_shader_parameter("flash_color", color)
	venue.surface.set_shader_parameter("flash", glow)
	venue.surface.set_shader_parameter("flash_color", color)
	wear.illuminate(glow, color)


func begin_replay():
	highlight = history.duplicate() if counted_hit.is_empty() else counted_hit
	counted_hit = []
	live_angle = angle
	if !tracked_camera and !director:
		var closest = INF
		for sample in highlight:
			var poses_at_tick = sample[0]
			var gap = poses_at_tick[0][0].distance_squared_to(poses_at_tick[1][0])
			closest = minf(closest, gap)
		replay_width = smoothstep(1.10, 1.94, sqrt(closest))
		select_replay_angle()
	slow = 0.
	sound.replay = true
	sound.play("replay", -9., 1., 0., 3)
	foley.replay_frame(highlight[0][2])


func end_replay():
	if slow < 0:
		return
	slow = -1.
	# Restore the ringside operator's bearing before the first live frame.
	# The slow camera can finish on the other side of a turning fighter.
	angle = live_angle
	replay_cooldown = 14.
	sound.replay = false
	sound.stop_effects()
	show_frame(history.back(), history.back(), 0.)
	if sim.result == -1:
		sound.play("live", -14.)


func open_gates():
	entrance = preload("res://walkout.gd").new()
	add_child(entrance)
	entrance.prepare(self)
	delay = entrance.DURATION


func start_round():
	delay = 0.
	entrance.finish(self)
	entrance.queue_free()
	entrance = null
	camera(0.)
	# Meet the patrol at its actual start. The short AR/Skybreak opener
	# uses a camera-relative lane that would pop sideways on this shot.
	referee.position = referee.flight
	referee.rotation.y = 0.
	referee.animate(0.,0.,0.,0.,0.,0.,.11)


func update(dt):
	elapsed += dt
	special_clock -= dt
	banner -= dt
	if entrance:
		if delay > dt:
			delay -= dt
			entrance.present(self, dt)
		else:
			start_round()
		return
	if delay > 0:
		if delay > 1.47 and delay - dt <= 1.47:
			sound.play("pip_ready", -13.)
		delay = maxf(0., delay - dt)
		apply(sim.frame(), WALKOUT - delay)
		if delay <= 0:
			sound.play("bell", -6.)
	elif slow >= 0:
		var old = slow
		slow += dt * 24.
		# Process all crossed ticks, including skipped frames on slower devices.
		for k in range(int(old) + 1, mini(int(slow) + 1, highlight.size())):
			foley.replay_frame(highlight[k][2])
		if slow >= highlight.size():
			end_replay()
			# Avoid a single flash of live camera between the replay
			# and the evacuation shot. A manual skip uses the next branch.
			if sim.result != -1 and !director:
				stretcher(dt)
		else:
			var key = highlight[int(slow)]
			var next = highlight[mini(int(slow) + 1, highlight.size() - 1)]
			var fraction = fmod(slow, 1.)
			show_frame(key, next, fraction)
	elif director and sim.result >= 0:
		var bell_at = .63 if sim.cause == "KNOCKOUT" else 0.
		if decision_time <= bell_at and decision_time + dt > bell_at:
			sound.play("bell", -9.)
			sound.reaction(1.)
		decision_time += dt
		stand_response = maxf(0., 1.4 - decision_time * .59)
		if decision_time >= 1.12 and !counted_hit.is_empty():
			begin_replay()
			show_frame(highlight[0], highlight[0], 0.)
		completed = decision_time >= 1.9
	elif sim.result != -1 and replay_delay < 0:
		stretcher(dt)
	else:
		var hold = minf(hit_pause, dt)
		hit_pause -= hold
		accumulator += dt - hold * .46
		if !duel:
			replay_cooldown -= dt
		while accumulator >= 1. / 60:
			if duel and !duel.advance(sim):
				# Do not integrate unconfirmed ticks or catch up in a burst.
				accumulator = 0.
				break
			if duel:
				replay_cooldown -= 1. / 60
			accumulator -= 1. / 60
			cheer = move_toward(cheer, 0., .63 / 60.)
			flash.w = move_toward(flash.w, 0., 2.08 / 60.)
			sim.tick(1. / 60)
			if !suit and !tracked_camera and venue.location_id:
				venue.footing.record(sim)
			if duel:
				duel.observe(sim)
			for event in sim.events:
				react(event)
			if sim.count:
				cheer = maxf(cheer, .53 * sim.count.tension())
			wear.advance_wounds(sim.clock, sim.fighters)
			wear.advance_floor(sim.clock, sim.fighters, foley)
			foley.motion(sim)
			var key = sim.frame()
			var drone = referee.advance(sim, HEIGHTS[style])
			# Replay viewing time never advances a rotor or actuator. The
			# damage trace, replay and first live pose share this same phase.
			# The audio hits immediately. Pass the visual impulse through two
			# short lags on the fight clock so a knockdown cannot teleport
			# hundreds of seated fans to standing in the same frame.
			if history.is_empty():
				audience_drive = stand_response
				audience_pose = stand_response
			audience_drive = lerpf(audience_drive, cheer, .189)
			audience_pose = lerpf(audience_pose, audience_drive, .147)
			var tick = [key, WALKOUT + sim.clock, foley.take(), drone, audience_pose, flash, flash_rgb]
			for i in bots.size():
				tick.append(fx[i].record(key[i], bots[i].scale.y))
			if suit:
				tick.append(sim.sky.snapshot(sim))
				tick.append(sim.sky.atmosphere(sim))
			history.append(tick)
			if history.size() > (129 if sim.finished_by >= 0 else 74):
				history.pop_front()
			if director:
				director.remember(sim.team, history)
			elif sim.count and counted_hit.is_empty() and sim.count.elapsed >= .53 and sim.count.number == 0:
				counted_hit = history.duplicate()
			if director and sim.result >= 0:
				break
			if replay_delay >= 0:
				replay_delay -= 1. / 60
				if replay_delay < 0:
					begin_replay()
					break
		if director and sim.result >= 0:
			show_frame(history.back(), history.back(), 0.)
		elif slow >= 0:
			show_frame(highlight[0], highlight[0], 0.)
		elif history.size() > 1 and sim.clock > render_time:
			# Replay ends on the last complete pose. At high refresh rates
			# hold it until the next tick instead of blending backward.
			show_frame(history[-2], history[-1], accumulator * 60.)
		elif history:
			show_frame(history.back(), history.back(), 0.)
	if !tracked_camera:
		camera(dt)
	ignition.begin(cam.global_transform)
	for i in bots.size():
		fx[i].visible = exiting <= 0
		if exiting <= 0:
			fx[i].render(bots[i], poses[i], render_time, cam.global_position)
	ignition.finish()
	if ignition.light.w > light_level:
		set_light(ignition.light, ignition.hue)
	if suit:
		suit.show_suits(bots, render_time, cam.global_position, exiting > 0.)
	if history.is_empty() and !tracked_camera and (delay > 0. or suit or cut <= 0.):
		referee.introduce(delay, cam)
	if exiting > 0.:
		if !tracked_camera:
			referee.escort(exiting, bots[1 - sim.result], cam)
		render_time = sim.clock + exiting
		wear.coast(render_time, foley)
		wear.seek(render_time)
	impacts.render(wear, render_time, cam, sound)
