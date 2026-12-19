# 15 - Player customisation (HUD editor, colours, sizes)

Principle (the owner's decision): **the player decides.** Button positions, button sizes, HUD colour, look sensitivity and event-card size are
all chosen by the player in **Settings -> INTERFACE**, instead of us guessing one size for every phone. Added in **0.0.27**.

## 1. Settings -> INTERFACE (`scripts/settings.gd`)

| Control | Setting key | Range / format |
|---|---|---|
| CUSTOMIZE HUD LAYOUT | opens the editor (`scenes/hud_editor.tscn`) | - |
| RESET HUD LAYOUT | clears `hud_layout` | - |
| HUD BUTTON COLOR | `hud_color` | hex string without `#`, default `"4fd8ff"` |
| Look speed | `look` | 0.4 - 2.0 (also still on the CONTROLS page) |
| Event card size | `card_size` | 0.6 - 1.5, `1.0` = the standard size (doc 14) |

All are keys of `Game.settings` (`scripts/game.gd`), saved to `user://settings.cfg`. Old save files simply get the defaults (`load_settings` only reads known keys).
Test targets: `tab_ui`, `btn_hud_edit`, `btn_hud_reset`, `slider_look`, `slider_card_size`.

## 2. The HUD editor (`scripts/hud_editor.gd`)

The editor is **the real `GameHUD` in `edit_mode`** on top of the settings background, so the player edits exactly what they will play with.

* Controls that can be edited (`GameHUD.EDIT_IDS`): `pad` (move pad), `shoot`, `jump`, `gren` (grenade), `reload`, `util` (shop button).
  Not editable: health / armor bars, weapon panel, pause button, crosshair.
* Every control gets a ring and a name; the selected one is highlighted (cyan, thicker).
* **Move:** touch a control and drag. **Resize:** select it, then use the slider (50% - 180%, `SIZE_MIN/SIZE_MAX`).
* **Colour:** the same swatch row as in Settings; the controls recolour live.
* Buttons: DONE (saves, `Nav.back()`), RESET THIS, RESET ALL. The Android Back key also saves (`on_back()` calls `Game.save_settings()`).
* The info panel is a **blocker**: touches on it never pick a control, and a control dragged under it is pushed out to the nearest side that is still on screen,
  so nothing can be lost underneath.
* Test targets: `btn_hud_done`, `btn_hud_reset_all`, `slider_hud_size`.

## 3. Data format

`Game.settings["hud_layout"]` is a `Dictionary`; `GameHUD._ready` takes the same object, so edits are saved with the settings:

```json
{
  "shoot": { "x": 0.80, "y": 0.80, "s": 1.25 },
  "jump":  { "s": 0.8 },
  "pad":   { "x": 0.20, "y": 0.62, "s": 1.0 }
}
```

| Field | Meaning |
|---|---|
| `x`, `y` | **centre** of the control as a fraction of screen width / height (clamped to 0.03 - 0.97 and 0.05 - 0.97). Fractions keep the layout sensible on any aspect ratio |
| `s` | size factor on top of the default size (0.5 - 1.8) |
| missing id or field | the default position / size |

Because a size change alone stores only `s`, the control keeps following the default position when the screen shape differs.
Each control is independent now: moving SHOOT does not move JUMP / GRENADE / RELOAD (they were chained to SHOOT before 0.0.27).

Code: `GameHUD.size_factor(id)`, `_placed(id, default_centre, W, H)`, `edit_set_size`, `edit_reset`, `_edit_pick / _edit_move / _edit_input`.

## 4. HUD colour (`scripts/hud_theme.gd`, `circuit/fx.gd`)

* 8 presets (CYAN 4fd8ff, BLUE 5a8dff, GREEN 4dffa0, AMBER ffb84d, RED ff5a6e, PINK ff5ce1, VIOLET a77bff, WHITE e8f6ff) and a hue slider (`from_hsv(h, 0.72, 1.0)`).
* `HudTheme.apply()` -> `CFx.set_accent(color)`: sets `ACC`, `ACC_ICE = lerp(ACC, white, 0.62)`, `ACC_HI = lerp(ACC, white, 0.9)`.
* **Only** `move_pad.gd` and `circuit_button.gd` use `ACC*` (and `CFx.amix`). Health, armor, weapon panel and the shop popup keep the fixed `CY / ICE / HI` -
  on purpose, see section 6. The danger red `DNG` is never recoloured (low ammo / deny flash must stay readable).
* `GameHUD._ready` applies the saved colour, so every new HUD starts with it. The editor applies changes live.
* `HudTheme.swatch_row(on_change)` returns the ready-made picker widget; reuse it anywhere.

## 5. Event card size and look speed

`menu.gd` reads `Game.settings.card_size` when it builds the carousel (clamped 0.6 - 1.5); the menu has to be rebuilt (leave and re-enter) to see a change.
Look speed: `main.gd` reads `settings.look` at level start (`_look_sens = LOOK_SENS * look`).

## 6. Health and armor: made ready for rank and assets

Decision: the player's **health and armor are determined by rank and the assets the player owns** (armor plates, implants, outfits ...), not by a fixed number.
That system does not exist yet; everything is prepared so it is one change later:

```gdscript
# game/scripts/game.gd
func player_stats() -> Dictionary:
    return {"hp_max": 100.0, "armor_max": 100.0}      # TODAY fixed. LATER: compute from rank + owned assets
```

* `GameHUD.apply_stats(stats, refill := true)` applies the numbers to the bars (called in `_ready`; call it again when gear or rank changes, with `refill = false` to keep current values).
* Nothing else hard-codes 100: respawn refills to `vitals.hp_max / armor_max`.
* To also let rank / assets decide the **look** of the bars later, give `VitalsBar` its own colour variables (like `CFx.ACC` for the controls) and set them from the same stats dictionary.
  They are deliberately **not** tied to the player's button colour.
* Suggested shape of the future data: `{"hp_max", "armor_max", "armor_regen", "bar_color", "armor_color"}` returned by `player_stats()`.

## 7. Recipe: add one more customisable control

1. Create the control node in `GameHUD._ready` (like `b_jump`) and add it to `_buttons`.
2. In `layout()` give it a default centre and size, then wrap them: `_placed("myid", default, W, H)` and `radius * size_factor("myid")`.
3. Add the id to `EDIT_IDS` and a label to `EDIT_NAMES`, and a branch to `edit_center()` / `edit_radius()`.
4. Done: the editor, saving, reset and the dark backdrop disc pick it up automatically.
