# Playtest record

Three reviewers played separate sessions with isolated saves, virtual displays, simulated pointer input and dummy audio. The project also ran with the OpenGL ES 3.2 software renderer at 1380 × 648. Mobile device results remain unmeasured.

| Pass | Observation | Builder response |
| --- | --- | --- |
| 1 | A knockout, all calls, a purchase and Sydney entry worked. Fighters crowded each other, the replay clipped against the HUD, paint disagreed with the health bar, and a damaged bot floated. | Widened shots, increased spacing outside grapples, matched bar colors, shifted weight after leg loss and added preview deltas. |
| 2 | After a Pacific Cup win, leaving results lost the first win. Energy, coaching duration and breakage were unclear. | Saved per-city progress and added a restart test, recovery display, coaching explanation and damage key. Changed venue signs and floor accents by city. |
| 3 | At 960 × 432 a reviewer won the Atlantic opener, collected 290 credits, bought a 240-credit head, repainted and reopened the game. The second bout resumed with the correct balance and equipment. | Separated health and energy labels, improved small text and fixed direct shop navigation. Close guards can still overlap. |

## Measurements

- A fixed batch of 200 seeded bouts completed in 15.0 to 36.5 simulation seconds, averaging 24.6 seconds. The two sides won 95 and 105 times. Every attack type, blocks, counters and knockdowns appeared. These numbers measure coverage. Further balance testing is needed.
- In the opening shot, visible triangle counts for the arena dropped from 121,360 to 24,500 after simplifying crowd profiles and cage links. The total including two bots fell from about 147,000 to about 50,000. Counts exclude HUD, sprites and particles. They do not predict frame rate, battery use or thermals.
- The ARM64 APK passed signature verification with v2 and v3 and a 16 KB page alignment check. The Linux release started successfully. No physical Android device was available.
- The gameplay video is a fixed 30 fps Godot capture with a seeded quick opponent and a coach call. It predates the final HUD labeling, mix levels and audience mesh optimizations. It does not measure live phone performance.

## Work before a commercial release

1. Test installation, suspend and resume, safe areas, input permissions, sustained frame pacing, memory, thermals and battery use across physical ARM64 phones. Validate the voice matcher against varied speakers, game audio, room noise and denied permissions.
2. Refine foot planting, guard separation, throw contacts and the transition between live damage and replay. Combat uses timed reach checks and authored poses. Broken panels and limb removal use damage thresholds and simplified debris motion.
3. Expand opponent silhouettes, audience variation and arena dressing. Refine the mix on phone speakers. Test tuning and economy with players over many sessions.
4. Clear the proposed title and branding before distribution, provide production signing and store materials, and run a separate iOS device pass after export.
