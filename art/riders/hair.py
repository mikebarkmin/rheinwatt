"""Makes the hairstyles and the sunglasses for both riders:

  uv run --with numpy,scipy,scikit-image python art/riders/hair.py FOLDER [NAME ...]

FOLDER holds the STL files of generate.py, heads.py and wardrobe.py; the new parts are written next to them (or only those
whose name starts with NAME). Hair is made of locks: pointed blades drawn along a line round the head, each lying on the
one before. Axes as in generate.py: x = left, y = back, z = up, mm, from between the ears."""
import os, sys
from multiprocessing import get_context
import numpy as np
from scipy.ndimage import gaussian_filter, map_coordinates
from scipy.spatial import cKDTree
import wardrobe as w
from wardrobe import V, ell, grid, grow, join, keep, cut, limb, mesh, read, step, surface, write

HEAD_AT = V(0, -325, 1655); LEAN = .04            # the head on the body, as in RiderKit and Cyclist


# --- where hair may be

def under_helmets(head, p, soft=8.0, room=3.5, free=1.1):
    """Presses hair flat where a helmet sits, the more the closer it comes to the shell. Below the rim it may stand out again."""
    skin = head.skin; was = p; p = p.copy()
    for egg, rim, thick in w.shells():
        for _ in range(3):
            up = p[:, 2] - rim(-p[:, 1]); near = np.flatnonzero(up > -70)
            q = p[near]; d = egg(q); e = 1.0
            n = np.stack([egg(q + e * np.eye(3)[i]) - d for i in range(3)], 1); n /= np.maximum(np.linalg.norm(n, axis=1), 1e-6)[:, None]
            d = d + room + thick * step(up[near], 15, 45) - free * np.maximum(-up[near] - 3, 0)
            want = np.where(d > -soft, -soft * np.exp(-np.maximum(d + soft, 0) / soft), d)
            p[near] = q - n * np.minimum(d - want, 60)[:, None]
    n = p - was; n /= np.maximum(np.linalg.norm(n, axis=1), 1e-6)[:, None]
    for _ in range(3): p -= n * np.clip(np.minimum(skin(was), 5) - skin(p), 0, 30)[:, None]      # but not into the head
    return p


def narrowed(p):
    """Moves the sides in as far as the widest place under a helmet needs, evenly along their height, so that long side locks keep their shape."""
    z = np.arange(-160, 160, 5.0); k = np.digitize(p[:, 2], z); share = step(np.abs(p[:, 0]), 60, 112); move = np.zeros(len(z) + 1)
    for _ in range(12):
        q = p - np.sign(p[:, :1]) * V(1, 0, 0) * (move[k] * share)[:, None]; bad = np.zeros(len(p), bool)
        for egg, rim, _ in w.shells(): bad |= (egg(q) > -1.5) & (q[:, 2] > rim(-q[:, 1]) - 1) & (share > .9)
        if not bad.any(): break
        move[np.unique(k[bad])] += 1.5
    move[: np.argmax(move > 0)] = move[np.argmax(move > 0)] * step(np.arange(np.argmax(move > 0)), 8, np.argmax(move > 0))
    move = gaussian_filter(np.maximum(move, gaussian_filter(move, 3)), 3)
    return p - np.sign(p[:, :1]) * V(1, 0, 0) * (np.interp(p[:, 2], z, move[1:]) * share)[:, None]


def body(b):
    """Everything a rider may wear on the trunk, as one field."""
    def make():
        fields = [w.grow(b.jersey(), 1.6)] + [surface(read(b.pre + x)) for x in ("jersey_loose", "jersey_vest", "jersey_long", "collar", "collar_loose", "collar_vest", "neck", "arms")]
        return lambda p: np.min([f(p) for f in fields], 0)
    return grid(b.pre + "body", make, ([-270, -460, 1160], [270, 140, 1580]), 5)


def swing(p, x, z):       # as Cyclist turns the tail: x and z are the game's angles
    q = p.copy(); q[:, 1], q[:, 2] = p[:, 1] - x * p[:, 2], p[:, 2] + x * p[:, 1]
    r = q.copy(); r[:, 0], r[:, 2] = q[:, 0] + z * q[:, 2], q[:, 2] - z * q[:, 0]
    return r


def on_body(p): return np.stack([p[:, 0], p[:, 1] - LEAN * p[:, 2], p[:, 2] + LEAN * p[:, 1]], 1) + HEAD_AT


