# Seren — The Last Genesis

Godot 4.5 project (`game/`) built into an Android APK by GitHub Actions.
Package: `com.edentech.seren`

- Push with `node cis.js` (Termux) -> workflow `Build and Test Android APK (Godot)` runs.
- Artifacts of each run: the APK, plus one `screenshots-<device>` artifact per emulator (screenshots, logs, report).
- `.github/debug.keystore` is a fixed debug key so new APKs install over old ones.
