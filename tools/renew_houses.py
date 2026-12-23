#!/usr/bin/env -S uv run --script
# /// script
# requires-python = ">=3.11"
# dependencies = ["numpy", "lxml", "pillow", "pyproj", "shapely", "mapbox-earcut", "scipy", "zstandard"]
# ///
"""Brings the houses of the city pack (tools/build_city.py) up to date. Run it after build_city.py and before
tools/level_ground.py; a second run changes next to nothing (a few houses that the first one uncovered).

  uv run --script tools/renew_houses.py [--pack city/duesseldorf] [--list FILE.json]

The survey of the state is some years old: it knows quarters under construction as stumps of 1 to 2 m, houses pulled
down since, and none of the newest ones. Where the city's newer 3D model reaches (tools/fetch_city3d.py: Heerdt to the
old town) its shapes and heights replace houses that differ clearly, houses it has beyond the survey are added, and
those that neither it nor OpenStreetMap (city/map) knows are left out. Elsewhere residential stumps get a likely
height if OpenStreetMap has a house there, and are left out if not. Railings of narrow bridges are left out too. The pictures of the model are not used.

Sources: "Gebäude LoD2 texturiert", Landeshauptstadt Düsseldorf, dl-de/zero-2-0; map data © OpenStreetMap contributors."""
import argparse, collections, glob, gzip, hashlib, json, math, os, struct, sys
from multiprocessing import Pool
from pathlib import Path

import numpy as np
import shapely
import zstandard
from shapely.geometry import Polygon

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import build_city as bc
import facade_photos as fp

ROOT = Path(__file__).resolve().parent.parent
MODEL = ROOT / "reference/city3d"
# Repaired by hand in chunk_builder.gd and houses.gd, which look for the outline of the survey
KEEP = {34350619753642, 255992472672997, 37947263558835, 82104846080584, 248124300771599, 156193067099541, 57889294784461, 11396923012863}
CABINS = {149022912702956, 179194160235315}      # of building sites, in the lane
WALLS = (510091700, 510091750)
OFF = 2.0            # metres of height that count as different
NO_HOUSE = {"garage", "garages", "carport", "shed", "roof", "hut", "greenhouse", "tent"}
LIVING = {"apartments", "residential", "house", "terrace", "detached", "semidetached_house", "semidetached", "dormitory"}


def house_id(gml, k):
    return int.from_bytes(hashlib.blake2b(f"{gml}/{k}".encode(), digest_size=6).digest(), "little")


# --- reading

def read_tile(path):
    b = path.read_bytes()
    s = struct.unpack("<4I", b[4:20])
    un = zstandard.ZstdDecompressor()
    g = np.frombuffer(un.decompress(b[20:20 + s[0]], max_output_size=s[1]), np.uint8).astype(np.int32)
    k = bc.N + 1
    return (g[:k * k] + 256 * g[k * k:]).reshape(k, k), bc.unpack_houses(un.decompress(b[20 + s[0]:], max_output_size=s[3]))


def doubles(houses, added):
    """Added houses that are no houses of their own: cabins of a building site in the street (CABINS), solid blocks where the survey
    knows a roof on posts, and what lies within another house and is not taller."""
    solid = [h for h in houses.values() if len(h["ring"]) > 2]
    plans = shapely.make_valid(np.array([Polygon(h["ring"]) for h in solid]))
    tree, gone = shapely.STRtree(plans), set()
    for i, h in enumerate(solid):
        if h["id"] in CABINS: gone.add(h["id"])
        if h["id"] not in added: continue
        for k in tree.query(plans[i], "intersects"):
            b = solid[k]
            if k == i or b["id"] in gone or b["id"] in CABINS or b["base"] + b["tall"] < h["base"] + h["tall"] - 2: continue
            if plans[k].intersection(plans[i]).area > .85 * plans[i].area:
                gone.add(h["id"]); break
    return gone


def others(pack):
    b = (pack / "others.city").read_bytes()
    s = struct.unpack("<4I", b[4:20])
    return bc.unpack_houses(zstandard.ZstdDecompressor().decompress(b[20 + s[0]:], max_output_size=s[3]))


