# Playtest record

## Android 0.6.3 — Earlier AR placement

- 12 December 2026 on Godot 4.7.2, starting at `bc0d8ed`. The user reported that small widths worked on open ground but seldom on tables and 3 m did not appear. The old search required the entire disk inside one tracked polygon at the exact reticle. Even a usable 3 m patch would fail if the hit was slightly off center. After placement the reported tracking was good.
- Search tests the central ray first, probes one surrounding spot on a miss and skips duplicate camera images. On a tracked upward plane, a bounded inward correction can recover edge hits. A partly mapped patch or a repeated upward-oriented feature can now preview the full selected size. Oriented points need at least three camera images spanning 120 ms with consistent height and position. A point-only placement uses a world anchor. Plane hits continue using plane anchors. The last visible preview survives a brief ray dropout for up to 200 ms. Scanning stops once anchored.
- Added a temporary footprint guide. Cyan shows mapped arcs, amber dashes need visual confirmation. Both the guide and placement controls disappear when the fight begins. Included tips for inadequate light, motion, low texture, table edges and framing when too close to see the fighters. The preview does not certify physical clearance. Simulation, rewards, camera permissions and the anchored fight loop are unchanged.
- `tools/ar/test_search.sh` passed with ARCore 1.58.0 pose transforms and simulated sensor and anchor calls. Checked clipped polygons, true-size partial placement, nearby rays, table versus floor, unstable points, vertical rejection, masks, duplicate frames, stale taps and previous-preview anchoring. Godot GLES placement checks passed at 1280×720, 1600×720 and 960×720, plus 33 interface presses. Headless AR, contact, career and framing passed, including tracking hold and Eco replay. Saved simulated previews in `build/Placement-0.6.3.jpg`. No physical Android device was available. Real detection time, early-anchor drift, phone frame rate and update installation remain unverified.
- Android package games.battlebots.pit 0.6.3 (code 19, ARM64) passed Gradle release build, certificate comparison against 0.6.2, APK v2/v3 and separate v4 verification, 16 KB alignment, archive integrity and AR bridge checks. SHA-256 `43734a86905d588bff3e96f7aa8049f9609961ba61df3b25361bea2170217eed`.

## Android 0.6.2 — Armor and arena

- 12 December 2026 on Godot 4.7.2, starting at `d8fec6b`. Inspected the original garage, four factory kits, a hybrid bout, replay and a high view over the mat. At ringside the old crowd showed flat blocks, the center monogram floated above the blank panels and the bright eye and chest elements held one color regardless of angle.
- Generated three original filtered maps from code. The armor atlas supplies recess shading, bevel slopes and exposed metal for curved shells, boxes, cylinders and stamped plates. Rebuilt 85 assembly occlusion maps and added localized, depth-tested optical glow in one shared batch. Gave the work bay a softer backlight and recessed service panels. Sightlines, equipment, simulation, reward rules and AR tracking are unchanged.
- Printed the center emblem, perimeter logos, registration marks and skid wear into the canvas material. The mat now picks up the recorded contact flash. Added lamp halos and light along the cage pads and toned down fence contrast. The crowd uses 64 original shaded spectator designs on animated surfaces. Front rows have weighted arms in full quality. The background still has limited depth, particularly at oblique angles. Rebuilt both view picker images and checked the four kits, garage and live and replay samples at 1280×720. The comparison shows 0.6.1 above 0.6.2.
- Nine isolated headless suites passed for factory, lighting, framing, contact, damage, referee, audio, career and AR. Checked UV row assignment, 4,096 poses, seven painted hybrids, light loss on armor removal and zero optical instances in Eco. GLES checks passed for lighting, 33 interface actions and simulated AR. The camera test measured 12,184 frames including 2,598 replay frames. The eight-second gameplay clip is an offline render with audio.
- Compared identical seeded frames on Mesa llvmpipe GLES at 960×540 with the new optional action benchmark described in README. The first version cost 245.88 ms full and 83.44 ms Eco at the median. Changed the floor filter and reduced overlapping crowd surfaces. The final median/p90 moved from 185.18/208.44 to 204.03/233.17 ms full and 39.72/47.71 to 40.49/52.31 ms Eco. Calls stayed at 154 full and fell from 154 to 153 Eco. Primitives went from 102,595 to 78,437 full and from 63,595 to 46,580 Eco. Full shading remains costlier in software. No physical device, thermal, live camera or installation measurements were available.
- Packaged games.battlebots.pit 0.6.2 (code 18, ARM64), verified the same signing certificate as 0.6.1, v2/v3 and separate v4 signatures, 16 KB alignment, archive integrity, AR bridge, new textures and shader. APK SHA-256 `f3db352d6ad8252a0386859496500d2a42dd53ce5b68532d46ffd23d645b56db`.

## Android 0.6.1 — Interface and broadcast redesign

- 12 December 2026 on Godot 4.7.2, starting at `a29c35e`. Replaced the uniform panel and type treatment with original Pitlane display lettering, stronger action colors, clipped gradient controls, slot illustrations, city landmarks and a shared set of navigation and coaching icons. The picker uses two original game renders. The grid image illustrates placement and contains no phone camera footage. Updated home, garage, sets, shop, globe, settings, voice training, AR prompts, the opening, combat and replay overlays, pause, results and notices.
- World Tour event rows previously replaced the touch regions for their globe pins. Gave the pins separate IDs and checked selection through either control. Kept the clock and move callout inside the reserved top strip. The brief amber health loss uses the recorded timeline in replay. Results compare each bot's hits, strikes and knockdowns inflicted. Kept combat, equipment attributes, save data and AR tracking unchanged.
- Inspected matched captures of 14 views at 1280×720 and checked wide layouts. A simulated AR pass exposed missing digits in the size controls. Added all ten digits and a character coverage test, then confirmed 45 cm, 90 cm and 3 m in the rendered placement screen. The illustrated cards, AR fallback, tracking hold, replay and same-fight switch passed. No physical phone was connected.
- `tests/interface.gd` exercised 33 rendered touch actions at 1280×720, 1600×720 and 960×720 with separate test saves. Nine isolated headless suites passed for AR, career, audio, damage, framing, referee, factory builds, voice and contact. The Java placement boundary tests also passed.
- Compared seed 3 with 145 steps at 30 Hz, 16 warmup frames and 48 measured frames in Mesa llvmpipe GLES at 960×540. The first design raised calls from 158 to 209. Batching gauge segments and grouping damage lines reduced that to 154 in both modes. Normal median/p90 frame time went from 203.74/247.53 ms to 202.20/229.91 ms. Eco went from 40.96/52.90 ms to 40.72/48.95 ms. These are individual software runs. Phone performance, thermal behavior and actual Android touch feel remain unverified.
- Packaged games.battlebots.pit 0.6.1 (code 17, ARM64) and checked the 0.6.0 certificate match, v2/v3 signatures, separate v4 signature, 16 KB alignment, archive integrity, AR libraries, display face and two picker textures. The build directory contains the APK, source archive, a 14-screen gallery, a comparison and a 15.7 s offline walkthrough. The standalone movie script quit mid-fight and reported 12 ObjectDB instances at shutdown. The complete rendered interface and AR tests exited without that warning.

