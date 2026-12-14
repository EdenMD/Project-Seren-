# "App not installed as package appears to be invalid"

What was checked on build 16 (Seren-arm32.apk, 294,155,747 bytes): the file on GitHub is a valid APK
(zip integrity OK, signed v2+v3 by the Seren Debug key, aligned, same signer as older builds, minSdk 24,
targetSdk 35). The emulator tests install the x86_64 build of the same size without problems. So the
file itself is fine; the failure is on the phone side. Most likely causes, in order:

1. **Incomplete / damaged copy.** Compare the size and SHA-256 with the line printed in the release notes
   (every release now lists them). The Downloads screenshot showed `Seren-arm32 (2).apk` - a re-download.
   Delete old copies, download once over stable Wi-Fi, check the size matches exactly.
2. **Not enough free space.** Android needs roughly 3x the APK size free (copy + extracted libs + optimised code).
   This build is now ~140 MB smaller because the 3D kits were removed.
3. **The installer app.** Install from a PC to get the real error code instead of the generic dialog:
   `adb install -r Seren-arm32.apk`  -> prints `INSTALL_FAILED_...` / `INSTALL_PARSE_FAILED_...`.
   Send that line and it can be fixed precisely.
4. Old copy of the app signed with another key: uninstall it first (the debug keystore is fixed, so normal
   updates over older builds work).
