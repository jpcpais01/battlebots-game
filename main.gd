extends Node3D
const WorkshopLight = ["ff922e", "23f5ff", "ffc344", "bf62ff", "", "ff4251", "35ffa6"]
const Outdoor = preload("res://venues/outdoor.gd")
const Hall = preload("res://hall.gd")
const Chassis = preload("res://chassis.gd")
const Spec = preload("res://spec.gd")
const Broadcast = preload("res://broadcast.gd")
const Globe = preload("res://globe.gd")
const Finisher = preload("res://finisher.gd")
const UI = preload("res://hud.gd")
const Voice = preload("res://voice.gd")
var voice = Voice.new()
const Sound = preload("res://audio.gd")
var cam = Camera3D.new()
var hero
var garage
var island
var gallery
var beach = true
var call_time = -1.
var profile = false
var lighting = preload("res://ground.gd").new()
var arena
var globe
var hud
var updater = Engine.get_singleton("GameUpdates") if Engine.has_singleton("GameUpdates") else null
var update_status := ""
var update_poll := 0.
var audio
var time = 0.
var page = "home"
var shop_from = "home"
var slot = 0
var preview = 0
var factory = false
var finisher = 0
var selecting_finisher = false
var skins = preload("res://skin_book.gd").new()
var commentary = true
var paint = 0
var bot_name = 0
var coins = 1200
var wins = 0
var fights = 0
var parts = Spec.standard.duplicate()
var owned = [1, 1, 1, 1, 1, 1]
var unlock = false
var runs = [0, 0, 0, 0, 0]
var cups = [0, 0, 0, 0, 0]
var cup = 0
var round_no = 0
var match_type = ""
var boost = 0
var foe = 1
var roster = []
var result_roster = []
var pending_reward := false
var walkout_pending := false
var lineup = []
var bout
var paused = false
var payout = 0
var fade = 1.
var rotation_target = -.46
var garage_fit = 1.
var notice = ""
var bubble = 0.
var rng_seed = 0
const LightMode = preload("res://ar_illumination.gd").Mode
var scale_3d = 1.
var full_detail = true
var smoothing = true
var ar_light = LightMode.FULL
var quiet = false
const AR = preload("res://ar_view.gd")
var ar
var location_id := 0
var selecting_venue := false
var choosing = ""
const Duel = preload("res://duel.gd")
var room
var digits := ""
var room_note := ""
var room_round := 0
var corner := 0
var ar_tracking = false
var view_origin = "home"

const SAVE = "user://career.cfg"
const BACKUP = "user://career.previous"
var valid_save := false


func _ready():
	get_tree().auto_accept_quit = false
	get_tree().quit_on_go_back = false
	audio = Sound.new()
	add_child(audio)
	add_child(voice)
	voice.recognized.connect(
		func(index):
			if page == "fight" and !paused and bout.slow < 0 and bout.delay <= 0 and bout.sim.result == -1:
				action("coach/" + str(index))
	)
	voice.learned.connect(func(): audio.play("call", -12))
	var cfg = ConfigFile.new()
	valid_save = read_profile(cfg, SAVE)
	if valid_save or read_profile(cfg, BACKUP):
		for key in cfg.get_section_keys("pilot"):
			if key in fields:
				var value = cfg.get_value("pilot", key)
				if valid_field(key, value):
					set(key, value)
		# Older saves stored the entire preset as a single resolution scale.
		scale_3d = .77 if scale_3d == .77 else 1.
		var native = scale_3d == 1.
		if !cfg.has_section_key("pilot", "full_detail") or typeof(full_detail) != TYPE_BOOL:
			full_detail = native
		if !cfg.has_section_key("pilot", "smoothing") or typeof(smoothing) != TYPE_BOOL:
			smoothing = native
		if !cfg.has_section_key("pilot", "ar_light") or typeof(ar_light) != TYPE_INT or !LightMode.values().has(ar_light):
			ar_light = LightMode.FULL if native else LightMode.SOFT
		if typeof(boost) != TYPE_INT or boost < 0 or boost > 2:
			boost = 0
		skins.restore(cfg)
		if typeof(finisher) != TYPE_INT or finisher < 0 or finisher >= Finisher.NAMES.size():
			finisher = 0
	audio.commentary_enabled = commentary
	audio.enabled = !quiet
	AudioServer.set_bus_mute(0, quiet)
	configure_quality()
	add_child(cam)
	add_child(lighting)
	garage = Hall.new().hangar()
	add_child(garage)
	arena = build_arena()
	add_child(arena)
	globe = Globe.new()
	add_child(globe)
	rebuild()
	hud = UI.new()
	hud.game = self
	get_viewport().size_changed.connect(hud.queue_redraw)
	add_child(hud)
	go("home")
	fade = 1.