## Android 0.6.0 — Optional AR fights

- 12 December 2026, starting at `d23009c`. Added a view picker for quick fights, cup rounds and rematches. The Android host supplies a rear-camera GPU texture, calibrated frustum, light correction and anchor-relative spectator pose. Horizontal plane bounds must enclose a 45 cm, 90 cm or 3 m footprint. Camera tracking controls the viewpoint throughout live and replay. No arena, ring or referee is drawn in AR.
- Godot 4.7.2 passed seven isolated headless suites covering AR, career, contact, audio, framing, referee and damage. An additional GLES 1280×720 test checked view choice, the unsupported path, placement, tracking hold, same-fight fallback and an Eco match through replay and results. A projected gradient exposed inverted vertical mapping when writing directly to clip space. Corrected the quad and verified four corners with a desktop test texture. The Java footprint checks passed for tables, boundaries, winding, clipped surfaces and open ground.
- At full quality on Mesa llvmpipe GLES 960×540, ran seed 3 for 145 steps at 30 Hz, warmed 16 frames and measured 48. Normal and simulated AR reached the same time and health. Median render time was 198.87 ms in Normal and 87.75 ms for AR with synthetic projection and an ordinary texture. Calls fell from 158 to 114, primitives from 102,475 to 48,842. This excludes real camera and tracking costs. No Android device was attached. First-use prompts, real external texture, camera orientation, surface lock, background recovery, battery, frame pacing and in-place installation remain unverified on hardware.
- Gradle release and Android lintVital passed. Verified game assets against the Godot export, ARCore native libraries and optional metadata, ARM64, minimum SDK 24, target SDK 36, package `games.battlebots.pit`, version code 16, ZIP integrity, 16 KB alignment, v2/v3 and separate v4 signature, and matching 0.5.6 certificate. Local files in build/ include BattleBots-0.6.0.apk, the source ZIP and View-0.6.0.png.

## Android 0.5.6 — Armor finishes and world lighting

- On 12 December 2026 compared matched Godot 4.7.2 captures against `ad758fc`. The white panels washed together on Kite, Forge’s lit eyes read as flat discs and the recessed metalwork lacked separation. Reworked the studio reflections, baked short-range shading per modular assembly and added original surface maps for grain, abrasion and weave. Integrated maker plates, optics, intake guards, carbon panels and fittings into existing meshes. Adjusted the plate placements after checking close-ups. The high quality triangle counts are now 34,474 / 15,624 / 22,390 / 14,028 for Forge / Kite / Bastion / Vector, with unchanged mesh counts.
- Checked the garage, shop, globe, four kits, hybrid live fight and 0.4× replay at 1280×720. Recessed garage lighting frames the fighters. The scuffed mat carries light from the fence, with darker stands behind it. The globe uses baked procedural weather, terrain and city lights. Its geography remains illustrative. No changes to AI, contact geometry or replay timing.
- Ten suites passed with isolated save storage. Factory checks covered 4,096 rigs, 85 baked assemblies and seven painted hybrids. Damage, lighting, career, referee, framing, contact, strikes, defense and audio also passed. The additional rendered lighting test checked 4,788 shaded samples and passed loss, restoration, Eco and hidden fighter cases.
- On Mesa llvmpipe GLES at 960×540, sampled 48 frames after 16 warmup frames of the same seed 3 Forge versus Vector exchange. Median and p90 frame times in ms changed from 176.59 / 201.42 to 204.49 / 258.21 at full quality and from 43.13 / 50.64 to 41.29 / 47.03 in Eco. Both paths stayed at 158 draw calls. Full quality costs about 16% more median frame time in this software run. Eco skips the extra surface sampling and rail reflection. Physical phone pacing, heat and upgrade behavior still need device tests.
- Exported the ARM64 release template and checked the packaged textures and occlusion resource. Android code 15 keeps package `games.battlebots.pit` and the 0.5.5 signing certificate. Verified v2 and v3 signatures, 16 KB alignment and ZIP integrity. Local files in `build/` include the APK, source archive, a 9.1 second offline 720p30 H.264/AAC fight with replay (bout seed 22), and Materials, Lineup and Presentation JPGs. Materials shows 0.5.5 above 0.5.6.

## Android 0.5.5 — Model geometry

- Compared Godot 4.7.2 renders with `b8c3799` on 12 December 2026. A second section between loft stations smooths curved panels, while rolled shoulders and stepped edges catch narrow highlights. The first loft obscured Kite’s visor and parts of its lit chest seams. Refit the strips to the new surface. Added Forge bearing marks and pipe collars, Bastion visor bars, Vector aperture markings and pivots, finer wire ends and smoother referee geometry. Checked all four garage poses, head and chest close-ups, the entrance and live combat.
- Counted indexed triangles in all fighter meshes including hidden mechanisms. Eco and 0.5.4 counts match. Full quality changed Forge from 18,436 to 35,820, Kite from 7,926 to 15,238, Bastion from 11,364 to 22,244 and Vector from 7,216 to 14,400. Mesh counts stayed at 24, 23, 22 and 24. Sharing cap normals and matching coplanar vertices reduced Forge’s full-quality vertex count from 63,717 in the first detailed build to 44,946 with the same triangles.
- Pip went from 3,164 to 6,168 triangles. Venue geometry increased from 64,070 to 91,028 with the extra crowd detail concentrated near the fence. Eco uses the lighter venue, fighters and referee. Switching quality rebuilds the arena and preview in settings, which may briefly pause on slower hardware. The garage increased from 11,590 to 18,198 triangles and the globe from 4,224 to 8,448 in both settings.
- Godot tests passed for factory, damage, lighting, career, referee, framing, contact, strikes, defense and audio using disposable saves. Covered 4,096 kit poses, four mesh budget comparisons, 12,184 broadcast frames including 2,598 replay frames and 306 strike transitions. No changes to the hit volumes.
- Measured a seeded live fight at 960 × 540 on Mesa llvmpipe GLES with 145 steps before the 16-frame warmup and 48 measured frames. Full quality retained 158 draws and increased primitives from 63,231 to 104,081. Median frame time rose from 166.2 to 194.9 ms and p90 from 179.6 to 208.0 ms. Eco measured 40.2 ms median, 48.0 ms p90 and 63,187 primitives. Single software-renderer runs do not establish phone frame rates. No physical phone test.
- The ARM64 APK (code 14) passed signature, ZIP and 16 KB alignment checks. Its package and certificate match 0.5.4. `build/Models-0.5.5.jpg` shows matching 0.5.4 close-ups above 0.5.5. `build/Lineup-0.5.5.jpg` shows full-length kits.

