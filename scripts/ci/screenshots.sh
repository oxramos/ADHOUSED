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
DEVICE_NAME="${SCREENSHOT_DEVICE:-iPhone 18 Pro}"
BUNDLE_ID="com.oxramos.adhoused"
SCENARIOS="$(cd "$(dirname "$0")" && pwd)/screenshot-scenarios.txt"

mkdir -p "$OUTPUT_DIR"

UDID="$(xcrun simctl list devices available -j | /usr/bin/python3 -c '
import json, sys
name = sys.argv[1]
runtimes = json.load(sys.stdin)["devices"]
for runtime in sorted(runtimes, reverse=True):
    for device in runtimes[runtime]:
        if device["name"] == name:
            print(device["udid"])
            sys.exit(0)
sys.exit("No available simulator named " + name)
' "$DEVICE_NAME")"

echo "Using $DEVICE_NAME ($UDID)"
xcrun simctl boot "$UDID" 2>/dev/null || true
xcrun simctl bootstatus "$UDID" -b
xcrun simctl status_bar "$UDID" override \
  --time "9:41" --batteryState charged --batteryLevel 100 --cellularBars 4 --wifiBars 3
xcrun simctl install "$UDID" "$APP_PATH"

while IFS='|' read -r raw_name raw_args raw_size; do
  name="$(echo "$raw_name" | xargs)"
  [[ -z "$name" || "$name" == \#* ]] && continue
  size="$(echo "${raw_size:-}" | xargs)"
  read -r -a args <<< "$raw_args"

  xcrun simctl ui "$UDID" content_size "${size:-large}"
  xcrun simctl terminate "$UDID" "$BUNDLE_ID" 2>/dev/null || true
  xcrun simctl launch "$UDID" "$BUNDLE_ID" ${args[@]+"${args[@]}"} </dev/null
  sleep "${SCREENSHOT_SETTLE_SECONDS:-4}"
  xcrun simctl io "$UDID" screenshot "$OUTPUT_DIR/$name.png" </dev/null
done < "$SCENARIOS"

xcrun simctl shutdown "$UDID" || true
ls -la "$OUTPUT_DIR"
