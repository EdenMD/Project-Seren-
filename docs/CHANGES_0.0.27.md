# 0.0.27 - the player decides

## Settings > INTERFACE (`settings.gd`)
CUSTOMIZE HUD LAYOUT, RESET HUD LAYOUT, HUD BUTTON COLOR (swatches + hue slider), Look speed, Event card size.
New saved settings in `Game.settings`: `hud_layout` (Dictionary), `hud_color` (hex string), `card_size` (0.6 - 1.5, 1.0 = default size). Old saves just get the defaults.

## HUD editor (`hud_editor.gd`, scene `hud_editor.tscn`)
The real `GameHUD` in `edit_mode`: touches select / drag controls instead of using them. A dashed ring + name marks each control, the selected one is highlighted.
* Size slider per control: 50% - 180% (`SIZE_MIN` / `SIZE_MAX` in `circuit/game_hud.gd`). Sizes are factors on top of the default size, so they follow the screen height.
* Position is stored as a fraction of the screen (`x`, `y`), clamped to the screen. A control can never be dropped under the editor panel.
* RESET THIS / RESET ALL, DONE (also the Android Back key) saves. Each control is independent: moving SHOOT no longer drags JUMP / GRENADE / RELOAD along.
* The pause button is not editable; it always hangs under the SHOP button's default position.
* Layout data format: `{"shoot": {"x": 0.8, "y": 0.8, "s": 1.25}, ...}`; ids: pad, shoot, jump, gren, reload, util. A missing id or field = default.

## Colors
`scripts/hud_theme.gd` + `CFx.ACC / ACC_ICE / ACC_HI` (circuit/fx.gd). Only the controls (`move_pad.gd`, `circuit_button.gd`) use the accent; health, armor and the weapon panel keep their own constants (`CFx.CY` ...), because their look will later be decided by rank / assets.

## Health and armor: ready for rank + assets
`Game.player_stats()` returns `{hp_max, armor_max}` (100 / 100 for now). `GameHUD.apply_stats(stats, refill)` applies it; call it again when gear or rank changes. Nothing else hard-codes the numbers (respawn uses the HUD values).
To make the bars' *look* depend on rank/assets later, give `VitalsBar` its own color variables the same way the controls have `CFx.ACC`.

## Event cards
Menu card size = default x `Settings.card_size`.

## Tests
`tests/flow.txt`: opens INTERFACE, opens the editor, drags SHOOT, RESET ALL, DONE (layout is reset so the later gameplay taps hit the default positions).
