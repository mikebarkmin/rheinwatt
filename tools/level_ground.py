#!/usr/bin/env -S uv run --script
# /// script
# requires-python = ">=3.11"
# dependencies = ["numpy", "lxml", "pillow", "pyproj", "shapely", "mapbox-earcut", "scipy", "zstandard"]
# ///
"""Takes away the earth in front of ground-floor windows in the city pack (tools/build_city.py). Run it last, after
tools/renew_houses.py and with the final city/map/streets.bin; index.json notes it, and a second run does nothing.

  uv run --script tools/level_ground.py [--pack city/duesseldorf] [--count]      --count only says how many are buried

The ground was measured while many quarters were being built, and its 4 m grid smears banks and heaps against walls.
The game stands a house on the mean ground of its outline and lifts the floor to its street front (houses.gd,
_set_floor). Where the ground at other walls still rises over that floor, the grid is lowered: to the floor beside the
house, rising 1:3 away from it, by CUT metres at most, so that hillsides stay. The ground at streets is left alone
because the heights in streets.bin were taken from it."""
import argparse, json, os, struct, sys
from multiprocessing import Pool
from pathlib import Path

import numpy as np
import shapely
import zstandard

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import build_city as bc
from renew_houses import read_tile

ROOT = Path(__file__).resolve().parent.parent
CUT, CLEAR = 1.2, 0.05          # metres: deepest cut; how far below the floor the ground stays
CANOPIES = {510091610, 510091611}
STEP, N = bc.STEP, bc.N


class Land:
    """The grid of a tile with a margin of its neighbours, and the ground as the game lays it under the streets."""
    PAD = 32

    def __init__(self, key, grids, streets, rails):
        self.key, p = key, self.PAD
        n = N + 1 + 2 * p
        self.raw = np.full((n, n), np.nan)
        for dx in (-1, 0, 1):
            for dz in (-1, 0, 1):
                g = grids.get((key[0] + dx, key[1] + dz))
                if g is None: continue
                x, z = p + dx * N, p + dz * N
                a, b, c, d = max(x, 0), min(x + N + 1, n), max(z, 0), min(z + N + 1, n)
                self.raw[c:d, a:b] = g[c - z:d - z, a - x:b - x] / 100
        self.raw = np.where(np.isnan(self.raw), np.nanmean(self.raw), self.raw)
        self.at0 = np.array(key) * bc.TILE - p * STEP
        a, b, half = streets
        lo, hi = self.at0, self.at0 + (n - 1) * STEP
        m = (np.minimum(a, b)[:, [0, 2]] < hi).all(1) & (np.maximum(a, b)[:, [0, 2]] > lo).all(1)
        self.a, self.b, self.half = a[m], b[m], half[m]
        self.dist, self.road = np.full((n, n), 99.0), np.zeros((n, n))
        cap = np.full((n, n), 1e9)
        for a, b, r in zip(self.a, self.b, self.half):
            p0, d = a[[0, 2]] - self.at0, b[[0, 2]] - a[[0, 2]]
            i0 = np.clip(np.ceil((np.minimum(p0, p0 + d) - r - 11) / STEP).astype(int), 0, n - 1)
            i1 = np.clip(np.floor((np.maximum(p0, p0 + d) + r + 11) / STEP).astype(int), 0, n - 1)
            gx, gz = np.meshgrid(np.arange(i0[0], i1[0] + 1), np.arange(i0[1], i1[1] + 1))
            q = np.stack([gx, gz], -1) * STEP - p0
            along = (q @ d) / max(d @ d, .001)
            t = np.clip(along, 0, 1)
            far = np.linalg.norm(q - t[..., None] * d, axis=-1) - r
            y = a[1] + (b[1] - a[1]) * t
            w = (slice(i0[1], i1[1] + 1), slice(i0[0], i1[0] + 1))
            k = far < self.dist[w]
            self.dist[w] = np.where(k, far, self.dist[w]); self.road[w] = np.where(k, y, self.road[w])
            cap[w] = np.where((along == t) & (far < 5.8), np.minimum(cap[w], y), cap[w])
        self.free = self.dist > 3
        for a, b, r in zip(*(v[(np.minimum(rails[0], rails[1])[:, [0, 2]] < hi).all(1) & (np.maximum(rails[0], rails[1])[:, [0, 2]] > lo).all(1)] for v in rails)):
            i0 = np.clip(((np.minimum(a, b)[[0, 2]] - self.at0 - r - 3) / STEP).astype(int), 0, n - 1)
            i1 = np.clip(((np.maximum(a, b)[[0, 2]] - self.at0 + r + 3) / STEP).astype(int) + 1, 0, n - 1)
            gx, gz = np.meshgrid(np.arange(i0[0], i1[0] + 1), np.arange(i0[1], i1[1] + 1))
            q, d = np.stack([gx, gz], -1) * STEP + self.at0 - a[[0, 2]], (b - a)[[0, 2]]
            t = np.clip((q @ d) / max(d @ d, .001), 0, 1)
            self.free[i0[1]:i1[1] + 1, i0[0]:i1[0] + 1] &= np.linalg.norm(q - t[..., None] * d, axis=-1) > r + 3
        s = np.clip((self.dist - 5.5) / 5.5, 0, 1)
        self.blend, self.cap = s * s * (3 - 2 * s), cap - .42

    def laid(self, g):
        return np.minimum(np.where(self.dist < 11, (self.road - .42) * (1 - self.blend) + g * self.blend, g), self.cap)

    def at(self, g, p):
        q = (p - self.at0) / STEP
        i = np.clip(q.astype(int), 0, len(g) - 2)
        u, v = (q - i).T
        x, y = i.T
        return (g[y, x] * (1 - u) + g[y, x + 1] * u) * (1 - v) + (g[y + 1, x] * (1 - u) + g[y + 1, x + 1] * u) * v