## Android 0.5.4 — Local impact damage and breakage

- Compared Godot 4.7.2 frames against `28f5b13` on 12 December 2026. A shoulder strike used to leave three parallel white marks. A heavy head strike could cover both optics. Repeated the close-up across all four kits, reduced the damaged area and checked six live matchups including mixed builds, Eco and slow motion. In the Cape Town replay (game seed 78, bout seed 22), a broken leg stayed upright on its boot. The same replay now shows it rolled onto its side.
- The contact event carries relative velocity and struck-link velocity. Local impressions follow slip direction, force and remaining part integrity. Mesh displacement and normal changes bend the light over dents. Three impressions and up to two separate splits fit on a mesh. Torn plates have folded edges, inner liners, wires and broken leads. Paint chips, sparks, electrical arcs, pressure jets and fluid share the two existing bounded batches. The simulation still uses the original swept collision shapes and durability rules. Splits are procedural geometry, without a structural fracture solver.
- Loose assemblies retain the last dent and inherit motion and spin. Rotating mesh bounds determine the first deck contact, followed by a damped bounce and a settling roll for long pieces. This approximate model ignores collisions with fighters and other debris. Rewind tests cover open splits, three marks, display interpolation lag, identical debris poses and floor clearance on four kits.
- Passed damage, contact, defense, career, referee, audio, lighting, framing and 200 simulated bouts with temporary saves. Average 22.57 seconds, 417 broken parts, no decisions. The framing test covered 12,184 frames including 2,598 in replay. In a 48-frame damaged close-up at 960 × 540 on Mesa llvmpipe GLES, median and p90 were 178.7 and 190.5 ms before, 134.2 and 177.5 ms after. A preliminary iteration measured 184.2 and 205.1 ms. The runs varied with machine load and camera visibility. These software measurements establish neither a speedup nor phone performance.
- Local ARM64 code 13 matches the package and signing certificate of 0.5.3. Verified signatures, ZIP integrity and 16 KB alignment. No physical phone installation or performance test. `build/Damage-0.5.4.jpg` shows matching impacts on 0.5.3 above 0.5.4. The silent 720p30 clip uses controlled strikes in `tests/damage_closeup.gd`, captured offline before the final floor settling correction.

## Android 0.5.3 — Fist alignment

- Recreated the three Parts Shop examples from the screenshots on 12 December 2026 in Godot 4.7.2. The rear knuckle axis differed from the forearm by 131° for Vector arms with Arc Flash, 144° with Pile Driver and 146° for Kite arms with Piston Punch. The shop had independent hand positions and fixed fist angles. The new idle pose builds the upper arm from its shoulder and points the knuckles along the forearm. All three builds now align on both sides. The comparison in `build/Wrists-0.5.3.jpg` shows 0.5.2 above 0.5.3.
- Guard and punch poses limit wrist flex. The solver uses the fitted knuckle offset for a piston stop or shoulder grip, blends rotations along the shortest arc and gives the outgoing hand time to fold in a combination. Detached limbs now update the contact shapes within the same tick. Reviewing intermediate poses caught the free elbow reversing during a low kick. The balancing hand now sweeps around the shoulder.
- Sampled both arms across all 4,096 kits in the shop and guard poses. The idle fists cleared the trunk, thighs and knees in the sphere tests. Across 69,120 half-tick wrist samples from 24 matchups, maximum bend was 24.1°. Peak change in orientation between ticks was 45.8°. All 306 sampled strike transitions stayed under 15 cm of travel. None of the 211 recorded punch contacts had more than 8 cm of separation or overlap. Both clinches and throws landed in 35 of 36 controlled pairs with two hands in contact. The broadcast test covered 12,184 frames including 2,598 replay frames.
- All 17 tests passed with temporary saves. The 200 simulations averaged 22.57 seconds without decisions. Factory wins across 72 pairings were Forge 24, Kite 8, Bastion 25 and Vector 15. Factory balance and one overextended leg sample in the footwork test remain open. The ARM64 APK (code 12) passed signature, ZIP and 16 KB alignment checks and has the same certificate as 0.5.2. Visual checks used desktop software rendering. No physical phone test.

## Android 0.5.2 — Foot pressure and strike inertia

- Compared with `ddddc1c` in Godot 4.7.2 on 12 December 2026. At one third of a second, both fighters moved in the same lateral direction in all 24 openings (seeds 711–734 across four factory sets and two hybrids). The robots also kept correcting toward a fixed separation and aimed at a world point through extension.
- The approach now has independent timing, pace and lateral intent. Each fighter brakes according to closing speed with room to move inside the pocket. Available push depends on mass, traction, surviving boots, support angle and step phase. A loaded leg accepts weight and the torso leans into the drive while an unbraced glove trails a sudden change in velocity. Losing a leg transfers weight progressively. Fixed-tick springs also govern the guard and slip.
- Sensors stop adjusting the aim late in preparation. Once launched, a strike travels with the chassis along its committed line. Damped motors follow the intended wrist and kicking boot arcs with bounded acceleration and speed. A miss can carry across the centerline. The swept contact stops the surface before the pose is recorded. Attacks still use procedural reference arcs and joint constraints. The Rocket Knee is driven by its thigh and grips still use paired arm solves.
- Removed a hip snap as a leg at full reach came out of a clinch. The camera uses spare vertical space during a rapid rise with a limit on tracking speed. A real opening throw now occurs with seed 16 for the landing audio check. The previous seed produced a different exchange.
- Over the first 12 seconds or until stoppage in the same 24 matchups, same-direction openings fell to 9/24 and step starts from 2,376 to 1,889. The 90th percentile rate of change of drive acceleration fell from 246 to 116 units/s³. These figures measure steering, not subjective realism. The footwork test found no unsupported kicks across 3,804 sampled kick frames. In 221 punch contacts no gap or overlap exceeded 8 cm. One of 310 strike transitions moved the active extremity just over 15 cm in a tick.
- All 17 checks passed after corrections using disposable saves. The framing test covered 9,149 frames including 1,856 in replay. In two extra Tokyo fights (Vector and a hybrid, seed 25), 30, 60 and 120 Hz playback produced identical outcomes and fighter states at matching simulation ticks. A 30 Hz frame sometimes includes the first post-knockout tick. The 200 simulations averaged 22.41 seconds with all moves represented. The 72 factory pairings favored Bastion with 28 wins versus 18 each for Forge and Vector and 8 for Kite. Balance still needs work.
- Two desktop headless runs each timed 6,480 simulation ticks, excluding rendering. Median tick cost went from 177 and 168 μs to 199 and 192 μs. The 90th percentiles went from 270 and 246 μs to 293 and 268 μs. The signed ARM64 package (code 11) passed signature, ZIP and 16 KB alignment checks. Its certificate matches 0.5.1. The 720p30 sample and stacked comparison use offline capture of Tokyo, game seed 78 and bout seed 25. No physical phone performance or installation test.