def off_body(b, p, room, at=V(0, 0, 0), sway=0.0):
    """Moves points of hanging hair out of the clothes, wherever the tail swings to."""
    f = body(b); p = p.copy()
    for _ in range(14):
        for x, z in ((0, 0), (.1, .16), (.1, -.16), (-.1, .16), (-.1, -.16)):
            q = on_body(swing(p - at, x * sway, z * sway) + at); d = f(q)
            n = np.stack([f(q + 4 * np.eye(3)[i]) - f(q - 4 * np.eye(3)[i]) for i in range(3)], 1); n /= np.maximum(np.linalg.norm(n, axis=1), 1e-6)[:, None]
            p += n * np.clip(room - d, 0, 12)[:, None]
    return p


# --- locks

class Head:
    """Places on a rider's head: point(angle, height, out). Angle 0 is in front, 90 on the left; out is the distance from the skin."""
    def __init__(self, b, ears=True):
        def make():
            t = read(b.pre + "head")
            if not ears:                                                  # hair falls over them: they lie flat, as in RiderKit.flat_ears
                x = np.abs(t[..., 0]); on = (x > 117) & (t[..., 2] < 30) & (t[..., 1] > 0); t[..., 0] = np.where(on, np.sign(t[..., 0]) * (117 + .1 * (x - 117)), t[..., 0])
            return surface(t)
        self.b = b; f = self.skin = grid(b.pre + ("head" if ears else "head_flat"), make, ([-170, -190, -180], [170, 170, 160]), 3)
        self.z = np.arange(-160, 131, 5.); self.a = np.arange(-180, 181, 5.); r = np.arange(230, 20, -1.)
        A, Z, R = np.meshgrid(np.radians(self.a), self.z, r, indexing="ij")
        d = f(np.stack([np.sin(A) * R, -np.cos(A) * R, Z], -1).reshape(-1, 3)).reshape(A.shape)
        reach = np.where((d < 0).any(2), r[np.argmax(d < 0, 2)], 0); reach = np.maximum(reach, reach.max(1, keepdims=True) * .55)
        side = step(np.abs(self.a), 45, 75)[:, None]                     # behind the face hair hangs straight down
        low = np.maximum.accumulate(reach[:, ::-1], 1)[:, ::-1]
        self.r = gaussian_filter(reach * (1 - side) + low * side, (1.2, 1.2), mode="nearest")

    def __call__(self, a, z, out=0.0):
        a, z, out = np.broadcast_arrays(*[np.asarray(x, float) for x in (a, z, out)])
        a = (a + 180) % 360 - 180; r = map_coordinates(self.r, [(a.ravel() + 180) / 5, np.clip((z.ravel() + 160) / 5, 0, len(self.z) - 1)], order=1, mode="nearest").reshape(a.shape) + out
        return np.stack([np.sin(np.radians(a)) * r, -np.cos(np.radians(a)) * r, z], -1)


def curve(pts, n):
    p = np.asarray(pts, float); p = np.concatenate([[2 * p[0] - p[1]], p, [2 * p[-1] - p[-2]]]); out = []
    for t in np.linspace(0, len(p) - 3 - 1e-6, n):
        i = int(t); t -= i; a, b, c, d = p[i:i + 4]
        out.append(.5 * (2 * b + (c - a) * t + (2 * a - 5 * b + 4 * c - d) * t * t + (3 * b - a - 3 * c + d) * t ** 3))
    return np.array(out)


PLAIN = np.array([(-1, 0), (-.5, .85), (.5, .85), (1, 0), (.45, -.55), (-.45, -.55)])
SPLIT = np.array([(-1, 0), (-.72, .66), (-.36, .95), (-.02, .42), (.34, 1), (.74, .6), (1, 0), (.5, -.5), (-.5, -.5)])
def taper(t, tip=.03, root=.75, full=.35, power=1.7):       # width along a lock: grows a little, then runs into a point
    return np.where(t < full, root + (1 - root) * np.sin(t / full * np.pi / 2), tip + (1 - tip) * (1 - ((t - full) / (1 - full)) ** power))


