# Seren — The Last Genesis

Godot 4.5 project (`game/`) built into an Android APK by GitHub Actions.
Package: `com.edentech.seren`

- Push with `node cis.js` (Termux) -> workflow `Build and Test Android APK (Godot)` runs.
- **APK:** published as a bare `Seren.apk` on the repo's **Releases** page
  (newest: `/releases/latest/download/Seren.apk`). Contains 64-bit + 32-bit ARM.
- **Test screenshots:** one zip per emulator, uploaded to GoFile; links are on the run's Summary page.
- No GitHub artifacts are used (they have a small storage quota).
- World assets are downloaded from Poly Haven (CC0) at build time - see `CREDITS.md`.
- `.github/debug.keystore` is a fixed debug key so new APKs install over old ones.
