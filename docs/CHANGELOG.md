# Changelog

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
