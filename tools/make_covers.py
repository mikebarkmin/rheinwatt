"""Draws the record covers: python3 tools/make_covers.py [genre ...]   (needs numpy, scipy, pycairo, Pillow and fontTools)
Writes music/covers/GENRE.webp, a sheet of 4 x 4 covers of 320 pixels in the order of SONGS in tools/songs_GENRE.py.

A song says what is on its cover with `art`, one of the names in MOTIFS; everything else follows from its name, its artist and its place in the
list, so the same songs always give the same covers. The motifs are drawn once, with roles for colours, and each genre has its own way to print
them: rock is screen printed, techno is Swiss, synthwave glows, drum and bass is sprayed on concrete, funk is the seventies.
The lettering uses fonts under the SIL Open Font License: Fira Sans, Noto Sans and Noto Serif Display, Montserrat, Josefin Sans, Monaspace."""
import importlib, math, multiprocessing, os, random, re, subprocess, sys, zlib
from functools import lru_cache
from pathlib import Path
import cairo
import numpy as np
from fontTools.pens.recordingPen import DecomposingRecordingPen
from fontTools.ttLib import TTFont
from PIL import Image
from scipy import ndimage

ROOT = Path(__file__).resolve().parent.parent
SIZE, N = 320, 960                 # of a cover, and how large it is drawn
TAU = math.tau


# ---- drawing: a small pen around cairo; the space of a cover is 0 ... 100, of a motif -1 ... 1 ----

def rgb(text, a=1.0): return (*(int(text[i:i + 2], 16) / 255 for i in (0, 2, 4)), a)
def mix(a, b, k): return tuple(x + (y - x) * k for x, y in zip(a, b))


class Pen:
    """ink: role -> colour. A motif has the roles a (body), b (its shaded side), c (light parts), k (lines and dark parts)."""
    def __init__(self, ink, size=N, clear=None):
        self.s = cairo.ImageSurface(cairo.FORMAT_ARGB32, size, size); self.x = cairo.Context(self.s); self.x.scale(size / 100, size / 100); self.ink = dict(ink)
        self.x.set_line_join(cairo.LINE_JOIN_ROUND); self.x.set_line_cap(cairo.LINE_CAP_ROUND)
        if clear is not None: self.colour(clear); self.x.paint()

    def colour(self, role):
        c = self.ink.get(role, role) if isinstance(role, str) else role
        if isinstance(c, cairo.Pattern): self.x.set_source(c)
        elif c is None: self.x.set_source_rgba(0, 0, 0, 0)
        else: self.x.set_source_rgba(*c)

    def _do(self, fill, line, width):
        if fill is not None: self.colour(fill); (self.x.fill_preserve if line is not None else self.x.fill)()
        if line is not None: self.x.set_line_width(width); self.colour(line); self.x.stroke()
        self.x.new_path()

    def poly(self, pts, fill=None, line=None, width=.03, close=True):
        self.x.new_path(); self.x.move_to(*pts[0])
        for p in pts[1:]: self.x.line_to(*p) if len(p) == 2 else self.x.curve_to(*p)
        if close: self.x.close_path()
        self._do(fill, line, width)

    def circle(self, x, y, r, fill=None, line=None, width=.03, a=0.0, b=TAU, pie=False):
        self.x.new_path()
        if pie: self.x.move_to(x, y)
        self.x.arc(x, y, r, a, b)
        if pie or b - a >= TAU: self.x.close_path()
        self._do(fill, line, width)

    def oval(self, x, y, rx, ry, fill=None, line=None, width=.03, turn=0.0):
        self.x.new_path(); self.x.save(); self.x.translate(x, y); self.x.rotate(turn); self.x.scale(rx, ry); self.x.arc(0, 0, 1, 0, TAU); self.x.restore(); self._do(fill, line, width)

    def rect(self, x, y, w, h, fill=None, line=None, width=.03, r=0.0):
        self.x.new_path()
        if r: r = min(r, w / 2, h / 2); [self.x.arc(cx, cy, r, a, a + TAU / 4) for cx, cy, a in ((x + w - r, y + r, -TAU / 4), (x + w - r, y + h - r, 0), (x + r, y + h - r, TAU / 4), (x + r, y + r, TAU / 2))]; self.x.close_path()
        else: self.x.rectangle(x, y, w, h)
        self._do(fill, line, width)

    def line(self, *pts, role="k", width=.03): self.poly(pts, None, role, width, False)

    def limb(self, x0, y0, w0, x1, y1, w1, role):
        """A stroke that is thicker at one end."""
        a = math.atan2(y1 - y0, x1 - x0); self.x.new_path(); self.x.arc(x0, y0, w0 / 2, a + TAU / 4, a - TAU / 4 + TAU); self.x.arc(x1, y1, w1 / 2, a - TAU / 4, a + TAU / 4); self.x.close_path(); self._do(role, None, 0)

    def at(self, x, y, size, turn=0.0, flip=False): return _At(self, x, y, size, turn, flip)

    def clip(self, draw):
        """with pen.clip(lambda: path): ..."""
        return _Clip(self, draw)

    def pixels(self):
        """-> premultiplied floats, rgba"""
        self.s.flush(); b = np.frombuffer(self.s.get_data(), np.uint8).reshape(self.s.get_height(), self.s.get_width(), 4).astype(np.float32) / 255
        return b[..., (2, 1, 0, 3)].copy()


class _At:
    def __init__(self, p, x, y, size, turn, flip): self.p, self.v = p, (x, y, size, turn, flip)
    def __enter__(self):
        x, y, size, turn, flip = self.v; self.p.x.save(); self.p.x.translate(x, y); self.p.x.rotate(turn); self.p.x.scale(-size if flip else size, size); return self.p
    def __exit__(self, *_): self.p.x.restore()


class _Clip:
    def __init__(self, p, draw): self.p, self.draw = p, draw
    def __enter__(self): self.p.x.save(); self.p.x.new_path(); self.draw(self.p.x); self.p.x.clip()
    def __exit__(self, *_): self.p.x.restore()


# ---- lettering ----

FONTS = {   # name: (family, style for fc-match, weight of a variable font)
    "press": ("Fira Sans Compressed", "Heavy", 0), "press italic": ("Fira Sans Compressed", "Heavy Italic", 0), "narrow": ("Fira Sans Condensed", "Heavy", 0), "narrow italic": ("Fira Sans Condensed", "Heavy Italic", 0),
    "fira": ("Fira Sans", "Heavy", 0), "medium": ("Fira Sans Condensed", "Medium", 0), "tall": ("Noto Sans", "ExtraCondensed Black", 0),
    "wide": ("Montserrat", "Black", 900), "wide bold": ("Montserrat", "Black", 700), "wide italic": ("Montserrat", "Black Italic", 900), "round": ("Josefin Sans", "Bold", 700), "thin": ("Josefin Sans", "Light", 300),
    "serif": ("Noto Serif Display", "Black", 0), "serif italic": ("Noto Serif Display", "Black Italic", 0), "machine": ("Monaspace Krypton", "ExtraBold", 0), "hand": ("Monaspace Radon", "ExtraBold Italic", 0)}


@lru_cache(None)
def font(name):
    family, style, weight = FONTS[name]; path = subprocess.run(["fc-match", "-f", "%{file}", f"{family}:style={style}"], capture_output=True, text=True).stdout
    f = TTFont(path); glyphs = f.getGlyphSet(location={"wght": weight} if weight and "fvar" in f else None); hm = f["OS/2"]
    return glyphs, f.getBestCmap(), f["head"].unitsPerEm, getattr(hm, "sCapHeight", 700) or 700, _kerning(f)


def _kerning(f):
    """Pairs of glyphs that move together or apart, from the GPOS table."""
    if "GPOS" not in f: return lambda a, b: 0
    subs = []
    t = f["GPOS"].table; want = {i for r in t.FeatureList.FeatureRecord if r.FeatureTag == "kern" for i in r.Feature.LookupListIndex}
    for i in sorted(want):
        for st in t.LookupList.Lookup[i].SubTable:
            st = getattr(st, "ExtSubTable", st)
            if st.LookupType == 2: subs.append((set(st.Coverage.glyphs), st))
    @lru_cache(None)
    def pair(a, b):
        for cover, st in subs:
            if a not in cover: continue
            if st.Format == 1:
                for r in st.PairSet[st.Coverage.glyphs.index(a)].PairValueRecord:
                    if r.SecondGlyph == b: return getattr(r.Value1, "XAdvance", 0) or 0 if r.Value1 else 0
            else:
                v = st.Class1Record[st.ClassDef1.classDefs.get(a, 0)].Class2Record[st.ClassDef2.classDefs.get(b, 0)].Value1; v = getattr(v, "XAdvance", 0) or 0 if v else 0
                if v: return v
        return 0
    return pair


def outline(text, name, track=0.0):
    """-> (curves in units of the height of a capital letter, baseline at 0, up is negative; width)"""
    glyphs, cmap, em, cap, kern = font(name); out, x, before = [], 0.0, None; track *= cap
    for ch in text:
        g = cmap.get(ord(ch), cmap.get(ord("?"))); x += kern(before, g) if before else 0; pen = DecomposingRecordingPen(glyphs); glyphs[g].draw(pen); q = lambda p: ((p[0] + x) / cap, -p[1] / cap); here = None
        for op, args in pen.value:
            if op == "moveTo": here = q(args[0]); out.append(("M", here))
            elif op == "lineTo": p = q(args[0]); out.append(("L", p)); here = p
            elif op == "curveTo": out.append(("C", *map(q, args))); here = q(args[-1])
            elif op == "qCurveTo":
                pts = [q(a) for a in args]
                for i, c in enumerate(pts[:-1]):
                    e = pts[-1] if i == len(pts) - 2 else ((c[0] + pts[i + 1][0]) / 2, (c[1] + pts[i + 1][1]) / 2)
                    out.append(("C", tuple(h + (k - h) * 2 / 3 for h, k in zip(here, c)), tuple(h + (k - h) * 2 / 3 for h, k in zip(e, c)), e)); here = e
            else: out.append(("Z",))
        x += glyphs[g].width + track; before = g
    return out, (x - track) / cap


def lines_of(text, most):
    """Breaks a title into as many lines as look best, at most `most`."""
    words = text.replace("-", "-\0").split(" ") if "-" not in text else re.split(r" |(?<=-)", text); best = [text]
    if most > 1 and len(words) > 1:
        options = [[" ".join(words[:i]), " ".join(words[i:])] for i in range(1, len(words))]
        if most > 2 and len(words) > 2: options += [[" ".join(words[:i]), " ".join(words[i:j]), " ".join(words[j:])] for i in range(1, len(words)) for j in range(i + 1, len(words))]
        best = min(options, key=lambda o: max(map(len, o)) + 2 * len(o) * (len(text) < 12))
    return best


def letter(pen, text, name, x, y, w, h, align=0.0, top=0.0, track=0.0, most=1, gap=.28, warp=None, even=False, upper=False):
    """Fits the text into the box and leaves its path in pen (then fill or stroke it). align 0 left, .5 middle, 1 right; top likewise.
    even: every line as wide as the box. Gives back the box it takes."""
    text = text.upper() if upper else text; low = .22 if any(c in "gjpqyQ,ç" for c in text) else 0.0; up = .28 if any(c in "ÄÖÜÉÈ" for c in text) else 0.0
    def fit(rows): drawn = [outline(r, name, track) for r in rows]; return min(w / max(b for _, b in drawn), h / (len(rows) * (1 + gap) - gap + low + up)), rows, drawn
    k, rows, drawn = max((fit(lines_of(text, n)) for n in range(1, most + 1)), key=lambda f: f[0] * (1.12 if len(f[1]) == 1 else 1))
    if even: sizes = [w / b for _, b in drawn]; k = min(1, h / (sum(sizes) * (1 + gap) - gap * sizes[-1])); sizes = [s * k for s in sizes]
    else: sizes = [k] * len(rows)
    pen.rows = len(rows)
    high = sum(sizes) + gap * sum(sizes[:-1]); room = h - high - (low + up) * sizes[-1] * (not even); at = y + room * top + up * sizes[0] * (not even); pen.x.new_path(); left, right = 1e9, -1e9; first = at
    f = warp or (lambda px, py: (px, py))
    for (curves, wide), s in zip(drawn, sizes):
        at += s; ox = x + (w - wide * s) * align; left, right = min(left, ox), max(right, ox + wide * s); here = None
        for op, *pts in curves:
            q = [(ox + px * s, at + py * s) for px, py in pts]
            if op == "M": pen.x.move_to(*f(*q[0])); here = q[0]
            elif op == "L":
                for i in range(1, 7 if warp else 2): t = i / 6 if warp else 1; pen.x.line_to(*f(here[0] + (q[0][0] - here[0]) * t, here[1] + (q[0][1] - here[1]) * t))
                here = q[0]
            elif op == "C":
                if warp:
                    for i in range(1, 9): t = i / 8; u = 1 - t; pen.x.line_to(*f(*(u ** 3 * a + 3 * u * u * t * b + 3 * u * t * t * c + t ** 3 * d for a, b, c, d in zip(here, *q))))
                else: pen.x.curve_to(*q[0], *q[1], *q[2])
                here = q[2]
            else: pen.x.close_path()
        at += s * gap
    return left, first, right - left, high