const fields = [
	"location_id",
	"finisher",
	"boost",
	"beach",
	"commentary",
	"paint",
	"bot_name",
	"coins",
	"wins",
	"fights",
	"parts",
	"owned",
	"unlock",
	"runs",
	"cups",
	"cup",
	"quiet",
	"scale_3d",
	"full_detail",
	"smoothing",
	"ar_light"
]


func valid_field(key, value):
	var initial = get(key)
	if typeof(initial) != typeof(value):
		return false
	match key:
		"location_id":
			return value >= 0 and value < Outdoor.NAMES.size()
		"parts", "owned", "runs", "cups":
			if value.size() != initial.size():
				return false
			for i in value.size():
				if typeof(value[i]) != TYPE_INT or value[i] < 0:
					return false
				if key == "parts" and value[i] not in (Spec.GLOVES if i == 4 else Spec.FACTORIES):
					return false
				if key == "runs" and value[i] > 2:
					return false
		"bot_name":
			return value >= 0 and value < Spec.names.size()
		"cup":
			return value >= 0 and value < Spec.cups.size()
		"paint":
			return value >= 0 and value < Spec.paints.size()
		"coins", "wins", "fights":
			return value >= 0
	return true


func read_profile(cfg, path):
	cfg.clear()
	if cfg.load(path) != OK or !cfg.has_section("pilot"):
		return false
	# Legacy partial profiles are valid. A malformed kit, however, cannot
	# safely index the assembly tables. Prefer the previous complete save.
	return !cfg.has_section_key("pilot", "parts") or valid_field("parts", cfg.get_value("pilot", "parts"))


func save():
	var cfg = ConfigFile.new()
	for key in fields:
		cfg.set_value("pilot", key, get(key))
	skins.store(cfg)
	# Keep the current generation readable until the entire replacement
	# has been written. Never rotate a corrupt profile over a good backup.
	var pending = SAVE + ".new"
	var error = cfg.save(pending)
	if error != OK:
		return error
	if FileAccess.get_file_as_string(pending) != cfg.encode_to_text():
		return ERR_FILE_CANT_WRITE
	var dir = DirAccess.open("user://")
	if valid_save and FileAccess.file_exists(SAVE):
		error = dir.copy(SAVE, BACKUP + ".new")
		if error != OK:
			return error
		error = dir.rename(BACKUP + ".new", BACKUP)
		if error != OK:
			return error
	error = dir.rename(pending, SAVE)
	if error == OK:
		valid_save = true
		pending_reward = false
	return error


func graphics_preset():
	if full_detail and scale_3d == 1. and smoothing and ar_light == LightMode.FULL:
		return "Full"
	if !full_detail and scale_3d == .77 and !smoothing and ar_light == LightMode.SOFT:
		return "Eco"
	return "Custom"


func set_graphics(option, index):
	var old_detail = full_detail
	match option:
		"quality", "preset":
			full_detail = graphics_preset() != "Full" if option == "quality" else index == 0
			scale_3d = 1. if full_detail else .77
			smoothing = full_detail
			ar_light = LightMode.FULL if full_detail else LightMode.SOFT
		"resolution":
			scale_3d = 1. if index == 0 else .77
		"detail":
			full_detail = index == 0
		"smoothing":
			smoothing = index == 0
		"ar_light":
			if !LightMode.values().has(index):
				return
			ar_light = index
	configure_quality()
	if old_detail != full_detail:
		replace_arena()
		rebuild()
	if save() != OK:
		tell("Could not save graphics settings")


func build_arena():
	if !location_id:
		return Hall.new().arena(full_detail)
	return Outdoor.new().build(location_id, full_detail)


func replace_arena():
	var old_arena = arena
	arena = build_arena()
	arena.visible = old_arena.visible
	add_child(arena)
	old_arena.hide()
	old_arena.queue_free()


func sync_venue_light():
	lighting.venue_light = arena.location_id if arena.visible and !ar else 0
	RenderingServer.global_shader_parameter_set(&"venue_light", lighting.venue_light)
	RenderingServer.global_shader_parameter_set(&"ring_lights", Vector3.ZERO)


func configure_quality():
	RenderingServer.global_shader_parameter_set(&"economy", !full_detail)
	get_viewport().scaling_3d_scale = scale_3d
	get_viewport().msaa_3d = Viewport.MSAA_2X if smoothing else Viewport.MSAA_DISABLED


