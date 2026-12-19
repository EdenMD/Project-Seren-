# 14 - Main menu and the 3D event carousel

The menu since **0.0.26**, built from the designer's mock-up: cinematic artwork in the middle, live-event cards on the left, a glass panel on the right.

## 1. Layout

```
 +----------------------------------------------------------------------------------+
 |  THE LAST                                                      [coin 250 +][gem 10 +]|
 |  GENESIS                                                    +----------------------+|
 |  T A C T I C A L  R P G                                     |       [ START ]      ||
 |    ____________                                             | CHAPTER 1: THE FIRST ||
 |   /  NIGHT WATCH \  (tilted, faded)                         | [=======]  0% COMPLETE|
 |  +--------------+                                           |  BEGIN YOUR STORY    ||
 |  | OPERATION    |  (centre card: flat, big, glowing)  o     | [ CHAPTERS ]         ||
 |  | DAWNBREAK    |   artwork (cyborg face)             .     | [ STORE    ]         ||
 |  | +500 +25 [ENTER]|                                  .     | [ SETTINGS ]         ||
 |  +--------------+                                           |                      ||
 |   \ SIGNAL HUNT /  (tilted, faded)                          | [NEW GAME]    v0.0.27||
 |                                                             +----------------------+|
 +----------------------------------------------------------------------------------+
```

## 2. Files

| File | Role |
|---|---|
| `game/scripts/menu.gd` | The screen. `build()` makes the right panel, `_build_left()` the logo + carousel |
| `game/scripts/event_carousel.gd` | The vertical snap carousel (generic: any list of Controls) |
| `game/scripts/event_card.gd` | One event card with the 3D tilt |
| `game/scripts/content.gd` | `remaining_hms(ev)` countdown text (new in 0.0.26) |
| `game/art/menu/bg_menu_v3.webp` | Background (2048 x 878, 110 KB) |
| `game/art/icon/icon_*_neon.webp` | Six neon icons (doc 16) |

Constants in `menu.gd`: `MAX_TILES = 12`, `TAGLINE = "TACTICAL RPG"` (change or empty it freely), `CARD_SCALE = 1.35`.
The player's **Event card size** slider (`Game.settings.card_size`, 0.6 - 1.5) multiplies it.

## 3. Right side (glass panel)

* Two readability gradients (`UI.gradient_h`): dark at the left and right screen edges, the artwork stays clear in the middle.
* Currency pills: `UI.chip` + an amber "+" button that opens the Store.
* Panel = `PanelContainer` with a translucent navy `UI.flat` style (no blur - see limits below).
* START becomes CONTINUE when `Game.has_progress()`. The inner card shows the chapter title, a `ProgressBar` and `NN% COMPLETE`
  (`Game.chapter_progress(Game.selected_chapter)`), and the hint `CONTINUE FROM LAST SAVE` / `BEGIN YOUR STORY`.
* CHAPTERS / STORE / SETTINGS are `UI.button(... "secondary")` with a left-aligned neon icon (`icon_max_width = 30`).
* NEW GAME is a ghost button with a custom border; icon + label are real child nodes (a `Button.icon` did not render on that style).
* **Test target names are unchanged:** `btn_primary`, `btn_chapters`, `btn_store`, `btn_settings`, `btn_newgame`, `event_card` (+ `event_card_N`).

## 4. Event card (`event_card.gd`)

Each card renders its own UI into a **`SubViewport`** and shows the result through a perspective shader. Reasons: a Control cannot be perspective-skewed,
and a viewport keeps the text crisp at the real screen resolution.

Content (all inside the viewport, size `tw x th`, `tw = 1.8 th`):

| Part | Data |
|---|---|
| Artwork, rounded corners, dark gradient | `ev.image` (via `Content.load_image`) |
| red `LIVE EVENT` pill | always |
| timer pill | `Content.remaining_hms(ev)` |
| title / subtitle | `ev.title`, `ev.subtitle` (upper-cased) |
| rewards | `ev.reward_credits`, `ev.reward_shards` with the coin / shard icons |
| `ENTER EVENT >` pill | visual only; the carousel handles the tap |
| focus glow border | cyan `UI.flat` panel with shadow, alpha = `1 - |distance to centre|` |

