"""What the land tiles of build_map.py do not say about the ground, worked out once: scripts/shore.gd and osm_land.gd draw it.

  pip install numpy scipy pillow shapely zstandard osmium
  python tools/build_ground.py city/map city/duesseldorf duesseldorf-regbez-latest.osm.pbf      (after build_map.py and build_trees.py; needs the photos of aerial.py)

Writes city/map/ROW_COL.ground.gz beside every tile, JSON in city metres (x east, z south):
  water   [look, level or its four corner values, box, rings]   all water of the tile joined, look: 0 river, 1 lake, 2 harbour, 3 treatment works
  cover   [code, rings]                                         see COVER in osm_land.gd: paved yards, lawns between halls, beaches, beds ...
  bays    [degrees, rings]                                      parking bays that OsmLand._bays does not draw itself
  strokes [width, x, z, x, z ...]                               white lines on sports grounds
  slabs   [from, to, width, x, z, x, z ...]                     concrete walls, heights above sea level
  piers   [width, x, z, x, z ...] and decks [ring]              jetties
  stages  [x, z, y, 1 at an outer edge, x, z ...]                pieces of raised platforms, y above sea level
  wires   [x, z, y, turn, height, the same of the next pylon]    high-voltage lines
  cages   ids of fences around sports grounds, rural ids of those between meadows
  hedges  [height, x, z, x, z]
  items   [kind, x, z, turn, variant]                           see KINDS in shore.gd
Mapped are water, jetties, car parks, pitches, gardens, moorings. Seen on the open aerial photo (no picture goes into the game): what is paved,
green or sand. Invented: which bay has a car, which jetty a boat, the beds and hedges of the allotments, trailers in the yards."""
import collections, glob, gzip, json, math, multiprocessing, os, random, struct, sys
import numpy as np
from PIL import Image, ImageDraw
from scipy import ndimage
import shapely
import shapely.ops
from shapely import affinity
from shapely.geometry import LineString, Point, Polygon, box
from shapely.ops import unary_union
from shapely.strtree import STRtree
import aerial
from city_terrain import Terrain

ROW, COL = 0.01, 0.016
KINDS = ["car", "trailer", "container", "sailboat", "motorboat", "barge", "ship", "ferry", "caravan", "tent", "bush", "fruit", "goal", "net", "plane", "crane", "ferrysign", "rock", "scraper", "pylon", "halt"]
K = {k: i for i, k in enumerate(KINDS)}
PAVED, LAWN, SCRUB, BEACH, SOIL, BED, STONES, BEIGE, GRAVEL = range(1, 10)
X0, Z0, W, H, PX = -13400, -14400, 14600, 11000, 2             # rasters of the whole map, 2 m a pixel
SOFT = {"grass", "meadow", "village_green", "recreation_ground", "park", "garden", "golf_course", "grassland", "allotments", "flowerbed", "farmland", "farmyard", "vineyard", "orchard", "plant_nursery",
        "greenhouse_horticulture", "forest", "wood", "scrub", "heath", "wetland", "water", "basin", "reservoir", "sand", "beach", "pitch", "track", "playground", "cemetery", "swimming_pool", "shrubbery",
        "dog_park", "horse_riding", "animal_keeping"}
WORKS = {"commercial", "industrial", "railway", "construction", "retail", "brownfield", "landfill", "depot", "military", "quarry"}
TOWN = {"residential", "garages", "education", "religious", "fairground"}
LOOSE = {"grass", "grass_paver", "gravel", "fine_gravel", "unpaved", "ground", "dirt"}


def xz(lat, lon): return aerial.metres(lat, lon)


def rings_of(e):
    return [[xz(g[i], g[i + 1]) for i in range(0, len(g), 2)] for g in e.get("rings") or [e["geometry"]]]


def shape(e):
    """The polygon of an element, None if it is not closed."""
    rs = [r for r in rings_of(e) if len(r) > 3 and math.dist(r[0], r[-1]) < 1.0]
    if not rs: return None
    p = Polygon(rs[0]).buffer(0)
    for r in rs[1:]: p = p.symmetric_difference(Polygon(r).buffer(0))      # rings inside others are holes
    return p if p.area > 1.0 else None


def polys(g): return [p for p in getattr(g, "geoms", [g]) if p.geom_type == "Polygon" and p.area > 0.5]


def lines(g): return [p for p in getattr(g, "geoms", [g]) if p.geom_type == "LineString" and p.length > 0]


def flat(line, digits=1): return [round(v, digits) for p in line for v in p[:2]]


def pack(p): return [flat(p.exterior.coords)] + [flat(r.coords) for r in p.interiors]


def tile_box(r, c, grow=0.0):
    x0, z1 = xz(r * ROW, c * COL); x1, z0 = xz((r + 1) * ROW, (c + 1) * COL)
    return box(x0 - grow, z0 - grow, x1 + grow, z1 + grow)


def pix(p): return (p[0] - X0) / PX, (p[1] - Z0) / PX


def angle(d): return math.atan2(d[0], d[1])            # turn about y so that +z points along d


def sides(p):
    """Corner, long and short direction of the rectangle around a shape, and its two lengths."""
    r = np.array(p.minimum_rotated_rectangle.exterior.coords); a, b, base = r[1] - r[0], r[2] - r[1], r[0]
    if np.hypot(*a) < np.hypot(*b): a, b, base = b, -a, r[1]
    long, wide = np.hypot(*a), np.hypot(*b)
    return base, a / long, b / wide, long, wide


class Out(dict):
    def __missing__(self, k): self[k] = []; return self[k]


