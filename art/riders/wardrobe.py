"""Makes the other clothes of the wardrobe from the riders' own parts:

  uv run --with numpy,scipy,scikit-image python art/riders/wardrobe.py FOLDER [NAME ...]

FOLDER holds the exported STL files of generate.py and heads.py; the new parts are written next to them (or only those
whose name starts with NAME). Every garment is a distance field: the sculpted body or cloth plus some millimetres, joined
with simple shapes and cut. So it fits wherever the body bends. Axes as in generate.py: x = left, y = back, z = up, mm."""
import os, sys, tempfile
from concurrent.futures import ProcessPoolExecutor
import numpy as np
from scipy.interpolate import PchipInterpolator
from scipy.ndimage import label, map_coordinates
from scipy.sparse import coo_matrix
from scipy.sparse.csgraph import connected_components
from scipy.spatial import cKDTree
from skimage.measure import marching_cubes

FOLDER, ONLY = sys.argv[1], sys.argv[2:]
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
CACHE = os.environ.setdefault("WARDROBE", tempfile.mkdtemp())      # shared by the worker processes
sys.argv = [sys.argv[0], tempfile.mkdtemp()]      # generate.py writes its part files there and lends its measurements
import generate as g
V = g.V


# --- fields: f(points) -> distance in mm, negative inside

def read(name):
    raw = open(os.path.join(FOLDER, name + ".stl"), "rb").read()
    n = int.from_bytes(raw[80:84], "little")
    return np.frombuffer(raw[84:84 + n * 50], dtype=np.dtype([("n", "<3f4"), ("v", "<9f4"), ("a", "<u2")]))["v"].reshape(-1, 3, 3).astype(float)


def write(name, tri):
    out = np.zeros(len(tri), dtype=np.dtype([("n", "<3f4"), ("v", "<9f4"), ("a", "<u2")]))
    out["v"] = tri.reshape(-1, 9)
    with open(os.path.join(FOLDER, name + ".stl"), "wb") as f: f.write(b"\0" * 80 + len(tri).to_bytes(4, "little") + out.tobytes())
    print("%-18s %7d triangles  %s to %s" % (name, len(tri), tri.min((0, 1)).round(), tri.max((0, 1)).round()), flush=True)


def surface(tri):
    """A closed mesh as a field."""
    done = []
    while len(tri):                               # large flat triangles need more points than their middle
        big = np.linalg.norm(tri - np.roll(tri, 1, 1), axis=2).max(1) > 5
        done.append(tri[~big]); a, b, c = tri[big].transpose(1, 0, 2); x, y, z = (a + b) / 2, (b + c) / 2, (c + a) / 2
        tri = np.concatenate([np.stack(k, 1) for k in ((a, x, z), (x, b, y), (z, y, c), (x, y, z))])
    tri = np.concatenate(done)
    c = tri.mean(1); n = np.cross(tri[:, 1] - tri[:, 0], tri[:, 2] - tri[:, 0]); a = np.linalg.norm(n, axis=1)
    ok = a > 1e-6; c, n = c[ok], n[ok] / a[ok, None]
    _, one = np.unique(np.column_stack([c / 2, n * 2]).round().astype(np.int16), axis=0, return_index=True); c, n = c[one], n[one]
    return cloud(c, n)


def cloud(c, n):
    tree = cKDTree(c)
    def f(p):
        d, i = tree.query(p)
        flat = ((p - c[i]) * n[i]).sum(1)
        t = np.clip(d / 4 - 1, 0, 1)
        return flat * (1 - t) + np.where(flat < -.35 * d, -d, d) * t
    f.points = (c, n)
    return f


def skin(*names):
    """Several parts that touch, as one body: the faces between them are left out."""
    fields = [surface(read(x)) for x in names]
    c, n = [], []
    for k, f in enumerate(fields):
        p, m = f.points; keep = np.ones(len(p), bool)
        for j, o in enumerate(fields):
            if j != k: keep &= o(p + m * 1.5) > 0
        c.append(p[keep]); n.append(m[keep])
    return cloud(np.concatenate(c), np.concatenate(n))


def solid(d):
    """There are no hollows inside a body."""
    part, _ = label(d > 0); return np.where((part > 0) & (part != part[0, 0, 0]), -np.abs(d) - 1, d)


def grid(name, make, box, cell):
    """A field sampled once and then read off between the points, which is much faster."""
    lo, hi = np.asarray(box[0], float), np.asarray(box[1], float); n = np.ceil((hi - lo) / cell).astype(int) + 1
    file = os.path.join(CACHE, name + ".npy")
    if not os.path.exists(file):
        p = np.stack(np.meshgrid(*[lo[i] + np.arange(n[i]) * cell for i in range(3)], indexing="ij"), -1).reshape(-1, 3)
        real = make(); m = np.ceil((hi - lo) / (cell * 5)).astype(int) + 2      # exact only within 16 mm of the surface
        q = np.stack(np.meshgrid(*[lo[i] + np.arange(m[i]) * cell * 5 for i in range(3)], indexing="ij"), -1).reshape(-1, 3)
        out = map_coordinates(real(q).reshape(m), ((p - lo) / cell / 5).T, order=1, mode="nearest")
        near = np.abs(out) < 16 + cell * 2; out[near] = real(p[near])
        np.save(file, solid(out.reshape(n)).astype(np.float32))
    d = np.load(file, mmap_mode="r")
    return lambda p: map_coordinates(d, ((p - lo) / cell).T, order=1, mode="nearest")