## Graphics pass 2 of 2 follow-up — Broadcast framing and Android 0.5.1

- On 12 December 2026, the checkout already contained motion passes 1–5 (`f9c79ff`, `1f8219d`, `ee5aca2`, `bf6c666`, `4852570`) and graphics passes 1 and 2 (`a2d8284`, `873a9eb`). This scheduled run followed up on the camera work in the early 0.5.0 release.
- Compared Godot 4.7.2 renders with `873a9eb` at matching times in live play and 0.4× replay. In Tokyo, Vector’s spinning halo crossed the score strip against Forge (bout seed 25). A mixed build’s Kite vane reached almost to the top edge in Cape Masters (seed 22). A boot reached the coaching controls during a Cyclone Kick in Eco (seed 0).
- The camera now tracks the posed helmets, halo, vanes, hips and attached boots. It shifts vertically and backs away when needed, easing back in after the action. Cuts start with the new framing. Phone safe-area insets contribute to the margin. Live move names share the clock panel, leaving more space around the visors. No additional rendering passes or changes to combat timing.
- Across six matching bouts at 30 Hz with game seed 78, all four factories and two hybrids, 2,951 of 6,980 frames previously had upper bounds in the top 13.5% of the picture and 68 had soles in the bottom 13%. Both counts fell to zero. These are conservative bounds entering reserved bands, not counts of obscured pixels. The check does not cover lateral overlap with the damage panels, loose parts or every limb and particle.
- All 16 tests passed with disposable save directories. The new framing test covered 11,487 frames including 2,135 replay frames and a 120 Hz Eco rerun of the tall hybrid. The 200 simulated bouts averaged 25.53 seconds with no decisions. The 72 factory pairings again yielded 27 Forge, 11 Kite, 15 Bastion and 19 Vector wins.
- At 960 × 540 on Mesa llvmpipe GLES, two standard octagon runs were slower at full resolution. Median frame times rose from 108.8 and 118.0 ms to 131.1 and 140.3 ms with 153 draws and 69,070 primitives unchanged. Eco measured 38.9 → 38.5 ms. The standard sample mostly covers the introduction. With 145 extra steps before warmup to reach live action, median time changed from 121.4 to 125.2 ms and p90 from 170.7 to 168.3 ms. The framing function alone took 8.7–9.3 μs per call in four headless batches of 5,000 on one hybrid pose. The cause of the slower full-resolution runs remains uncertain. Check frame pacing on phone hardware.
- Local ARM64 Android 0.5.1 (code 10) passed signature, 16 KB alignment and ZIP verification. Package ID and signing certificate match 0.5.0. Saved the APK, source archive, comparison still and a 10.9-second 720p30 Tokyo clip with stereo audio and replay in `build/`. Capture was offline. Installation over a saved career and Android performance remain untested on a physical device.

## Graphics pass 2 of 2 — Octagon, crowd and Android 0.5.0

- Completed both graphics passes and all five motion passes since `64e595b` in Godot 4.7.2 on 12 December 2026. Compared with `4841dd8` using game seed 78 and bout seed 0. Checked Forge versus Kite through live strikes, 0.4× replay, part loss and evacuation, Bastion versus Vector in the clinch and a mixed kit versus Kite in Eco. The sampled fight and replay times matched.
- Thin diagonal wires competed with the bots. Spectators’ arms separated at the elbows when they cheered. The new filtered wire pattern shares the existing haze draw. Light pools and inset bands follow the eight sides of the mat. The front row sits behind padded boards. Sleeves and forearms share elbow motion, with delayed reactions through the stands. The broadcast samples both crowd response and impact light from its 60 Hz replay history. A slight camera pullback leaves more room for helmets. The coaching explanation moved to the introduction and short move captions fade over a dark backing.
- Passed 15 checks with disposable saves, covering factory previews and fits, lighting, damage, contact, footwork, strikes, defense, grappling, combinations, referee, audio, voice, career, 200 simulated fights and 72 factory pairings. The referee test now checks crowd response and impact lighting against the highlight history. The 200 bouts averaged 25.53 seconds of simulation. All ended before the time limit. Factory wins were Forge 27, Kite 11, Bastion 15 and Vector 19. Balance and some close-up armor overlap remain open issues.
- 960 × 540 Mesa llvmpipe GLES benchmark after warmup. The octagon median changed from 114.1 to 113.3 ms and p90 from 147.6 to 154.2 ms. Draw calls changed from 152 to 153 and primitives from 68,264 to 69,070. Eco measured 44.3 ms median and 52.9 ms p90. These single runs do not establish a performance gain.
- The signed ARM64 release template uses version code 9. The APK passed signature, ZIP integrity and 16 KB alignment checks. Its package ID and signing certificate match the 0.4.2 preview. The local build directory contains the versioned APK, a source ZIP and a 30 fps gameplay clip with stereo audio. The cloud computer used desktop software rendering and offline capture. Android frame pacing, microphone behavior and installation over an existing career still need physical phone testing.

## Graphics pass 1 of 2 — Armor, pose shadows and deck contact

