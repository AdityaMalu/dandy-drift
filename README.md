# Dandy Drift

A free, open-source **draw-to-bounce** endless drifter made with [Godot 4.8](https://godotengine.org).
Draw springy vines under **Dandy**, a little dandelion puff, to keep it flying across a sunny village.

![Gameplay](docs/screenshot-play.png)

## Play it
- **Windows:** download `DandyDrift.exe` from the [Releases](../../releases) page and double-click it. It's a single file and needs no install.
  Windows SmartScreen may warn because the file isn't code-signed. Click *More info → Run anyway*.
- **Android:** download `DandyDrift.apk` from [Releases](../../releases) on your phone and open it.
  Android will ask you to allow installs from your browser or file manager the first time ("Install unknown apps").
  It needs no permissions and runs on any ARM phone with Android 7 or newer.
- **iOS:** coming later (needs a Mac to build).
- **From source:** install Godot 4.8, open `project.godot`, and press **F5**.

## How to play
- **Drag** (mouse or finger) to draw a vine. Dandy bounces off it once, then the vine snaps.
- **Tap** to drop a short flat vine.
- Bounces are true reflections: tilt a vine down-right to launch forward, or up-right (top-right to bottom-left) to send Dandy backward.
- The screen scrolls on its own. Its **left edge is a bouncy wall** that knocks Dandy back to the right at the same speed it hit.
- There is a **height limit**: a wavy wind line appears near the top of the screen, and Dandy gets knocked back down if it flies into it. No skipping the hazards by soaring over everything.
- Touch the ground and Dandy gets *planted* and the run ends. Flying critters and spike balls *pop* Dandy.
- **Score** = metres travelled + 5 × coins.
- **Esc** or the **II** button pauses the game.

### Power-ups
| Icon | Name | Effect |
|---|---|---|
| Wings | **Gust** | 4.5 s of fast golden flight, invincible |
| Bubble | **Bubble Shield** | Survives one ground touch or critter hit |
| Star | **Magnet** | Pulls in nearby coins for 9 s |

## Tuning panel (F1)
Press **F1** in game to open sliders for gravity, bounce strength, bounciness, scroll speeds, wind, wall bounciness, vine length, camera follow point, and the height limit and ceiling bounce.
The game pauses while the panel is open. Values save to `user://tuning.cfg`. **Copy values** puts them on the clipboard.
The panel works when running from Godot, or in a release build launched with `-- --tune`. Store builds hide it.

## Building
1. Install Godot 4.8 and its export templates (*Editor → Manage Export Templates*).
2. `export_presets.cfg` includes a **Windows Desktop** preset. It points at a custom template path on the original developer's machine: clear *Custom Template* in the export dialog to use your installed templates.
3. Export from the editor, or from the command line:
   ```bash
   godot --headless --path . --export-release "Windows Desktop" build/windows/DandyDrift.exe
   ```

### Android
1. Install the Android SDK (command-line tools, `platform-tools`, `build-tools` 36.x, `platforms;android-36`) and a JDK 17+.
2. In Godot, set *Editor Settings → Export → Android → Android SDK Path* and *Java SDK Path*.
3. Signing: supply your own release keystore with the environment variables
   `GODOT_ANDROID_KEYSTORE_RELEASE_PATH`, `GODOT_ANDROID_KEYSTORE_RELEASE_USER` and `GODOT_ANDROID_KEYSTORE_RELEASE_PASSWORD`. Keystores are never stored in this repo.
4. `godot --headless --path . --export-release "Android" build/android/DandyDrift.apk`

On Android, the back button pauses a run, and the game auto-pauses when you switch apps.

### Google Play (AAB)
The **Android Play Store** preset builds a signed Android App Bundle with Gradle (it needs the Android build template in `android/build`, which Godot installs from *Project → Install Android Build Template*).
Store listing text, graphics and a step-by-step Play Console guide are in [`docs/play-store/`](docs/play-store/PUBLISHING_GUIDE.md).

## Tester emails on each release
`.github/workflows/notify-testers.yml` emails every tester a **direct APK download link** whenever a GitHub release is published. Attachments over 25 MB are rejected by most email providers, so the email links to the APK instead of attaching it.
Setup (repository owner): add the secrets `SMTP_USERNAME`, `SMTP_PASSWORD` (a Gmail *App Password*) and `TESTER_EMAILS` (comma-separated) under *Settings → Secrets and variables → Actions*. Testers are sent as BCC and their addresses are never stored in the repo.
Re-send manually from *Actions → Email testers about a new release → Run workflow*.

## Project layout
- `scripts/game.gd`: game flow, physics, camera, spawning, scoring
- `scripts/puff.gd`: the hero, drawn procedurally
- `scripts/vine.gd`: player-drawn vines
- `scripts/entity.gd`: coins, critters, spikes and power-ups
- `scripts/backdrop.gd`: sky, sun, clouds and parallax hills
- `scripts/decor.gd`: cottages, fences, bushes
- `scripts/ui.gd`: menus and HUD
- `scripts/tune.gd`, `scripts/tune_panel.gd`: feel values and the F1 panel
- `scripts/save.gd`, `scripts/sfx.gd`: autoloads for saving and audio
- `tools/make_icon.gd`: renders the app icon
- `assets/`: CC0 art and audio (see [CREDITS.md](CREDITS.md))

## Testing
- `godot --path . -- --autoshot=<folder>` runs a bot through every screen and saves screenshots to the folder.
- `godot --headless --path . -- --physics-test` checks the backward bounce and the left-wall bounce, and prints the results.

## Privacy
Dandy Drift collects no data, shows no ads and needs no internet. See [PRIVACY.md](PRIVACY.md).

## License
- **Code:** [MIT](LICENSE).
- **Art, audio and fonts:** CC0 / public domain, by Kenney and OpenGameArt contributors. See [CREDITS.md](CREDITS.md).

Contributions are welcome. Open an issue or a pull request.
