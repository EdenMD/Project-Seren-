# 18 - Development log: 0.0.25 -> 0.0.27

What was asked, what was decided, what was built, and why. Short per-version change lists are in the [CHANGELOG](CHANGELOG.md); technical details in docs 13 - 17.

## Timeline

| Step | Request | Result |
|---|---|---|
| 0 | Read the docs and the `cis.js` push workflow; understand the project | Project understood; sandbox cannot push, so every update is a zip + the Termux command |
| 1 | **0.0.25** - "implement this HUD" (`circuit_hud_godot.zip`) and make the events a vertical snap carousel | New circuit HUD wired into `main.gd`; vertical coverflow carousel (3 visible, centre big, neighbours small and faded) |
| 2 | Look at the HUD result | Found and fixed: additive glow invisible on bright ground -> dark discs; pad overwrote bot input -> write-on-change |
| 3 | **0.0.26** - new menu from a mock-up image; icons via sprite sheet; realistic cyborg background | Menu rebuilt (glass panel, pills, 3D-tilted looping carousel, countdown, art + 6 icons) |
| 4 | "Bigger shoot button and pad" | Applied, then superseded by step 5 |
| 5 | Cards 35% bigger; buttons "like the original HTML HUD, not at the corner" (reference screenshot) | `BTN_MULT 1.04`, original 2.3 x / 2.1 x radius placement, `CARD_SCALE 1.35`; pad left at 0.72 |
| 6 | **0.0.27** - "the player should adjust positions, sizes, sensitivity, colour, event card size under UI settings; health/armor from rank + assets later" | Settings -> INTERFACE, HUD editor, colour picker, `Game.player_stats()` hook |
| 7 | "Document everything" | Docs 13 - 18 and updates to docs 06, 09, 12, README |

## Decisions and their reasons

| Decision | Why |
|---|---|
| The HUD owns ammo / fire rate; `main.gd` only does the hit-scan | One place for weapon rules; the HUD already animates them |
| `hud.gd` keeps the old field names (`move`, `look_delta`, `jump_tapped` ...) | `main.gd` and the test bots depend on them |
| Pad zone = left 45%, look = the rest | Matches the old HUD split; look must never start on a button or the pause button (blockers) |
| Event cards render into SubViewports + a perspective shader | The only way to get true perspective on UI; crisp text; cost is small (hidden cards do not render) |
| Carousel **loops** | "Always three cards": with 3+ events the player never sees an empty slot at the ends |
| Sizes relative to screen height, positions as fractions | Works on every phone shape; a saved layout survives rotation / different devices |
| Player decides (editor + sliders) instead of one tuned size | The owner kept asking for "bigger / smaller" - better to let each hand decide |
| Button colour only on the controls | Health / armor look is reserved for rank + asset rules |
| Shop and grenade kept simple | Demo-level; wiring to real credits / physics is roadmap |
| Update zips are **cumulative** | The owner had not pushed earlier updates when asking for the next |

## Bugs found while building (and fixed)

1. **Pause button never placed** - the base class laid out before the subclass created the button. Fix: `layout()` again at the end of `hud.gd._ready`.
2. **Walk bot stuck at spawn** - the idle pad overwrote `hud.move` every frame. Fix: update `move` only when the pad value changes.
3. **Controls invisible on the white ground** - additive blending. Fix: dark radial discs behind every control.
4. **SHOOT button touching the screen corner** - fixed by using the original HTML placement rules.
5. **Glow border stayed a flat rectangle while a card tilted** - moved into the card's viewport.
6. **Controls could be dragged under the editor panel** - blocker + push-out to the nearest on-screen side (and an edge case where the push went off-screen was fixed).
7. **A new, untracked script was deleted by `git clean`** - recreated; see the pitfalls table in doc 17.
8. **NEW GAME icon did not render** on the ghost style - icon and label are now real child nodes.

## What the owner can tune without code

Settings -> INTERFACE (HUD layout / colour, card size, look speed). Everything else is a constant: docs 13 (HUD) and 14 (menu) list them.

## Open items after 0.0.27

See [12](12_KNOWN_ISSUES_AND_ROADMAP.md): rank/asset based stats, real shop wiring, frosted-glass panel, card art for two events, real countdown dates in the manifest, on-device test of everything above.
