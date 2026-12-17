# 01 - Project overview

## Facts
| | |
|---|---|
| Title | The Last Genesis (repo: `EdenMD/Project-Seren-`) |
| Studio | Edentech |
| Engine | Godot 4.5, **GL Compatibility** renderer (phones), GDScript only |
| Platform | Android, landscape (sensor landscape), `com.edentech.seren` |
| Base resolution | 1280 x 720, stretch `canvas_items`, aspect `expand` (a 20:9 phone becomes about 1600 x 720 units) |
| Version | 0.0.24 (`Game.VERSION`, `export_presets.cfg`), version codes: arm64 242, arm32 241, x86_64 243 |
| Builds | three APKs per push: `Seren-arm64.apk`, `Seren-arm32.apk` (phones), x86_64 (emulator tests only) |
| Distribution | GitHub Releases `build-N` (newest 15 kept) |
| Android API | minSdk 24, targetSdk 35 (read from the build-16 APK manifest) |
| Export type | **debug** export signed with a fixed debug keystore (so updates install over each other) |

## Repository map
```
Project-Seren-/
  cis.js                   push tool for Termux (GitHub API, no git) - see doc 10
  package.json, .cisignore
  README.md, CREDITS.md, LICENSE
  docs/                    this documentation
  tools/
    fetch_assets.py        downloads Poly Haven sky/ground/props + Rajdhani fonts at build time (CC0 / OFL)
    make_sfx.py            generates the sound effects (synthesised in-house)
  tests/flow.txt           emulator test script (UI flow, screenshots, log checks)
  .github/
    workflows/godot-android.yml   build, headless bot tests, export, release, emulator tests
    scripts/               run_flow.py (flow runner), emulator-test.sh, compress_shots.py, upload_zip.py
  buildActionResult/       OLD unrelated folder (17 MB of APKs of another project) - not used, not in the game
  game/                    the Godot project (res://)
    project.godot, export_presets.cfg, main.tscn, main.gd, hud.gd
    scenes/                splash, menu, chapters, briefing, loading, story, event, event_complete, store, settings (.tscn)
    scripts/               autoloads + screens + helpers (see doc 02 / 07)
    data/content_sample.gd bundled sample of the online content manifest (4 sample events)
    enemies/               Sentry enemy, base class, effects, health-bar shader, model + textures
    kits/lab/, kits/military/   the two level kits (code + models), see doc 05
    art/                   2D art (app, backdrop, bg, chapter, hud, icon, logo, menu, portrait, still, ui)
    audio/                 12 short WAV sound effects
    props/README.txt       drop-in folder for your own .glb props (car, prop1-3)
    assets/                NOT in git: downloaded at build time (fonts, sky, ground, Poly Haven models)
```
`game/assets/` and `game/.godot/` are never committed (`.gitignore`, `.cisignore`).

## Open and run
1. Install Godot 4.5 (standard build). Open `game/project.godot`.
2. The UI font and the 3D world (sky, ground, props) come from `tools/fetch_assets.py`. Without it the game still runs:
   UI uses the default font and the practice level has no sky/ground textures.
   To get them: `python3 tools/fetch_assets.py` (writes into `game/assets/`).
3. Press Play. Main scene is `res://scenes/splash.tscn`. On a PC the gameplay scene also takes the keyboard:
   WASD / arrow keys move, Space jumps, F fires, Esc = Android-Back behaviour (`Nav.back()`).
4. Try a level directly: Settings -> About -> LEVEL TEST, or run `SEREN_LEVEL=military_base godot --path game res://main.tscn`.

## Design pillars (as built)
* **Phone first:** touch HUD, safe-area margins, 4 lights max per scene (`limits/opengl/*` in project settings), tiny audio.
* **Data driven:** chapters, events and stories are plain dictionaries (`chapters_data.gd`, `story_data.gd`); levels are data
  (`CHAINS` in the lab kit, `CHAIN` in the military kit); enemy spawns come from level data.
* **Never crash on missing art:** missing stills, UI images and icons fall back to placeholders drawn in code.
* **Everything logs a `SEREN:` line:** the test bots and emulator tests read the log (see doc 09).