def ink(pen, role, line=None, width=1.0, keep=False):
    """Fills what letter() has left, on top of its outline."""
    if line is not None: pen.x.set_line_width(width); pen.colour(line); pen.x.stroke_preserve()
    if role is not None: pen.colour(role); pen.x.fill_preserve()
    if not keep: pen.x.new_path()


# ---- motifs, in a square of -1 ... 1 ----

def star_points(x, y, r, inner, n=5, turn=-TAU / 4): return [(x + math.cos(turn + i * TAU / 2 / n) * (r if i % 2 == 0 else inner), y + math.sin(turn + i * TAU / 2 / n) * (r if i % 2 == 0 else inner)) for i in range(2 * n)]


def rheinturm(p, r):
    p.poly([(-.12, 1), (-.055, -.32), (.055, -.32), (.12, 1)], "a"); p.poly([(.022, -.32), (.055, -.32), (.12, 1), (.045, 1)], "b")
    for i in range(9): p.rect(-.035, -.14 + i * .105, .045, .055, "c")
    p.poly([(-.04, -.26), (-.36, -.50), (-.38, -.60), (.38, -.60), (.36, -.50), (.04, -.26)], "a"); p.poly([(.01, -.26), (.12, -.50), (.12, -.60), (.38, -.60), (.36, -.50), (.04, -.26)], "b")
    p.rect(-.37, -.585, .74, .07, "c"); p.rect(-.42, -.655, .84, .06, "a"); p.poly([(-.24, -.645), (-.20, -.76), (.20, -.76), (.24, -.645)], "a"); p.poly([(.08, -.645), (.07, -.76), (.20, -.76), (.24, -.645)], "b")
    p.rect(-.20, -.725, .40, .03, "c"); p.poly([(-.07, -.76), (-.035, -.86), (.035, -.86), (.07, -.76)], "a"); p.rect(-.026, -1.12, .052, .30, "a")


def bridge(p, r):
    two = r.random() < .4; deck = lambda x: .42 - .05 * (1 - (x / 1.2) ** 2)
    for i in range(4): y = .66 + i * .10; p.line((-1.1 + .1 * i, y), (-.2 + .2 * (i % 2), y), role="b", width=.035); p.line((.15 - .2 * (i % 2), y), (1.1 - .15 * i, y), role="b", width=.035)
    for x0, high in (((-.52, -.62), (.52, -.62)) if two else ((-.22, -.98),)):
        reach = .50 if two else .95
        for i in range(1, 8):
            for side in (-1, 1): e = x0 + side * reach * i / 7; p.line((x0, high + .05 + .045 * (7 - i)), (e, deck(e)), role="k", width=.017)
        p.poly([(x0 - .035, high), (x0 + .035, high), (x0 + .075, .62), (x0 - .075, .62)], "a"); p.poly([(x0 + .005, high), (x0 + .035, high), (x0 + .075, .62), (x0 + .01, .62)], "b")
    top = [(x / 10, deck(x / 10)) for x in range(-12, 13)]; p.poly(top + [(x, y + .075) for x, y in reversed(top)], "a"); p.line(*[(x, y + .055) for x, y in top], role="c", width=.018)


def river(p, r):
    """A bend of the Rhine between its meadows, seen as through a round window."""
    p.circle(0, 0, .98, "c")
    with p.clip(lambda c: c.arc(0, 0, .98, 0, TAU)):
        p.circle(.34, -.40, .26, "a"); p.poly([(-1, -.20), (-.62, -.40, -.30, -.36, 0, -.22), (.36, -.38, .70, -.34, 1, -.18), (1, 1), (-1, 1)], "b")
        p.poly([(.02, -.20), (.20, -.20), (.52, -.10, .10, -.02, -.02, .06), (-.24, .22, .95, .26, .80, 1.0), (-.80, 1.0), (-.66, .50, -.80, .26, -.40, .06), (-.18, -.06, .16, -.10, .02, -.20)], "a")
        for x, y, w in ((-.26, .16, .26), (-.16, .34, .42), (-.46, .50, .40), (.02, .66, .44), (-.46, .82, .50)): p.line((x, y), (x + w * .33, y - .04, x + w * .66, y + .04, x + w, y), role="c", width=.035)
        for x, y, h in ((-.80, .10, .24), (-.62, .02, .18), (.62, .06, .20), (.80, .14, .26)): p.rect(x - .02, y, .04, h * .8, "k"); p.oval(x, y - h * .25, h * .34, h * .62, "k")


def sun(p, r):
    n = r.choice((12, 16)); long = r.random() < .5
    for i in range(n): a = i * TAU / n; w = .075; o = .98 if not long or i % 2 == 0 else .78; p.poly([(math.cos(a - w) * .62, math.sin(a - w) * .62), (math.cos(a) * o, math.sin(a) * o), (math.cos(a + w) * .62, math.sin(a + w) * .62)], "a")
    p.circle(0, 0, .52, "a"); p.x.save(); p.circle(0, 0, .52); p.x.new_path(); p.x.arc(0, 0, .52, 0, TAU); p.x.clip(); p.x.set_fill_rule(cairo.FILL_RULE_EVEN_ODD); p.x.rectangle(-2, -2, 4, 4); p.x.new_sub_path(); p.x.arc(-.11, -.09, .50, 0, TAU); p._do("b", None, 0); p.x.restore(); p.line((-.36, -.10), (-.35, -.24, -.25, -.35, -.11, -.37), role="c", width=.055)


def moon(p, r):
    p.poly([(.33, -.75), (-.55, -1.02, -1.10, -.25, -.72, .40), (-.35, 1.02, .55, 1.02, .80, .22), (.45, .62, -.12, .52, -.26, .08), (-.38, -.32, -.10, -.66, .33, -.75)], "a")
    p.poly([(.80, .22), (.55, 1.02, -.35, 1.02, -.72, .40), (-.30, .82, .42, .86, .80, .22)], "b")
    for x, y, s in ((-.52, -.22, .10), (-.48, .22, .07), (-.12, .56, .09)): p.circle(x, y, s, "b")
    for x, y, s in ((.36, -.12, .20), (.72, -.46, .12), (.10, .16, .07)): p.poly(star_points(x, y, s, s * .3, 4), "c")


def star(p, r):
    pts = star_points(0, .05, 1.0, .42); p.poly(pts, "a")
    for i in range(0, 10, 2): p.poly([(0, .05), pts[i], pts[(i + 1) % 10]], "b")
    p.line(*pts, pts[0], role="k", width=.02)


def lighthouse(p, r):
    p.poly([(.10, -.66), (1.15, -1.02), (1.15, -.38)], "c"); p.poly([(-.10, -.66), (-1.15, -.92), (-1.15, -.48)], "c")
    edge = lambda y: .15 + (y + .50) * .125
    p.poly([(-edge(-.5), -.5), (edge(-.5), -.5), (edge(.86), .86), (-edge(.86), .86)], "a")
    for i in range(3): y, h = -.28 + i * .42, .21; p.poly([(-edge(y), y), (edge(y), y), (edge(y + h), y + h), (-edge(y + h), y + h)], "k")
    p.poly([(.05, -.5), (edge(-.5), -.5), (edge(.86), .86), (.10, .86)], "b"); p.rect(-.25, -.54, .50, .07, "k"); p.rect(-.12, -.78, .24, .24, "c"); p.line((0, -.78), (0, -.54), role="k", width=.025); p.poly([(-.18, -.77), (0, -.98), (.18, -.77)], "a")
    p.poly([(-.95, .98), (-.60, .80), (-.35, .84), (.10, .76), (.50, .85), (.95, .98)], "k")


def tunnel(p, r):
    for i, s in enumerate((1.0, .80, .62, .46, .32)): p.poly([(-s, .95 * s + .02), (-s, -.05 * s), (-s, -1.25 * s, s, -1.25 * s, s, -.05 * s), (s, .95 * s + .02)], ("a", "k", "b", "k", "c")[i])
    p.poly([(-.10, .32), (.10, .32), (.74, .97), (-.74, .97)], "k"); [p.poly([(-.016 - .03 * i, y), (.016 + .03 * i, y), (.024 + .04 * i, y + h), (-.024 - .04 * i, y + h)], "c") for i, (y, h) in enumerate(((.36, .08), (.50, .14), (.72, .22)))]


def skyline(p, r):
    x = -1.05
    while x < 1.0:
        w = r.uniform(.20, .32); h = r.uniform(.45, 1.05) * (1.15 - .35 * abs(x)); p.rect(x, .9 - h, w, h, "a"); p.rect(x + w * .62, .9 - h, w * .38, h, "b")
        if r.random() < .3: p.poly([(x, .9 - h), (x + w, .9 - h - .16), (x + w, .9 - h + .01), (x, .9 - h + .01)], "a")
        elif r.random() < .3: p.rect(x + w * .4, .9 - h - .2, .03, .2, "a")
        for j in range(int(h / .15) - 1):
            for k in range(2): (r.random() < .72) and p.rect(x + w * (.14 + .40 * k), .9 - h + .08 + j * .15, w * .22, .075, "c")
        x += w + .02
    with p.at(.18, .05, .86): rheinturm(p, r)
    p.rect(-1.1, .88, 2.3, .1, "k")


def houses(p, r):
    w = .52
    for i in range(4):
        x = -1.04 + i * w; h = (.98, 1.16, .90, 1.10)[(i + r.randrange(2)) % 4]; y = .85 - h; body = "a" if i % 2 == 0 else "b"; g = r.randrange(3)
        p.rect(x, y, w - .02, h, body); m = x + w / 2 - .01
        if g == 0: p.poly([(x, y + .01), (m, y - .34), (x + w - .02, y + .01)], body)
        elif g == 1: p.poly([(x, y + .01), (x, y - .10), (x + .10, y - .10), (x + .10, y - .22), (x + .19, y - .22), (x + .19, y - .33), (x + w - .21, y - .33), (x + w - .21, y - .22), (x + w - .12, y - .22), (x + w - .12, y - .10), (x + w - .02, y - .10), (x + w - .02, y + .01)], body)
        else: p.poly([(x, y + .01), (x, y - .20, x + .12, y - .12, x + .14, y - .24), (x + .16, y - .40, x + w - .18, y - .40, x + w - .16, y - .24), (x + w - .14, y - .12, x + w - .02, y - .20, x + w - .02, y + .01)], body)
        p.circle(m, y - .10, .055, "c")
        for j in range(3 if h > 1 else 2):
            for k in range(2): p.rect(x + .08 + k * .20, y + .10 + j * .27, .13, .17, "c" if r.random() < .8 else "k", r=.05)
        p.rect(m - .065, .62, .13, .23, "k", r=.03)
    p.rect(-1.1, .83, 2.2, .07, "k")


def cyclist(p, r):
    """From the left, riding to the right, hands on the drops."""
    back, front, bb = (-.53, .54), (.55, .54), (-.06, .56)
    for x, y in (back, front):
        p.circle(x, y, .37, None, "k", .055); p.circle(x, y, .325, None, "c", .02); p.circle(x, y, .045, "k")
        for i in range(6): p.line((x, y), (x + .32 * math.cos(i * TAU / 6 + .3), y + .32 * math.sin(i * TAU / 6 + .3)), role="k", width=.010)
    leg = lambda hip, knee, foot, one, two: (p.limb(*hip, .19, *knee, .125, one), p.limb(*knee, .12, *foot, .065, two), p.limb(foot[0] - .04, foot[1] + .03, .06, foot[0] + .11, foot[1] + .045, .05, "k"))
    leg((-.27, -.20), (.14, .13), (-.05, .40), "k", "b"); seat, head = (-.22, .02), (.36, .00)
    p.line(back, bb, (seat[0], seat[1]), back, role="a", width=.045); p.line(bb, (head[0] + .02, head[1] + .10), head, (seat[0] + .02, seat[1] + .06), role="a", width=.060); p.line(head, (.42, .22), (.46, .36, .50, .44, *front), role="a", width=.045)
    p.line((seat[0], seat[1]), (-.255, -.10), role="k", width=.03); p.line((-.38, -.115), (-.16, -.105), role="k", width=.05); p.circle(*bb, .085, None, "k", .03); p.line((-.12, .40), (-.02, .74), role="k", width=.03)
    p.line(head, (.34, -.07), (.50, -.10), (.62, -.10, .64, .02, .56, .05), (.50, .06), role="k", width=.04)
    p.limb(-.25, -.21, .23, .17, -.52, .24, "a"); p.limb(-.17, -.17, .10, .22, -.45, .10, "b"); leg((-.23, -.18), (.13, .19), (.03, .70), "k", "c")
    p.limb(.17, -.49, .13, .30, -.24, .10, "a"); p.limb(.30, -.24, .09, .55, -.11, .06, "c"); p.circle(.555, -.10, .045, "k")
    p.limb(.22, -.58, .09, .29, -.66, .09, "c"); p.circle(.325, -.70, .115, "c"); p.poly([(.18, -.70), (.17, -.90, .40, -.93, .47, -.76), (.40, -.735), (.06, -.67)], "a"); p.line((.37, -.70), (.44, -.69), role="k", width=.045)