def ell(at, d):
    r = np.broadcast_to(np.asarray(d, float) / 2, 3)
    def f(p):
        q = (p - at) / r; k = np.linalg.norm(q, axis=1); j = np.linalg.norm(q / r, axis=1)
        return np.where(k < 1e-6, -r.min(), k * (k - 1) / np.maximum(j, 1e-9))
    return f


def limb(pts, d, blend=3):
    """Ellipsoids of these diameters, drawn along a line."""
    pts = [np.asarray(p, float) for p in pts]
    d = [np.broadcast_to(np.asarray(x, float), 3) for x in (d if isinstance(d, list) else [d] * len(pts))]
    def f(p):
        out = None
        for a, b, da, db in zip(pts, pts[1:], d, d[1:]):
            s = 2 / (da + db); u = (b - a) * s
            t = np.clip(((p - a) * s @ u) / max(u @ u, 1e-9), 0, 1)[:, None]
            r = (da + (db - da) * t) / 2; q = (p - a - (b - a) * t) / r
            k = np.linalg.norm(q, axis=1); j = np.linalg.norm(q / r, axis=1)
            one = np.where(k < 1e-6, -r.min(1), k * (k - 1) / np.maximum(j, 1e-9))
            out = one if out is None else melt(out, one, blend)
        return out
    return f


def melt(a, b, k):      # smooth union of two arrays of distances
    if k <= 0: return np.minimum(a, b)
    h = np.maximum(k - np.abs(a - b), 0) / k
    return np.minimum(a, b) - h * h * k / 4


def join(*fs, blend=4.0):
    def f(p):
        out = fs[0](p)
        for x in fs[1:]: out = melt(out, x(p), blend)
        return out
    return f


def cut(a, *fs, blend=0.0):
    def f(p):
        out = a(p)
        for x in fs: out = -melt(-out, x(p), blend)
        return out
    return f


def keep(a, *fs, blend=0.0): return cut(a, *[(lambda p, x=x: -x(p)) for x in fs], blend=blend)
def grow(a, by): return lambda p: a(p) - (by(p) if callable(by) else by)
def behind(at, d):      # everything on the near side of a plane that looks along d
    d = g.n(np.asarray(d, float)); return lambda p: (p - at) @ d
def beyond(at, d): return behind(at, -np.asarray(d, float))
def pair(a): return lambda p: a(np.column_stack([np.abs(p[:, 0]), p[:, 1:]]))
def step(x, a, b): t = np.clip((x - a) / (b - a), 0, 1); return t * t * (3 - 2 * t)


