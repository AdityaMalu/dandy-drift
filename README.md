# Dandy Drift

A free, open-source **draw-to-bounce** endless drifter made with [Godot 4.8](https://godotengine.org).
Draw springy vines under **Dandy**, a little dandelion puff, to keep it flying across six worlds.

![Gameplay](docs/screenshot-play.png)

## Play it
- **Windows:** download `DandyDrift.exe` from the [Releases](../../releases) page and double-click it. It's a single file and needs no install.
  Windows SmartScreen may warn because the file isn't code-signed. Click *More info → Run anyway*.
- **Android:** download `DandyDrift.apk` from [Releases](../../releases) on your phone and open it.
  Android will ask you to allow installs from your browser or file manager the first time ("Install unknown apps").
  It only uses internet access (for the optional leaderboard) and vibration, and it runs on any ARM phone with Android 7 or newer.
- **iPhone and iPad (iOS 15+):** download `DandyDrift-iOS.ipa` from [Releases](../../releases). It is not on the App Store and not signed by Apple, so you install it from a computer with a sideloading tool such as [AltStore](https://altstore.io) or [Sideloadly](https://sideloadly.io), using your own free Apple ID. Apple makes apps installed this way expire after 7 days; refresh them with the same tool.
- **From source:** install Godot 4.8, open `project.godot`, and press **F5**.

## How to play
- **Drag** (mouse or finger) to draw a vine. Dandy bounces off it once, then the vine snaps.
- **Tap** to drop a short flat vine.
- Bounces are true reflections: tilt a vine down-right to launch forward, or up-right (top-right to bottom-left) to send Dandy backward.
- The screen scrolls on its own. Its **left edge is a bouncy wall** that knocks Dandy back to the right at the same speed it hit.
- There is a **height limit**: a wavy wind line appears near the top of the screen, and Dandy gets knocked back down if it flies into it. No skipping the hazards by soaring over everything.
- Touch the ground and Dandy gets *planted* and the run ends. Flying critters and spike balls *pop* Dandy.
- **Perfect Bounce:** land in the middle of a vine (nothing marks it, so judge it by eye) to bounce higher and score 5 points times your streak, up to ×5.
- **Score** = metres travelled + 5 × coins + perfect bounce points.
- **Your garden:** every run of 20 m or more grows a flower. There are 12 kinds, and longer runs grow rarer ones.
- The first run includes a short **tutorial**. Replay it from *Settings → How to play*.
- **Settings** (the cog wheel) has sound, vibration and a **battery saver**.
- **Esc** or the **II** button pauses the game.

### Power-ups
| Icon | Name | Effect |
|---|---|---|
| Wings | **Gust** | 4.5 s of fast golden flight, invincible |
| Bubble | **Bubble Shield** | Survives one ground touch or critter hit |
| Star | **Magnet** | Pulls in nearby coins for 9 s |

## Coins, shop and worlds
Every coin you collect is banked when the run ends. Spend coins on:

| What | Where | Details |
|---|---|---|
| **Worlds** | Menu, with the arrows next to the world name | **Sunny Meadow** (free). **Seaside Cliffs** (600): sea breezes push Dandy back and forth. **Snowy Peaks** (1500): icy vines bounce 12% harder but crack 1.6 s after you draw them, and the sky ceiling is lower. **Sunset Dunes** (2200): columns of warm air lift Dandy up. **Candy Hills** (3200): the cake ground bounces your first fall of each run. **Moonlit Vale** (4500): low gravity under the stars. |
| **Upgrades** | Shop → Upgrades | 5 levels each. **Longer Vines** (+40 px), **Power-up Time** (+15% gust and magnet), **Coin Bonus** (+10% coins banked). |
| **Skins** | Shop → Skins | Classic, Golden (400), Blossom (400), Mint (400), Bumble (600), Peppermint (700), Frost (800), Ember (1000), Midnight (1200), Rainbow (1500), Galaxy (2500). Looks only. **Daystar** and **Champion** can only be won, see *High scores* below. |
| **Second Chance** | Shop → Boosts | 150 each, hold up to 5. Used automatically the first time Dandy falls in a run: it springs back up with 2 s of invulnerability. |

**Daily missions** (menu → Missions): three new missions every day, such as "Collect 50 coins in one run". Finishing one pays 40–120 coins.
Each world remembers its own best distance. All prices and mission values live in `scripts/catalog.gd`.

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
The released app uses a slim Godot engine without 3D, Vulkan, VR, navigation or physics nodes, which cuts the download by more than half. [`.github/workflows/android-engine.yml`](.github/workflows/android-engine.yml) compiles it on GitHub and plays through the game with it in an Android emulator. To use it, download the run's `android-templates` artifact and set *Custom Template → Release* to its `android_release.apk`. Godot's standard template works too; the app is just bigger.

1. Install the Android SDK (command-line tools, `platform-tools`, `build-tools` 36.x, `platforms;android-36`) and a JDK 17+.
2. In Godot, set *Editor Settings → Export → Android → Android SDK Path* and *Java SDK Path*.
3. Signing: supply your own release keystore with the environment variables
   `GODOT_ANDROID_KEYSTORE_RELEASE_PATH`, `GODOT_ANDROID_KEYSTORE_RELEASE_USER` and `GODOT_ANDROID_KEYSTORE_RELEASE_PASSWORD`. Keystores are never stored in this repo.
4. `godot --headless --path . --export-release "Android" build/android/DandyDrift.apk`

On Android, the back button pauses a run, and the game auto-pauses when you switch apps.

### iOS
No Mac needed: [`.github/workflows/ios.yml`](.github/workflows/ios.yml) builds the app on GitHub's Macs whenever a release is published, plays through it in an iPhone simulator, and adds `DandyDrift-iOS.ipa` to the release. Start it by hand from *Actions → iOS build → Run workflow*.
On your own Mac: export the **iOS** preset (it creates an Xcode project), open it in Xcode, choose your team and run it on your device.

### Google Play (AAB)
The **Android Play Store** preset builds a signed Android App Bundle with Gradle (it needs the Android build template in `android/build`, which Godot installs from *Project → Install Android Build Template*).
Store listing text, graphics and a step-by-step Play Console guide are in [`docs/play-store/`](docs/play-store/PUBLISHING_GUIDE.md).

## Tester emails on each release
`.github/workflows/notify-testers.yml` emails every tester **direct Android and iPhone download links** for each GitHub release, once its iPhone build has finished. Attachments over 25 MB are rejected by most email providers, so the email links to the files instead of attaching them.
Setup (repository owner): add the secrets `SMTP_USERNAME`, `SMTP_PASSWORD` (a Gmail *App Password*) and `TESTER_EMAILS` (comma-separated) under *Settings → Secrets and variables → Actions*. Testers are sent as BCC and their addresses are never stored in the repo.
Re-send manually from *Actions → Email testers about a new release → Run workflow*.

## Project layout
- `scripts/game.gd`: game flow, physics, camera, spawning, scoring
- `scripts/puff.gd`: the hero, drawn procedurally
- `scripts/vine.gd`: player-drawn vines
- `scripts/entity.gd`: coins, critters, spikes and power-ups
- `scripts/backdrop.gd`: sky, sun, clouds and parallax hills
- `scripts/flower.gd`: garden flowers, drawn in code
- `scripts/decor.gd`: scenery per world (cottages, beach umbrellas, igloos, cacti, sweets, mushrooms)
- `scripts/ui.gd`: menus, shop, missions and HUD
- `scripts/catalog.gd`: worlds, upgrades, skins, boosts and mission templates (prices live here)
- `scripts/tune.gd`, `scripts/tune_panel.gd`: feel values and the F1 panel
- `scripts/save.gd`, `scripts/sfx.gd`: autoloads for saving and audio
- `tools/make_icon.gd`: renders the app icon
- `assets/`: CC0 art and audio (see [CREDITS.md](CREDITS.md))

## High scores and online leaderboard
**SCORES** shows your 10 best runs, saved on the device, and a flag marks your best distance in each world.
Players can also pick a name and join an online leaderboard: a daily, a weekly and an all-time top 10 for each world and for all worlds together, plus their own rank and the players just above and below.
**Champions:** whoever has the best run over all worlds when the day ends (midnight UTC) wins 300 coins and the Daystar skin. The best run of the week (it ends on Monday, 00:00 UTC) wins 1500 coins and the Champion skin. The game hands over the prize the next time the winner opens the menu online. Prizes are in-game coins and skins only.
The server is a small Cloudflare Worker in [`server/`](server/README.md). Its address is `SERVER_URL` in `scripts/online.gd`; leave that empty to build a fully offline game.

## Testing
- `godot --path . -- --autoshot=<folder> --coins=5000` runs a bot through every screen (shop, missions, all six worlds, a second chance) and saves screenshots to the folder. Test runs use a separate save file, so your real progress is never touched; `--coins=N` sets that test save's starting coins.
- `godot --path . -- --features-test=<folder>` checks perfect bounces, the garden, settings, the newer worlds and the tutorial. Add `--https-check` to also read the live leaderboard over a secure connection.
- `node server/dev/dev.mjs --seed`, then `godot --path . -- --scores-test=<folder> --server=http://127.0.0.1:8787`, plays through the high score screens against a local server.
- `godot --headless --path . -- --physics-test` checks the backward bounce and the left-wall bounce, and prints the results.

## Privacy
Dandy Drift shows no ads and plays offline. Only players who join the optional online leaderboard send anything: a name they pick, their scores and a random player ID. See [PRIVACY.md](PRIVACY.md).

## License
- **Code:** [MIT](LICENSE).
- **Art, audio and fonts:** CC0 / public domain, by Kenney and OpenGameArt contributors. See [CREDITS.md](CREDITS.md).

Contributions are welcome. Open an issue or a pull request.