def gear(p, r):
    n = r.choice((18, 22, 26)); pts = []
    for i in range(n):
        a = i * TAU / n; s = TAU / n
        for k, o in ((-.34, .82), (-.16, .97), (.16, .97), (.34, .82)): pts.append((math.cos(a + k * s) * o, math.sin(a + k * s) * o))
    p.poly(pts, "a"); p.x.save(); p.x.new_path(); p.x.arc(0, 0, .83, 0, TAU); p.x.clip(); p.x.set_fill_rule(cairo.FILL_RULE_EVEN_ODD); p.x.rectangle(-2, -2, 4, 4); p.x.new_sub_path(); p.x.arc(-.07, -.06, .80, 0, TAU); p._do("b", None, 0); p.x.restore(); p.circle(0, 0, .66, "k")
    for i in range(5): a = i * TAU / 5 - TAU / 4; p.limb(math.cos(a) * .10, math.sin(a) * .10, .26, math.cos(a) * .72, math.sin(a) * .72, .15, "a"); p.circle(math.cos(a) * .70, math.sin(a) * .70, .045, "c")
    p.circle(0, 0, .24, "a"); p.circle(0, 0, .12, "c"); p.circle(0, 0, .05, "k")


def chain(p, r):
    d = .52; a = -.50; at = lambda i: ((i - 1.5) * d * math.cos(a), (i - 1.5) * d * math.sin(a) + (.13 if i % 2 else -.13)); p.x.scale(1.02, 1.02)
    for want in (1, 0):
        for i in range(3):
            if i % 2 != want: continue
            (x0, y0), (x1, y1) = at(i), at(i + 1); mx, my = (x0 + x1) / 2, (y0 + y1) / 2; t = math.atan2(y1 - y0, x1 - x0); half = math.hypot(x1 - x0, y1 - y0) / 2
            with p.at(mx, my, 1, t):
                shape = [(-half, -.21), (-half * .4, -.21, -half * .4, -.13, 0, -.13), (half * .4, -.13, half * .4, -.21, half, -.21), (half + .28, -.21, half + .28, .21, half, .21), (half * .4, .21, half * .4, .13, 0, .13), (-half * .4, .13, -half * .4, .21, -half, .21), (-half - .28, .21, -half - .28, -.21, -half, -.21)]
                p.poly(shape, "a" if want == 0 else "b", "k", .035)
                for s in (-1, 1): p.circle(s * half, 0, .085, "c", "k", .025)


def lightning(p, r):
    p.poly([(.18, -1.0), (-.56, .14), (-.06, .14), (-.30, 1.0), (.60, -.22), (.08, -.22), (.52, -1.0)], "a", "k", .05); p.poly([(.52, -1.0), (.08, -.22), (.60, -.22), (-.30, 1.0), (.36, -.12), (-.12, -.12), (.34, -1.0)], "b")


def rain(p, r):
    for x, y, s in ((-.50, -.34, .32), (-.10, -.54, .42), (.38, -.40, .36), (.66, -.22, .24)): p.circle(x, y, s, "a")
    p.rect(-.82, -.36, 1.72, .36, "a", r=.18); p.x.save(); p.x.new_path(); [p.x.arc(x, y, s, 0, TAU) or p.x.close_path() for x, y, s in ((-.10, -.54, .42), (.38, -.40, .36))]; p.x.clip(); p.x.restore(); p.limb(-.62, -.10, .13, .74, -.10, .13, "b"); p.line((-.36, -.62), (-.30, -.76, -.18, -.82, -.06, -.82), role="c", width=.055)
    for i in range(12): x = -.72 + (i % 6) * .29 + (.12 if i > 5 else 0); y = .18 + (.42 if i > 5 else 0) + .07 * (i % 3); p.limb(x, y, .02, x - .09, y + .26, .085, "c")


def road(p, r):
    """Out of the town and towards the hills, in a round window like the river."""
    p.circle(0, 0, .98, "c")
    with p.clip(lambda c: c.arc(0, 0, .98, 0, TAU)):
        p.poly([(-1, -.10), (-.62, -.46), (-.36, -.24), (.06, -.70), (.44, -.24), (.66, -.42), (1, -.10), (1, .1), (-1, .1)], "b"); p.poly([(.06, -.70), (.44, -.24), (.56, -.08), (.20, -.08), (.10, -.36)], "k"); p.rect(-1, -.12, 2, 1.2, "b")
        p.poly([(.05, -.12), (.15, -.12), (.40, -.02, -.44, .10, -.16, .34), (.06, .54, .60, .66, .78, 1.0), (-.92, 1.0), (-.70, .72, -.76, .50, -.58, .32), (-.40, .14, .20, 0, .05, -.12)], "a")
        for a, b, w in (((.06, -.05), (-.02, .02), .022), ((-.16, .09), (-.29, .18), .034), ((-.38, .29), (-.41, .41), .05), ((-.35, .53), (-.22, .66), .07), ((-.12, .76), (.02, .92), .09)): p.line(a, b, role="c", width=w)
        for x, y, h in ((.40, .30, .34), (-.80, .14, .26), (.70, .12, .26)): p.rect(x - .02, y, .04, h, "k"); p.poly([(x - h * .42, y + h * .2), (x, y - h * 1.2), (x + h * .42, y + h * .2)], "k")


def tram(p, r):
    p.line((-.34, -.98), (0, -.76), (.30, -.98), role="k", width=.035); p.line((-.55, -.98), (.55, -.98), role="k", width=.045)
    p.poly([(-.60, .66), (-.66, -.20), (-.62, -.78, -.40, -.80, 0, -.80), (.40, -.80, .62, -.78, .66, -.20), (.60, .66)], "a"); p.poly([(.36, .66), (.40, -.20), (.38, -.60, .34, -.76, .10, -.80), (.46, -.79, .62, -.74, .66, -.20), (.60, .66)], "b")
    p.rect(-.36, -.72, .72, .17, "k", r=.05); p.rect(-.28, -.675, .56, .08, "c", r=.02); p.poly([(-.54, .02), (-.52, -.46), (.52, -.46), (.54, .02)], "k"); p.poly([(-.49, -.03), (-.47, -.42), (.02, -.42), (-.14, -.03)], "c"); p.poly([(-.06, -.03), (.10, -.42), (.18, -.42), (.02, -.03)], "c")
    for x in (-.40, .40): p.circle(x, .26, .105, "c", "k", .03)
    p.rect(-.20, .20, .40, .10, "k", r=.04); p.rect(-.62, .46, 1.24, .20, "k", r=.05); p.poly([(-.44, .66), (-.32, .66), (-.62, 1.0), (-.80, 1.0)], "k"); p.poly([(.44, .66), (.32, .66), (.62, 1.0), (.80, 1.0)], "k")


def tree(p, r):
    p.poly([(-.10, .92), (-.06, .10), (-.34, -.14), (-.26, -.18), (0, .02), (.24, -.26), (.32, -.20), (.07, .12), (.12, .92)], "k")
    blobs = [(-.42, -.18, .34), (.40, -.24, .36), (-.24, -.56, .36), (.20, -.62, .36), (0, -.28, .42)]
    for x, y, s in blobs: p.circle(x, y, s, "a")
    p.x.save(); p.x.new_path(); [(p.x.new_sub_path(), p.x.arc(x, y, s, 0, TAU)) for x, y, s in blobs]; p.x.clip()
    for x, y, s in ((-.30, .04, .24), (.10, -.02, .30), (.52, -.04, .32)): p.circle(x, y, s, "b")
    p.x.restore()
    for x, y in ((-.44, -.30), (-.16, -.70), (.16, -.40), (-.10, -.36)): p.line((x - .08, y), (x - .04, y - .07, x + .04, y - .07, x + .08, y), role="c", width=.035)
    p.oval(0, .93, .70, .06, "k")


def wave(p, r):
    p.poly([(-1.1, .95), (-1.1, .30), (-.85, -.55, -.10, -1.10, .52, -.62), (.88, -.34, .76, .14, .40, .16), (.56, -.02, .52, -.26, .26, -.30), (-.08, -.32, -.20, .06, .02, .36), (.30, .66, .75, .52, 1.1, .40), (1.1, .95)], "a")
    p.poly([(-1.1, .95), (-1.1, .62), (-.70, .10, -.40, -.42, .08, -.50), (-.28, -.24, -.30, .20, -.04, .52), (.24, .80, .80, .70, 1.1, .60), (1.1, .95)], "b")
    for d in (0, .16, .32): p.line((-1.02 + d, .42 + d * .8), (-.80 + d, -.18 + d * .8, -.46 + d * .7, -.56 + d * .7, -.06 + d * .1, -.70 + d * .5), role="c", width=.035)
    for x, y, s in ((.52, -.60, .11), (.70, -.42, .10), (.74, -.20, .10), (.66, .02, .09), (.48, .14, .07), (.88, -.62, .045), (.95, -.36, .035), (.84, .16, .04)): p.circle(x, y, s, "c")


def record(p, r):
    p.circle(0, 0, .97, "k")
    for i in range(7): p.circle(0, 0, .90 - i * .072, None, "b", .012)
    for t in (-.72, TAU / 2 - .72): p.poly([(0, 0), (.94 * math.cos(t - .20), .94 * math.sin(t - .20)), (.94 * math.cos(t), .94 * math.sin(t)), (.94 * math.cos(t + .12), .94 * math.sin(t + .12))], "b")
    p.circle(0, 0, .37, "a"); p.circle(0, 0, .37, "c", a=0.3, b=.3 + TAU / 2); p.circle(0, 0, .13, "a"); p.circle(0, 0, .05, "k")


def speaker(p, r):
    p.rect(-.62, -.98, 1.24, 1.96, "a", r=.08); p.rect(.42, -.98, .20, 1.96, "b", r=.06)
    for x, y in ((-.52, -.88), (.52, -.88), (-.52, .88), (.52, .88)): p.circle(x, y, .035, "k")
    for y, s in ((.32, .50), (-.56, .28)):
        p.circle(0, y, s, "k"); p.circle(0, y, s * .84, "c"); p.circle(0, y, s * .74, "k"); p.circle(0, y, s * .66, "b"); p.circle(0, y, s * .34, "k"); p.circle(-s * .10, y - s * .10, s * .12, "c")


def cassette(p, r):
    p.rect(-1.0, -.64, 2.0, 1.28, "a", r=.10); p.poly([(-1.0, .30), (1.0, .30), (1.0, .56), (.92, .64), (-.92, .64), (-1.0, .56)], "b"); p.rect(-.86, -.52, 1.72, .86, "c", r=.06)
    p.rect(-.86, -.16, 1.72, .07, "a"); p.rect(-.86, -.05, 1.72, .05, "b"); p.line((-.74, -.36), (.60, -.36), role="k", width=.035); p.rect(-.62, -.14, 1.24, .38, "k", r=.19)
    for x in (-.40, .40):
        p.circle(x, .05, .15, "c"); p.circle(x, .05, .075, "k")
        for i in range(6): t = i * TAU / 6; p.line((x + .09 * math.cos(t), .05 + .09 * math.sin(t)), (x + .14 * math.cos(t), .05 + .14 * math.sin(t)), role="k", width=.025)
    p.poly([(-.52, .64), (-.44, .42), (.44, .42), (.52, .64)], "k"); [p.circle(x, .54, .035, "c") for x in (-.28, .28)]


