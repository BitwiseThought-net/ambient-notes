#!/usr/bin/env bash
# Build the debug APK, installing any missing prerequisites first.
# Usage: ./scripts/build.sh [--test]
set -euo pipefail
source "$(dirname "$0")/common.sh"

tasks=(assembleDebug)
case "${1:-}" in
  "") ;;
  --test) tasks=(testDebugUnitTest assembleDebug) ;;
  *) die "Usage: build.sh [--test]" ;;
esac

ensure_prerequisites
"$GRADLE" -p "$ANDROID_DIR" "${tasks[@]}"
echo "APK: $ANDROID_DIR/app/build/outputs/apk/debug/app-debug.apk"