def blade(p, up, wide, thick, shape=SPLIT, prof=taper, twist=0.0):
    """One lock along the points p. up: which way its outside looks, wide and thick: its largest size."""
    p = np.asarray(p, float); t = np.linspace(0, 1, len(p)); k = prof(t)
    d = np.gradient(p, axis=0); d /= np.linalg.norm(d, axis=1)[:, None]
    up = np.broadcast_to(up, p.shape); up = up - d * (up * d).sum(1)[:, None]; up /= np.maximum(np.linalg.norm(up, axis=1), 1e-6)[:, None]
    side = np.cross(up, d)
    if twist: c, s = np.cos(twist * t)[:, None], np.sin(twist * t)[:, None]; side, up = side * c + up * s, up * c - side * s
    ring = p[:, None] + side[:, None] * (shape[None, :, 0] * k[:, None] * wide / 2)[..., None] + up[:, None] * (shape[None, :, 1] * k[:, None] ** .8 * thick / 2)[..., None]
    m, n = ring.shape[:2]; i, j = np.meshgrid(np.arange(m - 1), np.arange(n), indexing="ij"); i, j = i.ravel(), j.ravel(); q = (j + 1) % n
    tri = [np.stack([ring[i, j], ring[i, q], ring[i + 1, q]], 1), np.stack([ring[i, j], ring[i + 1, q], ring[i + 1, j]], 1)]
    for e, s in ((0, 1), (m - 1, -1)): tri.append(np.stack([np.broadcast_to(ring[e].mean(0), (n, 3)), np.roll(ring[e], -s, 0) if s > 0 else np.roll(ring[e], -1, 0), ring[e]][:: s], 1))
    tri = np.concatenate(tri); c = p.mean(0)
    if ((tri[:, 0] - c) * np.cross(tri[:, 1] - c, tri[:, 2] - c)).sum() < 0: tri = tri[:, ::-1]
    return tri


class Hair:
    """Collects locks and writes them. Neighbours alternate between two tones; the lower layer is a darker shade."""
    def __init__(self, b, ears=True): self.b, self.head, self.parts, self.rng, self.n = b, Head(b, ears), {}, np.random.default_rng(7), 0

    def tone(self, part):
        if part in ("hair", "tail"): self.n += 1
        return part + ("_light" if part in ("hair", "tail") and self.n % 2 else "")

    def lock(self, pts, wide, thick=None, part="hair", n=13, **k):      # pts: (angle, height, out)
        c = curve(pts, n); p = self.head(c[:, 0], c[:, 1], c[:, 2]); out = p * (1, 1, 0); out[:, 2] = np.clip(c[:, 1], 0, 80) * .8
        self.add(self.tone(part), blade(p, out, wide, thick or wide * .36, **k)); return p

    def both(self, pts, *a, **k):
        for s in (1, -1): self.lock([(s * x, *r) for x, *r in pts], *a, **k); self.n -= s > 0

    def add(self, part, tri): self.parts.setdefault(part, []).append(tri)

    def cap(self, front=-62, low=-62, nape=-85, thick=0.0, part="under"):
        """The hair on the scalp below the locks, as in generate.py."""
        ball = ell(V(0, 14, 24), [272 + thick, 276 + thick, 246 + thick])
        edge = lambda p: p[:, 2] - low - (nape - low) * step(p[:, 1], 35, 75)
        self.add(part, mesh(cut(ball, lambda p: p[:, 1] - front, edge, lambda p: 96 - p[:, 2], blend=10), [-170, -170, -120], [170, 190, 130], 5.0))

    def write(self, style):
        for part, tris in self.parts.items():
            t = np.concatenate(tris)
            if part in ("hair", "hair_light", "under", "stubble"): t = under_helmets(self.head, t.reshape(-1, 3)).reshape(-1, 3, 3)
            write("%s%s_%s" % (self.b.pre, style, part), t)


# --- hairstyles. "..._hair" are the locks, "..._under" is the darker hair below them, "..._tail" what sways.

def blunt(t): return taper(t, .36, .8, .3, 6)
def firm(t): return taper(t, .06, .8, .4, 3)
def even(t): return np.sin(np.pi * np.clip(.08 + .9 * t, 0, 1)) ** .55


def draped(b, tri, at):
    """The ponytail laid over the back instead of through it: every height moves back as far as it must, evenly along its length."""
    f = body(b); p = tri.reshape(-1, 3) + at; z = np.arange(p[:, 2].min() - 5, p[:, 2].max() + 10, 5.0); k = np.digitize(p[:, 2], z); move = np.zeros(len(z) + 1)
    for _ in range(60):
        q = p + V(0, 1, 0) * move[k][:, None]
        d = np.min([f(on_body(swing(q - at, x, s) + at)) for x, s in ((0, 0), (.1, .16), (.1, -.16), (-.1, .16), (-.1, -.16))], 0)
        for i in np.unique(k[d < 5]): move[i] += 3
        if d.min() >= 5: break
    move = np.maximum.accumulate(move[::-1])[::-1]; move = np.maximum(gaussian_filter(move, 4, mode="nearest"), gaussian_filter(move, 2, mode="nearest"))
    return (p + V(0, 1, .12) * np.interp(p[:, 2], z, move[1:])[:, None] - at).reshape(-1, 3, 3)