func rebuild():
	var return_to_beach = island and island.visible
	if return_to_beach:
		island.leave(garage)
	if hero:
		hero.visible = false
		hero.queue_free()
	hero = Chassis.new()
	garage.add_child(hero)
	var kit = parts.duplicate()
	if page == "shop":
		kit[slot] = preview
	elif factory:
		kit.fill(preview)
	hero.build(kit, paint, full_detail)
	hero.apply_skin(skins.selected if page == "skins" else skins.equipped)
	var frame = kit[1]
	var crown = Spec.neck[frame] + [.196, .255, .182, .352, 0., .205, .211][kit[0]]
	if frame == 1:
		crown = maxf(crown, 1.055)
	var total = hero.stats[5] / 192. * (.37 + crown + Spec.idle_height[kit[5]] * Spec.leg_scale[kit[5]])
	garage_fit = clampf(total / 2.54, .966, 1.30)
	hero.rotation.y = rotation_target
	Hall.mist(
		hero.head,
		Vector3(0, .047, [.219, .264, .216, .19, 0., .231, .236][kit[0]]),
		Color(WorkshopLight[kit[0]], .44),
		.52,
		.194
	)
	if return_to_beach:
		island.enter(hero)
		island.pose(cam, -1., 0.)


func leave_room():
	if room:
		room.close()
		room = null
	corner = 0
	digits = ""
	room_note = ""


func room_menu(view = "duel"):
	leave_room()
	# A fresh invite must not be interpreted as a rematch on the results screen.
	if page == "result":
		go("home")
	selecting_venue = false
	choosing = view
	fade = .22


func enter_room(invite = ""):
	room_menu("lobby")
	room = Duel.new()
	room_round = 0
	room.open(Duel.profile(self), invite)
	corner = room.side


func network(dt):
	if page == "fight":
		var hold = paused or (ar != null and !ar_tracking and ar.started)
		if room.held != hold:
			room.held = hold
			room.pulse = 0.
	room.poll(dt)
	if room.error:
		if page == "result":
			return
		if page == "fight" and room.confirmed():
			# The other player may skip the final replay and leave first.
			room.peer_held = false
			room.peer_ready = true
			return
		var why = room.error
		if page == "fight":
			go("home")
		room_menu()
		room_note = why
		return
	if page == "result":
		if room.again and room.peer_again:
			room.reset_round()
		if room_round < room.round_id:
			room_round = room.round_id
			go("home", true)
			choosing = "lobby"


func match_audio():
	# Pause and tracking loss are independent holds. Releasing one should
	# never start a mic, count or commentary while another is still active.
	var remote_hold = room != null and (!room.peer_ready or room.peer_held or room.blocked > .44)
	var hold = paused or (ar != null and !ar_tracking) or remote_hold
	if hold:
		if !audio.paused:
			voice.stop()
			audio.coach_listening = false
			audio.pause_match(true)
		return
	if !audio.paused and !walkout_pending:
		return
	audio.pause_match(false)
	if walkout_pending:
		walkout_pending = false
		if !bout.entrance:
			audio.play("walkout", -9.)
		audio.reaction(.68)
	if voice.enabled and bout.sim.result < 0:
		voice.begin(-1)


func play_duel(dt):
	if !room.ready:
		room.ready = true
		room.pulse = 0.
	if !room.peer_ready or room.peer_held or room.held:
		match_audio()
		return
	if room.limit <= room.tick and room.local_result < 0:
		room.blocked += dt
	else:
		room.blocked = 0.
	match_audio()
	# Drift correction is deliberately small. The fixed step never changes.
	var drift = clampf((room.peer_tick - room.tick) * .006, -.04, .055)
	bout.update(dt * (1. + drift))


