#!/bin/bash
# Prints what the app, its widgets and the system wrote about the app's buttons while the UI tests ran, and why the app
# crashed if it did.
#
#   scripts/ci/print-simulator-log.sh <simulator identifier> <path to ADHOUSED.app>
set -euo pipefail

UDID="${1:?simulator identifier}"
APP_PATH="${2:?path to the built .app}"

echo "== Actions the system can find"
for bundle in "$APP_PATH" "$APP_PATH"/PlugIns/*.appex; do
  echo "$(basename "$bundle"): $(grep -oE '"[A-Za-z]+Intent"' "$bundle/Metadata.appintents/extract.actionsdata" | sort -u | tr '\n' ' ' || true)"
done

echo "== Crashes"
find ~/Library/Logs/DiagnosticReports -name 'ADHOUSED*.ips' -mmin -90 -print -exec head -c 6000 {} \; || true

echo "== Log"
xcrun simctl spawn "$UDID" log show --last 20m --info --style compact --predicate '
  (process BEGINSWITH "ADHOUSED" AND (subsystem == "ADHOUSED" OR subsystem CONTAINS "appintents" OR messageType >= error))
  OR eventMessage CONTAINS "CompleteTaskIntent"
' | cut -c1-500 | tail -400 || true