class Map:
    """All elements once, what stands in the way, and where results go."""
    def __init__(self, folder):
        self.keys, seen, pieces = [], {}, collections.defaultdict(int)
        for path in sorted(glob.glob(folder + "/*_*.json.gz")):
            self.keys.append(tuple(map(int, os.path.basename(path).split(".")[0].split("_"))))
            for e in json.load(gzip.open(path))["elements"]: seen[e["type"], e["id"]] = e
        self.all = list(seen.values()); self.areas = [e for e in self.all if e["type"] != "node" and "building" not in e["tags"]]
        self.outs = {k: Out() for k in self.keys}
        self.built, self.roads, bridges, trees = [], [], [], []
        for e in self.all:
            t = e["tags"]
            if e["type"] == "node":
                if t.get("natural") == "tree": trees.append(xz(e["lat"], e["lon"]))
            elif "building" in t:
                s = shape(e)
                if s: self.built.append(s)
            elif e["type"] == "way" and ("highway" in t and t.get("area") != "yes" or "railway" in t) and t.get("tunnel", "no") == "no":
                l = LineString(rings_of(e)[0])
                if "highway" in t: self.roads.append((l, t))
                if t.get("bridge", "no") != "no": bridges.append(l.buffer(16))
        with open(folder + "/trees.bin", "rb") as f:
            f.read(4); n, = struct.unpack("<I", f.read(4)); trees += [tuple(v[:2]) for v in np.fromfile(f, "<f4", n * 4).reshape(-1, 4).tolist()]
        self.built_tree, self.road_tree, self.bridge_tree, self.tree_tree = STRtree(self.built), STRtree([r[0] for r in self.roads]), STRtree(bridges), STRtree([Point(p) for p in trees])
        print(len(self.keys), "tiles", len(self.all), "elements", flush=True)

    def item(self, kind, x, z, turn=0.0, variant=0):
        lat, lon = aerial.degrees(x, z); o = self.outs.get((math.floor(lat / ROW), math.floor(lon / COL)))
        if o is not None: o["items"].append([K[kind], round(float(x), 1), round(float(z), 1), round(turn % math.tau, 2), variant])

    def spread(self, name, value, g, grow=0.0):
        x0, z0, x1, z1 = g.bounds; (la1, lo0), (la0, lo1) = aerial.degrees(x0 - grow, z0 - grow), aerial.degrees(x1 + grow, z1 + grow)
        for r in range(math.floor(la0 / ROW), math.floor(la1 / ROW) + 1):
            for c in range(math.floor(lo0 / COL), math.floor(lo1 / COL) + 1):
                if (r, c) in self.outs: self.outs[r, c][name].append(value)

    def clear(self, g, room=0.4, street=0.0, stem=0.9):
        """Whether nothing stands or runs where g is."""
        if len(self.built_tree.query(g.buffer(room), "intersects")) or len(self.tree_tree.query(g.buffer(stem), "intersects")): return False
        for i in self.road_tree.query(g.buffer(6)):
            wide = {"footway": 1.0, "path": 1.0, "steps": 1.0, "cycleway": 1.4, "track": 1.6, "service": 1.9}.get(self.roads[i][1]["highway"], 4.0)
            if self.roads[i][0].distance(g) < wide + street: return False
        return True


def use_of(t): return t.get("landuse") or t.get("natural") or t.get("leisure") or ""


def main(folder, pack_folder, extract):
    m = Map(folder); land = Terrain(pack_folder)
    extras(m, land, extract); walls(m, land); water(m, land); parking(m); sport(m); gardens(m); camps(m); harbour(m); cover(m, land)
    print("placed", {KINDS[k]: n for k, n in collections.Counter(i[0] for o in m.outs.values() for i in o["items"]).most_common()}, flush=True)
    total = 0
    for (r, c), o in m.outs.items():
        with gzip.GzipFile(f"{folder}/{r}_{c}.ground.gz", "wb", 9, mtime=0) as f: f.write(json.dumps(o, separators=(",", ":")).encode())
        total += os.path.getsize(f"{folder}/{r}_{c}.ground.gz")
    print("written", round(total / 1e6, 1), "MB", {k: sum(len(o.get(k, [])) for o in m.outs.values()) for k in ("water", "cover", "bays", "strokes", "slabs", "piers", "decks", "hedges", "items", "stages", "wires")})


# --- pylons and platforms, straight from the extract

def extras(m, land, extract):
    import osmium
    from osmium.filter import KeyFilter
    towers, lines_, stages = {}, [], []; rng = random.Random(23)
    for o in osmium.FileProcessor(extract).with_filter(KeyFilter("power")):
        t = o.tags.get("power")
        if o.is_node() and t == "tower": towers[o.id] = [*xz(o.lat, o.lon), o.tags.get("height", ""), []]
        elif o.is_way() and t == "line" and o.tags.get("location") != "underground":
            volt = max([int(v) for v in o.tags.get("voltage", "").replace(" ", "").split(";") if v.isdigit()] or [0]); lines_.append(([n.ref for n in o.nodes], volt))
    for refs, volt in lines_:
        for a, b in zip(refs, refs[1:]):
            if a in towers and b in towers: towers[a][3].append((b, volt)); towers[b][3].append((a, volt))
    def place(i):
        x, z, tall, near = towers[i]; volt = max(v for _, v in near)
        try: h = float(tall)
        except ValueError: h = 52.0 if volt >= 380000 else 42.0 if volt >= 220000 else 30.0 if volt >= 100000 else 22.0
        dx = dz = 0.0                                  # the arms stand across the middle of both directions
        for j, _ in near[:2]:
            ex, ez = towers[j][0] - x, towers[j][1] - z; n = math.hypot(ex, ez) or 1.0
            if ex * dx + ez * dz < 0: ex, ez = -ex, -ez
            dx += ex / n; dz += ez / n
        return x, z, float(land.at(np.array([[x, z]]))[0]), angle((dx, dz)), round(min(max(h, 14.0), 80.0))
    inside = {i: place(i) for i, t in towers.items() if t[3] and X0 - 200 < t[0] < X0 + W * 2 + 200 and Z0 - 200 < t[1] < Z0 + H * 2 + 200}
    done = set()
    for i, (x, z, y, turn, h) in inside.items():
        m.item("pylon", x, z, turn, h)
        for j, _ in towers[i][3]:
            if j in inside and (j, i) not in done and (i, j) not in done:
                done.add((i, j)); b = inside[j]
                if math.dist((x, z), b[:2]) < 700: m.spread("wires", [round(v, 2) for v in (x, z, y, turn, h, *b)], LineString([(x, z), b[:2]]))
    print("pylons", len(inside), "spans", len(done), flush=True)
    tracks = [LineString(rings_of(e)[0]) for e in m.areas if e["type"] == "way" and e["tags"].get("railway") in ("rail", "tram", "light_rail", "narrow_gauge")]; rail_tree = STRtree(tracks)
    for o in osmium.FileProcessor(extract).with_locations().with_areas(KeyFilter("railway")).with_filter(KeyFilter("railway")):
        t = o.tags
        if t.get("railway") != "platform" or o.is_node() or "highway" in t or t.get("location") == "underground" or t.get("tunnel", "no") != "no" or t.get("covered") == "building": continue
        cutting = t.get("covered") == "no" and t.get("train") == "yes" and t.get("layer", "-1") == "-1" and t.get("level", "-1") == "-1"      # below the streets, but in the open
        deep = [v for k in ("layer", "level") for v in t.get(k, "0").split(";")]
        if any(v.startswith("-") for v in deep) and not cutting or t.get("layer", "0") not in ("0", "1", "-1") or t.get("bridge", "no") != "no": continue
        try:
            if o.is_area():
                outs = [Polygon([xz(n.lat, n.lon) for n in r]) for r in o.outer_rings()]; g = unary_union([p.buffer(0) for p in outs])
            elif o.is_way() and not o.is_closed() and len(o.nodes) > 1: g = LineString([xz(n.lat, n.lon) for n in o.nodes]).buffer(1.5, cap_style="flat")
            else: continue
        except osmium.InvalidLocationError: continue
        try: high = float(t.get("height", ""))
        except ValueError: high = 0.76 if t.get("train") == "yes" else 0.24
        train = t.get("train") == "yes" or high > 0.5
        g = g.difference(unary_union([tracks[i].buffer(1.45) for i in rail_tree.query(g.buffer(3))])).difference(unary_union([m.roads[i][0].buffer(1.6) for i in m.road_tree.query(g.buffer(3)) if m.roads[i][1]["highway"] not in ("steps", "footway")]))
        for p in polys(g.simplify(0.2)):
            if p.area > 8 and p.bounds[2] - p.bounds[0] < 700: stages.append((p, min(max(high, 0.15), 0.96), train))
    for p, high, train in stages:
        base, a, b, long, wide = sides(p); n = max(1, math.ceil(long / 12)); rim = p.exterior.buffer(0.03)
        def level(d):                                  # the ground in the middle of the platform there
            q = p.intersection(LineString([base + a * d - b, base + a * d + b * (wide + 1)])); c = q.centroid if not q.is_empty else p.centroid
            return float(np.median(land.at(np.array([[c.x + ox, c.y + oz] for ox in (-1, 0, 1) for oz in (-1, 0, 1)]))))
        ys = [level(min(max(i * long / n, 1.0), long - 1.0)) + high for i in range(n + 1)]
        for i in range(n):
            s0 = base + a * long * i / n; strip = Polygon([s0 - b, s0 + b * (wide + 1), s0 + b * (wide + 1) + a * long / n, s0 - b + a * long / n])
            for q in polys(p.intersection(strip)):
                ring = np.array(shapely.geometry.polygon.orient(q).exterior.coords); f = np.clip(((ring - s0) @ a) / (long / n), 0, 1); out = []
                for k in range(len(ring) - 1):
                    edge = rim.contains(Point((ring[k] + ring[k + 1]) / 2)); out += [round(float(ring[k][0]), 2), round(float(ring[k][1]), 2), round(float(ys[i] * (1 - f[k]) + ys[i + 1] * f[k]), 2), int(edge)]
                m.spread("stages", out, q)
        if train:
            for k in range(int(long / 32)):
                c = base + a * (k + 0.5) * 32 + b * wide / 2
                if p.contains(Point(c).buffer(1.2)): m.item("halt", *c, angle(a), round(high * 100))
    print("platforms", len(stages), flush=True)