func go(next, keep_room = false):
	if page == "updates" and next != "updates":
		updater.cancel()
		update_status = ""
	if page == "result" and pending_reward:
		save()
	if room and next == "home" and !keep_room:
		leave_room()
	selecting_finisher = false
	profile = false
	call_time = -1.
	if island and island.visible:
		island.leave(garage)
	selecting_venue = false
	choosing = ""
	if page == "skins":
		hero.reparent(garage, false)
		hero.visible = true
		hero.position = Vector3.ZERO
		gallery.spool.stop()
		gallery.visible = false
		skins.reset()
		hero.apply_skin(skins.equipped)
	if ar and next != "fight":
		close_ar()
	if next == "shop" and page != "shop":
		shop_from = page
	voice.stop()
	voice.hint = ""
	audio.coach_listening = false
	if (page == "shop" and next != "shop") or factory:
		factory = false
		page = next
		rebuild()
	page = next
	fade = .54
	bubble = 0.
	if pending_reward and page != "result":
		tell("Unsaved rewards · Free up space")
	paused = false
	var holiday = page == "home" and beach
	garage.visible = !holiday and page in ["home", "garage", "shop", "settings", "graphics", "voice", "updates"]
	var summit = page in ["fight","result"] and match_type == "sky"
	RenderingServer.global_shader_parameter_set(&"summit_light", summit)
	arena.visible = page in ["fight", "result"] and !summit
	sync_venue_light()
	lighting.visible = garage.visible or arena.visible or page == "skins" or summit
	if !lighting.visible:
		lighting.trim_slots(0)
	if !arena.visible:
		Chassis.Forge.alloy.set_shader_parameter("flash", Vector4.ZERO)
	globe.visible = page == "world"
	audio.scene("beach" if holiday else page)
	if page != "fight" and page != "result" and bout:
		if bout.entrance:
			arena.people.set_shader_parameter("tunnels",false)
			arena.surface.set_shader_parameter("procession",Vector2.ZERO)
		bout.queue_free()
		bout = null
	if page == "skins":
		if !gallery:
			gallery = preload("res://skyline.gd").new().setup()
			add_child(gallery)
		skins.reset()
		if !skins.selected:
			skins.selected = 20
		hero.apply_skin(skins.selected)
		hero.reparent(gallery, false)
		gallery.visible = true
		rotation_target = -.34
		hero.rotation.y = rotation_target
		gallery.update(self, 0.)
	elif holiday:
		if !island:
			island = preload("res://holiday.gd").new().setup()
			add_child(island)
		island.enter(hero)
		island.pose(cam, -1., 0.)
	elif garage.visible:
		cam.fov = 32.
		cam.position = Vector3(0, 1.87, 6.3)
		cam.look_at(Vector3(0, 1.36, 0))
		rotation_target = -.46
	elif globe.visible:
		cam.fov = 34.
		cam.position = Vector3(0, 0, 5.91)
		cam.look_at(Vector3.ZERO)


func tell(msg):
	notice = msg
	bubble = 2.15


func has_part(i, j):
	return (i == 4 and j == Spec.FLARE) or unlock or (owned[i] & (1 << j)) != 0


func set_owned(maker):
	var count = 0
	for i in 6:
		if has_part(i, maker):
			count += 1
	return count


func draw_teams():
	var pool = range(Spec.names.size())
	pool.erase(bot_name)
	pool.shuffle()
	roster = [bot_name, pool[0], pool[1], pool[2]]
	lineup = [parts.duplicate()]
	# Distinct factory silhouettes even when the player's build is mixed.
	var factories = Spec.FACTORIES.duplicate()
	factories.erase(parts[1])
	factories.shuffle()
	for i in 3:
		lineup.append(Spec.rival_kit(parts, factories[i]))


func start(kind, in_room = false):
	walkout_pending = false
	view_origin = "world" if kind == "cup" else "home"
	match_type = kind
	if bout:
		bout.visible = false
		bout.queue_free()
	foe = (bot_name + 1 + randi() % (Spec.names.size() - 1)) % Spec.names.size()
	var ink = (paint + 1 + randi() % (Spec.paints.size() - 1)) % Spec.paints.size()
	if paint in [0, 4] and ink in [0, 4]:
		ink = 1
	var opponent = Spec.rival_kit(parts, Spec.FACTORIES[(cup + round_no) % Spec.FACTORIES.size()] if kind == "cup" else -1, round_no)
	if kind == "cup":
		foe = (cup * 2 + round_no + 1) % Spec.names.size()
		if foe == bot_name:
			foe = (foe + 1) % Spec.names.size()
	# The venue is local presentation. Never change room seeds or floor dimensions.
	if kind != "sky" and arena.location_id != location_id:
		replace_arena()
	arena.set_event(
		Spec.venues[cup] if kind == "cup" else "2 V 2" if kind == "team" else "1 V 1",
		["28b2e8", "e56d21", "df2950", "1dbd92", "714eef"][cup] if kind == "cup" else "41729d"
	)
	rng_seed = randi()
	var kits = [parts, opponent]
	var inks = [paint, ink]
	if kind == "duel":
		var pair = room.entries
		kits = [pair[0].slice(0,6), pair[1].slice(0,6)]
		inks = [pair[0][7], pair[1][7]]
		foe = pair[1-corner][6]
		rng_seed = room.match_seed + room.round_id
	if kind == "team":
		if lineup.is_empty() or lineup[0] != parts or roster[0] != bot_name:
			draw_teams()
		kits = lineup
		inks = [paint, 4, 1 if paint != 1 else 3, 2]
		foe = roster[1]
	bout = Broadcast.new(cam, audio, arena, kits, inks, rng_seed, full_detail, boost if kind == "sky" else -1)
	if kind == "duel":
		bout.duel = room
		# AR and arena always simulate the same footprint, even on fallback.
		bout.sim.fence_radius = Spec.ROOM_FENCE
		bout.wear.fence_radius = Spec.ROOM_FENCE
		for i in 2:
			bout.sim.finishers[i] = room.entries[i][9]
			bout.bots[i].apply_skin(room.entries[i][8])
	else:
		bout.sim.finishers[0] = finisher
		bout.bots[0].apply_skin(skins.equipped)
	add_child(bout)
	go("fight")
	if in_room:
		ar = AR.new()
		add_child(ar)
		arena.visible = false
		sync_venue_light()
		bout.tracked_camera = true
		bout.referee.visible = false
		bout.visible = false
		lighting.visible = false
		audio.pause_match(true)
		ar.open(ar_light)
	elif kind not in ["sky", "team", "duel"]:
		bout.open_gates()
	bout.update(0.)
	if !in_room:
		walkout()


