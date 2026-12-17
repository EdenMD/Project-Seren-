# 03 - Game flow and levels: how every level happens

## 1. The player's journey
```
SPLASH (studio logo -> game logo -> loading bar; tap to skip after a moment)
  -> MAIN MENU  (live-event tiles top-left; START/CONTINUE, CHAPTERS, STORE, SETTINGS, NEW GAME; credits + shards top-right)
  -> START (no progress yet) -> CHAPTER BRIEFING -> PLAY
     CONTINUE (has progress)  ----------------------> PLAY
  -> LOADING (random background, tip, bar)
  -> the Orchestrator runs the next unfinished EVENT as segments:   STORY ... PLAY ... STORY
  -> EVENT COMPLETE (donut animates, auto-save)  -> back to MENU -> CONTINUE -> next event
```
Rules
* The player never picks an event: **CONTINUE always plays the next unfinished event** of the chapter.
* Progress = percentage of the chapter's events completed (weights add up to 100). Auto-saves on completion.
* An event without segments shows the toast *"The next event is still being built"* instead of failing.
* Live-event tiles on the menu open an event page; its PLAY MISSION button is a placeholder (toast *"The mission opens with the next update"*).

## 2. What happens inside each kind of segment

### Story segment (`story.tscn`, `story_player.gd`)
1. `Orchestrator.story_key` selects a list of **beats** from `story_data.gd`.
2. A full-screen **still** slowly zooms. A beat with `still` swaps the picture; a beat without it keeps the previous one.
   A missing picture shows a labelled placeholder (never a crash).
3. The dialogue box types the line. Speaker badge: round avatar icon (Elias, Seren, EIDOLON) or a head crop of the portrait
   (everyone else); narration has no badge. `emo` picks the portrait mood.
4. **Tap** finishes the line, tap again goes on. **AUTO** reads on by itself. **SKIP** (and Android Back) asks "Skip scene?".
5. Effects per beat: `flash` (white flash), `shake` (picture shakes + impact sound), `black` (slow fade to black).
6. After the last beat: `Orchestrator.advance()`.

### Play segment (`main.tscn`, `main.gd`) - the first-person level
Controls: left thumb = move stick (radius 110), drag the right side = look, JUMP and FIRE buttons on the right edge,
pause top-right. Keyboard works on PC. Physics: run 5 m/s, jump 5.5 m/s, gravity 18, FOV 75, rifle fires every 0.18 s.

The scene decides what to build (see doc 02): a **kit level** (Lab / Military, section 4) or the **practice walk** (section 3).
Dr. Venn speaks through the radio banner (top centre). The objective text is top-left. The pause menu offers
RESUME, SAVE PROGRESS and QUIT TO MENU (asks first).

## 3. The practice level `street_walk` (the only 3D level in the story today)
Built in code: neutral sky, textured ground, a few Poly Haven props, a skyline backdrop cylinder (`backdrop_city_day`),
optional drop-in props from `game/props/` (`car`, `prop1`-`prop3`).
It is the radio-guided tutorial of the Prologue. Four objectives run in order (`STEPS` in `main.gd`); each one:
Elias speaks -> the objective is shown -> when the condition is met, "OBJECTIVE COMPLETE" + a sound -> 2.2 s later the next.

| # | Objective | Elias on the radio | Completes when |
|---|---|---|---|
| 1 | Walk forward | "Seren, can you hear me? Good. Start by walking forward. Slowly." | the player has moved about 3 m |
| 2 | Look around | "Now look around. Tell me what you see." | the view has turned about 25 degrees |
| 3 | Fire your weapon | "I know it is frightening, but you may need this. Fire at the ground." | one shot is fired |
| 4 | Jump | "Last test. Jump for me." | one jump |

Finish: "That is it. You did well, Seren. Come back to me." Three seconds later `Orchestrator.advance()` starts the next segment
(`prologue_b`). Started without an Orchestrator (dev), the level completes the event itself and shows the event-complete card.

## 4. Kit levels (Lab and Military Base) - built, tested, not yet in the story
A kit level has **no scripted objectives**: you walk through a chain of rooms, the lighting changes per room, Sentries attack
(doc 06) and the level ends when you reach the centre of the last room.
1. `main.gd` calls `KitLevels.build(self, name)` which builds the rooms and returns spawn, goal, rooms, path and enemy spawns.
2. The player is placed at the spawn (feet on the floor, facing -Z). The objective label shows `LEVEL: <title>`.
3. Every physics frame `_kit_tick()` finds which room the player is in. Entering a new room logs `SEREN: kit room N id`
   and (lab levels) switches the camera environment to that room's mood.