- Compared against motion pass 5 (`4852570`) on 12 December 2026 in Godot 4.7.2. In Cape Masters, the overhead lights flattened Kite’s white shell and reflections jumped across the flat faces of Forge cylinders. Vector’s purple claws left orange smudges on the turntable with the standard paint. A first lighting revision also left Bastion’s dark plates hard to separate in the clinch. A broader overhead highlight restored the edges.
- Smoothed the side normals of machined cylinders and bowed reflections across chamfered plates without changing triangles, sockets or collision geometry. Each slot carries its maker’s coating through paint changes and part loss. Forge uses a rough powder finish, Kite has pearl highlights, Bastion has matte layered slate and Vector has a violet glancing tint. Fine machining lines fade at distance. The newest dent also bends reflected light between vertices. Scraped lips catch light and the impact flash falls off faster across distant plates.
- The visible chest, head and gloves of both fighters soften the key light per vertex, including during interpolated replays. Missing gloves stop occluding and missing plates expose a smaller frame. Deck shadows follow the planted end of the foot, knees, low fists and fallen torsos. Reflected color follows the boot and shin materials and fades along the deck. Eco skips the pose lighting, arm shadows and reflections and retains the original 77% scale. Native resolution and 2× MSAA remain the default.
- Local silent comparison in `build/Graphics-1-armor.mp4` at 30 fps. The upper panel shows motion pass 5 and the lower panel shows graphics pass 1. Game seed 78 and bout seed 0 cover Forge versus Kite live, the 0.4× replay and late damage, Bastion versus Vector, then a hybrid [1, 2, 3, 0, 2, 1] versus Kite in Eco. Both HP bar lengths and the clock glyphs matched across 240 paired gameplay frames after thresholding the HUD. The last three stills use identical controlled hits on Forge. Fixed the retired audio call in `tests/damage_closeup.gd` and updated its pose lighting.
- With disposable saves, lighting, factory, damage, career, referee, audio, contact, grappling and combinations passed. The new lighting check fills 56 of 64 ground instances before Pip, removes eight after a glove and lower leg detach and restores them on repair. With only the two robots visible, 3,494 sampled pixels lost over 0.035 luminance under pose shadows at 960 × 540. Returning to Eco restored the sampled colors within 0.01.

| Octagon at 960 × 540, Mesa llvmpipe GLES | Motion 5 | Graphics 1 |
| --- | ---: | ---: |
| Native median frame time, two runs | 116.8–123.1 ms | 116.9–117.3 ms |
| Eco median frame time, median of three runs | 41.5 ms | 43.2 ms |
| Eco p90 frame time, median of three runs | 51.5 ms | 51.3 ms |
| Draw calls, both modes | 152 | 152 |
| Native primitives | 68,264 | 68,264 |

- Offline captures and desktop software timings cannot establish Android performance. Eco showed a small median increase with overlapping run ranges. Verify on hardware. The soft shadows use spheres and the reflections use blurred bands. Thin fins and loose debris have no individual projection. Arena and broadcast polish and Android packaging remain for graphics pass 2.

## Motion pass 5 of 5 — Combinations, spacing and replay continuity

- Compared against `bf6c666` on 12 December 2026 in Godot 4.7.2. In Cape Masters (game seed 78, bout seed 0), Kite returned to guard between a hook, jab and cross. Both bots repeatedly closed to the same range. A stagger could leave a combo bonus active. The local `build/Motion-5-combinations.mp4` compares the opening at normal and quarter speed. Outcomes diverge after the first exchange. The full local `build/BattleBots-Motion-5.mp4` includes game audio, replays, Pip and the exit.
- A balanced fighter can prepare the next move during recovery from a clean ordinary punch. The solved pose carries forward and fades before the new hit window. Changing hands uses the preceding shoulder turn. Kicks still land and powered hands still retract. A stagger or knockdown clears the chain. The AI weighs the opponent’s projected distance and guard, the available hand and affordable moves. It adjusts spacing after short interceptions and misses, takes guarded exits toward the open side and covers the approach against longer arms.
- Replays choose a camera arc from the closest approach in the highlight. Live tracking limits angular drift continuously, and returning from replay holds the latest pose until another simulation tick. In the first recording, five overhead lights crossed the fighters during a high camera move. The lights now share the existing fence section that hides on the camera side.
- `tests/combinations.gd` follows seeds 711–734 through the result across four factory sets and two hybrids. Punch links count a jab, cross, hook or uppercut followed directly by another of those moves after the first or second scoring contact. Gaps measure contact to the next preparation. Spacing excludes falls and active grips. Samples change as the same seeds diverge.

| Observation | Pass 4 | Pass 5 |
| --- | ---: | ---: |
| Median gap between linked punches at 60 Hz | 18 ticks | 12 ticks |
| Punch links overlapping the previous return | 0 / 121 | 101 / 114 |
| Punch links switching hands | 79 / 121 | 96 / 114 |
| Interruptions retaining a chain | 118 | 0 |
| Starts below 18 energy | 270 / 1,070 | 99 / 1,088 |
| Samples within 0.018 units of the 1.598 spacing limit | 9.8% | 6.9% |
| Samples between 1.96 and 2.4 units apart | 21.9% | 32.5% |

- Contact, defense, footwork, strikes, combinations, grappling, damage, audio, voice, career, factory and referee checks used disposable saves. No unsupported kick in 3,225 samples, no punch overlap or gap over 0.08 in 243 contacts, and no jump over 0.15 units in 304 transitions. Toe drift exceeded 1 mm in 110 of 34,337 samples. The throw replay checked for one landing cue at touchdown and no backward step at 120 Hz.
- The referee bout matched the fixed-step result, time and part health at 24, 30, 60 and 120 render updates per second. All 16 moves landed in 200 seeded bouts averaging 25.53 seconds with 94–106 wins, 466 counters, 82 clashes and no decisions. In 72 factory bouts Forge, Kite, Bastion and Vector won 27, 11, 15 and 19 respectively.
- In a separate reach check (seeds 910–945, alternating corners), Kite won 15 of 36 bouts against Vector before this pass. An early version left shorter builds backing into the longer arm’s range and Kite won only six. Covering the approach and measuring exits against both fighters’ reach brought it back to 12. Long reach still gives Vector an advantage. No manufacturer-specific styles or damage adjustments were added.
- Five interleaved desktop runs of 4,200 simulation ticks per version measured medians of 201 and 187 microseconds per tick, with considerable run-to-run variation. The 960 × 540 llvmpipe octagon measured 124.1 ms median, 152 draw calls and 68,264 primitives. The 40.2-second sample is an offline 720p capture at 30 fps with stereo audio. Verified the previously obscured camera move frame by frame. No physical Android measurements. Close armor overlap and occasional foot drift remain.

## Motion pass 4 of 5 — Clinches, throws and landings

- Compared against `ee5aca2` on 12 December 2026. In Cape Masters, Forge touched Kite’s glove and Kite immediately took off. Forge’s hands continued rising after Kite fell away. The loser could also finish rotating well above the mat. The local silent clip `build/Motion-4-grappling.mp4` shows bout seeds 48 (throw), 25 (clinch and reversal) and 22 (hook knockdown and recovery) at normal and quarter speed. Exchanges diverge after the first catch.
- Contact starts a struggle. Both bots step together and pivot around their shared center of mass. The attacker bends at the knees and reaches around the shoulders. The defender braces inside. The arm solve uses the other bot’s actual shoulder positions and each build’s reach. A clinch needs at least one hand in place and a throw needs two. Losing the grip gives the defender a counter opportunity. The same solved poses drive display, contact, part damage and replay.
- Release exchanges equal and opposite horizontal impulses. Relative mass determines launch speed and flight time under gravity. A strike knockdown carries the incoming momentum into a skid. The back settles on impact, one hand braces and the feet gather at different times before the hips rise. Replay now includes touchdown and the landing sound.
- `tests/grappling.gd` covers all 36 ordered pairings of four factory sets and two hybrids for each move, plus a detached fist and forced separation. Both versions scored 35 throws and 35 clinches. Measured glove contact at scoring against the opposite shoulder within 0.042 world units. Pass 3 scored on the initial catch. Pass 4 scores at release.

