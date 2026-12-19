# 09 - Testing

Three layers: (1) emulator UI flow, (2) the walk bot, (3) the combat bot. All read the game's `SEREN:` log lines.
Quick local checks without a phone (Godot headless, Xvfb screenshots, simulated touches): [17](17_DEV_VERIFICATION_RECIPES.md).

## 1. Emulator flow (`tests/flow.txt`, `.github/scripts/run_flow.py`)
One command per line; `#` comments; `section <title>` starts a report group. The same file runs on all four emulators.
Commands: `launch`, `restart`, `clear_log`, `clear_data`, `wait <s>`, `wait_log <text> <s>`, `expect_log`, `expect_no_log`,
`expect_alive`, `tap_ui <name>` (taps a registered `UI.target`), `tap`, `swipe`, `key back|home|menu|enter|space`,
`stick <dir> <s>`, `look`, `hold`, `fire`, `jump`, `rotate`, `shot <name>`, `mark`, `stop`.
Important behaviour: `wait_log` only reads log lines **after the most recent mark** (every `tap_ui` / `launch` sets a mark), so wait
for something that happens after the tap, not before it. A slow emulator needs generous waits after switching tabs (target
positions are logged about 0.7 s after a page appears).

Sections today: splash, chapters + Back button, store, live event (**swipes the 3D carousel up and back**, screenshots `menu_carousel_next/back`), settings (all tabs, toggles, **INTERFACE page + HUD editor: drag SHOOT, RESET ALL, DONE**), briefing and story scenes
(tap through, skip dialog), gameplay walk (radio, pause/resume, objectives, fire, jump), the attack story and event complete,
back to the menu with progress. It checks there is **no** `SCRIPT ERROR`, `Parse Error` or `Program linking failed` in the log.
Output per emulator: `device.txt`, `install.log`, `report.md` (PASS/FAIL per step), `logcat.txt`, screenshots.

## 2. Walk bot - can the character live in the level? (`SEREN_BOT=1`)
`scripts/kit_bot.gd` is created by `main.gd` only when the environment variable is set (never on a phone).
```
SEREN_BOT=1 SEREN_LEVEL=military_base godot --headless --path game res://main.tscn
```
1. **settle** 0.8 s then logs `bot spawn on_floor=true feet_y=0.00` (it stands on the floor).
2. **wall test** strafes 5 s into the side wall and logs `wall test stopped_inside_room=true` (collision holds).
3. **plan**: builds an occupancy grid with the real physics (a 0.45 m-radius capsule tested every 0.5 m cell, floor required),
   then A* between the level's waypoints; unreachable doors are reported.
4. **walk** with the real controls (`hud.move` + yaw); stuck detection (less than 0.25 m in 2 s) tries a sidestep, then reports `STUCK`.
5. **result:** `bot RESULT PASS stuck_events=0 unreachable=0 fell=false reached_goal=true time=...`.
No enemies are spawned in this mode. Reference results (headless): genesis 24 s, awakening 19 s, combat 42 s, military 37 s.

## 3. Combat bot - can the player fight? (`SEREN_BOT=2`)
Enemies spawn; the bot teleports to `combat_spawn`, scans, aims with the real camera, fires the real weapon (`main._fire()`),
and takes real damage. `bot COMBAT RESULT PASS kills=4/4 damage_taken=60 time=9.4s`.
PASS = every enemy dead within 90 s **and** damage_taken above 0 (proves they attack). The bot aims perfectly, so a human needs longer.
Reference: military arena 4/4 in 9 s, lab combat 6/6 in 28 s, story labs 2/2 in 4.5 s.

## Environment variables (dev / CI only)
| Variable | Meaning |
|---|---|
| `SEREN_LEVEL=<name>` | build this kit level directly (`lab_genesis`, `lab_awakening`, `lab_combat`, `military_base`) |
| `SEREN_BOT=1` / `2` | walk bot / combat bot |
| `SEREN_SHOTS=<dir>` | the walk bot saves a first-person PNG when entering each room |

## Run locally (PC or the Termux/Linux box)
```
godot --headless --path game --import            # once, builds the import cache (needed before anything else)
SEREN_BOT=1 SEREN_LEVEL=lab_genesis  godot --headless --path game res://main.tscn
SEREN_BOT=2 SEREN_LEVEL=military_base godot --headless --path game res://main.tscn
# pictures and video need a display: xvfb-run -a -s "-screen 0 1280x720x24" godot --path game --rendering-driver opengl3 \
#   --resolution 1280x720 --write-movie out.avi --fixed-fps 20 res://main.tscn      (then ffmpeg -i out.avi out.mp4)
```
Do not run `git clean` inside `game/` to remove generated `.import`/`.uid` files: it also deletes new untracked source files.
Use `find game -not -path "game/.godot/*" ( -name "*.import" -o -name "*.uid" ) -type f -delete` instead.

### HUD gestures depend on the HUD layout
`run_flow.py: hud_layout()` computes where the pad, SHOOT and JUMP are for the **default** layout (it mirrors `GameHUD.layout()`; doc 13). Change the HUD formulas -> change `hud_layout()`.

## What the tests do not cover
Real-phone performance, touch feel, the arm32/arm64 APKs installing, audio, the story flow beyond the first events on every device size,
and the kit levels inside the story (they are not in it yet).
