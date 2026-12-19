# 08 - Build, CI and release

Everything runs in one GitHub Actions workflow: `.github/workflows/godot-android.yml` (a second, separate workflow `import-stills.yml` imports story stills from the asset pack and then starts this build: [19](19_STILLS_IMPORT_WORKFLOW.md))
(*Build and Test Android APK (Godot)*). It starts on every push (except version tags `v*`) and can be started by hand
(`workflow_dispatch`). Godot 4.5 (stable) is downloaded together with its export templates; the Android SDK uses JDK 17.

## Job `build` (ubuntu-latest)
| Step | What it does |
|---|---|
| Set up JDK 17 / Android SDK | platform-tools, build-tools 34.0.0 and 35.0.1, platforms android-34 and android-35 |
| Install Godot and export templates | from the official GitHub release; templates unpacked into `~/.local/share/godot/export_templates/4.5.stable` |
| Configure Godot for Android export | writes editor settings (SDK, JDK, the fixed debug keystore `.github/debug.keystore`, alias `androiddebugkey`) |
| Restore cached assets | cache key `assets-worlds-<hash of tools/fetch_assets.py>` for `game/assets/` |
| Download open-source assets | `tools/fetch_assets.py`: Poly Haven sky / ground / props (CC0) and the Rajdhani fonts |
| Make sure no 3D kit packs are in the build | deletes `game/assets/packs*` leftovers (the old character/city/sci-fi kits were removed in 0.0.23) |
| Import project resources | `godot --headless --import` (run twice) |
| **Kit levels walk test** | headless bot walks the four kit levels (`SEREN_BOT=1`); fails the build if the character falls, gets stuck or cannot reach the end (doc 09) |
| **Enemies combat test** | headless bot fights the Sentries (`SEREN_BOT=2`) on `military_base` and `lab_combat`; fails unless all die and the player took damage |
| Export APK | three `--export-debug` exports: `Android-arm64`, `Android-arm32`, `Android-x86_64` (emulator build) |
| Diagnose APKs | `aapt2 dump badging` and `apksigner verify` for arm64 and arm32 (package, SDK versions, native code, signature) |
| Pass emulator APK | saved in the Actions cache for the test job |
| Publish phone APK to GitHub Releases | tag `build-<run number>`, files `Seren-arm64.apk` and `Seren-arm32.apk`; the notes list **size and SHA-256 of each APK** and a warning appears if one is over 200 MB; the run summary shows direct download links |
| Keep only the newest 15 releases | older releases and their tags are deleted |

## Job `test` (4 emulators, in parallel, `needs: build`)
Matrix: `api28-small-phone` (Nexus 5X), `api31-phone` (Pixel 6), `api34-tablet` (Pixel C), `api35-phone` (Pixel 6); x86_64 default
images, software GPU (`swangle_indirect`), no audio. Each installs the **emulator APK** (`adb install -r`), then
`run_flow.py tests/flow.txt` drives the app (doc 09) and saves screenshots, logcat and `report.md`. Screenshots are compressed,
zipped and uploaded to GoFile (the link is printed in the job log). The arm64 / arm32 phone APKs are **not** install-tested by CI.

## Export presets (`game/export_presets.cfg`)
| Preset | ABI | Version code | Output |
|---|---|---|---|
| Android-arm64 | arm64-v8a | 242 | `Seren-arm64.apk` (most phones) |
| Android-arm32 | armeabi-v7a | 241 | `Seren-arm32.apk` (older / 32-bit-only phones) |
| Android-x86_64 | x86_64 | 243 | emulator tests only, not released |
Common: version name `0.0.24`, package `com.edentech.seren`, no Gradle build (the prebuilt template is used), signed with the fixed
debug keystore, `exclude_filter` removes `assets/packs/*` (leftover kit packs). **Always bump the version code** when you want
an APK to install over the previous one (the code is not derived from the build number).
To bump: edit `version/code` (3 places) and `version/name` in `export_presets.cfg` and `VERSION` in `game/scripts/game.gd`.

## APK size
* Builds 13-15 were about 118 MB (arm32); build 16 jumped to 294 MB because the 3D asset kits were added; the kits were removed in 0.0.23.
* What is inside an arm32 APK (build-16 analysis): Godot debug native library (about 80 MB raw, 27 MB compressed), imported textures and models
  stored uncompressed (`assets/.godot/imported`), story stills (about 44 MB imported), Poly Haven props (about 27 MB), 14 dex files, the art.
* 0.0.24 adds the two kits (about 2 MB imported) and the Sentry (about 5 MB imported). The exact size of 0.0.24 is printed in the build log
  and the release notes - it was not measured when this document was written.
* Ways to shrink further (not done): release export instead of debug (smaller native library), lossy import for the large story stills
  (about 35-70 MB), fewer Poly Haven props.
* Check any APK: `unzip -l Seren-arm32.apk | sort -k1 -n -r | head -30`.

## Releases
* Download the newest phone APK: `https://github.com/EdenMD/Project-Seren-/releases/latest/download/Seren-arm64.apk` (or `-arm32.apk`).
* Compare the size and SHA-256 in the release notes with the file on the phone if an install fails ("package appears to be invalid").
  See [INSTALL_TROUBLESHOOTING](INSTALL_TROUBLESHOOTING.md).
* Version tags (`git tag v0.0.24`) are separate from the automatic `build-N` releases and are ignored by the workflow trigger,
  and the "keep 15" cleanup only touches releases, never plain tags (doc 10).