| Controlled exchanges | Pass 3 | Pass 4 |
| --- | ---: | ---: |
| Throws with both gloves on the shoulders | 0 / 35 | 35 / 35 |
| Clinches with both gloves on the shoulders | 0 / 35 | 35 / 35 |
| Largest horizontal step of either bot during a clinch sequence | 0.213 | 0.042 |
| Fully prone samples over 0.05 units above the mat during throws | 501 | 0 |
| Leg spans above 1.21 times the kit scale during throw knockdowns | 210 | 0 |

- Godot 4.7.2 passed grappling, contact, footwork, strikes, defense, damage, career, factory, audio and referee tests with disposable saves. The audio test checks a recorded throw for a single landing cue at touchdown. At 24, 30, 60 and 120 render updates per second the referee bout matched the fixed-step outcome, time and part health. All 3,754 kick samples had support and none of 361 strike transitions exceeded 0.15 units.
- All 16 moves landed across 200 bouts averaging 23.91 seconds with 100–100 wins, 223 clinches and 189 throws. Factory wins in 72 bouts were Forge 20, Kite 11, Bastion 22 and Vector 19. Kite still trails in this sample.
- Five interleaved desktop runs of 4,200 simulation ticks per version gave medians of 177 and 187 microseconds per tick. The 960 × 540 llvmpipe octagon measured 112.1 ms median with 152 draw calls. No physical phone tests. The fall and grip poses are procedural. Armor and forearms can still overlap at close quarters, and the controlled throws showed peak one-tick head travel of 0.207 units versus 0.175 before.

## Motion pass 3 of 5 — Contact, defense and recoil

- Compared against `1f8219d` on 12 December 2026. In Cape Masters, Kite’s hook sank into Forge’s head before the head snapped back. A cross into a raised guard moved both arms together. The local silent clip `build/Motion-3-contact.mp4` shows the same two openings (bout seeds 9 and 101) side by side at normal and quarter speed.
- Each sweep covers only the active fraction of a tick. The striking limb stops extending at first contact. A jammed glove, including an extended piston, pushes back into the elbow as the shoulders finish turning. Damage, display and replay use the corrected pose. Colliding attacking limbs resolve once. For separate hits in the same tick the second sweep runs again against the corrected pose.
- Both bots receive opposing horizontal impulses on strikes. The head and torso recoil along the blow and settle over time. Only a raised elbow, forearm or glove in front of the body can block. The intercepting arm flexes first. Blocks interrupt combinations, slips favor the outside of an incoming punch, and a close miss opens a single counter opportunity during recovery.
- Measured seeds 711–734 for up to 12 seconds each across four factory sets and two hybrids. The same seeds can diverge after contact. Overlap measures positive penetration of the two contact spheres in the recorded pose, in world units. Hard hits exclude grabs and knockdowns and deal over 10 damage.

| Observation | Pass 2 | Pass 3 |
| --- | ---: | ---: |
| Mean glove overlap on impact | 0.0690 | 0.0004 |
| Punches with overlap over 0.08 | 106 / 263 | 0 / 272 |
| Early recovery samples with overlap over 0.08 | 138 | 7 |
| Shoulder hits counted as blocks | 6 / 41 | 0 / 27 |
| Mean head travel one tick after a hard hit | 0.200 | 0.059 |
| Head travel over 0.15 after a hard hit | 51 / 99 | 7 / 96 |

- Godot 4.7.2 passed the new defense test plus contact, footwork, strikes, referee, damage, career, factory and audio checks with disposable saves. No glove gap exceeded 0.08 on impact. All 3,703 kick samples had support. No jumps over 0.15 in 343 strike transitions. The referee bout matched the fixed-step result, time and part health at 24, 30, 60 and 120 render updates per second.
- All 16 moves landed in 200 bouts averaging 23.72 seconds, with 110–90 wins, 567 blocks, 431 counters and 68 clashes. Factory wins across 72 bouts were Forge 22, Kite 15, Bastion 17 and Vector 18.
- Three interleaved desktop runs of 4,200 simulation ticks per version gave medians of 167 and 180 microseconds per tick. The 960 × 540 llvmpipe octagon measured 109.2 ms median with 152 draw calls. No physical Android measurements. Swept spheres approximate the visible parts. Brief overlap remains during withdrawal, and grabs and falls still use the earlier procedural motion.

## Motion pass 2 of 5 — Strike preparation, delivery and recovery

- Compared against `f9c79ff` on 12 December 2026. Forge versus Kite in Cape Masters showed synchronized hip and shoulder turns and a high kick that swept back out before the next action. The local silent clip `build/Motion-2-strikes.mp4` compares bout seeds 0 (uppercut and hook) and 27 (high kick) at normal and quarter speed. The second exchange diverges after contact. Forge now completes its cross.
- The pelvis drives the turn first. The chest follows through briefly after the striking limb stops extending. Jabs, hooks, uppercuts and overhead blows use different preparations, elbow angles and wrist rotation. The free hand covers the cheek. Grabs keep a two-handed preparation. Kicks fold at the knee before extension, use a moving knee hinge through horizontal and tuck back toward the body on return. Recovery starts at the contact phase and finishes by the earliest legal follow-up. Visible joints, swept volumes and replay use the same fixed-step pose.
- `tests/strikes.gd` checks all 14 non-grappling moves on both sides of four factory sets and two hybrid kits. It also samples the first 12 seconds or until the result for seeds 711–734. Transition measurements use the striking hand or ankle in fighter space on the first tick of the next action after contact, excluding stagger and knockdown interrupts. Large displacements are a diagnostic for snapping. Fight outcomes and sample counts can change with the poses.

| Observation | Pass 1 | Pass 2 |
| --- | ---: | ---: |
| Mean hand or ankle travel on transition, local units | 0.170 | 0.012 |
| Maximum travel on transition | 1.035 | 0.079 |
| Transitions over 0.15 units | 106 / 322 | 0 / 329 |
| Striking elbow or knee moved over 0.45 units within a move | 22 / 15,153 | 0 / 15,443 |