def worn(b):
    """The riders' own hair of generate.py, pressed under the helmets, on both heads."""
    for style, part in (("ponytail", "hair"), ("short", "man_hair")):
        write("%s%s_hair" % (b.pre, style), under_helmets(Head(b), narrowed(read(part).reshape(-1, 3)), 2.0, 1.0, 4.0).reshape(-1, 3, 3))
    write(b.pre + "ponytail_tail", draped(b, read("ponytail"), V(0, 150, -14)))


def bob(b):
    h = Hair(b, False); h.cap(low=-70, nape=-90)
    for a in range(-42, 43, 12): h.lock([(a * .8, 105, 6), (a, 60, 18), (a, 20, 20)], 34, 9, "under", prof=blunt)
    for i, a in enumerate((-46, 46, -31, 31, -16, 16, 0)): h.lock([(a * .8, 105, 6), (a * .95, 66, 22), (a, 40, 28), (a * 1.02, (17, 17, 11, 11, 15, 15, 9)[i], 25)], 46, 14, prof=blunt)
    for s in (1, -1):
        for i, a in enumerate(np.linspace(60, 180, 8)[: 8 if s > 0 else 7]):
            low = -124 + 36 * step(a, 60, 170) + 7 * (i % 2)
            h.lock([(s * (a + 8), 100, -4), (s * (a + 8), 20, 1), (s * (a + 8), -50, 7), (s * (a + 6), low - 2, 2)], 50, 9, "under", prof=blunt)
            h.lock([(s * a, 100, 4), (s * a, 50, 10), (s * a, 0, 14), (s * (a - 1), -50, 17), (s * (a - 3), low + 18, 13), (s * (a - 5), low, 2)], 56, 17, n=20, prof=blunt)
    h.write("bob")


def parting(h, long=True):
    """A fringe that falls to both sides from the middle."""
    h.both([(3, 108, 4), (12, 76, 18), (30, 52, 26), (48, 22, 24), (57, -18, 20)], 36, 13)
    h.both([(6, 108, 5), (24, 76, 20), (44, 50, 26), (58, 14, 22), (64, -40, 18), (62, -84, 12)], 38, 13)
    h.both([(2, 108, 2), (8, 72, 15), (20, 50, 20), (32, 30, 21), (39, 14, 21)], 26, 9)
    h.both([(16, 106, 2), (40, 74, 14), (58, 44, 18), (68, 0, 16)], 40, 11, "under")


