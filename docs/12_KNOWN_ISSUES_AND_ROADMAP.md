# 12 - Known issues and roadmap

## Known issues and unverified points (be honest about these)
| # | Item | State |
|---|---|---|
| 1 | **"App not installed - package appears to be invalid"** on one phone with build 16 (arm32, 294 MB) | cause **not proven**. The file on GitHub verified fine (zip intact, v2+v3 signed, aligned, same signer, minSdk 24, targetSdk 35) and the x86_64 build of the same size installs on emulators. Likely a damaged copy, low free space or the phone's installer. Releases now print size + SHA-256. See INSTALL_TROUBLESHOOTING |
| 2 | arm64 / arm32 APKs are never install-tested by CI (only the x86_64 emulator build is) | open |
| 3 | Practice level ground looked **white** in emulator screenshots | not confirmed on a real phone (likely emulator rendering); no fix applied |
| 4 | `Game.dev_level` (set by LEVEL TEST) stayed set until the app restarted, so the story's practice level would have built the kit level instead | fixed in 0.0.24 (cleared when read) |
| 5 | Two menu event cards (Iron Veil, Night Watch) have no image; PLAY MISSION is a placeholder | open |
| 6 | `still_l04_03`, `still_l04_04` were missing; `still_l07_02` unused | **fixed by the stills import** (doc 19) once the workflow has run; the 21 new stills for levels 5-10 / finale are not used by any scene yet |
| 7 | Kit levels are not in the story; they were never run on a real phone (frame rate unknown; emulator ran at 3-10 FPS in software GL) | open |
| 8 | Enemies: no pathfinding around cover (detour only), no sounds, no kill-based door unlocks, no player death screen, only the Sentry is in the game | open |
| 9 | The gun *model* is a plain block (the HUD now has 4 weapons with ammo and reload, but the 3D gun does not change) | open |
| 10 | Exports are **debug** builds (bigger, `debuggable`) | open; release export planned |
| 11 | `buildActionResult/` is an old unrelated 17 MB folder of another project's APKs | harmless; can be deleted with `cis.js --delete buildActionResult` |
| 12 | Store purchases, leaderboards and live-event missions are placeholders | open |
| 13 | `Chapter1_3D_Level_Architecture.md` and the Chapter One Asset Brief are referenced by the script document but are not in the repo | missing |
| 14 | Chapters 2 and 3 are locked placeholders | open |
| 15 | **0.0.25 - 0.0.27 were verified on a desktop build (headless bots, software-GL screenshots, simulated touches), not on a phone**: touch feel, the size of the HUD controls, card tilt and the editor still need a real-phone check | open |
| 16 | The HUD shop (300 demo credits, grenade 50, pack 80) is not connected to `Game.credits` or the real store | open |
| 17 | Armor makes the player about twice as tough as before 0.0.25; the Sentry numbers (doc 06) were not re-tuned | open |
| 18 | Menu panel is translucent, not frosted (no blur); card art missing for Iron Veil / Night Watch; sample events have no `end` date so the countdown shows LIVE NOW | open |
| 19 | The grenade is a simple timed area hit (no arc, no physics, no sound beyond a whoosh / boom) | open |
| 20 | Event card size changes show after leaving and re-entering the menu | open |

## Roadmap (from the script document and the kit READMEs, in a sensible order)
1. **Put the kit levels in the story:** Lab `genesis` into event `l02`, Lab `awakening` into `l04`, `military_base` / lab `combat` into `l06`
   (segments `{"kind":"play","level":...}`), with radio lines from Elias per room. Decide whether killing Sentries unlocks doors/exits.
2. **Make a release export** and measure the real APK size; consider lossy import for the large stills.
3. **Phone test** of the kit levels (performance, touch aiming, enemy difficulty) and tune the Sentry constants (doc 06).
4. **More enemies:** add the Drone from the preview, enemy sounds, simple navigation around cover, a boss for level 10.
5. **Stories and stills for levels 5-10** and the final cinematic (shot list names in doc 04).
6. **Third-person Seren** (Mixamo) for exploration events.
7. **Live events:** real event missions and a world leaderboard (needs a small score server that validates scores).
8. **Store:** real purchases once the content exists.
9. **Rank + assets decide health and armor:** compute `Game.player_stats()` from rank and owned gear, call `GameHUD.apply_stats` when it changes, give the bars their own colour variables (doc 15, section 6).
10. **Connect the HUD shop** to `Game.credits` and the real store; give grenades / health packs real inventory.
11. **Frosted-glass menu panel** (back-buffer blur shader) and live card-size preview in Settings.
12. **More customisation** (all fit the recipe in doc 15, section 7): per-weapon HUD icons colours, hold-to-aim, button opacity, left-handed preset, layout profiles / presets.
13. **Real-phone pass** of the 0.0.25 - 0.0.27 features (item 15 above), then retune defaults (`*_MULT`, `CARD_SCALE`, card tilt).