**Countdown format:** `03d : 14h : 22m` (days, hours, minutes); under one day `05h : 12m : 33s`; no real end date (more than a year away) = `LIVE NOW`;
past = `ENDED`. A 1-second `Timer` refreshes it. The sample events have no end date (they end in 2099) so they show `LIVE NOW`;
set `end` (ISO time) in the manifest to get a real countdown.

**Viewport details**
* Viewport size = card size + `MARGIN` (18 px) on every side so the glow can bleed outside the card; resolution multiplier `k` = window height / viewport height, capped at 2.5 (`size_2d_override_stretch`).
* `render_target_update_mode = UPDATE_WHEN_PARENT_VISIBLE`: hidden cards cost nothing.
* The `TextureRect` showing it is taller than the card (`PAD_Y = 0.34` of the height above and below) because a tilted card leaves its own rectangle.

**The perspective shader** (a homography done in the fragment shader, so the texture is perspective-correct, not skewed):

```
output point p (card pixels)             a = TILT * min(|d|, 1)       d = signed distance from centre in cards
xo = p.x / width
u  = xo / (1 - a*xo)                     source column
z  = 1 + a*u                             "depth": the right edge recedes
v  = (hz + (p.y - hz) * z) / height      source row;  hz = the horizon line (centre of the carousel) in card pixels
inside 0..1 -> sample, with a 1-pixel soft edge
```

`TILT = 0.36`. The horizon `hz` is the carousel's centre line, so the card above tilts *down* toward it and the card below tilts *up* - the look of the mock-up.
`set_pose(d, hz)` is called by the carousel every time it moves.

## 5. Carousel (`event_carousel.gd`)

| Constant | Value |
|---|---|
| `SIDE_SCALE` | 0.74 - size of the cards next to the centre |
| `SIDE_ALPHA` | 0.55 - their opacity |
| `DRAG_DEADZONE` | 12 px before a press becomes a drag |
| `FLING` | 0.10 - how far a flick carries (capped at 1.5 cards) |

* `pos` is the fractional index of the centred item. For item `i`: `d = i - pos` (wrapped when looping). `scale = lerp(1, SIDE_SCALE, min(|d|,1))`, `alpha = lerp(1, SIDE_ALPHA, min(|d|,1))`,
  beyond `|d| = 1` both fade quickly to zero (done at `|d| = 1.8`), so **exactly three cards show at rest** and a fourth fades in while scrolling.
* Vertical position: `step = th (1 + SIDE_SCALE)/2 + gap`; `offset(d) = step * d` for `|d| <= 1`.
* **Looping:** with 3 or more events the list wraps, so there is always one card above and one below the centre (the player never sees an empty slot). With 1 - 2 events it does not loop.
* Input (`_gui_input`, works for touch through emulated mouse and for the mouse wheel): press, drag (rubber band only when not looping), release -> flick -> snap to the nearest card with a 0.28 s cubic ease-out tween.
  A tap on the **centre** card emits `activated(i)`; a tap on a neighbour scrolls it to the centre. `focused(i)` plays the click sound.
* Page dots are drawn at the right edge of the carousel.
* The carousel is `clip_contents`, so a neighbour card that does not fit is simply cut off: with `CARD_SCALE = 1.35` the neighbours show as "peeks" above and below the big card (intended).

## 6. Known limits

* The panel is translucent, **not frosted** (no background blur) - a blur needs a back-buffer shader; the mock-up has it, we do not yet.
* The card tilt direction (right edge farther) is fixed.
* The "ENTER EVENT" pill is decoration; tapping anywhere on the centre card opens the event.
* Cards and countdown depend on manifest fields (`subtitle`, `end`, `image`, `reward_*`) - see doc 04.
