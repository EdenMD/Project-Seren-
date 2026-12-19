# 13 - Gameplay HUD (circuit style)

The in-game HUD since **0.0.25**. It replaces the old stick + fire-button HUD. Visual style: glowing "circuit board" lines, drawn in code
with additive blending (no image files). Player customisation of this HUD is a separate topic: see [15](15_PLAYER_CUSTOMIZATION.md).

## 1. What is on screen

```
 +--------------------------------------------------------------------------------+
 | [+] HEALTH =====  100 HP          (radio banner, top centre)     [AR-07 VANDAL] |
 |  [o] ARMOR  =====  AR 100                                         30 / 120   (<>)|
 |  OBJECTIVE / LEVEL text                                                  (SHOP)  |
 |  FPS                                                                     (||)    |
 |                                                                  (JUMP)          |
 |                                                           (GREN)                 |
 |        . * . * .                                                                  |
 |      * MOVE PAD *                                       (RELOAD)    ( SHOOT )    |
 |        . * . * .                                                                  |
 +--------------------------------------------------------------------------------+
   right 55% of the screen, outside the buttons = look around (drag)
```

| Element | What it does |
|---|---|
| Move pad (bottom-left) | Circuit joystick. Any touch in the left 45% of the screen drives it |
| SHOOT | Hold to fire. Ammo and fire rate are handled by the HUD |
| JUMP | Tap or hold |
| GRENADE | Throws a grenade (badge shows how many are left) |
| RELOAD | Starts a reload with a progress ring |
| Weapon panel (top-right) | Weapon name, gun icon, ammo / reserve, magazine pips; the small swap button cycles weapons |
| SHOP button | Opens the utility popup (buy grenades / health packs, use a pack) |
| Pause (under SHOP) | Plain texture button, opens the pause menu |
| Health + armor (top-left) | Two segmented bars with damage / heal animations |
| Crosshair, hit marker, red damage vignette | Drawn by `hud.gd` |

## 2. Files

| File | Role |
|---|---|
| `game/circuit/fx.gd` (`CFx`) | Drawing helpers (glow lines, arcs, dots, text). `CY / ICE / HI / ARM / DNG` constants; **`ACC / ACC_ICE / ACC_HI`** = the player-chosen accent of the controls |
| `game/circuit/move_pad.gd` (`MovePad`) | The pad. `R = 330` design radius, `MAXD = 120` max drag. Emits a vector every frame |
| `game/circuit/circuit_button.gd` (`CircuitButton`) | One class for SHOOT / JUMP / RELOAD / GRENADE / SWAP / UTIL (`Kind` enum). Draws its own icon, reload ring, badge, deny flash |
| `game/circuit/vitals_bar.gd` (`VitalsBar`) | Health + armor. `hp_max`, `armor_max`, `damage(n)` (armor first), `heal(n)`. Armor regenerates at `A_RATE = 14` per second after a short delay |
| `game/circuit/weapon_panel.gd` (`WeaponPanel`) | Weapon name, ammo, pips, swap animation |
| `game/circuit/utility_menu.gd` (`UtilityMenu`) | Shop popup. `COST_G = 50`, `COST_P = 80` (demo prices) |
| `game/circuit/game_hud.gd` (`GameHUD`) | **The brain**: builds everything, layout maths, multi-touch, weapons data, signals, edit mode |
| `game/hud.gd` | `extends GameHUD`. The game-specific layer (section 6) |
| `game/scripts/hud_theme.gd` | Reads / applies the player's colour (doc 15) |

