"""Where life goes on: café terraces, market stalls, kiosks, scooters, herds and flocks. Writes city/map/life.json, which can be made again at any time.

  pip install numpy shapely
  python tools/build_life.py city/map

Reads only the finished map (the tiles, streets.bin, furniture.bin, trees.bin) and changes none of it. Cafés, shops, squares, meadows, riding
stables, churches and water are mapped; which of them has a terrace, where a scooter is left and where a flock grazes is invented.
  things  [kind, x, z, turn, variant]        kinds as in scripts/furniture.gd; scripts/things.gd adds them to furniture.bin
  herds   [animal, x, z, radius, how many, level of the water]      see scripts/animals.gd; the level only for those that swim
  busy    {"cell x,cell z": 1 ... 9}         how many shops and cafés are around, cells of 64 m
  churches [x, z]"""
import collections, glob, gzip, json, math, random, struct, sys
import numpy as np
import shapely
from shapely.geometry import LineString, Point, Polygon

LAT0, LON0, R = 51.24, 6.75, 6371000.0
KX, KZ = math.radians(1) * R * math.cos(math.radians(LAT0)), math.radians(1) * R
CELL = 64
CUT = 0.75                           # as Roam.CUT: the ridden line leaves the middle of a street by this much
SPOTS = {"parakeet": [(51.2262, 6.7786), (51.2228, 6.7781), (51.2292, 6.7795), (51.2318, 6.7776)]}      # Königsallee and Hofgarten, where they roost
rng = random.Random(41)


def flat(lat, lon): return (lon - LON0) * KX, -(lat - LAT0) * KZ
def turn_of(v): return math.atan2(v[0], v[1])


def read_streets(path):
    b = open(path, "rb").read(); n = struct.unpack("<I", b[4:8])[0]; h = json.loads(b[8:8 + n]); at, out = 8 + n, {}
    for name, kind, size in h["arrays"]: out[name] = np.frombuffer(b[at:at + size], "<" + kind); at += size
    return out


def shape(e):
    rs = [[flat(g[i], g[i + 1]) for i in range(0, len(g), 2)] for g in e.get("rings") or [e["geometry"]]]
    rs = [r for r in rs if len(r) > 3 and math.dist(r[0], r[-1]) < 1.0]
    if not rs: return None
    p = Polygon(rs[0]).buffer(0)
    for r in rs[1:]: p = p.symmetric_difference(Polygon(r).buffer(0))
    return p if p.area > 1.0 else None