def plane(p, r):
    with p.at(0, 0, 1, .62):
        p.poly([(-.10, -.10), (-.96, .36), (-.96, .50), (-.08, .24)], "a"); p.poly([(.10, -.10), (.96, .36), (.96, .50), (.08, .24)], "b"); p.poly([(-.06, .60), (-.36, .82), (-.36, .92), (0, .82)], "a"); p.poly([(.06, .60), (.36, .82), (.36, .92), (0, .82)], "b")
        for x in (-.46, .46): p.rect(x - .055, .06, .11, .24, "k", r=.05)
        p.poly([(0, -1.0), (.13, -.92, .12, -.60, .12, -.50), (.10, .60), (0, .95), (-.10, .60), (-.12, -.50), (-.12, -.60, -.13, -.92, 0, -1.0)], "a"); p.poly([(0, -1.0), (.13, -.92, .12, -.60, .12, -.50), (.10, .60), (0, .95), (.03, 0)], "b"); p.poly([(-.07, -.80), (0, -.85), (.07, -.80), (.05, -.72), (-.05, -.72)], "k"); p.line((-.02, -.50), (-.02, .50), role="c", width=.03)


def ship(p, r):
    """One of the long barges of the Rhine."""
    for i in range(5): p.rect(-.62 + i * .24, -.06 - .16 * (i % 2), .225, .30 + .16 * (i % 2), ("c", "b", "a")[i % 3], "k", .02)
    p.rect(-1.0, -.34, .32, .60, "c"); p.rect(-.80, -.34, .12, .60, "b"); p.rect(-1.05, -.40, .42, .08, "k"); p.rect(-.96, -.22, .24, .14, "k"); p.rect(-.86, -.72, .03, .32, "k"); p.poly([(-.83, -.72), (-.58, -.63), (-.83, -.54)], "a")
    p.poly([(-1.12, .22), (.78, .22), (1.12, .10), (.94, .52), (-1.00, .52)], "a"); p.poly([(-1.06, .38), (1.00, .36), (.94, .52), (-1.00, .52)], "b"); p.circle(.86, .26, .035, "k")
    for y, d in ((.56, 0), (.74, .12), (.92, .02)): pts = [(-1.15 + d, y)] + [(-1.15 + d + i * .38 + .12, y - .09, -1.15 + d + i * .38 + .26, y - .09, -1.15 + d + (i + 1) * .38, y) for i in range(6)]; p.line(*pts, role="k", width=.05)


def heart(p, r):
    shape = [(0, .92), (-.38, .56, -1.0, .20, -1.0, -.32), (-1.0, -.92, -.24, -.98, 0, -.44), (.24, -.98, 1.0, -.92, 1.0, -.32), (1.0, .20, .38, .56, 0, .92)]; p.poly(shape, "a")
    p.poly([(0, .92), (.38, .56, 1.0, .20, 1.0, -.32), (1.0, -.56, .88, -.72, .72, -.79), (.92, -.10, .40, .36, -.22, .72)], "b"); p.line((-.74, -.24), (-.76, -.50, -.62, -.62, -.46, -.62), role="c", width=.10)
    p.line((-1.0, .10), (-.42, .10), (-.26, -.22), (-.02, .42), (.18, -.10), (.28, .10), (1.0, .10), role="k", width=.055)


def mountain(p, r):
    p.poly([(.05, .85), (.55, -.42), (1.15, .85)], "b"); p.poly([(-1.15, .85), (-.24, -.92), (.72, .85)], "a"); p.poly([(-.24, -.92), (.72, .85), (.10, .85), (-.12, .20), (-.28, -.20)], "b")
    p.poly([(-.24, -.92), (-.52, -.38), (-.36, -.46), (-.28, -.28), (-.14, -.44), (.0, -.30), (.04, -.41)], "c"); p.poly([(.55, -.42), (.41, -.06), (.52, -.14), (.60, -.02), (.72, -.08)], "c")
    for x, s in ((-.92, .26), (-.62, .34), (-.30, .24), (.36, .30), (.70, .38), (.98, .26)): p.poly([(x - s * .36, .92), (x, .92 - s * 1.35), (x + s * .36, .92)], "k")


def neon(p, r):
    """A sign with bulbs, as over a door at night."""
    shape = [(-.92, -.52), (.30, -.52), (.30, -.86), (.98, -.02), (.30, .80), (.30, .44), (-.92, .44)]; p.poly(shape, "k", "a", .10); inner = [(-.78, -.38), (.42, -.38), (.42, -.52), (.80, -.02), (.42, .48), (.42, .30), (-.78, .30)]; p.poly(inner, None, "b", .045)
    for i in range(6): p.circle(-.62 + i * .20, -.04, .070, "c")
    p.rect(-.72, .52, .07, .46, "a"); p.rect(-.30, .52, .07, .46, "a")


def palm(p, r):
    p.poly([(-.06, .92), (.04, .40, -.02, -.10, -.10, -.36), (.0, -.38), (.10, -.06, .20, .44, .16, .92)], "b"); [p.line((-.02 + .02 * i, .74 - i * .17), (.14 - .01 * i, .72 - i * .17), role="k", width=.02) for i in range(6)]
    for i, (dx, dy, sag) in enumerate(((-.92, .02, .42), (-.72, -.46, .24), (-.16, -.66, .06), (.46, -.60, .14), (.86, -.18, .34), (.62, .30, .30), (-.56, .36, .26))):
        x0, y0 = -.05, -.38; x1, y1 = x0 + dx, y0 + dy; mx, my = x0 + dx * .55, y0 + dy * .5 - sag; p.poly([(x0, y0), (mx, my, mx, my, x1, y1), (mx, my + .20, mx, my + .22, x0 + .02, y0 + .07)], "a" if i % 2 == 0 else "b"); p.line((x0, y0), (mx, my + .06, mx, my + .06, x1, y1), role="k", width=.012)
    for x, y in ((-.14, -.30), (.02, -.28), (-.05, -.24)): p.circle(x, y, .065, "c", "k", .015)
    p.poly([(-.75, .96), (-.40, .84, .50, .84, .80, .96)], "k")


MOTIFS = dict(rheinturm=rheinturm, bridge=bridge, river=river, sun=sun, moon=moon, star=star, lighthouse=lighthouse, tunnel=tunnel, skyline=skyline, houses=houses, cyclist=cyclist, gear=gear, chain=chain, lightning=lightning, rain=rain, road=road, tram=tram, tree=tree,
              wave=wave, record=record, speaker=speaker, cassette=cassette, plane=plane, ship=ship, heart=heart, mountain=mountain, neon=neon, palm=palm)


# ---- pictures as arrays ----

def seeded(*what): return zlib.crc32(" ".join(map(str, what)).encode())


@lru_cache(None)
def cloud(seed, coarse, n=N):
    """Soft noise between 0 and 1; coarse: size of its spots in hundredths of the cover."""
    k = max(int(100 / coarse) + 3, 4); g = np.random.default_rng(seed).random((k, k)).astype(np.float32); z = ndimage.zoom(g, (n * (k / (k - 2))) / k, order=3)[:n, :n]
    return np.clip((z - z.min()) / (z.max() - z.min()), 0, 1)


@lru_cache(None)
def dust(seed, soft=.7):
    x = ndimage.gaussian_filter(np.random.default_rng(seed).normal(size=(N, N)).astype(np.float32), soft); return x / x.std()


def blur(x, s): return ndimage.gaussian_filter(x, (s, s, 0) if x.ndim == 3 else s, truncate=3)
def smooth(x, a, b): return np.clip((x - a) / (b - a), 0, 1)
def over(base, layer, alpha=1.0): a = layer[..., 3:] * alpha; return base * (1 - a) + layer[..., :3] * alpha
def paint(base, mask, colour): return base * (1 - mask[..., None]) + np.array(colour[:3], np.float32) * mask[..., None]
def flat(colour): return np.ones((N, N, 3), np.float32) * np.array(colour[:3], np.float32)


def mask(draw):
    """draw(pen) in white -> its shape"""
    p = Pen(dict.fromkeys("abck1", (1, 1, 1, 1))); draw(p); return p.pixels()[..., 3]


def torn(p, rnd, y0, y1, role, up=True, rough=1.6):
    """A sheet of paper whose upper (or lower) edge is torn, from y0 on the left to y1 on the right."""
    pts, d = [], 0.0
    for i in range(61): d = d * .75 + rnd.uniform(-rough, rough) * .55; pts.append((-2 + i * 104 / 60, y0 + (y1 - y0) * i / 60 + d))
    p.poly(pts + ([(102, 104), (-2, 104)] if up else [(102, -4), (-2, -4)]), role)


# ---- rock: a screen print with three inks ----

ROCK = [("f1e6cf", "1d1a1f", "e23b26", "f0a92c"), ("ece4d2", "14213a", "e8622c", "7fb6b0"), ("f3ead6", "22161c", "c8202f", "5b8f9c"), ("e9dfc6", "1b2a24", "d9a21b", "cf4327"), ("f2e7d3", "2a1730", "e4476b", "f2b33d"), ("e8e3d8", "10181c", "2b8a94", "ee6a2f"), ("f4ead0", "2b1a12", "b83a1e", "7d9a4b")]