The folder `game/circuit/` was imported from `circuit_hud_godot.zip` (an HTML-to-Godot port of the designer's mock-up) and then adapted:
safe-area aware layout, look-drag, blockers, size multipliers, edit mode, colour accent, stats hook.

## 3. Layout maths (all in `GameHUD.layout()`)

Everything scales with the **screen height `H`** (the game uses a 1280x720 base with "expand" stretching, so `H` is 720 on 16:9 and wider phones).
Safe-area margins: `ml/mt/mr/mb = max(14|10|14|8, UI.safe_margins - 16|8|16|8)`.

Tuning constants (top of `game_hud.gd`):

| Constant | Value | Meaning |
|---|---|---|
| `PAD_MULT` | 0.72 | Move pad size factor |
| `BTN_MULT` | 1.04 | Action-button size. 1.04 reproduces the proportions of the original HTML HUD (shoot ring about 37% of the screen height) |
| `SHOOT_MULT` | 1.0 | Extra factor for SHOOT only |
| `PANEL_MULT` | 0.62 | Health + weapon panels |
| `MENU_MULT` | 0.85 | Shop popup |
| `PAD_ZONE` | 0.45 | Left 45% of the width belongs to the pad, the rest looks around |
| `SIZE_MIN / SIZE_MAX` | 0.5 / 1.8 | Range of the player's per-control size slider |

Formulas (defaults; the player can override position and size per control, doc 15):

| Item | Formula |
|---|---|
| Pad size | `psize0 = min(0.76 H, 0.40 W) * PAD_MULT` |
| Pad centre | `x = max(0.58 psize0, ml + 0.5 psize0)`, `y = H - max(0.58 psize0, mb + 0.5 psize0)` |
| Button radius | `rs = max(30, 0.12 H * BTN_MULT)` |
| SHOOT centre `sc` | `(W - max(2.3 rs, mr + 1.4 rsb), H - max(2.1 rs, mb + 1.4 rsb))`, `rsb = rs * SHOOT_MULT` |
| RELOAD / GRENADE / JUMP | radii `0.72 rs / 0.72 rs / 0.80 rs`, centres `sc + polar(190 / 145 / 100 degrees, 3.1 rs)` |
| SHOP button | radius `ur = max(30, 0.12 H * 0.62) * 0.55`, centre `(W - mr - 1.1 ur, below the weapon panel + 2 ur)` |
| Panels | `pu = H / 390 * PANEL_MULT`, drawn scaled by `pu` (design size 270 x 64 / 340 x 60) |

**Dark discs behind the controls.** The glow is additive, so on a bright scene (the white test ground!) it nearly vanished.
`_backdrop` draws a soft dark radial disc (`CFx.glow_tex`, alpha 0.55) behind the pad and each button. Keep it.

## 4. Touch handling

* `GameHUD._input` handles raw `InputEventScreenTouch / Drag`; `_touches` maps finger index -> `"pad"`, `"look"` or a `CircuitButton`.
* A touch first checks **blockers** (`add_blocker(control)`, used for the pause button and, in the editor, the panel) - it is ignored there.
* Then buttons (hit radius = 1.4 x button radius), then the pad zone (`x < PAD_ZONE * W`, one finger), else **look** (one finger).
* Look drags emit `looked(relative)`; `hud.gd` accumulates them in `look_delta`, `main.gd` applies `LOOK_SENS * settings.look`.
* The utility popup is modal: while it is open the HUD ignores touches.
* **Rule:** one signal, one connection. Connecting the same signal twice makes the emulator test fail (see doc 07).

## 5. Weapons, grenades, shop

Weapon data lives in `GameHUD.weapons`:

| Weapon | Magazine | Reserve | Seconds per shot | Reload s | Damage x |
|---|---|---|---|---|---|
| AR-07 VANDAL (rifle) | 30 | 120 | 0.11 | 1.4 | 1.0 |
| SMG-3 HORNET | 24 | 96 | 0.07 | 1.2 | 0.7 |
| SG-12 BREAKER (shotgun) | 6 | 30 | 0.65 | 1.9 | 2.5 |
| P-9 SIDEARM | 12 | 60 | 0.22 | 1.0 | 1.2 |

* The **HUD owns ammo, fire rate and reload** and emits `shot_fired(weapon)`; `main.gd._on_hud_shot` calls `_fire(weapon.dmg, true)` which does the hit-scan
  with `PLAYER_DAMAGE (20) * dmg`. Keyboard `F` still fires through the old 0.18 s limit.
* **Grenade** (`grenade_thrown(left)`): start with 3. `main.gd._on_grenade` raycasts from the camera (max 22 m), waits **1.2 s**, then deals
  `PLAYER_DAMAGE * 4 = 80` to every node in group `enemies` within **6 m** (log line `SEREN: grenade boom`). Simple on purpose - no arc, no physics.
* **Shop** is HUD-local demo state: 300 credits, grenade 50, health pack 80. It is **not** connected to `Game.credits` or the real store yet (roadmap).

## 6. The game layer: `hud.gd`

`hud.gd` extends `GameHUD` and keeps the interface the rest of the game already used:

| Member | Notes |
|---|---|
| `move` (Vector2) | x right, **y down** (-1 = forward), same convention as the old HUD. Written from the pad **only when the pad value changes** - otherwise an idle pad (which emits every frame) would overwrite what the test bots set |
| `look_delta` | accumulated look pixels, cleared by `main.gd` |
| `jump_held`, `jump_tapped` | `jump_tapped` is latched on press so a tap is never missed at low frame rates |
| `show_hitmarker()`, `damage_flash()` | feedback from `main.gd` |
| `pause_btn`, `pause_requested` | pause button (texture), anchored under the **default** SHOP position so moving SHOP never moves pause |
| `stack` | labels (objective, FPS) that are stacked under the health bar every frame |
| `_fit()` | under a `CanvasLayer` the HUD sizes itself to the viewport (`size_changed`) |

`main.gd` hook-ups (search `hud.` in `_build_ui`): `pause_requested -> _toggle_pause`, `shot_fired -> _on_hud_shot`, `grenade_thrown -> _on_grenade`,
`weapon_switched -> print "SEREN: weapon <key>"`. `take_damage()` calls `hud.take_damage()` (armor absorbs first), mirrors `health = vitals.hp`,
and on death refills health + armor and respawns.

## 7. Health and armor numbers

`GameHUD._ready` calls `apply_stats(Game.player_stats())`. Today that is `{hp_max: 100, armor_max: 100}`. The bars' colours are the fixed constants
`CFx.CY / HI / DNG` and are **not** affected by the player's button colour. Plan for rank / assets: doc 15, section 6.

## 8. Log lines (tests parse some of them)

`SEREN: weapon <key>` - `SEREN: hp <n>` - `SEREN: fired` - `SEREN: jumped` - `SEREN: moved` - `SEREN: looked` - `SEREN: grenade boom` - `SEREN: target btn_pause x y`.

## 9. How do I ...

| Want | Do |
|---|---|
| Make everything bigger / smaller for everybody | change the `*_MULT` constants (the player can still tweak per control) |
| Add a weapon | append a dictionary to `GameHUD.weapons` (needs an icon branch in `weapon_panel.gd._gun`) |
| Change damage | `dmg` in the weapon, or `PLAYER_DAMAGE` in `main.gd` |
| Give the player more / less armor | `Game.player_stats()` (doc 15) |
| Keep a new overlay from starting a look-drag | `hud.add_blocker(control)` |
| Add a HUD control | doc 15, section 7 |
