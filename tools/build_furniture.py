"""Lamps, stops, traffic lights, benches and other street furniture: city/map/furniture.bin (run after build_streets.py)

  pip install osmium numpy shapely
  python tools/build_furniture.py EXTRACT.osm.pbf city/map

Places from OpenStreetMap (ODbL). The game's streets have their own widths, so what would stand on the carriageway moves to
the kerb, and everything turns to face its street. Streets between houses without any mapped lamp get lamps every 35 m; these are invented (flag 1).
Layout: "CFUR", count, then x, z (metres, see build_streets.py) and turn as float32, kind (see KINDS) and flag as uint8."""
import collections, glob, gzip, json, math, os, struct, sys
import numpy as np, osmium, shapely

LAT0, LON0, R = 51.24, 6.75, 6371000.0
KX, KZ = math.radians(1) * R * math.cos(math.radians(LAT0)), math.radians(1) * R
BOX = (6.56, 51.17, 6.98, 51.37)
KINDS = ["gas_lamp", "lamp", "lamp_tall", "bus_pole", "tram_pole", "shelter", "tram_shelter", "bench", "bin", "traffic_light", "ped_light", "bollard", "ad_column", "post_box", "bike_rack",
         "guidepost", "info_board", "hydrant", "cabinet", "recycling", "charging", "parcel_locker", "flagpole", "vending", "picnic_table", "phone", "gas_old", "gas_bent", "gas_row"]      # as in scripts/furniture.gd
PLAIN = {("amenity", "bench"): "bench", ("amenity", "waste_basket"): "bin", ("barrier", "bollard"): "bollard", ("advertising", "column"): "ad_column", ("amenity", "post_box"): "post_box",
         ("amenity", "bicycle_parking"): "bike_rack", ("information", "guidepost"): "guidepost", ("information", "board"): "info_board", ("information", "map"): "info_board",
         ("man_made", "street_cabinet"): "cabinet", ("amenity", "recycling"): "recycling", ("amenity", "charging_station"): "charging", ("amenity", "parcel_locker"): "parcel_locker",
         ("man_made", "flagpole"): "flagpole", ("amenity", "vending_machine"): "vending", ("leisure", "picnic_table"): "picnic_table", ("amenity", "telephone"): "phone"}
SIZE = {"shelter": 1.9, "tram_shelter": 1.9, "recycling": 1.2, "parcel_locker": 1.2, "ad_column": .7}      # radius to keep free of houses
GAS = {"Alt-Düsseldorfer": "gas_old", "Ansatzleuchte": "gas_bent", "Reihenleuchte": "gas_row"}


def flat(lon, lat): return (lon - LON0) * KX, -(lat - LAT0) * KZ


def read_streets(path):
    b = open(path, "rb").read(); n = struct.unpack("<I", b[4:8])[0]; h = json.loads(b[8:8 + n]); at, out = 8 + n, {"head": h}
    for name, kind, size in h["arrays"]: out[name] = np.frombuffer(b[at:at + size], "<" + kind); at += size
    return out