- Godot 4.7.2 passed strike, footwork, swept contact, factory, damage, audio, referee and career checks with disposable saves. No unsupported kick samples in 3,400 ticks. The seeded referee fight matched the fixed-step result, time and part health at 24, 30, 60 and 120 render updates per second. All moves landed in 200 bouts, averaging 23.30 seconds with 113–87 wins. In 72 factory bouts Forge, Kite, Bastion and Vector won 27, 9, 23 and 13 respectively. Investigate guard contact and reach before drawing balance conclusions.
- Median of three interleaved desktop runs of 4,200 simulation ticks each rose from 154 to 170 microseconds per tick. The 960 × 540 llvmpipe opening measured 104.3 ms median and 152 draws, unchanged draw count. No physical phone measurements. Close-range overlap, interruptions and the reaction to an early block still need review. Contact uses swept spheres and the pose remains procedural.

## Motion pass 1 of 5 — Footwork and balance

- Compared Godot 4.7.2 against `64e595b` on 12 December 2026. In the Cape Masters opening (game seed 78, bout seed 2362381467), boots turned with the torso and followed the moving fighter right up to touchdown. During Kite’s high kick against Forge in bout seed 27 the support foot took another step under the kick. The local comparison `build/Motion-1-footwork.mp4` shows both versions at 1× and 0.4× for the approach and 0.25× for the kick.
- Both the position and heading of a planted foot now stay fixed in world space. The stepping foot predicts a landing, adjusts early, then rolls and eases into contact. The hips follow the supporting leg and compress to keep joints within reach. A kick pivots the loaded boot around its contact point. Staggers retain the planted anchors while an interrupted kick unwinds. Acceleration and turn rate build with mass-dependent limits. Steering brakes into the fence while allowing travel along it.
- `tests/footwork.gd` samples the first 12 simulation seconds or until the result for seeds 711–734 across four factory sets and two hybrids. It excludes downed fighters and detached legs. These are samples at 60 Hz, not counts of distinct attacks. Identical seeds can diverge when contact changes.

| Observation | Baseline | Pass 1 |
| --- | ---: | ---: |
| Toe moved over 1 mm between grounded samples outside kicks | 12,261 / 36,154 | 108 / 36,785 |
| Stepping ankle moved over 16.7 mm horizontally on its landing tick | 1,234 / 1,810 | 34 / 1,952 |
| Both ankles above 0.135 local units during a kick | 412 / 3,214 | 0 / 2,860 |
| Hip to ankle distance above 1.215 times leg scale | 273 | 0 |

- Footwork, contact, damage, factory, career, audio and referee tests passed with disposable saves. Running the referee check at 24, 30, 60 and 120 render updates per second matched the fixed-step winner, fight time and part health. The 200-bout simulation averaged 20.53 seconds, with 121–79 wins and all 16 moves landing. The 72 factory bouts gave Forge, Kite, Bastion and Vector 21, 10, 26 and 15 wins. These results warrant more balance sampling, particularly for Kite.
- With Forge versus Kite, the median of three headless runs rose from 141 to 164 microseconds per simulation tick (4,200 timed ticks per run). At 960 × 540 on llvmpipe, the opening averaged 152 draws in both versions. Median software frame time changed from 106.4 to 116.6 ms in the arena and from 98.8 to 110.8 ms in the unchanged garage. The software timings varied across runs and do not measure Android performance.
- Remaining issues include some toe travel during pivot recovery and abrupt transitions out of strikes. Support is a procedural constraint. The measurements do not cover one-legged motion, knockdown landings or sustained phone performance.

## Version 0.4.1

- Compared the referee's position during the opening camera sweep, several strikes, a throw, a replay and evacuation at 1280 × 720. The entrance now follows the centre of the moving camera. Pip patrols the far side and can briefly pass behind a fighter or outside a tight replay shot.
- `tests/referee.gd` follows a seeded Cape Masters fight from the introduction to the result. It checks clearance, both sides of the patrol, hit and knockdown reactions, pause, replay interpolation and the stretcher salute. It runs the combat simulation separately with the same seed and compares the winner, elapsed fight time and remaining part integrity.
- The model uses a shared metal material, a dedicated visor shader, two independently animated fan housings and one shadow in the floor batch. Two synthesized referee calls bring the bank to 80 sounds.

## Version 0.4.0

- `tests/audio_test.gd` checks the 78 loaded cues, seamless loop bounds, selection without consecutive repeats, priority under a full pool, mute and pause, silent voice training, landing once per fall, the struck part’s resonance and reuse of the same impact sounds at lower pitch during replay.
- A 17.36-second stereo engine capture of the Cape Masters final at 30 fps measured −14.7 LUFS integrated and −1.3 dB true peak in FFmpeg. The first recording exposed a repeated floor hit while a fighter stayed down. A per-fighter landing flag now suppresses repeats until the fighter rises. A mono check with a 270 Hz high-pass and 6.2 kHz low-pass approximated limited speaker bandwidth.
- A headless Godot 4.7.2 comparison alternated between creating the previous and current audio nodes. After one warm-up per version, five runs each gave medians of 413.0 ms for the previous procedural startup and 8.6 ms for the prebuilt bank. These measurements cover the audio node during desktop startup only. The bank takes 6.15 MiB and adds about 5.6 MiB to the APK.
- The generator reproduced the bank byte for byte with NumPy 2.3.5 and SciPy 1.17.0. The bank inside Android version code 6 matches the desktop bank. The package passed signature and 16 KB alignment checks using the same certificate as 0.3.0. The contact, damage, 200-bout simulation, voice, career and factory tests also passed.
- Physical phone speaker response, microphone feedback, output latency and frame pacing still need hardware testing.

## Version 0.3.0

- Compared the four factory builds with identical orange paint at 1280 × 720, checked the rear mechanisms, and rendered two cup finals with all four makers. The garage can preview unowned sets and return to a mixed build without spending credits.
- `tests/factory.gd` solves idle and guard poses for 4,096 equipment combinations. It checks finite joint coordinates, shoulder alignment, arm reach and foot height. It also checks previews, fitting, cup equipment, shop navigation and the visibility of moving attachments on broken armor. The pose checks do not test every mesh for clipping during every attack.
- All attack types, blocks, counters and knockdowns occurred in 200 seeded simulations averaging 20.31 seconds. The career, voice, contact and damage tests passed.
- `tests/factory_bouts.gd` compares each pairing over 12 fights, alternating corners. During tuning, Vector went from 5 to 15 wins in 36 bouts after limiting extra attack distance to the extra length of the arms, moving away after long straight punches and drawing back the fist when crowded. The final counts were Forge 20, Kite 12, Bastion 25 and Vector 15. These are tuning seeds. Bastion beat Vector 11–1, so that matchup deserves more testing.
- On Mesa llvmpipe at 960 × 540, the final isolated benchmark measured 101.7 ms median and 194 draws in the garage, then 117.6 ms and 148 draws during the opening fight. The opening includes new factory identifiers and the new opponent selection changes the matchup. These software timings cannot predict Android frame rates.
- Android version code 5 passed signature verification and 16 KB zip alignment checks. Its certificate matches version 0.2.2. Physical device testing remains outstanding.

