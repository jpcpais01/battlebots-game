extends Control
# Newest first. Keep the whole history available on phones without a connection.
const RELEASES = [
	["1.3.0", "Inside the fight", "Watch a feint draw a guard, a shin turn aside a kick or a counter catch an opening. Bots change leads, fight for balance and use four new strikes. Powered blows have new motion and effects. Damaged armor buckles and sheds fragments. Update both phones before a private match."],
	["1.2.2", "Faces in the crowd", "Watch the front rows lean forward, follow a strike and break into cheers. Fans in all four arenas have new faces, clothing and gestures. The closest seats get extra detail in Full. Eco keeps the changing expressions and reactions."],
	["1.2.1", "In the stands", "Fans at ringside turn to follow the action, clap, film and rise to their feet. Look for festival lamps and café windows in Portugal, the observation wheel on Tokyo Bay and painted temple galleries at Tiger Ridge. The three courts have new surfaces, stairs and railings."],
	["1.2.0", "Three new arenas", "Open Play and tap Arenas. Choose the red rails and sand of Praça do Sol in Portugal, the neon waterfront of Tokyo Bay in Japan or the mountain courtyard of Tiger Ridge in Bhutan. Your choice carries over to 2v2, cups and your view of multiplayer fights. Grand Arena is still available."],
	["1.1.3", "In-game updates", "Open Settings and tap Check for Updates. See the latest Android version and file size before downloading. BattleBots checks the file and signing certificate before you approve installation in Android."],
	["1.1.2", "Keeping the action in view", "Follow all four fighters with wider team shots and a smoother return from replay. Watch kicks fold back off a block and heat fade from each dent. Matching multiplayer colors now get corner markers. Pausing holds both booths. Update both phones for private fights."],
	["1.1.1", "Back on your feet", "Watch a downed bot brace, shift its weight and reach for support between Pip’s calls. All 37 parts have new weight and durability tuning. Both players need this update for private duels."],
	["1.1.0", "Multiplayer", "Challenge a friend to a private 1v1. Create a room under Play and share your code. Bring your own bot, finish and finisher. Choose arena or AR independently, guide your own corner and vote for a rematch. Friendly fights leave your career and credits unchanged."],
	["1.0.0", "At ringside", "Watch a kick fold back off a block, a helmet turn with a hit and a fallen bot make room on the mat. In Team Fight the replay camera follows the two bots behind a decisive hit. See when each corner dealt damage on the new results chart. Look for changes to armor reflections, the crowd, the cove and the Skybreak deck."],
	["0.30.0", "Team fight", "Choose 2v2 under Play. Shuffle your teammate and rivals, then fight together in the arena or AR. Both blue bots hear your calls. Keep an eye on each count while the action continues. Eliminate both rivals or win on combined points. Skybreak now has its own AR launch for aerial duels."],
	["0.29.0", "Ringside voices", "Nathaniel calls the action, Jamal breaks down the exchanges and Jax weighs in with the numbers. All thirteen specials have dedicated calls. Listen for Pip’s new count. The booth leaves more room for the hits and the crowd."],
	["0.28.0", "Sable and Relay", "Meet two new manufacturers in Garage → Factory Sets. Sable Mantis twists guards open with Crosscut and sweeps planted legs with Reap Kick. Relay Current recovers energy with Lift Hook and drops an Axe Heel onto the body. Mix their twelve parts with your collection. Look for factory marks on the armor and part cards. During counts, watch bots shift their weight and struggle to their feet."],
	["0.27.0", "Fight night", "Quick fights and cups open with two walkouts, corner introductions and a glove touch under Pip's watch. Catch the new music, sparks and waves of light in the stands. Tap Skip to go straight to the bell."],
	["0.26.0", "Air combat", "Skybreak pilots bank, counter-launch and dive into a cross or high kick. Watch for twin Comet shots, smoke curling off the deck and a burst of thrust as a pilot brakes for landing. A late sidestep can leave the attacker wide open."],
	["0.25.0", "Skybreak", "Choose Play → Skybreak for a fight above the clouds. Boost your flight core, missile pods or leg jets before launch. Watch the pilots dive, dodge and counter on the summit platform. Your garage build stays intact."],
	["0.24.0", "Impact", "Watch a glove glance off the guard and slide along the armor. Hits snap the defender back, heavy blows carry it farther and low sweeps cut the legs out from under it. A throw now lifts the other bot into the turn."],
	["0.23.3", "Under sail", "Look across the cove for a navy hull, a sunlit cabin and a life ring on the stern. The striped sails catch the breeze and a pennant flutters above the mast."],
	["0.23.2", "Incoming tide", "Small waves roll into the cove, break into foam and leave a sheen on the sand. The sailboat rides the swell, and the ripples break up its reflection and the sunlight."],
	["0.23.1", "Closer to the cliffs", "The beach mountains have sharper rock faces and sunlit treetops. Look across the water during the call to battle to see the forest in the foothills."],
	["0.23.0", "Weight behind the swing", "Watch the hips turn before the shoulders, the knee lead a roundhouse and the guard catch a returning glove. Hooks sweep around the guard and uppercuts rise from below. Momentum now carries across combinations, with a different recovery when a strike is checked."],
	["0.22.2", "Across the bay", "Look past the sailboat for new volcanic cliffs and wooded foothills. The beach now has arching coconut palms, coral hibiscus and clusters of white frangipani. Eco keeps the same garden with simpler foliage."],
	["0.22.1", "Eyes on the fight", "Pip has a new visor and a low amber beacon. Watch for a quick smile before the bell, a focused look during the fight and a friendly send-off at the end."],
	["0.22.0", "Ringside", "A planted boot holds its ground until the knee buckles. Hard hits carry the hips back through the fall, and the mat takes the impact. Watch the opening camera sweep over a wider octagon with three tiers of fans, new lights and sponsor boards. AR keeps the same room size."],
	["0.21.0", "Taking the hit", "A hook can roll a bot over one shoulder. A heavy blow can send it sliding across the mat. Watch the feet brace and the armor buckle around the hit. In Full detail, shadows trace the actual shape of the bots. In AR, choose Full lighting to see the effect on your floor."],
	["0.20.0", "Sun and shade", "In Full or Adaptive AR lighting, strips of sunlight can cross individual armor plates. Cast shadows follow the same light and fade in the shade. If the direction looks wrong, pause and tap Match Shadow. Drag along a real shadow, then tap Apply. Auto restores the camera estimate."],
	["0.19.0", "Graphics controls", "Open Settings → Graphics to choose resolution, scene detail, edge smoothing and AR lighting separately. Full and Eco stay fixed. Only Adaptive AR lighting can simplify shadows and reduce floor sampling under load. Pause a fight to see the active settings."],
	["0.18.0", "Light and scale", "In AR, choose Mini, Table or Floor and adjust Bot Height before placing the fight. Try anything from 8 cm to 8 m. Full graphics uses the light around you to cast shadows and shade the armor. Eco keeps soft shadows at the feet."],
	["0.17.0", "Finishers", "Pick one of six finishers at the top of the Garage. Below 30% enemy HP, a clean hit can open a finishing sequence. Hard shots to the head and core have the best odds. Watch Redline unleash six quick punches and a launch uppercut. If the last strike misses, the fight goes on."],
	["0.16.0", "Last leg", "Lose a leg and the surviving boot has to spring, land and catch the weight. Watch for punches through the gaps in a broken guard. A severed leg comes away at the hip and can still get kicked across the mat."],
	["0.15.1", "Nine and rising", "Pip calls every number out loud. Listen as the crowd builds and the commentators start to worry. Get back on your feet at nine and the whole arena erupts."],
	["0.15.0", "Beat the count", "Pip counts to ten after a strike puts a bot down. Watch for a last-second push off the mat. A bot can get up on any count through nine, even after the clock runs out. Throws still have a quick recovery."],
	["0.14.1", "Off balance", "A hook can tip a bot onto one shoulder. A sweep can take the legs out first, leaving the torso upright for a beat. Watch the loose glove swing through and listen for the armor hitting the mat in slow motion."],
	["0.14.0", "Solar Flare", "Try the free Forge X fist in Garage under Fists. Your bot can brace and send a burst of fire across the gap. A guard catches the heat, a sidestep can avoid it, and smoke hangs over the point of contact."],
	["0.13.3", "The moon gate", "Visit the Skin Shop to see the new circular hotel and gardens above Pearl Bay. Turn your bot to catch the light on the glass towers and watch the skyline ripple across the water."],
	["0.13.2", "Across the lagoon", "Look past the sailboat for new volcanic peaks, sheltered valleys and palm trees on the sandbars. Sunlight catches the ridges above the lagoon, and the water picks up the shape of the islands."],
	["0.13.1", "Limestone Cove", "Follow a sailboat past forested cliffs and watch the surf roll up the beach. Tap Play for a closer look at your bot’s gold-rimmed shades, fresh coconut and carved teak table."],
	["0.13.0", "Pearl Bay in daylight", "Drag your bot in the Skin Shop to look past rooftop gardens toward the new 3D skyline. Follow the train across the bay and watch sunlight slide over the twisting glass tower. Eco mode keeps the new skyline with lighter buildings."],
	["0.12.1", "Island light", "Watch the sunlight move across the water and catch the robot’s armor. The beach has new islands, a sailboat, palm shadows and a more detailed call for battle. Brighter buttons and icons highlight the main actions. Your fight corner stays cyan and your opponent’s stays orange."],
	["0.12.0", "Follow-through", "Bots read movement as they wind up. Slip late and a punch can sail past. Clean hits carry through, while a braced guard absorbs more of the drive. Watch how a bot swings its arm and steps out to catch its weight after missing a kick."],
	["0.11.1", "Sunset over Pearl Bay", "The Skin Shop has a warmer view over the bay. Look for the sloping glass spire, the twisting tower above the air taxi pad and the last sunlight on the water."],
	["0.11.0", "Inside fighting", "Watch for a quick fake followed by a step to the side. Bots can drive a shoulder through a guard, turn a short elbow across an opening or risk a head ram. A damaged helmet makes the ram less likely. All eight powered specials are still available."],
	["0.10.0", "Pearl Bay", "The Skin Shop overlooks a new waterfront with air taxis and a working landing pad. All 20 finishes have new materials, names and helmet fittings. Your collection and equipped finish carry over. Updated factory armor, menus, capsule reveal and ringside displays."],
	["0.9.0", "Night market", "Open Skins from Home to visit the rooftop shop. Eight new designs join the original twelve. Each has a matching helmet ornament. Preview any look, open a capsule and turn your bot to inspect the prize. The first draw is free, then 250 credits each. No duplicates."],
	["0.8.1", "Every hit counts", "Fights last longer. A hard shot to the head, chest or core can end a bout while the bot still has power left. Rapid follow-ups are dangerous. Watch for knockdowns and damage to each limb. Pause to compare both sides. At the bell, clean damage and knockdowns decide the winner."],
	["0.8.0", "Beach break", "Your bot is on holiday. Tap Play to answer the battle call or tap again to skip the scene. Tap your bot’s name for stats, specials and your fight record. The landscape button switches between the beach and the hangar."],
	["0.7.4", "Cleaner AR previews", "Placement tips disappear when the bots appear. A single blue outline shows the fight area, with dashed edges where the phone estimates the surface."],
	["0.7.3", "New voices at ringside", "Three new voices call the fight with 160 lines, instant reactions and more tactical analysis. Your first free skin now equips automatically. Wraps stand out more in the garage and in fights. Choose Skins to put a wrap back on after using base paint."],
	["0.7.2", "Release history", "Tap the version on the home screen to see what changed in each build. Swipe through the full history, even offline."],
	["0.7.1", "Longer reach in local AR", "Scan nearby ground and tilt up to place a fight up to about 10 metres away. Make sure the ground stays level. Tracking now holds promising surface points longer."],
	["0.7.0", "Ringside commentary and skins", "Three commentators call strikes, explain tactics and report stats over 102 sound effects and loops. Turn commentary off in Settings. All eight specials have new movement and effects. Find 12 finishes in Garage under Skins. The first case is free, then 250 credits each with no duplicates."],
	["0.6.10", "Loose parts on the mat", "A boot can nudge a fallen part across the floor or send it spinning. Heavier parts resist the push. Replays show the same movement and shadows."],
	["0.6.9", "Weight and balance", "Hit height and direction change the way a bot falls. Hands, boots and shoulders catch the floor at different times. Heavier bots take longer to change direction. Replays wait for the landing."],
	["0.6.8", "A wave goodbye", "The losing bot waves from the elbow on the way out. A dizzy face, a sparkle and a heart float above its helmet, even if a fist came off."],
	["0.6.7", "From knockout to stretcher", "Bots brace and plant a foot to get back up. Turns, armor highlights and heel shadows follow their weight. The camera holds through powered strikes. Trails and shock waves follow replay speed, and the final replay leads straight to the stretcher."],
	["0.6.6", "More room for the fight", "Health, energy and six damage zones now sit in the top corners. Tap either body map to inspect both bots. Coaching, pause and replay controls moved to the edges."],
	["0.6.5", "Room lighting in AR", "Full graphics now use the light around you to shade armor, tint reflections and aim soft shadows. Bots can move between bright and shaded patches of the floor."],
	["0.6.4", "Far view", "Place a distant fight from a window or overlook. Adjust the estimated distance and bot height separately. FAR works best when you stay near your starting point."],
	["0.6.3", "Earlier surface previews", "Preview a full-size fight on a partly mapped table or floor. New prompts help with dim rooms and camera movement."],
	["0.6.2", "Armor and arena", "Added more surface detail to factory armor, sharper reflections and richer lighting on the mat. Spectators and the octagon gained more detail."],
	["0.6.1", "A new look for the menus", "Redesigned the home screen, garage, shop and fight display. Preview arena and AR views before a match. See recent damage and how long each coaching call lasts."],
	["0.6.0", "Augmented reality", "Watch a fight on a real table or floor on supported Android phones. Choose a 45 cm, 90 cm or 3 m area. Walk around the action, watch replays or switch back to the arena during the same match."],
	["0.5.6", "Factory finishes", "Brushed surfaces, worn edges and shaded recesses give the four factories different finishes. New lighting brings out the details in the garage and during fights."],
	["0.5.5", "More detailed models", "Rounded out curved armor and added detail to joints and mechanical assemblies. Eco keeps lighter versions of the fighters."],
	["0.5.4", "Damage at the impact point", "Hits leave dents, torn edges and exposed wiring where they land. Detached assemblies break away from the damaged joint. Replays preserve the damage."],
	["0.5.3", "Wrist alignment", "Fists now sit in line with their forearms across mixed builds, in shop previews, during strikes and in slow motion."],
	["0.5.2", "Committed strikes", "Foot pressure, momentum and limb weight carry a strike through its path. Bots have less freedom to redirect a punch after committing to it."],
	["0.5.1", "Broadcast framing", "The camera leaves more room for boots, tall helmets and moving armor so the fight display covers less of the action."],
	["0.5.0", "A livelier octagon", "Added more detail to the ring and crowd, clearer spectator reactions and smoother broadcast shots. Improved the light on the fighters and their contact shadows."],
	["0.4.2-preview", "Movement and armor preview", "Bots plant and pivot their feet, load up strikes and recover into combinations. Guards and counters respond to contact. Clinches, throws and landings link both fighters together. New surface finishes and shadows bring out each factory’s armor."],
	["0.4.1", "Meet Pip", "A flying referee patrols the octagon, reacts to hits and knockdowns, and escorts the loser out. Pip follows the action in replays too."],
	["0.4.0", "Arena sound", "Added 78 original sounds for the garage, motors, footsteps, impacts and crowd. Contacts play from the direction of the action and repeat in slow motion."],
	["0.3.0", "Four factories", "Forge, Kite, Bastion and Vector gained distinct frames and finishes. Preview complete factory sets, fit a matching kit or mix parts. Rivals now fight with more recognizable builds."],
	["0.2.2", "Body damage displays", "Both fighters gained damage diagrams. Pause to check each part. During replays, the diagrams show the damage at that moment in the fight."],
	["0.2.1", "Armor wear", "Struck parts show torn plates, exposed joints, sparks and pressure leaks. Damage follows the affected side of the bot into replay."],
	["0.2.0", "Manufacturer specials", "Each factory added a powered fist move and leg move. New contact checks follow limbs between frames. The crowd reacts to impacts and reflections move across the armor."],
	["0.1.0", "First Android playtest", "Build a bot from six modular parts, shop with fight earnings and watch it compete in quick fights or world cups. Coach from the sidelines and watch big moments in slow motion."]
]

