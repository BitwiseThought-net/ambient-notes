#!/usr/bin/env bash
# Build, install and launch the app on a connected phone or an emulator.
# Usage: ./scripts/run.sh [--emulator]
set -euo pipefail
source "$(dirname "$0")/common.sh"

emulator=false
case "${1:-}" in
  "") ;;
  --emulator) emulator=true ;;
  *) die "Usage: run.sh [--emulator]" ;;
esac

"$ANDROID_DIR/scripts/build.sh"
ensure_prerequisites

has_device() { grep -qE '[[:space:]]device$' <<<"$(adb devices)"; }

if ! has_device; then
  $emulator || die "No device found. Connect a phone with USB debugging on, or use --emulator."
  image="system-images;android-34;google_apis;$ABI"
  sdk_install "emulator" "$image"
  emu="$ANDROID_HOME/emulator/emulator"
  if ! grep -qx ambientnotes <<<"$("$emu" -list-avds)"; then
    echo no | "$ANDROID_HOME/cmdline-tools/latest/bin/avdmanager" create avd -n ambientnotes -k "$image"
  fi
  nohup "$emu" -avd ambientnotes >"$TOOLS/emulator.log" 2>&1 &
  echo "Waiting for the emulator (log: $TOOLS/emulator.log)..."
  for _ in $(seq 1 150); do
    [[ $(adb shell getprop sys.boot_completed 2>/dev/null | tr -d '\r') == 1 ]] && break
    sleep 2
  done
  has_device || die "The emulator did not start. See $TOOLS/emulator.log"
fi

adb install -r "$ANDROID_DIR/app/build/outputs/apk/debug/app-debug.apk"
adb shell am start -n com.ambientnotes.app.debug/com.ambientnotes.app.MainActivity
