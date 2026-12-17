# 0.0.24
- NEW: **Sentry** enemy in the Lab and Military Base levels (`game/enemies/`): fast (4.4 m/s, the player runs 5), 240 HP
  (12 rifle hits), red laser telegraph that locks 0.25 s before the shot (12 dmg), flinches when hit, parts blow off on death.
  One Sentry spotting or being shot alarms the rest; they walk around obstacles when blocked.
- Player rifle now damages enemies (20 per hit); the player body has `take_damage()` (health bar, damage flash, respawn).
- Spawns: lab combat chain markers (up to 6), military arena (4), story lab rooms (2 in the last room).
- Sentry textures shrunk to 1024 px to keep the APK small; credit added (CC-BY 3.0) in CREDITS.md and Settings -> About.
- Tests: `SEREN_BOT=2` combat bot; the workflow runs it before exporting. The walk-through bot (`SEREN_BOT=1`) has no enemies.
- Version 0.0.24 (codes 241/242/243).