def read_model(job):
    """The buildings of one square of the model: triangles in city metres with heights above sea level."""
    name, box = job
    g = fp.Glb((MODEL / name).read_bytes())
    x = g.j["extensions"]["EXT_structural_metadata"]["propertyTables"][0]
    n, props = x["count"], x["properties"]
    def words(k):
        if k not in props: return [""] * n
        d, o = bytes(g.view(props[k]["values"])[0]), np.frombuffer(g.view(props[k]["stringOffsets"])[0], "<u4", n + 1)
        return [d[o[i]:o[i + 1]].decode("utf-8", "replace") for i in range(n)]
    ids, kinds = words("id"), words("function")
    floor = np.frombuffer(g.view(props["Bodenhoehe"]["values"])[0], "<f8", n)
    prims = []
    for prim in g.j["meshes"][0]["primitives"]:
        p = g.accessor(prim["attributes"]["POSITION"]).astype(float)
        prims.append((prim, np.stack([p[:, 0], -p[:, 2], p[:, 1]], 1)))
    t = fp.shift(np.concatenate([p for _, p in prims]), box)
    parts = [[] for _ in range(n)]
    for prim, p in prims:
        p = fp.city(p + t)
        f = g.accessor(prim["attributes"]["_FEATURE_ID_0"])[:, 0].astype(int)
        i = (g.accessor(prim["indices"])[:, 0].astype(int) if "indices" in prim else np.arange(len(p))).reshape(-1, 3)
        for k in np.unique(f[i[:, 0]]):
            parts[k].append(p[i[f[i[:, 0]] == k]])
    out = []
    for k in range(n):
        if parts[k]:
            tri = np.concatenate(parts[k])
            size = np.linalg.norm(np.cross(tri[:, 1] - tri[:, 0], tri[:, 2] - tri[:, 0]), axis=1)
            out.append({"gml": ids[k], "kind": kinds[k], "floor": floor[k], "tri": tri[size > 1e-4], "square": name})
    up = np.median([h["floor"] - h["tri"][:, :, 1].min() for h in out])
    for h in out:
        own = h["floor"] - h["tri"][:, :, 1].min()
        h["tri"] = h["tri"] + [0, own if abs(own - up) < 8 else up, 0]
        n3 = slopes(h["tri"])
        flat = [q for q in shapely.make_valid(shapely.polygons(h["tri"][n3[:, 1] > 0.02][:, :, [0, 2]]))] if (n3[:, 1] > 0.02).any() else []
        h["plan"] = shapely.union_all(flat, grid_size=0.01) if flat else Polygon()
    return [h for h in out if h["plan"].area > 1]


def slopes(tri):
    n = np.cross(tri[:, 1] - tri[:, 0], tri[:, 2] - tri[:, 0])
    return n / np.maximum(np.linalg.norm(n, axis=1), 1e-9)[:, None]


def read_osm(path):
    out = []
    for e in json.load(gzip.open(path))["elements"]:
        t = e.get("tags", {})
        if "building" not in t or t["building"] == "no": continue
        lines = [e["geometry"]] if "geometry" in e else [m["geometry"] for m in e.get("members", []) if m.get("role") == "outer" and "geometry" in m]
        for l in lines:
            p = np.array(l, float).reshape(-1, 2)
            if len(p) > 3:
                out.append((f"{e['type']}{e['id']}", shapely.make_valid(Polygon(np.column_stack([(p[:, 1] - bc.LON0) * bc.KX, -(p[:, 0] - bc.LAT0) * bc.KZ]))), t))
    return out


class Plans:
    """Areas to ask how much of another one they cover."""
    def __init__(self, areas):
        self.areas, self.tree = areas, shapely.STRtree(areas)

    def near(self, p, reach=0.0):
        return self.tree.query(p, "dwithin", distance=reach) if reach else self.tree.query(p, "intersects")

    def cover(self, p):
        k = self.near(p)
        return float(shapely.area(shapely.union_all([self.areas[i].intersection(p) for i in k])) / max(p.area, 0.01)) if len(k) else 0.0


# --- comparing

