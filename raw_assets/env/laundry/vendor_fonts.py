"""Vendor the hand-lettering fonts for the laundry's signs (only the chunks its characters need).

Run once with the unpacked Fontsource packages (npm, SIL OFL 1.1 except Permanent Marker: Apache 2.0):
    python vendor_fonts.py <yuji-boku> <lxgw-wenkai-tc> <permanent-marker> <saira-stencil-one>
Add characters to signtext.txt and run it again. Text is drawn into textures; no font file ships.
"""
import glob
import os
import shutil
import sys

from fontTools.ttLib import TTFont

HERE = os.path.dirname(os.path.abspath(__file__))
FONTS = os.path.join(HERE, "..", "fonts")
text = open(os.path.join(HERE, "signtext.txt"), encoding="utf-8").read()
han = {ord(c) for c in text if not c.isspace()}
latin = set(range(33, 127))
for pkg, family, weight, need in ((sys.argv[1], "brush", "400", han | latin), (sys.argv[2], "hand", "700", han | latin),
                                  (sys.argv[3], "marker", "400", latin), (sys.argv[4], "stencil", "400", latin)):
    out = os.path.join(FONTS, family)
    os.makedirs(out, exist_ok=True)
    need = set(need)
    for f in sorted(glob.glob(os.path.join(pkg, "files", "*-%s-normal*.woff2" % weight))):
        if cmap := set(TTFont(f).getBestCmap()) & need:
            shutil.copy(f, out)
            need -= cmap
    shutil.copy(os.path.join(pkg, "LICENSE"), os.path.join(out, "LICENSE.txt"))
    print(family, "missing:", "".join(chr(c) for c in sorted(need)) or "none", len(os.listdir(out)), "files")