def mesh(f, lo, hi, cell):
    """Marching cubes, looking closely only near the surface."""
    lo, hi = np.asarray(lo, float), np.asarray(hi, float); K = 8
    n = np.ceil((hi - lo) / (cell * K)).astype(int)
    ax = [lo[i] + np.arange(n[i]) * cell * K for i in range(3)]
    near = np.stack(np.meshgrid(*ax, indexing="ij"), -1).reshape(-1, 3)
    d = f(near + cell * K / 2)
    out = np.empty(n * K, np.float32)
    out[:] = np.repeat(np.repeat(np.repeat(d.reshape(n), K, 0), K, 1), K, 2)
    todo = np.flatnonzero(np.abs(d) < cell * K * 1.35)
    cube = np.stack(np.meshgrid(*[np.arange(K) * cell] * 3, indexing="ij"), -1).reshape(-1, 3)
    for part in np.array_split(todo, max(1, len(todo) // 400)):
        v = f((near[part][:, None] + cube).reshape(-1, 3)).reshape(-1, K, K, K)
        for k, b in zip(part, v):
            i, j, l = np.unravel_index(k, n)
            out[i * K:i * K + K, j * K:j * K + K, l * K:l * K + K] = b
    out = solid(out)
    v, t, _, _ = marching_cubes(out, 0.0, spacing=(cell,) * 3, gradient_direction="descent")
    tri = (v + lo)[t]                             # crumbs and hollows inside are left out
    n, piece = connected_components(coo_matrix((np.ones(len(t) * 2), (t[:, :2].T.reshape(-1), t[:, 1:].T.reshape(-1))), (len(v),) * 2), False)
    size = np.bincount(piece[t[:, 0]], (tri[:, 0] * np.cross(tri[:, 1], tri[:, 2])).sum(1) / 6, n)
    sign = np.sign(size[np.argmax(np.abs(size))])
    if sign < 0: tri = tri[:, ::-1]
    return tri[(size * sign > max(80, .02 * abs(size).max()))[piece[t[:, 0]]]]


# --- the riders' measurements

class Body:
    def __init__(self, man):
        g.man = man; g.M = (lambda w, m: m) if man else (lambda w, m: w); g.joints()
        self.man, self.pre = man, "man_" if man else ""
        self.SH, self.EL, self.ua, self.fa, self.th, self.sh, self.KN, self.AN = g.SH, g.EL, g.ua, g.fa, g.th, g.sh, g.KN, g.AN
        self.edge = g.M(162, 182)                 # where the sleeves begin

    def along(self, axis, p):                     # how far along a limb
        d = axis(1) - axis(0); q = np.column_stack([np.abs(p[:, 0]), p[:, 1:]])
        return (q - axis(0)) @ d

    def after(self, axis, t): return lambda p: t - self.along(axis, p)      # a region: beyond t
    def before(self, axis, t): return lambda p: self.along(axis, p) - t

    def sleeve(self, t):                          # the arm beyond t, but not the hip below it
        near = pair(limb([self.ua(0), self.ua(310)], [190, 190])); return lambda p: np.maximum(t - self.along(self.ua, p), near(p))

    def shin(self, t):                            # the lower leg beyond t, but not the thigh behind a bent knee
        def f(p):
            q = np.column_stack([np.abs(p[:, 0]), p[:, 1:]]) - self.sh(0)
            up = self.th(0) - self.th(1)          # nearer to the shin's direction than to the thigh's
            return np.maximum(t - self.along(self.sh, p), q @ up - q @ (self.sh(1) - self.sh(0)))
        return f

    def jersey(self): return grid(self.pre + "jersey", lambda: skin(*[self.pre + x for x in ("jersey_white", "jersey_stripe", "jersey_blue", "jersey_hem")]), BOX["jersey"], 4)
    def arm(self): return grid(self.pre + "arms", lambda: surface(read(self.pre + "arms")), BOX["arms"], 3)
    def shorts(self): return grid(self.pre + "shorts", lambda: surface(read(self.pre + "shorts")), BOX["legs"], 4)
    def legs(self): return grid(self.pre + "legs", lambda: surface(read(self.pre + "legs")), BOX["legs"], 3)


UP = g.n(g.P(335, 415)); FRONT = g.n(g.P(415, -335)); SPINE = V(0, -80, 1172)
def back(p): return (p - SPINE) @ UP, (p - SPINE) @ FRONT                # up the back, towards the belly
def band(p, vee=34): return (p - SPINE) @ UP - vee * np.abs(p[:, 0]) / 420 + vee      # as in generate.py
BOX = {"jersey": ([-330, -480, 900], [330, 400, 1520]), "arms": ([-330, -620, 860], [330, -60, 1440]), "legs": ([-240, -480, 280], [240, 300, 1140]),
       "hand": ([-60, -190, -80], [110, 110, 110]), "shoe": ([-65, -170, -40], [65, 120, 150]), "helmet": ([-190, -230, -90], [190, 260, 240])}


def folds(p, size):     # soft creases across the back frame
    s, t = back(p)
    return size * (np.sin(s / 17 + p[:, 0] / 44 + 1.3 * np.sin(p[:, 0] / 60)) * .6 + np.sin(s / 31 - p[:, 0] / 38) * .4)


# --- jerseys. "jersey_..." is the part on the trunk, "sleeves_..." the part on the arms that shows in first person too.

def jersey_long(b):
    base = b.jersey(); arm = b.arm()
    def thick(p):
        t = b.along(b.ua, p); r = b.along(b.fa, p)
        near = np.exp(-((r - 6) / 42) ** 2)
        return 8.5 - 4.6 * step(t, 200, 290) - .9 * step(r, 60, 230) + near * 1.5 * np.sin(r / 5.5)
    sleeve = keep(grow(arm, thick), b.after(b.ua, 178))
    whole = keep(join(cut(base, b.sleeve(196)), sleeve, blend=10), b.before(b.fa, 243))
    tri = mesh(whole, [-330, -620, 860], [330, 400, 1520], 2.6)
    c = tri.mean(1); outer = (b.along(b.ua, c) > 192) & (np.abs(c[:, 0]) > b.edge + 10) & (c[:, 1] < -190)      # one skin in two parts: no seam
    write(b.pre + "jersey_long", tri[~outer]); write(b.pre + "sleeves_long", tri[outer])
    out = whole
    write(b.pre + "cuffs_long", mesh(keep(grow(out, 1.4), b.after(b.fa, 226), b.before(b.fa, 243.5)), *BOX["arms"], 1.4))


def jersey_loose(b):
    base = b.jersey(); arm = b.arm()
    def thick(p):
        s, t = back(p); low = 1 - step(s, -190, 120); belly = step(t, -40, 90)
        on = step(np.abs(p[:, 0]), b.edge - 30, b.edge + 10)
        body = 2.5 + low * (3 + 13 * belly) + folds(p, 1.0 + 2.2 * low)
        a = b.along(b.ua, p); arm = 3 + 8 * step(a, 60, 230) + 1.6 * np.sin(a / 13 + p[:, 2] / 25)
        return body * (1 - on) + arm * on
    sleeve = keep(grow(arm, 13), b.after(b.ua, 180), b.before(b.ua, 236))
    whole = join(grow(base, thick), sleeve, blend=8)
    whole = cut(whole, b.sleeve(232))
    whole = cut(whole, lambda p: back(p)[0] + 216)                      # straight hem
    write(b.pre + "jersey_loose", mesh(whole, *BOX["jersey"], 2.6))
    r = g.P(212, 1440); q = g.P(231, 1465); d = g.M([[132, 122, 112], [120, 112, 104]], [[148, 138, 128], [138, 130, 122]])
    write(b.pre + "collar_loose", mesh(cut(limb([r, q], d), ell(g.P(262, 1510), [104, 100, 70] if not b.man else [120, 114, 70])), [-100, -330, 1360], [100, -110, 1530], 1.6))


def jersey_vest(b):
    base = b.jersey()
    def thick(p):
        s, t = back(p); return 4.2 + folds(p, .5) + 2.0 * (1 - step(s, -200, -120)) * step(-t, 0, 60)
    around = pair(limb([b.SH, b.ua(260)], g.M([148, 160], [166, 176])))
    hole = lambda p: np.maximum(18 - b.along(b.ua, p), around(p))       # the arm and what is close to it
    vest = cut(grow(base, thick), hole, blend=3)
    vest = cut(vest, lambda p: band(p) + 212)
    write(b.pre + "jersey_vest", mesh(vest, *BOX["jersey"], 2.6))
    under = np.concatenate([read(b.pre + "jersey_" + x) for x in ("blue", "stripe", "white")]); c = under.mean(1)
    write(b.pre + "jersey_vest_sleeves", under[(hole(c) < 14) & (np.abs(base(c)) < 1.5)])
    trim = keep(cut(grow(base, lambda p: thick(p) + 1.4), lambda p: hole(p) - .6), lambda p: hole(p) - 10)
    write(b.pre + "jersey_vest_edge", mesh(trim, *BOX["jersey"], 1.8))
    flash = keep(grow(base, lambda p: thick(p) + 1.1), lambda p: np.abs(back(p)[0] - 20) - 9, lambda p: back(p)[1] + 25)
    flash = cut(flash, lambda p: hole(p) - 12)
    write(b.pre + "jersey_vest_strip", mesh(flash, *BOX["jersey"], 1.8))
    zip_ = limb([g.P(330, 1420), g.P(300, 1330), g.P(230, 1210), g.P(120, 1080)], 2)
    write(b.pre + "jersey_vest_zip", mesh(keep(grow(base, lambda p: thick(p) + 1.2), lambda p: np.abs(p[:, 0]) - 3.2, lambda p: -back(p)[1], lambda p: -band(p) - 200), *BOX["jersey"], 1.6))
    d = g.M([[136, 126, 120], [122, 116, 110]], [[152, 142, 136], [140, 134, 128]])
    collar = cut(limb([g.P(210, 1438), g.P(246, 1484)], d), ell(g.P(272, 1532), g.M([112, 108, 104], [128, 124, 116])))
    write(b.pre + "collar_vest", mesh(collar, [-100, -350, 1360], [100, -110, 1560], 1.6))


# --- bibs

def below(tri, b, t):                             # only the skin that shows; its open edge lies under the cloth
    return tri[b.shin(t)(tri.mean(1)) < 0]


def bibs_knee(b):
    shorts, legs = b.shorts(), b.legs()
    def thick(p):
        r = b.along(b.sh, p); return 3.6 + 1.0 * np.exp(-((r + 4) / 34) ** 2) * np.sin(r / 5)
    lower = keep(grow(legs, thick), b.after(b.th, 285))
    whole = cut(join(cut(shorts, b.after(b.th, 292)), lower, blend=8), b.shin(84))
    write(b.pre + "bibs_knee", mesh(whole, *BOX["legs"], 2.2))
    write(b.pre + "bibs_knee_band", mesh(keep(grow(whole, 1.4), b.shin(68)), *BOX["legs"], 1.4))
    write(b.pre + "legs_knee", below(read(b.pre + "legs"), b, 52))


def bibs_tights(b):
    shorts, legs = b.shorts(), b.legs()
    socks = grid(b.pre + "socks", lambda: surface(read(b.pre + "socks")), BOX["legs"], 3)
    def thick(p):
        r = b.along(b.sh, p); return 3.6 + 1.0 * np.exp(-((r + 4) / 34) ** 2) * np.sin(r / 5) + .9 * step(r, 330, 370) * np.sin(r / 4)
    lower = keep(join(grow(legs, thick), grow(socks, lambda p: thick(p) - 1.8), blend=5), b.after(b.th, 285))
    whole = keep(join(cut(shorts, b.after(b.th, 292)), lower, blend=8), b.before(b.sh, 398))
    write(b.pre + "bibs_tights", mesh(whole, *BOX["legs"], 2.2))
    side = keep(grow(whole, 1.1), b.after(b.th, 130), lambda p: np.abs(p[:, 1] - centre(b, p)) - 7, lambda p: 128 - np.abs(p[:, 0]) - 14 * step(b.along(b.sh, p), 0, 160))
    write(b.pre + "bibs_tights_stripe", mesh(side, *BOX["legs"], 1.8))
    write(b.pre + "socks_tights", below(read(b.pre + "socks"), b, 384))


def centre(b, p):       # y of the leg's middle at this height
    pts = np.array([b.th(100), b.th(300), b.KN, b.sh(200), b.sh(425)]); o = np.argsort(pts[:, 2])
    return np.interp(p[:, 2], pts[o, 2], pts[o, 1])


def bibs_loose(b):
    shorts, legs = b.shorts(), b.legs()
    def thick(p):
        t = b.along(b.th, p); inner = step(np.abs(p[:, 0]), 40, 95)
        a = step(t, 40, 170) * (6 + 11 * step(t, 170, 330)) * (.35 + .65 * inner)
        return a + step(t, 90, 200) * 1.9 * np.sin(t / 15 + p[:, 0] / 17 + p[:, 1] / 40)
    body = join(cut(shorts, b.after(b.th, 292)), keep(grow(legs, 8), b.after(b.th, 284)), blend=10)
    whole = keep(grow(body, thick), b.before(b.th, 356))
    hollow = keep(grow(legs, lambda p: 1.5 + .55 * thick(p)), b.after(b.th, 338))       # the leg comes out of an open hem
    whole = cut(whole, hollow, blend=2)
    write(b.pre + "bibs_loose", mesh(whole, *BOX["legs"], 2.2))
    outer = lambda lo, hi, w: [lambda p: lo - b.along(b.th, p), lambda p: b.along(b.th, p) - hi, lambda p: np.abs((p - b.th(0)) @ g.n(b.th(0, 1) - b.th(0))) - w, lambda p: 118 - np.abs(p[:, 0])]
    pocket = keep(grow(whole, 2.6), *outer(186, 288, 36), blend=2)
    flap = keep(grow(whole, 4.4), *outer(180, 206, 39), blend=1)
    write(b.pre + "bibs_loose_pocket", mesh(join(pocket, flap, blend=0), *BOX["legs"], 1.8))
    write(b.pre + "bibs_loose_hem", mesh(cut(keep(grow(whole, 1.3), b.after(b.th, 342), b.before(b.th, 356.5)), hollow, blend=1), *BOX["legs"], 1.6))


# --- gloves: the left hand, origin on the brake hood

def finger(i, more, upto=None):
    p, d = g.FING[i]; f = limb(p, [x + more for x in d], blend=3)
    return f if upto is None else keep(f, behind(p[0] * (1 - upto) + p[1] * upto, p[1] - p[0]))


def thumb(more): return limb(g.TH[1:], [28 + more, 21 + more, 16 + more], blend=3)


def hands(_):
    glove = grid("glove", lambda: surface(read("glove")), BOX["hand"], 1.6); fw = g.fw_; cu = g.cu
    bare = keep(join(grow(glove, -2.2), *[finger(i, 0) for i in range(4)], thumb(.6), limb([cu(238), cu(262), cu(285)], [g.V(57, 56, 55), g.V(54, 52, 50), g.V(58, 46, 44)]), blend=6), beyond(cu(238), fw))
    write("hand_bare", mesh(bare, *BOX["hand"], 1.0))
    long = join(glove, *[finger(i, 3.4) for i in range(4)], thumb(4.4), blend=5)
    write("glove_long", mesh(long, *BOX["hand"], 1.0))
    write("glove_long_pads", mesh(join(*[keep(finger(i, 5.0), beyond(g.FING[i][0][2] * .35 + g.FING[i][0][3] * .65, g.FING[i][0][3] - g.FING[i][0][2])) for i in range(4)],
        *[keep(finger(i, 5.4), beyond(g.FING[i][0][0] * .62 + g.FING[i][0][1] * .38, g.FING[i][0][1] - g.FING[i][0][0]), behind(g.FING[i][0][0] * .28 + g.FING[i][0][1] * .72, g.FING[i][0][1] - g.FING[i][0][0]), beyond(g.FING[i][0][0] + V(0, 0, -2), V(0, 0, 1))) for i in range(4)], blend=0), *BOX["hand"], .8))
    write("glove_long_cuff", mesh(keep(join(limb([cu(215), cu(262)], [g.V(71, 62, 60), g.V(71, 62, 60)]), grow(glove, 2.4), blend=2), beyond(cu(240), fw), behind(cu(259), fw), blend=1), cu(250) - 60, cu(250) + 60, .8))
    thick = join(grow(glove, 3.2), *[finger(i, 9.0) for i in range(4)], thumb(10), blend=9)
    write("glove_winter", mesh(thick, *BOX["hand"], 1.1))
    cuff = limb([cu(218), cu(240), cu(262), cu(272)], [g.V(80, 74, 72), g.V(76, 71, 69), g.V(70, 63, 61), g.V(70, 60, 58)])
    write("glove_winter_cuff", mesh(keep(cuff, beyond(cu(221), fw), behind(cu(268), fw)), cu(240) - 75, cu(240) + 75, 1.2))
    panel = keep(grow(thick, lambda p: 1.0 + 1.5 * np.abs(np.sin((p[:, 1] - 6) / 6.4))), lambda p: np.maximum(np.abs(p[:, 0] - 28) - 27, np.abs(p[:, 1] - 40) - 26), beyond(V(0, 0, 14), V(0, 0, 1)), blend=1.5)
    write("glove_winter_panel", mesh(panel, *BOX["hand"], .9))


# --- shoes: the left one, origin at the heel over the sole

def shoes(_):
    q = g.q
    hole = ell(q(0, -50, 108), [64, 68, 70])
    solid = join(limb([q(0, -66, 38), q(0, -30, 42), q(0, 20, 36), q(1, 78, 25), q(0, 122, 18)], [[66, 64, 76], [71, 76, 80], [77, 72, 68], [89, 72, 50], [74, 58, 38]], blend=12), blend=0)
    flat = beyond(V(0, 0, 3), V(0, 0, 1))
    # laces: rounded toe, tongue, six crossed laces with a bow, a knitted collar
    lace = keep(cut(join(solid, limb([q(0, -64, 62), q(0, -46, 76)], [[66, 66, 50], [74, 80, 40]]), blend=20), hole, blend=5), flat, blend=2)
    write("shoe_lace", mesh(lace, *BOX["shoe"], 1.1))
    def top(fld, x, f):       # height of the surface over a point
        zz = np.linspace(110, 0, 221); d = fld(np.column_stack([np.full(221, x), np.full(221, -f), zz])); i = np.argmax(d < 0); return zz[i]
    strands = []
    for f in (-2, 14, 30, 46, 62):
        for s in (1, -1):
            a = [q(s * x, f + k * 14, top(lace, s * x, f + k * 14) + .6) for x, k in ((17, 0), (9, .27), (0, .5), (-9, .73), (-17, 1))]
            strands.append(limb(a, 4.4, blend=1))
    bow = [limb([q(0, -4, top(lace, 0, -4) + 3), q(s * 13, -9, top(lace, s * 13, -9) + 7), q(s * 24, -2, top(lace, s * 24, -2) + 4), q(s * 12, -1, top(lace, s * 12, -1) + 4), q(0, -4, top(lace, 0, -4) + 3)], 3.8, blend=1) for s in (1, -1)]
    write("shoe_lace_laces", mesh(join(*strands, *bow, ell(q(0, -4, top(lace, 0, -4) + 3.5), 7), blend=1), *BOX["shoe"], .8))
    toe = keep(grow(lace, 1.2), lambda p: 84 + .006 * p[:, 0] ** 2 + p[:, 1], lambda p: p[:, 2] - 60, blend=1)
    heel = keep(grow(lace, 1.4), lambda p: 74 - p[:, 1] + .25 * (p[:, 2] - 40), blend=1)
    write("shoe_lace_caps", mesh(join(toe, heel, blend=0), *BOX["shoe"], 1.0))
    sole = lambda d, low, high, fl=0: limb([q(0, -68, low), q(0, -20, low + 1), q(0, 40, low - 1), q(1, 86, low - 2), q(0, 122, low + 1)], [[62 + d, 62 + d, high], [62 + d, 60, high], [76 + d, 64, high], [87 + d, 66, high], [70 + d, 58 + d, high]], blend=14)
    write("sole_lace", mesh(keep(sole(2, 1, 22), lambda p: -8 - p[:, 2], blend=2), *BOX["shoe"], 1.1))
    # high top for gravel: padded collar over the ankle, two straps, a sole with lugs
    shaft = join(limb([q(0, -64, 46), q(0, -53, 80), q(0, -52, 104)], [[70, 74, 70], [84, 92, 60], [92, 98, 34]], blend=14), blend=0)
    high = keep(join(solid, shaft, blend=18), flat, blend=2)
    high = cut(high, limb([q(0, -47, 142), q(0, -47, 112)], [[88, 92, 70], [72, 76, 60]]), blend=5)
    write("shoe_high", mesh(high, *BOX["shoe"], 1.2))
    write("shoe_high_collar", mesh(keep(grow(high, 1.8), lambda p: 94 + .08 * p[:, 1] - p[:, 2], blend=2), *BOX["shoe"], 1.2))
    strap = lambda f, w, tilt: lambda p: np.abs(-p[:, 1] - f + tilt * p[:, 0]) - w
    straps = keep(grow(high, 2.8), lambda p: 26 - p[:, 2], blend=1)
    write("shoe_high_straps", mesh(join(keep(straps, strap(8, 10, .12), blend=1), keep(straps, strap(44, 9, .12), blend=1), keep(grow(high, 1.4), lambda p: 88 + .006 * p[:, 0] ** 2 + p[:, 1], lambda p: p[:, 2] - 56, blend=1), blend=0), *BOX["shoe"], 1.1))
    lug = sole(5, -1, 24)
    write("sole_high", mesh(keep(cut(lug, lambda p: np.maximum(p[:, 2] + 6, 4.2 - np.abs((p[:, 1] + 6) % 19 - 9.5)), blend=1), lambda p: -13 - p[:, 2], lambda p: p[:, 2] - 8 - 4 * step(-p[:, 1], 96, 130), blend=1.5), *BOX["shoe"], 1.0))
    # overshoe: one smooth skin over shoe and ankle, a zip up the heel
    over = keep(join(grow(solid, 2.2), limb([q(0, -62, 50), q(0, -52, 78)], [[74, 80, 74], [84, 90, 74]]), blend=30), flat, blend=2)
    over = keep(over, lambda p: p[:, 2] - 104 - .1 * p[:, 1], blend=6)
    write("shoe_over", mesh(over, *BOX["shoe"], 1.2))
    write("shoe_over_zip", mesh(join(keep(grow(over, 1.5), lambda p: np.abs(p[:, 0]) - 3, lambda p: 60 - p[:, 1], lambda p: 22 - p[:, 2]), keep(grow(over, 1.2), lambda p: np.abs(p[:, 2] - 88 - .1 * p[:, 1]) - 5), blend=0), *BOX["shoe"], 1.0))
    write("shoe_over_flash", mesh(keep(grow(over, 1.0), lambda p: np.abs(p[:, 2] - 40 + .42 * (p[:, 1] + 20)) - 6 , lambda p: 14 - np.abs(p[:, 0]), lambda p: -95 - p[:, 1], lambda p: p[:, 1] - 58), *BOX["shoe"], 1.0))


# --- helmets; same origin as the head

def rim(f, h):            # the lower edge: its height h at f in front of the ears
    c = PchipInterpolator(f, h); return lambda y: c(np.clip(y, f[0], f[-1]))


def shells():
    """Every helmet as a plain solid: its outside, its lower edge, and how far inside the liner lies. hair.py fits the hair under them."""
    z = g.z
    return [
        (join(limb([z(0, 28, 66), z(0, -34, 62)], [[300, 300, 232], [292, 300, 220]]), ell(z(0, -128, 62), [214, 150, 150]), blend=50),
            rim((-300, -240, -140, -40, 60, 150, 240, 300), (74, 74, 72, 60, 42, 44, 58, 62)), 8),
        (join(limb([z(0, 28, 64), z(0, -40, 60)], [[306, 308, 234], [294, 300, 222]]), ell(z(0, -120, 62), [226, 210, 160]), blend=70),
            rim((-300, -200, -120, -40, 40, 110, 160, 300), (70, 60, 34, 8, 12, 40, 50, 60)), 9),
        (limb([z(0, 26, 56), z(0, -26, 48)], [[308, 304, 260], [302, 300, 262]]), rim((-300, -190, -140, -60, 30, 100, 170, 300), (8, 10, 16, 32, 40, 52, 58, 60)), 11),
        (join(limb([z(0, 29, 62), z(0, -34, 56)], [[308, 304, 240], [300, 306, 244]]), ell(z(0, -112, 56), [230, 170, 130]), blend=45),
            rim((-300, -200, -140, -60, 30, 100, 160, 300), (24, 22, 20, 34, 40, 50, 56, 60)), 13),
        (join(ell(z(0, 8, 28), [306, 330, 270]), ell(z(0, -50, 28), [286, 210, 250]), blend=30), rim((-300, -170, -120, -40, 40, 110, 150, 300), (30, 32, 34, 48, 60, 66, 68, 70)), 0)]


def headwear(_):
    z = g.z
    (egg, aero_low), (bowl, urban_low), (dome, trail_low), (cap, cap_low) = [(s[0], (lambda p, c=s[1]: p[:, 2] - c(-p[:, 1]))) for s in shells()[1:]]
    def over(p, x, y):                            # height of a dome, for things that lie on it
        return 66 + 116 * np.sqrt(np.maximum(.05, 1 - (x / 150) ** 2 - ((y - 5) / 165) ** 2))
    # aero: one smooth shell over the ears, drawn out behind; two slots in front, a wide exhaust at the back
    low = aero_low
    slots = [limb([z(s * 30, 166, 100), z(s * 34, 128, 138)], [[20, 60, 16], [16, 60, 10]]) for s in (1, -1)] + [limb([z(0, 178, 92), z(0, 128, 146)], [[17, 60, 12], [12, 60, 8]])]
    tail = limb([z(-46, -232, 92), z(46, -232, 92)], [30, 90, 26])
    aero = cut(cut(egg, low, blend=6), *slots, tail, blend=6)
    # one shell cut into three colours, so that no layers overlap; the lower one runs round the exhaust, the stripe ends above it
    side = lambda p: p[:, 2] - 60 - .22 * p[:, 1] - 12 * step(p[:, 1], 110, 215)
    side_ = lambda p: np.maximum(side(p), -84 - p[:, 1])
    stripe = lambda p: np.maximum(np.maximum(np.abs(p[:, 0]) - 15 - .05 * np.maximum(p[:, 1], 0), -60 - p[:, 1]), -side_(p))
    write("helmet_aero", mesh(cut(aero, side_, stripe), *BOX["helmet"], 1.6))
    write("helmet_aero_stripe", mesh(keep(aero, stripe), *BOX["helmet"], 1.6))
    write("helmet_aero_side", mesh(keep(aero, side_), *BOX["helmet"], 1.6))
    write("helmet_aero_liner", mesh(cut(grow(egg, -9), grow(low, 4), blend=6), *BOX["helmet"], 2.6))
    # urban: a round bowl that comes down behind, round holes, a cloth peak and a strap over the back
    low = urban_low
    at = lambda x, f: z(x, f, 54 + 128 * np.sqrt(max(.03, 1 - (x / 152) ** 2 - ((f + 6) / 168) ** 2)))
    holes = [ell(at(x, f), [27, 31, 31]) for x, f in [(0, 112), (36, 100), (-36, 100), (0, -108), (40, -98), (-40, -98), (78, 30), (-78, 30), (78, -28), (-78, -28)]]
    urban = cut(cut(bowl, low, blend=9), *holes, blend=4)
    write("helmet_urban", mesh(urban, *BOX["helmet"], 1.7))
    write("helmet_urban_rim", mesh(keep(cut(grow(bowl, 2.2), low, blend=5), lambda p: low(p) - 13), *BOX["helmet"], 1.6))
    brim = lambda lift, out_, wide, tilt: cut(keep(grow(ell(z(0, 60, 66), [wide, 2 * out_, 400]), 0),
        lambda p: np.abs(p[:, 2] - lift - tilt * (-p[:, 1] - 130) + .0021 * p[:, 0] ** 2) - 3.4, lambda p: p[:, 1] + 96, blend=3), grow(bowl, -4))
    write("helmet_urban_peak", mesh(brim(70, 142, 268, -.24), *BOX["helmet"], 1.5))
    write("helmet_urban_liner", mesh(cut(grow(bowl, -11), grow(low, 4), blend=6), *BOX["helmet"], 2.6))
    # trail: deep at the back, wide angular vents, a stiff visor standing off the shell
    low = trail_low
    def zz(x, f): return z(x, f, 60 + 120 * np.sqrt(max(.05, 1 - (x / 152) ** 2 - ((f + 4) / 178) ** 2)))
    gaps = []
    for x0, x1, f0, f1, w in [(20, 26, 118, 40, 24), (60, 72, 104, 30, 24), (24, 22, 12, -66, 24), (76, 70, 2, -72, 26), (104, 112, 70, 4, 20), (20, 16, -96, -140, 20), (62, 50, -100, -136, 22), (110, 98, -24, -84, 20)]:
        for s in (1, -1): gaps.append(limb([zz(s * x0, f0), zz(s * (x0 + x1) / 2, (f0 + f1) / 2), zz(s * x1, f1)], [w * .8, w, w * .7]))
    trail = cut(cut(dome, low, blend=6), *gaps, blend=5)
    lower = lambda p: p[:, 2] - 62 - .16 * p[:, 1] - 10 * step(np.abs(p[:, 0]), 40, 110) + 14
    write("helmet_trail", mesh(cut(trail, lower), *BOX["helmet"], 1.6))
    write("helmet_trail_low", mesh(keep(trail, lower), *BOX["helmet"], 1.6))
    write("helmet_trail_liner", mesh(cut(grow(dome, -13), grow(low, 4), blend=6), *BOX["helmet"], 2.6))
    visor = cut(keep(ell(z(0, 40, 100), [252, 390, 400]), lambda p: np.abs(p[:, 2] - 116 + .10 * (-p[:, 1] - 130) + .0036 * p[:, 0] ** 2) - 3.8, lambda p: p[:, 1] + 78, blend=3),
                *[limb([z(s * 34, 160, 110), z(s * 40, 212, 100)], [[24, 20, 60], [18, 16, 60]]) for s in (1, -1)], blend=3)
    write("helmet_trail_visor", mesh(visor, *BOX["helmet"], 1.5))
    # cap: thin cotton, a small turned-up peak and a ribbon along the middle
    low = cap_low
    crown = cut(cap, low, blend=2)
    write("helmet_cap", mesh(crown, *BOX["helmet"], 1.7))
    write("helmet_cap_ribbon", mesh(keep(cut(grow(cap, .9), low), lambda p: np.abs(p[:, 0]) - 17), *BOX["helmet"], 1.6))
    write("helmet_cap_band", mesh(keep(cut(grow(cap, 1.5), low, blend=1), lambda p: low(p) - 11), *BOX["helmet"], 1.6))
    peak = keep(ell(z(0, 92, 90), [214, 250, 400]), lambda p: np.abs(p[:, 2] - 74 - .22 * (-p[:, 1] - 150) + .0021 * p[:, 0] ** 2) - 2.6, lambda p: p[:, 1] + 100, blend=2)
    write("helmet_cap_peak", mesh(cut(peak, grow(cap, -3)), *BOX["helmet"], 1.4))


JOBS = [(f, man) for f in (jersey_long, jersey_loose, jersey_vest, bibs_knee, bibs_tights, bibs_loose) for man in (0, 1)] + [(f, 0) for f in (hands, shoes, headwear)]


def run(job):
    f, man = job; f(Body(man))


def prepare(job):
    what, man = job; getattr(Body(man), what)()


if __name__ == "__main__":
    jobs = [j for j in JOBS if not ONLY or any(j[0].__name__.startswith(o) for o in ONLY)]
    first = {"jersey": ("jersey", "arm"), "bibs": ("shorts", "legs")}
    ready = sorted({(x, man) for f, man in jobs for x in first.get(f.__name__.split("_")[0], ())})
    with ProcessPoolExecutor(8) as pool:
        list(pool.map(prepare, ready))
        list(pool.map(run, jobs))