def rock(song, i, rnd):
    paper, black, one, two = map(rgb, ROCK[i % len(ROCK)]); seed = seeded(song["name"]); name, artist = song["name"], song["artist"]; draw = lambda p: MOTIFS[song["art"]](p, random.Random(seed))
    # red, green and blue of this picture are how much there is of the three inks
    p = Pen(dict(paper=(0, 0, 0, 1), k=(1, 0, 0, 1), one=(0, 1, 0, 1), two=(0, 0, 1, 1), hone=(0, .42, 0, 1), htwo=(0, 0, .45, 1), hk=(.42, 0, 0, 1), both=(0, 1, 1, 1)), clear="paper")
    def motif(x, y, size, turn=0.0, a="one", b="both", c="paper", k="k"):
        keep = dict(p.ink); p.ink.update(a=keep[a], b=keep[b], c=keep[c], k=keep[k])
        with p.at(x, y, size, turn): draw(p)
        p.ink.clear(); p.ink.update(keep)
    def fade(y0, y1, channel, most=.95):
        g = cairo.LinearGradient(0, y0, 0, y1); full = [0, 0, 0]; g.add_color_stop_rgb(0, *full); full[channel] = most; g.add_color_stop_rgb(1, *full); return g
    title = ("press", "narrow", "tall", "press italic", "wide", "fira")[seeded(artist) % 6]; small = ("narrow", "press", "wide bold")[seeded(artist, 1) % 3]; layout = (i + 3 * (i // 8)) % 8
    if layout == 0:                                                    # a big sun behind it, the title along the foot
        p.rect(0, 0, 100, 100, fade(0, 70, 1, .8)); p.circle(50, 38, 31, "two"); motif(50, 42, 33, a="one", b="k", c="paper"); p.rect(0, 74, 100, 26, "k")
        letter(p, name, title, 5, 77, 90, 13.5, .5, .5, upper=True); ink(p, "paper"); letter(p, artist, small, 6, 92, 88, 4.6, .5, upper=True, track=.12); ink(p, "one")
    elif layout == 1:                                                  # torn in two
        p.rect(0, 0, 100, 100, "one"); [p.line((x, -5), (x - 40, 75), role="htwo", width=2.2) for x in range(0, 150, 7)]; motif(56, 34, 31, a="paper", b="hk", c="two"); torn(p, rnd, 64, 55, "k"); torn(p, rnd, 66.5, 57, "paper")
        letter(p, name, title, 6, 70, 88, 17, 0, .5, most=2, upper=True); ink(p, "k"); letter(p, artist, small, 6.5, 91, 80, 4.8, 0); ink(p, "one")
    elif layout == 2:                                                  # rays
        cx, cy = 50, 62; n = 15; p.rect(0, 0, 100, 100, "two")
        for j in range(n): a = TAU * j / n; w = TAU / n / 4; p.poly([(cx, cy), (cx + 130 * math.cos(a - w), cy + 130 * math.sin(a - w)), (cx + 130 * math.cos(a + w), cy + 130 * math.sin(a + w))], "paper")
        p.circle(cx, cy, 31, "k"); motif(cx, cy, 24, a="paper" if song["art"] != "record" else "one", b="one", c="two", k="hk" if song["art"] in ("record", "cyclist") else "k")
        letter(p, name, title, 4, 4, 92, 17, .5, .5, most=2, upper=True); ink(p, "k", "paper", 2.4); letter(p, artist, small, 12, 91.5, 76, 5, .5, .5, upper=True); ink(p, "k", "paper", 2.0)
    elif layout == 3:                                                  # night
        p.rect(0, 0, 100, 100, "k"); p.circle(70, 62, 27, "two"); motif(62, 56, 32, a="one", b="both", c="paper", k="paper" if song["art"] in ("cyclist", "record", "bridge", "chain") else "k")
        letter(p, name, title, 5, 5, 90, 27, 0, 0, most=2, even=True, upper=True, gap=.16); ink(p, "paper"); p.rect(0, 85, 100, 15, "one"); letter(p, artist, small, 5, 89, 90, 6, 0, .5); ink(p, "k")
    elif layout == 4:                                                  # much too close
        p.rect(0, 0, 100, 100, "one"); p.circle(56, 45, 40, "htwo"); motif(56, 45, 42, rnd.uniform(-.12, .12), a="k", b="hk", c="two", k="paper"); torn(p, rnd, 27, 9, "paper", False, 1.2)
        p.x.save(); p.x.translate(50, 80); p.x.rotate(-.11); p.rect(-60, -10, 120, 19, "paper"); letter(p, name, title, -44, -7.5, 88, 13, .5, .5, upper=True); ink(p, "k"); p.x.restore(); letter(p, artist, small, 5, 4, 62, 5.4, 0, upper=True); ink(p, "k")
    elif layout == 5:                                                  # the same print in other colours, larger if there is much in it
        n = 2 if song["art"] in ("road", "river", "skyline", "houses", "cyclist", "ship", "bridge", "mountain", "tram", "cassette") else 3; w, h = 102 / n, 78 / n
        for y in range(n):
            for x in range(n): c = (x + 2 * y) % 3; p.rect(x * w - 1, y * h - 1, w, h, ("one", "two", "k")[c]); motif((x + .5) * w - 1, (y + .5) * h - .6, h * (.46 if song["art"] == "rheinturm" else .42), a="paper", b="hk", c="one" if c == 1 else "two", k="one" if c == 2 else "k")
        p.rect(-1, 77, 102, 24, "paper"); letter(p, name, title, 5, 79.5, 90, 11, 0, .5, upper=True); ink(p, "k"); letter(p, artist, small, 5, 92.6, 90, 5, 0); ink(p, "one")
    elif layout == 6:                                                  # the title goes up the side
        p.rect(0, 0, 100, 100, "paper"); g = cairo.RadialGradient(63, 46, 6, 63, 46, 42); g.add_color_stop_rgb(0, 0, 1, 0); g.add_color_stop_rgb(1, 0, .12, 0); p.circle(63, 46, 40, g); motif(63, 46, 33, a="k", b="hk", c="two", k="k"); p.rect(0, 0, 25, 100, "k"); p.x.save(); p.x.rotate(-TAU / 4)
        letter(p, name, title, -95, 4.5, 90, 16, 0, .5, upper=True); ink(p, "paper"); p.x.restore(); letter(p, artist, small, 29, 91, 66, 5, 0, .5); ink(p, "k")
    else:                                                              # a badge
        p.rect(0, 0, 100, 100, "two"); [p.rect(0, y, 100, 1.2, "one") for y in range(0, 100, 5)]; p.circle(50, 50, 46, "k"); p.circle(50, 50, 43.5, "paper"); p.circle(50, 50, 30, "one"); motif(50, 50, 24, a="paper", b="hk", c="two")
        def ring(radius, turn): return lambda x, y: (50 + (radius - y) * math.sin(x / 36.5 + turn), 50 - (radius - y) * math.cos(x / 36.5 + turn))
        l = min(100, 13 + 7 * len(name)); letter(p, name, title, -l / 2, -8.4, l, 8.6, .5, 1, warp=ring(33, 0), upper=True); ink(p, "k")
        letter(p, artist, small, -42, -5.0, 84, 5.0, .5, 1, warp=lambda x, y: (50 + (39.6 + y) * math.sin(x / 38), 50 + (39.6 + y) * math.cos(x / 38)), upper=True, track=.06); ink(p, "one")
    inks = p.pixels()[..., :3]; yy, xx = np.mgrid[:N, :N].astype(np.float32); out = flat(paper) * (1 + .018 * dust(3, 2)[..., None]); wear = smooth(cloud(seed % 97, 1.1) * .55 + cloud(seed % 89, 14) * .45 + .05 * dust(5, .8), .17, .24)
    for c, (colour, angle, dx, dy) in enumerate(((black, .78, 0, 0), (one, .26, 3, -2), (two, 1.31, -3, 3))):
        k = np.roll(inks[..., c], (dy, dx), (0, 1)); k = blur(k, 1.2) + .05 * dust(11 + c, 1.6); u = (xx * math.cos(angle) + yy * math.sin(angle)) * TAU / 11.5; v = (yy * math.cos(angle) - xx * math.sin(angle)) * TAU / 11.5
        dot = .5 + .21 * (np.cos(u) + np.cos(v)); a = smooth(k - dot, -.06, .06) * (.35 + .65 * wear if c else .55 + .45 * wear); out *= 1 - a[..., None] * (1 - np.array(colour[:3], np.float32))
    return out


# ---- techno: circle, line and square; black, white and one signal ----

SIGNAL = ["ff3b1d", "0057ff", "ffd400", "00b26b", "ff5fa2", "8a3ffc", "ff8a00", "19c3d6"]


def techno(song, i, rnd):
    sig, white, black = rgb(SIGNAL[(i * 3 + i // 8) % len(SIGNAL)]), rgb("f4f3ee"), rgb("111114"); seed = seeded(song["name"]); name, artist = song["name"], song["artist"]; draw = lambda p: MOTIFS[song["art"]](p, random.Random(seed)); deep = mix(sig, black, .45)
    p = Pen(dict(sig=sig, white=white, black=black, deep=deep, grey=rgb("c9c8c2"), a=black, b=rgb("4a4a50"), c=white, k=black), clear="white"); big = ("fira", "wide", "round")[seeded(artist) % 3]; small = {"fira": "medium", "wide": "wide bold", "round": "round"}[big]; layout = (i + 2 * (i // 9)) % 9; layout = 1 if layout == 7 and song["art"] in ("river", "road", "houses", "skyline", "tunnel") else layout
    if layout == 0:
        p.circle(66, 40, 33, "sig"); p.rect(0, 73.2, 100, .8, "black"); p.ink.update(b=deep)
        with p.at(60, 42, 30): draw(p)
        letter(p, name, big, 5, 78, 90, 10, 0, .5); ink(p, "black"); letter(p, artist, small, 5, 92, 70, 4.2); ink(p, "black"); p.rect(89, 91.5, 6, 5, "sig")
    elif layout == 1:
        p.rect(0, 0, 100, 100, "black"); [p.poly([(x, 104), (x + 8, 104), (x + 112, 0), (x + 104, 0)], "sig" if j % 3 else "white") for j, x in enumerate(range(-120, 60, 15))]; p.circle(50, 45, 33, "white"); p.ink.update(b=deep, a="sig" and sig, k=black, c=white)
        with p.at(50, 45, 26): draw(p)
        p.rect(0, 81, 100, 19, "black"); letter(p, name, big, 5, 83.5, 62, 7.2, 0, .5); ink(p, "white"); letter(p, artist, small, 5, 93, 62, 3.8); ink(p, "sig")
    elif layout == 2:
        p.rect(0, 0, 100, 100, "sig"); [p.circle(0, 100, r, "black" if j % 2 == 0 else "sig") for j, r in enumerate(range(122, 58, -8))]; p.circle(0, 100, 58, "white"); p.ink.update(a=black, b=rgb("4a4a50"), c=sig)
        with p.at(24, 73, 19.5): draw(p)
        p.rect(36, 0, 64, 30, "white"); letter(p, name, big, 40, 5, 55, 13, 0, 0, most=2); ink(p, "black"); letter(p, artist, small, 40, 22.5, 55, 4); ink(p, "black")
    elif layout == 3:
        t = 25; spot = rnd.choice(((0, 0), (1, 0), (2, 0), (0, 1), (1, 1), (2, 1)))
        for y in range(3):
            for x in range(4):
                if spot[0] <= x < spot[0] + 2 and spot[1] <= y < spot[1] + 2: continue
                u, v = x * t, y * t; f, g = rnd.choice((("black", "white"), ("sig", "black"), ("white", "sig"), ("white", "black"), ("black", "sig"))); p.rect(u, v, t + .1, t + .1, f); form = rnd.randrange(5)
                with p.clip(lambda c: c.rectangle(u, v, t, t)):
                    if form == 0: p.circle(u + t * rnd.randrange(2), v + t * rnd.randrange(2), t, g)
                    elif form == 1: p.poly([(u, v), (u + t, v + t), (u, v + t)], g)
                    elif form == 2: p.circle(u + t / 2, v + t / 2, t * .36, g)
                    elif form == 3: [p.rect(u, v + k * t / 3, t, t / 6, g) for k in range(3)]
                    else: p.circle(u, v + t / 2, t / 2, g); p.circle(u + t, v + t / 2, t / 2, g)
        p.rect(spot[0] * t, spot[1] * t, 50, 50, "sig"); p.ink.update(c=white, b=rgb("3c3c44"))
        with p.at(spot[0] * t + 25, spot[1] * t + 25, 21.5): draw(p)
        p.rect(0, 75, 100, 25, "white"); letter(p, name, big, 5, 79.5, 90, 9.5, 0, .5); ink(p, "black"); letter(p, artist, small, 5, 92, 90, 4.2); ink(p, "black")
    elif layout == 4:                                                  # cut into slices that slip
        p.rect(0, 0, 100, 100, "sig" if sum(sig[:3]) > 1.2 else "white"); q = Pen(dict(a=black, b=white if song["art"] in ("neon", "river", "road") else black, c=white, k=black if song["art"] in ("cyclist", "bridge", "palm", "tree", "ship", "record", "chain", "neon") else white)); q_at = q.at(47, 42, 34)
        with q_at: draw(q)
        layer = q.pixels(); y = 0
        while y < N: h = rnd.choice((26, 44, 70, 110)); layer[y:y + h] = np.roll(layer[y:y + h], rnd.choice((-90, -40, 0, 0, 0, 30, 70, 120)), 1); y += h
        base = over(p.pixels()[..., :3], layer); p = Pen(p.ink); letter(p, name, big, 5, 85, 66, 10, 0, 1); ink(p, "black"); p.x.save(); p.x.rotate(-TAU / 4); letter(p, artist, small, -95, 91, 80, 4.2, 0); ink(p, "black"); p.x.restore(); return over(base, p.pixels())
    elif layout == 5:                                                  # the same again and again
        p.rect(0, 0, 100, 100, "black"); n = 6
        for j in range(n):
            k = j / (n - 1); c = mix(black, sig, .16 + .84 * k ** 1.5); p.ink.update(a=c, b=mix(c, black, .35), c=black if j < n - 1 else white, k=c if song["art"] in ("cyclist", "bridge", "record", "palm", "tree", "ship", "chain") else mix(c, black, .75))
            with p.at(24 + 9.5 * j, 34 + 3.6 * j, 17 + 2.4 * j): draw(p)
        letter(p, name, big, 5, 5.5, 72, 9, 0, 0); ink(p, "white"); letter(p, artist, small, 5, 92, 90, 4.2, 0); ink(p, "sig")
    elif layout == 6:                                                  # all type
        p.rect(0, 0, 100, 100, "sig"); p.rect(46, 0, 54, 100, "black"); p.x.save(); p.x.rotate(-TAU / 4); letter(p, name, big, -95, 5, 90, 36, 0, .5, most=2); ink(p, "black"); p.x.restore(); p.rect(52, 6, 42, 42, "white"); p.ink.update(a=sig, b=deep, c=white)
        with p.at(73, 27, 17.5): draw(p)
        letter(p, artist, small, 52, 88, 42, 9, 0, 1, most=2); ink(p, "white"); [p.rect(52, 55 + 5 * j, 42 * k, 2.2, "sig") for j, k in enumerate((1, .7, .85, .4, .6))]
    elif layout == 7:                                                  # nothing but lines that swell
        q = Pen(dict(a=(1, 1, 1, 1), b=(.45, .45, .45, 1), c=(0, 0, 0, 1), k=(.8, .8, .8, 1) if song["art"] in ("cyclist", "bridge", "tree", "palm", "ship", "mountain", "record", "chain") else (0, 0, 0, 1)))
        with q.at(50, 41, 37): draw(q)
        light = blur(q.pixels()[..., 0], 5); yy, xx = np.mgrid[:N, :N].astype(np.float32); dark = i % 2 == 0; f = np.abs(((yy + 10 * np.sin(xx / N * TAU * 1.5)) / 21) % 1 - .5) * 2; m = smooth(f, 1 - (.16 + .70 * light) - .05, 1 - (.16 + .70 * light) + .05)
        out = paint(flat(black if dark else sig), m, sig if dark else black); p = Pen(p.ink); p.rect(0, 78, 100, 22, "white"); letter(p, name, big, 5, 82, 90, 9, 0, .5); ink(p, "black"); letter(p, artist, small, 5, 93.2, 90, 3.8); ink(p, "black"); return over(out, p.pixels())
    else:                                                              # one half is the other's negative
        p.rect(50, 0, 50, 100, "black"); keep = dict(p.ink)
        for x, colours in ((0, dict(a=black, b=rgb("4a4a50"), c=sig, k=black)), (50, dict(a=sig, b=deep, c=white, k=white))):
            p.ink.update(colours)
            with p.clip(lambda c: c.rectangle(x, 0, 50, 100)), p.at(50, 45, 37): draw(p)
        p.ink.update(keep); p.rect(0, 88, 100, 12, "sig"); letter(p, name, big, 5, 90.8, 56, 6.4, 0, .5); ink(p, "black"); letter(p, artist, small, 64, 90.8, 31, 6.4, 1, .5); ink(p, "black")
    return p.pixels()[..., :3]


# ---- synthwave: glows in the dark ----

DUSK = [("12062e", "7a1b8f", "ff4f9a", "ffc857", "38f0ff"), ("050b2c", "15348f", "19b3d8", "ff8ad8", "ff3fa4"), ("1a0423", "8c1c4a", "ff6a3d", "ffe066", "ff4fd8"), ("04121f", "0b5563", "2fe0b0", "fdf6a0", "ff5fb0"), ("0c0626", "4b22b8", "b45cff", "ff9ad5", "5ef2ff"), ("1b0618", "a1123f", "ff3d6e", "ffb199", "ffd84a"), ("060a24", "3a2a8f", "e05fd0", "ffd0a8", "4dffc3")]


def synthwave(song, i, rnd):
    deep, mid, hot, light, neon_ = map(rgb, DUSK[i % len(DUSK)]); seed = seeded(song["name"]); name, artist = song["name"], song["artist"]; draw = lambda p: MOTIFS[song["art"]](p, random.Random(seed)); layout = (i + 3 * (i // 8)) % 8; night = mix(deep, (0, 0, 0, 1), .45)
    yy, xx = np.mgrid[:N, :N].astype(np.float32) / (N / 100)
    def ramp(y, *stops):                                               # colours one below the other
        out = np.zeros((N, N, 3), np.float32); at = np.array([s[0] for s in stops], np.float32)
        for c in range(3): out[..., c] = np.interp(y, at, [s[1][c] for s in stops])
        return out
    def glow(base, m, colour, near=6, far=26, power=1.0): return 1 - (1 - base) * (1 - np.clip(power * (.75 * blur(m, near) + .85 * blur(m, far)), 0, 1)[..., None] * np.array(colour[:3], np.float32))
    def stars(base, n=90, low=60):
        g = np.random.default_rng(seed); m = np.zeros((N, N), np.float32)
        for x, y, s in zip(g.integers(4, N - 4, n), g.integers(4, int(N * low / 100), n), g.random(n)): r = 1 + int(s > .7) + int(s > .93); m[y - r:y + r, x - r:x + r] = .35 + .65 * s
        return glow(paint(base, blur(m, .8), (1, 1, 1)), m, light, 3, 8, .5)
    def disc(base, x, y, r, top=None, low=None, stripes=True):
        m = smooth(np.hypot(xx - x, yy - y), r + .12, r - .12); base = glow(base, m, hot, 14, 60, .55)
        if stripes: k = (yy - y) / r; m = m * (1 - ((k > .02) & ((k * 5.6) % 1 < .16 + .42 * k)))
        return base * (1 - m[..., None]) + ramp((yy - (y - r)) / (2 * r), (0, top or light), (.55, hot), (1, low or mid)) * m[..., None]
    def floor(base, h, x=50, colour=None, flip=False):                   # a glowing grid that runs to the horizon
        d = np.maximum((h - yy) if flip else (yy - h), .02); z = 60 / d; u = (xx - x) / d; w = 1 / d; gx = np.abs((u / .42) % 1 - .5) * .42 / w; gz = np.abs((z / 1.9 + (seed % 10) / 10) % 1 - .5) * 1.9 / np.maximum(z / d, .001); below = (yy < h) if flip else (yy > h)
        g = np.maximum(smooth(gx, .42, .12), smooth(gz, .42, .12)) * smooth(d, .5, 7) * below; base = np.where(below[..., None], ramp(yy, *sorted(((h, mix(mid, deep, .35)), (0 if flip else 100, night)), key=lambda s: s[0])), base)
        base = paint(base, g * .80, colour or neon_); base = glow(base, g, colour or neon_, 4, 14, .5); line = smooth(np.abs(yy - h), .5, .1); return glow(paint(base, line, light), line, colour or neon_, 6, 26, 1.0)
    def motif(base, x, y, size, dark=True, turn=0.0, rim=None):
        g = cairo.LinearGradient(0, -1, 0, 1); [g.add_color_stop_rgb(k, *c[:3]) for k, c in (((0, mix(deep, mid, .55)), (1, mix(deep, mid, .10))) if dark else ((0, light), (.5, hot), (1, mix(mid, hot, .3))))]
        p = Pen(dict(a=g, b=mix(deep, mid, .12) if dark else mix(mid, deep, .15), c=neon_ if dark else (1, 1, 1, 1), k=mix(night, (0, 0, 0, 1), .3)))
        if song["art"] in ("road", "river"): p.ink.update(a=mix(mid, hot, .6))
        with p.at(x, y, size, turn): draw(p)
        layer = p.pixels(); m = layer[..., 3]; edge = np.clip(ndimage.grey_dilation(m, 7) - m, 0, 1); base = glow(base, edge, rim or neon_, 5, 18, .8 if dark else .6); return over(paint(base, edge, mix(rim or neon_, (1, 1, 1, 1), .35)), layer)
    def tubes(base, x, y, size):                                       # only its contours, bent from glass tubes
        p = Pen(dict(a=(1, 0, 0, 1), b=(1, 0, 0, 1), c=(0, 1, 0, 1), k=(0, 0, 1, 1)))
        with p.at(x, y, size): draw(p)
        q = blur(p.pixels(), 1.5); a = np.clip(sum(np.hypot(ndimage.sobel(q[..., c], 0), ndimage.sobel(q[..., c], 1)) for c in (0, 3)) / 3, 0, 1); b = np.clip(np.hypot(ndimage.sobel(q[..., 1], 0), ndimage.sobel(q[..., 1], 1)) / 3, 0, 1)
        for m, c in ((a, hot), (b, neon_)): m = smooth(ndimage.grey_dilation(m, 5), .3, .8); base = glow(base, m, c, 9, 40, 1.3); base = paint(base, blur(m, 1), mix(c, (1, 1, 1, 1), .25)); base = paint(base, smooth(ndimage.grey_erosion(m, 5), .5, 1), (1, .97, 1))
        return base
    fonts = ("wide italic", "narrow italic", "press italic", "wide"); main = fonts[seeded(artist) % 4]
    def chrome(base, x, y, w, h, align=.5, top=.5, most=1, lean=0.0):
        p = Pen(dict(w=(1, 1, 1, 1))); f = (lambda px, py: (px, py + lean * (px - 50))) if lean else None; box = letter(p, name, main, x, y, w, h, align, top, most=most, warp=f, upper=True, gap=.2); ink(p, "w"); m = p.pixels()[..., 3]
        t = (yy - lean * (xx - 50) - box[1]) / max(box[3], .1); rows = p.rows; t = np.where(rows > 1, np.clip((np.clip(t, 0, 1) * (rows * 1.2 - .2)) % 1.2, 0, 1), t); m2 = ndimage.grey_dilation(m, 9); base = glow(base, m2, hot, 10, 34, .9); base = paint(base, m2, night)
        return base * (1 - m[..., None]) + ramp(t, (0, mix(neon_, (0, 0, 0, 1), .25)), (.30, mix(neon_, (1, 1, 1, 1), .55)), (.50, (1, 1, 1, 1)), (.53, night), (.62, mid), (.85, hot), (1, light)) * m[..., None]
    def sign(base, x, y, w, h, align=.5, colour=None, style="wide bold"):
        p = Pen(dict(w=(1, 1, 1, 1))); letter(p, artist, style, x, y, w, h, align, .5, upper=True, track=.14); ink(p, "w"); m = p.pixels()[..., 3]; base = glow(base * (1 - .88 * np.clip(blur(ndimage.grey_dilation(m, (13, 25)), 7) * 1.6, 0, 1)[..., None]), m, colour or neon_, 5, 14, .7); return paint(base, m, mix(colour or neon_, (1, 1, 1, 1), .55))
    if layout == 0:
        o = stars(ramp(yy, (0, deep), (36, mid), (60, hot))); o = disc(o, 50, 38, 27); o = floor(o, 62); o = motif(o, 50, 42, 24); o = chrome(o, 5, 70, 90, 16, most=2); o = sign(o, 12, 90, 76, 4.2)
    elif layout == 1:
        o = stars(ramp(yy, (0, night), (45, deep), (84, mid)), 130, 80); o = disc(o, 50, 78, 41); p = Pen({}); o = motif(o, 50, 63, 25); o = paint(o, smooth(yy, 86.6, 87), night); o = floor(o, 87); o = chrome(o, 5, 5, 90, 21, most=2); o = sign(o, 12, 93, 76, 3.8)
    elif layout == 2:                                                  # a neon sign on a wall
        brick = np.minimum(np.abs((yy / 6.2) % 1 - .5), np.abs(((xx + 6.2 * (np.floor(yy / 6.2) % 2)) / 12.4) % 1 - .5) * 2); wall = .55 + .45 * smooth(brick, .03, .09); wall *= .8 + .4 * cloud(seed % 50, 5); o = flat(mix(deep, mid, .22)) * wall[..., None] * (1.15 - np.hypot(xx - 50, yy - 42) / 90)[..., None]
        o = np.clip(o, 0, 1); o = tubes(o, 50, 38, 30); o = chrome(o, 6, 72.5, 88, 14.8, most=2); o = sign(o, 14, 91.5, 72, 4.2, colour=light)
    elif layout == 3:                                                  # in a triangle
        o = stars(ramp(yy, (0, deep), (60, mix(mid, deep, .3)), (100, night)), 120, 90); o = floor(o, 80); tri = [(50, 6), (90, 74), (10, 74)]; m = mask(lambda q: q.poly(tri, "1")); o = o * (1 - m[..., None]) + ramp(yy, (6, light), (38, hot), (74, mid)) * m[..., None]
        e = mask(lambda q: q.poly(tri, None, "1", 1.3)); o = paint(glow(o, e, neon_, 8, 34, 1.1), e, mix(neon_, (1, 1, 1, 1), .5)); o = motif(o, 50, 50, 21); o = chrome(o, 4, 75.5, 92, 14, most=2); o = sign(o, 12, 92, 76, 4)
    elif layout == 4:                                                  # between two grids
        o = ramp(yy, (0, night), (50, mid), (100, night)); o = floor(o, 58); up = floor(o, 28, flip=True, colour=hot); o = np.where((yy < 28)[..., None], up, o); band = (yy >= 28) & (yy <= 58); o = np.where(band[..., None], ramp(yy, (28, mid), (43, light), (58, hot)), o); o = motif(o, 50, 43, 29, dark=True); o = chrome(o, 5, 76, 90, 18, most=2); o = sign(o, 12, 6, 76, 4.4)
    elif layout == 5:                                                  # everything leans
        o = stars(ramp(yy + .22 * (xx - 50), (0, deep), (40, mid), (72, hot))); o = disc(o, 70, 34, 22, stripes=True); k = yy + .22 * (xx - 50); fast = np.zeros((N, N), np.float32)
        for y0, w in ((62, 1.0), (66, 1.8), (71.5, 3), (79, 4.6)): fast = np.maximum(fast, smooth(np.abs(k - y0), w / 2 + .1, w / 2 - .1))
        o = np.where((k > 58)[..., None], ramp(k, (58, mix(mid, deep, .5)), (110, night)), o); o = glow(paint(o, fast, neon_), fast, neon_, 6, 26, .7); o = motif(o, 38, 42, 29, turn=-.21); o = chrome(o, 5, 75, 90, 16, most=2, lean=-.12); o = sign(o, 50, 94, 45, 3.8, 1)
    elif layout == 6:                                                  # like the box of a video tape
        o = flat(night); p = Pen(dict(h=hot, l=light, n=neon_, m=mid)); [p.poly([(0, 70 + 5 * j), (0, 74 + 5 * j), (100, 20 + 5 * j), (100, 16 + 5 * j)], c) for j, c in enumerate("lhmn")]; o = over(o, p.pixels()); m = mask(lambda q: q.rect(10, 8, 80, 62, "1", r=2)); inner = floor(disc(stars(ramp(yy, (8, deep), (34, mid), (58, hot)), 70, 50), 50, 36, 18), 56); inner = motif(inner, 50, 38, 23.5); o = o * (1 - m[..., None]) + inner * m[..., None]
        e = mask(lambda q: q.rect(10, 8, 80, 62, None, "1", .9, r=2)); o = paint(glow(o, e, light, 4, 16, .6), e, light); o = chrome(o, 6, 73.5, 88, 15.5, most=2); o = sign(o, 14, 91.5, 72, 4.2)
    else:                                                              # a planet
        o = stars(ramp(yy, (0, night), (100, deep)), 220, 100); m = smooth(np.hypot(xx - 50, yy - 46), 34.2, 33.9); shade = np.clip(1.15 - np.hypot(xx - 38, yy - 30) / 52, .06, 1); o = glow(o, m, hot, 20, 70, .55); body = ramp(yy + 3 * np.sin(xx / 9), (14, light), (30, hot), (44, light), (52, mid), (62, hot), (80, mid)); o = o * (1 - m[..., None]) + body * shade[..., None] * m[..., None]
        r = np.hypot((xx - 50) * .94 + (yy - 46) * .34, ((yy - 46) * .94 - (xx - 50) * .34) * 4.2); front = ((yy - 46) * .94 - (xx - 50) * .34) > 0; ring = smooth(np.abs(r - 46), 3.4, 3.0) * (np.abs(r - 47.4) > .5) * np.maximum(1 - m, front); o = paint(glow(o, ring, neon_, 5, 18, .5), ring * .95, mix(neon_, (1, 1, 1, 1), .25)); o = motif(o, 50, 44, 25, dark=True); o = chrome(o, 5, 75, 90, 15.5, most=2); o = sign(o, 12, 92.5, 76, 4)
    line = 1 - .05 * (np.mgrid[:N, :N][0] // 3 % 2); return np.clip(o * line[..., None], 0, 1)


# ---- drum and bass: a wall and cans of paint ----

ACID = [("b6f03c", "ffffff"), ("ff5a1f", "f4f0e4"), ("19e0d0", "ffffff"), ("ff2f92", "fff3d0"), ("ffe11a", "ffffff"), ("a06bff", "d8ff5a"), ("ff4030", "ffe9c8")]


def drumbass(song, i, rnd):
    acid, second = map(rgb, ACID[i % len(ACID)]); seed = seeded(song["name"]); name, artist = song["name"], song["artist"]; draw = lambda p: MOTIFS[song["art"]](p, random.Random(seed)); layout = (i + 3 * (i // 8)) % 8; light = layout == 6; g = np.random.default_rng(seed); black = rgb("0d0e10")
    yy, xx = np.mgrid[:N, :N].astype(np.float32) / (N / 100); tone = .62 if light else rnd.choice((.17, .21, .26)); s = seed % 60
    wall = tone * (.72 + .30 * cloud(s, 22) + .22 * cloud(s + 1, 5) + .10 * cloud(s + 2, 1.4) + .035 * dust(21, .8)); pits = smooth(cloud(s + 3, 1.0), .16, .10); wall *= 1 - .5 * pits; sx, sy = rnd.uniform(25, 75), rnd.uniform(25, 60)
    for d in (np.abs(xx - sx), np.abs(yy - sy)): wall *= 1 - .55 * smooth(d, .55, .2); wall += .05 * smooth(np.abs(d - .8), .35, .1)
    for hx, hy in ((sx - 9, sy - 9), (sx + 9, sy - 9), (sx - 9, sy + 9), (sx + 9, sy + 9)): h = np.hypot(xx - hx, yy - hy); wall *= 1 - .6 * smooth(h, 1.3, 1.0)
    o = np.clip(wall, 0, 1)[..., None] * np.array((1.0, 1.0, 1.05), np.float32); fleck = g.random((N // 2, N // 2)).astype(np.float32).repeat(2, 0).repeat(2, 1); grain = 1 - .16 * smooth(cloud(s + 2, 1.4), .55, .85)
    def spray(base, m, colour, mist=1.0, soft=1.2, solid=.96):
        """Paint through a stencil: a dense middle and drops that went beside it."""
        far = blur(m, 26); drops = (fleck < far * .30 * mist).astype(np.float32); a = np.maximum(blur(m, soft) * solid * grain, blur(drops, .8) * .85); return paint(base, np.clip(a + .10 * mist * blur(m, 14), 0, 1), colour)
    def fog(base, x, y, rx, ry, colour, turn=0.0):
        u, v = (xx - x) * math.cos(turn) + (yy - y) * math.sin(turn), (yy - y) * math.cos(turn) - (xx - x) * math.sin(turn); d = np.hypot(u / rx, v / ry) + .35 * (cloud(s + 5, 16) - .5) + .12 * (cloud(s + 6, 4) - .5); body = smooth(d, 1.05, .72); m = np.maximum(body * grain, (fleck < .55 * smooth(d, 1.5, .85)) * .9); return paint(base, m * .97, colour)
    def drips(m, n, long=22):
        out = m.copy(); cols = np.where((m > .5).any(0))[0]
        for x in g.choice(cols, min(n, len(cols)), replace=False): y = int(np.where(m[:, x] > .5)[0].max()); L = int(g.uniform(.25, .8) * long * N / 100); w = int(g.integers(3, 7)); end = min(y + L, N - 1); x0 = max(x - w // 2, 0); out[y - 4:end, x0:x0 + w] = 1; yy2, xx2 = np.ogrid[:N, :N]; out[(yy2 - end) ** 2 + (xx2 - x) ** 2 < (w * .85) ** 2] = 1
        return out
    def shapes(x, y, size, turn=0.0, lean=0.0):
        """-> all of it, and its dark parts, with the bridges that hold a stencil together"""
        p = Pen(dict(a=(1, 0, 0, 1), b=(1, .55, 0, 1), c=(1, 0, 1, 1), k=(1, 1, 0, 1)))
        with p.at(x, y, size, turn):
            if lean: p.x.transform(cairo.Matrix(1, 0, -lean, 1, 0, 0))
            draw(p)
        q = p.pixels(); return q[..., 0], q[..., 1], q[..., 2]
    def stencil(base, x, y, size, body, dark, bright=None, turn=0.0, lean=0.0, drip=0, mist=1.0):
        if song["art"] == "record" and body is black: body, dark = mix(second, black, .25), black
        if song["art"] == "moon" and body is black and not light: body, dark = second, black
        if song["art"] in ("river", "road", "lighthouse") and bright is None: bright = acid
        m, k, c = shapes(x, y, size, turn, lean); base = spray(base, drips(m, drip) if drip else m, body, mist); base = spray(base, k, dark, .25); return spray(base, c, bright, .2) if bright else base
    main = ("press italic", "tall", "narrow italic", "machine", "wide italic")[seeded(artist) % 5]
    def title(base, x, y, w, h, colour, align=0.0, top=.5, most=1, turn=0.0, text=None, font_=None, mist=.8, cuts=True, drip=0):
        p = Pen(dict(w=(1, 1, 1, 1), o=(0, 0, 0, 1))); p.x.translate(50, 50); p.x.rotate(turn); p.x.translate(-50, -50); box = letter(p, text or name, font_ or main, x, y, w, h, align, top, upper=True, most=most, gap=.16, track=.05); ink(p, "w"); m = p.pixels()[..., 3]
        if cuts:                                                         # thin bridges through the letters
            v = (yy - 50) * math.cos(turn) - (xx - 50) * math.sin(turn) + 50; n = p.rows; row = box[3] / (n + .16 * (n - 1)); m = m * (np.abs(((v - box[1]) % (row * 1.16)) - row * .52) > max(row * .035, .28))
        return spray(base, drips(m, drip, 12) if drip else m, colour, mist)
    def tag(base, x, y, w, h, colour, align=0.0, turn=0.0):
        p = Pen(dict(w=(1, 1, 1, 1))); letter(p, artist, "machine", x, y, w, h, align, .5, upper=True, track=.05); ink(p, "w"); base = paint(base, .82 * np.clip(blur(ndimage.grey_dilation(p.pixels()[..., 3], (15, 25)), 5) * 1.3, 0, 1), (.62, .62, .65) if light else (.12, .12, .13)); return title(base, x, y, w, h, colour, align, text=artist, font_="machine", mist=.3, cuts=False, turn=turn)
    if layout == 0: o = fog(o, 52, 40, 43, 33, acid, -.2); o = stencil(o, 52, 41, 31, black, mix(acid, black, .45), second); o = title(o, 5, 74, 90, 14, second, 0, .5, most=2, drip=2); o = tag(o, 5.5, 91.5, 80, 4.2, acid)
    elif layout == 1:
        k = (xx + yy * .55) % 26; m = smooth(np.abs(k - 13), 6.6, 6.3) * smooth(np.abs(yy - 37 ), 33, 32.6); o = spray(o, m, acid, .5); o = stencil(o, 50, 38, 32, second, black, None, lean=.12); o = title(o, 5, 74.5, 90, 15.5, second, most=2); o = tag(o, 5.5, 92, 80, 4.2, acid)
    elif layout == 2:                                                  # so fast that it is in three places
        for j, (dx, c, a) in enumerate(((-26, acid, .35), (-13, acid, .7))): m, _, _ = shapes(58 + dx, 56, 28, lean=.22); o = spray(o, m * a, c, .9)
        o = stencil(o, 60, 56, 30, second, black, acid, lean=.22); m = mask(lambda q: [q.rect(-5, y, w, h, "1") for y, w, h in ((35, 34, 1.4), (43, 24, 2.2), (56, 30, 1.0), (66, 20, 2.0), (76, 32, 1.2))]); o = spray(o, m, acid, .5); o = title(o, 5, 5, 90, 20, acid, most=2); o = tag(o, 5.5, 92, 80, 4.2, second)
    elif layout == 3: o = stencil(o, 55, 45, 50, acid, black, second, rnd.uniform(-.15, .15), drip=9, mist=1.3); m = mask(lambda q: q.poly([(-2, 80), (102, 68), (102, 88), (-2, 100)], "1")); o = spray(o, m, black, .4); o = title(o, 6, 75.5, 88, 14, acid, .5, most=2, turn=-.115); o = tag(o, 5, 5, 80, 4.4, second)
    elif layout == 4:                                                  # arrows
        m = mask(lambda q: [q.poly([(x, 8), (x + 13, 8), (x + 35, 40), (x + 13, 72), (x, 72), (x + 22, 40)], "1") for x in (-16, 12, 40, 68)]); o = spray(o, m * (.35 + .65 * xx / 100), acid, .7); o = stencil(o, 50, 40, 30, black, mix(acid, black, .5), second, lean=.1); o = title(o, 5, 74, 90, 15, second, most=2, drip=2); o = tag(o, 5.5, 92.5, 80, 4, acid)
    elif layout == 5:                                                  # a poster that has been glued on
        quad = [(14, 10), (90, 5), (93, 70), (17, 75)]; m = mask(lambda q: q.poly(quad, "1")); o *= (1 - .55 * np.roll(blur(m, 9), (9, 7), (0, 1)))[..., None]; fold = 1 + .10 * (cloud(s + 8, 13) - .5) + .05 * smooth(np.abs(xx - 54 + .08 * yy), .5, 0) - .07 * smooth(np.abs(yy - 40 + .066 * xx), .4, 0); m *= 1 - smooth((92 - xx) + (73 - yy) + 7 * (cloud(s + 9, 9) - .5) + 3 * (cloud(s + 10, 2.5) - .5), 13.3, 12.7); o = o * (1 - m[..., None]) + np.clip(np.array(acid[:3], np.float32) * fold[..., None], 0, 1) * m[..., None]
        o = stencil(o, 54, 40, 27, black, mix(acid, black, .4), second, -.066, mist=.3); o = title(o, 5, 76.5, 90, 13, second, most=2); o = tag(o, 5.5, 92.5, 80, 4.2, acid)
    elif layout == 6: o = fog(o, 30, 70, 34, 26, acid, .5); o = stencil(o, 58, 57, 34, black, mix(acid, black, .35), second if song["art"] == "cyclist" else acid, drip=2, mist=.9); o = title(o, 5, 5, 90, 17, black, most=2); o = tag(o, 5.5, 92.5, 80, 4.4, black)
    else:                                                              # a target
        r = np.hypot(xx - 50, yy - 43); o = spray(o, np.maximum(smooth(np.abs(r - 36), 3.6, 3.3), smooth(np.abs(r - 27), 1.0, .8)) * (np.abs(((np.arctan2(yy - 43, xx - 50) / TAU * 4) % 1) - .5) < .46), acid, .9); o = stencil(o, 50, 43, 29, second, black, acid, drip=3); m = mask(lambda q: q.poly([(-2, 74), (102, 80), (102, 97), (-2, 92)], "1")); o = spray(o, m, acid, .6); o = title(o, 5, 76.7, 90, 14, black, .5, most=2, turn=.055, mist=.1); o = tag(o, 5, 3.5, 80, 4.2, second)
    return np.clip(o * (1.08 - np.hypot(xx - 50, yy - 50) / 260)[..., None], 0, 1)


# ---- funk: the seventies ----

WARM = [("fbeccb", "4a1f14", "e4572e", "f3a712", "f6d365", "2f8f83"), ("f7e3c0", "3b1c32", "d1495b", "edae49", "f4d9a0", "66a182"), ("fff0d2", "3a2415", "c8451d", "ef8a17", "ffc857", "7a9b3c"), ("fbe7d0", "2d1e4a", "e8505b", "f9a03f", "fbd87f", "4f9da6"), ("f9ead0", "412310", "b5442e", "e98a3a", "f5c469", "c96f8f"), ("fdeccf", "20304a", "e2632f", "f2b134", "f9dc8c", "3f88a5")]


def funk(song, i, rnd):
    cream, brown, one, two, three, cool = map(rgb, WARM[i % len(WARM)]); seed = seeded(song["name"]); name, artist = song["name"], song["artist"]; draw = lambda p: MOTIFS[song["art"]](p, random.Random(seed)); layout = (i + 3 * (i // 8)) % 8; band = ["brown", "one", "two", "three", "cool"]
    p = Pen(dict(cream=cream, brown=brown, one=one, two=two, three=three, cool=cool, a=one, b=mix(one, brown, .45), c=cream, k=brown), clear="cream"); fonts = ("serif italic", "wide", "round", "serif", "fira"); main = fonts[seeded(artist) % 5]; small = {"serif italic": "serif italic", "serif": "serif", "round": "round"}.get(main, "wide bold")
    def motif(x, y, size, a="one", c="cream", turn=0.0):
        if a != "cream" and song["art"] in ("lighthouse", "wave", "mountain", "ship", "road", "river"): c = "three"
        if a == "one" and song["art"] == "star": a = "two"
        keep = dict(p.ink); p.ink.update(a=keep[a], b=mix(keep[a], brown, .42) if a != "cream" else mix(cream, two, .75), c=keep[c])
        with p.at(x, y, size, turn): draw(p)
        p.ink.clear(); p.ink.update(keep)
    def fat(x, y, w, h, fill="three", edge="brown", align=.5, top=.5, warp=None, most=2, deep=3.0, puff=1.6):
        """Swollen letters that stand on a block of colour."""
        got = letter(p, name, main, x + puff, y + puff, w - 2 * puff, h - 2 * puff - deep, align, top, most=most, warp=warp, track=.13, gap=.42); size = got[3] / (p.rows * 1.42 - .42); puff = min(size * .15, puff * 1.2); deep = min(deep, size * .30)
        put = lambda dx=0, dy=0: letter(p, name, main, x + puff, y + puff, w - 2 * puff, h - 2 * puff - deep, align, top, most=most, warp=(lambda a, b: tuple(q + d for q, d in zip(warp(a, b) if warp else (a, b), (dx, dy)))) if warp or dx or dy else None, track=.13, gap=.42)
        for k in range(10, 0, -1): put(deep * .45 * k / 10, deep * k / 10); ink(p, edge, edge, puff * 1.9)
        put(); ink(p, edge, edge, puff * 1.9); put(); ink(p, fill, fill, puff * .22)
    wavy = lambda amp, long, start=0.0: (lambda a, b: (a, b + amp * math.sin(a / long * TAU + start)))
    arch = lambda amp: (lambda a, b: (a, b + amp * ((a - 50) / 45) ** 2))
    def tag(x, y, w, h, colour="brown", align=.5, line=None): letter(p, artist, small, x, y, w, h, align, .5, track=.05); ink(p, colour, line, 1.6)
    if layout == 0:                                                    # a rainbow out of the corner
        [p.circle(0, 82, 96 - 11 * j, band[(j + i) % 5]) for j in range(5)]; p.circle(0, 82, 41, "cream"); p.circle(66, 36, 27, "cream"); motif(66, 36, 21, band[1]); p.rect(0, 74, 100, 26, "cream"); fat(3, 72, 94, 20, "two"); tag(8, 92, 84, 5)
    elif layout == 1:                                                  # waves
        for j in range(9):
            y = 6 + j * 11; pts = [(x, y + 5.5 * math.sin(x / 100 * TAU * 1.25 + .9)) for x in range(-2, 103, 2)]; p.poly(pts + [(102, 102), (-2, 102)], band[(j + i) % 5])
        p.circle(50, 37, 30.5, "brown"); p.circle(50, 37, 28.5, "cream"); motif(50, 37, 22, "one"); fat(3, 68, 94, 20, "cream", warp=wavy(2.4, 80, .5)); tag(8, 91, 84, 5.4, "cream", line="brown")
    elif layout == 2:                                                  # turning rays
        cx, cy, n = 50, 42, 14; p.rect(0, 0, 100, 100, "three")
        for j in range(n):
            pts = lambda o: [(cx + r * math.cos(TAU * (j + o) / n + r * .012), cy + r * math.sin(TAU * (j + o) / n + r * .012)) for r in range(4, 125, 5)]; p.poly(pts(0) + pts(.5)[::-1], "one" if j % 2 else "two")
        p.circle(cx, cy, 29, "brown"); p.circle(cx, cy, 26.5, "cream"); motif(cx, cy, 20.5, "one" if song["art"] in ("sun", "heart") else "cool"); fat(3, 71, 94, 19, "cream", warp=arch(-4)); tag(8, 92, 84, 5.4, "brown", line="cream")
    elif layout == 3:                                                  # under arches
        p.rect(0, 0, 100, 100, "cream")
        for j in range(5): w = 47 - 7.0 * j; p.x.arc(50, 50, w, TAU / 2, TAU); p.x.line_to(50 + w, 78); p.x.line_to(50 - w, 78); p.x.close_path(); p._do(band[(j + i) % 5], None, 0)
        motif(50, 47, 25, "cream" if band[(4 + i) % 5] != "cream" else "one", "three"); p.rect(0, 77, 100, 23, "brown"); fat(3, 72, 94, 19, "three", "brown", deep=2); tag(8, 91.5, 84, 5, "cream")
    elif layout == 4:                                                  # a flower
        p.rect(0, 0, 100, 100, ("cool", "one", "two")[i // 8 % 3]); 
        for x, y, s in ((8, 12, .34), (93, 22, .28), (6, 66, .26), (94, 70, .36)): [p.circle(x + 17 * s * math.cos(TAU * k / 6), y + 17 * s * math.sin(TAU * k / 6), 11.5 * s, "two" if i // 8 % 3 != 2 else "three") for k in range(6)]; p.circle(x, y, 9 * s, "brown")
        for s, c in ((1.0, "brown"), (.94, "three"), (.80, "two"), (.66, "cream")): [p.circle(50 + 23 * s * math.cos(TAU * k / 8), 40 + 23 * s * math.sin(TAU * k / 8), 13.5 * s, c) for k in range(8)]; p.circle(50, 40, 24 * s, c)
        motif(50, 40, 19, "one"); fat(3, 72, 94, 19, "cream"); tag(8, 92, 84, 5.2, "cream", line="brown")
    elif layout == 5:                                                  # a ribbon that swings through
        p.rect(0, 0, 100, 100, "brown")
        for j in range(5):
            d = j * 6.2 - 12.4; p.x.new_path(); p.x.move_to(-8, 20 + d); p.x.curve_to(38, 6 + d, 30 + d * .7, 86 + d * .2, 66, 70 + d); p.x.curve_to(84, 62 + d, 84, 40 + d, 110, 40 + d); p._do(None, ("cool", "one", "two", "three", "cream")[j], 6.5)
        p.circle(67, 32, 25, "brown"); p.circle(67, 32, 23, "cream"); motif(67, 32, 17.5, "one"); fat(3, 73, 94, 18, "three", "brown", 0, puff=1.8); tag(6, 92, 84, 5.0, "cream", 0)
    elif layout == 6:                                                  # wallpaper
        for y in range(4):
            for x in range(4): [p.rect(x * 25 + s, y * 25 + s, 25 - 2 * s, 25 - 2 * s, c, r=9 - s * .6) for s, c in ((0, "brown"), (.8, "one"), (4, "two"), (7.2, "three"), (9.8, "cool"))]
        p.rect(9, 7, 82, 86, "brown", r=14); p.rect(11, 9, 78, 82, "cream", r=12); motif(50, 37, 23.5, "one" if song["art"] in ("sun", "heart") else "cool"); fat(12, 61.5, 76, 20, "two"); tag(18, 82.5, 64, 4.8)
    else:                                                              # sunrise
        p.rect(0, 0, 100, 100, "three"); [p.circle(50, 88, 62 - 9 * j, band[(j + 1 + i) % 5] if band[(j + 1 + i) % 5] != "three" else "cream") for j in range(4)]; p.rect(0, 88, 100, 12, "brown"); motif(50, 63, 24, "cream", "two") if song["art"] in ("record", "cyclist", "palm", "tree") else motif(50, 63, 24, "cream", "one"); fat(3, 2, 94, 27, "one" if band[(1 + i) % 5] != "one" else "cream", warp=arch(6), top=.3); tag(8, 91, 84, 5.2, "cream")
    o = p.pixels()[..., :3]; return np.clip(o * (1 + .022 * dust(31, 1.5) + .05 * (cloud(seed % 40, 1.2) - .5))[..., None], 0, 1)


# ---- the sheets ----

STYLES = dict(rock=rock, techno=techno, synthwave=synthwave, drumbass=drumbass, funk=funk)
GUESS = (("turm", "rheinturm"), ("brücke", "bridge"), ("bridge", "bridge"), ("tunnel", "tunnel"), ("unterführung", "tunnel"), ("welle", "wave"), ("rhein", "river"), ("deich", "river"), ("morgen", "sun"), ("sonne", "sun"), ("nacht", "moon"), ("stern", "star"), ("hafen", "lighthouse"), ("allee", "houses"), ("platz", "houses"),
         ("linie", "tram"), ("bahn", "road"), ("wind", "cyclist"), ("tritt", "cyclist"), ("kette", "chain"), ("licht", "lightning"), ("messe", "speaker"))


def songs_of(genre):
    sys.path.insert(0, str(ROOT / "tools")); return importlib.import_module("songs_" + genre).SONGS


def cover(job):
    """-> one cover, 320 pixels wide"""
    genre, i, spec = job; name = spec["name"]; art = spec.get("art")
    if art not in MOTIFS: art = next((m for w, m in GUESS if w in name.lower()), sorted(MOTIFS)[seeded(name) % len(MOTIFS)])
    artist = spec.get("artist") or ""; artist = artist if artist.strip("? ") else "Unbekannt"
    o = STYLES[genre](dict(name=name, artist=artist, art=art), i, random.Random(seeded(genre, name))); return Image.fromarray((np.clip(o, 0, 1) * 255 + .5).astype(np.uint8)).resize((SIZE, SIZE), Image.LANCZOS)


def sheet(genre, specs):
    with multiprocessing.get_context("fork").Pool(min(6, os.cpu_count())) as pool: got = pool.map(cover, [(genre, i, s) for i, s in enumerate(specs)], 1)
    rows = max(4, -(-len(got) // 4)); out = Image.new("RGB", (4 * SIZE, rows * SIZE), "#171329")
    for i, c in enumerate(got): out.paste(c, (i % 4 * SIZE, i // 4 * SIZE))
    return out


if __name__ == "__main__":
    (ROOT / "music/covers").mkdir(parents=True, exist_ok=True)
    for g in sys.argv[1:] or STYLES:
        specs = songs_of(g); path = ROOT / f"music/covers/{g}.webp"; sheet(g, specs).save(path, quality=88, method=6); print(g, len(specs), "covers,", path.stat().st_size // 1000, "KB", "" if all(s.get("art") in MOTIFS for s in specs) else "(some without art: guessed)")
