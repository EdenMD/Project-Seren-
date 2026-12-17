# 0.0.23
- Removed all 3D kits (Quaternius / Kenney / KayKit / sci-fi essentials): APK ~294 MB -> ~150 MB. Only the world
  (Poly Haven sky, ground, props) stays. `tools/fetch_packs.py` and `tools/asset_sources.txt` deleted, workflow step
  removed, `exclude_filter` added to all export presets, debug model gallery removed from `main.gd`.
- UI: button labels no longer struck through by the art's border lines (art scaled to exact height);
  event screen PLAY MISSION no longer pushed off screen; menu tiles no longer run under the button column
  on phones with side insets; story narration text centred; event-complete CONTINUE no longer on the frame;
  duplicate signal-connect errors fixed (`UI.wire` is idempotent); target logging can't error after navigation.
- Tests: flow ordering bug (pause vs "objective move start") fixed; slower settings-tab waits.
- Releases now list size + SHA-256 of each APK, and warn when an APK is over 200 MB.
- NEW: Lab Kit (3 chains) and Military Base Kit from EdenMD/vitePlay are playable in the game: `game/kits/`,
  `scripts/kit_levels.gd`, kit mode in `main.gd`. Military kit got a collision pass (`kits/military/collision.gd`).
  Try them: Settings -> About -> LEVEL TEST. A headless bot (`scripts/kit_bot.gd`, `SEREN_BOT=1`) walks each level with the
  real physics; the workflow runs it before exporting. Chapter data can use `{"kind":"play","level":"military_base"}`.
