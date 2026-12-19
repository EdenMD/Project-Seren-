# 07 - UI and screens

## Visual identity
Navy/cyan sci-fi. Palette in `scripts/ui.gd`: NAVY `0B1220`, PANEL `101B33`, CYAN `38E8FF`, BLUE `3A7BFF`, AMBER `FFB454`,
RED `FF3B5C`, GREEN `5CFFA0`, TEXT `EAF6FF`. Font: Rajdhani Bold / SemiBold (SIL OFL), downloaded at build time into
`game/assets/fonts/`; without it Godot's default font is used.

## UI helper library (`scripts/ui.gd`, all static)
| Function | Purpose |
|---|---|
| `UI.button(text, kind, font_size, height)` | art button; kinds `primary` (cyan), `secondary` (steel), `danger` (red), `disabled` |
| `UI.icon_button(icon, px)` / `UI.icon_rect(icon, px)` | icons from `art/icon/icon_<name>.webp` |
| `UI.label(text, size, colour, bold)` | styled label |
| `UI.glass()` / `UI.panel()` / `UI.chip(icon, amount)` | panel frame (`ui_panel`), currency chips |
| `UI.toast(node, text, icon)` / `UI.confirm(node, title, text, ok_text, callback, danger)` | notification and confirm dialog |
| `UI.gradient_v / gradient_h` | shade textures (used for readability overlays) |
| `UI.target(control, "btn_name")` | registers a named tap target (logged for the tests) |
| `UI.wire(button, sfx)` | click sound + press animation; **safe to call twice** (second call only changes the sound) |
| `UI.safe_margins(viewport)` | safe-area insets for notches / gesture bars |
If a designed image is missing, every helper draws a code placeholder instead of failing.

### Button art rule (a bug that was fixed in 0.0.23)
The button images are 512 x 128 and have inner border lines at about 27% and 74% of their height. Stretching them as a nine-patch to
a short button squashed those lines through the label. `UI._button_tex()` now scales the art once to the exact button height
(cached) and only stretches it sideways. Keep button heights at least 56 and labels about 60% of the height or less.

## Screens (`game/scenes/*.tscn` + `game/scripts/*.gd`, all extend `screen.gd` except gameplay)
| Screen | Script | Notes |
|---|---|---|
| Splash | `splash.gd` | studio logo, game logo, loading bar, then menu |
| Main menu | `menu.gd`, `event_carousel.gd` | live events as a looping 3D-tilted vertical carousel (`event_carousel.gd` + `event_card.gd`), glass panel on the right, START/CONTINUE, CHAPTERS, STORE, SETTINGS, NEW GAME, version text, credits + shards |
| Chapters | `chapters.gd` | swipeable cards, donut progress, lock icons, download button for pack chapters |
| Briefing | `briefing.gd` | banner, synopsis, Elias message, event list with check/lock/arrow icons, donut, PLAY |
| Loading | `loading.gd` | random background, tip, bar (1.8 s minimum) |
| Story | `story_player.gd` | stills + dialogue box, AUTO, SKIP |
| Gameplay | `main.gd`, `hud.gd`, `radio.gd`, `pause_menu.gd` | see below |
| Event page | `event.gd` | banner, title, rewards, leaderboard preview, PLAY MISSION placeholder (banner height is flexible so the button always fits) |
| Event complete | `event_complete.gd` | donut animates before -> after |
| Store | `store.gd` | tabs Credits / Outfits / Chapters, placeholder items, "Purchases are not live yet" |
| Settings | `settings.gd` | tabs Audio (music/effects/voice/subtitles), Controls (look speed, invert Y, vibration), Graphics (quality Low/Medium/High, 30/60 FPS, FPS counter), Data (downloaded chapters size, language, delete downloads, reset progress), About (credits, version, LEVEL TEST buttons) |

Screen base class: `scripts/screen.gd` sets a cover-scaled background, safe-area margins and a column; screens override `build()`.
`make_top_bar(title, show_back, show_chips)` creates the back button, title and currency chips.

## Gameplay HUD (`hud.gd` + `circuit/`) - since 0.0.25
Circuit-style HUD, details in [CHANGES_0.0.25](CHANGES_0.0.25.md). Pad bottom-left, SHOOT / JUMP / GRENADE / RELOAD bottom-right, health + armor top-left,
weapon panel + swap + utility + PAUSE top-right, look by dragging the right side, crosshair / hit marker / damage vignette from `hud.gd`.
Sizes: constants at the top of `circuit/game_hud.gd`. `jump_tapped` is latched on press so a tap is never missed at low frame rates.
The radio banner (top centre) shows the speaker badge + typed text and queues messages: `radio.say("elias", "text", hold_seconds)`.

> Detailed docs: gameplay HUD [13](13_GAMEPLAY_HUD.md), main menu + event carousel [14](14_MAIN_MENU_AND_EVENT_CAROUSEL.md), player customisation [15](15_PLAYER_CUSTOMIZATION.md).

## Player-made HUD (since 0.0.27)
Settings > INTERFACE: HUD editor (move + resize every control), HUD button color, event card size, look speed. See [CHANGES_0.0.27](CHANGES_0.0.27.md).

## Layout rules learned the hard way
* Never size a layout from a fixed margin: read `UI.safe_margins` (the menu tiles ran under the button column on notched phones).
* Make one element flexible (the event banner) and keep buttons fixed, so a 20:9 screen never pushes a button off the bottom.
* Give panel content extra bottom padding: the panel art's bottom frame is taller than its content margin.
* Always wire buttons through `UI.wire`; connecting the same signal twice is an engine error that fails the emulator test.
