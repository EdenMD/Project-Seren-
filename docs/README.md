# The Last Genesis - project documentation

Documentation for **Project Seren** (Android first-person story/action game, Godot 4.5, studio: Edentech).
Written from the real code of version **0.0.27**. Where something is unverified or not built yet, the text says so.

## Read in this order
| # | File | What it answers |
|---|---|---|
| 01 | [PROJECT_OVERVIEW](01_PROJECT_OVERVIEW.md) | What the game is, tech stack, folder map, how to open and run it |
| 02 | [ARCHITECTURE](02_ARCHITECTURE.md) | Autoloads, scene flow, navigation, saving, the Orchestrator, the Content manifest |
| 03 | [GAME_FLOW_AND_LEVELS](03_GAME_FLOW_AND_LEVELS.md) | **How every event / level happens**, step by step, and what is playable today |
| 04 | [STORY_AND_CONTENT](04_STORY_AND_CONTENT.md) | Story data format, every story scene, stills, speakers, live events, downloadable chapters |
| 05 | [LEVEL_KITS](05_LEVEL_KITS.md) | The Lab kit and Military Base kit: rooms, sizes, moods, collision, how they become levels |
| 06 | [ENEMIES_AND_COMBAT](06_ENEMIES_AND_COMBAT.md) | The player's weapon and health, the Sentry enemy, spawn rules, tuning table, the Drone preview |
| 07 | [UI_AND_SCREENS](07_UI_AND_SCREENS.md) | UI helper library, every screen, the HUD, known visual rules |
| 08 | [BUILD_CI_RELEASE](08_BUILD_CI_RELEASE.md) | GitHub Actions pipeline, export presets, versions, APK size, releases |
| 09 | [TESTING](09_TESTING.md) | Emulator flow tests, the walk and combat bots, environment variables, how to run locally |
| 10 | [TERMUX_AND_CIS_WORKFLOW](10_TERMUX_AND_CIS_WORKFLOW.md) | Pushing from the phone with `cis.js`, tagging a version, the exact commands |
| 11 | [ASSETS_AND_CREDITS](11_ASSETS_AND_CREDITS.md) | Every asset family, where it comes from, licences, required credits |
| 12 | [KNOWN_ISSUES_AND_ROADMAP](12_KNOWN_ISSUES_AND_ROADMAP.md) | What is broken, unverified or not built, and what comes next |
| 13 | [GAMEPLAY_HUD](13_GAMEPLAY_HUD.md) | The circuit HUD: controls, layout maths, touch handling, weapons, grenades, shop, health/armor, constants |
| 14 | [MAIN_MENU_AND_EVENT_CAROUSEL](14_MAIN_MENU_AND_EVENT_CAROUSEL.md) | The new menu, the 3D tilted looping event carousel, the perspective shader, countdown |
| 15 | [PLAYER_CUSTOMIZATION](15_PLAYER_CUSTOMIZATION.md) | HUD editor, button colour, sizes, saved data format, the health/armor (rank + assets) hook |
| 16 | [ART_PIPELINE_NEW_ASSETS](16_ART_PIPELINE_NEW_ASSETS.md) | Menu background and neon icons: prompts, specs, cutting recipe, how to add more |
| 17 | [DEV_VERIFICATION_RECIPES](17_DEV_VERIFICATION_RECIPES.md) | Check changes without a phone: headless Godot, bots, Xvfb screenshots, simulated touches, zip delivery, pitfalls |
| 18 | [DEVELOPMENT_LOG_0.0.25-0.0.27](18_DEVELOPMENT_LOG_0.0.25-0.0.27.md) | What was asked, decided, built and fixed in these three versions |
| 19 | [STILLS_IMPORT_WORKFLOW](19_STILLS_IMPORT_WORKFLOW.md) | The GitHub Action that pulls the missing stills from the vitePlay asset pack into the repo |
| - | [CHANGELOG](CHANGELOG.md) | Version history 0.0.22 to 0.0.29 (per-version notes: CHANGES_0.0.xx) |

Older single-topic notes that are still valid: [CONTENT_HOSTING](CONTENT_HOSTING.md) (hosting events and chapter packs),
[INSTALL_TROUBLESHOOTING](INSTALL_TROUBLESHOOTING.md) ("App not installed" on a phone).

## The game in one paragraph
2189: Seren and her father Dr. Elias Venn are caught in a terrorist attack. Seren's body is destroyed; Elias spends eight
years building a synthetic body and a neural interface for her brain (Project GENESIS). She wakes up as a machine, the
military notices, and a war she does not understand arrives. Chapter One has 11 events (the prologue plus levels 1-10),
each a chain of tap-through story pictures and first-person levels guided by Elias over the radio.

## Status at a glance (0.0.27)
| Area | State |
|---|---|
| Menus, chapters, store shell, settings, saving | working |
| Story scenes: prologue, levels 1-4 | playable (the 2 missing pictures arrive with the stills import, doc 19) |
| 3D level in the story flow | only the placeholder practice walk `street_walk` |
| Lab Kit (3 chains) and Military Base Kit | built, collision-tested, **not yet placed in the story**; playable from Settings -> About -> LEVEL TEST |
| Enemies | Sentry in the kit levels; Drone exists only as a separate preview project |
| Levels 5-10 story and play | not built |
| Gameplay HUD (circuit style, 4 weapons, grenades, armor) | built, desktop-verified, **not yet phone-tested** (docs 13, 12) |
| Main menu + 3D looping event carousel | built, desktop-verified (doc 14) |
| Player customisation: HUD editor, colour, sizes, card size | built (doc 15); health / armor from rank + assets: hook ready, system not built |
| Store purchases, live-event missions, leaderboards | placeholders |
