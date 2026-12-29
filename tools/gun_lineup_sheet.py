"""Puts tools/gun_lineup.sh's pictures on sheets, six guns each: python3 gun_lineup_sheet.py <dir> "<views>" <gun> ..."""
import os
import sys

from PIL import Image, ImageDraw, ImageFont

out, views, guns = sys.argv[1], sys.argv[2].split(), [os.path.basename(g)[:-5] for g in sys.argv[3:]]
W, H, ROWS = 640, 360, 6
font = ImageFont.load_default(22)
missing = 0
for page in range(0, len(guns), ROWS):
    names = guns[page:page + ROWS]
    sheet = Image.new("RGB", (W * len(views), H * len(names)))
    for r, name in enumerate(names):
        for c, view in enumerate(views):
            path = os.path.join(out, f"{name}_{view}.png")
            if not os.path.exists(path):
                print("missing:", path)
                missing += 1
                continue
            sheet.paste(Image.open(path).convert("RGB").resize((W, H), Image.LANCZOS), (c * W, r * H))
        ImageDraw.Draw(sheet).text((10, r * H + 8), name, fill=(255, 255, 255), font=font)
    path = os.path.join(out, f"sheet_{page // ROWS + 1}.jpg")
    sheet.save(path, quality=90)
    print(path)
sys.exit(1 if missing else 0)
