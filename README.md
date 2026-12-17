# Seren — The Last Genesis

Godot 4.5 project (`game/`) built into an Android APK by GitHub Actions.
Package: `com.edentech.seren`

- Push with `node cis.js` (Termux) -> workflow `Build and Test Android APK (Godot)` runs.
- **APKs:** published bare (not zipped) on the repo's **Releases** page, one per CPU type:
  `Seren-arm64.apk` (most phones) and `Seren-arm32.apk` (32-bit phones).
  Newest: `/releases/latest/download/Seren-arm64.apk`.
- **Test screenshots:** one zip per emulator, uploaded to GoFile; links are on the run's Summary page.
- No GitHub artifacts are used (they have a small storage quota).
- World assets (sky, ground, a few props) are downloaded from Poly Haven (CC0) at build time - see `CREDITS.md`.
  The 3D character / city / sci-fi kits were removed on purpose: they added ~140 MB to the APK.
- `.github/debug.keystore` is a fixed debug key so new APKs install over old ones.

## Screens (game/scripts)
splash -> menu -> chapters -> briefing -> loading -> gameplay (main.tscn); store; settings.
Autoloads: `Game` (settings, saves, progress), `Nav` (scene changes, back button), `Audio` (sfx).
Story data lives in `scripts/chapters_data.gd`. UI is built in code and uses art from `game/art/`
(a missing image falls back to a code-drawn placeholder).

## Online content
Events and downloadable chapters come from one `content.json` - see `docs/CONTENT_HOSTING.md`.
Autoload `Content` (scripts/content.gd) handles the manifest, images, chapter downloads and leaderboards.

## Documentation
Full project documentation (architecture, how every level works, kits, enemies, build/CI, testing, Termux workflow, known issues): [`docs/README.md`](docs/README.md).
