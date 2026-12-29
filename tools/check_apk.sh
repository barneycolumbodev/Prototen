#!/bin/bash
# Compare what's in an APK with the project it was built from (tools/check_apk_data.gd):
# every value of every data/*.tres, and the player's R3 knife. The tests run on the
# project, so they can't see what an export loses.
# Usage: tools/check_apk.sh <file.apk>
set -uo pipefail
[ -s "${1:-}" ] || { echo "usage: tools/check_apk.sh <file.apk>" >&2; exit 2; }
APK="$(realpath "$1")"
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
GODOT="${GODOT:-godot}"
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT
export XDG_DATA_HOME="$TMP/user"
mkdir -p "$XDG_DATA_HOME"
unzip -q "$APK" 'assets/*' -d "$TMP/apk" || exit 1
timeout 60 "$GODOT" --headless --path "$ROOT" --script "$ROOT/tools/check_apk_data.gd" -- --write="$TMP/project.json" 2>&1 | grep "check_apk"
timeout 60 "$GODOT" --headless --path "$TMP/apk/assets" --script "$ROOT/tools/check_apk_data.gd" -- --check="$TMP/project.json" 2>&1 \
  | grep -E "check_apk|SCRIPT ERROR|Parse Error"
exit "${PIPESTATUS[0]}"
