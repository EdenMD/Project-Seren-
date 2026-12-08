#!/usr/bin/env bash
# Runs inside the Android emulator job.
# usage: emulator-test.sh <device-name> <flow-file>
# Installs the APK, then hands over to run_flow.py which executes the flow file.
NAME="${1:-device}"
FLOW="${2:-tests/flow.txt}"
OUT="shots/${NAME}"
mkdir -p "$OUT"
APK="$(ls apk/*.apk | head -1)"

{
  echo "Android : $(adb shell getprop ro.build.version.release) (API $(adb shell getprop ro.build.version.sdk))"
  echo "Model   : $(adb shell getprop ro.product.model)"
  echo "ABI     : $(adb shell getprop ro.product.cpu.abi)"
  adb shell wm size
  adb shell wm density
} | tee "$OUT/device.txt"

echo "== install =="
adb install -r "$APK" > "$OUT/install.log" 2>&1
cat "$OUT/install.log"
if ! grep -q Success "$OUT/install.log"; then
  echo "INSTALL FAILED - see install.log above for the exact reason"
  printf '### %s — FAILED\n\nInstall failed:\n\n```\n%s\n```\n' "$NAME" "$(cat "$OUT/install.log")" \
    | tee "$OUT/report.md" >> "${GITHUB_STEP_SUMMARY:-/dev/null}"
  exit 1
fi

# Keep emulator pop-ups out of the screenshots
adb shell settings put secure immersive_mode_confirmations confirmed
adb shell settings put global hide_error_dialogs 1
adb shell am broadcast -a android.intent.action.CLOSE_SYSTEM_DIALOGS > /dev/null 2>&1

adb logcat -c
echo "== running flow: $FLOW =="
python3 .github/scripts/run_flow.py "$FLOW" "$OUT" "$NAME"
