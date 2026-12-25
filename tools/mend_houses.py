"""Takes single buildings out of the finished city pack, city/duesseldorf. Needs numpy and shapely, none of the original data.

    python3 tools/mend_houses.py hidden            # buildings that stand wholly inside another one and do not rise above it: nobody sees them, but their walls flicker
    python3 tools/mend_houses.py show LAT LON      # the buildings within 25 m, with their numbers
    python3 tools/mend_houses.py drop NUMBER ...   # these

A second run finds nothing more to do."""
import glob, math, os, re, struct, sys
from compression import zstd                       # Python 3.14
import numpy as np
import shapely

PACK = "city/duesseldorf"
CANOPIES = (510091610, 510091611)                  # as Houses.CANOPIES: roofs on posts
EACH, RINGS = (("id", "<i8", 1), ("mid", "<f4", 2), ("base", "<f4", 2), ("code", "<i4", 1), ("use", "<i4", 1)), (("ring", 2), ("roof", 3))


def read(path):
    """The ground as it is stored, and the houses: see City._unpack in scripts/city.gd."""
    b = open(path, "rb").read(); long = struct.unpack("<4I", b[4:20]); d = zstd.decompress(b[20 + long[0]:20 + long[0] + long[2]]); n, walls, ring, roof, wall = struct.unpack("<5I", d[:20]); at, t = 20, {"n": n}
    def cut(kind, many, wide=1):
        nonlocal at
        a = np.frombuffer(d, kind, many * wide, at); at += a.nbytes; return a.reshape(-1, wide) if wide > 1 else a
    for name, kind, wide in EACH: t[name] = cut(kind, n, wide)
    for name in ("ring0", "roof0", "wall0"): t[name] = cut("<i4", n + 1)
    t["point0"] = cut("<i4", walls + 1); t["blind"] = cut("u1", walls); at += -walls % 4
    t["ring"], t["roof"], t["wall"] = cut("<f4", ring, 2), cut("<f4", roof, 3), cut("<f4", wall, 3)
    return b[:20 + long[0]], t


def write(path, ground, t):
    d = struct.pack("<5I", t["n"], len(t["blind"]), len(t["ring"]), len(t["roof"]), len(t["wall"]))
    d += b"".join(np.ascontiguousarray(t[k]).tobytes() for k in ("id", "mid", "base", "code", "use", "ring0", "roof0", "wall0", "point0", "blind")) + bytes(-len(t["blind"]) % 4)
    d += b"".join(np.ascontiguousarray(t[k]).tobytes() for k in ("ring", "roof", "wall")); z = zstd.compress(d, 19); long = struct.unpack("<4I", ground[4:20])
    with open(path, "wb") as f: f.write(ground[:4] + struct.pack("<4I", long[0], long[1], len(z), len(d)) + ground[20:] + z)


def without(t, keep):
    """The same tile with only the houses to keep."""
    i = np.flatnonzero(keep); out = {"n": len(i), **{name: t[name][i] for name, _, _ in EACH}}
    def runs(first, i): size = np.diff(first)[i]; return np.concatenate([[0], np.cumsum(size)]).astype("<i4"), np.concatenate([np.arange(first[k], first[k + 1]) for k in i] + [np.zeros(0, int)]).astype(int)
    for name, _ in RINGS: out[name + "0"], x = runs(t[name + "0"], i); out[name] = t[name][x]
    out["wall0"], w = runs(t["wall0"], i); out["blind"] = t["blind"][w]; out["point0"], p = runs(t["point0"], w); out["wall"] = t["wall"][p]
    return out


def tiles(): return sorted(glob.glob(PACK + "/*_*.city"))


def drop(numbers, say=True):
    left, gone = set(numbers), 0
    for path in tiles():
        ground, t = read(path); keep = ~np.isin(t["id"], list(left))
        if keep.all(): continue
        write(path, ground, without(t, keep)); left -= set(t["id"].tolist()); gone += int((~keep).sum())
    print(gone, "buildings taken out" + (", not found: %s" % sorted(left) if left else ""))


def hidden():
    named = set(map(int, re.findall(r"\d{12,}", "".join(open(f).read() for f in glob.glob("scripts/*.gd"))))); rows = []
    for path in tiles():
        t = read(path)[1]; ring = t["ring"].astype(float); r0 = t["ring0"]
        for i in range(t["n"]): rows.append((int(t["id"][i]), int(t["code"][i]), float(t["base"][i][0]), float(t["roof"][t["roof0"][i]:t["roof0"][i + 1], 1].min(initial=1e9)), float(t["base"][i].sum()), ring[r0[i]:r0[i + 1]]))
    shapes = np.array([shapely.make_valid(shapely.Polygon(r[5])) if len(r[5]) > 2 else shapely.Point(r[5][0]) for r in rows]); size = shapely.area(shapes)
    tree = shapely.STRtree(shapes); wide = shapely.buffer(shapes, .25); gone = set()
    for g, h in tree.query(wide, "contains").T:            # rows[g] is the bigger one
        a, b = rows[g], rows[h]
        if g == h or a[1] in CANOPIES or g in gone or h in gone or b[0] in named or size[h] > size[g] + .5 or size[g] < 1: continue
        same = size[h] > .9 * size[g]
        if (b[4] <= a[3] + (.05 if not same else .4) or abs(b[4] - a[4]) < .15) and b[2] >= a[2] - 2.5: gone.add(h)      # its highest point lies below the lowest of the other roof
    print("canopies %d, others %d" % (sum(rows[h][1] in CANOPIES for h in gone), sum(rows[h][1] not in CANOPIES for h in gone)))
    return [rows[h][0] for h in gone]


if __name__ == "__main__":
    a = sys.argv[1:]
    if a[:1] == ["hidden"]: drop(hidden())
    elif a[:1] == ["drop"] and len(a) > 1: drop(map(int, a[1:]))
    elif a[:1] == ["show"] and len(a) == 3:
        p = np.array([math.radians(float(a[2]) - 6.75) * 6371000 * math.cos(math.radians(51.24)), -math.radians(float(a[1]) - 51.24) * 6371000])
        for path in tiles():
            x, y = map(int, os.path.basename(path)[:-5].split("_"))
            if max(abs((x + .5) * 1024 - p[0]), abs((y + .5) * 1024 - p[1])) > 580: continue
            t = read(path)[1]; far = np.hypot(*(t["mid"] - p).T)
            for i in np.flatnonzero(far < 25): print("%d  code %d, %.1f m away, %.1f m tall on %.1f m, use %d" % (t["id"][i], t["code"][i], far[i], *t["base"][i][::-1], t["use"][i]))
    else: sys.exit(__doc__)