def is_other(k):
    h = MODELS[k]
    return max(sum(b["plan"].area for b in h["old"]), h["plan"].area) > 25 and differs(h["old"], [h], min(b["base"] for b in h["old"]))


def heights(tri, points):
    """The highest roof over each point, nan where there is none."""
    out = np.full(len(points), np.nan)
    for t in tri[slopes(tri)[:, 1] > 0.02]:
        p = t[:, [0, 2]]
        k = np.flatnonzero(((points >= p.min(0) - .01) & (points <= p.max(0) + .01)).all(1))
        m = np.array([p[1] - p[0], p[2] - p[0]]).T
        if not len(k) or abs(np.linalg.det(m)) < 1e-6: continue
        u, v = np.linalg.solve(m, (points[k] - p[0]).T)
        ok = (u > -.001) & (v > -.001) & (u + v < 1.001)
        y = t[0, 1] + u * (t[1, 1] - t[0, 1]) + v * (t[2, 1] - t[0, 1])
        out[k[ok]] = np.fmax(out[k[ok]], y[ok])
    return out


def differs(olds, news, base):
    """Whether the houses of the survey and of the model on this spot are clearly not the same."""
    a, b = shapely.union_all([h["plan"] for h in olds]), shapely.union_all([h["plan"] for h in news])
    both = a.union(b)
    x0, z0, x1, z1 = both.bounds
    s = max(.5, math.sqrt(both.area) / 25)
    p = np.stack(np.meshgrid(np.arange(x0 + s / 2, x1, s), np.arange(z0 + s / 2, z1, s)), -1).reshape(-1, 2)
    at = shapely.points(p)
    p = p[(shapely.distance(at, a.boundary) > .6) & (shapely.distance(at, b.boundary) > .6)]
    if len(p) < 8: return False
    o = heights(np.concatenate([h["roof"].reshape(-1, 3, 3).astype(float) for h in olds]), p)
    n = heights(np.concatenate([h["tri"] for h in news]), p)
    ok = np.isfinite(o) | np.isfinite(n)
    if ok.sum() < 8: return False
    d = (np.nan_to_num(n, nan=base) - np.nan_to_num(o, nan=base))[ok]
    return (np.abs(d) > OFF).mean() > .5 or abs(np.median(d)) > OFF and (np.abs(d) > OFF).mean() > .3


# --- building houses from triangles

def pieces(w):
    """A wall cut upright where its foot or its top makes a step: houses.gd takes the lowest corner for the eaves,
    so an arcade or a lower wing in the same plane would cost the whole front its windows."""
    whole = w.poly.buffer(-0.08, join_style="mitre").buffer(0.08, join_style="mitre")
    whole = max(bc.polys(whole), key=lambda p: p.area) if len(bc.polys(whole)) == 1 else w.poly
    q = np.array(whole.exterior.coords)
    d = np.abs(np.diff(q, axis=0))
    a, _, b, _ = whole.bounds
    cuts = [a]
    for u in sorted(q[:-1][(d[:, 0] < 0.15) & (d[:, 1] > 1), 0]):
        if u > cuts[-1] + 0.4 and u < b - 0.4: cuts.append(u)
    if len(cuts) == 1:
        w.poly = Polygon(whole.exterior)
        return [w]
    out = []
    for u, v in zip(cuts, cuts[1:] + [b]):
        for p in bc.polys(whole.intersection(shapely.box(u, -1e3, v, 1e3))):
            p = p.simplify(0.02)
            if p.bounds[2] - p.bounds[0] > 0.05 and p.bounds[3] - p.bounds[1] > 0.05: out.append(bc.Wall(w.n, w.d, p, w.house))
    return out


