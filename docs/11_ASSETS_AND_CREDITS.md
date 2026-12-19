# 11 - Assets and credits

## Asset families
| Family | Location | Origin | Notes |
|---|---|---|---|
| 2D art (stills, portraits, icons, UI, HUD, backgrounds, logos, app icon) | `game/art/` | created by Edentech with AI image tools | WebP; 26 stills (49 after the stills import, doc 19; pack source: `EdenMD/vitePlay` / `seren_assets_v7_new_only.zip`), 20 portraits, 104 icons, 11 UI, 29 HUD, 8 backgrounds, 4 menu, 3 backdrops, 2 logos, 3 chapter, 6 app |
| Sound effects | `game/audio/` (12 WAV) | synthesised in-house (`tools/make_sfx.py`) | jump, objective, radio_beep, radio_static, shoot, splash_hit, toast_save, ui_back, ui_click, ui_confirm, ui_error, whoosh |
| UI font | downloaded to `game/assets/fonts/` | Rajdhani, SIL Open Font License (Indian Type Foundry) | fallback: default font |
| World (practice level) | downloaded to `game/assets/` | Poly Haven sky, ground, props - CC0 | cached in CI |
| Lab kit models | `game/kits/lab/packs/` | Kenney Space Station Kit - CC0 | 15 models + 5 palette copies (about 0.6 MB) |
| Military kit models | `game/kits/military/quaternius/` | Quaternius Modular Sci-Fi MegaKit subset - CC0 | glTF + textures (about 3.6 MB) |
| Sentry enemy | `game/enemies/sentry/` | Godot TPS demo "red robot" - **CC-BY 3.0** | credit required |
| Drone (preview only) | not in the repo | Kenney Starter Kit FPS "enemy-flying" - CC0 | |
| Player props (optional) | `game/props/` | your own `.glb` files | `car`, `prop1`, `prop2`, `prop3` |

## Credits that must be shown
* **Sentry robot:** Godot TPS demo, (c) Juan Linietsky, Fernando Miguel Calabro, licensed CC-BY 3.0 -
  https://github.com/godotengine/tps-demo. Shown in `CREDITS.md` and Settings -> About. The textures were reduced to 1024 px (a modification, allowed).
* The CC0 assets need no credit but are listed for transparency (About page and `CREDITS.md`).
* If anything from `tps-demo` is added later (player model, sounds), check its licence first: the demo mixes licences.

## Missing or pending art
`still_l04_03`, `still_l04_04` (story placeholders), event images for *Iron Veil* and *Night Watch*, stills for levels 5-10 and the finale,
a real weapon model, enemy portraits/avatars, a third-person Seren model (Mixamo is planned, you must download it).

## Size notes
Imported size of the kits and enemy: lab about 0.6 MB, military about 3.6 MB source / 2 MB imported, Sentry about 5 MB imported.
The biggest costs are the story stills, the debug native library and the Poly Haven props (doc 08).
