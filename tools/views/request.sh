#!/bin/bash
# What the Views workflow (.github/workflows/views.yml) runs next, with $OUT to
# write to. Change it and push: the pictures and logs come back on the branch
# `ci-views`.
set -uo pipefail
export LOG_DIR="$OUT"
GODOT="${GODOT:-godot}"

echo "== scripts"
STEPS=validate tools/check.sh
grep -B1 -A3 -E "SCRIPT ERROR|Parse Error|SHADER ERROR" "$OUT/validate.log" | head -150

echo "== tests"
STEPS=tests TEST_TIMEOUT=600 tools/check.sh -gconfig= -gdir= -gtest=res://tests/scene/test_island.gd

echo "== views"
python3 - "$OUT/all.json" <<'PY'
import json, sys
lay = json.load(open("assets/levels/island/layout.json"))
god = lambda q: [q[0], q[2], -q[1]]
views = [{"name": m["name"], "eye": god(m["p"]), "target": god(m["target"]), "fov": 70} for m in lay["markers"] if m["kind"] == "camera"]
views += [{"name": "drive_men", "player": True, "line_up": True, "eye": [-26.6, 3.3, -24.4], "yaw": -168},
          {"name": "hall_door", "player": True, "eye": [-12.6, 4.05, -13.0], "yaw": 90},
          {"name": "terrace_men", "player": True, "line_up": True, "eye": [-13.0, 3.1, 7.6], "yaw": -90}]
json.dump({"island": views}, open(sys.argv[1], "w"))
PY
VIEWS="$OUT/all.json" MAPS=island VIEW_TIMEOUT=1200 tools/views.sh "$OUT/views" | tail -60

echo "== a door"
LVP=/usr/share/vulkan/icd.d/lvp_icd.json
[ -f "$LVP" ] && export VK_ICD_FILENAMES="$LVP"
mkdir -p "$OUT/breach"
timeout 600 xvfb-run -a -s "-screen 0 1280x720x24" "$GODOT" --rendering-method mobile --rendering-driver vulkan \
  --resolution 1280x720 --audio-driver Dummy --fixed-fps 60 res://src/levels/island/island.tscn -- \
  --capture-dir="$OUT/breach" --capture-only=active --nospawn --demo=breach > "$OUT/breach.log" 2>&1
grep -E "ERROR|capture" "$OUT/breach.log" | sort | uniq -c | head -20
