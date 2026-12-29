# BattleBots

[**Download the latest BattleBots APK for Android**](https://github.com/jpcpais01/battlebots-game/releases/latest/download/BattleBots.apk) · [All releases](https://github.com/jpcpais01/battlebots-game/releases)

The Android build targets ARM64 phones running Android 7.0 or later with OpenGL ES 3.

An Android-first, landscape 3D spectator game built with Godot 4.7.2. The Android package uses the Godot release library and a local test signing identity. It has not been submitted to a store.

## 1.3.0 — Inside the fight

Watch for the change of lead as a fighter steps out of trouble. A false entry can draw a guard, a kick can be checked with the shin, and a free hand can cover a counter while the other arm is punching. The new overhand, body hook, body kick and push kick give the AI more options at different distances. A coach call still tips the odds without taking over the fight.

The waist, shoulders and limbs carry momentum between movements. A glancing glove can slip off one plate into another, and a pinned foot reacts differently from a swept foot. Watch the grip and support leg as a bot turns into a throw. On the way back up it loads its hand and boot before recovering its guard.

Powered strikes have distinct launch and recovery paths, with exhaust, sparks and discharges tied to the moving parts. Armor dents around the point of contact. Exposed cables swing, torn pieces tumble and loose assemblies can be kicked across the mat. Grand Arena keeps the ring and bots sharp while softening the seating behind them.

**Update both phones before a private duel.** The new simulation requires a matching version. Install over 1.2.2 to keep your garage and career.

## 1.2.2 — Faces in the crowd

All four arenas have new 3D spectators. People track the fight, turn to their neighbours, lean in, clap and raise their phones. Each face can change from concentration to excitement. The first row in Full has individually shaped fingers, ears and more detailed clothing. Eco keeps the same expressions and timing on a lighter mesh.

## 1.2.1 — In the stands

The lower banks in all four arenas use articulated 3D spectators. Fans follow the fight, clap, record the action and get out of their seats. Grand Arena's high balconies use images captured from those models. Both detail settings support crowd reactions and replay. Eco has fewer rows and simpler geometry.

Look for the flower boxes and café windows in Praça do Sol, the observation wheel on the east side of Tokyo Bay and the painted timber galleries and snowy peaks at Tiger Ridge. The picker below uses actual Godot captures.

## 1.2.0 — Three new arenas

Choose **Play → Arenas** to switch between Grand Arena and three original outdoor venues. **Praça do Sol** is a Portuguese festival square with a sand ring under striped awnings. **Tokyo Bay** stages the bout above the water beneath an elevated railway. **Tiger Ridge** is a timber court overlooking a Himalayan valley in Bhutan. Each location has its own rail, surface, lighting and animated scenery.

| Praça do Sol | Tokyo Bay | Tiger Ridge |
| --- | --- | --- |
| ![Portugal](venues/praca.jpg) | ![Japan](venues/tokyo.jpg) | ![Bhutan](venues/bhutan.jpg) |

The game remembers your choice for 1v1, team fights, cups and multiplayer. Each phone can show a different venue in a private match. The rules, seeds and octagon size stay the same. AR still uses your real surroundings and Skybreak keeps its own flight deck.

To regenerate the static scenery, install NumPy, SciPy, Pillow and embreex in a development environment. Run `python3 tools/bake_venues.py /path/to/scratch` with an existing empty directory, then `godot --headless -s tests/bake_venues.gd -- /path/to/scratch`. Run `python3 tools/bake_court.py` for the packed sand, oak and steel map and `python3 tools/sky/summit.py --tiger` for the Himalayan panorama. Running the latter without the flag still produces the Skybreak panorama. The shipped meshes and lighting maps are ready to use without Python.

## 1.1.3 — In-game Android updates

Install this APK once over your current game. For future releases, open **Settings → Check for Updates**. The game contacts GitHub only when asked. It shows the version and download size before using data for the APK. Stay on that screen while it downloads. Back cancels the transfer.

If Android asks for permission, tap **Open Settings**, enable **Allow from this source** for BattleBots and return. Tap **Install Update** and approve Android’s update prompt. If Android restarted the game while you changed permissions, check again to reuse the verified download. You can turn the permission off afterward. Your garage and progress stay in place.

## 1.1.2 — Keeping the action in view

The team camera gives fighters room to move under the score strip. Replays return to the live angle gradually. A blocked kick now folds back from the point of contact. Damage follows moving panels, and each hot seam cools on its own.

**Private duels require both phones to update.** Matching paint or skins get corner markers. Pausing or losing AR tracking holds commentary on both sides. Retrying placement keeps your chosen size and distance. Switching to Normal View during a pause keeps the fight paused.

## 1.1.1 — Back on your feet

Pip still counts once a second. Watch the bot on the mat between calls. It can hold itself partway up, change hands, pull a heel closer or lose its grip. A successful recovery continues from those positions. Heavy damage and a missing limb change how the bot can support itself.

All 37 parts now have individual weights and durability values. The garage adds the installed assemblies to a 26 kg frame. An arm, fist or leg rating covers the pair. Losing one side takes its actual weight out of the fight. Speed matters more in punches and kicks, while body checks and throws still put the whole chassis into motion.

**Update both phones before starting a private duel.** The new fight rules require matching versions. Existing garage and career saves carry over.

## 1.1.0 — Multiplayer

1. Install the same build on both phones. Connect both to the same trusted Wi-Fi network or have one host a hotspot and the other join it.
2. Choose your equipment in Garage. Open **Play → Multiplayer → Create Room** and share the eight digits with your friend. The other player taps **Join With Code**. The first three digits identify a device on your network. Include any leading zeros.
3. Pick **Arena** or **Augmented Reality** independently. In AR, each phone places its own view of the same fight. The phones do not share a physical anchor. If you are side by side, aim at the same spot from the same direction and select matching scales before moving around.
4. The bell waits for both players. Look for **YOU** beside your bot. Host is blue, guest is orange. Coach calls guide your own bot. Pausing or losing AR tracking holds the fight for both players. Switch to Normal View if needed.
5. Both players can request a rematch with the same kits and a fresh fight. Friendly bouts do not pay credits or affect career stats.

Rooms use local IPv4 over TCP port 38741. Both addresses must share their first three numbers. Guest Wi-Fi and some hotspots block connections between devices. Try a trusted home network if pairing fails. An unclaimed code expires after five minutes. Leaving a room closes the connection. Create a new room after a disconnect. There is no Internet matchmaking or forwarding service.

The Android Internet permission allows the local connection. The game sends equipment and cosmetic IDs, seed, timing, coaching choices, readiness and score checks to the other device. No account, microphone recording, camera image, location, AR map or career file is exchanged. The code controls entry to a casual match on a trusted LAN. Traffic is not encrypted.

## 1.0.0 — At ringside

Watch the defender’s head track an opponent through a pivot and recoil separately from the shoulders. A checked kick folds at the knee as the bot gathers its foot. Standing bots brake or move around the body of a fallen fighter.

In **Team Fight**, watch the health bars for brief gold marks showing fresh damage. Replays follow the two bots involved in the hit, even after a ten count. The live camera keeps the whole team in view. AR leaves the viewpoint in your hands.

On the results screen, **Damage dealt** covers all 90 seconds of regulation. Each column shows one second. Blue above the line is your side, orange below is the opposition. Both use the same scale. In a team fight each side combines two fighters. Damage and judges’ points measure different things.

The game keeps one previous career save on the device. It can recover that copy if a write is interrupted or the current equipment record is invalid. The backup lives in the same app storage as your garage and will also be lost if you uninstall.

## 0.30.0 update — Team Fight

Open **Play → 2v2 / Team Fight**, check the four builds and pick **Arena** or **Augmented Reality**. **Shuffle Lineup** changes the other three bots and keeps your garage build. Your corner is blue. One dot marks your bot and two mark your partner. Tap a fighter’s status strip to pause and see damage across both teams. Coach calls influence both blue bots for five seconds.

All four bots share one ring. Look for an attack from a second angle, a partner breaking a clinch or a bot stepping between its teammate and a punch. Friendly armor can stop a strike without taking damage. Each bot gets its own standing count while the others keep fighting. Eliminate both rivals or lead on combined points after 90 seconds. Team fights use ordinary part specials and quick-fight rewards. The one-on-one finisher sequences and stretcher exit stay in singles.

For a flying duel, use **Play → Skybreak**, pick a boost and choose **Summit** or **Augmented Reality**. The AR flight path fits the smaller play area. Skybreak stays one-on-one.

## 0.29.0 update — Ringside voices

Nathaniel calls the fight, Jamal explains openings and Jax delivers the occasional statistic with a straight face. Pip has a new voice for the count. Listen for the booth to pick up the call when a bot gets back up at eight or nine.

All thirteen specials now have dedicated calls. Longer pauses give the crowd and impacts more room. In **Settings**, switch off **Commentary** to keep Pip and the arena sounds without the booth.

## 0.28.0 update — Sable and Relay

Open **Garage → Factory Sets** to preview two new six-part builds. Sable Mantis wears overlapping plates over a low frame. Relay Current has round motor housings, exposed linkages and a taller stance. Factory marks on the armor and parts list help you identify the components of a mixed build. Each new pair of fists and legs brings its own move, listed under [Equipment](#equipment).

Watch the bot on the mat during Pip’s count. It can hitch partway up, shove off one arm or try a slower push with both arms. The loaded heel draws in and the free hand reaches for balance. As of 1.1.1 the bot can hold its progress across several numbers. The recovery odds and count timing are unchanged.

## 0.27.0 update — Fight night

Quick fights and cup bouts in Normal View open with an eight-second walkout. The bots enter through opposite illuminated gates, acknowledge the crowd and touch gloves in the center. Pip takes position as they step apart. **Skip** goes directly to the bell and **Pause** holds the entrance. The full round, coaching and replay recording begin after the ceremony. AR and Skybreak retain their own short openings.

The music is synthesized offline with `python3 tools/procession.py` using NumPy and SciPy. To check glove alignment, foot plants and the handoff to live AI, run `XDG_DATA_HOME=$(mktemp -d /tmp/bb-test-XXXXXX) godot --headless -s tests/walkout.gd`.

## 0.26.0 update — Skybreak air combat

In **Play → Skybreak**, watch for a pilot banking out to make space. A folded wing and a burst of thrust signal a diving cross or high kick. Once the pilot commits, the opponent can slip out of the lane, brace or take off to challenge the attack. A missed pass leaves the pilot exposed while the jets brake and the treads catch.

Comet can fire a staggered pair from opposite shoulders. Each shot takes its own path and can be blocked or dodged separately. Follow the smoke to see where a missed shot lands. Mirage now opens with a short compression and a sideways burst. The flight sounds and smoke atlas are generated offline by `tools/sky/sound.py` and `tools/sky/vapor.py`.

## 0.25.0 update — Skybreak

Choose **Play → Skybreak**, boost one of the three extra parts, then tap **Summit**. Your garage bot keeps its kit, finish and finisher. Both fighters get all three temporary modules on a larger open platform above the clouds. The selected module takes 36% less time to recharge.

- **Kestrel** unfolds a pair of wings and fires the lift core. The pilot can open space, fire in flight, or dive into a close counter.
- **Comet** fires an arcing missile. It commits to a path at launch and can hit a guard, strike a moving plate or miss.
- **Mirage** uses leg jets for a lateral burst. Damage to the legs can take it offline. A dash costs energy and offers no invulnerability.

This is a spectator exhibition with regular quick-fight earnings. Coaching, counts and replay still work. Cup fights retain the regular rules. The mountain panorama can be regenerated with `python3 tools/sky/summit.py` using NumPy, SciPy and Pillow.

## 0.24.0 update — Impact

A glove can slide off a guard and catch the next plate during the same swing. Kicks meet resistance at the knee, shin and boot. Hard hits carry the defender across the mat, and a throw now follows the turn of the hips through release.

## 0.23.3 update — Under sail

A new coastal sloop sails behind the beach chair. Its navy hull cuts through the water, the sails flex in the breeze and the pennant flutters above the rigging.

## 0.23.2 update — Incoming tide

Waves crest in the shallows and leave broken foam and wet sand as they recede. The boat follows the same swell as the water. Its sails, the headlands and the sunlight reflect in the ripples. Full detail also reflects the cloud layer.

## 0.23.1 update — Closer to the cliffs

The beach mountains use a 2048 × 1536 texture with shaded tree crowns and fractured volcanic rock. The mesh maps the texture by elevation so steep slopes retain detail. Full and Eco share one terrain surface.

## 0.23.0 update — Weight behind the swing

The hips, spine and guard carry velocity through combinations. Punches unfold from the shoulder and round kicks swing around the supporting leg. The same solved joints drive contact, live motion and replay.

## 0.22.2 update — Across the bay

The home beach has new volcanic cliffs behind separate forested foothills. Curved palm fronds, coconut clusters, hibiscus and frangipani frame the scene. The plants share one draw call with a lighter mesh for Eco.

## 0.22.1 update — Eyes on the fight

Pip wears a low amber beacon and a more focused visor. The referee still smiles during the welcome and send-off.

## 0.22.0 update — Ringside

A falling bot now carries the strike’s momentum after its supporting knee gives way. The boot stays planted through the first part of the fall, and the knees fold according to how far the hips travel. Contact with the mat brakes the slide.

The broadcast opens over a 12.1 m octagon with three tiers of spectators, animated LED sponsor boards and sweeping overhead lights. AR keeps its 9.7 m virtual footprint at the same scale.

## 0.21.0 update — Taking the hit

Compare a straight punch to a hook near the edge of the mat. The contact point and the weight over the boots affect how both bots recoil. The falling bot can turn onto one shoulder, slide, rebound and brace for the count. During combinations the feet start braking before the attacker passes its intended range.

**Full** scene detail in the arena and **Full** AR lighting project the silhouettes of the moving models, including lost parts and crushed panels. Planted feet cast sharper edges than raised gloves. In AR, the shadows still depend on the phone’s estimate of the light. Use **Pause → Match Shadow** to align them with a real object. The simpler graphics options are still available.

Look for rolled steel around the impact site, paint chips and steam escaping from a moving joint. Above the octagon, the crowd now sits in stepped sections and the lights reflect across the worn canvas.

## 0.20.0 update — Sun and shade

Choose **Settings → Graphics → AR lighting → Full** or **Adaptive**. Place the bots on a level surface where a band of sunlight crosses the floor. Watch the light move over the armor as the bots cross the boundary. Their cast shadows fade in areas already shaded by the surroundings. Soft keeps ambient tint and contact shadows.

If the light comes from the wrong direction, open **Pause → Match Shadow**. Drag on the floor from the base of a real object toward the tip of its shadow. The arrow shows the direction. Drag farther for longer shadows. Try an upright object about as tall as the bots for the closest match. **Apply** keeps the direction in the tracked scene for this fight. **Auto** restores the camera estimate. **Cancel** or Android Back restores the previous choice.

The game uses a 48 × 48 map of floor brightness. It projects each visible armor surface along the same light rays that cast the bots’ shadows. A narrow, bright strip surrounded by shade can refine the bearing of an existing light estimate. Floor brightness alone cannot tell which end of a strip faces the sun. Patterned floors, uneven ground, glare and objects blocking the view can still mislead the estimate.

## 0.19.0 update — Graphics controls

Go to **Settings → Graphics**. Full and Eco are fixed presets. Pick individual options to make a custom combination. The game saves changes immediately, including when you leave the menu with Android Back. Existing Native and Eco saves keep their corresponding preset.

| Option | Full preset | Eco preset |
| --- | --- | --- |
| 3D resolution | Native (100%) | 77% per axis |
| Scene detail | High | Low |
| Edge smoothing | 2× MSAA | Off |
| AR lighting | Full | Soft |

Resolution stays fixed even during heavy fights. Menus and the HUD keep their resolution. Scene detail controls geometry, crowds, reflections, surface treatment, scenery and effects together. You can keep native resolution with Low detail, or use Full AR lighting independently.

**Adaptive** is an explicit third choice for AR lighting only. It samples less often under load, can pause floor reads for two seconds after a slow camera read, and simplifies shadows during sustained slow frames. It restores detail after recovery. **Full** keeps requesting floor samples five times a second while tracking a placed fight. **Soft** uses ambient tint and contact shadows. ARCore still needs a reliable light estimate to cast a directional shadow. Pause to check the active settings and AR shadow state. Slow-motion replays and brief impact pauses are part of the broadcast.

## 0.18.0 update — Light and scale in AR

Choose **Mini**, **Table** or **Floor** to preview a tracked fight. Tap the arrows next to **Bot Height** to go from 8 cm to 8 m before placement. The height is approximate for a standard build. Both bots and the space they move through scale together. The width on the left shows how much room to allow. The surface check runs again at the new size. Once you place the fight, you can walk around it. **FAR** still lets you set distance independently for a view from a fixed spot.

Full graphics uses ARCore’s estimate of the dominant light and the surrounding sky or room. A single projected shadow follows each fighter, including raised boots, missing parts, falls and replay. A soft source spreads the edges. This version sampled an 8 × 8 grid of brightness on the tracked floor and used that shade on the armor and cast shadows. No location permission is needed. The game does not reconstruct the room. Patterned floors, dark materials, walls, edges and objects between the camera and the ground can fool it.

If direction data is unavailable, the arena lights stay off and the bots keep soft contact shadows. Eco uses ambient tint and contact shadows. From 0.19.0, only Adaptive can simplify shadows and pause sampling under load.

## 0.17.0 update — Finishers

Open **Garage → Finisher** above your bot. Pick any of the six moves for free. Redline is equipped by default. Your selection carries into quick fights, cups and AR. Rivals get a move of their own.

| Finisher | Sequence |
| --- | --- |
| Redline | Six alternating punches and a launch uppercut |
| Helix | Low kick, reverse hook and a spinning high kick |
| Hammerfall | Two body hooks and a downward smash |
| Freight Train | Elbow, head ram and a running shoulder charge |
| Blackout | Rising knee and a wide hook |
| Undertow | High kick and a heel stamp |

A clean hit can start the sequence if the opponent was already below 30% HP. Stronger impacts, lower remaining HP and hits to vital areas increase the odds. Head hits have the best chance, followed by core and chest hits. Blocks, clashes and grabs cannot start it. The attacker needs every limb used in the move. Each strike checks for contact, and only a connected final blow ends the fight immediately. A miss leaves the fight open. Other knockdowns still use Pip’s count.

## 0.16.0 update — Last leg

A torn leg now separates at the hip. The remaining boot plants, compresses and pushes off. The bot coasts through the air and absorbs the landing before pushing again. Watch for a sideways hit during the hop. A single boot leaves less margin to catch the falling body. Kicks and two-handed grabs require both legs.

Detached limbs leave open space for strikes to pass through. The surviving arm can still use its powered fist. Lose the other glove too and the bare wrist can still strike and brace. Opponents adjust to the opening in the guard, and the live HUD identifies which side came off.

## 0.15.1 update — Nine and rising

Pip speaks each number over the arena system. The crowd gets louder and rises to its feet as the count climbs. Listen for the booth to react to a late recovery. Turning commentary off keeps Pip audible. Sound off mutes everyone.

## 0.15.0 update — Beat the count

After a strike knocks a bot down, Pip starts a ten-count when the hips hit the mat. The opponent steps back. On each second from one to nine the bot has another chance to get up. Hard hits, damaged legs and repeated knockdowns make a comeback harder. A failed push can leave the bot back on the mat.

Ten ends the fight by knockout. A bot that starts getting up on nine has time to finish. The round clock keeps running, and the judges wait for an active count to resolve. Throws keep their quick recovery. Replays wait for the outcome and show the original impact.

## 0.14.1 update — Off balance

Knockdowns now carry the direction of a blow and the motion already in the body into the landing. A high hit can roll a bot over one shoulder. A low hit can send a boot forward while the upper body hangs back. Listen for the shell touching down separately from the weight of the hips. The replay follows the same contacts.

## 0.14.0 update — Solar Flare

Open **Garage → Fists → Solar Flare** to equip the free experimental **Forge X** fist. It works with every arm and skin. Your bot chooses when to use the burst based on spacing, balance, energy and cooldown. A guard can catch the flame, and moving clear can avoid it. The hot core scores one contact, while the smoke and trailing embers are cosmetic. The experiment is opt-in and does not change random rival loadouts.

## 0.13.3 update — The moon gate

In the Skin Shop, turn your bot to look through Pearl Bay’s circular hotel. A ferry crosses below the train, sunlight moves across the glass as the camera turns, and the water reflects the towers and shaded gardens. Eco mode keeps the landmarks with simpler geometry and skips the ferry.

## 0.13.2 update — Across the lagoon

The beach now looks out over volcanic peaks with forested valleys. Clusters of palms line the sandbars in front of the mountains. Watch the water brighten over the shallow shelf as the sailboat passes.

## 0.13.1 update — Limestone Cove

Home opens onto a lagoon with forested limestone cliffs, drifting clouds, reef shadows and waves that leave foam on the sand. Tap **Play** to watch the sunlight move over curved aviator lenses and see the new coconut, pleated parasol and teak table up close.

## 0.13.0 update — Pearl Bay in daylight

Drag your robot in the Skin Shop to see the waterfront shift behind it. The rooftop gardens, arched railway bridge, glass sails and twisting tower now stand at different depths in a full 3D city. Look for the express crossing the water below the air taxis.

## 0.12.1 update — Island light

Watch the sailboat cross the sun’s reflection and look for the palm shadows moving over the sand. The robot’s metal and sunglasses pick up the colors of the lagoon. Tap Play for a closer look at the new lounger, books and table during the call.

The menus have brighter icons and a stronger orange action button. In a fight, your corner stays cyan and the opponent’s stays orange, even when both bots wear the same paint. The controls and touch areas stay in place.

## 0.12.0 update — Follow-through

Watch the hips and shoulders after a clean hit. A punch can keep driving a retreating opponent back, glance off moving armor or come up short against a braced guard. Bots read motion during the windup and commit to a line at release. A late slip can leave a fist swinging through empty space.

A missed high kick can pull the attacker off balance. Look for the free arm swinging back and the foot stepping out to catch the bot’s weight. Fatigue, footing and the parts still attached affect the next attempt.

## 0.11.1 update — Sunset over Pearl Bay

The Skin Shop skyline now catches the last sunlight on the glass towers and the river. Look for the curved silver facade above the taxi pad and the gold fins of the western spire.

## 0.11.0 update — Inside fighting

Watch what happens when the gap closes. A heavy bot backed against the fence may drive a shoulder into a guard to make space. A bot slipping past a punch can answer with a tight elbow. A head ram needs a working helmet and core, and costs the attacker balance on impact.

A quick fake can draw a block. The bot steps off line and reads the opening again before committing. These decisions are available across builds alongside the eight powered specials. No new controls or unlocks are needed.

## 0.10.0 update — Pearl Bay

Tap **Skins** from Home. The shop now overlooks a harbor at dusk. Watch for the air taxi landing on the right, or drag your bot to inspect the new finishes. Try the fine gold seams on Jade Vein, the racing stripes on Porcelain or the cut steel panels on Endurance. The name and design of a finish can change. Your collection keeps every unlocked slot and the current selection.

The helmet fittings are cosmetic. They travel with the helmet when armor comes off. A lower Forge visor, shorter stacks and more compact Kite and Vector head assemblies change the silhouette. Fight stats and collision rules stay the same.

## 0.9.0 update — Skin collection

Pick any of the 20 swatches to preview it on your bot. Leaving a preview restores your equipped look.

Tap the capsule to check the remaining designs and odds in each tier. Confirm to open it. You can skip the animation safely, as the game saves the unlock before the pod opens. The first draw equips automatically. For later draws, choose **Equip Skin** or **Collection** to keep your current look.

## 0.8.1 update — Every hit counts

A clean blow to the head, chest or core can end a fight while the bot still has integrity left. Risk depends on what the strike actually hit, how hard it landed, wear at the contact point, overall condition and recent impacts. A hard follow-up is most dangerous before the bot can recover. Strikes to limbs can stagger or floor an opponent. A completed throw always puts the opponent down.

Watch for a hurt bot covering up and its rival trying to find a way around the guard. If both bots make it to 90 seconds, the judges count clean damage and award eight extra points per knockdown. A tied score goes to the bot with more integrity left. The result shows the scores or the finishing move and where it landed.

## 0.8.0 update — Beach break

Your equipped bot kicks back on a tropical beach. Tap **Play** to get the call for battle. Tap the scene to skip straight to the view choice, or use Android Back to cancel. The landscape button beside Sound switches between the beach and the hangar. The hangar keeps the rotating preview and opens the view choice immediately.

Tap the bot’s name for **Bot Profile**, including your record, credits, performance, height, mass and special attacks. Use the pencil to cycle names. Garage, Shop and Tour stay on the home screen.

## 0.7.4 update — Cleaner AR previews

Placement instructions clear when the bots appear. The blue outline is solid over mapped ground and dashed where the phone estimates the surface. Check that the area is clear and level before confirming. Tracking and placement work as before.

## 0.7.3 update — New voices at ringside

Two new male commentators and a deeper robot call the fight. The lead reacts to heavy shots, turnarounds and broken guards. The analyst can pick up the next beat to explain a move. The robot chimes in with stats and the occasional joke. All 160 lines play offline.

Your first free skin now equips immediately. To wear a skin you already own, go to **Home → Skins**, choose it and tap **Equip Skin**. A check marks the active wrap. Later cases preview new finds without replacing your choice. Picking a paint color switches back to base paint.

## 0.7.2 update — Patch notes

Tap the version number or **Patch Notes** at the bottom right of the home screen. Swipe up to see older releases or drag the scrollbar to jump through the list. The notes work offline. The back arrow and Android Back both return to the home screen.

## 0.7.1 update — Local AR across a larger space

For a fight a few metres away, start with **3 M**. This sets the width of the action. Scan a patch of level ground a step or two ahead, moving the phone gently sideways. Tilt up to aim at the spot you want. If ARCore has mapped only the nearby floor, the preview can now extend that measured level out to about 10 m. Check that the outlined area is clear and on the same level, then tap **Confirm & Fight**.

A direct surface hit still takes priority. The extension requires a tracked horizontal plane roughly 1–2.35 m below the phone. Stairs, sloping ground, a raised platform or a drop can put the estimate at the wrong height. Aim at a directly mapped patch there. FAR retains its manual distance controls for distant views.

## 0.7.0 update — Ringside

- Three commentators call the fight. The lead reacts to landed strikes, the analyst explains choices and openings, and a robot tracks milestones with the occasional bad joke. In Settings, turn off **Commentary** to keep just the effects and crowd. When Voice Coach is listening the commentators stay quiet to avoid triggering a call.
- The eight powered moves have new windups, contact paths, effects and recoveries. Compare Kite’s rising Arc Flash with Bastion’s overhead Pile Driver, or Forge’s Rocket Knee with Vector’s heel-first Comet Heel. A glancing impact carries momentum along the direction of travel.
- Visit **Home → Skins** to preview 20 finishes. The first case is free. Further cases cost 250 in-game credits from fights. Each reveals one unowned cosmetic with no effect on stats. You can see the odds before opening. Choosing a paint color returns to base paint without losing any skins.

## 0.6.10 update — Loose parts on the mat

Either bot can knock a detached part across the floor after it settles. A toe catching the end of an arm can spin it, and heavier pieces resist a shove. A foot that clears the part leaves it alone. These contacts play back in slow motion and leave fight results unchanged.

## 0.6.9 update — Footwork and falls

Where a hit lands changes how the bot tips and rolls. Watch the supporting foot hold while the other leg swings free, then the hands, boots and shoulders catch the floor at different times. The replay waits for the landing to settle. On their feet, heavier bots take longer to shift their weight. Their hips turn with each step and the shoulders and guard follow through a turn.

## 0.6.8 update — A wave goodbye

On the way out, the bot waves twice from the elbow. A dizzy face, a sparkle and a heart float up from the helmet. The gesture works with either arm, even if the remaining fist came off.

## 0.6.7 update — Knockdowns and replays

[BattleBots 0.6.7](https://github.com/jpcpais01/battlebots-game/releases/tag/v0.6.7) keeps the 0.6.6 save format.

- The hips drop under gravity after a knockdown. The bracing hand, knees and boots make contact at different times. Footwork carries momentum through impacts and turns.
- Factory paint stays readable under the amber lights. Separate heel and toe shadows respond to the weight on each foot.
- Replays follow the original contact flashes, powered trails and shock waves. Pip gives the fighters more room during the exchange.
- The final replay cuts directly to the floating stretcher.

## 0.6.6 update — Compact fight HUD

Health and energy sit beside a six-zone damage map in each top corner. The upper bar shows health and recent damage. The thin bar by the lightning bolt shows energy. Each map shows one percentage at a time for the most recent hit, then the weakest part when its integrity is 65% or lower. Crosses mark detached parts. **Tap either body map** to pause and inspect both bots, including during replays.

Attack, Defend and Head are at the lower left. The active call has a shrinking cyan line. Pause and replay skip are at the lower right. The timer shows replay speed and progress during highlights. Arena and AR share this layout.

## 0.6.5 update — AR lighting and shadows

With full graphics enabled, try a light-colored tabletop partly shaded by a window frame. Place the bots across the light boundary and walk around the fight. ARCore estimates the dominant light and the color of the surroundings. The armor picks up broad reflected colors and highlights, and the fighters cast soft shadows in the opposite direction. Their lights stay bright in shade. This works in all four AR sizes, including FAR.

Shade is estimated from brightness differences across the anchored floor. Patterns, reflections and dark materials can look like shadows. The game cannot reconstruct individual branches, mirrors or the exact lighting at a distance. ARCore measures the environment around the phone, which may differ from the scene beyond a window.

If light data drops out, the game eases back to simpler lighting while tracking continues. **Eco** uses the original ambient tint and skips the extra floor sampling. Normal View keeps the arena lighting.

## 0.6.4 update — Long-distance AR

From a window or overlook, select **Augmented Reality → FAR**. Aim the circle at distant pavement between the two fighters. Set **Distance** to the estimated distance from your phone to that spot (10–100 m). Adjust **Bot Height** (2–8 m) to taste. Start with 25 m and 4 m for bots roughly as tall as a car is long. Tap **Place & Fight** to lock the view in the world. You can turn the phone to follow the action.

FAR uses local camera tracking and a level virtual floor at the distance you choose. It can start without detecting the distant ground. Reflections, darkness and sparse detail can still disrupt tracking. The game cannot measure the distant surface or hide the bots behind cars or trees. A distance estimate that is off can make the bots appear to slide as you move sideways.

## 0.6.3 update — AR surface search

The bots now preview as soon as the game finds a suitable center, even while the phone is mapping the edges. The selected width stays at full scale.

- **Tabletop** — Start with 45 cm on a well-lit table. Aim near its center and move slowly side to side. A patterned placemat can help on smooth surfaces. Briefly hold still when prompted. Raise the phone if a bot is out of frame.
- **3 m** — Stand in a safe area away from traffic and aim at textured, level ground a few metres ahead. Aim farther ahead if the bots are cropped. The phone can find the center without having to see the full 3 m circle.
- **Preview** — A solid blue line shows the mapped boundary. Dashes mark areas the phone has yet to confirm. Check the entire space yourself for edges, objects and people. Scan longer, pick a smaller size or use **Confirm & Fight** when you can see there is room. The guide vanishes on placement. An early preview based on a tracked feature may drift more than one attached to a mapped plane.

## 0.6.2 update — Armor and arena

Look for panel seams, exposed metal edges and recessed tooling on the factory builds. Rotate a bot in the garage to see its visor, core and lights catch the new work lamps. During fights, strike light reaches the scuffed canvas and returns in slow motion. The first rows of the audience have separate cheering arms. The rest of the crowd moves with the wave and the lights. These are illustrated figures on curved strips, so they have limited depth when viewed from the side.

Full quality keeps native 3D resolution and adds local glow around optical parts. Eco skips the extra glow, panel relief and reflected strike lights and draws five seating rows instead of seven. Combat rules, saved parts and camera permissions are unchanged.

## 0.6.1 update — Menus and broadcast

The bot profile shows your record, build, performance and both special attacks. In the garage, select a slot to see its manufacturer and available replacements. In the shop the colored accent marks the part on preview, while a check marks the installed part. World Tour pins and championship rows both select a venue. Each lit segment beside a cup marks one win in the current run.

Before a bout, the view picker shows the same exchange from two angles. The tabletop illustration explains AR placement. During a fight, the orange section on each health bar shows recent damage. The body maps show damage by part. The highlighted coaching button counts down its remaining influence. Replays use recorded health and show playback progress. The results screen compares both bots and shows credits earned.

## 0.6.0 update — Augmented reality on Android

Quick Fight, cup rounds and rematches offer **Normal** and **Augmented Reality**. Normal requires no camera. On an [ARCore-compatible phone](https://developers.google.com/ar/devices), choose AR, grant camera access and install or update Google Play Services for AR if prompted. Choose **FAR** for an estimated distant placement, or scan a textured, well-lit table or clear level ground for local placement. Local placement is usually best for walking around a fight. FAR is useful from a window or overlook where the phone cannot map the ground. The three local sizes set the width of the whole fight area. FAR sets the approximate height of the bots and the distance to the action separately. Move sideways slowly, keeping the surface in view. Stay away from traffic and drop-offs.

For local placement, start with Mini, Table or Floor (45 cm, 90 cm or 3 m wide) and adjust Bot Height. Aim the reticle at the center. The fighters preview at the selected scale. Check the area and tap **Place & Fight** for a mapped footprint or **Confirm & Fight** when part of the footprint or the ground at the target is unverified. Move the phone to follow the action. The fight and slow-motion replays use the same anchor. Losing tracking freezes the fight. Point back at the surface to resume, or use **Normal View** to continue the same match. Pause also offers this switch. AR hides the arena and Pip. Coaching, damage, fight physics and rewards stay the same.

Local placement uses ARCore’s upward-facing planes or repeated estimates of a level feature. It cannot certify that an area is empty or safe. Shiny, featureless or dark surfaces can be difficult to scan. The game has no real-object occlusion or collision model. The rear camera feed goes to the GPU. Full and Adaptive AR lighting also sample brightness at up to 2,304 floor locations five times per second on the phone. Adaptive can slow these reads. The game immediately releases those images and does not store or upload them. Google Play Services for AR is provided by Google under the [Google Privacy Policy](https://policies.google.com/privacy) and [ARCore terms](https://developers.google.com/ar/develop/terms). AR is optional. Other platforms can use Normal View.

## 0.5.6 update

Look for the foundry grille and concentric lenses on Forge, the carbon keel and inset wing vents on Kite, the reinforced cheek guards on Bastion and the exposed iris on Vector. Factory insignia and stamped numbers follow the armor through impacts and replays. A new surface map controls brushed highlights, abrasion and woven finishes. Each assembly carries its own baked shading, including on mixed builds.

The garage has a recessed light frame and ribbed doors. Scuffs break up the reflection of the illuminated fence on the octagon mat. The World Tour globe has drifting clouds, ocean glints and a day and night boundary. City lights and terrain are illustrative. Eco skips the fine finish, baked occlusion, iris and plate details and LED rail reflection.

## 0.5.5 update

Full quality adds rolled armor edges, smoother fairings and machined details to all four factories. Each complete kit now uses 1.92–2.00 times as many triangles. Pip, the globe, the garage and the octagon have more detailed geometry. The closest spectators have fuller head and hand shapes. Eco keeps the previous triangle counts for fighters, Pip and the arena.

## 0.5.4 update

A sliding hit scrapes the finish in the direction of travel. A direct hit presses in the plate and bends the reflected lights. Deep splits expose the liner and wiring. Watch for arcs from broken leads, pressure jets, oil drops and fragments of the bot’s paint. Loose assemblies carry the motion of the struck limb and tumble according to where the blow landed.

## 0.5.3 update

Fists line up with the forearm in the shop and garage. During combat the wrist can flex in guard and straightens as a punch extends. The collision shapes follow the fitted knuckles and switch to the exposed wrist when a fist comes off.

## 0.5.2 update

Watch the feet as a fighter changes direction. The loaded boot, balance and chassis mass limit how quickly it can brake. The torso leans into the push and the gloves lag behind. A fighter can slip off the attack line during a windup or knock a committed swing off course. The simulation still uses procedural poses, with damped motors controlling the striking hand or boot and swept contact deciding the hit.

## 0.5.1 update

The live and replay cameras account for helmet height, moving fins, rotating apertures and planted boots. Move names share the clock panel so the action stays visible.

## What changed in 0.5.0

- Fighters plant their feet, transfer weight through combinations, defend at contact and use both hands to control a throw. The camera gives taller bots more room under the scoreboard.
- Each factory has its own armor finish. Light bends across cylinders and dents. Contact shadows follow planted heels, toes and fallen parts of the body.
- The fence softens with distance. Spectators cheer in waves and the same reactions and impact lighting return in slow motion. Both damage diagrams follow the replay.

## Updating on Android

Keep the installed game and open the newer APK to update it in place. Uninstalling can erase your garage, credits and career. The 1.3.0 package uses Android version code 76 and the same signing certificate as 1.2.2 (code 75), 1.2.1 (code 74), 1.2.0 (code 73), 1.1.3 (code 72), 1.1.2 (code 71), 1.1.1 (code 70), 1.1.0 (code 69), 1.0.0 (code 68), 0.30.0 (code 67), 0.29.0 (code 66), 0.28.0 (code 65), 0.27.0 (code 64), 0.26.0 (code 63), 0.25.0 (code 62), 0.24.0 (code 61), 0.23.3 (code 60), 0.23.2 (code 59), 0.23.1 (code 58), 0.23.0 (code 57), 0.22.2 (code 56), 0.22.1 (code 55), 0.22.0 (code 54), 0.21.0 (code 53), 0.20.0 (code 52), 0.19.0 (code 51), 0.18.0 (code 50), 0.17.0 (code 49), 0.16.0 (code 48), 0.15.1 (code 47), 0.15.0 (code 46), 0.14.1 (code 45), 0.14.0 (code 44), 0.13.3 (code 43), 0.13.2 (code 42), 0.13.1 (code 41), 0.13.0 (code 40), 0.12.1 (code 39), 0.12.0 (code 38), 0.11.1 (code 37), 0.11.0 (code 36), 0.10.0 (code 35), 0.9.0 (code 34), 0.8.1 (code 33), 0.8.0 (code 32), 0.7.4 (code 31), 0.7.3 (code 30), 0.7.2 (code 29), 0.7.1 (code 28), 0.7.0 (code 27), 0.6.10 (code 26), 0.6.9 (code 25), 0.6.8 (code 24), 0.6.7 (code 23), 0.6.6 (code 22), 0.6.5 (code 21), 0.6.4 (code 20), 0.6.3 (code 19), 0.6.2 (code 18), 0.6.1 (code 17), 0.6.0 (code 16), 0.5.6 (code 15), 0.5.5 (code 14), 0.5.4 (code 13), 0.5.3 (code 12), 0.5.2 (code 11), 0.5.1 (code 10) and 0.5.0 (code 9). Android normally blocks installing older version codes over newer ones.

The Android host checks the latest stable release of this repository, then downloads only the matching versioned `BattleBots.apk` asset. It checks the byte count, GitHub’s SHA-256 digest, application ID, higher version code, release name and installed signing certificate. A missing asset can mean the release workflow is still running. Try again shortly. The updater uses private cache storage and Android’s per-source install permission. It requests no shared storage access. This distribution path is for direct APK installs.

For each new build, increment Android `version/code` beyond the last distributed APK, keep `games.battlebots.pit` and use the same signing key. Compare the package and version with `aapt dump badging` and the certificate SHA-256 with `apksigner verify --print-certs` before sharing the APK.

## Play

- **Garage** — Select a slot and fit a part, tap a paint swatch or drag the model to rotate it. The pencil beside the bot name cycles through callsigns. Six manufacturers plus the experimental Forge X fist give 54,432 equipment combinations before paint.
- **Factory Sets** — In the garage, preview a complete set in your current paint. The left column lists your equipped parts. **Fit Set** equips all six at once when available. Otherwise **Parts Shop** previews the first missing part. Selecting a slot or leaving the garage cancels a preview.
- **Parts Shop** — Preview the model and rating differences before buying. Forge emphasizes power, Kite speed, Bastion armor, Vector reach, Sable torque and Relay recovery. Parts also change height and mass. In Settings, **Unlock all parts** lets you experiment for free. Turning it off replaces unowned components with stock components.
- **Skin Shop** — Each remaining Sport skin has weight 45, Rare 28, Epic 15 and Legendary 6. At the start the four tiers have 60%, 28%, 10% and 2% chances respectively. Odds adjust after each draw. Collect all 20 with the free draw and 4,750 credits. Existing players keep their skins and first-draw history. All draws use a separate random generator. Equipped finishes carry through battles, replay and AR.
- **Quick Fight** — Most rivals match four or more parts to their chest manufacturer. Some quick fights draw all six parts independently. The introduction labels mixed builds by chest manufacturer. The colored bar tracks overall integrity. The white bar is energy. The robot diagram on each side shows that fighter’s remaining part integrity. The opponent can lose armor without losing the underlying frame.
- **Coaching** — Tap Attack, Defend or Target Head. Each call biases decisions for five simulation seconds. A new call replaces the previous one. Calls cannot force an animation, guarantee a hit or interrupt a knockdown. Pause explains the damage key.
- **World Tour** — Select a cup from the globe or list. Win three consecutive fights in that cup to earn its title and a bonus. Each round features a different manufacturer. The finalist wears a complete set. A loss ends that run. Other cities retain their own progress. Wins, purchases, paint, options and cup records are stored in the local career file.
- **Voice Coach** — Optional and off by default. From Settings, train one example of each phrase and grant microphone access if prompted. Wait for the prompt before speaking. Use headphones and a quiet room. It compares patterns locally and may miss or confuse similar calls. Retrain a cue or clear all samples in the same menu. Stored features are in `user://calls.cfg`. Raw microphone audio stays in memory during processing. No cloud recognition or account is involved.

## Following the action

The arena camera holds its shot through a powered strike, contact and the start of recoil. For slow motion it checks two possible views of the recorded exchange, keeping the helmets, impact point and Pip in mind. The selected shot stays on the same side of the fighters. AR keeps the phone's viewpoint throughout.

The trails follow the last tenth of a second of fist, knee or foot motion. The flash and pressure ring start at the recorded contact. Look for the electrical arcs around Kite’s fist and the exhaust from the Forge shin and Vector heel as the leg turns.

## Meet Pip

The little striped drone is the referee. Pip whistles before the opening bell, banks around the far side of the fighters, flinches at heavy hits and dips to check on a fallen bot. Pip rises to cross the helmet line and descends outside the shoulders. Watch the visor and fans when the stretcher leaves. Pip is part of the broadcast and never affects scoring, movement or contact.

`referee.gd` builds four meshes and records flight and reactions with the 60 Hz simulation. `pip_face.gdshader` draws expressions on the curved visor. The broadcast interpolates the same patrol during normal playback and slow motion.

## Sound

The speaker button on the home screen and the Sound option in Settings mute the whole mix. The garage has a quiet machinery loop. Select a factory set to hear its drive, then fit a part to hear the mount lock. Voice training silences the background loops.

In a fight, listen for a motor winding up, the sweep of the strike and the sound of contact. The part that takes the hit supplies its own resonance, even on a hybrid. A deflection rings, a broken plate rattles apart and a knockdown has a separate floor impact. Listen for the two boots planting in sequence as the bot gets up. A missing boot stays silent. The eight powered moves have distinct cues. The audience swells after big hits, then drops back during the replay. Stereo positioning follows the camera.

The game plays 181 original commentary lines and ten referee calls offline. Speech was generated with [ElevenLabs](https://elevenlabs.io). The two robot voices use different mixes of speech and a synthetic carrier. The referee also has a short arena reflection. `commentary.gd` considers actual contacts, defense, remaining health, lost parts and energy. It discards stale calls and leaves space between lines. Replay doesn't count an impact a second time.

The checked-in audio banks work without Python or network access. To rebuild them, install NumPy, SciPy and FFmpeg and run these tools from the project root.

- `python3 tools/make_audio.py` regenerates the 118 effects and loops while preserving the ten referee recordings in `sound.bank`. To replace them, pass `--count-folder /path/to/recordings` with `pip1.wav` through `pip10.wav`.
- `python3 tools/pack_commentary.py /path/to/recordings` masters and packs `voice.bank`. Supply a WAV or MP3 per key in `tools/commentary.json`, with the key as the filename stem.

Keep account details and raw takes private. Verify the terms for generated voices before any commercial release.

## Reading damage

Each side of the broadcast has a body diagram. Healthy parts start pale blue. A hit briefly lights the affected region. Its fill then drops as it wears, shifting through teal, yellow and orange to red at 25% integrity. Damaged parts display their remaining percentage. A cross marks a broken or missing component.

Pause for a named breakdown of all six slots on both bots. Arms, fists and legs have independent wear on each side. The two percentages follow the order shown on the diagram. A hard strike is more likely to tear away a damaged part. Only one side per pair can break, so the bot can keep moving and striking. A missing arm takes its fist with it. During a replay, the diagram, health, energy and clock follow the recorded action.

Small hits take the finish off the armor. Greater damage leaves dents, scorched splits and peeled-back edges with exposed cables. Struck hands, cores and heads can short out. Damaged arms, legs and chest plates can vent pressure and throw off hydraulic fluid. A broken assembly leaves an exposed socket. These effects last for the fight and follow the moving part through the replay. A new match starts with intact equipment.

## Equipment

The powered moves come from the installed fists and legs. Mix manufacturers freely. An attack needs energy, a working assembly and a completed cooldown. The AI decides when to use it. A guard, slip or miss can still spoil the shot.

| Manufacturer | Construction and core | Fists | Legs |
| --- | --- | --- | --- |
| Forge | Copper rams and a spinning turbine that increases special impact | Piston Punch extends the striking face | Rocket Knee steps through the guard |
| Kite | Swept vanes and flux cells that recharge energy quickly | Arc Flash drains energy even on a block | Cyclone Kick sweeps high |
| Bastion | Overlapping shields and a pressure stack that absorbs recoil | Pile Driver drives down through a guard | Quake Stomp takes away balance |
| Vector | Split rails and a rotating gyroscope with a shorter special cooldown | Lance Strike extends on telescoping rails | Comet Heel delivers extra push |
| Sable | Torsion plates and a core that recovers energy on blocks | Crosscut pries open the guard | Reap Kick destabilizes a loaded leg |
| Relay | Rounded housings and a core that recovers energy on clean hits | Lift Hook recovers additional energy on contact | Axe Heel drops from above and buckles the stance |

Open **Garage → Factory Sets** and drag the bot to compare the designs from any angle. Forge Foundry leans into the fight on exposed hydraulics with a flywheel between the exhaust stacks. Kite Alpine shifts weight quickly and adjusts its ceramic wings as it charges. Bastion Rampart braces behind layered forearm shields and raises its back plates on guard. Vector Orbital has a narrow open chassis with a rotating optical ring and long arms.

Mixing parts also mixes their movement. The chest sets the shoulder sockets and head position, the arms set extension and resting guard, and the legs determine stance and step timing. Head sensors change tracking and response time. Torso and arm designs affect rotation, guard, reach, acceleration and armor. The garage shows the selected part's ability.

## Run and export

Open `project.godot` with Godot 4.7.2 and run the main scene. The Android host in `tools/ar` adds the ARCore 1.58.0 SDK and the BattleAR plugin. Install the matching export templates for packaging. The Linux executable has the project embedded. For Android, set the Java SDK and Android SDK paths in the Godot editor and set ANDROID_HOME and Godot's GODOT_ANDROID_KEYSTORE_RELEASE_PATH, GODOT_ANDROID_KEYSTORE_RELEASE_USER and GODOT_ANDROID_KEYSTORE_RELEASE_PASSWORD variables. Use an absolute keystore path, the same password for key and store, JDK 21, Gradle 8.14.3, SDK platform 36, build tools 35.0.0, Python 3 and unzip. Signing secrets are excluded from the project. A different signing identity cannot update the supplied test APK in place.

```sh
godot --headless --import
godot
mkdir -p build
godot --headless --export-release Android build/template.apk
tools/ar/package.sh build/template.apk build/BattleBots.apk
godot --headless --export-release Linux build/BattleBots.x86_64
```

The Android preset targets ARM64 with OpenGL ES 3, SDK 36 and a minimum API level of 24. A compatible phone can install the test APK directly. The intermediate template alone has no AR bridge. Distribute the final BattleBots.apk. The package script checks the game assets, version, placement bounds, alignment and signature. Update versionCode and versionName in tools/ar/build.gradle alongside export_presets.cfg. Runtime permissions cover microphone coaching and AR camera access. For a future iOS version, export on macOS with matching templates, provide the microphone purpose string, set the bundle identifier and signing team in Xcode and validate device rendering and microphone behavior. No iOS binary is included.

## Implementation

- `duel.gd` runs the two-player room. Each side announces committed input through a future tick. A client cannot advance past the peer’s commit or change a call already sent. Both run the fixed 60 Hz simulation and compare score checkpoints. AR and arena share the room boundary. Each phone renders its own broadcast or camera view.
- `articulation.gd` holds the torso and guard drives across actions. It transports hinge and armor axes through changes of direction at 60 Hz. `bout.gd` records the resulting orientations after contact resolution.
- `forge.gd`, `workshop.gd` and `chassis.gd` generate and articulate the 37 modular assemblies. `rig.gd` solves the feet, limbs, torso and head, then attaches 21 collision volumes to each bot. The rig drives both live and recorded poses.
- `bout.gd` runs at 60 ticks per second. The AI considers the opponent, available equipment, balance, stamina, momentum and coaching. Ordinary punches can start the next preparation during recovery. The AI adjusts spacing after misses or short interceptions and covers an approach against longer arms. During the active stroke the first swept sphere contact determines which part was hit. Effective mass, normal closing speed, guard and leverage drive recoil and damage. Movement combines foot placement, impulses and constrained body positions. A clinch or throw starts on swept contact and checks each glove against the opposing shoulder before release. Throws use a mass-dependent launch and gravity.
- `standing_count.gd` samples recovery on whole seconds from a dedicated seeded random stream. A replay, a pause or the camera update rate cannot trigger an extra roll. A separate seeded sequence drives weight transfers between calls.
- `knockdown.gd` carries the interrupted pose into the fall and times the landing, push and return to stance. The rig pivots a supporting glove or bare wrist against the mat until the first boot takes the load. It uses the fitted arm and glove dimensions to approximate floor contact. Check these dimensions when changing the models in `workshop.gd`.
- `metal.gdshader` shades the four factory coatings, curved armor normals, dents and impact light with a prefiltered studio reflection map. Rebuild the map with `godot --headless -s tests/bake_studio.gd` followed by an import. The side panels carry a factory finish code in vertex alpha. Their stripes use the part’s original coordinates so they stay on the panel through dents and replays.
- `ground.gd` uses the visible poses for soft occlusion. In full quality the torso volumes approximate nearby paint reflections. Losing the chest plate removes its color from the reflection. Tread pressure and partial floor reflections share a batch. For detailed directional shadows, `ar_shadow.gd` projects the visible meshes into one 384 × 384 height mask. The receiver widens its filter with blocker height and samples the same AR light field as the armor. Update the toe pivots in `rig.gd` and the contact profiles in `ground.gd` and `ground.gdshader` together when changing a boot. `hall.gd` batches and culls audience sections and near cage panels.
- `damage.gd` projects a contact onto the struck mesh, records it in local coordinates and restores material and debris state on replay. Each mesh retains the last two marks, its deepest older impression and up to two open seams. The shader deforms existing vertices and adds curvature between them. The torn lips and wire harness are generated geometry. Debris uses a gravity arc with a rotating bound for deck contact and one damped bounce. `damage_fx.gd` batches spark trails, arcs, flakes, pressure jets and fluid, with lower emission in Eco. Rebuild the procedural mask with `godot --headless -s tests/bake_wear.gd` followed by an import.
- `broadcast.gd` controls the camera, interpolated replay history, effects, detached pieces and evacuation. `audio.gd` loads 32 kHz PCM at launch and limits playback to 16 simultaneous effects and two ambience players. `ring_audio.gd` records selected takes and positions in the replay history. `voice.gd` uses short spectral windows and dynamic time warping against enrolled sounds.
- `hud.gd` draws the screens, score and damage displays. `ui_skin.gd` handles common touch targets, type, icons, panels and gauges. Godot scales the 3D view at native resolution by default. Eco mode uses 77% on each axis, disables 2× MSAA and skips armor occlusion, arm shadows and reflected joints. `globe.gd`, `earth.gdshader` and `map.svg` use a hand-drawn approximate coastline and procedural terrain and clouds.
- The models, animations, effects, synthesized sounds, scripts, wraps, icons and map art were authored for this project. The spoken performances use ElevenLabs as described above. The Godot runtime, its bundled UI font and platform libraries have their own licenses. See [engine notices](ENGINE-NOTICES.txt).

## Rebuilding the graphics

Run `python3 tools/bake_beach.py` with NumPy, Pillow and SciPy to regenerate the ocean noise, surf and ringtone. Run `python3 tools/bake_surf.py` after the cloud strip to rebuild the periodic swell gradients, crest heights and foam in `surf.png` and the filtered sky colours in `sky_bounce.png`. Use mipmaps and leave alpha border correction disabled because the alpha channel holds foam density. Run `python3 tools/bake_lagoon.py` with the same dependencies to rebuild the city clouds, water slopes, caustics, palm shadows and outdoor reflection map. Run `python3 tools/bake_cove.py` with the same dependencies and a C++17 compiler available as `c++` to rebuild the illuminated cloud strip and fibre texture. Run `python3 tools/bake_ridges.py` and then `godot --headless -s tests/bake_cliffs.gd` to regenerate the island lighting, terrain, palm islets and water lookup. The second step consumes and deletes `tests/ridges.bin`. Run `godot --headless -s tests/bake_grove.gd` to rebuild both beach foliage meshes. The beach scene and props are built by `island.gd` and animated by `holiday.gd`. Use NumPy and Pillow with `python3 tools/bake_skins.py` for the wrap atlas. Run `godot --headless -s tests/bake_city.gd` to regenerate the indexed district meshes, window texture and foliage. Then run `godot --rendering-method gl_compatibility --rendering-driver opengl3_es -s tests/bake_bay.gd` on a graphical display for the sun depth and reflected skyline. The air taxis, ferry, train, capsule and turntable move in `skyline.gd`. The sky and river share `estuary.gdshader`. Eco switches to simpler city meshes, freezes the sky and river and removes two distant flights. Run `python3 tools/bake_capsule.py` with NumPy and SciPy to rebuild the capsule sound. The original Pitlane display face is built from polygon outlines in `tools/make_display.py`. Run with Python and fontTools to regenerate `pitlane.ttf`. Regenerate the two picker illustrations with `XDG_DATA_HOME=$(mktemp -d /tmp/bb-test-XXXXXX) godot --resolution 960x448 --fixed-fps 30 --rendering-driver opengl3_es -s tests/bake_views.gd` on a graphical display. Run `godot --headless --import` after regenerating assets.

Run `python3 tools/bake_canvas.py` and `python3 tools/bake_panels.py` with Pillow, NumPy and SciPy installed to regenerate the original canvas and armor maps. Use the existing Pitlane face for the floor lettering. Import the maps before regenerating the picker illustrations.

The spectator textures are original AI-generated atlases of fictional adults and clothing. Keep the 6 × 6 identity order aligned in `venues/focus.png` and `venues/faces.png`, including the swatches and hair flags in `venues/spectators.gd`. The 4 × 4 garment sheet is `venues/apparel.png`. Godot limits each sheet to 1024 pixels per side with mipmaps. After importing the maps or changing the models, run `godot --rendering-method gl_compatibility -s tests/bake_spectators.gd` with a graphical display to render the upper deck atlas. Import it before export.

The checked-in assets are ready for export. After changing part geometry, run both the occlusion and support bakes below. The support bake builds the moving armor hulls in `supports.res` and the floor contact data in `floor_contacts.res`. In Godot 4.7.2, rebuild the maps after editing their generators. Bake the assembly shading again after changing workshop geometry, emission order or indexing. The lookup key combines the manufacturer, part slot and assembly number in that slot. Each assembly uses 32 hemisphere samples per vertex at two distance scales and stores the result in UV2. The runtime keeps the data on a single surface per assembly. If the vertex count changes, a stale entry is skipped until the next bake.

```sh
godot --headless -s tests/bake_finish.gd
# Bake periodic 3D turbulence on a graphical display
godot --rendering-method gl_compatibility --rendering-driver opengl3_es -s tests/bake_flare.gd
godot --headless -s tests/bake_weather.gd
godot --headless -s tests/bake_studio.gd
godot --headless --import
godot --headless -s tests/bake_occlusion.gd
godot --headless -s tests/bake_supports.gd
```

## Verification

Run the team simulation, a complete elimination broadcast and the interactive picker tests with separate profiles. The last test needs a display and uses synthetic AR tracking packets.

```sh
XDG_DATA_HOME=$(mktemp -d /tmp/bb-test-XXXXXX) godot --headless -s tests/teams.gd
XDG_DATA_HOME=$(mktemp -d /tmp/bb-test-XXXXXX) godot --headless -s tests/team_replay.gd
XDG_DATA_HOME=$(mktemp -d /tmp/bb-test-XXXXXX) godot --rendering-method gl_compatibility --resolution 1280x720 -s tests/team_view.gd
```

For a fixed action sample, use the following command twice with a fresh profile each time, switching `full` to `eco`. It enters the seed 3 quick fight, advances 145 steps, warms up for 16 frames and measures the next 48. With the mode unset the benchmark keeps its opening and garage samples.

```sh
BB_FIGHT_BENCH=full XDG_DATA_HOME=$(mktemp -d /tmp/bb-test-XXXXXX) godot --fixed-fps 30 --disable-vsync --audio-driver Dummy --rendering-driver opengl3_es --resolution 960x540 -s tests/render_benchmark.gd
```

To compare falls, run `godot --write-movie /tmp/falls.avi --fixed-fps 20 --audio-driver Dummy -s tests/fall_reel.gd`. Each two-second drill uses a fixed camera, a vulnerable defender and a biased injury roll. Contacts and trajectories still run at 60 Hz. These are diagnostic clips, so they omit the broadcast overlays, spectator seating, crowd audio and effects. The headless version checks for stalls during descent. Set `BB_TRAJECTORIES=1` to print the motion tracks.

Run the development engine for assertions. Use separate save storage for tests that exercise the garage or career.

```sh
XDG_DATA_HOME=$(mktemp -d /tmp/bb-test-XXXXXX) godot --headless -s tests/ar_view.gd
XDG_DATA_HOME=$(mktemp -d /tmp/bb-test-XXXXXX) godot --headless -s tests/ar_light.gd
XDG_DATA_HOME=$(mktemp -d /tmp/bb-test-XXXXXX) godot --headless -s tests/factory.gd
XDG_DATA_HOME=$(mktemp -d /tmp/bb-test-XXXXXX) godot --headless -s tests/referee.gd
XDG_DATA_HOME=$(mktemp -d /tmp/bb-test-XXXXXX) godot --headless -s tests/framing.gd
godot --headless -s tests/contact.gd
godot --headless -s tests/continuity.gd
XDG_DATA_HOME=$(mktemp -d /tmp/bb-test-XXXXXX) godot --headless -s tests/spine.gd
XDG_DATA_HOME=$(mktemp -d /tmp/bb-test-XXXXXX) godot --headless -s tests/stance.gd
XDG_DATA_HOME=$(mktemp -d /tmp/bb-test-XXXXXX) godot --headless -s tests/lead.gd
XDG_DATA_HOME=$(mktemp -d /tmp/bb-test-XXXXXX) godot --headless -s tests/ringcraft.gd
XDG_DATA_HOME=$(mktemp -d /tmp/bb-test-XXXXXX) godot --headless -s tests/exchange.gd
XDG_DATA_HOME=$(mktemp -d /tmp/bb-test-XXXXXX) godot --headless -s tests/inside.gd
XDG_DATA_HOME=$(mktemp -d /tmp/bb-test-XXXXXX) godot --headless -s tests/interception.gd
XDG_DATA_HOME=$(mktemp -d /tmp/bb-test-XXXXXX) godot --headless -s tests/pressure.gd
XDG_DATA_HOME=$(mktemp -d /tmp/bb-test-XXXXXX) godot --headless -s tests/impulse.gd
XDG_DATA_HOME=$(mktemp -d /tmp/bb-test-XXXXXX) godot --headless -s tests/guard_clearance.gd
XDG_DATA_HOME=$(mktemp -d /tmp/bb-test-XXXXXX) godot --headless -s tests/foot_space.gd
XDG_DATA_HOME=$(mktemp -d /tmp/bb-test-XXXXXX) godot --headless -s tests/mat_contact.gd
XDG_DATA_HOME=$(mktemp -d /tmp/bb-test-XXXXXX) godot --headless -s tests/loose_motion.gd
XDG_DATA_HOME=$(mktemp -d /tmp/bb-test-XXXXXX) godot --headless -s tests/power_fx.gd
XDG_DATA_HOME=$(mktemp -d /tmp/bb-test-XXXXXX) godot --headless -s tests/duel.gd
XDG_DATA_HOME=$(mktemp -d /tmp/bb-test-XXXXXX) godot --headless -s tests/profile_recovery.gd
godot --headless -s tests/fall_reel.gd
godot --headless -s tests/arena.gd
godot --headless -s tests/limb_loss.gd
# 120 factory bouts and 42 mixed bouts with swapped corners. Set SEED_OFFSET for a new draw.
godot --headless -s tests/balance.gd
XDG_DATA_HOME=$(mktemp -d /tmp/bb-test-XXXXXX) godot --headless -s tests/inertia.gd
XDG_DATA_HOME=$(mktemp -d) godot --headless -s tests/footwork.gd
XDG_DATA_HOME=$(mktemp -d) godot --headless -s tests/strikes.gd
XDG_DATA_HOME=$(mktemp -d) godot --headless -s tests/articulation.gd
XDG_DATA_HOME=$(mktemp -d) godot --headless -s tests/follow_through.gd
XDG_DATA_HOME=$(mktemp -d) godot --headless -s tests/impact_response.gd
XDG_DATA_HOME=$(mktemp -d) godot --headless -s tests/defense.gd
XDG_DATA_HOME=$(mktemp -d) godot --headless -s tests/grappling.gd
XDG_DATA_HOME=$(mktemp -d /tmp/bb-test-XXXXXX) godot --headless -s tests/knockdown.gd
XDG_DATA_HOME=$(mktemp -d /tmp/bb-test-XXXXXX) godot --headless -s tests/standing_count.gd
XDG_DATA_HOME=$(mktemp -d /tmp/bb-test-XXXXXX) godot --headless -s tests/finishers.gd
XDG_DATA_HOME=$(mktemp -d) godot --headless -s tests/combinations.gd
XDG_DATA_HOME=$(mktemp -d) godot --headless -s tests/damage.gd
XDG_DATA_HOME=$(mktemp -d) godot --headless -s tests/lighting.gd
godot --headless -s tests/integrity.gd
godot --headless -s tests/simulation.gd
godot --headless -s tests/factory_bouts.gd
godot --headless -s tests/voice_test.gd
XDG_DATA_HOME=$(mktemp -d /tmp/bb-test-XXXXXX) godot --headless -s tests/audio_test.gd
XDG_DATA_HOME=$(mktemp -d /tmp/bb-test-XXXXXX) godot --headless -s tests/commentary.gd
XDG_DATA_HOME=$(mktemp -d /tmp/bb-test-XXXXXX) godot --headless -s tests/skins.gd
XDG_DATA_HOME=$(mktemp -d /tmp/bb-test-XXXXXX) godot --headless -s tests/holiday.gd
XDG_DATA_HOME=$(mktemp -d /tmp/bb-test-XXXXXX) godot --headless -s tests/career.gd
```

Use `BB_ARENAS=1` with `BB_FIGHT_BENCH=full` or `BB_FIGHT_BENCH=eco` to benchmark the same seeded fight in all four locations. Run `XDG_DATA_HOME=$(mktemp -d /tmp/bb-test-XXXXXX) godot --resolution 960x540 --fixed-fps 30 -s tests/venues.gd` to check the picker, saved location, replay frames, AR fallback and lighting transitions.

Run `XDG_DATA_HOME=$(mktemp -d /tmp/bb-test-XXXXXX) godot --resolution 1280x720 --fixed-fps 30 -s tests/interface.gd` with a graphical renderer. It checks display glyphs, touch bounds, modal input and touch targets through a full fight. Repeat with a new disposable save at each resolution.

Run `XDG_DATA_HOME=$(mktemp -d /tmp/bb-test-XXXXXX) godot --resolution 1280x720 --fixed-fps 30 -s tests/skin_render.gd` with GLES to compare armor pixels across all 20 swatches and verify a wrap in a frozen battle frame. Set `SKINSHOTS` to an existing folder to keep the images.

Run `tests/updates.gd` with a graphical renderer and a fresh disposable profile to exercise update controls with a simulated bridge. The Android host's `gradle testReleaseUnitTest` uses Robolectric for installer permissions, file sharing and package checks. Compile `tools/ar/ReleaseTest.java` and `GithubRelease.java` together with org.json on the JVM classpath and run `com.godot.game.ReleaseTest` with assertions enabled. Passing a temporary output APK path also tests the live GitHub release download.

For each Android update, prepend a player-facing entry to `RELEASES` in `patch_notes.gd`. The first entry supplies the home-screen version. Run `XDG_DATA_HOME=$(mktemp -d /tmp/bb-test-XXXXXX) godot --resolution 1280x720 --fixed-fps 30 -s tests/patch_notes.gd` with a graphical renderer. It checks version consistency, scrolling and closing the popup.

Run `tools/ar/test_search.sh` after Gradle resolves ARCore, with the same ANDROID_HOME and Gradle cache. It uses the SDK's pose transforms with simulated hits and anchors. It checks placement offsets, partial outlines, supported and rejected surface orientations, timing, duplicate frames, stale taps table priority over a lower floor, and projected targets at 3, 4, 5, 8 and 10 m across all local sizes.

Run `tests/graphics.gd` with GLES and a disposable profile for old Eco saves, custom settings, independent controls and AR retry. Set `GRAPHICS_SHOTS` to an existing directory to capture the menus.

Run `tests/ar_light.gd` with GLES at 1280×720 to compare lit and shaded armor pixels, orbit stability, light reversal, estimate dropout, performance fallback and restoration. The Godot AR test uses simulated poses. To check the GLES background orientation, run it without `--headless` at `--resolution 1280x720` with `AR_SHOTS` pointing to an existing temporary directory. On Android check permission denial and retry, initial ARCore installation, plane boundaries, tracking while circling the anchor, focus loss and camera release, replay, Eco, thermal behavior and update installation over the previous version.

The inertia test checks loaded boots, braking, strike commitment and independent openings. The framing test projects visible helmet corners, aperture rims, vane tips and soles through the broadcast camera at 30 and 120 updates per second. The lighting test checks batch capacity, detached limbs and airborne feet. Run it without `--headless` at 960 × 540 or larger to check the heel and toe shadows, paint visibility in both quality modes, the disappearance of reflected color after armor loss and the effect of pose shadows on rendered armor.

Run `XDG_DATA_HOME=$(mktemp -d /tmp/bb-test-XXXXXX) godot --headless -s tests/solar_flare.gd` for the experimental fist, cone contact, interruptions, save and replay checks.

The factory tests compare full and Eco mesh budgets, check slot alignment and stance for every combination, garage previews and equipment, then compare complete factory sets over 72 fights. The contact test checks tunneling, misses, guard interception, disabled parts, momentum, planting and all eight special moves. The footwork test measures toe drift, landing speed and kick support across four factory sets and two hybrids. It checks pivots, replay interpolation and braking at the fence. The strike test checks hip and shoulder timing, knee lift, return paths and joint travel at transitions. The defense test checks contact timing within a tick, guard deflection, momentum exchange, limb clashes, slips and recoil. The grappling test checks grip contact, missed throws, flight, touchdown and recovery across 36 pairings. The knockdown test covers gravity, mesh clearance, recovery with missing limbs, planted contacts during replay interpolation and a decision mid-rise. The combinations test covers punch transitions, interruptions, guarded exits and spacing in 24 full bouts. The audio test checks that the landing cue plays once on the correct replay frame and that the return to live playback holds the last pose until the next tick. The simulation test covers 200 seeded matchups. The career test injects cup outcomes to cover reward branches, reloads the save, then plays a full quick fight through replay, evacuation and results. The voice test exercises synthetic tones with tempo changes. See [playtest notes](PLAYTEST.md) for limitations.
