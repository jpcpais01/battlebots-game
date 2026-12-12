# BattleBots

[Download the Android APK](https://raw.githubusercontent.com/jpcpais01/battlebots-game/refs/tags/v0.1.0/BattleBots.apk) · [Release notes](https://github.com/jpcpais01/battlebots-game/releases/tag/v0.1.0)

Version 0.1.0 is a test build for ARM64 phones running Android 7.0 or later with OpenGL ES 3.

An Android-first, landscape 3D spectator game built with Godot 4.7.2. This is a playable development build. The Android package uses the release template and a local test signing identity. It has not been submitted to a store.

## Play

- **Garage** — Select a slot and fit a part, tap a paint swatch or drag the model to rotate it. The pencil beside the bot name cycles through callsigns. Six slots and four manufacturers give 4,096 equipment combinations before paint.
- **Parts Shop** — Preview the model and rating differences before buying. Forge emphasizes power, Kite speed, Bastion armor and Vector reach. Parts also change height and mass. In Settings, **Unlock all parts** lets you experiment for free. Turning it off replaces unowned components with stock components.
- **Quick Fight** — Your current bot meets a randomly assembled opponent. The colored bar is health. The white bar is energy. An exclamation mark identifies a damaged part and a cross identifies a broken one. The opponent can lose armor without losing the underlying frame.
- **Coaching** — Tap Attack, Defend or Target Head. Each call biases decisions for five simulation seconds. A new call replaces the previous one. Calls cannot force an animation, guarantee a hit or interrupt a knockdown. Pause explains the damage key.
- **World Tour** — Select a cup from the globe or list. Win three consecutive fights in that cup to earn its title and a bonus. A loss ends that run. Other cities retain their own progress. Wins, purchases, paint, options and cup records are stored in the local career file.
- **Voice Coach** — Optional and off by default. From Settings, train one example of each phrase and grant microphone access if prompted. Wait for the prompt before speaking. Use headphones and a quiet room. It compares patterns locally and may miss or confuse similar calls. Retrain a cue or clear all samples in the same menu. Stored features are in `user://calls.cfg`. Raw microphone audio stays in memory during processing. No cloud recognition or account is involved.

## Run and export

Open `project.godot` with Godot 4.7.2 and run the main scene. The project has no add-on dependencies. Install the matching export templates for packaging. The Linux executable has the project embedded. For Android, set the Java SDK and Android SDK paths in the Godot editor and configure release signing using Godot's environment variables or local export credentials. Signing secrets are excluded from the project. A different signing identity cannot update the supplied test APK in place.

```sh
godot --headless --import
godot
mkdir -p build
godot --headless --export-release Android build/BattleBots.apk
godot --headless --export-release Linux build/BattleBots.x86_64
```

The Android preset targets ARM64 with OpenGL ES 3, SDK 36 and a minimum API level of 24. A compatible phone can install the test APK directly. The only requested runtime permission is microphone access. For a future iOS version, export on macOS with matching templates, provide the microphone purpose string, set the bundle identifier and signing team in Xcode and validate device rendering and microphone behavior. No iOS binary is included.

## Implementation

- `forge.gd` and `chassis.gd` generate beveled rigid assemblies, pistons, part details and a two-link inverse kinematics rig. `metal.gdshader` implements analytic studio lighting. Each rigid assembly shares one mesh surface. `hall.gd` batches the audience and arena, hides near cage panels and builds the garage.
- `bout.gd` runs seeded decisions at 60 ticks per second. It samples actions from range, equipment, stamina, momentum, damage, opponent behavior and active calls. Contact resolves against timing, range, guard and evasion. This is a rule-based fight model with procedural motion. It does not simulate rigid-body contacts or material fracture.
- `broadcast.gd` controls the camera, interpolated replay history, effects, detached pieces and evacuation. `audio.gd` synthesizes the game audio. `voice.gd` uses short spectral windows and dynamic time warping against enrolled sounds.
- `hud.gd` draws a scalable touch interface. Godot scales the 3D view at native resolution by default. Eco mode uses 77% on each axis. `globe.gd`, `earth.gdshader` and `map.svg` use a hand-drawn approximate coastline and procedural terrain and clouds.
- All game models, animations, effects, sounds, icons and map art were authored for this project. The Godot runtime, its bundled UI font and platform libraries have their own licenses. See [engine notices](ENGINE-NOTICES.txt).

## Verification

Run the development engine for assertions. Use separate save storage for the career test.

```sh
godot --headless -s tests/simulation.gd
godot --headless -s tests/voice_test.gd
XDG_DATA_HOME=$(mktemp -d /tmp/bb-test-XXXXXX) godot --headless -s tests/career.gd
```

The simulation test covers 200 seeded matchups. The career test injects cup outcomes to cover reward branches, reloads the save, then plays a full quick fight through replay, evacuation and results. The voice test exercises synthetic tones with tempo changes. See [playtest notes](PLAYTEST.md) for limitations.
