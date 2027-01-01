#!/bin/bash
# Every weapon on the same stage, in the phone's renderer, with the finish layer
# the game adds at runtime: three pictures a gun and one sheet to compare them.
# (src/levels/lookdev/gun_lineup.gd; the graphize skill)
#
# Usage: tools/gun_lineup.sh <out_dir> [name ...]
#   name   a folder in assets/weapons (default: every gun the player can hold)
#          or a path, e.g. assets/weapons/snatched/uzi_fp.gltf
#   VIEWS="side eye close"   which pictures (also: right)
#   HIDE=optic               leave parts out
#   WEAR=0.12                try another strength of the shared scratch layer
#   JOBS=3                   how many run at once (4 cores)
# The first run makes every shader (about a minute); they're kept in DATA (default /tmp/graft_lineup) for the next.
set -uo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
[ $# -ge 1 ] || { sed -n 2,14p "$0"; exit 2; }
mkdir -p "$1"; OUT="$(cd "$1" && pwd)"; shift
cd "$ROOT"
GODOT="${GODOT:-godot}"
LVP=/usr/share/vulkan/icd.d/lvp_icd.json
[ -f "$LVP" ] || { echo "No software Vulkan: apt-get update && apt-get install -y mesa-vulkan-drivers"; exit 1; }
export VK_ICD_FILENAMES="$LVP"
VIEWS="${VIEWS:-side eye close}"; JOBS="${JOBS:-3}"; DATA="${DATA:-/tmp/graft_lineup}"
[ $# -gt 0 ] || set -- $(grep -oE 'assets/weapons/[a-z0-9_]+/[a-z0-9_]+\.gltf' src/player/player.tscn | sort -u)
guns=()
for g in "$@"; do
  [[ "$g" == *.gltf ]] || g="assets/weapons/$g/$g.gltf"
  [ -f "$g" ] || { echo "no such gun: $g"; exit 1; }
  guns+=("res://$g")
done
[ "${#guns[@]}" -lt "$JOBS" ] && JOBS=${#guns[@]}

# One worker: runs the scene for the guns that still lack a picture. The software renderer sometimes
# stalls at the start, so a worker with nothing new for 25 s is stopped and started again (120 s while the
# Shaders autoload is still making them: it says nothing until it's done).
worker() {
  local j=$1 log="$OUT/lineup_$1.log" todo i g v n try run last idle most; shift
  for try in 1 2 3; do
    todo=""
    for g in "$@"; do
      n="$(basename "$g" .gltf)"
      for v in $VIEWS; do [ -f "$OUT/${n}_$v.png" ] || { todo+="$g,"; break; }; done
    done
    [ -z "$todo" ] && return 0
    XDG_DATA_HOME="$DATA/user_$j" timeout "${SHOT_TIMEOUT:-300}" xvfb-run -n $((90 + j * 10 + try)) -s "-screen 0 1280x720x24" \
      "$GODOT" --rendering-method mobile --rendering-driver vulkan --resolution 1280x720 --audio-driver Dummy \
      res://src/levels/lookdev/gun_lineup.tscn -- --out="$OUT" --guns="$todo" --views="${VIEWS// /,}" ${WEAR:+--wear=$WEAR} ${HIDE:+--hide=$HIDE} >"$log" 2>&1 &
    run=$!; last=-1; idle=0
    while kill -0 $run 2>/dev/null; do
      sleep 1
      if grep -qE "SCRIPT ERROR|Parse Error" "$log"; then
        grep -E "SCRIPT ERROR|Parse Error" "$log" | head -5; pkill -P "$run"; kill $run; return 1
      fi
      n=$(wc -c <"$log"); [ "$n" = "$last" ] && idle=$((idle + 1)) || idle=0; last=$n
      most=120; grep -q "^Shaders made" "$log" && most=25
      [ $idle -ge $most ] && { echo "worker $j stalled, starting it again"; pkill -f -- "--out=$OUT --guns=$todo"; sleep 1; break; }
    done
    wait $run 2>/dev/null
  done
}
for v in $VIEWS; do for g in "${guns[@]}"; do rm -f "$OUT/$(basename "$g" .gltf)_$v.png"; done; done
pids=()
for ((j = 0; j < JOBS; j++)); do
  part=()
  for ((i = j; i < ${#guns[@]}; i += JOBS)); do part+=("${guns[$i]}"); done
  worker $j "${part[@]}" &
  pids+=($!)
done
wait "${pids[@]}"
python3 -I "$ROOT/tools/gun_lineup_sheet.py" "$OUT" "$VIEWS" "${guns[@]}"