func walkout():
	walkout_pending = true
	match_audio()


func close_ar():
	ar.close()
	ar.queue_free()
	ar = null
	ar_tracking = false
	cam.set_perspective(36., .05, 4000.)
	bout.visible = true
	arena.visible = !bout.suit
	sync_venue_light()
	lighting.visible = true
	bout.return_to_arena()


func switch_to_arena():
	var opening = !ar.started
	close_ar()
	fade = .45
	if opening:
		walkout()
	else:
		match_audio()


func track_room(dt):
	var tracking = ar_tracking
	ar.poll(cam, dt)
	var locked = ar.state == AR.State.LOCKED
	ar_tracking = locked
	bout.visible = locked or ar.ready_to_place()
	lighting.visible = bout.visible
	if locked and !ar.started:
		ar.started = true
		walkout()
	elif locked != tracking:
		match_audio()
	return locked


func finish():
	if page != "fight":
		return
	if match_type == "team":
		result_roster = roster.duplicate()
	var won = bout.sim.result == corner
	if room:
		# Friendly matches never mutate progression or award currency.
		payout = 0
		go("result")
		audio.play("win" if won else "loss", -8.)
		return
	fights += 1
	if won:
		wins += 1
	payout = 185 if won else 65
	if match_type == "cup" and won:
		round_no += 1
		payout += 105 + cup * 25
		if round_no == 3:
			cups[cup] += 1
			payout += 500
	if match_type == "cup":
		runs[cup] = round_no if won and round_no < 3 else 0
	coins += payout
	pending_reward = save() != OK
	go("result")
	audio.play(("cup" if match_type == "cup" and round_no == 3 else "win") if won else "loss", -8.)


func back():
	if selecting_venue:
		selecting_venue = false
		hud.queue_redraw()
		return
	if selecting_finisher:
		selecting_finisher = false
		hud.queue_redraw()
		return
	if call_time >= 0. or profile:
		profile = false
		call_time = -1.
		if island:
			island.ringtone.stop()
		hud.queue_redraw()
		return
	hud.queue_redraw()
	if hud.notes:
		hud.close_notes()
		return
	if choosing in ["duel", "join", "lobby"]:
		room_menu("quick" if choosing == "duel" else "duel")
		return
	if choosing:
		choosing = "quick" if choosing in ["sky", "team"] else ""
		return
	if ar and ar.matching:
		ar.illumination.override_light = ar.previous_light
		ar.matching = false
		return
	if ar and !ar.started:
		# There is no simulation to rewind before AR placement. Keep an
		# existing pairing so Back lets either player change their view.
		if room and !room.ready:
			go("home", true)
			choosing = "lobby"
		else:
			go(view_origin)
		return
	if ar and ar.state != AR.State.LOCKED:
		switch_to_arena()
		return
	match page:
		"fight":
			paused = !paused
			match_audio()
			if bout.entrance:
				bout.entrance.score.stream_paused = paused or !audio.enabled
		"voice", "graphics", "updates":
			go("settings")
		"shop":
			go(shop_from)
		"skins":
			if skins.confirming:
				skins.confirming = false
			elif skins.reveal > 0.:
				skins.reveal = 0.
				gallery.spool.stop()
				hero.rotation.y = rotation_target
				audio.play("reveal", -15.)
			elif skins.last_pull:
				skins.last_pull = 0
			else:
				go("home")
				return
			gallery.update(self, 0.)
		"result":
			leave_room()
			go("world" if match_type == "cup" else "home")
		"home":
			go("settings")
		_:
			go("home")


func open_case():
	if !skins.confirming or skins.owned == skins.ALL:
		return
	skins.confirming = false
	var cost = skins.price()
	if coins < cost:
		tell("Fight to earn more credits")
		return
	var prize = skins.pick()
	if !prize:
		return
	var previous = skins.owned
	var prior_finish = skins.equipped
	skins.owned |= 1 << (prize - 1)
	if !previous:
		skins.equipped = prize
	coins -= cost
	# Persist the award before revealing it. A suspended app cannot lose
	# the prize or charge a second time when the animation resumes.
	if save() != OK:
		skins.owned = previous
		skins.equipped = prior_finish
		coins += cost
		tell("Unable to save. Credits returned.")
		return
	skins.selected = prize
	skins.last_pull = prize
	skins.reveal = skins.SHOW
	hero.apply_skin(prize)
	rotation_target = -.29
	gallery.update(self, 0.)
	if audio.enabled:
		gallery.spool.play()


