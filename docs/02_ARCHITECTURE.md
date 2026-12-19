# 02 - Architecture

## Autoloads (global singletons, `project.godot`)
| Name | Script | Job |
|---|---|---|
| `Game` | `scripts/game.gd` | Settings, saved progress, credits/shards, `selected_chapter`, `selected_event`, `dev_level`, `VERSION` |
| `Audio` | `scripts/audio.gd` | `Audio.play("name", gain_db)` plays `res://audio/<name>.wav` (12 effects) |
| `Nav` | `scripts/nav.gd` | Scene changes with a fade, a back stack, Android Back / Esc handling |
| `Content` | `scripts/content.gd` | Online manifest (live events + downloadable chapters), image cache, `.pck` downloads |
| `Orchestrator` | `scripts/orchestrator.gd` | Runs an event as a chain of segments (story pictures, 3D levels) |

### Game (state + saving)
* Saved to `user://save.json`: `completed` (list of event ids), `credits`, `shards`, `chapter`, `event_best`.
  Settings are in `user://settings.cfg` (music, sfx, voice, look, subtitles, quality, language, invert_y, vibration,
  fps_counter, fps_cap, **card_size, hud_color, hud_layout** - the last three are the player's interface choices, doc 15).
* `Game.player_stats()` returns the player's `hp_max` / `armor_max` (fixed 100 / 100 today; later from rank + assets).
* Saves happen when an event completes (`Game.complete_event`) and from the pause menu ("Save progress").
* Chapter progress = sum of the weights of completed events / sum of all weights (`chapters_data.gd: progress()`).
  `Game.next_event(chapter)` returns the first event not yet completed - this is what CONTINUE plays.
* New players start with 250 credits and 10 shards (store is a preview, nothing can be bought yet).

### Nav (scene switching)
* `Nav.go(path)` pushes the current scene on the back stack, `Nav.replace(path)` does not, `Nav.go_root(path)` clears the stack,
  `Nav.back()` pops. Every change fades to navy in 0.16 s and plays the `whoosh` sound.
* A screen may define `func on_back() -> bool` and return `true` when it handled Back itself (story: "Skip scene?" dialog,
  gameplay: pause menu). Every scene calls `Nav.register(scene_file_path)` in `_ready`.
* It uses `change_scene_to_file`, so `get_tree().current_scene` is always the active screen.

### Content (online manifest)
* `MANIFEST_URL` in `content.gd` is empty, so the game uses the bundled sample (`data/content_sample.gd`: four events
  *Operation Dawnbreak, Signal Hunt, Iron Veil, Night Watch*). Hosting instructions: [CONTENT_HOSTING](CONTENT_HOSTING.md).
* Downloaded chapter packs (`.pck`) live in `user://packs` and are loaded at start-up; images are cached in `user://imgcache`.
* Chapters 2 and 3 are locked placeholders ("CLASSIFIED").

### Orchestrator (how an event plays)
`chapters_data.gd` gives each event a list of **segments**:
```
{"kind": "still", "story": "<key in story_data.gd>"}     # tap-through story pictures
{"kind": "play",  "level": "<level name>"}               # first-person level in main.tscn
```
1. `Orchestrator.begin(chapter)` picks the next unfinished event. If it has no segments it returns `false`
   and the menu shows *"The next event is still being built"*.
2. `Nav.go(loading.tscn)`. The loading screen reads `Orchestrator.next_scene`, loads it in a thread (minimum 1.8 s), then `Nav.replace`.
3. A story scene ends with `Orchestrator.advance()`; a level ends the same way (3 s after its last objective, or 2.5 s after a kit level goal).
4. `advance()` moves to the next segment. After the last one it calls `Game.complete_event(id)` (saves) and opens
   `event_complete.tscn`, which animates the donut from the old to the new percentage.
5. `Orchestrator.level` is read by `main.gd` to decide which 3D level to build (see doc 03 and 05).

## Scene flow
```
splash --> menu --+--> START/CONTINUE --> (first time) briefing --> loading --> story / main (levels) --> event_complete --> menu
                  +--> CHAPTERS --> briefing (chapter 1) | locked cards
                  +--> STORE (preview)   +--> SETTINGS (Audio, Controls, Graphics, Data, About)
                  +--> event tile --> event page (banner, rewards, leaderboard preview, PLAY MISSION = placeholder toast)
```
Menu rules (`menu.gd`): `Game.has_progress()` decides CONTINUE vs START. CONTINUE -> `Orchestrator.begin` -> loading.
START with no progress opens the chapter briefing. NEW GAME asks "START OVER?" then erases progress.

## Screens and the gameplay scene
* Menu screens extend `scripts/screen.gd` (background, safe-area margins, a column, `make_top_bar`, `fade_in`).
  They set `screen_name` and `bg_path` in `_init()` and fill `build()`. See doc 07.
* Gameplay is **one scene**: `main.tscn` + `main.gd` (a `Node3D`). It builds everything in code:
  world (street test level or a kit level), player, HUD (`hud.gd`), radio banner (`radio.gd`), pause menu (`pause_menu.gd`).
  `main.gd` decides what to build:
  1. `Game.dev_level` (set by Settings -> About -> LEVEL TEST) or env var `SEREN_LEVEL`, else
  2. `Orchestrator.level` when an event is running, else
  3. the practice level `street_walk` (sky, ground, a few props, skyline backdrop).
  A level name that `KitLevels.has()` knows is a **kit level**; anything else is the practice walk.

## Logging contract
The game prints `SEREN: ...` lines (screen changes, targets, objectives, kit rooms, enemies). The emulator test and the bots
parse them; do not rename them casually. UI buttons register tap targets: `UI.target(node, "btn_name")` prints
`SEREN: target btn_name x y` (normalised screen position) so tests can tap by name.

## Performance rules baked into the code
* GL Compatibility; at most 4 lights per scene and 2 per object (`project.godot`).
* Quality setting: Low turns off shadows and lowers 3D resolution; frame cap 30/60; optional FPS counter.
* Kits use few draw calls (MultiMesh batching in the lab kit) and no directional shadows.
