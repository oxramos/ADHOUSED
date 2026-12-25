#!/bin/bash
# Starts the simulator used for screenshots and UI tests, and prints its identifier.
#
#   scripts/ci/simulator.sh
#
# SCREENSHOT_DEVICE picks the simulator (default: iPhone 18 Pro).
set -euo pipefail

DEVICE_NAME="${SCREENSHOT_DEVICE:-iPhone 18 Pro}"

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

# Booting a simulator that is already up fails, which is fine.
xcrun simctl boot "$UDID" 2>/dev/null || true
echo "$UDID"
