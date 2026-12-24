"""Makes the parts of the aero, steel, gravel, touring and future bikes:

  uv run --with numpy,scipy,scikit-image python art/bikes/make.py ROAD CROSS OUT [BIKE ...]

ROAD and CROSS hold the exported STL files of art/road_bike and art/cross_bike. Every bike gets a folder in OUT with its own frame, fork,
and wheels, and with copies of what it shares with those two: the levers, the bar, the brakes. Rider and bike touch at the same places, so the
riders fit. Frames are distance fields, melted at the joints. Axes: x = left, y = back, z = up, mm; the bottom bracket is at (0, 0, 280).
Then: godot --headless --path . -s tools/import_bike.gd -- BIKE OUT/BIKE"""
import os, shutil, sys
from concurrent.futures import ProcessPoolExecutor
import numpy as np
from scipy.sparse import coo_matrix
from scipy.sparse.csgraph import connected_components
from skimage.measure import marching_cubes

A = lambda *v: np.array(v, float)


# --- fields: f(points) -> distance in mm, negative inside

def melt(a, b, k):
    if k <= 0: return np.minimum(a, b)
    h = np.maximum(k - np.abs(a - b), 0) / k
    return np.minimum(a, b) - h * h * k / 4


def limb(pts, d, pair=False):
    """Ellipsoids of these diameters, drawn along a line. pair: also on the other side."""
    pts = [A(*p) for p in pts]
    d = [np.broadcast_to(np.asarray(x, float), 3) for x in (d if isinstance(d, list) else [d] * len(pts))]
    lo = np.min([p - e / 2 for p, e in zip(pts, d)], 0); hi = np.max([p + e / 2 for p, e in zip(pts, d)], 0)
    if pair: lo[0] = -hi[0]
    def f(p):
        if pair: p = np.column_stack([np.abs(p[:, 0]), p[:, 1:]])
        out = None
        for a, b, da, db in zip(pts, pts[1:], d, d[1:]):
            s = 2 / (da + db); u = (b - a) * s
            t = np.clip(((p - a) * s @ u) / max(u @ u, 1e-9), 0, 1)[:, None]
            r = (da + (db - da) * t) / 2; q = (p - a - (b - a) * t) / r
            k = np.linalg.norm(q, axis=1); j = np.linalg.norm(q / r, axis=1)
            one = np.where(k < 1e-6, -r.min(1), k * (k - 1) / np.maximum(j, 1e-9))
            out = one if out is None else melt(out, one, 3)
        return out
    f.box = (lo, hi); return f


def slab(at, size, round=8, lean=0.0, pair=False):
    """A box with round edges, leaning back by so many degrees."""
    at, h = A(*at), A(*size) / 2; c, s = np.cos(np.radians(lean)), np.sin(np.radians(lean))
    r = min(round, h.min())
    def f(p):
        if pair: p = np.column_stack([np.abs(p[:, 0]), p[:, 1:]])
        q = p - at; y, z = q[:, 1] * c - q[:, 2] * s, q[:, 1] * s + q[:, 2] * c
        k = np.abs(np.column_stack([q[:, 0], y, z])) - (h - r)
        return np.linalg.norm(np.maximum(k, 0), axis=1) + np.minimum(k.max(1), 0) - r
    e = np.linalg.norm(h) * A(1, 1, 1); e[0] = h[0]
    f.box = (at - e if not pair else A(-at[0] - e[0], *(at - e)[1:]), at + e); return f


def join(*fs, blend=4.0):
    def f(p):
        out = fs[0](p)
        for x in fs[1:]: out = melt(out, x(p), blend)
        return out
    f.box = (np.min([x.box[0] for x in fs], 0), np.max([x.box[1] for x in fs], 0)); return f


def cut(a, *fs, blend=0.0):
    def f(p):
        out = a(p)
        for x in fs: out = -melt(-out, x(p), blend)
        return out
    f.box = a.box; return f


def beyond(at, d):                                # everything past a plane, along d
    d = A(*d) / np.linalg.norm(d); return lambda p: (A(*at) - p) @ d


def wheel(y, z, r): return lambda p: np.hypot(p[:, 1] - y, p[:, 2] - z) - r
def side(x): return lambda p: x - np.abs(p[:, 0])       # everything further out than x