def walls(m, land):
    """Walls that hold back earth or floods: level along the top, with a gap where a way passes."""
    for e in m.areas:
        t = e["tags"]
        if e["type"] != "way" or t.get("barrier") not in ("retaining_wall", "flood_wall") or t.get("layer", "0") != "0" or t.get("tunnel", "no") != "no": continue
        l = LineString(rings_of(e)[0]); n = max(1, math.ceil(l.length / 5))
        if l.length < 1: continue
        at = np.array([l.interpolate(k / n, True).coords[0] for k in range(n + 1)]); d = np.gradient(at, axis=0) if n > 1 else np.repeat(at[1:] - at[:1], 2, 0); d /= np.maximum(np.hypot(*d.T), 1e-6)[:, None]; side = np.stack([-d[:, 1], d[:, 0]], 1) * 2.5
        a, b, c = land.at(at + side), land.at(at - side), land.at(at); high, low = np.maximum(a, b), np.minimum(np.minimum(a, b), c)
        try: tall = min(max(float(t.get("height", "")), 0.4), 5.0)
        except ValueError: tall = 1.0
        top = np.where(high - low > 0.7, high + 0.25, c + tall); top = ndimage.maximum_filter1d(top, 5); top = np.ceil(np.maximum(top, c + 0.3) / 0.25) * 0.25
        gap = unary_union([m.roads[i][0].buffer({"footway": 1.3, "path": 1.4, "cycleway": 1.6, "track": 1.8, "service": 2.5}.get(m.roads[i][1]["highway"], 4.5), cap_style="square") for i in m.road_tree.query(l) if m.roads[i][1].get("bridge", "no") == "no" and m.roads[i][0].distance(l) < 0.3 and m.roads[i][0].intersection(l.buffer(1.5)).length < 8])
        for k in range(n):
            for s in lines(shapely.ops.substring(l, k / n, (k + 1) / n, normalized=True).difference(gap)):
                if s.length > 0.2: m.spread("slabs", [round(float(min(low[k], low[k + 1])) - 0.5, 2), round(float(max(top[k], top[k + 1])), 2), 0.35] + flat(s.coords, 2), s)


# --- water

def is_water(t):
    return (use_of(t) in ("water", "basin", "reservoir") or t.get("natural") == "water" or t.get("waterway") == "riverbank") and t.get("tunnel", "no") == "no" and not str(t.get("layer", "")).startswith("-")


def water(m, land):
    bodies = []
    for e in m.areas:
        t = e["tags"]
        if not is_water(t): continue
        p = shape(e)
        if p is None or p.area < 40: continue
        if t.get("basin") in ("infiltration", "detention", "retention") or t.get("intermittent") == "yes" or t.get("water") == "basin" and p.area < 20000 and photo_green(p):
            for q in polys(p): m.spread("cover", [SCRUB, pack(q)], q)      # dry for most of the year
            continue
        look = 3 if t.get("water") == "wastewater" or t.get("basin") == "aeration" else 2 if t.get("water") in ("harbour", "lock", "canal") else 0 if t.get("water") in ("river", "stream", "oxbow", "fish_pass") or t.get("waterway") == "riverbank" else 1
        bodies.append((look, p))
    tree = STRtree([b[1] for b in bodies])
    parent = list(range(len(bodies)))                  # bodies that touch share a level
    def root(i):
        while parent[i] != i: parent[i] = parent[parent[i]]; i = parent[i]
        return i
    for i, (look, p) in enumerate(bodies):
        if look != 3:
            for j in tree.query(p, "intersects"):
                if bodies[j][0] != 3: parent[root(i)] = root(int(j))
    groups = collections.defaultdict(list)
    for i in range(len(bodies)): groups[root(i)].append(i)
    count = collections.Counter()
    for ids in groups.values():
        whole = unary_union([bodies[i][1] for i in ids]).buffer(0.05); look0 = bodies[ids[0]][0]; core = whole.buffer(-5)
        if core.area < 100: core = whole
        x0, z0, x1, z1 = core.bounds; step = max(2.0, math.sqrt(whole.area) / 100)
        xs, zs = np.meshgrid(np.arange(x0 + step / 2, x1, step), np.arange(z0 + step / 2, z1, step)); p = np.stack([xs.ravel(), zs.ravel()], 1)
        p = p[shapely.contains_xy(core, p[:, 0], p[:, 1])]; h = land.at(p) if len(p) else np.zeros(0); p, h = p[h > 1], h[h > 1]
        if not len(h): continue
        low, high = np.percentile(h, [10, 90])
        if look0 == 3 or high - low < (1.0 if whole.area < 300000 else 0.4): level = round(float(np.percentile(h, 40)), 2)
        elif whole.area > 300000: level = None; corners = True      # a big river falls slowly: one value for each corner of a tile
        else: level = None; corners = False
        count["flat" if level else "corners" if corners else "brook"] += 1
        if look0 == 3: level = treatment(m, whole, level, land)
        for q in polys(whole):
            qx0, qz0, qx1, qz1 = q.bounds; (la1, lo0), (la0, lo1) = aerial.degrees(qx0 - 110, qz0 - 110), aerial.degrees(qx1 + 110, qz1 + 110)
            for r in range(math.floor(la0 / ROW), math.floor(la1 / ROW) + 1):
                for c in range(math.floor(lo0 / COL), math.floor(lo1 / COL) + 1):
                    if (r, c) not in m.outs: continue
                    part = q.intersection(tile_box(r, c, 110.0))
                    if part.is_empty: continue
                    lv = level
                    if level is None and corners:
                        lv = []
                        for a, b in ((1, 0), (1, 1), (0, 0), (0, 1)):      # NW, NE, SW, SE
                            cx, cz = xz((r + a) * ROW, (c + b) * COL); far = (p[:, 0] - cx) ** 2 + (p[:, 1] - cz) ** 2
                            w = np.exp(-far / (2 * 260.0 ** 2)) + 1e-6 / (1 + far); lv.append(round(float((w * h).sum() / w.sum()), 2))
                    look = look0
                    if len(ids) > 1:
                        size = collections.Counter()
                        for i in ids:
                            if bodies[i][1].intersects(part): size[bodies[i][0]] += bodies[i][1].intersection(part).area
                        look = size.most_common(1)[0][0] if size else look0
                    for g in polys(part.simplify(0.15)): m.outs[r, c]["water"].append([look, lv, [round(v, 1) for v in g.bounds], pack(g)])
    print("water", len(bodies), dict(count), flush=True)
    piers(m, bodies, tree); ships(m, bodies)


