# 0.0.26

## Main menu (`game/scripts/menu.gd`)
* Background `art/menu/bg_menu_v3.webp` (female combat cyborg). Dark gradients at both edges keep text readable; the face stays clear in the middle.
* Right: currency pills (+ opens the store) and a glass panel: START / CONTINUE, chapter card (title, progress bar, "% complete", hint), CHAPTERS, STORE, SETTINGS (neon icons), NEW GAME + version.
* Left: logo + `TAGLINE` ("TACTICAL RPG", constant at the top of menu.gd) and the events carousel. All test targets keep their names (`btn_primary`, `btn_chapters`, `btn_store`, `btn_settings`, `btn_newgame`, `event_card`).
* New neon icons cut from the sprite sheet: `art/icon/icon_{timer,network,store,cog,refresh,next}_neon.webp`.

## 3D event cards (`event_card.gd`, `event_carousel.gd`)
* Each card renders its UI into a `SubViewport` (sharp at real screen resolution) and is shown through a perspective shader: the further from the centre, the more it tilts away (`TILT` in event_card.gd, 0.36). The glow border is part of the viewport, so it tilts with the card.
* The carousel loops when there are 3+ events: always one card above and one below the centre. Fades are tuned so only three show at rest, a fourth fades in while scrolling.
* `CARD_SCALE` (menu.gd, 1.35) sets the card size; the neighbours above/below then show as partial peeks.
* Card content: LIVE EVENT pill, countdown pill (`Content.remaining_hms`, "03d : 14h : 22m"; open-ended events say "LIVE NOW"), title, subtitle, credit / shard rewards, ENTER EVENT. To get a real countdown set an `end` date on the event in the manifest.

## HUD
`circuit/game_hud.gd`: PAD_MULT 0.72 (move pad). Action buttons use BTN_MULT 1.04 = the proportions of the original HTML HUD (SHOOT / JUMP / GRENADE / RELOAD), placed `2.3 x` / `2.1 x` button-radius from the right / bottom edge like the HTML version, so they are well away from the screen corner. The utility button keeps its small size. `SHOOT_MULT` (1.0) scales SHOOT alone.

## Tests
`run_flow.py hud_layout()` follows the new sizes; `flow.txt` swipes the carousel at x=14%.