class Map:
    def __init__(self, folder):
        s = self.s = read_streets(folder + "/streets.bin"); P = s["nodes"].reshape(-1, 3)[:, [0, 2]].astype(float)
        w = s["sway"]; keep = np.flatnonzero((s["flags"][w] & 4 == 0) & (s["kind"][w] < 23))
        self.A, self.B, self.W, self.ride = P[s["sa"][keep]], P[s["sb"][keep]], w[keep], s["sride"][keep] == 1
        self.kind = s["kind"][self.W]; self.half = np.where(~self.ride & (self.kind >= 15) & (self.kind < 20), .1, np.maximum(s["width"][self.W] / 20, np.where(self.ride, 1.25, .75)))      # a mapped pavement is no lane
        d = self.B - self.A; self.L = np.maximum(np.hypot(*d.T), .01); self.U = d / self.L[:, None]
        self.lines = shapely.linestrings(np.stack([self.A, self.B], 1)); self.tree = shapely.STRtree(self.lines)
        self.els = {}
        for f in glob.glob(folder + "/*_*.json.gz"):
            for e in json.load(gzip.open(f))["elements"]: self.els[e["type"], e["id"]] = e
        self.homes = [p for e in self.els.values() if "building" in e["tags"] and e["type"] != "node" and (p := shape(e)) is not None]
        self.htree = shapely.STRtree(self.homes); self.walls = shapely.boundary(np.array(self.homes, dtype=object))
        b = open(folder + "/furniture.bin", "rb").read(); n = struct.unpack("<I", b[4:8])[0]
        self.old = np.frombuffer(b[8:8 + n * 12], "<f4").reshape(-1, 3)[:, :2].astype(float)
        b = open(folder + "/trees.bin", "rb").read(); n = struct.unpack("<I", b[4:8])[0]
        self.trees = np.frombuffer(b[8:8 + n * 16], "<f4").reshape(-1, 4)[:, :2].astype(float)
        self.taken = shapely.STRtree(shapely.points(np.concatenate([self.old, self.trees])))
        self.grid = collections.defaultdict(list); self.things = []; self.lost = collections.Counter()

    def room(self, p, reach=8.0, but=()):
        """Metres from a point to the edge of the nearest way."""
        best = reach
        for i in self.tree.query(Point(p).buffer(reach + 5), "intersects"):
            if i in but: continue
            best = min(best, self.lines[i].distance(Point(p)) - (self.half[i] if self.kind[i] < 20 else 1.7))
        return best

    def free(self, p, r, spread=.25):
        q = Point(p)
        if self.room(p) < r + CUT or len(self.htree.query(q.buffer(r * .85), "intersects")): return False
        if len(self.taken.query(q, "dwithin", distance=r + .35)): return False
        c = (int(p[0] // 8), int(p[1] // 8))
        return all(math.dist(p, x[0]) > r + x[1] + spread for a in (-1, 0, 1) for b in (-1, 0, 1) for x in self.grid[c[0] + a, c[1] + b])

    def put(self, kind, p, turn, r, variant=None, spread=.25):
        if not self.free(p, r, spread): self.lost[kind] += 1; return False
        self.grid[int(p[0] // 8), int(p[1] // 8)].append((p, r))
        self.things.append([kind, round(p[0], 2), round(p[1], 2), round(turn, 3), rng.randrange(8) if variant is None else variant]); return True

    def front(self, p):
        """The street before a shop: [segment, foot on it, way out to the house, metres to the wall, metres to the kerb]."""
        q = Point(p); near = [h for h in self.htree.query(q.buffer(8), "intersects")]
        if not near: return None
        h = min(near, key=lambda k: self.homes[k].distance(q)); best = None
        for i in self.tree.query(self.homes[h].centroid.buffer(45).union(q.buffer(26)), "intersects"):
            if not (2 <= self.kind[i] <= 7 or self.kind[i] == 14): continue
            t = min(max((np.array(p) - self.A[i]) @ self.U[i], .5), self.L[i] - .5) if self.L[i] > 1 else self.L[i] / 2
            f = self.A[i] + self.U[i] * t; away = np.array(p) - f; n = np.array((-self.U[i][1], self.U[i][0])); side = 1 if away @ n >= 0 else -1
            off = abs(away @ n); d = math.hypot(*away)
            if d > 30 or off < 1 or d > off * 1.4 + 2: continue
            if best is None or d < best[0]: best = (d, i, f, n * side, side)
        if best is None: return None
        _, i, f, out, side = best; wall = self.wall(f, out)
        if wall is None: return None
        w = self.W[i]; s = self.s
        return i, f, out, wall, self.half[i] + (s["park_r"] if side > 0 else s["park_l"])[w] / 10, (s["walk_r"] if side > 0 else s["walk_l"])[w] / 10

    def wall(self, f, out, far=26.0):
        ray = LineString([f, f + out * far]); best = None
        for h in self.htree.query(ray, "intersects"):
            x = ray.intersection(self.walls[h])
            if not x.is_empty: best = min(best or far, Point(f).distance(x))
        return best


def shops(m):
    cafes, kiosks, greens, busy = [], [], [], collections.Counter()
    for (typ, _), e in m.els.items():
        t = e["tags"]; a, s = t.get("amenity"), t.get("shop")
        if not s and a not in ("cafe", "restaurant", "bar", "pub", "ice_cream", "biergarten", "fast_food", "bank", "pharmacy", "marketplace"): continue
        if typ == "node": p = flat(e["lat"], e["lon"])
        else:
            g = shape(e)
            if g is None: continue
            p = g.representative_point().coords[0]
        busy[int(p[0] // CELL), int(p[1] // CELL)] += 1.5 if a in ("cafe", "restaurant", "bar", "pub", "ice_cream") else 1
        if a in ("cafe", "restaurant", "bar", "pub", "ice_cream", "biergarten") or a == "fast_food" and rng.random() < .35 or s == "bakery" and rng.random() < .5: cafes.append((p, a or "bakery", e))
        if s == "kiosk": kiosks.append(p)
        if s in ("florist", "greengrocer"): greens.append((p, s))
    smooth = collections.Counter()
    for (x, z), v in busy.items():
        for a in (-1, 0, 1):
            for b in (-1, 0, 1): smooth[x + a, z + b] += v * (.5 if a == b == 0 else .22 if a == 0 or b == 0 else .11)
    return cafes, kiosks, greens, {k: min(round(v), 9) for k, v in smooth.items() if v >= .8}


def terraces(m, cafes, busy):
    rng.shuffle(cafes); done = 0
    for p, what, e in cafes:
        f = m.front(p)
        if f is None: continue
        i, foot, out, wall, kerb, walk = f; strip = wall - kerb; u = np.array((-out[1], out[0])); street = m.kind[i] != 14
        if strip < 2.3 or strip > 16 or walk < 2.2 and street: continue
        lively = busy.get((int(p[0] // CELL), int(p[1] // CELL)), 0); inn = what in ("pub", "bar") and lively >= 4
        look = rng.randrange(8); n = 0; at = np.array(p) - out * ((np.array(p) - foot) @ out)      # beside the wall, level with the door
        if strip >= 3.6: rows, kind, r, step = ([wall - 1.35] if strip < 6.6 else [wall - 1.35, wall - 3.9]), "cafe_parasol", 1.15, 2.7
        else: rows, kind, r, step = [wall - .72], "cafe_table", .62, 1.9
        many = min(2 + lively // 3 + rng.randrange(2), 5)
        for deep in rows:
            for k in range(many):
                a = (1.5 + (k // 2) * step) * (1 if k % 2 == 0 else -1)
                q = at + u * a; mine = m.wall(q, out)
                if mine is None or abs(mine - wall) > .8: continue
                if inn and k % 2: n += m.put("bar_table", tuple(q + out * deep), rng.random() * 6.28, .5, look)
                else: n += m.put(kind, tuple(q + out * deep), turn_of(-out) + rng.uniform(-.12, .12), r, look, .1)
        if not n: continue
        done += 1
        if strip > 3.0: m.put("menu_board", tuple(at + u * rng.choice((-.7, .7)) + out * (rows[-1] - 1.0)), turn_of(-out) + rng.uniform(-.5, .5), .35, look)
        if strip > 4.2 and rng.random() < .6:
            for s in (-1, 1): m.put("planter", tuple(at + u * s * (1.6 + (many + 1) // 2 * step) + out * rows[0]), turn_of(-out), .45, look)
    return done


def by_the_wall(m, p, kind, r, deep, chance=1.0, sideways=(1.4, -1.4, 2.4, -2.4)):
    if rng.random() > chance: return False
    f = m.front(p)
    if f is None: return False
    i, foot, out, wall, kerb, walk = f
    if wall - kerb < deep + 1.2 or wall > 24: return False
    u = np.array((-out[1], out[0])); at = np.array(p) - out * ((np.array(p) - foot) @ out)
    for a in sideways:
        q = at + u * a; w = m.wall(q, out)
        if w is not None and abs(w - wall) < .6 and m.put(kind, tuple(q + out * (w - deep / 2 - .12)), turn_of(-out), r): return True
    return False


def markets(m):
    """Two rows of stalls back to back on every market square that has the room."""
    n = 0; seen = []
    areas = [g for e in m.els.values() if (e["tags"].get("amenity") == "marketplace" or e["tags"].get("place") == "square" and e["tags"].get("landuse") != "grass") and e["type"] != "node" and (g := shape(e)) is not None and 500 < g.area < 14000]
    nodes = [flat(e["lat"], e["lon"]) for e in m.els.values() if e["tags"].get("amenity") == "marketplace" and e["type"] == "node"]
    for e in m.els.values():
        t = e["tags"]
        if e["type"] != "node" and t.get("highway") == "pedestrian" and nodes:
            g = shape(e)
            if g is not None and g.area > 400 and any(g.distance(Point(p)) < 15 for p in nodes): areas.append(g)
    for g in areas:
        named = any(g.distance(Point(p)) < 20 for p in nodes) or any(e["tags"].get("amenity") == "marketplace" and e["type"] != "node" and (q := shape(e)) is not None and q.intersects(g) for e in m.els.values() if e["tags"].get("amenity") == "marketplace")
        if not named or any(g.centroid.distance(q) < 60 for q in seen): continue
        seen.append(g.centroid); box = g.minimum_rotated_rectangle; c = np.array(box.exterior.coords); a, b = c[1] - c[0], c[2] - c[1]
        u = a if math.hypot(*a) > math.hypot(*b) else b; long = math.hypot(*u); u = u / long; v = np.array((-u[1], u[0])); mid = np.array(g.centroid.coords[0]); put = 0
        for row in range(-5, 6):
            for k in range(-12, 13):
                if put >= 16: break
                q = mid + u * k * 4.2 + v * (row * 7.0 + 1.6)
                for s in (0, 1):
                    x = q + v * s * 2.6
                    if g.contains(Point(x).buffer(1.5)) and rng.random() < .85: put += m.put("market_stall", tuple(x), turn_of(-v if s == 0 else v), 1.45, None, -.35)
        n += put
    return n


def left_about(m, busy):
    """Scooters and bicycles on pavements, more where much goes on."""
    cells = [(k, v) for k, v in busy.items() if v >= 2]; segs = collections.defaultdict(list)
    for i in np.flatnonzero((m.kind >= 3) & (m.kind <= 7) | (m.kind == 14)): segs[tuple((((m.A[i] + m.B[i]) / 2) // CELL).astype(int))].append(i)
    for (c, v) in cells:
        for kind, chance in (("scooter", .16 + .05 * v), ("bicycle", .25 + .09 * v), ("bicycle", .09 * v)):
            if not segs[c] or rng.random() > chance: continue
            i = rng.choice(segs[c]); side = rng.choice((-1, 1)); w = m.W[i]
            if m.L[i] < 5: continue
            u = m.U[i]; out = np.array((-u[1], u[0])) * side; f = m.A[i] + u * rng.uniform(1, m.L[i] - 1)
            kerb = m.half[i] + (m.s["park_r"] if side > 0 else m.s["park_l"])[w] / 10; walk = (m.s["walk_r"] if side > 0 else m.s["walk_l"])[w] / 10
            wall = m.wall(f, out, 14)
            if kind == "scooter":
                if walk < 1.8 and m.kind[i] != 14: continue
                m.put(kind, tuple(f + out * (kerb + CUT + .55)), turn_of(u) + rng.uniform(-.7, .7), .5, rng.randrange(8))
                if v >= 5: m.put(kind, tuple(f + u * .9 + out * (kerb + CUT + .6)), turn_of(u) + rng.uniform(-.5, .5), .4, rng.randrange(6), .0)
            elif wall and wall - kerb > 2.0:                     # leans at the wall
                m.put(kind, tuple(f + out * (wall - .34)), turn_of(u) if rng.random() < .5 else turn_of(-u), .33, rng.randrange(8))


def herds(m, folder, busy):
    out = []; land = collections.defaultdict(list); wood = []; stables = []; parks = []; squares = []
    for (typ, _), e in m.els.items():
        t = e["tags"]
        if t.get("sport") == "equestrian" or t.get("leisure") == "horse_riding" or t.get("amenity") == "stables":
            g = Point(flat(e["lat"], e["lon"])) if typ == "node" else shape(e)
            if g is not None: stables.append(g.centroid)
        if typ == "node": continue
        use = t.get("landuse", t.get("natural", t.get("leisure", "")))
        if use in ("meadow", "grassland", "grass", "park", "forest", "wood", "scrub", "farmland", "village_green", "recreation_ground") or t.get("place") == "square" or t.get("highway") == "pedestrian":
            g = shape(e)
            if g is None: continue
            if use in ("forest", "wood", "scrub"): wood.append(g)
            elif use == "park": parks.append(g); land["park"].append(g)
            elif use in ("meadow", "grassland", "grass", "village_green"): land[{"grassland": "meadow", "village_green": "grass"}.get(use, use)].append(g)
            if t.get("place") == "square" or t.get("highway") == "pedestrian": squares.append(g)
    waters = []
    for f in sorted(glob.glob(folder + "/*_*.ground.gz")):
        for look, level, box, rings in json.load(gzip.open(f)).get("water", []):
            if level is None or look == 3: continue
            g = Polygon(list(zip(rings[0][::2], rings[0][1::2]))).buffer(0)
            for r in rings[1:]: g = g.difference(Polygon(list(zip(r[::2], r[1::2]))).buffer(0))
            if g.area > 60: waters.append((look, level, box, g))
    wtree = shapely.STRtree([w[3] for w in waters]); wtrees = shapely.STRtree(wood); trees = shapely.STRtree(shapely.points(m.trees)); st = shapely.STRtree(stables)
    rides = np.flatnonzero(m.ride & (m.kind != 0) & (m.kind != 1)); rtree = shapely.STRtree(m.lines[rides])
    line = json.load(open(folder + "/rhine.json")); rhine = LineString([(p[0], p[1]) for p in line])
    taken = collections.defaultdict(list)

    def level_at(level, box, p):
        if not isinstance(level, list): return level
        u, v = min(max((p[0] - box[0]) / (box[2] - box[0]), 0), 1), min(max((p[1] - box[1]) / (box[3] - box[1]), 0), 1)
        return (level[0] * (1 - u) + level[1] * u) * (1 - v) + (level[2] * (1 - u) + level[3] * u) * v

    def apart(kind, p, far):
        if any(math.dist(p, q) < far for q in taken[kind]): return False
        taken[kind].append(p); return True

    def seen(p, near, far):
        k = rtree.query_nearest(Point(p), max_distance=far, all_matches=False)
        return len(k) > 0 and m.lines[rides[k[0]]].distance(Point(p)) > near

    def spots(polys, step, margin, limit=None):
        """Points of a grid inside areas, away from their edges, in random order."""
        found = []
        for g in polys:
            h = g.buffer(-margin)
            if h.is_empty: continue
            x0, z0, x1, z1 = h.bounds; xs, zs = np.meshgrid(np.arange(x0 + step / 3, x1, step), np.arange(z0 + step / 3, z1, step)); xs, zs = xs.ravel(), zs.ravel()
            if not len(xs): continue
            ok = shapely.contains_xy(h, xs, zs); found += [(float(x), float(z)) for x, z in zip(xs[ok], zs[ok])]
        rng.shuffle(found); return found

    def open_land(p, r): return len(wtrees.query(Point(p).buffer(r), "intersects")) == 0 and len(trees.query(Point(p), "dwithin", distance=r * .8)) < 2 and len(m.htree.query(Point(p).buffer(r + 4), "intersects")) == 0

    def add(kind, p, r, n, level=None): out.append([kind, round(p[0], 1), round(p[1], 1), round(r, 1), n] + ([] if level is None else [round(level, 2)]))

    big = [g for g in land["meadow"] if g.area > 9000]
    for p in spots(big, 22, 15):
        q = Point(p); far = rhine.distance(q)
        if not seen(p, 18, 80) or m.room(p, 14) < 13.5: continue
        horse = len(st.query(q, "dwithin", distance=320)) > 0
        if len(m.htree.query(q.buffer(26), "intersects")) or not open_land(p, 13): continue
        if horse:
            if apart("horse", p, 260): add("horse", p, 12, rng.randint(2, 4))
        elif far < 420 and rng.random() < .5:
            if apart("sheep", p, 1300): add("sheep", p, 14, rng.randint(12, 24))
        elif far > 330 or rng.random() < .3:
            if apart("cow", p, 1000): add("cow", p, 14, rng.randint(6, 11))
    grass = land["meadow"] + land["grass"] + land["park"]
    lakes = [w for w in waters if w[0] in (1, 2) and w[3].area > 700]; ltree = shapely.STRtree([w[3] for w in lakes])
    for p in spots([g for g in grass if g.area > 900], 16, 7):
        q = Point(p); wet = rhine.distance(q) < 480 or len(ltree.query(q, "dwithin", distance=70)) > 0
        if wet and seen(p, 7, 55) and m.room(p, 9) > 6.5 and open_land(p, 7) and all(math.dist(p, x[1:3]) > 45 for x in out if x[0] in ("cow", "sheep", "horse")) and apart("goose", p, 300):
            nile = rng.random() < .3; add("nile_goose" if nile else "goose", p, 7, rng.randint(2, 5) if nile else rng.randint(6, 14))
    for p in spots([g for g in grass if g.area > 2500], 18, 5):
        if seen(p, 6, 28) and m.room(p, 9) > 5 and open_land(p, 4) and apart("rabbit", p, 330): add("rabbit", p, 5, rng.randint(2, 5))
    for look, level, box, g in waters:                          # on the water
        size = g.area
        if look == 0 and size > 30000: pts = spots([g.difference(g.buffer(-34))], 14, 8)[:900]
        else: pts = spots([g], max(6, min(size ** .5 / 6, 20)), 3 if size < 1500 else 5)[:500]
        for p in pts:
            if not seen(p, 5, 80): continue
            d = g.boundary.distance(Point(p)); n = level_at(level, box, p)
            if look == 0 and size > 30000:
                if apart("water", p, 420): add(rng.choice(("swan", "duck", "goose_swims")), p, min(d - 2, 9), rng.randint(2, 6), n)
            elif apart("water", p, 60 if size > 6000 else 150): add("duck" if rng.random() < .65 else "swan" if size > 2500 else "goose_swims", p, min(d - 1.2, 9), rng.randint(2, 7), n)
        if look != 0 and size > 500:                            # a heron stands at the edge
            edge = g.exterior if g.geom_type == "Polygon" else max(g.geoms, key=lambda x: x.area).exterior
            for a in range(0, int(edge.length), 9):
                p = edge.interpolate(a); c = g.representative_point(); v = np.array(p.coords[0]) - np.array(c.coords[0]); v /= max(math.hypot(*v), .1); q = tuple(np.array(p.coords[0]) + v * .9)
                if not g.contains(Point(q)) and seen(q, 5, 45) and m.room(q, 6) > 3 and not len(m.htree.query(Point(q).buffer(3), "intersects")) and apart("heron", q, 900): add("heron", q, .5, 1); break
    on = []                                                     # pigeons, where people drop crumbs
    for g in squares:
        c = g.representative_point().coords[0]
        if 150 < g.area: on.append(c)
    for i in np.flatnonzero(m.kind == 14): on.append(tuple((m.A[i] + m.B[i]) / 2))
    rng.shuffle(on)
    for p in on:
        if busy.get((int(p[0] // CELL), int(p[1] // CELL)), 0) >= 3 and not len(m.htree.query(Point(p).buffer(3), "intersects")) and seen(p, -1, 30) and apart("pigeon", p, 130): add("pigeon", p, 2.6, rng.randint(7, 15))
    for lat, lon in SPOTS["parakeet"]: p = flat(lat, lon); taken["parakeet"].append(p); add("parakeet", p, 40, rng.randint(9, 14))
    for g in parks:
        c = g.representative_point().coords[0]
        if g.area > 40000 and seen(c, -1, 150) and -9000 < c[0] < 9000 and -9000 < c[1] < 7000 and apart("parakeet", c, 700): add("parakeet", c, 40, rng.randint(7, 14))
    return out


def main(folder):
    m = Map(folder); print("houses", len(m.homes), "ways", len(m.L), flush=True)
    cafes, kiosks, greens, busy = shops(m)
    print("terraces", terraces(m, cafes, busy), "of", len(cafes), flush=True)
    for p in kiosks: by_the_wall(m, p, "kiosk_front", .55, 1.1)
    for p, s in greens: by_the_wall(m, p, "flower_stand" if s == "florist" else "fruit_stand", .55, 1.1)
    print("stalls", markets(m), flush=True); left_about(m, busy)
    h = herds(m, folder, busy)
    churches = [c.coords[0] for e in m.els.values() if e["tags"].get("building") in ("church", "cathedral") and e["type"] != "node" and (g := shape(e)) is not None and g.area > 180 and (c := g.centroid)]
    out = {"things": m.things, "herds": h, "busy": {"%d,%d" % k: v for k, v in sorted(busy.items())}, "churches": [[round(x), round(z)] for x, z in churches]}
    json.dump(out, open(folder + "/life.json", "w"), separators=(",", ":"))
    print(collections.Counter(t[0] for t in m.things)); print("no room", m.lost); print(collections.Counter(x[0] for x in h), "busy", len(busy), "churches", len(churches))


if __name__ == "__main__": main(sys.argv[1])