var offsets = PackedFloat32Array()
var scroll := 0.
var limit := 0.
var velocity := 0.
var grabbing := false
var scrubbing := false
var last_motion := 0
var grip := 0.
var content_width := 0.
var thumb := 0.
const TEXT_SIZE = 20
const COLUMN = 164.


func _ready():
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip_contents = true
	set_process(false)
	resized.connect(layout)
	layout()


func layout():
	if size.x <= COLUMN + 60 or size.y <= 0:
		return
	content_width = size.x - COLUMN - 52.
	offsets.clear()
	var y = 0.
	for release in RELEASES:
		offsets.append(y)
		var height = get_parent().normal.get_multiline_string_size(
			release[2], HORIZONTAL_ALIGNMENT_LEFT, content_width, TEXT_SIZE).y
		y += 78. + height
	limit = maxf(0., y - size.y)
	thumb = clampf(size.y * size.y / y, 44., size.y)
	move_to(scroll)
	queue_redraw()


func move_to(value):
	var next = clampf(value, 0., limit)
	if scroll != next:
		scroll = next
		queue_redraw()


func _process(dt):
	var decay = exp(-7. * dt)
	move_to(scroll + velocity * (1. - decay) / 7.)
	velocity *= decay
	if absf(velocity) < 20. or scroll <= 0. or scroll >= limit:
		set_process(false)