def chords(walls, blind):
    """Rounded fronts come as strips of 20 to 50 cm, too narrow for a window: strips of the same height that follow each
    other become one wall up to 2 m wide, as long as it stays within 10 cm of the curve."""
    left, rest = {}, []
    for w, b in zip(walls, blind):
        w = np.asarray(w)
        plain = len(w) == 4 and abs(w[0, 1] - w[1, 1]) < .02 and abs(w[2, 1] - w[3, 1]) < .02 and np.hypot(*(w[1] - w[0])[[0, 2]]) < .6
        key = (*np.round(w[0] * 20).astype(int).tolist(), round(float(w[3, 1]) * 20), b) if plain else None
        if plain and key not in left: left[key] = w
        else: rest.append((w, b))
    after = lambda w, b: (*np.round(w[1] * 20).astype(int).tolist(), round(float(w[2, 1]) * 20), b)
    heads = set(left) - {after(w, k[-1]) for k, w in left.items()}
    for k in sorted(heads, key=str) + sorted(set(left) - heads, key=str):        # closed rounds have no head
        run = []
        while k in left:
            w = left.pop(k)
            if run:
                a, z = run[0][0][[0, 2]], w[1][[0, 2]]
                long = np.hypot(*(z - a))
                off = [abs((z - a) @ (np.array([1, -1]) * (v[1][[2, 0]] - a[::-1]))) / max(long, .01) for v in run]
                if long > 2 or max(off) > .1:
                    rest.append((np.array([run[0][0], run[-1][1], run[-1][2], run[0][3]]), k[-1])); run = []
            run.append(w)
            k = after(w, k[-1])
        if run: rest.append((np.array([run[0][0], run[-1][1], run[-1][2], run[0][3]]), k[-1]))
    return [w for w, _ in rest], [b for _, b in rest]


def upright(tri):
    """Some walls of the model are twisted a little, so that one half leans and would count as roof: that half goes into
    the upright plane through its longest edge, the diagonal it shares with the other one."""
    tri = tri.copy()
    ny = np.abs(slopes(tri)[:, 1])
    for i in np.flatnonzero((ny >= 0.02) & (ny < 0.1)):
        t = tri[i]
        k = int(np.argmax([np.linalg.norm(t[(i + 1) % 3] - t[i]) for i in range(3)]))
        a, b, c = t[k], t[(k + 1) % 3], t[(k + 2) % 3]
        u = (b - a)[[0, 2]]
        long = np.hypot(*u)
        if long < 0.1: continue
        side = np.array([-u[1], u[0]]) / long
        off = float((c - a)[[0, 2]] @ side)
        if abs(off) < 0.4: c[[0, 2]] -= off * side
    return tri


def build(h, code, ground, first, count):
    """Houses as build_city.py makes them, one for each separate footprint; walls stay apart until all are known."""
    tri = upright(h["tri"])
    n = slopes(tri)
    plan = h["plan"].buffer(0.03, join_style="mitre").buffer(-0.03, join_style="mitre")
    out, walls = [], []
    for k, foot in enumerate(sorted(bc.polys(plan), key=lambda p: -p.area)):
        if foot.area < 1: continue
        mid = tri[:, :, [0, 2]].mean(1)
        mine = shapely.dwithin(foot, shapely.points(mid), 0.05) if len(bc.polys(plan)) > 1 else np.ones(len(tri), bool)
        t, m = tri[mine], n[mine]
        ring = np.array(shapely.geometry.polygon.orient(Polygon(foot.exterior).simplify(0.1), 1.0).exterior.coords)[:-1]
        low, land = t[:, :, 1].min(), ground(ring)
        base = low if abs(low - land.min()) < 1 else float(land.min())       # some models go down to the cellar
        base = round(base * bc.Q) / bc.Q
        t = t.copy()
        # feet of outer walls all go down to the ground, also where the model has them a little above its lowest point
        spots = np.round(t[:, :, [0, 2]] * 20).astype(int).reshape(-1, 2)
        _, spot = np.unique(spots, axis=0, return_inverse=True)
        y, of_wall = t[:, :, 1].reshape(-1), np.repeat(np.abs(m[:, 1]) < 0.02, 3)
        least = np.full(spot.max() + 1, np.inf)
        np.minimum.at(least, spot.ravel()[of_wall], y[of_wall])
        outer = shapely.dwithin(foot.exterior, shapely.points(t[:, :, [0, 2]].reshape(-1, 2)), 0.1)
        feet = (outer & (y < least[spot.ravel()] + 0.05) & (y < low + 0.5)).reshape(-1, 3)
        t[:, :, 1] = np.where(feet | (t[:, :, 1] < max(low + 0.05, base)), base, t[:, :, 1])
        t = np.round(t * bc.Q) / bc.Q
        c = np.cross(t[:, 1] - t[:, 0], t[:, 2] - t[:, 0])
        long = np.linalg.norm(t - np.roll(t, -1, 1), axis=2).max(1)
        good = np.linalg.norm(c, axis=1) > np.maximum(0.004, long * 0.03)
        steep = np.abs(m[:, 1]) < 0.02
        roof = t[good & ((m[:, 1] >= 0.02) | (m[:, 1] < -0.5) & (t[:, :, 1].min(1) > base + 1.5))]
        roof = roof[roof[:, :, 1].max(1) > base + 0.3]
        if not len(roof): continue
        up = np.cross(roof[:, 1] - roof[:, 0], roof[:, 2] - roof[:, 0])[:, 1]
        tops = up > 0
        high = float((roof[tops][:, :, 1].mean(1) * up[tops]).sum() / max(up[tops].sum(), 1e-6) - base)
        tall = float(roof[:, :, 1].max()) - base
        w, _ = bc.walls_of([[f[:, [0, 2, 1]]] for f in t[steep]], first + len(out), count)
        walls += [p for one in w for p in pieces(one)]
        out.append({"id": house_id(h["gml"], k), "code": code, "use": bc.GARAGE if foot.area < 30 and tall < 5 else bc.use_of(code, foot.area, high), "ring": np.round(ring * bc.Q) / bc.Q,
                    "mid": np.array(foot.centroid.coords[0]), "base": base, "tall": tall, "roof": roof.reshape(-1, 3), "walls": [], "blind": [], "plan": foot})
    return out, walls


