#!/bin/bash
# Collects the shaders that code makes (Shader.new(), StandardMaterial3D.new()
# and the like) into data/shaders/made.tres, so the APK ships them compiled.
# Run it when a new one is added: it runs the whole suite in four parts.
set -uo pipefail
cd "$(dirname "$0")/../.."
work="$(mktemp -d)"
STEPS=import tools/check.sh >/dev/null || exit 1
for i in 1 2 3 4; do
  GRAFT_HARVEST="$work/part$i.tres" STEPS=tests SHARD=$i/4 LOG_DIR="$work/log$i" \
    tools/check.sh -gpre_run_script=res://tools/shaders/harvest_hook.gd > "$work/out$i.txt" 2>&1 &
done
wait
GRAFT_HARVEST="$work/part5.tres" "${GODOT:-godot}" --headless -s tools/shaders/files.gd | tail -1
tail -qn 3 "$work"/out*.txt
"${GODOT:-godot}" --headless -s tools/shaders/merge.gd -- "$work"/part*.tres
status=$?
rm -rf "$work"
exit $status
