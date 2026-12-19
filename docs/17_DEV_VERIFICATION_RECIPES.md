# 17 - Developer recipes: verifying changes without a phone

Everything below was used to build and check versions 0.0.25 - 0.0.27 on a Linux box (also works in Termux-proot / any CI) with **no device**.
The official CI tests are in [09](09_TESTING.md); these are the quick local checks to run **before** you push.

## 1. Get Godot headless (4.5)

```bash
curl -sL -o godot.zip https://github.com/godotengine/godot/releases/download/4.5-stable/Godot_v4.5-stable_linux.x86_64.zip
unzip -o -q godot.zip && chmod +x Godot_v4.5-stable_linux.x86_64
G=./Godot_v4.5-stable_linux.x86_64
```

## 2. Parse check + import (catches every script error)

```bash
cd game
$G --headless --path . --import 2>&1 | grep -E "SCRIPT ERROR|Parse Error"     # no output = fine
```
Run it **again after deleting generated files** (`*.import`, `*.uid`) - without it, headless runs cannot load models and print a flood of "No loader found" errors.
(Those files are not committed; delete them before building a zip, then re-import before the next test run.)

## 3. Run the bots (no display needed)

```bash
SEREN_BOT=2 SEREN_LEVEL=military_base $G --headless --path . res://main.tscn 2>&1 | grep -E "COMBAT RESULT|SCRIPT ERROR"   # expect PASS kills=4/4
SEREN_BOT=2 SEREN_LEVEL=lab_combat    $G --headless --path . res://main.tscn 2>&1 | grep -E "COMBAT RESULT|SCRIPT ERROR"   # expect PASS kills=6/6
SEREN_BOT=1 SEREN_LEVEL=lab_genesis   $G --headless --path . res://main.tscn 2>&1 | grep -E "bot RESULT|STUCK|SCRIPT ERROR" # expect PASS reached_goal=true
$G --headless --path . --quit-after 600 2>&1 | grep -E "SEREN: screen|SCRIPT ERROR"                                        # splash -> menu
```
Levels: `lab_genesis`, `lab_awakening`, `lab_combat`, `military_base`. The walk bot writes `hud.move` itself - which is why `hud.gd` only updates `move` when the pad value changes.

## 4. Screenshots with real rendering (software GL under Xvfb)

```bash
apt-get install -y xvfb libgl1-mesa-dri libglx-mesa0 libegl1
xvfb-run -a -s "-screen 0 1600x720x24" $G --path . --rendering-driver opengl3 --resolution 1600x720 res://scenes/menu.tscn
```
Headless mode has no renderer, so screenshots need Xvfb. Software GL is slow (3 - 10 FPS) but pixel-correct. 1600 x 720 = a 20:9 phone in landscape.
The real fonts and sky/ground textures are downloaded by CI (`game/assets/`), so local renders use a fallback font and a white ground.

## 5. The "temporary autoload" trick (screenshots, simulated input, state)

To run code inside the real game without touching it, add a throw-away autoload, run, then restore `project.godot`:

```bash
cp project.godot /tmp/project.godot.bak
cat > _shot.gd <<'GD'
extends Node
func _ready() -> void:
    await get_tree().create_timer(4.0).timeout
    get_viewport().get_texture().get_image().save_png(OS.get_environment("SHOT_OUT"))
    get_tree().quit()
GD
sed -i 's|Orchestrator="\*res://scripts/orchestrator.gd"|&\nShotRunner="*res://_shot.gd"|' project.godot
SHOT_OUT=/tmp/menu.png xvfb-run -a -s "-screen 0 1600x720x24" $G --path . --rendering-driver opengl3 --resolution 1600x720 res://scenes/menu.tscn
cp /tmp/project.godot.bak project.godot; rm -f _shot.gd _shot.gd.uid
```

The same pattern was used to:
* **inject settings before the HUD loads** (`Game.settings["hud_layout"] = {...}` in `_ready` - autoloads run before the main scene) to preview custom layouts and colours;
* **simulate touches** on the HUD: build `InputEventScreenTouch / Drag` and call `hud._input(event)` - shoot, reload, swap, grenade, jump, look-drag, pad, pause, damage and respawn were all driven this way;
* **drive the carousel**: send `InputEventMouseButton / Motion` to `carousel._gui_input()` and print `pos`, each card's scale / alpha;
* **drive the editor**: drag a control, resize, reset, check that nothing ends up under the panel.

## 6. Emulator-test coordinates

`run_flow.py: hud_layout(w, h)` mirrors `GameHUD.layout()` for the **default** layout (pad centre, SHOOT, JUMP) so the `stick`, `jump` and `fire` gestures hit the right pixels.
**If you change the default HUD formulas or the `*_MULT` constants, change `hud_layout()` too.** The flow file leaves the player layout at default
(the editor step ends with RESET ALL) so later gameplay taps still land.

## 7. Delivering an update (what the owner needs)

The owner pushes from the phone ([10](10_TERMUX_AND_CIS_WORKFLOW.md)): a zip of **only the changed files**, repo-relative paths, then:

```bash
cd ~/seren-work/Project-seren- && unzip -o ~/storage/downloads/Project-seren-update-<ver>.zip && export GITHUB_REPO=Project-Seren- && node cis.js -m "<ver>: <what changed>"
```

Build the zip from git (changed + new files; never include `.uid`, `.import`, `.godot/`):

```bash
(git diff --name-only; git ls-files --others --exclude-standard) | sort -u > files.txt
zip -q Project-seren-update-<ver>.zip -@ < files.txt
```
Make it **cumulative** (relative to the last pushed commit) when you are not sure the previous update was pushed - unzipping over a newer repo is harmless.
Verify on a clean copy: `git archive HEAD | tar -x -C /tmp/verify && unzip -o <zip> -d /tmp/verify` then run the import check (section 2).

## 8. Pitfalls we actually hit

| Pitfall | Lesson |
|---|---|
| `git clean -fd game/scripts` deleted a brand-new **untracked** script | never `git clean` a folder that holds new work; delete generated files by pattern (`find ... -name "*.uid" -o -name "*.import"`) |
| Deleted `.import` files, then ran headless -> hundreds of loader errors | run `--import` again before testing |
| `Control` under a `CanvasLayer` | its parent rect is the viewport; layout code must not assume size 0 |
| Layout ran in `_ready` before a child (pause button) existed | call `layout()` again at the end of the subclass `_ready` |
| Idle pad emitted `(0,0)` every frame and cancelled the bot's input | write shared state only on change |
| Additive glow invisible on a bright scene | dark backdrop discs behind controls |
| A glow panel outside the tilted viewport stayed a flat rectangle | put the glow **inside** the viewport so the shader tilts it too |
