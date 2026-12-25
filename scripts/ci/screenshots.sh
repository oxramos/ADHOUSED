#!/bin/bash
# Launches the simulator build with deterministic demo data and saves one PNG per scenario.
#
#   scripts/ci/screenshots.sh <path to ADHOUSED.app> <output folder>
#
# SCREENSHOT_DEVICE picks the simulator (default: iPhone 18 Pro).
# Each line of scripts/ci/screenshot-scenarios.txt is: name | launch arguments | text size (optional)
set -euo pipefail

APP_PATH="${1:?path to the built .app}"
OUTPUT_DIR="${2:?output folder}"
BUNDLE_ID="com.oxramos.adhoused"
SCRIPTS="$(cd "$(dirname "$0")" && pwd)"
SCENARIOS="$SCRIPTS/screenshot-scenarios.txt"
EMPTY_SCREEN_BYTES=110000

mkdir -p "$OUTPUT_DIR"

UDID="$("$SCRIPTS/simulator.sh")"
echo "Using $UDID"
xcrun simctl bootstatus "$UDID" -b
xcrun simctl status_bar "$UDID" override \
  --time "9:41" --batteryState charged --batteryLevel 100 --cellularBars 4 --wifiBars 3
xcrun simctl install "$UDID" "$APP_PATH"

xcrun simctl ui "$UDID" content_size large
current_size=large
while IFS='|' read -r raw_name raw_args raw_size; do
  name="$(echo "$raw_name" | xargs)"
  [[ -z "$name" || "$name" == \#* ]] && continue
  size="$(echo "${raw_size:-}" | xargs)"
  size="${size:-large}"
  read -r -a args <<< "$raw_args"

  # Every command to the simulator takes seconds on a busy machine.
  if [[ "$size" != "$current_size" ]]; then
    xcrun simctl ui "$UDID" content_size "$size"
    current_size="$size"
  fi
  xcrun simctl launch --terminate-running-process "$UDID" "$BUNDLE_ID" ${args[@]+"${args[@]}"} </dev/null
  picture="$OUTPUT_DIR/$name.png"
  for _ in 1 2 3 4 5; do
    sleep "${SCREENSHOT_SETTLE_SECONDS:-7}"
    xcrun simctl io "$UDID" screenshot "$picture" </dev/null 2>/dev/null
    bytes="$(stat -f %z "$picture")"
    echo "$(date +%T) $name $bytes bytes"
    # A smaller picture is the empty screen from before the app has drawn anything.
    if (( bytes > EMPTY_SCREEN_BYTES )); then break; fi
  done
done < "$SCENARIOS"

xcrun simctl ui "$UDID" content_size large
# The UI tests start next, and launching over a running app can fail.
xcrun simctl terminate "$UDID" "$BUNDLE_ID" || true
ls -la "$OUTPUT_DIR"