class Place:
    def __init__(self, folder):
        s = self.s = read_streets(folder + "/streets.bin"); P = s["nodes"].reshape(-1, 3)[:, [0, 2]].astype(float)
        self.A, self.B, self.W = P[s["sa"]], P[s["sb"]], s["sway"]; kind = s["kind"][self.W]; free = s["flags"][self.W] & 4 == 0
        d = self.B - self.A; self.L = np.maximum(np.hypot(*d.T), .01); self.U = d / self.L[:, None]
        lines = shapely.linestrings(np.stack([self.A, self.B], 1))
        self.road = np.flatnonzero(free & (kind <= 13)); self.path = np.flatnonzero(free & (kind >= 14) & (kind <= 19)); self.rail = np.flatnonzero(free & (kind >= 20) & (kind <= 22))
        self.tree = {k: (getattr(self, k), shapely.STRtree(lines[getattr(self, k)])) for k in ("road", "path", "rail")}
        rings, seen = [], set()
        for f in glob.glob(folder + "/*_*.json.gz"):
            for e in json.load(gzip.open(f))["elements"]:
                if e["type"] == "way" and "building" in e["tags"] and e["id"] not in seen and len(e["geometry"]) >= 8:
                    seen.add(e["id"]); g = e["geometry"]; rings.append(shapely.Polygon([flat(g[i + 1], g[i]) for i in range(0, len(g), 2)]))
        self.houses = shapely.STRtree(rings); self.items, self.grid, self.lost = [], collections.defaultdict(list), collections.Counter()

    def near(self, what, p, reach):
        """Nearest segment, signed distance to its right, place along it."""
        ids, tree = self.tree[what]; pt = shapely.Point(p)
        k = tree.query_nearest(pt, max_distance=reach, all_matches=False)
        if not len(k): return None
        i = ids[k[0]]; r = np.array(p) - self.A[i]
        return i, float(r @ (-self.U[i][1], self.U[i][0])), float(r @ self.U[i])

    def edge(self, i, side):
        """From the middle of the street to its pavement."""
        w = self.W[i]; s = self.s
        return s["width"][w] / 20 + (s["park_r"] if side > 0 else s["park_l"])[w] / 10

    def clear(self, p, gap):
        """Pushes a point off every carriageway, path and track; None if there is no room."""
        p = np.array(p, float)
        for _ in range(4):
            moved = False
            for what, pad in (("road", gap), ("path", gap), ("rail", 1.7 + gap)):
                n = self.near(what, p, 14)
                if not n: continue
                i, off, along = n; side = 1 if off >= 0 else -1
                need = (0 if what == "rail" else self.edge(i, side)) + pad
                if abs(off) < need - .02 and -.5 < along < self.L[i] + .5:
                    p = p + np.array((-self.U[i][1], self.U[i][0])) * (side * need - off); moved = True
            if not moved: return p
        return None

    def put(self, kind, p, turn, flag=0, gap=.45, spread=.5):
        r = SIZE.get(kind, .25)
        p = self.clear(p, gap + (r * .45 if r > 1 else 0))
        if p is None or len(self.houses.query(shapely.Point(p).buffer(r * .8), "intersects")): self.lost[kind] += 1; return False
        c = tuple((p // 8).astype(int))
        for x in (-1, 0, 1):
            for y in (-1, 0, 1):
                for q, k in self.grid[c[0] + x, c[1] + y]:
                    if math.dist(p, q) < max(spread, (r + SIZE.get(k, .25)) * .8): self.lost[kind] += 1; return False
        self.grid[c].append((p, kind)); self.items.append((p[0], p[1], turn, KINDS.index(kind), flag)); return True

    def facing(self, p):
        """Turn that looks at the nearest street or path."""
        found = [n for n in (self.near("road", p, 25), self.near("path", p, 8)) if n]
        if not found: return 0.0
        i, off, _ = min(found, key=lambda n: abs(n[1])); s = -1 if off >= 0 else 1
        return math.atan2(-self.U[i][1] * s, self.U[i][0] * s)


def turn_of(v): return math.atan2(v[0], v[1])


def main(extract, folder):
    m = Place(folder); s = m.s; stops, lights, plain, lamps, platforms, rails = [], [], [], [], [], []
    keys = ("highway", "amenity", "railway", "public_transport", "barrier", "advertising", "information", "man_made", "leisure")
    for o in osmium.FileProcessor(extract).with_locations().with_filter(osmium.filter.KeyFilter(*keys)):
        t = o.tags
        if o.is_way():
            if (t.get("public_transport") == "platform" or t.get("railway") == "platform") and t.get("layer", "0")[0] != "-" and t.get("level", "0")[0] != "-" and t.get("tunnel", "no") == "no" and t.get("location") != "underground":
                g = [flat(n.lon, n.lat) for n in o.nodes if n.location.valid()]
                if len(g) > 1 and BOX[0] < o.nodes[0].lon < BOX[2] and BOX[1] < o.nodes[0].lat < BOX[3]: platforms.append((g, dict(t)))
            continue
        if not o.is_node() or not (BOX[0] < o.lon < BOX[2] and BOX[1] < o.lat < BOX[3]): continue
        if t.get("layer", "0")[0] == "-" or t.get("level", "0")[0] == "-": continue
        p = flat(o.lon, o.lat); t = dict(t)
        if t.get("highway") == "street_lamp": lamps.append((p, t))
        elif t.get("highway") == "bus_stop" or t.get("public_transport") == "platform": stops.append((p, t))
        elif t.get("railway") == "tram_stop": rails.append((p, t))
        elif t.get("highway") == "traffic_signals" or t.get("highway") == "crossing" and t.get("crossing") == "traffic_signals": lights.append((p, t))
        else:
            for k, v in PLAIN.items():
                if t.get(k[0]) == k[1]: plain.append((p, v, t)); break

    for p, t in stops:                                       # H sign for those who come; the shelter opens to the street
        n = m.near("road", p, 22)
        if not n: continue
        i, off, _ = n; side = 1 if off >= 0 else -1; go = m.U[i] * side; out = np.array((-m.U[i][1], m.U[i][0])) * side
        kerb = np.array(p) + out * (m.edge(i, side) + .5 - abs(off)) if abs(off) < m.edge(i, side) + 4 else np.array(p)
        m.put("bus_pole", kerb, turn_of(-go))
        if t.get("shelter") == "yes": any(m.put("shelter", kerb - go * a + out * b, turn_of(-out)) for b in (1.5, .9, 2.2) for a in (3.4, 5.5, -3.4, 8))
        elif t.get("bench") == "yes": m.put("bench", kerb - go * 2 + out * .9, turn_of(-out))
        if t.get("bin") == "yes": m.put("bin", kerb + go * 1.2 + out * .3, turn_of(-out))
    served = []
    for g, t in platforms:                                   # tram platforms: name post at the head, shelters along the middle
        c = shapely.Polygon(g).minimum_rotated_rectangle if len(g) > 3 and g[0] == g[-1] else shapely.LineString(g)
        mid = np.array(c.centroid.coords[0]); n = m.near("rail", mid, 9)
        if not n or s["head"]["kinds"][s["kind"][m.W[n[0]]]] == "rail": continue
        i, off, _ = n; side = 1 if off >= 0 else -1; u = m.U[i] * side; out = np.array((-m.U[i][1], m.U[i][0])) * side
        r = (np.array(g) - mid) @ u; long = min(r.max() - r.min(), 80); served.append(mid)
        m.put("tram_pole", mid + u * (long / 2 - 2), turn_of(-u), gap=.3)
        for a in ((0,) if long < 35 else (-long / 5, long / 5)): m.put("tram_shelter", mid + u * a + out * .4, turn_of(-out), gap=.3)
        m.put("bin", mid + u * (long / 2 - 5), turn_of(-out), gap=.3)
        if long > 20: m.put("bench", mid - u * (long / 2 - 4), turn_of(-out), gap=.3)
    for p, t in rails:                                       # stops without a drawn platform: one waits on the pavement
        if any(math.dist(p, q) < 45 for q in served): continue
        n = m.near("rail", p, 3)
        if not n: continue
        u = m.U[n[0]]; r = m.near("road", p, 6); right = np.array((-u[1], u[0]))
        wide = m.edge(r[0], 1) + 1 if r else 2.6
        m.put("tram_pole", np.array(p) + right * wide, turn_of(-u))
        if t.get("shelter") == "yes": m.put("tram_shelter", np.array(p) + right * (wide + 1.2) - u * 4, turn_of(-right))
    for p, t in lights:
        n = m.near("road", p, 1.5)
        if not n or s["kind"][m.W[n[0]]] > 12: continue
        i, off, _ = n; u = m.U[i]; right = np.array((-u[1], u[0])); mid = np.array(p) - right * off; one = s["flags"][m.W[i]] & 1
        if t["highway"] == "traffic_signals":
            way = t.get("traffic_signals:direction") or t.get("direction")
            for d in ((1,) if way == "forward" or one and way != "backward" else (-1,) if way == "backward" else (1, -1)): m.put("traffic_light", mid + right * d * (m.edge(i, d) + .45), turn_of(-u * d))
        if t.get("crossing") == "traffic_signals":
            for d in (1, -1): m.put("ped_light", mid + right * d * (m.edge(i, d) + .5) + u * 1.6 * d, turn_of(-right * d))
    for p, t in lamps:
        if "wall" in t.get("lamp_mount", "") + t.get("support", ""): continue
        model = t.get("lamp_model:de", "")
        if "gas" in t.get("lamp_type", ""): kind = GAS.get(model, "gas_bent" if not model and "bent" in t.get("lamp_mount", "") else "gas_old" if "cast" in t.get("lamp_mount", "") and not model else "gas_lamp")
        else:
            n = m.near("road", p, 12)
            try: high = float(t.get("height", "").replace("m", ""))
            except ValueError: high = 9 if n and s["kind"][m.W[n[0]]] <= 4 else 5
            kind = "lamp_tall" if high >= 7 else "lamp"
        m.put(kind, p, m.facing(p), spread=2)
    for p, v, t in plain:
        if v == "vending" and t.get("vending") in ("parking_tickets", None) : v = "cabinet"
        if v == "bollard": 
            n = m.near("path", p, 1.2) or m.near("road", p, 1.2)      # stands in the middle of a path: the rider would hit it
            if n: continue
        turn = m.facing(p)
        try: turn = math.pi - math.radians(float(t["direction"])) if v in ("bench", "info_board") and "direction" in t else turn
        except ValueError: pass
        m.put(v, p, turn, gap=.35)

    # streets between houses where nobody has mapped a lamp
    ways = collections.defaultdict(list)
    for i in m.road: ways[m.W[i]].append(i)
    known = shapely.STRtree(shapely.points([q[:2] for q in m.items if KINDS[q[3]] in ("lamp", "lamp_tall") or "gas" in KINDS[q[3]]])); hung = s["masts"].reshape(-1, 8); hung = shapely.STRtree(shapely.points(hung[hung[:, 4] == 2][:, :2]))
    for w, segs in ways.items():
        if not 1 <= s["kind"][w] <= 7 or s["flags"][w] & 2: continue
        step, side = 17.0, 1
        for i in segs:
            while step < m.L[i]:
                mid = m.A[i] + m.U[i] * step; pt = shapely.Point(mid); step += 35
                if len(known.query(pt.buffer(60), "intersects")) or len(hung.query(pt.buffer(60), "intersects")) or not len(m.houses.query(pt.buffer(22), "intersects")): continue
                side = 1 if s["flags"][w] & 1 else -side; out = np.array((-m.U[i][1], m.U[i][0])) * side
                m.put("lamp_tall" if s["kind"][w] <= 4 else "lamp", mid + out * (m.edge(i, side) + .5), turn_of(-out), 1, spread=20)
            step -= m.L[i]
    a = np.array(m.items); n = len(a)
    with open(folder + "/furniture.bin", "wb") as f: f.write(b"CFUR" + struct.pack("<I", n) + a[:, :3].astype("<f4").tobytes() + a[:, 3].astype("u1").tobytes() + a[:, 4].astype("u1").tobytes())
    c = collections.Counter(KINDS[int(k)] for k in a[:, 3])
    print(n, "objects,", int(a[:, 4].sum()), "of them invented lamps;", dict(c.most_common())); print("no room for", dict(m.lost.most_common()))


if __name__ == "__main__": main(*sys.argv[1:3])