def read_streets(path):
    b = path.read_bytes()
    n = struct.unpack("<I", b[4:8])[0]
    head, at = json.loads(b[8:8 + n]), 8 + n
    out = {"head": head}
    for name, kind, size in head["arrays"]:
        out[name] = np.frombuffer(b[at:at + size], "<" + kind)
        at += size
    return out


def outline(ring):
    """Points along the outline, 0.2 m outside, with their way out and how much of it each stands for."""
    a, b = ring, np.roll(ring, -1, 0)
    d = b - a
    long = np.linalg.norm(d, axis=1)
    k = np.maximum(np.ceil(long / 2).astype(int), 1)
    side = np.repeat(np.arange(len(a)), k)
    t = (np.concatenate([np.arange(c) for c in k]) + .5) / k[side]
    away = np.column_stack([d[:, 1], -d[:, 0]]) / np.maximum(long, .01)[:, None]
    if ((a[:, 0] * b[:, 1] - b[:, 0] * a[:, 1]).sum()) < 0: away = -away
    return a[side] + d[side] * t[:, None] + away[side] * .2, side, away, long, (long / k)[side]


def floors(land, g, houses):
    """Height of the ground floor of each house as houses.gd puts it, and the ground at its walls."""
    out = []
    for h in houses:
        mean = land.at(g, h["pts"]).mean()
        level = mean
        if h["front"].any():
            level = max(level, min(land.at(g, h["mids"][h["front"]]).max(), mean + 1.8))
        out.append((level, land.at(g, h["out"])))
    return out


def buried(level, y, h):
    """Metres of wall where the ground stands more than 0.4 m over the floor."""
    return float(h["part"][(y > level + .4) & ~h["party"]].sum())


def work(job):
    key, count_only = job
    land = Land(key, GRIDS, STREETS, RAILS)
    houses = []
    for h in HOUSES[key]:
        ring = np.asarray(h["ring"], float)
        size = abs((ring[:, 0] * np.roll(ring[:, 1], -1) - np.roll(ring[:, 0], -1) * ring[:, 1]).sum()) / 2 if len(ring) > 2 else 0
        if size < 25 or h["tall"] < 2.2 or h["code"] in CANOPIES or h["code"] // 10000 == 51009: continue
        o, side, away, long, part = outline(ring)
        houses.append({"pts": ring, "mids": (ring + np.roll(ring, -1, 0)) / 2, "out": o, "side": side, "part": part, "away": away, "long": long, "mid": h["mid"], "id": h["id"]})
    if not houses: return key, None, [], []
    plans = shapely.make_valid(np.array([shapely.Polygon(h["pts"]) for h in houses]))
    tree = shapely.STRtree(plans)
    for h in houses: h["party"] = np.zeros(len(h["out"]), bool)
    owner = np.concatenate([np.full(len(h["out"]), i) for i, h in enumerate(houses)])
    where = np.concatenate([np.arange(len(h["out"])) for h in houses])
    for i, j in zip(*tree.query(shapely.points(np.concatenate([h["out"] for h in houses])), "intersects")):
        if owner[i] != j: houses[owner[i]]["party"][where[i]] = True
    lines = shapely.linestrings(np.stack([land.a[:, [0, 2]], land.b[:, [0, 2]]], 1)) if len(land.a) else []
    ways = shapely.STRtree(lines)
    for h in houses:
        h["front"] = np.zeros(len(h["mids"]), bool)
        if not len(lines): continue
        ok = np.flatnonzero(h["long"] >= 2)
        for i, j in zip(*ways.query(shapely.points(h["mids"][ok]), "dwithin", distance=30)):
            p = h["mids"][ok[i]]
            a, d = land.a[j][[0, 2]], (land.b[j] - land.a[j])[[0, 2]]
            q = a + d * np.clip((p - a) @ d / max(d @ d, .001), 0, 1) - p
            if q @ h["away"][ok[i]] > np.linalg.norm(q) * .6: h["front"][ok[i]] = True
    before = floors(land, land.laid(land.raw), houses)
    was = [buried(l, y, h) for (l, y), h in zip(before, houses)]
    def tell(some, metres):
        """id, middle, metres of buried wall, how deep, and where: a point at the wall and the way out"""
        out = []
        for h, m, (l, y) in zip(houses, metres, some):
            if m > 2:
                k = int(np.argmax(np.where(h["party"], -99, y)))
                out.append((h["id"], *map(float, h["mid"]), round(m, 1), round(float(y[k] - l), 2), *map(float, h["out"][k]), *map(float, h["away"][h["side"][k]])))
        return out
    if count_only: return key, None, tell(before, was), []
    g = land.raw.copy()
    n = len(g)
    for _ in range(3):
        cap = np.full((n, n), 1e9)
        for h, m, (level, y) in zip(houses, was, floors(land, land.laid(g), houses)):
            if m <= 2 or not ((y > level + .1) & ~h["party"]).any(): continue
            lo = np.clip(((h["pts"].min(0) - land.at0 - 9) / STEP).astype(int), 0, n - 1)
            hi = np.clip(((h["pts"].max(0) - land.at0 + 9) / STEP).astype(int) + 1, 0, n - 1)
            gx, gz = np.meshgrid(np.arange(lo[0], hi[0] + 1), np.arange(lo[1], hi[1] + 1))
            p = np.stack([gx, gz], -1) * STEP + land.at0
            away = shapely.distance(shapely.Polygon(h["pts"]), shapely.points(p))
            w = (slice(lo[1], hi[1] + 1), slice(lo[0], hi[0] + 1))
            # the corners of a square that touches a wall are up to 5.7 m away
            cap[w] = np.minimum(cap[w], np.where(away < 9, level - CLEAR + np.maximum(away - 4, 0) / 3, 1e9))
        g = np.where(land.free, np.minimum(g, np.maximum(cap, land.raw - CUT)), g)
    after = floors(land, land.laid(g), houses)
    now = [buried(l, y, h) for (l, y), h in zip(after, houses)]
    p = land.PAD
    return key, np.round((land.raw - g) * 100).astype(int), tell(before, was), tell(after, now)


