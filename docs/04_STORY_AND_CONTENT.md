# 04 - Story data and content

## Where the story lives
| File | Holds |
|---|---|
| `game/scripts/chapters_data.gd` | chapters, events, weights, **segments** (what plays in which order) |
| `game/scripts/story_data.gd` | the story scenes: lists of beats (`STORIES`) |
| `game/scripts/story_player.gd` | plays a story scene; speaker names (`NAMES`) and round avatars (`ICONS`) |
| `game/art/still/`, `game/art/portrait/` | the pictures |
| `game/data/content_sample.gd` | live events (sample), see doc 02 / CONTENT_HOSTING |

The complete beat-by-beat script, with picture file names and which pictures exist, is in the separate document
`Game_Script_and_Asset_Wiring.md` (generated from `story_data.gd` / `chapters_data.gd`). The code is the source of truth.

## Story scenes in the game today
| Key | Event | Beats | Pictures | Missing pictures |
|---|---|---|---|---|
| `prologue_a` | A Normal Day (before the 3D walk) | 14 | `still_prologue_01-04` | - |
| `prologue_b` | A Normal Day (after the 3D walk) | 10 | `still_prologue_05-08` | - |
| `l01` | The Impossible Promise | 11 | `still_l01_01-06` | - |
| `l02` | Project Genesis | 10 | `still_l02_01-04` | - |
| `l03` | The Second Body | 11 | `still_l03_01-05` | - |
| `l04` | The Awakening | 22 | `still_l04_01-04` | `still_l04_03`, `still_l04_04` |
`still_l07_02` exists but no scene uses it yet. Pictures still to be made for levels 5-10 and the finale:
`still_l05_01-03`, `still_l06_01-03`, `still_l07_01-03`, `still_l08_01-03`, `still_l09_01-03`, `still_l10_01-04`, `still_final_01-03`.

## Beat format
```gdscript
{"still": "still_prologue_01", "who": "elias", "emo": "worried", "text": "Seren!", "fx": "shake"},
```
| Field | Meaning |
|---|---|
| `still` | optional; file name in `art/still/` without `.webp`; omit to keep the previous picture |
| `who` | `""` narration, or `elias`, `seren`, `eidolon`, `administrator`, `technician`, `officer`, `lyra`, `cross`, `system` |
| `emo` | optional portrait mood: `neutral`, `worried`, `determined`, `smile`, `scared`, `serious`, `stern` |
| `text` | the line shown |
| `fx` | optional: `flash`, `shake`, `black` |

## Cast (as used so far)
* **Dr. Elias Venn** - Seren's father, a neuro-engineer; guides her over the radio in levels.
* **Seren** - the player character; her brain lives in a synthetic body from the Awakening on.
* **Administrator**, **Technician** - minor speakers. **System** - the city alert voice. **EIDOLON**, **Lyra**, **Cross**, **Officer**
  are supported speakers with no lines yet (for levels 5-10).
Radio speakers (`radio.gd`) have avatars for `elias`, `seren`, `eidolon`.

## Add or change story
1. **Change a line/picture:** edit the beat in `story_data.gd`.
2. **New scene for an event:** add a key to `STORIES`, then in `chapters_data.gd`
   `{"id": "l05", ..., "segments": [{"kind": "still", "story": "l05"}]}`. Put the pictures in `game/art/still/`.
   The event becomes playable at once.
3. **Story + level in one event:** segments run in order, e.g. story -> `{"kind":"play","level":"lab_genesis"}` -> story.
4. **New speaker:** add `portrait_<name>.webp` (or `_<mood>`) to `game/art/portrait/`, use `"who": "<name>"`, add a display name to `NAMES`.
Image sizes: still 2400x1080 (keep the action in the central 1920x1080), portrait 768x1024 transparent, background 2400x1080,
event banner 1600x720, icon 256x256 transparent; WebP, lowercase names with underscores.

## Live events and downloadable chapters
Read from `content.json` (hosted on GitHub Pages) via `Content`; the bundled sample is used until `MANIFEST_URL` is set.
Full format and hosting steps: [CONTENT_HOSTING](CONTENT_HOSTING.md). Chapter packs are Godot `.pck` files checked against a
SHA-256 before use; the pack must contain scenes/art/story data (game logic stays in the app).