4. Sentries are spawned (not when the walk-test bot runs). They idle until they see you or hear an alarm.
5. Reaching the goal (within 3 m of the last room's centre) logs `SEREN: kit level <name> done`, shows "LEVEL COMPLETE".
   If an event is running, the Orchestrator advances 2.5 s later; otherwise you stay in free roam (pause -> quit).
   Killing the enemies is **not** required to finish (yet).

| Level name | What it is | Rooms (in walking order) | Enemies |
|---|---|---|---|
| `lab_genesis` | Lab chain `genesis`, bright | airlock, main_hall (glass wall + skyline), organ_gallery, muscle_bay, failed_experiments (red), control_room | 2 Sentries in the control room |
| `lab_awakening` | Lab chain `awakening`, soft blue | procedure_chamber, calibration_room, reflex_corridor, test_machine_room | 2 Sentries in the last room |
| `lab_combat` | Lab chain `combat`, dark red then damaged | corridor_a, arena_medium, corridor_b, server_hall, corridor_damaged, boss_arena | up to 6 Sentries (the first 6 of the 23 markers = all in arena_medium) |
| `military_base` | Military Base chain | entrance hall, corridor, strength bay, reflex course, shooting range, combat-sim arena (exit locked) | 4 Sentries in the arena |

How to play them today: **Settings -> About -> LEVEL TEST** (four buttons), or `SEREN_LEVEL=<name>` on a PC.
To put one in the story, add a segment: `{"kind": "play", "level": "lab_genesis"}` to an event in `chapters_data.gd`
(doc 05, "Adding a level").

## 5. Chapter One - every event and how it plays
Event weights add up to 100. `type` is a descriptive label (still / explore / battle); the game reads only `segments`.

| # | Id | Name | % | Segments today (in order) | Planned 3D (from the kit READMEs) |
|---|---|---|---|---|---|
| 0 | `prologue` | A Normal Day | 9 | story `prologue_a` (14 beats) -> level `street_walk` (4 radio objectives) -> story `prologue_b` (10 beats) | real street / attack level (not built) |
| 1 | `l01` | The Impossible Promise | 7 | story `l01` (11 beats) | none (story only) |
| 2 | `l02` | Project Genesis | 8 | story `l02` (10 beats) | Lab chain `genesis` (level 2) |
| 3 | `l03` | The Second Body | 8 | story `l03` (11 beats) | - |
| 4 | `l04` | The Awakening | 10 | story `l04` (22 beats) | Lab chain `awakening` (level 4) |
| 5 | `l05` | A Different Life | 8 | **none yet** | - |
| 6 | `l06` | The Military Interest | 9 | **none yet** | Lab chain `combat` (levels 6/8/10) and/or the Military Base kit |
| 7 | `l07` | The First Contact | 10 | **none yet** | battle |
| 8 | `l08` | The Hidden Signal | 9 | **none yet** | Lab chain `combat` (level 8) |
| 9 | `l09` | The City Under Siege | 11 | **none yet** | battle |
| 10 | `l10` | The Genesis Protocol | 11 | **none yet** | Lab chain `combat` incl. boss arena (level 10) |

### How each playable event runs, concretely
* **A Normal Day (9%)** - Story: 2189, Elias and Seren late for a trip, the father/daughter banter, the city. Then the
  practice walk (Elias guides her over the radio). Then story: the attack, the collapse, "Dad...", fade to black and a hospital monitor.
  Event complete -> donut 0% -> 9%.
* **The Impossible Promise (7%)** - Story only: Seren survives but her body cannot be repaired; the administrator tells Elias
  there are limits; he refuses; years pass; he studies his neural research notes and repeats his promise.
* **Project Genesis (8%)** - Story only: three years later Elias has a private lab and a team; the GENESIS plan (preserve the brain,
  build a synthetic body); the untested neural interface; a military funding review notice - someone found his research.
  *Planned: walk the Lab `genesis` chain (bright lab; the last-but-one room is red "failed experiments").*
* **The Second Body (8%)** - Story only: five years in, the synthetic body is complete; the technician's warnings; Elias touches its hand;
  Seren's brain is prepared for the transfer.
* **The Awakening (10%)** - Story only: the eight-year procedure, the monitor responds, Seren wakes ("Where... am I?"), sees her metallic
  hands, Elias admits he could not save her old body, calibration goes wrong (she crushes a test machine). Two pictures
  (`still_l04_03`, `still_l04_04`) do not exist yet and show labelled placeholders.
  *Planned: walk the Lab `awakening` tutorial rooms (procedure chamber, calibration, reflex corridor, test machine).*
* **Levels 5-10** - no segments, so CONTINUE shows "still being built" once the first five events are done (progress stops at 42%).

### Progress numbers
`prologue 9 + l01 7 + l02 8 + l03 8 + l04 10 = 42%` is the maximum reachable today.

## 6. Live events (menu tiles)
Defined in the online manifest or the bundled sample: title, subtitle, description, banner image, start/end time, reward credits and
shards, optional leaderboard URL, `mission_ready`. The tile shows while `start <= now < end`. The event page shows the banner,
rewards, a world-ranking preview (sample scores + the player's best on this device) and a PLAY MISSION button that is a placeholder.
