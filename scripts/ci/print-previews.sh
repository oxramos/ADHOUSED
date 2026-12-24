#!/bin/bash
# Prints half-size JPEG copies of the screenshots to the log as base64, each between BEGIN and END markers.
#
#   scripts/ci/print-previews.sh <screenshot folder>
set -euo pipefail

SOURCE_DIR="${1:?screenshot folder}"
WORK_DIR="$(mktemp -d)"
trap 'rm -rf "$WORK_DIR"' EXIT

shopt -s nullglob
for image in "$SOURCE_DIR"/*.png; do
  name="$(basename "$image" .png)"
  sips -Z 1311 -s format jpeg -s formatOptions 62 "$image" --out "$WORK_DIR/$name.jpg" >/dev/null
  echo "BEGIN-PREVIEW $name"
  base64 -b 4000 -i "$WORK_DIR/$name.jpg"
  echo "END-PREVIEW $name"
done
