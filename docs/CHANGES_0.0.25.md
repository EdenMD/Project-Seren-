# 0.0.25

## Gameplay HUD (`game/circuit/`, `game/hud.gd`)
Imported from `circuit_hud_godot.zip` and fitted to the game.

| File | Job |
|---|---|
| `circuit/fx.gd` | glow drawing helpers (additive blending) |
| `circuit/move_pad.gd` | circuit joystick (left) |
| `circuit/circuit_button.gd` | SHOOT, JUMP, RELOAD, GRENADE, SWAP, UTILITY buttons |
| `circuit/vitals_bar.gd` | health + armor with damage / heal animation |
| `circuit/weapon_panel.gd` | weapon name, ammo, magazine pips |
| `circuit/utility_menu.gd` | shop popup (grenade 50, health pack 80 credits - demo values) |
| `circuit/game_hud.gd` | layout, multi-touch, weapons data, signals |
| `hud.gd` | `extends GameHUD`: look-drag, pause button, crosshair, hit marker, damage vignette, and the old `move / look_delta / jump_held / jump_tapped` fields that `main.gd` and the bots read |

* **Size tuning** - top of `circuit/game_hud.gd`: `PAD_MULT 0.60`, `BTN_MULT 0.62`, `PANEL_MULT 0.62`, `MENU_MULT 0.85`. Lower = smaller. Everything scales with the screen height and respects `UI.safe_margins`.
* Layout: pad bottom-left; SHOOT bottom-right with JUMP / GRENADE / RELOAD arcing above-left of it; health + armor top-left (objective and FPS text stack under it);
  weapon panel + swap top-right, utility button and PAUSE below it. Radio banner stays top-centre (narrowed to 40% of the width).
* Touch: left 45% of the screen drives the pad, the right 55% (outside the buttons) looks around, buttons are multi-touch. A soft dark disc behind the pad and buttons keeps the additive glow visible on bright scenes.
* Shooting: the HUD owns ammo / fire rate / reload and emits `shot_fired(weapon)`; `main.gd` runs the hit-scan with `PLAYER_DAMAGE * weapon.dmg`
  (rifle 1.0, SMG 0.7, shotgun 2.5, pistol 1.2). Keyboard `F` still fires with the old 0.18 s limit.
* Grenade: lands where the crosshair points (max 22 m), explodes after 1.2 s, 80 damage to enemies within 6 m.
* Health: `main.take_damage()` now goes through the HUD - **armor (100) absorbs first**, so the player is tougher than before (tune `vitals.armor_max` or the Sentry damage in doc 06 if needed). Death refills health + armor and respawns.
* Pad vector is written to `hud.move` only when it changes, so the test bots can still set `hud.move` themselves.

## Events carousel (`game/scripts/event_carousel.gd`, `menu.gd`)
Vertical snap carousel: three cards visible, centre card scale 1.0 / alpha 1.0, neighbours scale 0.74 / alpha 0.55, further cards fade out.
Drag (12 px dead zone), flick (carries up to 1.5 cards) and mouse wheel all snap to a card; tap the centre card to open it, tap a neighbour to bring it to the centre.
Rubber-band at both ends, page dots on the right edge. Card sizes come from the free height (`menu.gd _build_left`). Up to `MAX_TILES = 12` events.

## Tests
* `run_flow.py`: `stick`, `jump`, `fire` now tap where the new HUD draws them (`hud_layout()` mirrors `game_hud.gd layout()`).
* `tests/flow.txt`: swipes the carousel up and back down with screenshots `menu_carousel_next` / `menu_carousel_back`.
* Verified headless: combat bots (military_base 4/4, lab_combat 6/6), walk bots (lab_genesis, lab_awakening), simulated touches on every control.
