"""Turns the map tiles into one street network for free roam: city/map/streets.bin

  pip install numpy zstandard shapely
  python tools/build_streets.py city/map [city/duesseldorf]

Coordinates are "city metres": x east, z south of 51.24 N 6.75 E, y above sea level. With the terrain
pack as second argument the streets get their heights; bridges rise over what they cross.
Layout: "CRST", header length, header (JSON), then the arrays the header lists."""
import collections, glob, gzip, heapq, json, math, os, struct, sys
import numpy as np
import shapely
import street_profile, street_room, tram_masts

LAT0, LON0, R = 51.24, 6.75, 6371000.0
KX, KZ = math.radians(1) * R * math.cos(math.radians(LAT0)), math.radians(1) * R
CELL = 64.0
LAND = (-12720, -13410, 15510, 6960)      # AREA of build_city.py in city metres, 150 m inside
WIDTH = {"motorway": 11, "trunk": 9, "primary": 8.5, "secondary": 7.5, "tertiary": 6.5, "residential": 5.5, "unclassified": 5, "living_street": 5, "motorway_link": 5, "trunk_link": 5,
         "primary_link": 5, "secondary_link": 5, "tertiary_link": 5, "service": 3.5, "pedestrian": 5, "track": 2.8, "cycleway": 2.4, "footway": 1.8, "path": 2.0, "bridleway": 2,
         "rail": 5, "light_rail": 4, "tram": 3.5, "subway": 4}
KINDS = list(WIDTH)
HUNG = {"Luegallee"}          # streets known to have their lamps on wires; the map does not say
CARS = {k for k in KINDS[:15] if k != "pedestrian"}
OPEN = {48918573}             # footways one can cycle although the map does not say so: the bridge at the entrance of the Paradieshafen marina
FAST = {"motorway", "trunk", "motorway_link", "trunk_link"}
LOOSE = {"gravel", "fine_gravel", "compacted", "unpaved", "ground", "dirt", "earth", "grass", "sand", "pebblestone", "mud"}
STONES = {"sett", "cobblestone", "unhewn_cobblestone", "paving_stones"}
FIELDS = {"farmland", "orchard", "plant_nursery", "vineyard", "forest"}
ONEWAY, BRIDGE, TUNNEL, RIDE, POSTS, PASSAGE = 1, 2, 4, 8, 16, 32
YES = ("yes", "designated", "permissive", "official")
# Bridges whose ends the terrain grid puts at the foot of the slope: from, to, half the width, [metres, height above sea level] (abutments from the survey)
DECKS = [((-6594.9, -11955.2), (-5970.3, -12548.0), 14, [(0, 39.7), (90, 41.2), (340, 43.6), (590, 42.0), (861, 39.9)]),      # Krefeld-Uerdinger Bruecke
         ((-944.0, 4621.0), (-1140.0, 4602.0), 14, [(0, 44.8), (24, 45.0), (49, 45.3), (74, 45.6), (98, 45.9), (123, 46.2), (148, 46.5), (197, 47.2)])]      # east end of the Josef-Kardinal-Frings-Bruecke: tracks and north path as high as the road
# Cycle paths that end a few metres beside the street they join: [lat, lon] of both ends
LINKS = [((51.347508, 6.655244), (51.347566, 6.655191)), ((51.347633, 6.655136), (51.347566, 6.655191))]


def rideable(t):
    k, b = t["highway"], t.get("bicycle", "")
    if k in ("motorway", "motorway_link", "trunk", "trunk_link", "steps", "bridleway") or t.get("motorroad") == "yes": return False
    # "use_sidepath" is allowed: the track beside the road is left out below, so the road stands for both
    if b in ("no", "dismount", "private"): return False
    if t.get("access") in ("no", "private", "customers") and b not in YES: return False
    if t.get("vehicle") in ("no", "private") and k not in ("cycleway", "path", "footway") and b not in YES and k != "pedestrian": return False
    if k in ("footway", "pedestrian"): return b in YES
    if k == "service": return t.get("service") not in ("parking_aisle", "driveway", "drive-through", "emergency_access") or b == "designated"
    return True


def lane(t, k):
    """Metres between the kerbs of a street or path one can ride on the ground, 0 for everything else."""
    if "highway" not in t or not rideable(t) or t.get("covered") == "yes" or t.get("bridge", "no") != "no" or t.get("tunnel", "no") != "no": return 0
    return int(t["cs"].split(",")[0]) / 10 if "cs" in t else WIDTH[k]


