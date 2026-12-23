"""Makes fonts/arrows.ttf: the direction arrows, which Godot's own font lacks. Without them the engine searches
the system's fonts for every line with an arrow, which takes 5 to 20 ms each time.

  pip install fonttools
  python tools/build_arrows.py fonts/arrows.ttf"""
import math, sys
from fontTools.fontBuilder import FontBuilder
from fontTools.pens.ttGlyphPen import TTGlyphPen

UP = [(-55, -300), (-55, 90), (-215, -70), (-290, 5), (0, 300), (290, 5), (215, -70), (55, 90), (55, -300)]
# up, then round to the left: for turning back sharply
HOOK = [(190, -300), (190, 185), (-70, 185), (-70, 310), (-300, 130), (-70, -50), (-70, 75), (80, 75), (80, -300)]


def glyph(points):
    pen = TTGlyphPen(None)
    area = sum(a[0] * b[1] - b[0] * a[1] for a, b in zip(points, points[1:] + points[:1]))
    points = points[::-1] if area > 0 else points          # outlines run clockwise in TrueType
    pts = [(round(x * 1.35 + 460), round(y * 1.35 + 360)) for x, y in points]
    pen.moveTo(pts[0])
    for p in pts[1:]: pen.lineTo(p)
    pen.closePath()
    return pen.glyph()


def turned(deg):
    c, s = math.cos(math.radians(deg)), math.sin(math.radians(deg))
    return [(x * c - y * s, x * s + y * c) for x, y in UP]


shapes = {"up": ("↑", turned(0)), "upleft": ("↖", turned(45)), "left": ("←", turned(90)), "right": ("→", turned(-90)),
          "upright": ("↗", turned(-45)), "backleft": ("↰", HOOK), "backright": ("↱", [(-x, y) for x, y in HOOK])}
fb = FontBuilder(1000, isTTF=True)
fb.setupGlyphOrder([".notdef"] + list(shapes))
fb.setupCharacterMap({ord(c): n for n, (c, _) in shapes.items()})
fb.setupGlyf({".notdef": TTGlyphPen(None).glyph(), **{n: glyph(p) for n, (_, p) in shapes.items()}})
fb.setupHorizontalMetrics({n: (920, fb.font["glyf"][n].xMin if n in shapes else 0) for n in [".notdef"] + list(shapes)})
fb.setupHorizontalHeader(ascent=900, descent=-200)
fb.setupNameTable({"familyName": "Cycling Arrows", "styleName": "Regular"})
fb.setupOS2(sTypoAscender=900, sTypoDescender=-200, usWinAscent=900, usWinDescent=200)
fb.setupPost()
fb.save(sys.argv[1])