def long(b):
    h = Hair(b, False); h.cap(); parting(h); at = V(0, 60, 0)
    for k, a in enumerate((94, 82, 71)):                         # in front of the shoulders
        for s in (1, -1):
            top = h.head([s * a * .94, s * a, s * a, s * a], [96, 50, 0, -50], [3, 10, 13, 13]); y = top[-1][1]
            p = np.concatenate([top, [V(s * (110 - 3 * k), y * .8 + 2, -112), V(s * (112 - 4 * k), y * .5 + 10, -178), V(s * (98 - 8 * k), 14 - 4 * k, -232 - 14 * (k % 2))]])
            h.add("hair" + ("_light" if k % 2 else ""), blade(off_body(b, curve(p, 20), 13 + 2 * k), V(s * .9, -.45 + .3 * (2 - k), 0), 42, 14, prof=firm))
    for a in (100, 116, 132, 148): h.both([(a, 95, 0), (a, 40, 5), (a, -20, 8), (a, -70, 6), (a, -118, -4)], 46, 12, "under", prof=blunt)
    for part, more, rows in (("tail_under", -8, (-84, -60, -36, -12, 12, 36, 60, 84)), ("tail", 0, (-96, 96, -72, 72, -48, 48, -24, 24, 0))):
        for i, x in enumerate(rows):
            s = np.sign(x); ax = abs(x); low = 262 - .006 * ax ** 2 + (9 if i % 4 < 2 else -7); t = part if part != "tail" else "tail" + ("_light" if (i + 1) // 2 % 2 else "")
            top = h.head(180 - s * ax * .86, [36, -10, -55], np.array([5, 9, 12]) + more)
            down = [V(x * .98, 126 - .0018 * ax ** 2 + more, -108), V(x * .95, 146 - .0018 * ax ** 2 + more, -160), V(x * .86, 182 + more, -206), V(x * .72, 236 + more, -low)]
            p = off_body(b, curve(np.concatenate([top, down]), 20), 15 + more * .5 + (0, 0, 2, 2, 4, 4, 6, 6, 8)[i], at, .35)
            h.add(t, under_helmets(h.head, blade(p, V(x / 150, .9, .45), 46, 15, prof=firm).reshape(-1, 3)).reshape(-1, 3, 3) - at)
    h.write("long")


def braids(b):
    h = Hair(b); h.cap(-44, 0, -70); parting(h)
    at = V(96, 62, -52)
    for a0, z0, z1 in ((52, 78, -10), (62, 62, -22), (76, 52, -34), (96, 48, -42)):      # drawn back over the ears
        h.both([(a0, z0 + 24, 6), (a0 + 14, z0, 13), ((a0 + 126) / 2 + 6, (z0 + z1) / 2 + 12, 16), (118, z1, 15), (124, -50, 11)], 34, 12, prof=lambda t: taper(t, .4, .8, .4, 3))
    for a0, z0, z1 in ((132, 60, -44), (146, 56, -50), (160, 48, -56), (172, 34, -62)):
        h.both([(a0 + 4, z0 + 34, 4), (a0 + 2, z0, 11), (a0 * .7 + 40, z0 * .4 - 16 - .5 * (a0 - 132), 13), (130, z1, 9)], 30, 12, prof=lambda t: taper(t, .4, .8, .4, 3))
    line = off_body(b, curve([at, V(108, 58, -92), V(114, 44, -140), V(114, 32, -190), V(110, 26, -240), V(106, 24, -292)], 60), 25, at, .45)
    n = 9; up0 = V(.75, -.65, 0)
    for i in range(n):
        j = 3 + i * 5; k = 1 - .035 * i; c = line[j]; d = line[j + 5] - line[j]; L = np.linalg.norm(d); d /= L
        up = up0 - d * (up0 @ d); up /= np.linalg.norm(up); side = np.cross(up, d)
        for s in (1, -1):
            c2 = c + d * (L * .5 if s < 0 else 0)
            for face in (1, -1):
                p = [c2 + side * s * 13 * k - d * L * .75 + up * face * 2, c2 + side * s * 16 * k + up * face * 7 * k, c2 + side * s * 7 * k + d * L * .75 + up * face * 9 * k, c2 - side * s * 5 * k + d * L * 1.3 + up * face * 5 * k]
                h.add("tail" + ("_light" if s > 0 else ""), blade(curve(p, 9) - at, up * face, 25 * k, 15 * k, PLAIN, even))
    e = line[-9]; d = line[-1] - line[-9]; d /= np.linalg.norm(d)
    h.add("tie", mesh(limb([e - d * 4, e + d * 4], [21, 21], blend=1), e - 30, e + 30, 1.8) - at)
    for q in (V(0, 0, 0), V(9, 3, 4), V(-8, -5, 6), V(2, 8, 10)): h.add("tail", blade(curve([e, e + d * 16 + q, e + d * 34 + q * 1.3, e + d * 52 + q * .4], 9) - at, up0, 17, 12, PLAIN))
    h.write("braids")


def curls(b):
    h = Hair(b, False); h.cap(front=-66, low=-66, nape=-80, thick=12); spots = []
    for a in range(-48, 49, 16): h.lock([(a * .9, 105, 4), (a, 60, 14), (a, 40, 15)], 44, 9, "under", prof=blunt)
    for _ in range(9000):
        a, z = h.rng.uniform(-180, 180), h.rng.uniform(-104, 72); f = abs(a)
        if f < 48 and z < 30 or 48 <= f < 64 and z < -4 or f >= 64 and z < -78 - 18 * step(f, 90, 150): continue
        p = h.head(a, z, 21 if f < 48 else 16 + 9 * step(f, 60, 100) - 9 * step(-z, 40, 100))
        if all(np.linalg.norm(p - q[0]) > (20 if f < 60 else 25) for q in spots): spots.append((p, a, z))
    for p, a, z in spots:
        up = V(np.sin(np.radians(a)), -np.cos(np.radians(a)), .3 + .01 * z); up /= np.linalg.norm(up)
        x = np.cross(V(0, 0, 1), up); x /= np.linalg.norm(x); y = np.cross(up, x)
        s = h.rng.choice([-1, 1]); t = np.linspace(0, 1, 10); r = h.rng.uniform(.9, 1.15) * (.85 if abs(a) < 60 else 1); turn = h.rng.uniform(0, 6.28) + s * t * 6.6; R = (17 - 11.5 * t) * r
        c = p + x * (np.cos(turn) * R)[:, None] + y * (np.sin(turn) * R)[:, None] + up * (9 * t - 2)[:, None]
        h.add(h.tone("hair"), blade(c, up, 17 * r, 15 * r, PLAIN, lambda t: taper(t, .35, .45, .45, 2.5)))
    h.write("curls")


def undercut(b):
    h = Hair(b); skin = h.head.skin
    burn = lambda p: np.maximum(-44 - p[:, 1] - 20 * step(p[:, 2], 20, 60), -40 - p[:, 2] - .7 * np.minimum(p[:, 1] + 16, 0))         # sideburns
    behind = lambda p: np.maximum(58 - p[:, 1], -56 - p[:, 2])
    over = lambda p: np.maximum(22 - p[:, 2], -72 - p[:, 1])
    area = lambda p: np.minimum(np.minimum(np.maximum(burn(p), p[:, 1] + 16), behind(p)), over(p))
    h.add("stubble", mesh(keep(grow(skin, 1.8), area, blend=1), [-150, -170, -90], [150, 160, 150], 2.2))
    # long on top: from the parting on the left over the forehead to the right, and back over the crown
    for a in range(-60, 61, 20): h.lock([(a + 8, 108, 0), (a, 70, 14), (a - 8, 44, 18)], 42, 11, "under", prof=blunt)
    for a0, a1, z1 in ((44, 60, 24), (58, 74, 26), (-58, -96, 20), (-74, -112, 26)): h.lock([(a0, 108, 2), ((a0 + a1) / 2, 72, 18), (a1, z1, 15)], 40, 13)
    for a0, a1, z1, wide in ((30, 20, 24, 32), (28, 2, 14, 38), (20, -18, 2, 42), (8, -38, -12, 44), (-8, -55, -30, 42), (-26, -70, -12, 40)):
        h.lock([(a0 + 6, 112, 2), (a0, 84, 17), ((a0 + a1) / 2, 58, 30), (a1 * .9 + a0 * .1, (52 + z1) / 2, 32), (a1, z1, 24)], wide, 15)
    for i, a in enumerate(range(92, 262, 17)): h.lock([(a, 106, 0), (a, 70, 12), (a + 3, 42, 15), (a + 7, 12 + (i * 5) % 9, 8)], 46, 14)
    h.write("undercut")


def bun(b):
    h = Hair(b); h.cap(-44, 0, -66); c = V(0, 152, -50); R = 41
    for a0, z0, z1 in ((163, 80, -18), (142, 74, -24), (120, 66, -36), (98, 60, -48), (80, 56, -40), (66, 66, -30), (56, 84, -20)):      # drawn back
        h.both([(a0, z0 + 14, 5), (a0 + 10, z0 - 6, 11), ((a0 + 172) / 2 + 4, (z0 + z1) / 2 + 2, 13), (166, z1, 14), (178, z1 - 2, 12)], 38, 11, prof=lambda t: taper(t, .5, .8, .4, 3))
    # a fringe to the side and loose strands at the temples
    h.both([(56, 90, 4), (64, 40, 15), (68, -10, 17), (69, -60, 11)], 15, 8)
    h.both([(50, 100, 3), (58, 50, 16), (62, 0, 18), (60, -46, 16), (55, -92, 9)], 24, 10)
    for a0, a1, z1, wide in ((24, 44, 22, 30), (18, 4, 30, 34), (12, -20, 18, 38), (2, -42, 2, 38), (-14, -56, -22, 34)):
        h.lock([(a0, 108, 3), (a0 * .8 + a1 * .2, 78, 17), ((a0 + a1) / 2, 56, 27), (a1, z1, 24)], wide, 13)
    h.add("bun_under", mesh(ell(c, [2 * R - 6, 2 * R - 16, 2 * R - 6]), c - 50, c + 50, 3.0))
    ax = V(0, 1, -.15); ax /= np.linalg.norm(ax); x = V(1, 0, 0); y = np.cross(ax, x)
    for n, r0, r1, z0, z1, wide, turn in ((6, R, R * .62, -10, 22, 36, 2.0), (4, R * .60, R * .06, 19, 31, 27, 2.8)):      # wound round
        for i in range(n):
            t = np.linspace(0, 1, 13); th = i * 2 * np.pi / n + t * turn; r = r0 + (r1 - r0) * t
            p = c + x * (np.cos(th) * r)[:, None] + y * (np.sin(th) * r)[:, None] + ax * (z0 + (z1 - z0) * t)[:, None]
            h.add(h.tone("hair").replace("hair", "bun"), blade(p, p - c + ax * 10, wide, 15, SPLIT, lambda t: taper(t, .15, .5, .4, 2)))
    for s, e in ((1, V(34, 196, -100)), (-1, V(-26, 190, -108))): h.add("bun", blade(curve([c + V(s * 10, 10, -30), c + V(s * 22, 26, -44), e], 9), V(0, .7, -.3), 14, 8))
    h.write("bun")


# --- sunglasses, close to each face and below the fringe

def ring(p, up, wide, thick):       # a closed rim
    n = len(p); d = np.roll(p, -1, 0) - np.roll(p, 1, 0); d /= np.linalg.norm(d, axis=1)[:, None]; side = np.cross(up, d); side /= np.linalg.norm(side, axis=1)[:, None]
    q = p[:, None] + side[:, None] * (SQUARE[None, :, 0:1] * np.reshape(wide, (-1, 1, 1)) / 2) + np.cross(d, side)[:, None] * SQUARE[None, :, 1:2] * thick / 2
    i, j = [x.ravel() for x in np.meshgrid(np.arange(n), np.arange(8), indexing="ij")]; k, l = (i + 1) % n, (j + 1) % 8
    t = np.concatenate([np.stack([q[i, j], q[i, l], q[k, l]], 1), np.stack([q[i, j], q[k, l], q[k, j]], 1)]); c = p.mean(0)
    return t if np.einsum("ij,ij->i", t[:, 0] - c, np.cross(t[:, 1] - c, t[:, 2] - c)).sum() > 0 else t[:, ::-1]


SQUARE = np.array([(-1, -.6), (-1, .6), (-.6, 1), (.6, 1), (1, .6), (1, -.6), (.6, -1), (-.6, -1)])


def glasses(b):
    skin = Head(b).skin; lash = cKDTree(np.concatenate([read(b.pre + "lashes"), read(b.pre + "brows")]).reshape(-1, 3))
    y = np.arange(-200., 0, 1); xs = np.arange(0, 101, 4.)
    # the lens stands before everything at its place, bent evenly round the face
    def front(x):
        zs = np.arange(-44 if x > 24 else -22, 13, 4.); p = np.stack(np.meshgrid([x], y, zs, indexing="ij"), -1).reshape(-1, 3)
        inside = (np.minimum(skin(p), lash.query(p)[0] - 1.5).reshape(len(y), -1) < 0).any(1); return y[np.argmax(inside)] if inside.any() else 0.
    e = np.array([front(x) for x in xs]); fit = min(((c0, k, q) for c0 in np.arange(-150, -118, 1.) for k in np.linspace(.001, .006, 26) for q in np.linspace(0, 5e-7, 11)
        if np.all(c0 + k * xs ** 2 + q * xs ** 4 < e - 6.5)), key=lambda f: np.sum((e - f[0] - f[1] * xs ** 2 - f[2] * xs ** 4)[:26]))
    print(b.pre, e.round(), np.round(fit, 9))
    Y = lambda x: fit[0] + fit[1] * x ** 2 + fit[2] * x ** 4
    on = lambda x, z, more=0.0: np.stack([x, Y(x) - more + .10 * (z + 18), z], -1)      # the lower edge leans to the cheeks
    def out(x): return np.stack([2 * fit[1] * x + 4 * fit[2] * x ** 3, -np.ones_like(x), .1 * np.ones_like(x)], -1)
    def lens(o, c=None):          # a filled outline
        c = o.mean(0) if c is None else c; r = [c + (o - c) * k for k in (0, .25, .5, .75, 1)]; tri = []
        for a, d in zip(r, r[1:]):
            a, d = on(*a.T), on(*d.T); a1, d1 = np.roll(a, -1, 0), np.roll(d, -1, 0); tri += [np.stack([a, d, d1], 1), np.stack([a, d1, a1], 1)]
        tri = np.concatenate(tri); tri = tri[np.linalg.norm(np.cross(tri[:, 1] - tri[:, 0], tri[:, 2] - tri[:, 0]), axis=1) > 1e-6]
        return tri if np.cross(tri[:, 1] - tri[:, 0], tri[:, 2] - tri[:, 0])[:, 1].sum() < 0 else tri[:, ::-1]
    def bar(x, z, wide, thick, more=0.0, prof=None): x, z = np.asarray(x, float), np.asarray(z, float); return blade(on(x, z, more), out(x), wide, thick, SQUARE, prof or (lambda t: np.ones_like(t)))
    def round_(pts, n=56):        # a closed smooth line through the corners
        p = np.asarray(pts, float); m = len(p); c = curve(np.concatenate([p[-2:], p, p[:3]]), (m + 4) * 12 + 1)[24:24 + m * 12]
        s = np.r_[0, np.cumsum(np.linalg.norm(np.roll(c, -1, 0) - c, axis=1))]; c = np.vstack([c, c[:1]]); u = np.linspace(0, s[-1], n, endpoint=False)
        return np.stack([np.interp(u, s, c[:, i]) for i in (0, 1)], 1)
    mirror = lambda t: (t * (-1, 1, 1))[:, ::-1]
    def temple(x, z, high, thick=3.4):       # from the hinge along the head and round the ear
        a = on(np.array(float(x)), np.array(float(z))); p = curve([a + V(-2, 0, 0), a + V(3, 12, 0), V(114, -50, 9), V(119, 0, 19), V(120, 34, 25), V(120, 54, 14), V(114, 66, -12)], 26)
        for _ in range(12):
            d = skin(p); n = np.stack([skin(p + np.eye(3)[i]) - skin(p - np.eye(3)[i]) for i in range(3)], 1); n[:, 2] = 0; n /= np.maximum(np.linalg.norm(n, axis=1), 1e-6)[:, None]
            p[2:] += n[2:] * (np.clip(3.0 - d, -4, 6) * np.r_[0.3, .6, np.ones(24)])[2:, None]
        p[2:-1] = (p[1:-2] + 2 * p[2:-1] + p[3:]) / 4
        return blade(p, V(1, 0, 0), high, thick, SQUARE, lambda t: 1 - .35 * t)
    def save(name, frame, glass):
        write(b.pre + "glasses_" + name, np.concatenate([f for x in frame for f in (x, mirror(x))])); write(b.pre + "glasses_" + name + "_lens", np.concatenate(glass))
    # one wide lens below a stiff bar, cut out over the nose
    x = np.linspace(-105, 105, 85); u = np.abs(x)
    top = 13 - 3 * (u / 105) ** 2 - 2 * np.exp(-(x / 14) ** 2); low = -15 - 33 * step(u, 7, 36) + 30 * step(u, 62, 105)
    rows = [on(x, top + (low - top) * k) for k in np.linspace(0, 1, 7)]
    sheet = np.concatenate([t for a, d in zip(rows, rows[1:]) for t in (np.stack([a[:-1], d[:-1], d[1:]], 1), np.stack([a[:-1], d[1:], a[1:]], 1))])
    if np.cross(sheet[:, 1] - sheet[:, 0], sheet[:, 2] - sheet[:, 0])[:, 1].sum() > 0: sheet = sheet[:, ::-1]
    half = np.linspace(-1, 106, 30)
    save("shield", [bar(half, 13 - 3 * (half / 105) ** 2 - 2 * np.exp(-(half / 14) ** 2), 7, 4.4, 0, lambda t: 1 + .5 * step(t, .75, 1)), temple(104, 9, 9.5),
        bar([5, 9, 14], [-14, -19, -27], 5, 5, -2)], [sheet])
    # two lenses that hang from the bar
    o = round_([(17, 9), (55, 13), (98, 11), (106, 0), (94, -26), (66, -41), (36, -39), (21, -20)])
    save("half", [bar(np.linspace(15, 106, 26), np.interp(np.linspace(15, 106, 26), [15, 35, 98, 106], [7, 12, 12.5, 8]), 6.5, 4.6, 0, lambda t: 1 + .4 * step(t, .8, 1)), bar([-1, 6, 12, 19], [6, 6, 6, 8], 6, 4.6), temple(105, 7, 8),
        bar([19, 21, 25], [-8, -18, -28], 4.5, 5, -2)], [lens(o), mirror(lens(o))])
    # thin wire round two circles
    t = np.linspace(0, 2 * np.pi, 48, endpoint=False); o = np.stack([60 + 33 * np.cos(t), -17 + 32 * np.sin(t)], 1)
    save("round", [ring(on(*o.T), out(o[:, 0]), 4.2, 4.2), bar([-1, 8, 18, 29], [-3, -4, -7, -13], 4, 4, 1), temple(93, -10, 5, 3)], [lens(o), mirror(lens(o))])
    # a thick frame, higher outside than inside
    o = round_([(23, 7), (58, 11), (99, 15), (101, 2), (91, -33), (78, -44), (45, -45), (30, -32)])
    save("classic", [ring(on(*o.T), out(o[:, 0]), 6.0 + 4.0 * step(o[:, 1], -20, 12), 5.2), bar([-1, 8, 16, 25], [2, 2, 1, -3], 9, 5), temple(101, 9, 11, 4.4)], [lens(o), mirror(lens(o))])


STYLES = [worn, bob, long, braids, curls, undercut, bun, glasses]


def run(job):
    f, man = job; f(w.Body(man))


if __name__ == "__main__":
    with get_context("fork").Pool(4) as pool:
        pool.map(run, [(f, man) for man in (0, 1) for f in STYLES if not w.ONLY or any(f.__name__.startswith(o) for o in w.ONLY)], chunksize=1)
