# 12 - Known issues and roadmap

## Known issues and unverified points (be honest about these)
| # | Item | State |
|---|---|---|
| 1 | **"App not installed - package appears to be invalid"** on one phone with build 16 (arm32, 294 MB) | cause **not proven**. The file on GitHub verified fine (zip intact, v2+v3 signed, aligned, same signer, minSdk 24, targetSdk 35) and the x86_64 build of the same size installs on emulators. Likely a damaged copy, low free space or the phone's installer. Releases now print size + SHA-256. See INSTALL_TROUBLESHOOTING |
| 2 | arm64 / arm32 APKs are never install-tested by CI (only the x86_64 emulator build is) | open |
| 3 | Practice level ground looked **white** in emulator screenshots | not confirmed on a real phone (likely emulator rendering); no fix applied |
| 4 | `Game.dev_level` (set by LEVEL TEST) stayed set until the app restarted, so the story's practice level would have built the kit level instead | fixed in 0.0.24 (cleared when read) |
| 5 | Two menu event cards (Iron Veil, Night Watch) have no image; PLAY MISSION is a placeholder | open |
| 6 | `still_l04_03`, `still_l04_04` missing; `still_l07_02` unused | open |
| 7 | Kit levels are not in the story; they were never run on a real phone (frame rate unknown; emulator ran at 3-10 FPS in software GL) | open |
| 8 | Enemies: no pathfinding around cover (detour only), no sounds, no kill-based door unlocks, no player death screen, only the Sentry is in the game | open |
| 9 | The gun is a plain block; no weapon variety, ammo or reload | open |
| 10 | Exports are **debug** builds (bigger, `debuggable`) | open; release export planned |
| 11 | `buildActionResult/` is an old unrelated 17 MB folder of another project's APKs | harmless; can be deleted with `cis.js --delete buildActionResult` |
| 12 | Store purchases, leaderboards and live-event missions are placeholders | open |
| 13 | `Chapter1_3D_Level_Architecture.md` and the Chapter One Asset Brief are referenced by the script document but are not in the repo | missing |
| 14 | Chapters 2 and 3 are locked placeholders | open |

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
