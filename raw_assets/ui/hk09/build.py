"""Original straight-stroke lettering for the HK-09 scanner. Run from repo root
with Python 3 and fontTools. One cell for ASCII, two for the IR annunciator.
"""
from math import hypot
from pathlib import Path

from fontTools.fontBuilder import FontBuilder
from fontTools.pens.ttGlyphPen import TTGlyphPen

# A stroke is a series of xy pairs, read from the upper left. Chamfer the
# corners, leave the counters open and slash zero to distinguish it from O.
STROKES = {
    " ": "", "/": "0740", "-": "0444", "+": "0444 2127", ".": "2727",
    "0": "103041463717060110 0542",
    "1": "022027 0747", "2": "011030414334050747", "3": "003041423313 3344463707",
    "4": "3730 30040444", "5": "4000033344463707", "6": "40100106173746443303",
    "7": "00404117", "8": "103041423313020110 1304061737464433",
    "9": "07374641301001031444",
    "A": "070110304147 0444", "B": "07003041423303 3344463707", "C": "401001061747",
    "D": "07003041463707", "E": "40000747 0333", "F": "400007 0333",
    "G": "401001061737464424", "H": "0007 0343 4047", "I": "0040 2027 0747",
    "J": "104046371706", "K": "0007 0540 2347", "L": "000747", "M": "0700244047",
    "N": "07004740", "O": "103041463717060110", "P": "07003041433404",
    "Q": "103041463717060110 2547", "R": "07003041433404 2447", "S": "40100102133445463707",
    "T": "0040 2027", "U": "000617374640", "V": "0004274440",
    "W": "0007244740", "X": "0047 4007", "Y": "002440 2427", "Z": "00400747",
    "%": "0740 0010110100 3646473736",
}
# 红外 (infrared). Each pair is now in hexadecimal, on a double grid.
STROKES["红"] = "300444 520858 0c5a 72e2 a2ac 6cec"
STROKES["外"] = "3006 237365390d 1548 909d 94e8"


def glyph(paths, double):
    pen = TTGlyphPen(None)
    scale, ox, radius = (64, 152, 39) if double else (100, 100, 55)
    for path in paths.split():
        assert len(path) % 2 == 0, path
        points = [(ox + int(x, 16) * scale, 750 - int(y, 16) * scale)
                  for x, y in zip(path[::2], path[1::2])]
        for (x, y), (a, b) in zip(points, points[1:]):
            dx, dy = a - x, b - y
            length = hypot(dx, dy)
            u, v = (dx / length, dy / length) if length else (1, 0)
            cap = 16 if u and v else radius
            for i, (end, side) in enumerate(((-cap, radius), (length + cap, radius),
                                              (length + cap, -radius), (-cap, -radius))):
                point = (round(x + u * end - v * side), round(y + v * end + u * side))
                (pen.lineTo if i else pen.moveTo)(point)
            pen.closePath()
    return pen.glyph()


def build():
    fb = FontBuilder(1000, isTTF=True)
    chars = {ord(ch): f"uni{ord(ch):04X}" for ch in STROKES}
    fb.setupGlyphOrder([".notdef", *chars.values()])
    fb.setupCharacterMap(chars)
    outlines = {".notdef": glyph("", False)}
    metrics = {".notdef": (600, 0)}
    for code, name in chars.items():
        shape = glyph(STROKES[chr(code)], code > 127)
        outlines[name] = shape
        metrics[name] = (1200 if code > 127 else 600,
                         min(p[0] for p in shape.coordinates) if shape.numberOfContours else 0)
    fb.setupGlyf(outlines)
    fb.setupHorizontalMetrics(metrics)
    fb.setupHorizontalHeader(ascent=870, descent=-130)
    fb.setupOS2(sTypoAscender=870, sTypoDescender=-130, usWinAscent=870, usWinDescent=130)
    fb.setupNameTable({"familyName": "HK-09", "styleName": "Regular",
                       "fullName": "HK-09 Scanner", "psName": "HK09-Scanner"})
    fb.setupPost()
    fb.font.recalcTimestamp = False
    fb.font["head"].created = fb.font["head"].modified = 3800000000
    fb.save(Path("assets/ui/hk09/scanner.ttf"))


if __name__ == "__main__":
    build()
