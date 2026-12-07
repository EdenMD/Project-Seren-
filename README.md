# Seren — The Last Genesis

Godot 4.3 project (`game/`) built into an Android APK by GitHub Actions.
Package: `com.edentech.seren`

- Push with `node cis.js` (Termux) -> workflow `Build Android APK (Godot)` runs.
- Download the APK from the run's **Artifacts** section.
- `.github/debug.keystore` is a fixed debug key so new APKs install over old ones.
