# Changelog

## 0.0.29
* **Stills import workflow**: `import-stills.yml` downloads `seren_assets_v7_new_only.zip` from `EdenMD/vitePlay` and adds the 23 missing stills (l04_03/04, levels 5-10, finale) to `game/art/still/` - 26 -> 49 stills, all of Chapter One. See [19](19_STILLS_IMPORT_WORKFLOW.md). Game code unchanged.

## 0.0.28
* **Documentation only** - the game code is unchanged (the app still reports 0.0.27).
* New docs: [13 Gameplay HUD](13_GAMEPLAY_HUD.md), [14 Main menu + event carousel](14_MAIN_MENU_AND_EVENT_CAROUSEL.md), [15 Player customisation](15_PLAYER_CUSTOMIZATION.md), [16 Art pipeline](16_ART_PIPELINE_NEW_ASSETS.md), [17 Developer recipes](17_DEV_VERIFICATION_RECIPES.md), [18 Development log](18_DEVELOPMENT_LOG_0.0.25-0.0.27.md).
* Updated: README (index + status), 02 architecture (new settings keys, `player_stats`), 06 combat (weapons, armor, grenade), 07 UI (pointers), 09 testing, 12 known issues + roadmap.

## 0.0.27
* **Player-made HUD** (Settings > INTERFACE): CUSTOMIZE HUD LAYOUT opens an editor on the real HUD - drag any control (move pad, SHOOT, JUMP, GRENADE, RELOAD, SHOP) to move it, pick it and use the slider to resize it. Layout is saved per player and works on every screen shape (positions are stored as fractions of the screen).
* **HUD button color**: 8 presets + a free hue slider (Settings > INTERFACE and in the editor). Only the move pad and buttons are recolored.
* **Event card size** slider and **Look speed** slider under INTERFACE (card size is now the player's choice).
* Health / armor now come from `Game.player_stats()` - the single place to derive them from rank and owned assets later.
* Details: [CHANGES_0.0.27](CHANGES_0.0.27.md)

## 0.0.26
* **New main menu** (from the design mock-up): cinematic cyborg artwork, glass panel (START, chapter progress card, CHAPTERS / STORE / SETTINGS with neon icons, NEW GAME), currency pills with "+" store shortcuts.
* **Events carousel is now 3D**: cards tilt in perspective toward the centre line, the focused card has a glowing border, the list **loops so exactly three cards are always visible** (one above, one below the centre).
* HUD: bigger SHOOT button (x1.32) and move pad (0.60 -> 0.72); other buttons unchanged.
* Version 0.0.26 (codes 261/262/263). Details: [CHANGES_0.0.26](CHANGES_0.0.26.md)

## 0.0.25
* **New gameplay HUD** (circuit style): move pad, SHOOT / JUMP / RELOAD / GRENADE buttons, weapon swap, health + armor, weapon panel with ammo,
  utility shop (buy grenades / health packs). Smaller than the HTML design so the 3D view stays clear; all sizes are constants (`PAD_MULT`, `BTN_MULT`, ...).
* Menu: live events are now a **vertical snap carousel** - the centred card is big and opaque, the cards above/below are smaller and faded.
* Weapons have ammo, fire rate, reload and a damage multiplier; grenades hurt enemies in 6 m. Armor absorbs damage before health.
* Emulator test flow: new HUD tap positions + a carousel swipe step. Version 0.0.25 (codes 251/252/253).
Details: [CHANGES_0.0.25](CHANGES_0.0.25.md)

## 0.0.24
* Sentry enemy (fast, 240 HP, laser telegraph) in the kit levels; rifle damages enemies; player body with `take_damage()`.
* Combat bot (`SEREN_BOT=2`) and a CI step that runs it. Credit for the Sentry (CC-BY 3.0). Version codes 241/242/243.
* LEVEL TEST selection is cleared after it is read (it used to leak into the story's practice level).
* Version tags `v*` no longer start a build. Full documentation added (`docs/01-12`).
Details: [CHANGES_0.0.24](CHANGES_0.0.24.md)

## 0.0.23
* Removed the 3D asset kits (about 140 MB): APK 294 MB -> about 150 MB; credits and export filter updated.
* UI fixes: button labels no longer struck through (art scaled to height), event page PLAY MISSION on screen, menu tiles respect safe margins,
  story text centred, event-complete padding, duplicate signal errors, target logging safe after navigation.
* Lab Kit (3 chains) and Military Base Kit (with a collision pass) became playable levels; walk bot + CI step.
* Test flow fixes. Release notes now list size and SHA-256 of each APK.
Details: [CHANGES_0.0.23](CHANGES_0.0.23.md)

## 0.0.22 (baseline before this documentation)
* Practice level `street_walk` with the debug gallery of 3D kit models (the source of the size jump), story scenes for the prologue and
  levels 1-4, menu, chapters, store and settings shells, emulator test flow.
