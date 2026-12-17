# 05 - Level kits (Lab and Military Base)

Both kits were built in the separate repo `EdenMD/vitePlay` (`lab_kit.zip`, `military_kit.zip`) as **code-built levels**: a level is
data, the kit builds floors, walls, doors, props and lights at run time. They are copied into the game under `game/kits/` and
wrapped by `game/scripts/kit_levels.gd`.

```
game/kits/lab/        lab_kit.gd  lab.gd  packs_manifest.gd  packs/kenney_space_station/ (15 models + 5 palette copies)
game/kits/military/   military.gd arch.gd kit.gd collision.gd quaternius/ (glTF subset + textures)
game/scripts/kit_levels.gd      the game's single entry point to both kits
```
Note: they sit in `game/kits/`, **not** in `game/assets/` (that folder is wiped and re-downloaded by the build).

## Common rules
* One-way chains along **-Z** (the player starts at the +Z end and walks toward -Z). Doors are aligned so you walk straight through.
* 4 m grid (corridors 3.6 m); a few sizes differ slightly from the architecture guide because of the grid.
* Player capsule 0.7 x 1.8 m, eyes 1.6 m, run 5 m/s. Doors are at least 2.0 x 2.7 m (lab) / 2.4 x 3.0 m tunnels (military).
* No directional shadows; a few lights per room. Glow is restrained.
* Not yet profiled on a real phone (stated in both kit READMEs).

## Lab Kit (Kenney Space Station models, CC0)
Rooms are dictionaries: `id, kind (hall|arena|boss|corridor), size (w,h,l), mood, cover, enemies, props, glass, doors`.
`Lab.build(root, chain, locked_exits, markers)` returns `{rooms, path}`; each room has
`player_spawn, enemy_spawns, cover, doors{S,N}, bounds, mood, root`.

| Chain | Used for | Mood | Rooms (built size w x l x h, metres) |
|---|---|---|---|
| `genesis` | level 2 Project Genesis | bright; red for failed experiments | airlock 8x8x4 - main_hall 24x16x8 (glass wall W, Genesis rig, consoles, holo tables, pipes) - organ_gallery 20x8x4 - muscle_bay 12x12x4 - failed_experiments 8x8x4 (red) - control_room 8x8x4 |
| `awakening` | level 4 The Awakening | soft blue | procedure_chamber 12x12x8 (rig in the centre) - calibration_room 12x8x4 - reflex_corridor 3.6x14.4x3.6 - test_machine_room 12x12x8 |
| `combat` | levels 6 / 8 / 10 | dark red, then damaged amber | corridor_a 3.6x28.8 - arena_medium 20x28x8 (10 chest-high covers, 8 spawns) - corridor_b 3.6x25.2 - server_hall 24x20x8 (cover lanes, 6 spawns) - corridor_damaged 3.6x28.8 (3 spawns) - boss_arena 40x40x12 (cover ring with three gaps, 6 spawns) |

* **Moods:** `bright`, `soft`, `dark_red`, `damaged`, `hospital`. One colour atlas is re-coloured per mood (no extra models).
  `LabKit.make_env(mood, with_sky)` builds the camera environment; the game switches it when the player enters a room.
* **Doors:** static (open/locked lamp + a blocking leaf, no animation). `level.rooms[i].doors["N"].set_locked(false)` opens an exit.
* **Collision:** built in (floors, walls, doors, cover).
* **Cover/spawn rules:** cover is 1.2 m high with 1.6 m clearance; enemy spawns are 9+ m from the player spawn and away from cover.

## Military Base Kit (Quaternius Modular Sci-Fi MegaKit subset, CC0; missing pieces built from boxes in code)
`Military.build(root)` builds the chain in `CHAIN` (id, tiles x, tiles z, wall height) with a 1.2 m gap and a 2.4 x 3.0 m door tunnel
between rooms.

| Room | Tiles | Built size (w x l x h) | Contents |
|---|---|---|---|
| hall (entrance) | 5 x 4 | 20 x 16 x 7 | checkpoint desks, banners, tactical map, emblem |
| corr (corridor) | 1 x 6 | 3.1 x 24 x 3.05 | side door west to the files terminal |
| bay (strength bay) | 3 x 3 | 12 x 12 x 5 | lift stations, press, throw target |
| refl (reflex course) | 3 x 6 | 12 x 24 x 5 | six sweep bars |
| range (shooting range) | 3 x 7 | 12 x 28 x 5 | four lanes, targets at 8 / 15 / 22 m |
| arena (combat sim) | 5 x 7 | 20 x 28 x 7 | low covers, crates, pillars, gantry, hatches, **locked exit** (closed blast doors) |
| term (files terminal) | 2 x 2 | 8 x 8 x 3.05 | classified screen, lockers (side room off the corridor) |
Lighting: one directional light, emissive panels and fake light pools; no bloom.

### Collision for the military kit (added by the game)
The kit itself is visual only. `kits/military/collision.gd` adds, after the build:
1. a floor slab under every room and door tunnel (the kit's floor tiles are zero-thickness planes),
2. a solid box for every piece marked `solid` (walls, door jambs, closed blast doors, pillars, crates, barrels, columns),
3. a solid box for large floor-standing box props (desks, lifts, presses ...): bottom below 0.45 m, height 0.45-2.6 m,
   thinnest side at least 0.28 m, longest side at most 6 m (long rails that would seal a door are excluded).
`kit.gd` and `arch.gd` carry the `set_meta("solid", true)` marks.

## KitLevels (what `main.gd` calls)
```gdscript
const KitLevels = preload("res://scripts/kit_levels.gd")
KitLevels.has("military_base")                 # true for: lab_genesis, lab_awakening, lab_combat, military_base
var k := KitLevels.build(self, "military_base")
# k.spawn          feet position of the player start (facing -Z)
# k.goal           centre of the last room; reaching it completes the level
# k.path           feet-level waypoints through the whole level (test bot)
# k.rooms          [{id, rect (Rect2 in XZ incl. door tunnels), mood, sky}]
# k.enemy_spawns   [Vector3 ...] feet positions for Sentries
# k.combat_spawn   where the combat test bot teleports to
# k.title          display name
KitLevels.apply_room_env(camera, room)         # lab moods
```
Spawn data: lab = the chain's `enemy_spawns` markers (if a chain has none, two spawns in the last room); military = four
positions in the arena at `x = -8, -3, 3, 8` and `z = arena.z0 + 6`.

## Adding a level
1. **New lab chain:** add an entry to `CHAINS` in `kits/lab/lab.gd` (list of room dictionaries).
2. **Register it:** add a line to `KitLevels.LEVELS`, e.g. `"lab_boss": {"title": "Lab - Boss", "kind": "lab", "chain": "combat"}`.
3. **Put it in the story:** in `chapters_data.gd` add `{"kind": "play", "level": "lab_boss"}` to an event's segments.
4. **Test it:** add the name to the loops in the workflow's bot steps (doc 09). The walk bot proves doors are passable and nothing
   falls; the combat bot proves the enemies fight.
A completely new kit (new room code) follows the same pattern: `build(root)` + collision + spawns, then a `_build_xxx` in `kit_levels.gd`.

## Known gaps (kit side)
Doors do not animate; skyline outside the lab glass is simple boxes; kit levels were never profiled on a phone; locked doors in
the lab are not tied to enemy kills yet; the military arena exit stays locked (no unlock logic).