def main():
    global GRIDS, HOUSES, STREETS, RAILS
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--pack", type=Path, default=ROOT / "city/duesseldorf")
    ap.add_argument("--count", action="store_true")
    ap.add_argument("--list", type=Path, help="write which houses were and are buried")
    o = ap.parse_args()
    info = json.loads((o.pack / "index.json").read_text())
    if info.get("levelled") and not o.count: sys.exit("this pack is levelled already")
    s = read_streets(ROOT / "city/map/streets.bin")
    P, way = s["nodes"].reshape(-1, 3).astype(float), s["sway"]
    ride = np.flatnonzero((s["sride"] > 0) & (s["flags"][way] & 6 == 0))       # neither bridges nor tunnels press the ground
    half = s["width"] / 20 + np.maximum(s["park_r"].astype(int) + s["walk_r"], s["park_l"].astype(int) + s["walk_l"]) / 10
    STREETS = P[s["sa"][ride]], P[s["sb"][ride]], half[way[ride]]
    rail = np.flatnonzero((s["kind"][way] >= s["head"]["kinds"].index("rail")) & (s["flags"][way] & 4 == 0))
    RAILS = P[s["sa"][rail]], P[s["sb"][rail]], half[way[rail]]
    files = sorted(o.pack.glob("*_*.city"))
    with Pool(8) as pool:
        packs = dict(zip([tuple(map(int, f.stem.split("_"))) for f in files], pool.map(read_tile, files, 8)))
    GRIDS = {k: g for k, (g, _) in packs.items()}
    HOUSES = {k: l for k, (_, l) in packs.items()}
    cuts, was, now = {}, [], []
    with Pool(8) as pool:
        for k, cut, a, b in pool.imap_unordered(work, [(k, o.count) for k in packs], 4):
            if cut is not None: cuts[k] = cut
            was += a; now += b
    print(len(was), "houses with more than 2 m of wall buried by more than 0.4 m" + ("" if o.count else f", {len(now)} afterwards"))
    if o.list: o.list.write_text(json.dumps([was, now]))
    if o.count: return
    # each tile cut its margin too: the deepest cut counts
    changed, p, packer = [], Land.PAD, zstandard.ZstdCompressor(level=19)
    for k, (g, l) in packs.items():
        cut = np.zeros_like(g)
        for dx in (-1, 0, 1):
            for dz in (-1, 0, 1):
                c = cuts.get((k[0] + dx, k[1] + dz))
                if c is None: continue
                x, z = -dx * N + p, -dz * N + p          # where this tile begins in the margin of the other
                n = len(c)
                a, b, e, f = max(x, 0), min(x + N + 1, n), max(z, 0), min(z + N + 1, n)
                cut[e - z:f - z, a - x:b - x] = np.maximum(cut[e - z:f - z, a - x:b - x], c[e:f, a:b])
        if cut.max() < 5: continue
        (o.pack / f"{k[0]}_{k[1]}.city").write_bytes(bc.pack_tile(g - cut, l, packer.compress))
        changed.append((int((cut > 4).sum()), f"{k[0]}_{k[1]}.city"))
    (o.pack / "index.json").write_text(json.dumps({**info, "levelled": True}, ensure_ascii=False))
    print(len(changed), "tiles written,", sum(c for c, _ in changed), "grid points lowered:", *(f for _, f in changed))


if __name__ == "__main__":
    main()
