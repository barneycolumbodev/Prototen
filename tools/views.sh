#!/bin/bash
# The 48 fixed views (docs/polish-plan.md A5): 6 maps x 8, tools/views/views.json.
# Captures them with software Vulkan by default and measures contrast, edge detail and the
# darkest and brightest 1 % (tools/views/measure.py).
#
# Usage: tools/views.sh <out_dir> [before_dir]
#   before_dir  an earlier out_dir: prints the change and writes sheet.jpg
#
# Environment:
#   MAPS="chinatown hotel jungle island freighter laundry"   only these maps
#   ONLY="pillars,marble"           only these views
#   VIEWS=<json>                    another set of views
#   METHOD=gl_compatibility         check the optional OpenGL renderer
#   MAPS=chinatown VIEWS="$PWD/tools/views/combat.json"   weapons, HUD and fire
#   ARGS="--glow"                   more arguments for the game
#   SET="picture=1 anti_aliasing=0" Settings values for this capture only
#   PROJECT=<dir>                   another checkout (it needs fixed_views.gd)
#   VIEW_TIMEOUT=900                seconds per map
set -uo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
[ $# -ge 1 ] || { sed -n 2,19p "$0"; exit 2; }
mkdir -p "$1"
OUT="$(cd "$1" && pwd)"
BEFORE="${2:-}"
[ -n "$BEFORE" ] && BEFORE="$(cd "$BEFORE" && pwd)"
VIEWS="${VIEWS:-$ROOT/tools/views/views.json}"
GODOT="${GODOT:-godot}"
LVP=/usr/share/vulkan/icd.d/lvp_icd.json
[ -f "$LVP" ] && export VK_ICD_FILENAMES="$LVP"
METHOD="${METHOD:-mobile}"
driver=vulkan
if [ "$METHOD" = gl_compatibility ]; then
  driver=opengl3
  export LIBGL_ALWAYS_SOFTWARE=1
fi
RES="${SHOT_RES:-1280x720}"
cd "${PROJECT:-$ROOT}"
extra=()
[ -n "${ONLY:-}" ] && extra+=("--capture-only=$ONLY")
for s in ${SET:-}; do extra+=("--set=$s"); done
bad=0
for map in ${MAPS:-chinatown hotel jungle island freighter laundry}; do
  log="$OUT/$map.log"
  timeout -k 10 "${VIEW_TIMEOUT:-900}" xvfb-run -a -s "-screen 0 ${RES}x24" \
    env GRAFT_FIXED_FPS=30 "$GODOT" --rendering-method "$METHOD" --rendering-driver "$driver" --resolution "$RES" \
    --audio-driver Dummy --fixed-fps 30 "res://src/levels/$map/$map.tscn" -- \
    --capture-dir="$OUT" --capture-views="$VIEWS" "${extra[@]}" ${ARGS:-} >"$log" 2>&1 &
  pid=$!
  # A script that doesn't parse would sit there until the timeout.
  while kill -0 $pid 2>/dev/null; do
    if grep -q "SCRIPT ERROR: Parse Error" "$log" 2>/dev/null; then
      pkill -P "$(pgrep -P $pid | head -1)" 2>/dev/null
      break
    fi
    sleep 1
  done
  wait $pid 2>/dev/null
  grep -E "capture: [0-9]+ views|SCRIPT ERROR|SHADER ERROR" "$log" | sort | uniq -c | head -12
  if ! grep -qE "capture: [0-9]+ views" "$log" || grep -qE 'SCRIPT ERROR|SHADER ERROR' "$log"; then
    echo "views: $map failed, see $log"
    bad=1
  fi
done
python3 "$ROOT/tools/views/measure.py" "$OUT" ${BEFORE:+--before "$BEFORE" --sheet "$OUT/sheet.jpg"} || bad=1
exit $bad
