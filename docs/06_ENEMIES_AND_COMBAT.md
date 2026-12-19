# 06 - Enemies and combat

## The player
| | |
|---|---|
| Body | `scripts/player_body.gd` (a `CharacterBody3D`): `take_damage(amount)` emits `damaged`; `aim_point()` = chest height (enemies aim here) |
| Health + armor | 100 health and 100 armor (`Game.player_stats()`, later decided by rank + assets - doc 15). **Armor absorbs damage first** and regenerates (14/s after a short delay); each hit flashes the red damage vignette; at 0 HP the player is put back at the level start with full health and armor (no death screen yet). Bars: [13](13_GAMEPLAY_HUD.md) |
| Weapons | four weapons with ammo, fire rate and reload, owned by the HUD (table in doc 13). Hitscan from the screen centre, damage = `PLAYER_DAMAGE` (**20**) x the weapon's multiplier (rifle 1.0, SMG 0.7, shotgun 2.5, pistol 1.2). Keyboard `F` fires with the old 0.18 s limit |
| Grenade | lands where the crosshair points (max 22 m), explodes after 1.2 s: 80 damage to every enemy within 6 m |
| Hit feedback | any non-ground hit shows the hit marker; enemies also flash white and show a floating damage number + sparks; other surfaces get a bullet-hole decal |
| Gun model | a plain dark block (placeholder) with muzzle flash art from `art/hud/` |
Player collision layer is 1 (with the world). Enemies are on layer 2 and collide only with layer 1, so they walk through each other.

## Enemy contract (`game/enemies/enemy_base.gd`)
Every enemy extends this base (a `CharacterBody3D`, added to group `enemies`):
```gdscript
enemy.target = player_body            # needs take_damage(); aim_point() is optional
enemy.hurt(amount, hit_position)      # called by the player's weapon ray when collider.has_method("hurt")
signal died(enemy)                    # count kills, unlock doors, loot
signal damaged(enemy, amount)
signal attacked(enemy, damage, from_pos, to_pos, hit)
enemy.raise_alarm()                   # wakes every idle enemy; enemies override wake()
```
Common features: health bar above the head (camera-facing shader `healthbar.gdshader`, green -> yellow -> red), white hit flash,
floating damage numbers, spark burst, line-of-sight test to the player's chest, turn-to-face helper.
Effects are created under the enemy's parent (`get_parent()`), i.e. inside the level.

## The Sentry (`enemies/sentry.gd`)
Heavy ground shooter. Model, textures and animations: Godot TPS demo "red robot" (CC-BY 3.0, textures reduced to 1024 px).
Scale 0.55 (about 1.3 m tall, 1.5 m wide).

| Stat | Value | Where |
|---|---|---|
| Health | **240** (12 rifle hits) | `max_health` |
| Move speed | **4.4 m/s** (player runs 5.0); walk animation sped up to 2.2x at most | `move_speed` |
| Damage | 12 per laser hit | `damage` |
| Sight / attack range | sees 45 m with line of sight; starts aiming inside 15 m x 0.85 | `sight_range`, `attack_range` |
| Aim time | 0.85 s: tracks the player 0.6 s, then **locks for 0.25 s** | `AIM_TIME`, `LOCK_TIME` |
| Cooldown after a shot | 1.3 s | `COOLDOWN` |
| Flinch | 0.6 s when hit (cancels an aim in progress) | `_on_hurt` |

### Behaviour (state machine)
```
idle   - stands, Idle animation; sees the player (line of sight, <45 m) -> alert + raises the alarm
alert  - turns to face the player for 0.4 s
chase  - walks toward the player; if blocked for 0.5 s it detours sideways for 1.1 s; in range with a clear shot -> aim
aim    - stops; a thin red laser from the cannon follows the player; at 0.6 s it turns white = LOCKED (dodge sideways now)
fire   - hitscan along the locked line up to 45 m: damages the player only if the player is still on the line;
         red + white beam, sparks, flash; recoil animation
cooldown - 1.3 s, faces the player, then chase again
```
Alarm: one Sentry noticing the player, or being shot, sets every idle Sentry to chase (so enemies behind cover join in).
Death: white flash, explosion with smoke and light, the head and two shields fly off as physics bodies, the body is removed after 7 s.
No sounds are played by enemies yet.

## Where Sentries appear (`main.gd: _spawn_kit_enemies`)
* Only in **kit levels** and only when the test bot `SEREN_BOT=1` is not running. At most `MAX_SENTRIES = 6` per level.
* Positions come from the level data (doc 05): lab combat markers, military arena (4), or 2 in the last room of the story labs.
* They start with `target = player` and idle until they see or hear the player.
* Killing them is not required to finish a level and does not unlock anything yet.

## Tuning (all constants, one line each)
| Want | Change |
|---|---|
| Tougher / weaker Sentry | `max_health` in `sentry.gd` (or `PLAYER_DAMAGE` in `main.gd`) |
| Faster / slower | `move_speed` (keep it near the player's 5.0 for "fast but catchable") |
| More dodge time | raise `LOCK_TIME` (and `AIM_TIME` by the same amount) |
| Fires more often | lower `COOLDOWN` |
| More enemies | raise `MAX_SENTRIES` or add spawn points in `kit_levels.gd` |

## Drone (preview only)
A light flying shooter was built as a separate preview project (`enemy_preview_project.zip`, delivered outside the repo):
Kenney "enemy-flying" model (CC0, re-skinned red), 40 HP, 4.2 m/s, hovers about 1.8 m up, circle-strafes about 9 m away,
glows 0.5 s, then fires 3 slow bolts (5 damage each, 22 m/s, dodgeable); tumbles and explodes when killed.
It uses the same `enemy_base.gd` contract. It is **not** in the game. To add it: copy `drone.gd`, `bolt.gd` and the model, then
spawn it next to the Sentries.

## Not built yet
Pathfinding around cover (only a detour when blocked), enemy sounds, enemies on the practice level, boss fights, ammo pickups on the map,
player death screen, kills unlocking doors/exits, loot and score for events.