def raised(h, tall):
    """The house with straight walls and a flat roof of the given height."""
    ring = np.asarray(h["ring"], float)
    ring = np.array(shapely.geometry.polygon.orient(Polygon(ring), 1.0).exterior.coords)[:-1]
    top = round((h["base"] + tall) * bc.Q) / bc.Q
    face = np.column_stack([ring, np.full(len(ring), top)])
    roof = bc.triangles([face], collections.Counter())
    if len(roof) and np.cross(roof[0, 1] - roof[0, 0], roof[0, 2] - roof[0, 0])[1] < 0: roof = roof[:, [0, 2, 1]]
    walls = []
    for a, b in zip(ring, np.roll(ring, -1, 0)):
        if np.hypot(*(b - a)) > 0.05:
            walls.append(np.array([[b[0], h["base"], b[1]], [a[0], h["base"], a[1]], [a[0], top, a[1]], [b[0], top, b[1]]]))
    return {**h, "tall": top - h["base"], "roof": roof.reshape(-1, 3), "walls": walls, "blind": [0] * len(walls)}


def main():
    global MODELS
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--pack", type=Path, default=ROOT / "city/duesseldorf")
    ap.add_argument("--list", type=Path, help="write what was changed")
    o = ap.parse_args()
    said, count = [], collections.Counter()
    where = lambda p: [round(bc.LAT0 - float(p[1]) / bc.KZ, 6), round(bc.LON0 + float(p[0]) / bc.KX, 6)]
    index = json.loads((MODEL / "index.json").read_text())
    with Pool(8) as pool:
        files = [f for f in sorted(o.pack.glob("*_*.city"))]
        packs = dict(zip([tuple(map(int, f.stem.split("_"))) for f in files], pool.map(read_tile, files, 8)))
        model = [h for l in pool.imap(read_model, [(n, b) for n, b in sorted(index.items()) if (MODEL / n).exists()], 4) for h in l]
        osm = {}
        for l in pool.imap_unordered(read_osm, sorted(glob.glob(str(ROOT / "city/map/5*.json.gz"))), 8):
            for key, p, t in l: osm[key, round(p.area, 1)] = (p, t)
    osm = list(osm.values())
    mapped = Plans([p for p, _ in osm])
    houses = {h["id"]: h for _, l in packs.values() for h in l}
    shapes = shapely.make_valid(np.array([Polygon(h["ring"]) for h in houses.values()]))
    for h, p in zip(houses.values(), shapes): h["plan"] = p
    print(len(houses), "houses,", len(model), "in the newer model,", len(osm), "in OpenStreetMap", flush=True)

    def ground(points):
        out = np.zeros(len(points))
        for i, p in enumerate(points):
            k = (math.floor(p[0] / bc.TILE), math.floor(p[1] / bc.TILE))
            q = (np.asarray(p) - np.array(k) * bc.TILE) / bc.STEP
            c = np.minimum(q.astype(int), bc.N - 1); u, v = q - c; g = packs[k][0]; x, y = c
            out[i] = ((g[y, x] * (1 - u) + g[y, x + 1] * u) * (1 - v) + (g[y + 1, x] * (1 - u) + g[y + 1, x + 1] * u) * v) / 100
        return out

    # the squares of the model are off by some centimetres; houses that did not change tell how much
    pairs = collections.defaultdict(list)
    for h in model:
        h["old"] = [houses[i] for i in (house_id(h["gml"], k) for k in range(12)) if i in houses]
        if h["old"] and h["plan"].area > 20 and abs(sum(b["plan"].area for b in h["old"]) / h["plan"].area - 1) < .03:
            pairs[h["square"]].append(np.array(h["plan"].centroid.coords[0]) - shapely.union_all([b["plan"] for b in h["old"]]).centroid.coords[0])
    for h in model:
        if len(pairs[h["square"]]) > 2:
            s = np.median(pairs[h["square"]], 0)
            h["tri"] = h["tri"] - [s[0], 0, s[1]]
            h["plan"] = shapely.affinity.translate(h["plan"], -s[0], -s[1])
    new = Plans([h["plan"] for h in model])
    known = {b["id"] for h in model for b in h["old"]}
    box = shapely.union_all([shapely.box((b[0] - bc.LON0) * bc.KX, -(b[3] - bc.LAT0) * bc.KZ, (b[2] - bc.LON0) * bc.KX, -(b[1] - bc.LAT0) * bc.KZ) for b in index.values()])
    shapely.prepare(box)
    inside = lambda h: shapely.contains_xy(box, float(h["mid"][0]), float(h["mid"][1]))

    drop, take = set(), {}            # ids that go, model houses that come (by their place in `model`)
    def swap(k, why):
        if any(b["id"] in KEEP for b in model[k]["old"]): return
        take[k] = why
        drop.update(b["id"] for b in model[k]["old"])
    MODELS = model
    partners = [k for k, h in enumerate(model) if h["old"]]
    with Pool(8) as pool:
        for k, yes in zip(partners, pool.map(is_other, partners, 64)):
            if yes: swap(k, "changed")
    # houses of the survey without a partner
    fresh = lambda k: not model[k]["old"]
    for h in houses.values():
        if h["id"] in known or h["id"] in KEEP or h["code"] // 10000 != 31001 or not inside(h): continue
        over = new.cover(h["plan"])
        if over < .15:
            if mapped.cover(h["plan"]) < .15:
                drop.add(h["id"]); count["gone"] += 1
                said.append(["gone", h["id"], *where(h["mid"]), round(h["plan"].area), round(float(h["tall"]), 1)])
        elif h["plan"].area > 25:
            by = [k for k in new.near(h["plan"]) if fresh(k) and new.areas[k].intersection(h["plan"]).area > .3 * min(new.areas[k].area, h["plan"].area)]
            if by and sum(new.areas[k].intersection(h["plan"]).area for k in by) > .6 * h["plan"].area and differs([h], [model[k] for k in by], h["base"]):
                drop.add(h["id"])
                for k in by: swap(k, "instead of another")
    old = Plans([h["plan"] for h in houses.values() if h["id"] not in drop])
    for k, h in enumerate(model):
        if k in take or not fresh(k) or h["plan"].area < 25: continue
        tall = h["tri"][:, :, 1].max() - h["floor"]
        # what is lower and not on the map either is a tent, a boat, a car park below a lawn
        if tall > 2.2 and old.cover(h["plan"]) < .2 and (mapped.cover(h["plan"]) > .4 or tall > 5 and h["plan"].area > 60):
            swap(k, "added")
    # walls of neighbours towards such a house were left out or end too low now: those come from the model too
    touched = Plans([houses[i]["plan"] for i in drop] + [model[k]["plan"] for k in take])
    beside = []
    if drop or take:
        for k, h in enumerate(model):
            if k not in take and h["old"] and not any(b["id"] in KEEP for b in h["old"]) and len(touched.near(h["plan"], .3)): beside.append(k)

    built, walls, keep = [], [], len(take)
    last = {*take, *beside}             # houses around those only tell which walls stand against another one
    near = Plans([model[k]["plan"] for k in last]) if last else None
    todo = [*take, *beside] + [k for k, h in enumerate(model) if last and k not in last and h["old"] and len(near.near(h["plan"], .1))]
    for at, k in enumerate(todo):
        h = model[k]
        code = h["old"][0]["code"] if h["old"] else 0
        if not code:
            code = 310010000 + int(h["kind"]) if h["kind"].isdigit() else 0
            if not code:
                by = [i for i in mapped.near(h["plan"]) if mapped.areas[i].intersection(h["plan"]).area > .4 * h["plan"].area]
                code = 310011000 if by and osm[by[0]][1]["building"] in LIVING else 310012460 if by and osm[by[0]][1]["building"] in NO_HOUSE else 310012000
        some, w = build(h, code, ground, len(built), count)
        for s in some: s["stays"], s["k"] = at < keep, k
        built += some; walls += w
        if at < keep:
            count[take[k]] += 1
            if some:
                said.append([take[k], some[0]["id"], *where(some[0]["mid"]), round(some[0]["plan"].area), round(max((float(b["tall"]) for b in h["old"]), default=0), 1), round(some[0]["tall"], 1)])
    for w in bc.hide(walls, count) if walls else []:
        built[w.house]["walls"].append(bc.wall_points(w)); built[w.house]["blind"].append(w.blind)
    for h in built: h["walls"], h["blind"] = chords(h["walls"], h["blind"])
    for i in drop: houses.pop(i, None)
    houses.update({h["id"]: h for h in built if h["stays"]})
    def shared(w):
        ends = shapely.points(np.array(sorted(w[:, [0, 2]].tolist()))[[0, -1]])
        return bool(shapely.dwithin(edge, ends, .4).all())
    fresh_walls = collections.defaultdict(list)
    for h in built:
        fresh_walls[h["k"]] += zip(h["walls"], h["blind"])
    for k in beside:
        edge = shapely.union_all([touched.areas[i] for i in touched.near(model[k]["plan"], .4)])
        olds = [{**b, "walls": [], "blind": []} for b in model[k]["old"]]
        for new_one, b in zip(olds, model[k]["old"]):
            for w, blind in zip(b["walls"], b["blind"]):
                if not shared(w): new_one["walls"].append(w); new_one["blind"].append(blind)
        for w, blind in fresh_walls[k]:
            if shared(w):
                b = min(olds, key=lambda b: shapely.distance(b["plan"], shapely.Point(w[:, [0, 2]].mean(0))))
                b["walls"].append(w); b["blind"].append(blind)
        for new_one, b in zip(olds, model[k]["old"]):
            if [w.tobytes() for w in new_one["walls"]] != [np.asarray(w).tobytes() for w in b["walls"]]:
                houses[b["id"]] = new_one; count["neighbour"] += 1

    for i in doubles(houses, {h["id"] for h in built if h["stays"]}):
        houses.pop(i, None); count["double"] += 1

    # Railings of narrow bridges, which the survey fills down to the ground; the game draws its own
    decks = [h for h in others(o.pack) if h["code"] // 10000 == 53001]
    plans = shapely.make_valid(np.array([Polygon(h["ring"]) for h in decks]))
    tree = shapely.STRtree(plans)
    for h in list(houses.values()):
        if h["code"] not in WALLS: continue
        for k in tree.query(h["plan"], "dwithin", distance=1.5):
            box4 = np.array(shapely.minimum_rotated_rectangle(plans[k]).exterior.coords)
            long = max(np.hypot(*(box4[1] - box4[0])), np.hypot(*(box4[2] - box4[1])))
            if plans[k].area / long < 10 and plans[k].buffer(1.5).intersection(h["plan"]).area > .9 * h["plan"].area and h["base"] + h["tall"] < decks[k]["base"] + decks[k]["tall"] + 1.5:
                del houses[h["id"]]; count["railing"] += 1; said.append(["railing", h["id"], *where(h["mid"]), round(h["plan"].area), round(float(h["tall"]), 1)])
                break

    # residential stumps where there is no newer model
    living = [h for h in houses.values() if h["use"] in (bc.HOME, bc.FLATS) and h["tall"] > 4]
    around = shapely.STRtree(shapely.points([h["mid"] for h in living]))
    for h in list(houses.values()):
        kind = h["code"] - 310010000
        if h["tall"] >= 2.3 or not (kind == 1000 or 1010 <= kind <= 1223) or h["plan"].area < 40 or inside(h) or h["id"] in KEEP: continue
        by = [i for i in mapped.near(h["plan"]) if mapped.areas[i].intersection(h["plan"]).area > .4 * min(mapped.areas[i].area, h["plan"].area)]
        if len([i for i in by if osm[i][1]["building"] in ("house", "terrace") and "building:levels" in osm[i][1]]) > 1: continue     # chunk_builder.gd: _townhouses
        if not by:
            if mapped.cover(h["plan"]) < .15:
                del houses[h["id"]]; count["stump, gone"] += 1; said.append(["stump, gone", h["id"], *where(h["mid"]), round(h["plan"].area), round(float(h["tall"]), 1)])
            continue
        if osm[by[0]][1]["building"] in NO_HOUSE: continue
        levels = [float(osm[i][1]["building:levels"]) for i in by if osm[i][1].get("building:levels", "").replace(".", "", 1).isdigit()]
        next_to = [living[i]["tall"] for i in around.query(shapely.Point(h["mid"]), "dwithin", distance=60) if .4 < living[i]["plan"].area / h["plan"].area < 2.5]
        tall = max(levels) * 3 + .5 if levels else float(np.clip(np.median(next_to), 5, 14)) if len(next_to) > 2 else 9.0 if h["plan"].area < 600 else 12.0
        houses[h["id"]] = r = raised(h, round(tall * 4) / 4)
        r["use"] = bc.use_of(h["code"], h["plan"].area, r["tall"])
        count["stump, raised"] += 1; said.append(["stump, raised", h["id"], *where(h["mid"]), round(h["plan"].area), round(float(h["tall"]), 1), r["tall"]])

    was = {k: [h["id"] for h in l] for k, (_, l) in packs.items()}
    old_of = {h["id"]: h for _, l in packs.values() for h in l}
    tiles = collections.defaultdict(list)
    for h in houses.values(): tiles[math.floor(h["mid"][0] / bc.TILE), math.floor(h["mid"][1] / bc.TILE)].append(h)
    changed, packer = [], zstandard.ZstdCompressor(level=19)
    for k, (g, _) in packs.items():
        if len(was[k]) == len(tiles[k]) and all(old_of.get(h["id"]) is h for h in tiles[k]): continue
        l = sorted(tiles[k], key=lambda h: (np.float32(h["mid"][1]) // 64, np.float32(h["mid"][0]) // 64, h["id"]))
        (o.pack / f"{k[0]}_{k[1]}.city").write_bytes(bc.pack_tile(g, l, packer.compress))
        changed.append(f"{k[0]}_{k[1]}.city")
    if changed:
        info = json.loads((o.pack / "index.json").read_text())
        info["houses"] = len(houses)
        if "texturiert" not in info["source"]: info["source"] += "; Gebäude LoD2 texturiert, Landeshauptstadt Düsseldorf, Datenlizenz Deutschland - Zero - Version 2.0"
        (o.pack / "index.json").write_text(json.dumps(info, ensure_ascii=False))
    if o.list: o.list.write_text(json.dumps(said, default=float, ensure_ascii=False))
    print(dict(count)); print(len(changed), "tiles written:", *changed)


if __name__ == "__main__":
    main()