func handle(e):
	if e is InputEventKey and e.pressed:
		match e.keycode:
			KEY_HOME: move_to(0.)
			KEY_END: move_to(limit)
			KEY_PAGEUP: move_to(scroll - size.y * .85)
			KEY_PAGEDOWN: move_to(scroll + size.y * .85)
			KEY_UP: move_to(scroll - 52.)
			KEY_DOWN: move_to(scroll + 52.)
			_: return
		set_process(false)
	elif e is InputEventMouseButton:
		var p = e.position - position
		if e.pressed and Rect2(Vector2.ZERO, size).has_point(p):
			set_process(false)
			if e.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
				move_to(scroll + (-88 if e.button_index == MOUSE_BUTTON_WHEEL_UP else 88) * e.factor)
			elif e.button_index == MOUSE_BUTTON_LEFT:
				grabbing = true
				scrubbing = p.x >= size.x - 42.
				velocity = 0.
				last_motion = Time.get_ticks_msec()
				grip = p.y
				if scrubbing:
					var top = (size.y - thumb) * scroll / maxf(limit, 1.)
					grip = p.y - top if top <= p.y and p.y <= top + thumb else thumb * .5
					move_to((p.y - grip) * limit / maxf(size.y - thumb, 1.))
		elif !e.pressed and e.button_index == MOUSE_BUTTON_LEFT and grabbing:
			grabbing = false
			if !scrubbing and !e.canceled and Time.get_ticks_msec() - last_motion < 90 and absf(velocity) > 20.:
				set_process(true)
	elif e is InputEventMouseMotion and grabbing:
		var y = e.position.y - position.y
		if scrubbing:
			move_to((y - grip) * limit / maxf(size.y - thumb, 1.))
		else:
			var now = Time.get_ticks_msec()
			var delta = grip - y
			velocity = clampf(delta * 1000. / maxf(8., now - last_motion), -2800., 2800.)
			move_to(scroll + delta)
			grip = y
			last_motion = now