func install_part(maker, buy):
	if maker not in Spec.FACTORIES and !(slot == 4 and maker == Spec.FLARE):
		return
	var cost = 0 if has_part(slot, maker) else Spec.price(slot, maker)
	if cost and !buy:
		preview = maker
		audio.play("select", -15.)
		go("shop")
		rebuild()
		return
	if cost > coins:
		audio.play("error", -12.)
		tell("Fight to earn more credits")
		return
	var previous = parts[slot]
	var inventory = owned[slot]
	if cost:
		coins -= cost
		owned[slot] |= 1 << maker
	parts[slot] = maker
	if save() != OK:
		coins += cost
		owned[slot] = inventory
		parts[slot] = previous
		audio.play("error", -12.)
		tell("Unable to save. Try again.")
		return
	if cost:
		audio.play("buy", -12.)
	if page != "shop":
		rebuild()
	audio.play("fit", -10., 1.1 - .04 * slot)
	tell("Part equipped")


func action(id):
	hud.queue_redraw()
	audio.interface(id.get_slice("/", 0))
	var idx = int(id.get_slice("/", 1)) if "/" in id else 0
	match id.get_slice("/", 0):
		"retry_save":
			if page == "result" and pending_reward:
				tell("Rewards saved" if save() == OK else "Free up space and retry")
		"finishers":
			selecting_finisher = page == "garage"
		"finisher":
			if selecting_finisher and idx >= 0 and idx < Finisher.NAMES.size():
				var previous = finisher
				finisher = idx
				selecting_finisher = false
				if save() != OK:
					finisher = previous
					tell("Could not save finisher")
		"back", "inspect", "leave_updates":
			back()
		"background":
			beach = !beach
			go("home")
			save()
		"profile":
			profile = true
		"play":
			if beach:
				call_time = 0.
				if audio.enabled:
					island.cue()
			else:
				choosing = "quick"
		"answer":
			if call_time >= 0.:
				island.ringtone.stop()
				call_time = -1.
				choosing = "quick"
				fade = .27
		"updates":
			if page == "settings" and updater:
				go("updates")
				updater.check()
				update_status = updater.status()
		"update_retry", "update_download", "update_install":
			if page != "updates" or updater == null:
				return
			match id:
				"update_retry":
					updater.check()
				"update_download":
					updater.download()
				"update_install":
					if save() != OK:
						tell("Unable to save. Free up space and retry.")
						return
					updater.install()
			update_status = updater.status()
		"notes":
			if page == "home" and !choosing:
				hud.open_notes()
		"home", "world", "garage", "settings", "graphics", "voice":
			go(id)
		"skins":
			if page == "home":
				go("skins")
		"swatch":
			if page == "skins" and !skins.confirming and !skins.last_pull and idx >= 0 and idx <= skins.COUNT:
				skins.selected = idx
				skins.reveal = 0.
				skins.last_pull = 0
				hero.apply_skin(idx)
		"finish":
			if page == "skins" and !skins.confirming and skins.reveal <= 0. and skins.has(skins.selected):
				var previous = skins.equipped
				if previous == skins.selected:
					return
				skins.equipped = skins.selected
				if save() != OK:
					skins.equipped = previous
					tell("Unable to save. Try again.")
					return
				audio.play("fit", -10.)
		"case":
			if page == "skins" and !skins.last_pull and skins.owned != skins.ALL:
				skins.confirming = true
				gallery.update(self, 0.)
		"claim":
			if page == "skins":
				open_case()
		"commentary":
			commentary = !commentary
			audio.commentary_enabled = commentary
			save()
		"train":
			voice.begin(idx)
		"clear":
			voice.remove()
		"listen":
			voice.stop()
			voice.enabled = !voice.enabled and voice.complete()
			voice.save()
		"shop":
			preview = parts[slot]
			go("shop")
		"duel":
			room_menu()
		"host":
			enter_room()
		"join":
			room_menu("join")
		"digit":
			if choosing == "join" and digits.length() < 8 and idx in range(10):
				digits += str(idx)
		"clear_pin":
			digits = ""
		"erase":
			digits = digits.left(-1)
		"connect":
			if choosing == "join" and digits.length() == 8:
				enter_room(digits)
		"ringside", "tabletop":
			if choosing == "lobby" and room and room.paired():
				start("duel", id == "tabletop")
		"rematch":
			if room and page == "result":
				if room.error:
					leave_room()
					go("home")
					room_menu()
				else:
					room.again = true
					room.pulse = 0.
		"fight", "again", "cup":
			fade = .32
			choosing = "quick" if id == "fight" else match_type if id == "again" else "cup"
		"venues":
			selecting_venue = choosing in ["quick", "cup", "team", "lobby"]
		"stage":
			if selecting_venue and valid_field("location_id", idx) and id == "stage/" + str(idx):
				selecting_venue = false
				location_id = idx
				fade = .18
				if save() != OK:
					tell("Could not save arena preference")
		"team", "shuffle":
			if choosing in ["quick", "team"]:
				draw_teams()
				choosing = "team"
				fade = .22
		"sky":
			if choosing == "quick":
				choosing = "sky"
				fade = .22
		"boost":
			if choosing == "sky" and idx in [0,1,2]:
				boost = idx
		"deploy", "sky_ar":
			if choosing == "sky":
				save()
				start("sky", id == "sky_ar")
		"normal", "augmented":
			if choosing in ["quick", "cup", "team"]:
				if choosing == "cup":
					round_no = runs[cup]
				start(choosing, id == "augmented")
		"match_shadow":
			if paused and ar and ar.illumination.mode != LightMode.SOFT:
				ar.previous_light = ar.illumination.override_light
				ar.stroke = Vector3.INF
				ar.tip = Vector3.INF
				ar.matching = true
		"auto_light", "apply_light":
			if ar and ar.matching:
				if id == "auto_light":
					ar.illumination.override_light = Vector3.ZERO
				ar.matching = false
		"arena":
			if ar:
				switch_to_arena()
		"size", "distance", "height":
			if ar:
				ar.adjust(id.get_slice("/", 0), idx)
		"place":
			if ar and ar.ready_to_place():
				ar.place = true
		"retry":
			if ar and !ar.started:
				var retry = AR.new()
				retry.size_index = ar.size_index
				retry.local_index = ar.local_index
				retry.distance_index = ar.distance_index
				retry.height_index = ar.height_index
				ar.close()
				ar.queue_free()
				ar = retry
				ar_tracking = false
				bout.visible = false
				lighting.visible = false
				add_child(ar)
				ar.open(ar_light)
		"venue", "pin":
			cup = idx
			save()
		"sets":
			factory = !factory
			preview = parts[1] if factory else parts[slot]
			rebuild()
		"setpreview":
			preview = idx
			rebuild()
			audio.preview(idx)
		"fitset":
			if factory and preview in Spec.FACTORIES and set_owned(preview) == 6:
				var previous = parts.duplicate()
				parts.fill(preview)
				if save() != OK:
					parts = previous
					tell("Unable to save. Try again.")
					return
				audio.play("fit", -8.)
				tell(Spec.makers[preview] + " equipped")
		"findpart":
			for i in 6:
				if !has_part(i, preview):
					slot = i
					go("shop")
					break
		"slot":
			slot = idx
			preview = parts[slot]
			if page == "shop" or factory:
				factory = false
				rebuild()
		"equip":
			install_part(idx, false)
		"preview":
			preview = idx
			rebuild()
		"buy":
			install_part(preview, true)
		"paint":
			var previous = paint
			var skin = skins.equipped
			skins.equipped = 0
			paint = idx
			if save() != OK:
				paint = previous
				skins.equipped = skin
				tell("Unable to save. Try again.")
				return
			if skin:
				tell("Base paint applied. Restore in Skins.")
			rebuild()
		"name":
			var previous = bot_name
			bot_name = (bot_name + 1) % Spec.names.size()
			if save() != OK:
				bot_name = previous
				tell("Unable to save. Try again.")
		"sound":
			quiet = !quiet
			audio.enabled = !quiet
			AudioServer.set_bus_mute(0, quiet)
			audio.play("select", -14.)
			save()
		"quality", "preset", "resolution", "detail", "smoothing", "ar_light":
			if page != "fight" and page != "result":
				set_graphics(id.get_slice("/", 0), idx)
		"unlock":
			var previous = parts.duplicate()
			unlock = !unlock
			if !unlock:
				for j in 6:
					if !has_part(j, parts[j]):
						parts[j] = 0
			if save() != OK:
				unlock = !unlock
				parts = previous
				tell("Unable to save. Try again.")
			elif !unlock:
				rebuild()
		"coach":
			if page != "fight" or (ar and !ar_tracking) or idx not in [0,1,2]:
				return
			if !bout or bout.entrance or paused or bout.slow >= 0. or bout.sim.result >= 0:
				return
			if !bout.sim.team and (bout.sim.count or bout.sim.fighters[corner].down > .18 or bout.sim.fighters[corner].rest > .1):
				return
			if room:
				if !room.peer_ready or room.peer_held or room.blocked > .44 or bout.delay > 0.:
					return
				room.pending = idx
				room.pulse = 0.
			else:
				bout.sim.call_coach(["Attack", "Defend", "Head"][idx])
			audio.play(["attack", "defend", "head"][idx], -11., 1., 0., 3)
		"skip":
			if bout.entrance and !paused:
				bout.start_round()
				fade = .22
			else:
				bout.end_replay()