## Version 0.2.2

The fight HUD now reads from the displayed replay frame. The damage test verifies each manufacturer's starting durability, independent fighter state, partial damage, the detached side and restoration of HP, energy and slot integrity on rewind. A graphical check at 960 × 432 and 1280 × 720 covers the live and paused layouts, including a stress case with every slot damaged. Screen cutouts on physical phones still need verification.

## Version 0.2.1

- The damage test injects hits into each manufacturer's six slots and checks the side, material, visible cable ends, debris and the state before and after a replay seek. It also checks the fixed batch limits of 112 luminous particles and 64 vapor or fluid instances. Eco emits fewer sparks and keeps at most 10 drifting steam puffs.
- The close-up is a controlled sequence of hits against a posed bot. Run `godot --write-movie /tmp/wear.avi --fixed-fps 30 -s tests/damage_closeup.gd` to reproduce it. This sequence tests visual transitions, independently of the AI's choice of attacks.
- The 960 × 540 software-renderer benchmark recorded 109.9 ms median in the garage and 129.1 ms in the opening of a bout. The 0.2.0 figures were 111.1 ms and 127.0 ms respectively. The opening fight averaged 115 draws in both builds. A late fight with multiple torn panels, leaks and loose pieces can cost more. Hardware performance remains unmeasured.
- The visual damage model uses local vertex displacement, procedural materials, separate torn geometry and approximate ballistic debris. Damage does not reshape the collision volumes. Detached assemblies lose their strike volumes. No career repair cost is added.

## Version 0.2.0

- In 200 seeded matchups each of the 16 moves landed, including all eight equipment specials. Side wins were 106 and 94. Fights lasted 13.27 to 31.13 simulated seconds with a mean of 20.61. Every bout ended in a knockout. This batch gives no evidence about the decision branch or player preferences.
- An isolated guard test required exactly one contact per special. The swept contact tests also checked a miss, an approaching forearm intercepting a strike aimed at a head, disabled limbs, foot planting and conservation of momentum during body separation.
- Career tests exercised Native and Eco modes, shop and equipment persistence, coaching, replays, evacuation, results and cup rewards. Three synthetic audio cues passed with tempo changes. The test did not use a physical microphone.
- The APK was built for ARM64 and API 24 or later. Installation, sustained frame rates, thermal behavior and battery consumption still need testing on phones.

### Lighting comparison

Godot 4.7.2 ran the same seeded frames on Mesa llvmpipe with OpenGL ES 3.2 at 960 × 540 and VSync off. Each scene used 16 warm-up frames and 48 measured frames. These are single-run timings from CPU rendering. The small differences in frame time may reflect run-to-run variation.

| Scene | Median before / after | 90th percentile before / after | Mean draws before / after | Mean primitives before / after |
| --- | --- | --- | --- | --- |
| Garage | 107.2 / 111.1 ms | 149.0 / 153.6 ms | 195 / 191 | 31,606 / 31,626 |
| Octagon | 128.9 / 127.0 ms | 170.7 / 165.4 ms | 124 / 115 | 79,553 / 71,282 |

Reproduce in a graphical session with a fresh save folder.

```sh
XDG_DATA_HOME=$(mktemp -d) godot --audio-driver Dummy --disable-vsync --rendering-driver opengl3_es --resolution 960x540 -s tests/render_benchmark.gd
```

The baseline is commit `998c5bb` with the same benchmark script. The update uses a precomputed reflection texture for the armor, one instanced batch for projected shadows and blurred lower-body reflections, and simpler shading on the cage. Reflections do not capture moving opponents. The model approximates limb contact, grip and surface damage. Near guards can intersect and a joint can stretch during extreme poses.

## Version 0.1.0 history

Three reviewers played separate sessions with isolated saves, virtual displays, simulated pointer input and dummy audio. The project also ran with the OpenGL ES 3.2 software renderer at 1380 × 648. Mobile device results remain unmeasured.

| Pass | Observation | Builder response |
| --- | --- | --- |
| 1 | A knockout, all calls, a purchase and Sydney entry worked. Fighters crowded each other, the replay clipped against the HUD, paint disagreed with the health bar, and a damaged bot floated. | Widened shots, increased spacing outside grapples, matched bar colors, shifted weight after leg loss and added preview deltas. |
| 2 | After a Pacific Cup win, leaving results lost the first win. Energy, coaching duration and breakage were unclear. | Saved per-city progress and added a restart test, recovery display, coaching explanation and damage key. Changed venue signs and floor accents by city. |
| 3 | At 960 × 432 a reviewer won the Atlantic opener, collected 290 credits, bought a 240-credit head, repainted and reopened the game. The second bout resumed with the correct balance and equipment. | Separated health and energy labels, improved small text and fixed direct shop navigation. Close guards can still overlap. |

### Earlier measurements

- A fixed batch of 200 seeded bouts completed in 15.0 to 36.5 simulation seconds, averaging 24.6 seconds. The two sides won 95 and 105 times. Every attack type, blocks, counters and knockdowns appeared. These numbers measure coverage. Further balance testing is needed.
- In the opening shot, visible triangle counts for the arena dropped from 121,360 to 24,500 after simplifying crowd profiles and cage links. The total including two bots fell from about 147,000 to about 50,000. Counts exclude HUD, sprites and particles. They do not predict frame rate, battery use or thermals.
- The ARM64 APK passed signature verification with v2 and v3 and a 16 KB page alignment check. The Linux release started successfully. No physical Android device was available.
- The gameplay video is a fixed 30 fps Godot capture with a seeded quick opponent and a coach call. It predates the final HUD labeling, mix levels and audience mesh optimizations. It does not measure live phone performance.

## Work before a commercial release

1. Test installation, suspend and resume, safe areas, input permissions, sustained frame pacing, memory, thermals and battery use across physical ARM64 phones. Validate the voice matcher against varied speakers, game audio, room noise and denied permissions.
2. Refine foot planting, guard separation, throw contacts and the transition between live damage and replay. Broken panels and limb removal use damage thresholds and simplified debris motion.
3. Expand opponent silhouettes, audience variation and arena dressing. Refine the mix on phone speakers. Test tuning and economy with players over many sessions.
4. Clear the proposed title and branding before distribution, provide production signing and store materials, and run a separate iOS device pass after export.
