#!/bin/bash
# The pictures on the loading screen (assets/ui/loading/): one view of each map
# from tools/views/loading.json, without the HUD. Retake them when a map's look
# changes. About two minutes a map with software Vulkan.
set -euo pipefail
cd "$(dirname "$0")/.."
work="${1:-$(mktemp -d)}"
SHOT_RES=1600x720 VIEWS="$PWD/tools/views/loading.json" tools/views.sh "$work"
mkdir -p assets/ui/loading
python3 -I - "$work" <<'PY'
import glob, os, sys
from PIL import Image
for path in glob.glob(os.path.join(sys.argv[1], "*_loading.png")):
    name = os.path.basename(path).split("_loading")[0]
    im = Image.open(path).convert("RGB").resize((1280, 576), Image.LANCZOS)
    im.save(f"assets/ui/loading/{name}.webp", quality=84, method=6)
    print(name, im.size, os.path.getsize(f"assets/ui/loading/{name}.webp") // 1024, "KB")
PY
