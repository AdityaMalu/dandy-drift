# Dandy Drift

A free, open-source **draw-to-bounce** endless drifter made with [Godot 4.8](https://godotengine.org).
Draw springy vines under **Dandy**, a little dandelion puff, to keep it flying across six worlds.

![Gameplay](docs/screenshot-play.png)

**Contents:** [Play it](#play-it) · [How to play](#how-to-play) · [Building](#building) · [Leaderboard](#high-scores-and-online-leaderboard) · [Tech stack](#tech-stack) · [Design](#how-its-designed) · [Development](#how-its-developed) · [Testing](#testing)

## Play it
- **In your browser:** [play now](https://adityamalu.github.io/dandy-drift/), with nothing to install. It works on computers, Android phones and iPhones. Progress is saved in that browser only. For a full screen on iPhone, tap *Share → Add to Home Screen* in Safari and open the game from there.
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
- **Score** = metres travelled + 5 × coins + perfect bounce points, then halved on Easy or doubled on Hard.
- **Difficulty:** pick it on the menu, above PLAY. Each level keeps its own best distance in each world, and all levels share one leaderboard.

  | Level | Pace | Speeds up | Critters and spikes | Score |
  |---|---|---|---|---|
  | **Easy** | 20% slower | more slowly | fewer | half points |
  | **Medium** | the original game | | | normal |
  | **Hard** | 20% faster | sooner | more | double points |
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

**Daily missions** (menu → Missions): three new missions every day, such as "Collect 50 coins in one run". Finishing one pays 40–120 coins straight away, even in the middle of a run.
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
No Mac needed: [`.github/workflows/ios.yml`](.github/workflows/ios.yml) builds the app on GitHub's Macs whenever a release is published and adds `DandyDrift-iOS.ipa` to the release. Tick *test* when starting it by hand to also play through it in an iPhone simulator. Start it by hand from *Actions → iOS build → Run workflow*.
On your own Mac: export the **iOS** preset (it creates an Xcode project), open it in Xcode, choose your team and run it on your device.

### Web
The **Web** preset builds the browser version, with the page in [`web/shell.html`](web/shell.html). It uses Godot's single-threaded web template, so any web host can serve it. [`.github/workflows/web.yml`](.github/workflows/web.yml) builds it for every release, plays through it in Chrome and publishes it on GitHub Pages.
To try your own build:
```bash
mkdir -p build/web
godot --headless --path . --export-release Web build/web/index.html
cp web/manifest.json icon_512.png build/web/
python -m http.server 8090 --directory build/web
```

### Google Play (AAB)
The **Android Play Store** preset builds a signed Android App Bundle with Gradle (it needs the Android build template in `android/build`, which Godot installs from *Project → Install Android Build Template*).
Store listing text, graphics and a step-by-step Play Console guide are in [`docs/play-store/`](docs/play-store/PUBLISHING_GUIDE.md).

## Tester emails on each release
`.github/workflows/notify-testers.yml` emails every tester **direct Android and iPhone download links** for each GitHub release, once its iPhone build has finished. Attachments over 25 MB are rejected by most email providers, so the email links to the files instead of attaching them.
Setup (repository owner): add the secrets `SMTP_USERNAME`, `SMTP_PASSWORD` (a Gmail *App Password*) and `TESTER_EMAILS` (comma-separated) under *Settings → Secrets and variables → Actions*. Testers are sent as BCC and their addresses are never stored in the repo.
Re-send manually from *Actions → Email testers about a new release → Run workflow*.

## High scores and online leaderboard
**SCORES** shows your 10 best runs, saved on the device, and a flag marks your best distance in each world.
Players can also pick a name and join an online leaderboard: a daily, a weekly and an all-time top 10 for each world and for all worlds together, plus their own rank and the players just above and below.
**Champions:** whoever has the best run over all worlds when the day ends (midnight UTC) wins 300 coins and the Daystar skin. The best run of the week (it ends on Monday, 00:00 UTC) wins 1500 coins and the Champion skin. The game hands over the prize the next time the winner opens the menu online. Prizes are in-game coins and skins only.
The server is a small Cloudflare Worker in [`server/`](server/README.md). Its address is `SERVER_URL` in `scripts/online.gd`; leave that empty to build a fully offline game.

## Tech stack
| Part | Technology | Used for |
|---|---|---|
| **Game engine** | [Godot 4.8](https://godotengine.org), GL Compatibility renderer (OpenGL / OpenGL ES 3) | One 2D project for Windows, Android, iOS and browsers |
| **Game code** | GDScript | Everything in `scripts/`, with no add-ons or plugins |
| **Physics** | Own code, no physics engine | Exact, predictable bounces |
| **Art and audio** | Kenney packs and OpenGameArt music, all CC0 | Scenery, buttons, effects, sound. Dandy, the vines and the flowers are drawn in code. |
| **Saved data** | Godot `ConfigFile` in `user://` | Coins, shop, missions, garden, settings, best runs |
| **Online server** | [Cloudflare Workers](https://workers.cloudflare.com), JavaScript, no packages | Leaderboard and champions |
| **Database** | Cloudflare D1 (SQLite) | Players, scores, prizes, name reports |
| **Server tests** | Node.js test runner, local stand-in for D1 | `npm test` in `server/` |
| **Android build** | Godot export and Gradle, slim engine compiled with SCons and the Android NDK | APK for phones, AAB for Google Play |
| **iOS build** | Xcode on GitHub's Macs | Unsigned `.ipa` |
| **Web build** | WebAssembly and WebGL 2, GitHub Pages | The browser version |
| **Automation** | GitHub Actions, Bash, Python | Phone builds, simulator and emulator tests, tester emails |

## How it's designed
### The big picture
The game runs completely on the player's device. The server is only needed for the optional leaderboard, so without a connection the game still works, and the best run in each world is kept and sent later.

```mermaid
flowchart LR
  subgraph device["Player's device"]
    game["Game<br/>Godot + GDScript"]
    save[("Save files<br/>user://")]
    game <--> save
  end
  subgraph cloud["Cloudflare"]
    worker["Leaderboard server<br/>Worker, also runs daily<br/>to record champions"]
    db[("Database<br/>D1 / SQLite")]
    worker <--> db
  end
  game -- "HTTPS + JSON, only after joining<br/>or opening an online board" --> worker
```

### Inside the game
There is one scene, `scenes/main.tscn`. `game.gd` builds everything else in code. Four autoloads (single objects that every script can reach) hold what is shared.

```mermaid
flowchart TD
  main["game.gd<br/>rules, physics, camera, spawning"]
  main --> puff["puff.gd<br/>Dandy"]
  main --> vine["vine.gd<br/>drawn vines"]
  main --> entity["entity.gd<br/>coins, critters, power-ups"]
  main --> look["backdrop.gd, decor.gd, flower.gd<br/>scenery and garden"]
  main <--> ui["ui.gd<br/>menus, shop, scores, HUD"]
  main --> auto
  ui --> auto
  subgraph auto["Autoloads"]
    s["Save"] ~~~ o["Online"] ~~~ x["Sfx"] ~~~ t["Tune"]
  end
  catalog["catalog.gd<br/>worlds, skins, prices, prizes"] --> main
  catalog --> ui
  catalog --> s
```

- **States:** `MENU → PLAY → DYING → OVER`, then a retry or back to the menu.
- **Game loop:** 60 physics updates a second. Each one moves Dandy in 4 smaller steps so fast falls don't pass through a vine, then updates the camera, spawns what is ahead and removes what is behind.
- **Bounce:** Dandy's speed is mirrored around the vine's normal (the direction the vine faces), with a minimum bounce strength. Hitting the middle adds 12%.
- **Endless level:** short patterns of coins, critters, spikes and power-ups are picked at random and placed just ahead of the screen.
- **Worlds and skins are data:** `catalog.gd` lists each world's rules (gravity, wind, icy vines, warm air, soft ground) and each skin's colours and extras. `game.gd` and `puff.gd` read them.
- **Difficulty** (`LEVELS` in `catalog.gd`) scales the time step of the whole run, so a bounce keeps its height and shape and only the time to react changes. The point values come from a robot player's average scores on each level.
- **Feel values** (gravity, bounce, speeds) are in `tune.gd` and can be changed live with the F1 panel.

| File | What it does |
|---|---|
| `scripts/game.gd` | Game flow, physics, camera, spawning, scoring, tutorial and the built-in tests |
| `scripts/puff.gd`, `vine.gd`, `flower.gd` | Dandy, the vines and the garden flowers, all drawn in code |
| `scripts/entity.gd` | Coins, critters, spikes and power-ups |
| `scripts/backdrop.gd`, `decor.gd` | Sky, hills and scenery per world |
| `scripts/ui.gd` | Menus, shop, missions, scores, prizes and HUD |
| `scripts/catalog.gd` | Worlds, upgrades, skins, prizes and mission templates |
| `scripts/save.gd`, `online.gd`, `sfx.gd`, `tune.gd` | Autoloads: saving, leaderboard client, sound, feel values |
| `scripts/tune_panel.gd` | The F1 panel |
| `web/` | Page and test for the browser version |
| `server/` | Leaderboard server, database schema and tests |
| `tools/make_icon.gd` | Renders the app icon |
| `assets/` | CC0 art and audio (see [CREDITS.md](CREDITS.md)) |

### Leaderboard and champions
```mermaid
sequenceDiagram
  participant G as Game
  participant S as Server
  participant D as Database
  G->>S: Join with a name
  S->>D: Save player (hash of the secret only)
  G->>S: Send a finished run
  S->>S: Is this run possible?
  S->>D: Keep it where it beats the player's best
  S-->>G: Rank and nearby players
  Note over S,D: The day or week ends
  S->>D: Record the champion once
  G->>S: Any prizes for me?
  S-->>G: Daily or weekly prize
  G->>G: Add coins and skin, once
  G->>S: Collected
```

| Request | Purpose |
|---|---|
| `GET /v1/board` | Top 10 for a world and period, plus your rank and neighbours |
| `POST /v1/player`, `DELETE /v1/player` | Join or rename; leave and delete everything |
| `POST /v1/score` | Send a run |
| `POST /v1/report` | Report a rude name |
| `GET /v1/rewards`, `POST /v1/rewards` | See champion prizes; mark them collected |

| Table | Holds |
|---|---|
| `players` | Name, public ID and the hash of the player's secret |
| `scores` | Best run per player, world and period (day, week, all time) |
| `awards` | The champion of each finished day and week, and whether the prize was collected |
| `last_runs` | When each player last sent a run, to refuse runs sent too quickly |
| `reports` | Who reported which name |

- **No accounts:** the game creates a random secret when a player joins. The server stores only its SHA-256 hash, and never an email or password.
- **Fair scores:** the server works out the score itself. It refuses runs that are faster, richer or sent sooner than the game allows, and limits each address to 30 writes a minute.
- **Names:** checked against a word list, and hidden after reports from 3 different players.

### Main design choices
| Choice | Why |
|---|---|
| Own bounce code instead of a physics engine | Bounces feel the same everywhere, and the Android engine can leave physics out |
| Compatibility renderer | Runs on older phones |
| Slim Android engine | Cuts the download from 56 MB to 26 MB |
| Offline first | The game never waits for the internet |
| Phone builds on GitHub | iPhone builds need no Mac of your own |

## How it's developed
1. **Prototype on PC:** the draw-and-bounce feel came first, tuned with the F1 panel.
2. **Grow in versions:** Android (1.1), shop, worlds and missions (1.2), leaderboard (1.3), iPhone (1.3.1), then perfect bounces, garden, champions, and more worlds and skins (1.5), the browser version (1.6), and difficulty levels (1.7).
3. **Test by playing:** the game has built-in tests that play it, check the rules and save screenshots. The same tests run on Windows, in an Android emulator and in an iPhone simulator.
4. **Release:** follow the checklist in [docs/RELEASING.md](docs/RELEASING.md). GitHub does the rest:

```mermaid
flowchart LR
  code["Code and local tests"] --> rel["Publish GitHub release<br/>with the signed APK"]
  rel --> ios["Build iPhone app"]
  ios -- built --> ipa["Add .ipa to release"]
  ipa --> mail["Email testers"]
  ios -- failed --> mail2["Email testers<br/>Android link only"]
  rel --> web["Build browser version"]
  web --> chrome["Play it in Chrome"]
  chrome -- passed --> pages["Put it online"]
```

The code is written with the help of [Claude Code](https://claude.com/claude-code), an AI coding assistant.

## Testing
- `godot --path . -- --autoshot=<folder> --coins=5000` runs a bot through every screen (shop, missions, all six worlds, a second chance) and saves screenshots to the folder. Test runs use a separate save file, so your real progress is never touched; `--coins=N` sets that test save's starting coins.
- `godot --path . -- --features-test=<folder>` checks perfect bounces, the garden, settings, the difficulty levels, the newer worlds and the tutorial. Add `--https-check` to also read the live leaderboard over a secure connection.
- `node server/dev/dev.mjs --seed`, then `godot --path . -- --scores-test=<folder> --server=http://127.0.0.1:8787`, plays through the high score screens against a local server.
- `node web/test.mjs <web build folder> scores-test` plays the same tests in Chrome or Edge. `features-test` and `physics-test` work too.
- `godot --headless --path . -- --physics-test` checks the backward bounce and the left-wall bounce, and prints the results.

## Privacy
Dandy Drift shows no ads and plays offline. Only players who join the optional online leaderboard send anything: a name they pick, their scores and a random player ID. See [PRIVACY.md](PRIVACY.md).

## License
- **Code:** [MIT](LICENSE).
- **Art, audio and fonts:** CC0 / public domain, by Kenney and OpenGameArt contributors. See [CREDITS.md](CREDITS.md).

Contributions are welcome. Open an issue or a pull request.