def mesh(f, cell):
    """Marching cubes, looking closely only near the surface."""
    lo, hi = f.box[0] - 6 * cell, f.box[1] + 6 * cell; K = 8
    n = np.ceil((hi - lo) / (cell * K)).astype(int)
    near = np.stack(np.meshgrid(*[lo[i] + np.arange(n[i]) * cell * K for i in range(3)], indexing="ij"), -1).reshape(-1, 3)
    d = np.concatenate([f(q + cell * K / 2) for q in np.array_split(near, max(1, len(near) // 200000))])
    out = np.repeat(np.repeat(np.repeat(d.reshape(n).astype(np.float32), K, 0), K, 1), K, 2)
    todo = np.flatnonzero(np.abs(d) < cell * K * 2.0)      # generous: flat ellipsoids are not quite distances
    cube = np.stack(np.meshgrid(*[np.arange(K) * cell] * 3, indexing="ij"), -1).reshape(-1, 3)
    for part in np.array_split(todo, max(1, len(todo) // 400)):
        v = f((near[part][:, None] + cube).reshape(-1, 3)).reshape(-1, K, K, K)
        for k, b in zip(part, v):
            i, j, l = np.unravel_index(k, n)
            out[i * K:i * K + K, j * K:j * K + K, l * K:l * K + K] = b
    v, t, _, _ = marching_cubes(out, 0.0, spacing=(cell,) * 3, gradient_direction="descent")
    tri = (v + lo)[t]
    n, piece = connected_components(coo_matrix((np.ones(len(t) * 2), (t[:, :2].T.reshape(-1), t[:, 1:].T.reshape(-1))), (len(v),) * 2), False)
    size = np.bincount(piece[t[:, 0]], (tri[:, 0] * np.cross(tri[:, 1], tri[:, 2])).sum(1) / 6, n)
    if size[np.argmax(np.abs(size))] < 0: tri, size = tri[:, ::-1], -size
    return tri[(size > max(80, .01 * size.max()))[piece[t[:, 0]]]]


# --- meshes that need no field

def outward(tri):
    return tri if (tri[:, 0] * np.cross(tri[:, 1], tri[:, 2])).sum() > 0 else tri[:, ::-1]


def turn(profile, n=128, start=0.0, end=360.0):
    """A closed outline (x, radius) turned about the axle; with start and end only a part of the way, 0 = up, 90 = back."""
    P = np.array(profile, float); whole = end - start >= 360
    a = np.radians(np.linspace(start, end, n + 1)); m = len(P)
    ring = np.stack([np.column_stack([P[:, 0], P[:, 1] * np.sin(t), P[:, 1] * np.cos(t)]) for t in a])
    tri = []
    for i in range(n):
        p, q = ring[i], ring[(i + 1) % n if whole else i + 1]
        for k in range(m):
            l = (k + 1) % m; tri += [(p[k], p[l], q[k]), (q[k], p[l], q[l])]
    if not whole:
        for r, flip in ((ring[0], 1), (ring[-1], 0)):
            c = r.mean(0)
            for k in range(m): tri.append((c, r[k], r[(k + 1) % m]) if flip else (c, r[(k + 1) % m], r[k]))
    return outward(np.array(tri))


def rod(points, d, n=10):
    """A round wire along the points."""
    P = np.array(points, float); T = np.gradient(P, axis=0); T /= np.linalg.norm(T, axis=1)[:, None]
    u = np.cross(T[0], A(1, 0, 0) if abs(T[0][0]) < .9 else A(0, 1, 0)); rings = []
    for p, t in zip(P, T):
        u = u - t * (u @ t); u /= np.linalg.norm(u); v = np.cross(t, u); a = np.arange(n) / n * 2 * np.pi
        rings.append(p + d / 2 * (np.cos(a)[:, None] * u + np.sin(a)[:, None] * v))
    tri = []
    for p, q in zip(rings, rings[1:]):
        for k in range(n): l = (k + 1) % n; tri += [(p[k], q[k], p[l]), (q[k], q[l], p[l])]
    for r, c, flip in ((rings[0], P[0], 1), (rings[-1], P[-1], 0)):
        for k in range(n): tri.append((c, r[k], r[(k + 1) % n]) if flip else (c, r[(k + 1) % n], r[k]))
    return outward(np.array(tri))


def smooth(points, n=8):
    """More points on a round line through these."""
    P = np.array(points, float); Q = np.vstack([2 * P[0] - P[1], P, 2 * P[-1] - P[-2]]); out = []
    for i in range(1, len(Q) - 2):
        for t in np.arange(n) / n:
            a, b, c, d = Q[i - 1:i + 3]
            out.append(.5 * (2 * b + (c - a) * t + (2 * a - 5 * b + 4 * c - d) * t * t + (3 * b - a - 3 * c + d) * t ** 3))
    return np.array(out + [P[-1]])


def bent(points, d, n=5):
    """A limb on both sides that bends without corners."""
    d = [np.broadcast_to(np.asarray(x, float), 3) for x in d]; at = np.linspace(0, len(d) - 1, (len(d) - 1) * n + 1)
    return limb(smooth(points, n), [np.array([np.interp(t, range(len(d)), [x[k] for x in d]) for k in range(3)]) for t in at], True)


def both(tri): return np.concatenate([tri, (tri * A(-1, 1, 1))[:, ::-1]])
def move(tri, by): return tri + A(*by)
def circle(at, d, n=20): a = np.arange(n) / n * 2 * np.pi; return [(at[0] + d / 2 * np.cos(t), at[1] + d / 2 * np.sin(t)) for t in a]


def write(folder, name, tri):
    out = np.zeros(len(tri), dtype=np.dtype([("n", "<3f4"), ("v", "<9f4"), ("a", "<u2")])); out["v"] = np.asarray(tri).reshape(-1, 9)
    with open(os.path.join(folder, name + ".stl"), "wb") as f: f.write(b"\0" * 80 + len(tri).to_bytes(4, "little") + out.tobytes())


# --- wheels

def spokes(r, count, d):
    """Hub and crossed spokes; r: where they end in the rim."""
    hub = turn([(-49, 0), (-49, 9), (-37, 12), (-34, 24), (-26, 24), (-22, 13), (0, 11), (22, 13), (26, 24), (34, 24), (37, 12), (49, 9), (49, 0)], 40)
    out = [hub]
    for i in range(count):
        s = 1 if i % 2 else -1; way = 1 if i // 2 % 2 else -1
        a = i * 2 * np.pi / count; b = a - way * np.radians(62)
        out.append(rod([(s * 29, 20 * np.sin(b), 20 * np.cos(b)), (s * 3, r * np.sin(a), r * np.cos(a))], d, 6))
    return np.concatenate(out)


def tyre(r, wide): return turn([(x, y) for x, y in circle((0, r - wide / 2), wide, 28)], 160)


def walls(r, wide, low, high):
    """The coloured flanks of a tyre, a little proud of it; low and high: from where to where, seen from the axle."""
    c, k = r - wide / 2, wide / 2; out = []
    for s in (-1, 1):
        t = np.linspace(np.arcsin(np.clip((low - c) / k, -1, 1)), np.arcsin(np.clip((high - c) / k, -1, 1)), 9)
        p = [(s * (k + .5) * np.cos(a), c + (k + .5) * np.sin(a)) for a in t] + [(s * (k - 2) * np.cos(a), c + (k - 2) * np.sin(a)) for a in t[::-1]]
        out.append(turn(p, 160))
    return np.concatenate(out)


def rim(outer, deep, wide, box=False):
    w, f = wide / 2, outer - deep
    if box: return turn([(-w, outer), (-w, f + 4), (-w + 4, f), (w - 4, f), (w, f + 4), (w, outer)], 160)
    return turn([(-w + 1, outer), (-w, outer - 14), (-w * .82, f + 16), (-w * .4, f + 3), (0, f), (w * .4, f + 3), (w * .82, f + 16), (w, outer - 14), (w - 1, outer)], 160)


def knobs(r, wide, count):
    """Blocks on a tyre: a middle row and a taller row on each shoulder."""
    out = []
    for i in range(count):
        for x, turned, low, high, w, l in ((0, 0, r - 5, r, 9, 12), (9, .5, r - 7, r - 1.5, 6, 11), (-9, .5, r - 7, r - 1.5, 6, 11), (16, 0, r - 13, r - 5, 6, 12), (-16, 0, r - 13, r - 5, 6, 12)):
            a = (i + turned) / count * 2 * np.pi; c, s = np.cos(a), np.sin(a)
            v = np.array([(x + i * w / 2, j * l / 2, k) for i in (-1, 1) for j in (-1, 1) for k in (low, high)])
            v = np.column_stack([v[:, 0], v[:, 1] * c + v[:, 2] * s, -v[:, 1] * s + v[:, 2] * c])
            out.append(outward(v[[[0, 1, 3], [0, 3, 2], [4, 6, 7], [4, 7, 5], [0, 4, 5], [0, 5, 1], [2, 3, 7], [2, 7, 6], [0, 2, 6], [0, 6, 4], [1, 5, 7], [1, 7, 3]]]))
    return np.concatenate(out)


# --- what the frames are measured by: head tube from and to, where the fork begins, the wheels' axles
ROAD = dict(low=(0, -448, 672), top=(0, -408.7, 836.5), crown=(0, -442, 697), up=(0, .2335, .9724), rear=(420, 340), front=(-600, 340))
CROSS = dict(low=(0, -430, 709), top=(0, -380.6, 865), crown=(0, -430.2, 708.4), up=(0, .3018, .9534), rear=(437, 344), front=(-597, 344))
down = lambda u: tuple(-A(*u))
on = lambda at, u, t: tuple(A(*at) + A(*u) * t)


def shell_cuts(m, wide=70):
    """Bottom bracket flat on both sides, head tube square to the steering axis."""
    bb = lambda x: (lambda p: np.maximum(np.maximum(x - np.abs(p[:, 0]), np.hypot(p[:, 1], p[:, 2] - 280) - 50), -60 + 0 * p[:, 0]))
    zone = lambda at, u: (lambda p: np.maximum(beyond(at, u)(p), np.linalg.norm(p - A(*at), axis=1) - 48))
    return [bb(38), zone(m["low"], down(m["up"])), zone(m["top"], m["up"])]


def aero(w):
    m = ROAD; y, z = m["rear"]
    w("frameset", mesh(cut(join(
        limb([(0, -4, 288), (0, -215, 505), (0, -420, 722)], [(46, 84, 84), (38, 90, 90), (36, 84, 84)]),
        limb([on(m["low"], m["up"], -6), on(m["low"], m["up"], 80), on(m["top"], m["up"], 6)], [(46, 66, 66), (38, 70, 70), (45, 62, 62)]),
        limb([(0, 152, 795), (0, -110, 812), (0, -398, 806)], [(25, 40, 40), (32, 32, 32), (36, 54, 54)]),
        limb([(0, 6, 288), (0, 76, 520), (0, 158, 806)], [(44, 74, 74), (30, 86, 86), (28, 64, 64)]),
        limb([(-46, 0, 280), (46, 0, 280)], 58),
        limb([(24, 24, 286), (37, 120, 292), (45, 230, 304), (64, 414, 338)], [(24, 50, 50), (14, 42, 42), (13, 32, 32), (13, 26, 26)], True),
        blend=20), lambda p: np.maximum(wheel(y, z, 350)(p), np.abs(p[:, 0]) - 20), *shell_cuts(m), blend=1), 2.0))
    w("stays", mesh(join(limb([(9, 108, 618), (30, 176, 590), (45, 268, 505), (58, 380, 382), (64, 418, 344)], [(14, 34, 34), (13, 26, 26), (12, 23, 23), (12, 21, 21), (12, 25, 25)], True), blend=6), 1.4))
    w("fork", mesh(cut(join(
        limb([(-14, -449, 676), (14, -449, 676)], (42, 60, 48)),
        limb([(12, -450, 672), (30, -474, 624), (38, -510, 540), (46, -556, 436), (56, -600, 340)], [(28, 60, 50), (18, 66, 60), (12, 62, 58), (11, 48, 46), (11, 27, 27)], True),
        blend=12), beyond(m["crown"], m["up"]), blend=1), 1.6))
    w("seatpost", mesh(join(limb([(0, 148, 770), (0, 176, 886)], (22, 52, 52)), slab((0, 183, 899), (44, 46, 24), 6), blend=6), 1.4))
    w("rim", rim(321, 66, 28)); w("rim_line", np.concatenate([both(turn([(13.2, 303), (14.6, 302), (14.6, 297), (13.0, 296)], 160))]))
    w("tyre", tyre(340, 28)); w("spokes", spokes(262, 18, 3.0))
    w.share("road", "rails chain derailleur guide_wheels front_derailleur bar tape tape_edge trim hoods levers paddles mount stem stem_bolts stem_cap spacers computer screen buttons caliper saddle rotor cassette chainrings crankset pedal")


def steel_frame(m, seat, thick=1.0):
    """Thin round tubes with a level top tube."""
    t = lambda d: d * thick
    lo, hi = on(m["low"], m["up"], 22), on(m["top"], m["up"], -24)
    return [limb([(0, 0, 282), lo], t(33)), limb([on(m["low"], m["up"], -4), on(m["top"], m["up"], 4)], t(37)), limb([seat, hi], t(29)),
            limb([(0, 0, 282), seat], t(30)), limb([(-44, 0, 280), (44, 0, 280)], 42)], lo, hi


def steel(w):
    m = ROAD; y, z = m["rear"]; seat = (0, 160, 806)
    tubes, lo, hi = steel_frame(m, seat)
    chainstay = limb([(20, 26, 280), (34, 120, 288), (43, 230, 302), (62, 416, 338)], [(20, 26, 26), (15, 22, 22), (15, 18, 18), (10, 15, 15)], True)
    w("frameset", mesh(cut(join(*tubes, chainstay, slab((62, 420, 340), (7, 30, 30), 3, pair=True), blend=4), *shell_cuts(m)), 1.6))
    w("stays", mesh(limb([(12, 158, 796), (28, 214, 690), (42, 300, 540), (56, 392, 390), (62, 418, 346)], [14, 14, 13, 12, 12], True), 1.2))
    # lugs: sleeves that run out in a point on the tubes
    def sleeve(at, way, long, d):
        at, way = A(*at), A(*way); way = way / np.linalg.norm(way); s = np.cross(way, A(1, 0, 0))
        def f(p):
            q = p - at; t = q @ way; r = np.linalg.norm(q - t[:, None] * way, axis=1)
            tip = long * (.62 + .38 * np.abs(q[:, 0]) / (d / 2))
            return np.maximum(np.maximum(r - d / 2, -t - 14), (t - tip) * .8)
        e = d / 2 + long; f.box = (at - e, at + e); return f
    v = lambda a, b: tuple(A(*b) - A(*a))
    lug = [sleeve(lo, v(lo, (0, 0, 282)), 58, 37), sleeve(hi, v(hi, seat), 56, 33), sleeve(seat, v(seat, hi), 50, 33), sleeve(seat, v(seat, (0, 0, 282)), 54, 34),
           sleeve((0, 0, 282), v((0, 0, 282), lo), 62, 37), sleeve((0, 0, 282), v((0, 0, 282), seat), 60, 34),
           sleeve(on(m["low"], m["up"], 6), m["up"], 42, 41), sleeve(on(m["top"], m["up"], -6), down(m["up"]), 42, 41)]
    w("lugs", mesh(join(*lug, blend=3), 1.1))
    w("panel", mesh(join(limb([(0, 72.0, 511), (0, 94.7, 584)], 31.4), blend=0), 1.0))
    w("fork", mesh(cut(join(bent([(30, -455, 655), (39, -478, 570), (46, -510, 478), (52, -552, 398), (57, -600, 341)], [(17, 27, 27), (17, 26, 26), (15, 22, 22), (13, 17, 17), (12, 14, 14)]), blend=4), beyond(m["crown"], m["up"])), 1.2))
    w("crown", mesh(join(limb([(-31, -455, 660), (31, -455, 660)], (22, 32, 26)), limb([(0, -453, 660), on(m["low"], m["up"], -1)], 36), blend=5), 1.2))
    # the old kind of stem goes down into the head tube; one bolt on top, one under the bar
    top = on(m["top"], m["up"], 4)
    w("quill", mesh(join(limb([on(m["top"], m["up"], 0), on(m["top"], m["up"], 14)], 38), limb([top, (0, -397, 886), (0, -428, 899), (0, -470, 900)], [25, 26, 27, 26]),
                        cut(limb([(-24, -490, 900), (24, -490, 900)], 40), side(23)), limb([(0, -394, 890), (0, -391, 903)], 15), blend=5), 1.2))
    w("seatpost", mesh(join(limb([(0, 158, 800), (0, 181, 892)], 26), slab((0, 184, 900), (46, 42, 24), 7), blend=5), 1.3))
    w("rim", rim(321, 19, 24, True)); w("tyre", tyre(340, 30)); w("tyre_line", walls(340, 30, 313, 334)); w("spokes", spokes(304, 32, 2.2))
    # side-pull brakes that press on the rim
    front = join(limb([(0, -470, 690), (26, -486, 676), (34, -492, 648), (17, -478, 620)], [(16, 14, 16), (10, 11, 12), (9, 11, 11), (8, 12, 12)], True), limb([(0, -452, 690), (0, -484, 688)], 13), blend=4)
    rear = join(limb([(0, 180, 646), (26, 190, 634), (33, 200, 606), (17, 222, 578)], [(16, 14, 16), (10, 11, 12), (9, 11, 11), (8, 12, 12)], True), limb([(0, 190, 652), (0, 166, 640)], 12),
                limb([(-29, 206, 664), (29, 206, 664)], 10), limb([(0, 206, 664), (0, 184, 650)], 9), blend=4)
    w("brakes", np.concatenate([mesh(front, 1.0), mesh(rear, 1.0)]))
    w("pads", both(np.concatenate([mesh(slab((14.5, -474, 616), (6, 36, 10), 3, 24), .9), mesh(slab((14.5, 225, 575), (6, 10, 36), 3, 40), .9)])))
    w.share("road", "rails chain derailleur guide_wheels front_derailleur bar tape tape_edge trim hoods levers paddles mount computer screen buttons saddle cassette chainrings crankset pedal")


def gravel(w):
    m = dict(CROSS, rear=(437, 344), front=(-597, 344)); y, z = m["rear"]
    w("frameset", mesh(cut(join(
        limb([(0, -2, 286), (0, -205, 520), (0, -404, 752)], [(54, 58, 58), (50, 62, 62), (46, 60, 60)]),
        limb([on(m["low"], m["up"], -6), on(m["low"], m["up"], 75), on(m["top"], m["up"], 6)], [(52, 58, 58), (45, 50, 50), (48, 50, 50)]),
        limb([(0, 134, 768), (0, -40, 792), (0, -210, 816), (0, -374, 832)], [(32, 32, 32), (38, 26, 26), (40, 30, 30), (40, 42, 42)]),
        limb([(0, 0, 286), (0, 76, 530), (0, 164, 812)], [(46, 48, 48), (34, 38, 38), (35, 37, 37)]),
        limb([(-46, 0, 280), (46, 0, 280)], 54),
        limb([(26, 22, 278), (40, 110, 282), (47, 235, 300), (65, 431, 340)], [(22, 40, 40), (13, 34, 34), (13, 30, 30), (14, 24, 24)], True),
        blend=16), lambda p: np.maximum(wheel(y, z, 356)(p), np.abs(p[:, 0]) - 28), *shell_cuts(m), blend=1), 2.0))
    w("stays", mesh(join(limb([(10, 118, 668), (34, 178, 640), (46, 290, 530), (60, 396, 400), (65, 432, 348)], [(15, 26, 26), (14, 23, 23), (13, 20, 20), (13, 20, 20), (13, 25, 25)], True), blend=6), 1.4))
    w("fork", mesh(cut(join(
        limb([(-18, -437, 700), (18, -437, 700)], (46, 46, 40)),
        limb([(18, -440, 700), (39, -454, 664), (46, -478, 612), (51, -532, 482), (56, -580, 382), (58, -597, 344)], [(28, 44, 40), (20, 48, 48), (17, 47, 47), (15, 44, 44), (14, 34, 34), (14, 27, 27)], True),
        blend=12), beyond(m["crown"], m["up"]), blend=1), 1.6))
    w("rim", rim(316, 34, 30)); w("tyre", np.concatenate([tyre(340.5, 43), knobs(344, 43, 72)])); w("tyre_line", walls(340.5, 43, 300, 320)); w("spokes", spokes(284, 28, 2.4))
    w.share("cross", "seatpost rails saddle saddle_base chain derailleur derailleur_body guide_wheels bar tape tape_orange tape_edge tape_edge_orange trim hoods levers lever_caps paddles mount stem stem_bolts stem_cap spacers computer screen buttons caliper rotor cassette chainrings crankset pedal")


def touring(w):
    m = CROSS; y, z = m["rear"]; fy, fz = m["front"]; seat = (0, 162, 806)
    tubes, lo, hi = steel_frame(m, seat, 1.1)
    chainstay = limb([(22, 26, 280), (37, 120, 288), (46, 240, 304), (64, 431, 338)], [(20, 28, 28), (13, 24, 24), (14, 20, 20), (11, 17, 17)], True)
    w("frameset", mesh(cut(join(*tubes, chainstay, slab((64, 436, 344), (8, 32, 32), 3, pair=True), blend=7), *shell_cuts(m)), 1.7))
    w("stays", mesh(limb([(12, 160, 794), (33, 216, 700), (46, 310, 540), (58, 404, 392), (64, 434, 350)], [16, 15, 14, 13, 13], True), 1.3))
    w("fork", mesh(cut(join(limb([(-26, -438, 700), (26, -438, 700)], (30, 36, 30)), bent([(30, -440, 698), (42, -462, 620), (49, -498, 520), (54, -548, 420), (57, -597, 345)], [(20, 32, 32), (19, 30, 30), (17, 27, 27), (15, 21, 21), (13, 17, 17)]), blend=7),
                                beyond(m["crown"], m["up"])), 1.3))
    w("rim", rim(318, 24, 27, True)); w("tyre", tyre(344, 38)); w("tyre_line", walls(344, 38, 327, 330)); w("spokes", spokes(300, 32, 2.4))
    # mudguards, a curved strip round each tyre, with its stays
    guard = [(x * 27, 353 + 7 * (1 - x * x)) for x in np.linspace(-1, 1, 9)] + [(x * 25, 351 + 7 * (1 - x * x)) for x in np.linspace(1, -1, 9)]
    wire = lambda ay, az, deg, r, x: rod([(x, ay, az), (28, ay + r * np.sin(np.radians(deg)), az + r * np.cos(np.radians(deg)))], 5)
    w("guards", np.concatenate([move(turn(guard, 80, -72, 118), (0, y, z)), move(turn(guard, 80, -44, 124), (0, fy, fz))]))
    w("guard_wires", both(np.concatenate([wire(y, z, 62, 354, 62), wire(y, z, 104, 354, 62), wire(fy, fz, 78, 354, 58), wire(fy, fz, 112, 354, 58)])))
    # rack over the rear wheel
    top = z + 384
    rack = [both(rod(smooth([(46, 222, top - 6), (56, 262, top), (58, 420, top), (58, 590, top), (40, 640, top), (0, 650, top)]), 11)), both(rod([(66, 436, 352), (62, 372, top)], 10)), both(rod([(66, 440, 352), (62, 500, top)], 10)),
            both(rod([(66, 442, 352), (62, 600, top)], 10)), both(rod([(46, 222, top - 6), (20, 178, top - 6)], 9)), rod([(-58, 330, top), (58, 330, top)], 9), rod([(-58, 460, top), (58, 460, top)], 9), rod([(-58, 580, top), (58, 580, top)], 9),
            both(rod([(20, 268, top + 1), (20, 645, top + 1)], 8))]
    w("rack", np.concatenate(rack))
    w.share("cross", "seatpost rails saddle saddle_base chain derailleur derailleur_body guide_wheels front_derailleur bar tape tape_orange tape_edge tape_edge_orange trim hoods levers lever_caps paddles mount stem stem_bolts stem_cap spacers computer screen buttons caliper rotor cassette chainrings crankset pedal")


def arc(y, z, r, half, x, thick, start, end):
    """A curved plate on both sides of a wheel; angles as in turn."""
    m = np.radians((start + end) / 2); w = np.radians(end - start) / 2
    def f(p):
        q, h = p[:, 1] - y, p[:, 2] - z; d = np.hypot(q, h); t = np.abs((np.arctan2(q, h) - m + np.pi) % (2 * np.pi) - np.pi)
        k = np.column_stack([np.abs(np.abs(p[:, 0]) - x) - thick / 2 + 3, np.abs(d - r) - half + 3, (t - w) * r + 3])
        return np.linalg.norm(np.maximum(k, 0), axis=1) + np.minimum(k.max(1), 0) - 3
    e = r + half; f.box = (A(-x - thick, y - e, z - e), A(x + thick, y + e, z + e)); return f


def strip(on, path, wide, out=1.2, inner=6):
    """A line of light along (y, z) points, a little proud of what it lies on."""
    P = np.array(path, float)
    def f(p):
        d = np.full(len(p), 1e9)
        for a, b in zip(P, P[1:]):
            q = p[:, 1:] - a; e = b - a; t = np.clip(q @ e / (e @ e), 0, 1); d = np.minimum(d, np.linalg.norm(q - t[:, None] * e, axis=1))
        return np.maximum(np.maximum(on(p) - out, d - wide / 2), inner - np.abs(p[:, 0]))
    f.box = (A(on.box[0][0] - 2, *(P.min(0) - wide)), A(on.box[1][0] + 2, *(P.max(0) + wide))); return f


def future(w):
    """Wheels without hubs, held at the rim; a V instead of a triangle; no chain to be seen."""
    m = ROAD; y, z = m["rear"]; fy, fz = m["front"]
    beam = [(0, 0), (-215, 230), (-424, 455)]; mast = [(0, 0), (72, 230), (152, 482)]
    at = lambda path, away: [(a + away[0], b + 290 + away[1]) for a, b in path]
    shell = cut(join(
        limb([(0, *q) for q in at(beam, (0, 0))], [(48, 92, 92), (42, 100, 100), (40, 96, 96)]),
        limb([on(m["low"], m["up"], -6), on(m["low"], m["up"], 80), on(m["top"], m["up"], 6)], [(46, 70, 66), (40, 84, 76), (45, 64, 62)]),
        limb([(0, *q) for q in at(mast, (0, 0))], [(46, 86, 86), (34, 84, 84), (27, 60, 60)]),
        limb([(0, 146, 760), (0, 184, 890)], [(26, 58, 58), (24, 46, 40)]),
        limb([(-46, 0, 280), (46, 0, 280)], 64),
        limb([(20, 20, 300), (23, 84, 314), (22, 124, 330)], [(24, 70, 70), (15, 52, 52), (8, 26, 26)], True),
        blend=26), lambda p: np.maximum(wheel(y, z, 349)(p), np.abs(p[:, 0]) - 19), *shell_cuts(m), blend=1)
    w("frameset", mesh(shell, 2.0))
    side_line = np.array([-.73, -.683]) * 30
    w("lines", np.concatenate([mesh(strip(shell, [(-398 + side_line[0], 715 + side_line[1]), (-215 + side_line[0], 520 + side_line[1]), (-52 + side_line[0], 345 + side_line[1])], 7), 1.0),
                               mesh(strip(shell, [(40, 415), (72, 520), (146, 754)], 7), 1.0)]))
    w("seatpost", mesh(slab((0, 183, 899), (44, 46, 24), 6), 1.3))
    w("fairing", mesh(arc(y, z, 301, 20, 23, 11, -150, -28), 1.4))
    w("fork", mesh(cut(join(
        limb([(-16, -450, 676), (16, -450, 676)], (44, 62, 46)),
        limb([(16, -452, 668), (25, -464, 640), (25, -480, 606)], [(24, 60, 50), (15, 56, 50), (12, 50, 46)], True),
        arc(fy, fz, 301, 20, 24, 11, -12, 78), blend=12), beyond(m["crown"], m["up"]), blend=1), 1.5))
    glow = lambda a, b: both(turn([(28.0, 298), (29.9, 298), (29.9, 304), (28.0, 304)], 60, a, b))
    w("fork_lines", move(glow(-6, 72), (0, fy, fz))); w("fairing_lines", move(glow(-144, -34), (0, y, z)))
    w("quill", mesh(join(limb([on(m["top"], m["up"], 0), on(m["top"], m["up"], 20)], [(44, 60, 40), (38, 60, 40)]), limb([(0, -404, 868), (0, -440, 893), (0, -488, 900)], [(38, 56, 40), (46, 52, 26), (70, 40, 32)]), blend=14), 1.3))
    w("tyre", tyre(340, 30)); w("rim", turn([(-14, 312), (-15, 306), (-15, 284), (-11, 278), (11, 278), (15, 284), (15, 306), (14, 312)], 160))
    w("rim_line", np.concatenate([both(turn([(14.8, 283), (16.4, 283), (16.4, 290), (14.8, 290)], 48, a, a + 104)) for a in (0, 120, 240)]))
    # a closed drive: a disc instead of the chainrings
    w("disc", turn([(-50, 0), (-50, 92), (-47, 96), (-42, 96), (-39, 92), (-39, 0)], 96)); w("disc_line", turn([(-51.4, 82), (-51.4, 88), (-49.6, 88), (-49.6, 82)], 96))
    w.share("road", "rails bar tape tape_edge trim hoods levers paddles mount computer screen buttons saddle crankset pedal")


BIKES = dict(aero=aero, steel=steel, gravel=gravel, touring=touring, future=future)


class Folder:
    def __init__(self, path, shared): self.path, self.shared = path, shared; os.makedirs(path, exist_ok=True)

    def __call__(self, name, tri): write(self.path, name, tri); print("%-8s %-12s %7d triangles  %s to %s" % (os.path.basename(self.path), name, len(tri), tri.min((0, 1)).round(), tri.max((0, 1)).round()), flush=True)

    def share(self, bike, names):
        for n in names.split(): shutil.copy(os.path.join(self.shared[bike], n + ".stl"), self.path)


def make(name, road, cross, out): BIKES[name](Folder(os.path.join(out, name), dict(road=road, cross=cross)))


if __name__ == "__main__":
    road, cross, out = sys.argv[1:4]
    with ProcessPoolExecutor(4) as pool:
        for job in [pool.submit(make, n, road, cross, out) for n in sys.argv[4:] or BIKES]: job.result()