def photo(x0, z0, x1, z1):
    """Mean colours of 2 m pixels and how coarse the picture is there, from the aerial photo."""
    w, h = (x1 - x0) // 2, (z1 - z0) // 2
    out = np.zeros((h, w, 3), np.float32); grain = np.zeros((h, w), np.float32)
    for i in range(x0 // 1000, (x1 - 1) // 1000 + 1):
        for j in range(z0 // 1000, (z1 - 1) // 1000 + 1):
            if not os.path.exists(aerial.path(i, j)): continue
            a = np.asarray(Image.open(aerial.path(i, j)).convert("RGB"), np.float32).reshape(500, 4, 500, 4, 3)
            xx, zz = i * 1000, j * 1000; ax, az, bx, bz = max(x0, xx), max(z0, zz), min(x1, xx + 1000), min(z1, zz + 1000)
            to = np.s_[(az - z0) // 2:(bz - z0) // 2, (ax - x0) // 2:(bx - x0) // 2]; fr = np.s_[(az - zz) // 2:(bz - zz) // 2, (ax - xx) // 2:(bx - xx) // 2]
            out[to], grain[to] = a.mean((1, 3))[fr], a.mean(-1).std((1, 3))[fr]
    return out, grain


def even(b): return tuple(math.floor(v / 2) * 2 for v in b[:2]) + tuple(math.ceil(v / 2) * 2 for v in b[2:])


def photo_green(p):
    b = even(p.bounds); a, _ = photo(*b); zs, xs = np.mgrid[0:a.shape[0], 0:a.shape[1]]
    a = a[shapely.contains_xy(p.buffer(-2), xs * 2 + b[0] + 1, zs * 2 + b[1] + 1)]
    return len(a) < 5 or bool(((a[:, 1] - (a[:, 0] + a[:, 2]) / 2 > 4) & (a[:, 0] > a[:, 2] - 6) & (a.mean(1) > 60)).mean() > 0.5)


def treatment(m, whole, level, land):
    """Basins of a sewage works: a concrete rim, walls between the lanes of long ones, a bridge that turns on round ones."""
    for q in polys(whole):
        edge = np.array(q.exterior.coords); rim = float(np.median(land.at(edge))) + 0.35; level = round(min(level, rim - 1.0), 2)
        m.spread("slabs", [round(level - 1, 2), round(rim, 2), 0.45] + flat(edge), q)
        base, a, b, long, wide = sides(q); mid = base + a * long / 2 + b * wide / 2
        if long < 1.15 * wide and q.area < 0.86 * long * wide:
            m.item("scraper", q.centroid.x, q.centroid.y, q.area % 3, round(wide / 2)); continue
        n = max(1, round(wide / 7.5))
        for i in range(1, n):
            at = mid + b * (i / n - 0.5) * wide
            for s in lines(LineString([at - a * long / 2, at + a * long / 2]).intersection(q.buffer(-0.3))):
                if s.length > 2: m.spread("slabs", [round(level - 1, 2), round(rim - 0.25, 2), 0.35] + flat(s.coords), s)
        n = max(1, round(long / 38))
        for i in range(1, n):                          # walkways across
            at = mid + a * (i / n - 0.5) * long
            for s in lines(LineString([at - b * wide / 2, at + b * wide / 2]).intersection(q)):
                if s.length > 2: m.spread("slabs", [round(rim - 0.3, 2), round(rim + 0.05, 2), 1.3] + flat(s.coords), s)
    return level


# --- jetties, boats, ships

def piers(m, bodies, tree):
    rng = random.Random(5)
    marinas = unary_union([s.buffer(25) for s in (shape(e) for e in m.areas if e["tags"].get("leisure") == "marina") if s])
    jetties, decks = [], []
    for e in m.areas:
        t = e["tags"]
        if t.get("man_made") != "pier": continue
        r = rings_of(e)[0]
        if r[0] == r[-1] and len(r) > 3:
            p = shape(e)
            if p: decks.append(p); m.spread("decks", pack(p)[0], p)
        else: jetties.append((LineString(r), t))
    parts = [l for l, _ in jetties] + decks; solid = STRtree(parts); boats = []
    def boat(c, d, size, kind):
        g = LineString([c - d * size * 0.5, c + d * size * 0.5]).buffer(size * 0.17, cap_style="flat")
        if not any(bodies[i][1].contains(g.buffer(0.6)) for i in tree.query(g)) or any(parts[i].distance(g) < 0.55 for i in solid.query(g.buffer(1.0))) or any(b.intersects(g) for b in boats[-80:]): return False
        boats.append(g); m.item(kind, *c, angle(d), round(size * 10)); return True
    def berths(at, along, out, wide):
        if rng.random() < 0.16: return
        size = rng.uniform(6.0, 9.5)
        for shift in (0.0, 0.9, -0.9):
            if boat(at + along * shift + out * (size / 2 + wide), -out if rng.random() < 0.7 else out, size, "sailboat" if rng.random() < 0.45 else "motorboat"): return
    for l, t in jetties:
        inside = marinas.intersects(l)
        finger = l.length < 14 and any(parts[i] is not l and parts[i].length > l.length * 1.8 and parts[i].distance(l) < 1.5 for i in solid.query(l.buffer(1.5)))
        m.spread("piers", [0.7 if finger else 1.9] + flat(l.coords), l.buffer(1))
        if finger or not (inside or t.get("mooring") == "yes") or l.length < 9: continue
        at = 3.0
        while at < l.length - 1.5:
            p, q = np.array(l.interpolate(at).coords[0]), np.array(l.interpolate(min(at + 0.5, l.length)).coords[0]); d = (q - p) / (np.hypot(*(q - p)) + 1e-9)
            for s in (-1, 1): berths(p, d, np.array([-d[1], d[0]]) * s, 1.4)
            at += 3.9
    for p in decks:                                    # moorings drawn as areas: boats along both long sides
        base, a, b, long, wide = sides(p)
        if not marinas.intersects(p) or long < 14 or wide > 14: continue
        for k in range(int(long / 3.9)):
            for s in (-1, 1): berths(base + a * (2 + k * 3.9) + b * wide / 2, a, b * s, wide / 2 + 0.8)


def ships(m, bodies):
    rng = random.Random(9); placed = []
    rivers = polys(unary_union([p for look, p in bodies if look == 0 and p.area > 20000])); harbours = [p for look, p in bodies if look == 2 and p.area > 8000]
    marinas = unary_union([s.buffer(20) for s in (shape(e) for e in m.areas if e["tags"].get("leisure") == "marina") if s])
    def hull(c, d, long, wide): return LineString([c - d * long / 2, c + d * long / 2]).buffer(wide / 2, cap_style="flat")
    def bank(p, x, z, reach):
        s = p.exterior.project(Point(x, z)); a, b = (np.array(p.exterior.interpolate(s + k).coords[0]) for k in (-reach, reach)); return (a + b) / 2, (b - a) / (np.hypot(*(b - a)) + 1e-9)
    def moor(p, x, z, long, wide, kind, variant, room):
        c0, d = bank(p, x, z, 8)
        for side in (1, -1):
            c = c0 + np.array([-d[1], d[0]]) * side * (wide / 2 + room); g = hull(c, d, long, wide)
            if p.contains(g) and not marinas.intersects(g) and not len(m.bridge_tree.query(g, "intersects")) and not any(g.distance(o) < 14 for o in placed):
                placed.append(g); m.item(kind, *c, angle(d * rng.choice([1, -1])), variant); return True
        return False
    x, z = xz(51.2262, 6.7735); town = min(rivers, key=lambda p: p.distance(Point(x - 244, z - 73)))
    for dx, dz, long in ((-244, -73, 84), (-276, 124, 46), (-300, 235, 46)):      # the passenger ships at the quay of the old town, measured on the photo
        any(moor(town, x + dx, z + dz, long, 11 if long > 50 else 8, "ship", long, room) for room in (3, 6, 9, 13, 18))
    for h in harbours:
        for k in range(int(h.exterior.length / 140)):
            p = h.exterior.interpolate((k + rng.random()) * 140)
            if rng.random() < 0.6: moor(h, p.x, p.y, 80, 9.5, "barge", rng.randrange(6), 2.0)
    for p in rivers:                                   # and some under way on the Rhine
        if p.area < 800000: continue
        x0, z0, x1, z1 = p.bounds
        for k in range(int(400 * p.area / 1e6)):
            c = np.array([rng.uniform(x0, x1), rng.uniform(z0, z1)]); q = Point(c)
            if p.contains(q) and p.exterior.distance(q) > 95 and all(q.distance(o) > 1500 for o in placed if o.area > 850):
                _, d = bank(p, *c, 60); g = hull(c, d, 96, 11.4)
                if p.contains(g) and not len(m.bridge_tree.query(g, "intersects")): placed.append(g); m.item("barge", *c, angle(d), 6 + rng.randrange(6))
    for e in m.areas:                                  # the car ferry lies at one side, signs stand on both
        t = e["tags"]
        if t.get("route") != "ferry" or e["type"] != "way": continue
        l = LineString(rings_of(e)[0]); print("ferry", t.get("name"), round(l.length))
        if not any(n in t.get("name", "") for n in ("Langst", "Kaiserswerth")): continue
        for k, there in ((0, 60), (-1, l.length - 60)):
            p, q = np.array(l.coords[k]), np.array(l.interpolate(there).coords[0]); d = (q - p) / np.hypot(*(q - p)); r = np.array([-d[1], d[0]])
            m.item("ferrysign", *(p - d * 14 + r * 5.5), angle(-d))
            if k == 0:
                c = p + d * 3
                while not any(w.contains(hull(c + d * 19, d, 38, 11)) for w in rivers) and np.hypot(*(c - p)) < 60: c = c + d
                m.item("ferry", *(c + d * 19), angle(d))


# --- car parks

def parking(m):
    rng = random.Random(3); n = [0, 0, 0]
    for e in m.areas:
        t = e["tags"]
        if t.get("amenity") != "parking" or str(t.get("layer", "")).startswith("-") or t.get("parking", "surface") not in ("surface", "street_side", "lane"): continue
        p = shape(e)
        if p is None or p.area < 20: continue
        full = 0.62 if t.get("access") in ("customers", "yes", None) else 0.45; taken = []
        def row(at, d, out, long, depth, paint, park=False):
            """Cars side by side along d from the point `at`, `depth` deep towards `out`; paint: draw the bays as well."""
            deg = round(math.degrees(math.atan2(d[1], d[0]))) % 180; u = np.array([math.cos(math.radians(deg)), math.sin(math.radians(deg))])
            band = Polygon([at, at + d * long, at + d * long + out * depth, at + out * depth]).intersection(p.buffer(0.2))
            if taken: band = band.difference(unary_union(taken))
            for q in polys(band):
                if q.area < 9: continue
                if paint and not park and t.get("surface") not in LOOSE: m.spread("bays", [deg, pack(q.simplify(0.1))], q)
                taken.append(q); step = 6.0 if park else 2.6; vals = [float(np.dot(c, u)) for c in q.exterior.coords]
                for k in range(math.ceil(min(vals) / step), math.floor(max(vals) / step)):      # the shader draws a line at every multiple of 2.6 m
                    c = at + out * depth / 2; c = c + u * ((k + 0.5) * step - float(np.dot(c, u))); ahead = u if park else out
                    if rng.random() > full: continue
                    car = LineString([c - ahead * 2.05, c + ahead * 2.05]).buffer(0.85, cap_style="flat")
                    if p.buffer(0.3).contains(car) and q.buffer(0.4).contains(car) and m.clear(car, 0.3, 0.2, 0.7): m.item("car", *c, angle(ahead if rng.random() < 0.6 else -ahead), rng.randrange(18)); n[2] += 1
        n[0] += 1; r = rings_of(e)
        # the rows that OsmLand._bays paints: along the longest edge on both sides
        c = np.array(r[0]); d = np.diff(c, axis=0); d = d[np.argmax(np.hypot(*d.T))]; far = np.hypot(*d); d = d / far; o = np.array([d[1], -d[0]])
        x, y = (c - c[0]) @ d, (c - c[0]) @ o; x0, x1, y0, y1 = min(0, x.min()), max(0, x.max()), min(0, y.min()), max(0, y.max()); deep = y1 - y0
        if len(r) == 1 and far >= 10 and deep >= 10 and x1 - x0 <= 150:
            n[1] += 1; start = c[0] + d * x0
            row(start + o * (y0 + 0.6), d, o, x1 - x0, 4.2, False)
            if deep >= 15: row(start + o * (y1 - 0.6), d, -o, x1 - x0, 4.2, False)
            more = int((deep - 9.6 - 6) // 14.4)         # double rows fill the middle of a deep one
            aisle = (deep - 9.6 - more * 8.4) / (more + 1)
            for k in range(more):
                mid = start + o * (y0 + 4.8 + (k + 1) * aisle + (k + 0.5) * 8.4)
                row(mid, d, o, x1 - x0, 4.2, True); row(mid, d, -o, x1 - x0, 4.2, True)
            continue
        base, a, b, long, wide = sides(p)
        if wide < 4.3: row(base, a, b, long, wide, True, True)
        elif wide < 11: row(base + b * max(0.1, (wide - 5.0) * 0.1), a, b, long, min(4.6, wide - 0.2), True)
        elif wide < 15: row(base + b * 0.6, a, b, long, 4.4, True)
        else:
            k = int(wide // 15); each = wide / k
            for i in range(k): row(base + b * (i * each + 0.1), a, b, long, 4.3, True); row(base + b * ((i + 1) * each - 0.1), a, -b, long, 4.3, True)
    print("car parks", n, flush=True)


# --- sports grounds, gardens, camps, yards

def sport(m):
    fences = [(LineString(rings_of(e)[0]), e["id"]) for e in m.areas if e["tags"].get("barrier") == "fence" and e["type"] == "way"]; fence_tree = STRtree([f[0] for f in fences])
    def draw(c, a, b, what, wide=0.12):
        for l in what: g = LineString([c + a * x + b * y for x, y in l]); m.spread("strokes", [wide] + flat(g.coords, 2), g.buffer(0.5))
    rect = lambda x0, y0, x1, y1: [(x0, y0), (x1, y0), (x1, y1), (x0, y1), (x0, y0)]
    for e in m.areas:
        t = e["tags"]
        if t.get("leisure") != "pitch": continue
        p = shape(e)
        if p is None or p.area < 0.8 * p.minimum_rotated_rectangle.area: continue
        base, a, b, long, wide = sides(p); mid = base + a * long / 2 + b * wide / 2; kind = t.get("sport", "").split(";")[0]
        if kind in ("tennis", "multi", "basketball", "beachvolleyball", "field_hockey"):      # high wire fences around these
            for i in fence_tree.query(p.buffer(6), "intersects"):
                if fences[i][0].intersection(p.buffer(6)).length > 0.35 * fences[i][0].length: m.spread("cages", fences[i][1], fences[i][0])
        if kind == "tennis" and wide > 10.5:           # one mapped area may hold several courts side by side
            across = long > 46; row, play = (a, b) if across else (b, a); space, deep = (long, wide) if across else (wide, long)
            n = max(1, round(space / 17.5)); step = space / n; size = min(1.0, deep / 25.0, step / 11.6)
            for i in range(n):
                c = mid + row * (i + 0.5 - n / 2) * step; h, w, s = 11.885 * size, 5.485 * size, 4.115 * size; v = 6.4 * size
                draw(c, play, row, [rect(-h, -w, h, w), [(-h, -s), (h, -s)], [(-h, s), (h, s)], [(-v, -s), (-v, s)], [(v, -s), (v, s)], [(-v, 0), (v, 0)]], 0.09)
                m.item("net", *c, angle(play), round(w * 10 + 9))
        elif kind in ("soccer", "field_hockey", "hockey", "multi", "handball") and long > 38 and wide > 20:
            h, w, f = long / 2 - 1.5, wide / 2 - 1.5, min(1.0, long / 100); r = 9.15 * f; y = min(20.1 * f, w - 1)
            draw(mid, a, b, [rect(-h, -w, h, w), [(0, -w), (0, w)], [(r * math.cos(k * math.pi / 12), r * math.sin(k * math.pi / 12)) for k in range(25)]]
                 + [[(s * h, -y), (s * (h - 16.5 * f), -y), (s * (h - 16.5 * f), y), (s * h, y)] for s in (-1, 1)])
            for s in (-1, 1): m.item("goal", *(mid + a * s * h), angle(-a * s), 73 if long > 70 else 50)


def wide_of(t):
    """From the middle of a way to where a garden may begin."""
    c = [int(v) for v in t.get("cs", "").split(",") if v.isdigit()]
    return max(1.9, c[0] / 20 + max(c[5] + c[7], c[6] + c[8]) / 10 + 0.3) if len(c) > 8 else 1.9


def gardens(m):
    rng = random.Random(11); n = 0; wide, deep = 13.0, 21.0
    for e in m.areas:
        if use_of(e["tags"]) != "allotments": continue
        p = shape(e)
        if p is None or p.area < 500: continue
        near = m.road_tree.query(p.buffer(9), "intersects"); ways = [m.roads[i][0] for i in near]
        free = p.buffer(-1.0).difference(unary_union([m.built[i].buffer(0.7) for i in m.built_tree.query(p, "intersects")] + [w.buffer(wide_of(m.roads[i][1])) for i, w in zip(near, ways)]))
        steps = [d for w in ways for d in np.diff(np.array(w.coords), axis=0)]; d = max(steps, key=lambda v: np.hypot(*v), default=np.zeros(2))
        if np.hypot(*d) < 15: d = sides(p)[1]
        turn, mid = math.degrees(math.atan2(d[1], d[0])), p.centroid; f = affinity.rotate(free, -turn, mid); shapely.prepare(f); x0, z0, x1, z1 = f.bounds
        back = lambda g: affinity.rotate(g, turn, mid)
        cuts = [LineString([(x0 + i * wide, z0), (x0 + i * wide, z1)]) for i in range(1, math.ceil((x1 - x0) / wide))] + [LineString([(x0, z0 + j * deep), (x1, z0 + j * deep)]) for j in range(1, math.ceil((z1 - z0) / deep))]
        for cut in cuts:                               # hedges between the plots
            for s in lines(f.intersection(cut)):
                for k in range(math.ceil(s.length / 12)):
                    if s.length - k * 12 < 1.5: continue
                    q = back(LineString([s.interpolate(k * 12), s.interpolate(min(s.length, k * 12 + 12))])); m.spread("hedges", [rng.choice([0.9, 1.1, 1.3])] + flat(q.coords), q)
        for i in range(math.ceil((x1 - x0) / wide)):
            for j in range(math.ceil((z1 - z0) / deep)):
                cx, cz = x0 + i * wide, z0 + j * deep; n += 1
                for k in range(rng.randint(1, 3)):
                    w, l = rng.uniform(1.6, 3.4), rng.uniform(4, 8); bx, bz = cx + rng.uniform(1, wide - 1 - w), cz + rng.uniform(1.5, deep - 1.5 - l); g = box(bx, bz, bx + w, bz + l)
                    if f.contains(g): q = back(g); m.spread("cover", [rng.choice([SOIL, SOIL, BED]), pack(q)], q)
                for k in range(rng.randint(2, 4)):
                    g = Point(cx + rng.uniform(1.3, wide - 1.3), cz + rng.uniform(1.3, deep - 1.3))
                    if f.contains(g.buffer(1.0)): q = back(g); m.item(rng.choice(["fruit", "bush", "bush"]), q.x, q.y, rng.uniform(0, 6), rng.randrange(100))
    print("allotment plots", n, flush=True)


def camps(m):
    rng = random.Random(13)
    for e in m.areas:
        if e["tags"].get("tourism") not in ("camp_site", "caravan_site"): continue
        p = shape(e)
        if p is None: continue
        base, a, b, long, wide = sides(p)
        for i in range(int(long / 8)):
            for j in range(int(wide / 9.5)):
                c = base + a * (i + 0.5 + rng.uniform(-.1, .1)) * 8 + b * (j + 0.5 + rng.uniform(-.1, .1)) * 9.5; kind = rng.choices(["caravan", "tent", "car", ""], [0.5, 0.12, 0.12, 0.26])[0]
                if kind and p.contains(Point(c).buffer(3)) and m.clear(Point(c).buffer(2.4), 0.8, 0.8, 0.8): m.item(kind, *c, angle(b) + rng.uniform(-.12, .12) + (math.pi if rng.random() < .3 else 0), rng.randrange(18))


def harbour(m):
    rng = random.Random(17)
    for e in m.areas:
        t = e["tags"]; r = np.array(rings_of(e)[0])
        if t.get("man_made") == "crane": m.item("crane", *r.mean(0), angle(r[1] - r[0]), rng.randrange(4))
        if t.get("aeroway") == "parking_position" and e["type"] == "way" and rng.random() < 0.6:
            d = r[-1] - r[-2]; m.item("plane", *(r[-1] - d / np.hypot(*d) * 14), angle(d), rng.randrange(6))
        if t.get("man_made") == "groyne" and e["type"] == "way":
            l = LineString(r)
            for k in range(int(l.length / 1.3)):
                q = l.interpolate(k * 1.3)
                for s in (-1, 0, 1): m.item("rock", q.x + s * 1.2 + rng.uniform(-.5, .5), q.y + rng.uniform(-1, 1), rng.uniform(0, 6), rng.randrange(5, 12))
        if t.get("man_made") == "container_terminal" and shape(e): stacks(m, shape(e), rng, "container", 0.6)
    x, z = xz(51.2268, 6.7706); m.item("ship", x - 46, z - 10, 3.03, 84)      # the landing stage of the old town, seen on the photo


def stacks(m, p, rng, kind, full):
    base, a, b, long, wide = sides(p)
    side, ahead = (12.6, 2.7) if kind == "container" else (22.0, 3.6)      # rows, and places side by side in a row
    for i in range(int(wide / side)):
        for j in range(int(long / ahead)):
            if j % 14 > 10: continue
            c = base + b * (i + 0.5) * side + a * (j + 0.5) * ahead; g = LineString([c - b * 6.6, c + b * 6.6]).buffer(1.4, cap_style="flat")
            if rng.random() < full and p.contains(g) and m.clear(g, 3.0, 1.4, 1.5): m.item(kind, *c, angle(b), rng.randrange(12))


# --- the photo

def vector(mask, x0, z0, least, soft=1.4, gap=40):
    """Outlines of the blobs in a mask of 2 m pixels."""
    lab, n = ndimage.label(mask); out = []
    if n: sizes = ndimage.sum_labels(mask, lab, range(1, n + 1))
    for i, w in enumerate(ndimage.find_objects(lab)):
        if sizes[i] * 4 < least: continue
        s = np.pad(lab[w] == i + 1, ((0, 0), (1, 1))).astype(np.int8); runs = np.argwhere(np.diff(s, axis=1) != 0).reshape(-1, 2, 2); zz, xx = w[0].start * 2 + z0, w[1].start * 2 + x0
        g = shapely.union_all(shapely.box(runs[:, 0, 1] * 2.0 + xx, runs[:, 0, 0] * 2.0 + zz - 0.01, runs[:, 1, 1] * 2.0 + xx, runs[:, 0, 0] * 2.0 + zz + 2.01))
        g = g.simplify(1.5).buffer(soft).buffer(-soft).simplify(0.6)
        out += [Polygon(q.exterior, [h for h in q.interiors if Polygon(h).area > gap]) for q in polys(g) if q.area > least * 0.6]
    return out


def _cover(job):
    key, x0, z0, x1, z1, zone, solid, dense, shore = job
    rgb, grain = photo(x0, z0, x1, z1); opened = lambda a, n=1: ndimage.binary_opening(a, iterations=n)
    R, G, B = (ndimage.uniform_filter(rgb[..., i], 3) for i in range(3)); l = (R + G + B) / 3; g = G - (R + B) / 2; warm = R - B; grain = ndimage.uniform_filter(grain, 5)
    lawn, dark = (g > 5) & (l > 70), l <= 72; bright = ~lawn & ~dark; free = ~solid; out = []
    # town: bright and not green is paved; what lies in the shade is like its surroundings
    yes, no = (ndimage.uniform_filter((a & free).astype(np.float32), 9) for a in (bright, lawn)); town = (zone == 1) & ((dense > 0.16) | bright & (dense > 0.05))      # squares and quays lie at the edge of the houses
    paved = np.where(dark, np.where(yes + no > 0.06, yes > no * 0.55, dense > 0.42), bright & (yes > no * 0.7) | (yes > no * 2.5))
    paved = opened((ndimage.binary_closing(paved | solid, iterations=2) | paved | solid) & town); lab, n = ndimage.label(paved)
    if n: paved &= (ndimage.sum_labels(paved & free, lab, range(n + 1)) * 4 > 90)[lab]       # only where some open ground is left between the houses
    out += [(PAVED, p) for p in vector(paved, x0, z0, 60, 1.4, 130)]
    works = (zone == 2) & ~solid
    trees = opened((g > 1.5) & (grain > 8.5) & (l < 100) & works, 2); grass = opened(lawn & works | trees); sand = opened((l > 125) & (warm > 14) & works, 2)
    out += [(LAWN, p) for p in vector(grass, x0, z0, 80)] + [(GRAVEL, p) for p in vector(sand, x0, z0, 250)] + [(SCRUB, p) for p in vector(ndimage.binary_dilation(trees), x0, z0, 160)]
    beach = opened(shore & (l > 118) & (g < 7) & (warm > -6) & free); out += [(BEACH, p) for p in vector(ndimage.binary_dilation(beach), x0, z0, 60)]
    out += [(BEIGE, p) for p in vector(opened((zone == 4) & (l > 118) & (g < 5) & ~shore), x0, z0, 90)]
    tile = tile_box(*key, 1.0); yards = vector(opened(works & bright & ~grass & ~sand, 4), x0, z0, 1500)
    return key, [[c, pack(q)] for c, p in out for q in polys(p.intersection(tile)) if q.area > 12], [shapely.to_wkb(p.intersection(tile)) for p in yards]


def cover(m, land):
    zone, solid, roof = (Image.new("L", (W, H)) for _ in range(3)); dz, ds, dr = (ImageDraw.Draw(i) for i in (zone, solid, roof)); order = []
    for e in m.all:
        t = e["tags"]
        if e["type"] == "node": continue
        rs = [[pix(p) for p in r] for r in rings_of(e)]
        if "building" in t:
            if len(rs[0]) > 3: ds.polygon(rs[0], fill=1); dr.polygon(rs[0], fill=1)
            continue
        if "highway" in t and t.get("area") != "yes":
            if e["type"] == "way" and t.get("tunnel", "no") == "no": ds.line(rs[0], fill=1, width={"footway": 1, "path": 1, "steps": 1, "cycleway": 2, "track": 2, "service": 2}.get(t["highway"], 5))
            continue
        use = use_of(t)
        if len(rs[0]) < 4: continue
        if use in SOFT or t.get("amenity") == "parking": order.append((3 if use not in ("park", "farmland") else 2, 3, e["id"], rs))
        elif use in WORKS: order.append((1, 2, e["id"], rs))
        elif use in TOWN or t.get("place") == "square": order.append((1, 1, e["id"], rs))
        elif t.get("aeroway") == "aerodrome": order.append((0, 5, e["id"], rs))
    zone.paste(1, (0, 0, W, H))
    for _, z, _, rs in sorted(order, key=lambda o: o[:3]):
        if len(rs) == 1: dz.polygon(rs[0], fill=z); continue
        x0, z0 = (max(0, math.floor(min(p[i] for r in rs for p in r))) for i in (0, 1)); x1, z1 = (min(n, math.ceil(max(p[i] for r in rs for p in r)) + 1) for i, n in ((0, W), (1, H)))
        if x1 <= x0 or z1 <= z0: continue
        mask = np.zeros((z1 - z0, x1 - x0), bool)
        for r in rs: one = Image.new("1", mask.shape[::-1]); ImageDraw.Draw(one).polygon([(p[0] - x0, p[1] - z0) for p in r], fill=1); mask ^= np.asarray(one)
        zone.paste(z, (x0, z0), Image.fromarray(mask))
    zone = np.array(zone); aero = zone == 5; zone[aero] = 1
    # the meadows by the Rhine at Oberkassel, where the ways are wide and of light gravel
    a, b = pix(xz(51.2375, 6.7600)), pix(xz(51.2215, 6.7700)); w = np.s_[int(a[1]):int(b[1]), int(a[0]):int(b[0])]; zone[w] = np.where(zone[w] == 3, 4, zone[w])
    rhine = Image.new("L", (W, H)); d = ImageDraw.Draw(rhine)
    for o in m.outs.values():
        for look, _, _, rings in o["water"]:
            if look != 0 or Polygon(np.reshape(rings[0], (-1, 2))).area < 9000: continue
            for i, r in enumerate(rings): d.polygon([pix(r[k:k + 2]) for k in range(0, len(r), 2)], fill=int(i == 0))
    rhine = np.asarray(rhine) > 0; solid = np.asarray(solid) > 0
    far, (iz, ix) = ndimage.distance_transform_edt(~rhine[::2, ::2], return_indices=True); near = far * 4 < 110; jz, jx = np.nonzero(near)
    spot = lambda z, x: np.stack([X0 + (x + 0.5) * 4.0, Z0 + (z + 0.5) * 4.0], 1)
    near[jz, jx] = land.at(spot(jz, jx)) < land.at(spot(iz[jz, jx], ix[jz, jx])) + 4.5      # what lies higher is a promenade
    near = near.repeat(2, 0).repeat(2, 1) & ~rhine & (zone != 2)
    dense = ndimage.gaussian_filter(np.asarray(roof)[::2, ::2].astype(np.float32), 16).repeat(2, 0).repeat(2, 1); dense[aero] = 1.0; near &= dense < 0.12
    for e in m.areas:                                  # wood and wire in the country, bars in town
        if e["type"] == "way" and e["tags"].get("barrier") == "fence":
            q = LineString(rings_of(e)[0]); c = q.interpolate(0.5, True); i, j = (int(v) for v in pix((c.x, c.y)))
            if 0 <= i < W and 0 <= j < H and zone[j, i] in (3, 4) and dense[j, i] < 0.06: m.spread("rural", e["id"], q)
    jobs = []
    for key in m.keys:
        x0, z0, x1, z1 = even(tile_box(*key, 6.0).bounds); w = np.s_[(z0 - Z0) // 2:(z1 - Z0) // 2, (x0 - X0) // 2:(x1 - X0) // 2]
        if x0 < X0 or z0 < Z0 or x1 > X0 + W * 2 or z1 > Z0 + H * 2: continue
        jobs.append((key, x0, z0, x1, z1) + tuple(a[w].copy() for a in (zone, solid, dense, near)))
    print("rasters", len(jobs), flush=True); yards = {}
    with multiprocessing.Pool(8) as pool:
        for key, res, yard in pool.imap_unordered(_cover, jobs, 4): m.outs[key]["cover"] += res; yards[key] = yard
    for key in m.keys:                                 # trailers and containers wait in large yards
        rng = random.Random(str(key))
        for y in yards.get(key, []):
            for p in polys(shapely.from_wkb(y).buffer(-5)):
                if p.area > 900 and rng.random() < 0.45: stacks(m, p, rng, "trailer" if rng.random() < 0.7 else "container", 0.33)


if __name__ == "__main__": main(*sys.argv[1:4])