func _notification(what):
	if (
		what == NOTIFICATION_APPLICATION_PAUSED
		or what == NOTIFICATION_WM_GO_BACK_REQUEST
		or what == NOTIFICATION_WM_CLOSE_REQUEST
	):
		if hud:
			if what == NOTIFICATION_APPLICATION_PAUSED:
				voice.stop()
				voice.hint = ""
			save()
			if what == NOTIFICATION_WM_GO_BACK_REQUEST:
				back()
			elif what == NOTIFICATION_APPLICATION_PAUSED and page == "fight" and (!ar or ar.started):
				paused = true
				match_audio()
				if room:
					network(0.)
		if what == NOTIFICATION_WM_CLOSE_REQUEST:
			get_tree().quit()


func _process(dt):
	# Idle hangar menus keep their draw commands until state changes.
	if room:
		network(dt)
	var redraw = room != null or fade > 0 or bubble > 0 or page in ["fight", "world", "voice"]
	if page == "updates":
		update_poll -= dt
		if update_poll <= 0.:
			update_poll = .1
			var latest = updater.status()
			if latest != update_status:
				update_status = latest
				redraw = true
	dt = minf(dt, .12)
	time += dt
	bubble -= dt
	fade = move_toward(fade, 0., dt * 2.7)
	if island and island.visible:
		if call_time >= 0.:
			var previous = call_time
			call_time += dt
			if previous < island.PICKUP and call_time >= island.PICKUP:
				audio.play("select", -13., 1.21)
			if previous < 3.92 and call_time >= 3.92:
				audio.play("fit", -16., 1.46)
			redraw = true
			if call_time >= island.END:
				call_time = -1.
				choosing = "quick"
				fade = .3
		island.pose(cam, island.END if choosing else call_time, dt)
	elif page == "skins":
		if skins.reveal > 0.:
			redraw = true
			var before = skins.SHOW - skins.reveal
			skins.reveal = move_toward(skins.reveal, 0., dt)
			var after = skins.SHOW - skins.reveal
			if before < skins.OPEN and after >= skins.OPEN:
				audio.play("fit", -10., .74)
				audio.play("spray", -21., .79)
			if before < 1.89 and after >= 1.89:
				audio.play("reveal", -14., 1.1 - skins.RARITY[skins.selected] * .063)
		gallery.update(self, dt)
	elif garage.visible:
		hero.rotation.y = lerp_angle(hero.rotation.y, rotation_target, 1. - exp(-12. * dt))
		hero.pose({}, time)
		var customizing = page in ["garage", "shop"]
		var fit = garage_fit * (1.062 if customizing else 1.)
		var scale_cam = lerpf(cam.position.z / 6.3, fit, 1. - exp(-9. * dt))
		cam.position = Vector3(0, 1.87, 6.3 * scale_cam)
		cam.look_at(Vector3(0, (1.219 if customizing else 1.32) * scale_cam, 0))
	elif page == "world":
		var size = get_viewport().get_visible_rect().size
		globe.position.x = -.166 * size.x / size.y * 3.59
		globe.orient(cup, dt)
	elif page == "fight" and (!ar or track_room(dt)) and !paused:
		# Reserve the score and coach strips plus any phone safe-area inset.
		bout.frame_margin = clampf((114. + hud.my) / hud.h, Broadcast.BASE_MARGIN, .205)
		audio.coach_listening = voice.listening
		if room:
			play_duel(dt)
		else:
			bout.update(dt)
		if bout.sim.result >= 0 and voice.listening:
			voice.stop()
		if bout.completed and (!room or room.confirmed()):
			finish()
	if garage.visible or page == "skins":
		lighting.redraw(cam, [hero], true, !full_detail)
	elif ar and bout.visible:
		lighting.redraw(cam, bout.bots, false, !full_detail, null, ar.illumination, bout.stretch, bout.wear.debris)
	elif bout and !paused and (arena.visible or (bout.suit and page in ["fight","result"])):
		lighting.redraw(cam, bout.bots, false, !full_detail, bout.referee, null, bout.stretch, bout.wear.debris, bout.suit != null)
	if bout and bout.entrance:
		bout.entrance.score.stream_paused = paused or !audio.enabled
	if redraw:
		hud.queue_redraw()