func _draw():
	var hud = get_parent()
	for i in offsets.size():
		var y = roundf(offsets[i] - scroll)
		if y >= size.y:
			break
		if i + 1 < offsets.size() and offsets[i+1] <= scroll:
			continue
		var row = RELEASES[i]
		var accent = hud.SKY if i == 0 else hud.DIM
		draw_line(Vector2(0, y), Vector2(size.x - 36, y), hud.LINE)
		draw_string(hud.thick, Vector2(6, y + 42), "v" + row[0].get_slice("-",0),
				HORIZONTAL_ALIGNMENT_LEFT, -1, 21, accent)
		if i == 0 or row[0].ends_with("-preview"):
			draw_string(hud.heavy, Vector2(6, y + 68), "CURRENT" if i == 0 else "PREVIEW",
					HORIZONTAL_ALIGNMENT_LEFT, -1, 15, hud.ORANGE if i == 0 else hud.DIM)
		draw_string(hud.thick, Vector2(COLUMN, y + 42), row[1],
				HORIZONTAL_ALIGNMENT_LEFT, -1, 23, hud.WHITE)
		draw_multiline_string(hud.normal, Vector2(COLUMN, y + 75), row[2],
				HORIZONTAL_ALIGNMENT_LEFT, content_width, TEXT_SIZE, -1, Color("c2d3e2"))
	if limit > 0.:
		draw_rect(Rect2(size.x - 12, 0, 4, size.y), hud.LINE)
		draw_rect(Rect2(size.x - 14, (size.y - thumb) * scroll / limit, 8, thumb), hud.SKY)