def space(xz, ns, houses):
    """Typical free distance from a street to the houses on its right and left, 0 where few stand there."""
    tree, reach, found = houses[0], 14.0, ([], [])
    for a, b in zip(ns, ns[1:]):
        (ax, az), (bx, bz) = xz[a], xz[b]
        long = math.hypot(bx - ax, bz - az)
        if long < 1: continue
        ux, uz = (bx - ax) / long, (bz - az) / long
        for k in range(max(1, round(long / 12))):
            s = (k + .5) / max(1, round(long / 12)); px, pz = ax + (bx - ax) * s, az + (bz - az) * s
            for side, sign in ((0, 1), (1, -1)):
                ray = shapely.LineString([(px, pz), (px - uz * reach * sign, pz + ux * reach * sign)])
                hit = tree.query(ray, "intersects")
                if len(hit): found[side].append(min(shapely.distance(shapely.Point(px, pz), shapely.intersection(ray, tree.geometries[hit]))))
                else: found[side].append(reach)
    out = []
    for f in found:
        f.sort(); d = f[len(f) // 3] if f else 0   # gaps between the houses count less than the houses
        out.append(d if 1.2 < d else 0)
    return out


def country(xz, ns, houses):
    """Cuts a street where the houses end: [(nodes, whether no house stands within 45 m for 120 m or more)]."""
    long = [math.dist(xz[a], xz[b]) for a, b in zip(ns, ns[1:])]
    far = [not len(houses.query(shapely.LineString([xz[a], xz[b]]) if a != b else shapely.Point(xz[a]), "dwithin", distance=45)) for a, b in zip(ns, ns[1:])]
    runs = []                                      # [first piece, behind the last, lonely]
    for i, x in enumerate(far):
        if runs and runs[-1][2] == x: runs[-1][1] = i + 1
        else: runs.append([i, i + 1, x])
    for r in runs: r[2] = r[2] and sum(long[r[0]:r[1]]) >= min(120, .75 * sum(long))
    out = []
    for a, b, x in runs:
        if out and out[-1][2] == x: out[-1][1] = b
        else: out.append([a, b, x])
    return [(ns[a:b + 1], x) for a, b, x in out]


def beside_fields(xz, ns, cs, tree):
    """The cross-section without the pavement and the parked cars that were only guessed, on a side where a field begins."""
    v = [int(x) for x in cs.split(",")] if cs else []
    if len(v) < 11 or not v[10] & 27: return cs
    at = [(np.array(xz[a]) * (1 - f) + np.array(xz[b]) * f, np.array(xz[b]) - np.array(xz[a])) for a, b in zip(ns, ns[1:]) if a != b for f in (.25, .75)]
    for sign, bits in ((1, ((8, 7),)), (-1, ((16, 8),))):      # right, left
        p = np.array([m + sign * np.array([-d[1], d[0]]) / np.hypot(*d) * 11 for m, d in at])
        if len(p) and len(np.unique(tree.query(shapely.points(p), "intersects")[0])) > .7 * len(p):
            for bit, i in bits:
                if v[10] & bit: v[i] = 0; v[10] &= ~bit
            for bit, i in ((1, 5), (2, 6)):        # nobody parks along a field lane, on neither side
                if v[10] & bit: v[i] = 0; v[10] &= ~bit
    return ",".join(map(str, v))


def main(folder, terrain=None):
    ways, water, node_id, xz, houses, fields = {}, {}, {}, [], [], {}

    def node(key, lat, lon):
        if key not in node_id:
            node_id[key] = len(xz); xz.append(((lon - LON0) * KX, -(lat - LAT0) * KZ))
        return node_id[key]

    for path in sorted(glob.glob(folder + "/*_*.json.gz")):
        for e in json.load(gzip.open(path))["elements"]:
            t = e["tags"]
            if e["type"] != "way" or e["id"] in ways: continue
            if "building" in t and len(e["geometry"]) >= 6: houses.append(shapely.LineString([((e["geometry"][i + 1] - LON0) * KX, -(e["geometry"][i] - LAT0) * KZ) for i in range(0, len(e["geometry"]), 2)]))
            g = e["geometry"]
            if t.get("landuse") in FIELDS and len(g) >= 8: fields[e["id"]] = shapely.make_valid(shapely.Polygon([((g[i + 1] - LON0) * KX, -(g[i] - LAT0) * KZ) for i in range(0, len(g), 2)]))
            if e["id"] in OPEN: t = {**t, "bicycle": "yes"}
            if t.get("waterway") in ("river", "canal"): water[e["id"]] = (t, [((g[i + 1] - LON0) * KX, -(g[i] - LAT0) * KZ) for i in range(0, len(g), 2)])
            k = t.get("highway") or t.get("railway")
            if k not in WIDTH or t.get("area") == "yes": continue
            ids = e.get("nodes") or [("r", g[i], g[i + 1]) for i in range(0, len(g), 2)]
            ns = [node(n, g[2 * i], g[2 * i + 1]) for i, n in enumerate(ids)]
            if t.get("bridge", "no") != "no":      # a deck is curved: no pieces longer than 25 m
                fine = ns[:1]
                for a, b in zip(ns, ns[1:]):
                    parts = math.ceil(math.dist(xz[a], xz[b]) / 25)
                    for j in range(1, parts):
                        fine.append(len(xz)); xz.append(tuple(p + (q - p) * j / parts for p, q in zip(xz[a], xz[b])))
                    fine.append(b)
                ns = fine
            ways[e["id"]] = [t, k, ns]
    where = np.array(xz)
    for i, ends in enumerate(LINKS):
        ns = []
        for lat, lon in ends:
            far = np.hypot(where[:, 0] - (lon - LON0) * KX, where[:, 1] + (lat - LAT0) * KZ); ns.append(int(far.argmin()))
            if far.min() > 2: print("link", i, "finds no point there")
        ways[("link", i)] = [{"highway": "path", "bicycle": "yes", "embankment": "yes", "surface": "asphalt"}, "path", ns]
    ground = None
    if terrain:                                    # where the land is not even, a street follows it: a point every 25 m
        sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
        import city_terrain
        ground = city_terrain.Terrain(terrain); P = np.array(xz)
        pairs = sorted({(min(a, b), max(a, b)) for t, k, ns in ways.values() if t.get("bridge", "no") == t.get("tunnel", "no") == "no" for a, b in zip(ns, ns[1:]) if a != b})
        pairs = np.array(pairs); a, b = P[pairs[:, 0]], P[pairs[:, 1]]; far = np.hypot(*(b - a).T); long = far > 32; pairs, a, b, far = pairs[long], a[long], b[long], far[long]
        ya, yb = ground.at(a), ground.at(b)
        off = np.max([np.abs(ground.at(a + (b - a) * f) - (ya + (yb - ya) * f)) for f in (.2, .35, .5, .65, .8)], axis=0)
        cut = {}
        for (p, q), l, o in zip(pairs.tolist(), far, off):
            if o < .3: continue
            n = math.ceil(l / 25); mid = []
            for j in range(1, n): mid.append(len(xz)); xz.append(tuple(u + (v - u) * j / n for u, v in zip(xz[p], xz[q])))
            cut[p, q] = mid
        for w in ways.values():
            if w[0].get("bridge", "no") != "no" or w[0].get("tunnel", "no") != "no": continue
            fine = w[2][:1]
            for p, q in zip(w[2], w[2][1:]): fine += cut.get((p, q)) or cut.get((q, p), [])[::-1]; fine.append(q)
            w[2] = fine
        print(len(cut), "long pieces follow the land")
        underpasses(ways, xz, ground, shapely.STRtree([shapely.make_valid(shapely.Polygon(h.coords)) for h in houses if len(h.coords) > 3]))
        homes = street_room.houses(terrain); street_room.shift(ways, xz, homes, ground, lane)
    P = np.array(xz)
    houses = [shapely.STRtree(houses)]
    before = len(ways); parts = []
    for t, k, ns in ways.values():                 # beyond the last house a street has no pavements any more
        if k in ("residential", "unclassified", "tertiary", "living_street") and t.get("cs", "").count(",") == 10 and not t["cs"].endswith(",0") and t.get("bridge", "no") == "no" and t.get("tunnel", "no") == "no":
            parts += [({**t, "lonely": x}, k, piece) for piece, x in country(xz, ns, houses[0])]
        else: parts.append((t, k, ns))
    tree = shapely.STRtree(list(fields.values()))
    for t, k, ns in parts:
        if k in ("residential", "unclassified", "tertiary", "living_street") and not t.get("lonely"): t["cs"] = beside_fields(xz, ns, t.get("cs", ""), tree)
    print(sum(bool(t.get("lonely")) for t, _, _ in parts), "streets or parts of them in open country,", len(parts) - before, "cuts")
    if terrain: parts = street_room.split(parts, P, homes, ground, lambda t, k: lane(t, k) if k in CARS else 0)
    lo = P.min(0) - 1; dims = ((P.max(0) - lo) // CELL + 1).astype(int)
    ways = parts
    names, table = [""], []
    index = {"": 0}
    A, B, W = [], [], []
    for w, (t, k, ns) in enumerate(ways):
        n = t.get("name", "")
        if n not in index: index[n] = len(names); names.append(n)
        f = 0
        if t.get("oneway") in ("yes", "1", "true", "-1") or t.get("junction") == "roundabout": f |= ONEWAY
        if t.get("bridge", "no") != "no": f |= BRIDGE
        if t.get("tunnel") == "building_passage" or t.get("covered") == "yes": f |= PASSAGE
        elif t.get("tunnel", "no") != "no": f |= TUNNEL
        if "highway" in t and rideable(t) and not f & TUNNEL: f |= RIDE
        speed = t.get("maxspeed", "")
        if speed.isdigit() and int(speed) >= 70: f |= POSTS
        s = t.get("surface", "")
        made = 1 if s in LOOSE or k == "track" and not s else 2 if s in STONES else 0
        cs = [int(x) for x in t["cs"].split(",")] if "cs" in t else [round(WIDTH[k] * 10)] + [0] * 10
        cs = street_profile.fit(cs, k, *space(xz, t.get("whole", ns), houses), t.get("lonely", False)) if cs[10] and not f & (BRIDGE | TUNNEL) else street_profile.fit(cs, k, 0, 0)
        if "room" in t: cs = street_room.squeeze(cs, t["room"], k == "service")
        if k in ("path", "cycleway") and s in ("asphalt", "paving_stones") and "width" not in t and t.get("bicycle") == "designated" and t.get("segregated") != "yes" and t.get("oneway") != "yes":
            cs[0] = max(cs[0], 30)                 # paths shared with walkers, as on the dyke, are about 3 m wide
        table.append([KINDS.index(k), cs[0], made, f, index[n]] + cs[1:])
        for a, b in zip(ns, ns[1:]):
            if a != b: A.append(a); B.append(b); W.append(w)
    A, B, W = map(np.array, (A, B, W)); T = np.array(table)
    D = P[B] - P[A]; L = np.maximum(np.hypot(*D.T), .01); U = D / L[:, None]

    cells = collections.defaultdict(list)          # segments by cell, 6 m of slack
    c0 = ((np.minimum(P[A], P[B]) - 6 - lo) // CELL).astype(int).clip(0); c1 = np.minimum(((np.maximum(P[A], P[B]) + 6 - lo) // CELL).astype(int), dims - 1)
    for i in range(len(A)):
        for x in range(c0[i, 0], c1[i, 0] + 1):
            for y in range(c0[i, 1], c1[i, 1] + 1): cells[x, y].append(i)

    def direction(w):
        t = ways[w][0]
        o = t.get("oneway:bicycle") or t.get("oneway") or ("yes" if t.get("junction") == "roundabout" else "no")
        if any(t.get(k, "").startswith("opposite") for k in ("cycleway", "cycleway:left", "cycleway:right", "cycleway:both")): o = "no"
        return -1 if o == "-1" else 1 if o in ("yes", "1", "true") else 0

    def core(out):                                 # the largest part where every point reaches every other
        back = collections.defaultdict(set)
        for a in out:
            for b in out[a]: back[b].add(a)
        def reach(g, s):
            seen, todo = {s}, [s]
            while todo:
                for m in g.get(todo.pop(), ()):
                    if m not in seen: seen.add(m); todo.append(m)
            return seen
        keys = list(out)
        best = max((reach(out, s) & reach(back, s) for s in keys[::max(1, len(keys) // 12)]), key=len)
        return {a: {b: i for b, i in out[a].items() if b in best} for a in best}

    def network(mask):
        out = collections.defaultdict(dict)
        # the measured land ends somewhere: nobody shall ride off it
        on_land = (P[:, 0] > LAND[0]) & (P[:, 0] < LAND[2]) & (P[:, 1] > LAND[1]) & (P[:, 1] < LAND[3])
        for i in np.flatnonzero(mask & on_land[A] & on_land[B]):
            d = direction(W[i]); a, b = int(A[i]), int(B[i])
            if d >= 0: out[a][b] = int(i)
            if d <= 0: out[b][a] = int(i)
        return core(out)

    # a cycle track along a street would add a junction every few metres; the street is enough
    ride = (T[W, 3] & RIDE) > 0
    main_road = ride & np.isin(T[W, 0], [KINDS.index(k) for k in CARS - {"service"}])
    alone = np.zeros(len(A), bool)                 # but only where the streets lead on without it: some end at a motorway
    for m in network(main_road).values(): alone[list(m.values())] = True
    main_road &= alone
    beside = np.zeros(len(A), bool)
    small = ride & np.isin(T[W, 0], [KINDS.index(k) for k in ("cycleway", "path", "footway", "pedestrian")])
    for i in np.flatnonzero(small):
        m = (P[A[i]] + P[B[i]]) / 2
        near = [j for j in cells[tuple(((m - lo) // CELL).astype(int))] if main_road[j]]
        if near:
            near = np.array(near); r = m - P[A[near]]
            s = np.clip((r * U[near]).sum(1), 0, L[near])
            off = np.hypot(*(r - U[near] * s[:, None]).T)
            beside[i] = ((off < 15) & (np.abs(U[near] @ U[i]) > .9)).any()
    length = np.bincount(W, L, len(ways)); side = np.bincount(W, L * beside, len(ways))
    dropped = side > .6 * np.maximum(length, .01)
    # A short link may line up with a street on the far side of the
    # junction. Keep links between streets and designated embankment paths.
    streets = set(A[main_road]) | set(B[main_road])
    free, run = {}, (-1, 0.0)                      # the longest stretch of a way that no street accompanies
    for i in np.flatnonzero(small):
        run = (W[i], (run[1] if run[0] == W[i] else 0.0) + L[i]) if not beside[i] else (-1, 0.0)
        if run[0] >= 0: free[run[0]] = max(free.get(run[0], 0.0), run[1])
    left_out = set()
    for w in np.flatnonzero(dropped):
        tags, _, ns = ways[w]
        if length[w] <= 40 and ns[0] in streets and ns[-1] in streets:
            continue
        if tags.get("embankment") == "yes" and tags.get("bicycle") in YES:
            continue
        if free.get(w, 0) > 200:                   # half of it runs along a street, but the rest is a way of its own
            continue
        table[w][3] &= ~RIDE; left_out.add(int(w))
    T = np.array(table)

    out = network(T[W, 3] & RIDE > 0)
    # A long path can be cut off because the short pieces that lead to it were left out: put those back.
    lost = [i for i in np.flatnonzero(small & (T[W, 3] & RIDE > 0)) if int(B[i]) not in out.get(int(A[i]), {}) and int(A[i]) not in out.get(int(B[i]), {})]
    long_lost = np.bincount(W[lost], L[lost], len(ways)) > 100
    around = collections.defaultdict(list)
    cut_off = set(lost)                            # the way back may lead over other pieces that are cut off as well
    for i in np.flatnonzero(small):
        if int(W[i]) in left_out or i in cut_off: around[int(A[i])].append((int(B[i]), i)); around[int(B[i])].append((int(A[i]), i))
    todo = [(0.0, int(n), None) for i in lost if long_lost[W[i]] for n in (A[i], B[i]) if int(n) not in out]; came = {}; back_in = set()
    heapq.heapify(todo)
    while todo:                                    # only the shortest way to the rest of the network, up to 900 m
        far, n, by = heapq.heappop(todo)
        if n in came: continue
        came[n] = by
        if n in out:
            while came[n] is not None: n, w = came[n]; back_in.add(w)
            continue
        for m, i in around[n]:
            if far + L[i] < 900 and m not in came: heapq.heappush(todo, (far + float(L[i]), m, (n, int(W[i]))))
    for w in back_in: T[w, 3] |= RIDE
    before = sum(len(m) for m in out.values()); out = network(T[W, 3] & RIDE > 0)
    print(len(back_in), "left out pieces put back;", sum(len(m) for m in out.values()) - before, "more directions of travel")
    # A path that ends a few metres before a street, because the piece in between was left out or never drawn: join them.
    both = collections.defaultdict(set)
    for a in out:
        for b in out[a]: both[a].add(b); both[b].add(a)
    def near_by(n, ends):                          # whether one of the ends can be reached within 150 m
        far, todo = {n: 0.0}, [(0.0, n)]
        while todo:
            d, a = heapq.heappop(todo)
            if a in ends: return True
            for b in both[a]:
                e = d + math.dist(P[a], P[b])
                if e < 150 and e < far.get(b, 1e9): far[b] = e; heapq.heappush(todo, (e, b))
        return False
    live = {i for m in out.values() for i in m.values()}; joined = 0
    for n in [n for n in both if len(both[n]) == 1]:
        m = next(iter(both[n])); own = out.get(n, {}).get(m, out.get(m, {}).get(n))
        if own is None or T[W[own], 3] & (BRIDGE | TUNNEL): continue
        best = []
        for j in cells[tuple(((P[n] - lo) // CELL).astype(int))]:
            if j not in live or T[W[j], 3] & (BRIDGE | TUNNEL) or T[W[j], 0] == 0 or {n, m} & {int(A[j]), int(B[j])}: continue
            d = P[B[j]] - P[A[j]]; t = min(max((P[n] - P[A[j]]) @ d / max(d @ d, .01), 0), 1); far = math.dist(P[n], P[A[j]] + d * t)
            if far < 9.1: best.append((far, j, t))
        # the nearest that cannot be reached already; what lies closer is mostly the path's own neighbour
        far, j, t = next((b for b in sorted(best) if b[0] >= .05 and not near_by(n, {int(A[b[1]]), int(B[b[1]])})), (0, None, 0))
        if j is None: continue
        q = P[A[j]] + (P[B[j]] - P[A[j]]) * t
        if houses[0].geometries.size and len(houses[0].query(shapely.LineString([P[n], q]), predicate="intersects")): continue
        if ground is not None and abs(np.diff(ground.at(np.array([P[n], q])))[0]) > .25 * far + .3: continue      # a wall or a bank
        if t * L[j] < 1.5: to = int(A[j])
        elif (1 - t) * L[j] < 1.5: to = int(B[j])
        else:                                      # a new point on the street
            to = len(P); P = np.vstack([P, q]); old = int(B[j]); k = len(A)
            A, B, W, L = np.r_[A, to], np.r_[B, old], np.r_[W, W[j]], np.r_[L, math.dist(q, P[old])]
            B[j] = to; L[j] = max(math.dist(P[A[j]], q), .01); live.add(k)
            both[int(A[j])].discard(old); both[old].discard(int(A[j]))
            for a, b in ((int(A[j]), to), (to, old)): both[a].add(b); both[b].add(a)
            for x in {tuple(((p - lo) // CELL).astype(int)) for p in (q, P[old], (q + P[old]) / 2)}: cells[x].append(k)
        w = len(ways); ways.append([{"highway": "path"}, "path", [n, to]]); row = T[W[own]].copy(); row[3] = RIDE; row[4] = 0; T = np.vstack([T, row])
        k = len(A); A, B, W, L = np.r_[A, n], np.r_[B, to], np.r_[W, w], np.r_[L, far]; live.add(k)
        cells[tuple(((P[n] - lo) // CELL).astype(int))].append(k); both[n].add(to); both[to].add(n); joined += 1
    out = network(T[W, 3] & RIDE > 0)
    print(joined, "loose ends joined to the street beside them")
    trimmed = False
    while True:                                    # dead stubs of a few metres are only noise
        both = collections.defaultdict(set)
        for a in out:
            for b in out[a]: both[a].add(b); both[b].add(a)
        gone = set()
        for n in both:
            if len(both[n]) != 1: continue
            m = next(iter(both[n])); i = out.get(n, {}).get(m, out.get(m, {}).get(n))
            if T[W[i], 3] & BRIDGE: gone.add(n); continue      # nobody can turn round on a footbridge
            chain, far, last = [n], 0.0, None
            while len(both[chain[-1]] - {last}) == 1 and far < 40:
                nxt = next(iter(both[chain[-1]] - {last})); i = out.get(chain[-1], {}).get(nxt, out.get(nxt, {}).get(chain[-1]))
                far += L[i]; last = chain[-1]
                if len(both[nxt]) > 2: gone.update(chain); break
                chain.append(nxt)
            if far >= 40: gone.difference_update(chain)
        if gone: out = {a: {b: i for b, i in m.items() if b not in gone} for a, m in out.items() if a not in gone}; trimmed = True
        elif trimmed: out = core(out); trimmed = False       # searching the whole network is slow: only once nothing is left to trim
        else: break
    used = np.zeros(len(A), bool)
    for m in out.values():
        for i in m.values(): used[i] = True

    Y, walled = heights(P, A, B, W, L, T, ways, water, cells, lo, terrain)
    for a, b, half, line in DECKS if terrain else []:
        a, b = np.array(a), np.array(b); u = (b - a) / math.dist(a, b); up = np.flatnonzero(T[W, 3] & BRIDGE); n = np.unique(np.r_[A[up], B[up]])
        s, o = (P[n] - a) @ u, (P[n] - a) @ np.array([-u[1], u[0]]); n, s = n[(np.abs(o) < half) & (s > -12) & (s < math.dist(a, b) + 12)], s[(np.abs(o) < half) & (s > -12) & (s < math.dist(a, b) + 12)]
        Y[n] = np.interp(s, *zip(*line)); print(len(n), "points on a deck of known height")
        slow = np.flatnonzero((T[W, 3] & (BRIDGE | TUNNEL) == 0) & ~np.isin(T[W, 0], [KINDS.index(k) for k in CARS])); next_to = collections.defaultdict(list)
        for i in slow: next_to[A[i]].append((B[i], i)); next_to[B[i]].append((A[i], i))
        todo = [(-Y[k], int(k)) for k in n]; heapq.heapify(todo); fixed = set(map(int, n)); walled = set(walled)
        while todo:                                # tracks and paths come down gently behind the deck
            h, k = heapq.heappop(todo)
            for b, i in next_to[k]:
                low = -h - .045 * L[i]
                if b in fixed or low < Y[b] + .3: continue
                Y[b] = low; heapq.heappush(todo, (-low, int(b)))
                if low > Y[b] - 1e-6: walled.add(int(i))
        walled = sorted(walled)
    twin = {}                                      # drawn as a bridge, but only this part of the way
    for i in walled:
        w = int(W[i])
        if w not in twin: twin[w] = len(ways); ways.append(ways[w]); T = np.vstack([T, T[w]]); T[-1, 3] |= BRIDGE
        W[i] = twin[w]
    print(len(walled), "pieces of fast road between a bridge and its embankment")
    i = np.flatnonzero(used)                       # measured edges and underpasses can be steps: no street climbs over 13 %
    n = np.maximum(np.bincount(np.concatenate([A[i], B[i]]), minlength=len(P)), 1)
    for _ in range(300):
        d = Y[B[i]] - Y[A[i]]; over = np.sign(d) * np.maximum(np.abs(d) - .13 * L[i], 0) * .5
        if np.abs(over).max() < .01: break
        Y += (np.bincount(A[i], over, len(P)) - np.bincount(B[i], over, len(P))) / n
    if terrain: headroom(Y, P, A, B, L, T[W], used, cells, lo)
    if terrain: even_out(Y, P, A, B, L, T[W], used, terrain)

    live = T[W, 3] & (TUNNEL | PASSAGE) == 0
    tracks = np.flatnonzero(live & np.isin(T[W, 0], [KINDS.index("tram"), KINDS.index("light_rail")]) & np.array(["service" not in w[0] for w in ways])[W])
    streets = np.flatnonzero(live & (T[W, 0] <= KINDS.index("track")))
    paths = np.flatnonzero(live & used & (T[W, 3] & BRIDGE == 0) & (T[W, 0] > KINDS.index("track")) & (T[W, 0] < KINDS.index("rail")))
    masts = tram_masts.place(P, Y, A, B, W, tracks, streets, paths, T[:, 1] / 20, T[:, 1] / 20 + np.maximum(T[:, 9] + T[:, 11], T[:, 10] + T[:, 12]) / 10,
                             [i for i in streets if ways[W[i]][0].get("name") in HUNG and ways[W[i]][1] == "secondary"])
    print(len(masts), "tram masts and span wires,", int((masts[:, 4] == 1).sum()), "of them over a street")
    n = len(P)
    first, to, seg = [0], [], []
    for a in range(n):
        for b, i in out.get(a, {}).items(): to.append(b); seg.append(i)
        first.append(len(to))
    gfirst, gseg = [0], []
    for y in range(dims[1]):
        for x in range(dims[0]): gseg += cells.get((x, y), []); gfirst.append(len(gseg))
    arrays = [("nodes", np.column_stack([P[:, 0], Y, P[:, 1]]), "f4"), ("sa", A, "i4"), ("sb", B, "i4"), ("sway", W, "i4"), ("sride", used, "u1"), ("first", first, "i4"), ("to", to, "i4"), ("eseg", seg, "i4"),
              ("gfirst", gfirst, "i4"), ("gseg", gseg, "i4"), ("kind", T[:, 0], "u1"), ("width", T[:, 1], "u1"), ("made", T[:, 2], "u1"), ("flags", T[:, 3], "u1"), ("wname", T[:, 4], "i4")] + [("masts", masts, "f4")] + [(k, T[:, 5 + i], "u1") for i, k in enumerate(street_profile.FIELDS[1:])]
    blobs = [np.asarray(a).astype("<" + t).tobytes() for _, a, t in arrays]
    head = json.dumps({"names": names, "kinds": KINDS, "origin": lo.tolist(), "dims": dims.tolist(), "cell": CELL, "arrays": [[a[0], a[2], len(b)] for a, b in zip(arrays, blobs)]}, ensure_ascii=False).encode()
    with open(folder + "/streets.bin", "wb") as f: f.write(b"CRST" + struct.pack("<I", len(head)) + head + b"".join(blobs))
    print(len(ways), "ways", len(A), "segments", n, "nodes;", "rideable:", len(out), "nodes", round(L[used].sum() / 1000), "km;", round(os.path.getsize(folder + "/streets.bin") / 1e6, 1), "MB;", "heights %.1f..%.1f" % (Y.min(), Y.max()))


def underpasses(ways, xz, ground, homes):
    """The game has no tunnels. A short one below a street or a railway becomes an open way, and what crosses it gets a bridge there."""
    level = lambda t: int(t["layer"]) if t.get("layer", "").lstrip("-").isdigit() else 0
    tunnel = lambda t: t.get("tunnel", "no") not in ("no", "building_passage") and t.get("covered") != "yes"
    group = {}                                     # tunnels that go on in one another
    def top(n):
        while group.setdefault(n, n) != n: n = group[n]
        return n
    all_ = [w for w, (t, k, ns) in ways.items() if tunnel(t)]
    for w in all_:
        for n in ways[w][2][1:]: group[top(n)] = top(ways[w][2][0])
    long = lambda ns: sum(math.dist(xz[a], xz[b]) for a, b in zip(ns, ns[1:]))
    whole = collections.Counter()
    for w in all_: whole[top(ways[w][2][0])] += long(ways[w][2])
    some = [w for w in all_ if ways[w][1] in KINDS[:19] and ways[w][1] not in FAST and rideable({**ways[w][0], "tunnel": "no"}) and whole[top(ways[w][2][0])] <= 70]
    grid = collections.defaultdict(set)
    for w, (t, k, ns) in ways.items():
        if tunnel(t): continue
        for i, (a, b) in enumerate(zip(ns, ns[1:])):
            (ax, ay), (bx, by) = xz[a], xz[b]
            for x in range(math.floor(min(ax, bx) / 64), math.floor(max(ax, bx) / 64) + 1):
                for y in range(math.floor(min(ay, by) / 64), math.floor(max(ay, by) / 64) + 1): grid[x, y].add((w, i))
    opened, spans, why = [], collections.defaultdict(list), collections.Counter()
    for w in some:
        t, k, ns = ways[w]; line = [xz[n] for n in ns]; path = shapely.LineString(line); all_long = path.length
        if all_long < 1: continue
        if len(homes.geometries) and any(homes.geometries[h].intersection(path).length > 2 for h in homes.query(path, "intersects")): why["below a house"] += 1; continue
        ends = np.array([line[0], line[-1]]); out = [np.subtract(line[0], line[1]), np.subtract(line[-1], line[-2])]
        far = np.array([e + 7 * o / max(math.hypot(*o), .01) for e, o in zip(ends, out)])
        low = np.minimum(ground.at(ends), ground.at(far)); hits, at = [], 0.0
        for a, b in zip(line, line[1:]):
            d = np.subtract(b, a); l = math.hypot(*d)
            if l < .01: continue
            for x in range(math.floor(min(a[0], b[0]) / 64), math.floor(max(a[0], b[0]) / 64) + 1):
                for y in range(math.floor(min(a[1], b[1]) / 64), math.floor(max(a[1], b[1]) / 64) + 1):
                    for v, i in grid.get((x, y), ()):
                        p, q = ways[v][2][i:i + 2]; e = np.subtract(xz[q], xz[p]); den = d[0] * e[1] - d[1] * e[0]
                        if abs(den) < .25 * l * math.hypot(*e) or {p, q} & set(ns): continue        # nearly side by side, or they meet
                        r = np.subtract(xz[p], a); u = (r[0] * e[1] - r[1] * e[0]) / den; o = (r[0] * d[1] - r[1] * d[0]) / den
                        if 0 < u < 1 and 0 < o < 1: hits.append((v, i, o, (at + u * l) / all_long, abs(den) / l / math.hypot(*e), np.add(a, d * u)))
            at += l
        hits = [h for h in {(h[0], h[1]): h for h in hits}.values()]
        if not hits: why["nothing above"] += 1; continue
        if not any(ways[h[0]][0].get("bridge", "no") != "no" or ground.at(h[5][None])[0] - low[0] * (1 - h[3]) - low[1] * h[3] > 1.8 for h in hits): why["no height"] += 1; continue
        opened.append(w)
        for v, i, o, _, sine, _ in hits:
            if ways[v][0].get("bridge", "no") == "no": spans[v].append((i, o, (WIDTH[k] / 2 + (9.0 if ways[v][1] in ("rail", "light_rail", "tram") else 2.0)) / sine))      # tracks span the banks too
    for w in opened: ways[w][0] = {k: v for k, v in ways[w][0].items() if k not in ("tunnel", "layer")}
    count = 0
    for v, list_ in spans.items():
        t, k, ns = ways[v]; arc = [0.0]
        for a, b in zip(ns, ns[1:]): arc.append(arc[-1] + math.dist(xz[a], xz[b]))
        parts = []
        for lo_, hi in sorted((arc[i] + o * (arc[i + 1] - arc[i]) - h, arc[i] + o * (arc[i + 1] - arc[i]) + h) for i, o, h in list_):
            if parts and lo_ < parts[-1][1] + 3: parts[-1][1] = max(parts[-1][1], hi)
            else: parts.append([lo_, hi])
        def point(s):                              # the point at s metres along the way, a new one if there is none within 2 m
            if s <= 2: return 0, None
            if s >= arc[-1] - 2: return len(ns) - 1, None
            i = max(j for j in range(len(arc)) if arc[j] <= s)
            if s - arc[i] < 2: return i, None
            if arc[i + 1] - s < 2: return i + 1, None
            f = (s - arc[i]) / (arc[i + 1] - arc[i]); xz.append(tuple(a + (b - a) * f for a, b in zip(xz[ns[i]], xz[ns[i + 1]])))
            return i, len(xz) - 1
        cuts = []
        for lo_, hi in parts:
            (i, new), (j, other) = point(lo_), point(hi)
            cuts.append((i + (new is not None), new, j, other))
        rest, start, made = [], [ns[0]], 1         # the way in pieces: street, bridge, street, ...
        for i, new, j, other in cuts:
            before = start + [n for n in ns[made:i]] + ([new] if new is not None else [ns[i]] if i >= made else [])
            deck = [before[-1]] + [n for n in ns[max(i, made) if new is not None else max(i + 1, made):j + 1]] + ([other] if other is not None else [])
            if len(before) > 1: rest.append((t, before))
            if len(deck) > 1: rest.append(({**t, "bridge": "yes", "layer": "1"}, deck)); count += 1
            start, made = [deck[-1]], max(j + 1, made)
        if len(start + ns[made:]) > 1: rest.append((t, start + ns[made:]))
        assert [n for n in dict.fromkeys(n for _, p in rest for n in p) if n in set(ns)] == list(dict.fromkeys(ns)), v
        for m, (tags, piece) in enumerate(rest): ways[v if m == 0 else ("deck", v, m)] = [tags, k, piece]
    print(len(opened), "underpasses opened,", count, "bridges over them; left:", dict(why))


def heights(P, A, B, W, L, T, ways, water, cells, lo, terrain):
    """Ground height of every node; bridges and tunnels run evenly between their ends."""
    if terrain is None: return np.zeros(len(P)), []
    sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
    import city_terrain
    ground = city_terrain.Terrain(terrain)
    G = ground.at(P)
    Y = G.copy()
    flag = T[W, 3]
    layer = np.array([int(w[0]["layer"]) if w[0].get("layer", "").lstrip("-").isdigit() else (1 if w[0].get("bridge", "no") != "no" else 0) for w in ways])
    rivers = []
    for t, line in water.values():
        try: wide = float(t.get("width", "5"))
        except ValueError: wide = 5
        for a, b in zip(line, line[1:]): rivers.append((*a, *b, wide))
    rivers = np.array(rivers).reshape(-1, 5)

    def cross(p, d, q, e):
        den = d[0] * e[:, 1] - d[1] * e[:, 0]
        den = np.where(np.abs(den) < 1e-9, 1e-9, den)
        r = q - p
        s = (r[:, 0] * e[:, 1] - r[:, 1] * e[:, 0]) / den; u = (r[:, 0] * d[1] - r[:, 1] * d[0]) / den
        return s, (s > 0) & (s < 1) & (u > 0) & (u < 1)

    quick = np.array([w[1] in FAST for w in ways])[W]
    fast_ends = set(A[quick & (flag & BRIDGE > 0)]) | set(B[quick & (flag & BRIDGE > 0)])
    raised = {}
    # Where a railway bridge begins, the land already falls away to the street below. The tracks run on level, on an abutment.
    track = np.array([w[1] in ("rail", "light_rail") for w in ways])[W]
    rails = collections.defaultdict(list)
    for i in np.flatnonzero(track & (flag & TUNNEL == 0)): rails[A[i]].append((B[i], L[i], i)); rails[B[i]].append((A[i], L[i], i))
    ends = {a for a in rails if len({bool(flag[i] & BRIDGE) for _, _, i in rails[a]}) == 2}
    abutment, level_on = set(), {}
    for a in ends:                                 # the bank 10 to 70 m behind the end tells how high they lie
        far, todo, high = {a: 0.0}, [(0.0, a)], []
        while todo:
            d, n = heapq.heappop(todo)
            if d > far[n]: continue
            if d >= 10: high.append(G[n] - .012 * d)
            for b, l, i in rails[n]:
                if not flag[i] & BRIDGE and d + l < min(far.get(b, 1e9), 70): far[b] = d + l; heapq.heappush(todo, (d + l, b))
        if high:
            h = float(np.percentile(high, 75))
            if h > G[a] + 1.2:
                for n, d in far.items():
                    if d < 45 and h - .004 * d > G[n] + .4: level_on[n] = max(level_on.get(n, -1e9), h - .004 * d)
    for n, h in level_on.items(): Y[n] = h
    for i in np.flatnonzero(track & (flag & (BRIDGE | TUNNEL) == 0)):
        if (A[i] in level_on or B[i] in level_on) and max(Y[A[i]] - G[A[i]], Y[B[i]] - G[B[i]]) > .8: abutment.add(int(i))
    print(len(level_on), "points of tracks lifted to their bridge,", len(abutment), "pieces on abutments")
    for level in sorted({int(l) for l in layer}):
        for bit in (BRIDGE, TUNNEL):
            mine = np.flatnonzero((flag & bit > 0) & (layer[W] == level)); mine_of = collections.defaultdict(list)
            for i in mine: mine_of[W[i]].append(i)
            mine_of = {w: np.array(l) for w, l in mine_of.items()}
            if not len(mine): continue
            nb = collections.defaultdict(list)
            for i in mine: nb[A[i]].append((B[i], L[i])); nb[B[i]].append((A[i], L[i]))
            inside = set(nb)
            fixed = {a for a in nb if len(nb[a]) == 1}
            other = np.ones(len(A), bool); other[mine] = False
            touched = set(A[other]) | set(B[other])
            fixed |= {a for a in nb if a in touched and all(flag[i] & bit == 0 or layer[W[i]] < level for i in touching(a, A, B, cells, P, lo) if other[i])}
            if bit == BRIDGE:                      # a fast road does not come down to the street where the map ends its bridge
                for a in fixed:
                    if a in fast_ends:
                        decks = [h for h in ground.deck_at(P[a]) if h > G[a] + 1.5]
                        near = [h for b, _ in nb[a] for h in ground.deck_at(P[b])]
                        if decks and near: h = min(decks, key=lambda h: min(abs(h - k) for k in near)); Y[a] = raised[a] = h
            dist = {a: 0.0 for a in fixed}; heap = [(0.0, a) for a in fixed]
            y = {a: Y[a] for a in nb}
            while heap:                            # distance to the nearest end
                d, a = heapq.heappop(heap)
                if d > dist[a]: continue
                for b, l in nb[a]:
                    if d + l < dist.get(b, 1e9): dist[b] = d + l; y[b] = y[a]; heapq.heappush(heap, (d + l, b))
            free = [a for a in inside if a not in fixed]
            for _ in range(400):                   # an even slope between the ends
                for a in free: y[a] = sum(y[b] / l for b, l in nb[a]) / sum(1 / l for b, l in nb[a])
            if bit == BRIDGE:
                need = []
                for i in mine:
                    c = [j for j in cells[tuple(((P[A[i]] + P[B[i]]) / 2 - lo) // CELL)] if layer[W[j]] < level]
                    d = P[B[i]] - P[A[i]]
                    if c:
                        c = np.array(c); s, hit = cross(P[A[i]], d, P[A[c]], P[B[c]] - P[A[c]])
                        for j, u in zip(c[hit], s[hit]):
                            k = ways[W[j]][1]
                            need.append((i, u, (Y[A[j]] + Y[B[j]]) / 2 + (6.8 if k in ("rail", "light_rail", "tram") else 5.8 if k in CARS else 3.6)))
                    if len(rivers):
                        s, hit = cross(P[A[i]], d, rivers[:, :2], rivers[:, 2:4] - rivers[:, :2])
                        for j, u in zip(np.flatnonzero(hit), s[hit]):
                            q = P[A[i]] + d * u
                            need.append((i, u, ground.at(q[None])[0] + (16.5 if rivers[j, 4] > 100 else 1.8)))
                lift = {}; heap = []
                for i, u, h in need:
                    for a, l in ((A[i], L[i] * u), (B[i], L[i] * (1 - u))): heapq.heappush(heap, (-(h - .02 * l), a))
                while heap:
                    h, a = heapq.heappop(heap)
                    if -h <= lift.get(a, -1e9): continue
                    lift[a] = -h
                    for b, l in nb[a]: heapq.heappush(heap, (h + .03 * l, b))
                for a in free:
                    if a in lift and lift[a] > y[a]: y[a] = max(y[a], min(lift[a], y[a] + .055 * dist.get(a, 0.0)))
                # the survey knows most decks; take the one closest to the estimate
                for a in free:
                    decks = [h for h in ground.deck_at(P[a]) if h > G[a] + 1]
                    if decks: y[a] = min(decks, key=lambda h: abs(h - y[a]))
                for _ in range(6):                 # no steps where measured and estimated parts meet
                    for a in free: y[a] = .5 * y[a] + .5 * sum(y[b] for b, _ in nb[a]) / len(nb[a])
            for a in free: Y[a] = y[a]
    for w in np.unique(W[flag & BRIDGE > 0]):      # a ramp that winds over itself climbs evenly; the decks measured there belong to other turns
        own = np.flatnonzero(W == w)
        if len(own) < 12: continue
        turn = np.diff([math.atan2(*(P[B[i]] - P[A[i]])) for i in own])
        if abs(((turn + math.pi) % (2 * math.pi) - math.pi).sum()) < math.radians(330): continue      # not round and round
        s = np.cumsum([0.0] + [L[i] for i in own]).tolist(); chain = [int(A[own[0]])] + [int(B[i]) for i in own]; used = set(own.tolist())
        for _ in (0, 1):                           # with the pieces that lead on from its ends
            while True:
                on = [i for i in touching(chain[-1], A, B, cells, P, lo) if i not in used]
                if len(on) != 1 or not flag[on[0]] & BRIDGE: break
                used.add(on[0]); s.append(s[-1] + L[on[0]]); chain.append(int(B[on[0]] if A[on[0]] == chain[-1] else A[on[0]]))
            chain.reverse(); s = [s[-1] - x for x in reversed(s)]
        print("spiral ramp", P[chain[0]].round(), "from %.1f to %.1f m, %.0f m long" % (Y[chain[0]], Y[chain[-1]], s[-1]))
        for a, x in zip(chain[1:-1], s[1:-1]): Y[a] = Y[chain[0]] + (Y[chain[-1]] - Y[chain[0]]) * x / s[-1]
    links = collections.defaultdict(list)          # go on level behind such an end until there is an embankment
    for i in np.flatnonzero(quick & (flag & (BRIDGE | TUNNEL) == 0)): links[A[i]].append((B[i], i)); links[B[i]].append((A[i], i))
    slow = set(A[~quick]) | set(B[~quick])
    walled, todo = set(), list(raised)
    while todo:
        a = todo.pop()
        for b, i in links[a]:
            h = Y[a] - .03 * L[i]
            if a in slow and a not in raised: continue
            walled.add(i)
            if h > max(Y[b], G[b] + .5) and b not in slow: Y[b] = h; todo.append(b)
    return Y, sorted(walled | abutment)


def headroom(Y, P, A, B, L, S, used, cells, lo):
    """The ground model has no underpasses: where a street passes too close below a bridge it dips by up to 3 m and a footbridge that stands alone rises by the rest.
    Decks that lie side by side must stay level with each other, so there the street dips by up to 4.5 m."""
    BRIDGES = S[:, 3] & BRIDGE > 0
    # footways and tram tracks beside a street go down with it, railways stay
    street = (S[:, 3] & (BRIDGE | TUNNEL) == 0) & ((S[:, 0] < KINDS.index("rail")) | np.isin(S[:, 0], [KINDS.index(k) for k in ("tram", "light_rail")]))
    near = collections.defaultdict(list)
    for i in np.flatnonzero(street | BRIDGES): near[A[i]].append((B[i], L[i])); near[B[i]].append((A[i], L[i]))
    dips = street & ~np.isin(S[:, 0], [KINDS.index(k) for k in FAST]) & (Y[A] > 5)      # motorways are measured well, and outside the land there are no heights
    pairs = set()
    for c in cells.values():
        c = np.array(c); low = c[dips[c]]
        for i in c[BRIDGES[c]]:
            p, d = P[A[i]], P[B[i]] - P[A[i]]
            q, e = P[A[low]], P[B[low]] - P[A[low]]
            den = d[0] * e[:, 1] - d[1] * e[:, 0]; den = np.where(np.abs(den) < 1e-9, 1e-9, den); r = q - p
            u = (r[:, 0] * e[:, 1] - r[:, 1] * e[:, 0]) / den; v = (r[:, 0] * d[1] - r[:, 1] * d[0]) / den
            for k in np.flatnonzero((u > 0) & (u < 1) & (v > 0) & (v < 1)):
                if not {A[i], B[i]} & {A[low[k]], B[low[k]]}: pairs.add((int(i), int(low[k]), float(u[k]), float(v[k])))

    M = (P[A] + P[B]) / 2; D = (P[B] - P[A]) / np.maximum(np.linalg.norm(P[B] - P[A], axis=1), .01)[:, None]

    def alone(i):
        if KINDS[S[i, 0]] in CARS or S[i, 0] >= KINDS.index("rail"): return False
        c = np.unique([j for x in (-14, 0, 14) for y in (-14, 0, 14) for j in cells.get(tuple(((M[i] + (x, y) - lo) // CELL).astype(int)), [])]).astype(int)
        c = c[BRIDGES[c] & (c != i)]
        off = M[c] - M[i]; side = np.abs(off[:, 0] * D[i, 1] - off[:, 1] * D[i, 0]); ahead = np.abs(off @ D[i])
        return not np.any((np.abs(D[c] @ D[i]) > .8) & (side > .5) & (side < 14) & (ahead < (L[c] + L[i]) / 2 + 5))

    moved = {-1: np.zeros(len(Y)), 1: np.zeros(len(Y))}     # what each point has sunk and risen so far

    def shift(i, much, way, keep):                 # moves a piece down or up by so much in all, fading out along the streets at 6 %
        far = {A[i]: 0.0, B[i]: 0.0}; todo = [(0.0, A[i]), (0.0, B[i])]; m = moved[way]
        while todo:
            d, a = heapq.heappop(todo)
            if d > far[a]: continue
            for b, l in near[a]:
                if b not in keep and d + l < min(far.get(b, 1e9), much / .06): far[b] = d + l; heapq.heappush(todo, (d + l, b))
        for a, d in far.items():
            more = much - .06 * d - m[a]
            if a not in keep and more > 0: Y[a] += way * more; m[a] += more

    for turn in range(5):
        short = []
        for i, j, u, v in pairs:
            gap = Y[A[i]] * (1 - u) + Y[B[i]] * u - Y[A[j]] * (1 - v) - Y[B[j]] * v
            want = 4.6 if KINDS[S[j, 0]] in CARS or S[j, 0] >= KINDS.index("rail") else 3.4
            if -1 < gap < want - .1: short.append((want - gap, i, j))
        if not turn: print(len(short), "underpasses too low")
        for miss, i, j in sorted(short, reverse=True):
            lone = alone(i); sunk = min(moved[-1][A[j]], moved[-1][B[j]]); dip = max(0.0, min(miss, (3.0 if lone else 4.5) - sunk))
            if dip > .05: shift(j, sunk + dip, -1, {A[i], B[i]})
            if lone and miss - dip > .05: shift(i, min(2.5, min(moved[1][A[i]], moved[1][B[i]]) + miss - dip), 1, {A[j], B[j]})
    left = [Y[A[j]] * (1 - v) + Y[B[j]] * v - Y[A[i]] * (1 - u) - Y[B[i]] * u + 2.6 for i, j, u, v in pairs]
    print(sum(0 < x < 3.6 for x in left), "of them still below 2.6 m")


def even_out(Y, P, A, B, L, S, used, terrain):
    """Takes the false hollows out of the ends of bridges and the steps out of streets that share asphalt."""
    from shapely import LineString, STRtree
    import city_terrain, street_level
    K, F, H = S[:, 0].astype(int), S[:, 3], S[:, 1] / 20
    lines = np.array([LineString((P[a], P[b])) for a, b in zip(A, B)])
    over, low = np.flatnonzero((F & BRIDGE > 0) & (F & TUNNEL == 0)), np.flatnonzero((F & (BRIDGE | TUNNEL) == 0) & (K < KINDS.index("subway")))
    under, keep = set(), set()                     # what a bridge crosses stays where headroom() has put it
    for x, y in STRtree(lines[low]).query(lines[over], predicate="crosses").T:
        i, j = over[x], low[y]
        if not {A[i], B[i]} & {A[j], B[j]}: under |= {int(A[j]), int(B[j])}; keep |= {int(A[i]), int(B[i]), int(A[j]), int(B[j])}
    ground, before = city_terrain.Terrain(terrain), Y.copy()
    print(len(street_level.to_deck(Y, P, A, B, L, K, F, ground, under)), "ends of bridges raised to the measured deck")
    print(len(street_level.fill(Y, P, A, B, L, K, F, ground, under)), "points lifted out of hollows at the ends of bridges")
    for _ in (0, 1):
        street_level.level(Y, P, A, B, L, K, H, F, used, keep, ground.at(P))
        street_level.ease(Y, A, B, L, used, before)
    print(int((np.abs(street_level.rails(Y, P, A, B, L, K, F, ground.at(P), under)) > .3).sum()), "points of railways brought onto even slopes")


def touching(a, A, B, cells, P, lo):
    return [i for i in cells[tuple(((P[a] - lo) // CELL).astype(int))] if A[i] == a or B[i] == a]


if __name__ == "__main__": main(*sys.argv[1:3])
