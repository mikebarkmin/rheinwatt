#!/usr/bin/env python3
"""Writes city/looks.bin: how the fronts of surveyed houses look where use and size alone would mislead scripts/houses.gd.

  pip install numpy scipy shapely zstandard
  python tools/build_looks.py             run it again after build_city, build_map or build_facades

The survey calls a silo, a kiosk and a bank "building for trade" and cuts big houses into slices. What stands around a
house tells more: the offline map (city/map, OpenStreetMap contributors, ODbL) and its neighbours in the survey.

"LOOK", u32 n, then for n houses sorted by id: i64 id, i32 number of the house it takes after (-1: none), u8 Houses.Look
(0: as usual), u8 storeys (0: not known).
"""
import collections, glob, gzip, json, math, os, struct
import numpy as np
import shapely
import zstandard

CITY = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "city")
LAT0, LON0, R = 51.24, 6.75, 6371000.0
KX, KZ = math.radians(1) * R * math.cos(math.radians(LAT0)), math.radians(1) * R
HOME, FLATS, OFFICE, SHOP, WORKS, CHURCH, SCHOOL, GARAGE, HOTEL, HOSPITAL, STATION, CULTURE = range(12)
L = dict(GLASS=8, DECKS=9, HOME=10, GRAND=11, POSTWAR=12, MODERN=13, RIBBON=14, CURTAIN=15, SHOP=16, WORKS=17, CHURCH=18, SCHOOL=19, GARAGE=20,
         HOTEL=21, HOSPITAL=22, STATION=23, CULTURE=24, BRICKWORK=25, VILLAGE=26, TANK=27, HALL=28, HUT=29, BOX=30, PAVILION=31)
KNOWN = 2097152
# Houses.BY_HAND: id of the house that says how all of it looks, name in OpenStreetMap or metres around
BY_HAND = {217337254935810: "Schloss Heltorf", 243407084644660: "Schloss Pesch", 123298560572848: 80, 220534431488331: "Sankt Stephanus", 273322529342460: 0, 112643558375008: 0,
           49014218900894: 0, 239950669752615: 0, 66874641208693: 0}
CANOPIES, WALLS = {510091610, 510091611}, {510091700, 510091750}
DWELL = (HOME, FLATS, OFFICE, SHOP, HOTEL)


def survey():
    """One record per house of the city pack; for its format see pack_houses in build_city.py."""
    out = []
    for f in sorted(glob.glob(CITY + "/duesseldorf/*_*.city")):
        b = open(f, "rb").read()
        s = struct.unpack("<4I", b[4:20])
        d = zstandard.ZstdDecompressor().decompress(b[20 + s[0]:], max_output_size=s[3])
        n, w, ring, roof, _ = struct.unpack("<5I", d[:20])
        at = 20

        def take(kind, count):
            nonlocal at
            a = np.frombuffer(d, kind, count, at)
            at += a.nbytes
            return a
        ids, _, size, code, use = take("<i8", n), take("<f4", n * 2), take("<f4", n * 2).reshape(-1, 2), take("<u4", n), take("<u4", n)
        r0, f0 = take("<u4", n + 1), take("<u4", n + 1)
        at += (n + 1 + w + 1) * 4 + w + -w % 4
        rings, roofs = take("<f4", ring * 2).reshape(-1, 2), take("<f4", roof * 3).reshape(-1, 3)
        for i in range(n):
            t = roofs[f0[i]:f0[i + 1]].astype(float).reshape(-1, 3, 3)
            r = rings[r0[i]:r0[i + 1]].astype(float)
            if len(r) < 3 or not len(t):
                continue
            c = np.cross(t[:, 1] - t[:, 0], t[:, 2] - t[:, 0])
            plan = np.abs(c[:, 1])
            out.append((int(ids[i]), int(code[i]), int(use[i]), r, float(size[i, 1]), float(t[:, :, 1].min() - size[i, 0]),
                        float(plan[plan > 0.97 * np.linalg.norm(c, axis=1)].sum() / max(plan.sum(), 1e-6))))
    return out


def outlines(rings):
    """Many polygons at once."""
    at = np.repeat(np.arange(len(rings)), [len(r) + 1 for r in rings])
    return shapely.buffer(shapely.polygons(shapely.linearrings(np.concatenate([np.vstack([r, r[:1]]) for r in rings]), indices=at)), 0)


def mapped():
    """Tags and outlines of buildings and of the land they stand on."""
    seen, tags, rings = set(), [], []
    for f in sorted(glob.glob(CITY + "/map/*_*.json.gz")):
        for e in json.load(gzip.open(f))["elements"]:
            t = e["tags"]
            if e["type"] == "node" or (e["type"], e["id"]) in seen or not any(k in t for k in ("building", "landuse", "man_made", "aeroway", "amenity", "leisure", "tourism")):
                continue
            seen.add((e["type"], e["id"]))
            for g in e.get("rings") or [e["geometry"]]:
                r = np.column_stack([(np.array(g[1::2]) - LON0) * KX, (LAT0 - np.array(g[::2])) * KZ])
                if len(r) > 3 and np.abs(r[0] - r[-1]).max() < 0.1:
                    tags.append(t)
                    rings.append(r[:-1])
    return tags, outlines(rings)


def around(points, reach, *what):
    """How many of `points` that are `what` lie within `reach` of each, one column per mask in `what`."""
    from scipy.spatial import cKDTree
    return [cKDTree(points[w]).query_ball_point(points, reach, return_length=True) if w.any() else np.zeros(len(points), int) for w in what]


def main():
    H = survey()
    n = len(H)
    ids, code, use = (np.array([h[k] for h in H]) for k in range(3))
    tall, eave, flat = (np.array([h[k] for h in H]) for k in (4, 5, 6))
    G = outlines([h[3] for h in H])
    area, border = shapely.area(G), shapely.length(G)
    spot = shapely.point_on_surface(G)
    at = shapely.get_coordinates(spot)
    facts = json.load(open(CITY + "/facades.json"))["houses"]
    index = {int(i): k for k, i in enumerate(ids)}
    print(n, "houses", flush=True)

    # what the map says about each
    tags, land = mapped()
    kind = [t.get("building", "") for t in tags]
    house, zone = [{} for _ in range(n)], [set() for _ in range(n)]
    for i, j in zip(*shapely.STRtree(land).query(spot, predicate="within")):
        t = tags[j]
        if kind[j]:
            if not house[i] or kind[j] != "yes": house[i] = t if not house[i] else {**house[i], **t}
        else:
            zone[i].update(t[k] for k in ("landuse", "man_made", "aeroway", "amenity", "leisure") if k in t)
    built = np.array([t.get("building", "") for t in house], dtype=object)
    is_built = lambda *w: np.isin(built, w)
    on = lambda *w: np.array([not z.isdisjoint(w) for z in zone])
    levels = np.zeros(n, int)
    for i, t in enumerate(house):
        try: levels[i] = int(float(t.get("building:levels", 0)))
        except ValueError: pass
    tan = np.where(levels > 0, eave / np.maximum(levels, 1), 0)
    levels[(tan < 2.3) | (tan > 4.8) | (levels > 60)] = 0

    # who touches whom, and how much of the smaller one's outline that takes
    a, b = shapely.STRtree(G).query(G, predicate="dwithin", distance=0.25)
    keep = a < b
    a, b = a[keep], b[keep]
    touch = shapely.length(shapely.intersection(shapely.boundary(G[a]), shapely.buffer(G[b], 0.3)))
    long = touch > 1.5
    a, b, touch = a[long], b[long], touch[long]
    print(len(a), "party walls", flush=True)
    look, host = np.zeros(n, int), np.full(n, -1)

    # rows of old town houses differ in height, the slabs of an estate do not
    block = np.isin(use, DWELL) & (tall > 8) & (area > 45) & (eave > 6)
    row = np.zeros(n, int)
    varied = np.zeros(n, bool)
    for i, j in zip(a, b):
        if block[i] and block[j]:
            row[i] += 1
            row[j] += 1
            if abs(tall[i] - tall[j]) > 0.35 and abs(eave[i] - eave[j]) > 0.15: varied[i] = varied[j] = True
    near_old, near_all = around(at, 140.0, varied & (area < 420), block)
    old = np.where(near_old >= 14, near_old / np.maximum(near_all, 1), 0)      # 0 .. 1: how much the quarter is one of closed rows
    luck = (ids * 2654435761 >> 7) % 1000 / 1000
    fact = [facts.get(str(i)) for i in ids]
    free = np.array([f is None for f in fact])
    described = np.array([f is not None and f[3] & KNOWN != 0 for f in fact])

    # --- dwellings outside the measured quarters
    m = free & np.isin(use, (HOME, FLATS)) & (eave > 9)
    storey = np.where(levels > 0, eave / np.maximum(levels, 1), 3.4)
    grand = m & (row > 0) & (eave < 21) & (flat < 0.75) & (area < 420) & (storey > 3.05) & (luck < np.clip(old * 1.5 - 0.35, 0, 0.8))
    look[m] = np.where(luck[m] < 0.3, L["MODERN"], L["POSTWAR"])
    look[grand] = L["GRAND"]
    # slices of one block look alike
    top = np.arange(n)

    def root(i):
        while top[i] != i:
            top[i] = top[top[i]]
            i = top[i]
        return i
    same = m & ~grand
    for i, j in zip(a, b):
        if same[i] and same[j] and abs(tall[i] - tall[j]) < 0.4 and abs(eave[i] - eave[j]) < 0.4: top[max(root(i), root(j))] = min(root(i), root(j))
    for i in np.flatnonzero(same):
        r = root(i)
        if r != i: host[i], look[i] = r, look[r]

    # --- trade
    works = on("industrial", "port", "quarry", "landfill", "depot", "works", "wastewater_plant", "water_works", "railway") | is_built("industrial", "warehouse", "manufacture", "hangar")
    farm = on("farmyard", "farmland", "greenhouse_horticulture", "plant_nursery", "orchard", "meadow")
    centre = on("retail") | (old > 0.45)
    trade = np.isin(use, (OFFICE, WORKS, SHOP)) & np.isin(code, (310012000, 310019998, 310012100, 310013010, 310012020, 310012040))
    desk = is_built("office", "commercial", "retail", "apartments", "hotel", "government", "public", "civic") | (levels > 2)
    m = trade & (eave >= 8.5) & ~described
    grid = np.zeros(n, bool)                     # single windows, not bands
    for i in np.flatnonzero(~free):
        f = fact[i]
        grid[i] = len(f) > 8 and f[6] > 0 and (f[8] > 0 or -f[8] * f[6] / f[7] < 0.62)
    town = m & centre & ~works
    look[m & grid | m & free & (luck < 0.35)] = L["CULTURE"]
    look[town] = L["CULTURE"]
    look[town & (area < 520) & (row > 0) & (eave < 23) & (luck < 0.62)] = L["GRAND"]
    plate = (flat > 0.6) & (area > 2500) & (tall < 24)
    look[m & (works & ~desk & free | ~centre & plate & ~desk & free)] = L["HALL"]
    look[on("exhibition_centre") & (area > 500) & (tall > 7)] = L["HALL"]
    look[(use == WORKS) & (eave >= 10) & ~described] = L["HALL"]
    # small ones in a village street are inns, shops and surgeries, not sheds
    small = trade & (eave < 8.5) & (area >= 45) & (area < 700) & ~works & ~farm & ~described & free
    look[small & (flat < 0.4)] = L["HOME"]
    look[small & (flat >= 0.4) & (tall > 5.5)] = L["POSTWAR"]
    look[small & (flat >= 0.4) & (tall <= 5.5) & (on("retail", "commercial") | (old > 0.45)) & (area > 90)] = L["SHOP"]
    look[small & is_built("retail", "supermarket", "kiosk", "shop")] = L["SHOP"]

    # --- things with a shape of their own
    parking = np.isin(code, (310012461, 310012462)) | is_built("parking")
    look[parking & (tall > 5) & (area > 250)] = L["DECKS"]
    look[parking & centre & (flat < 0.5) & (tall > 12)] = L["CULTURE"]      # hidden in a department store
    church = use == CHURCH
    look[church & (flat > 0.6) & (tall < 9) & ~is_built("church", "chapel", "cathedral")] = L["PAVILION"]
    look[church & (np.isin(code, (310013040, 310013042, 310013045, 310013046, 310013047, 310013048)) & (tall < 14)) & (flat <= 0.6) & ~is_built("church", "chapel", "cathedral")] = L["HOME"]
    station = use == STATION
    look[station & ((flat > 0.5) | (area > 1500)) & ~on("exhibition_centre")] = L["CURTAIN"]
    look[station & (area < 260) & (tall < 6) & (flat > 0.5)] = L["PAVILION"]
    field = on("aerodrome")
    look[field & (tall > 5) & (area > 120)] = L["HALL"]
    look[field & (station | is_built("transportation", "terminal", "office"))] = L["RIBBON"]
    look[(old > 0.5) & (use == HOME) & free & (row > 0) & (eave < 9) & (flat < 0.5) & (area < 220) & (luck < 0.6)] = L["VILLAGE"]
    look[on("farmyard") & np.isin(use, (HOME, FLATS)) & free & (flat < 0.4) & (at[:, 0] > 7500) & (luck < 0.5)] = L["VILLAGE"]     # farms of the Bergisches Land
    fuel = on("fuel") & np.isin(use, (WORKS, GARAGE, SHOP, OFFICE)) & (tall < 7)
    glass = (code == 310012740) | is_built("greenhouse", "greenhouse_horticulture") | on("greenhouse_horticulture") & (code == 310012000) & (tall < 7) & (area > 200)
    lift = (code == 310013094) & (tall < 9) & (area < 60) | is_built("elevator") & (area < 25) & (tall < 12)      # ways down to the underground
    glass |= lift
    look[glass & (tall < 9) | lift] = L["GLASS"]
    disc = (shapely.get_num_coordinates(G) >= 9) & (4 * math.pi * area > 0.87 * border ** 2)
    silo = np.isin(code, (510031200, 510031201, 510031205)) | is_built("silo", "storage_tank") | on("silo", "storage_tank", "gasometer")
    look[disc & (tall > 4) & (silo | works & trade | (code == 310012700) & (area > 12))] = L["TANK"]
    look[silo & (look != L["TANK"]) & (tall > 5)] = L["HALL"]
    plots = on("allotments") | is_built("allotment_house", "cabin")
    hut = (np.isin(code, (310011310, 310011311, 310011312, 310011313)) | plots) & (area < 75) & (tall < 6.5) & ~np.isin(code, list(CANOPIES | WALLS))
    look[hut] = L["HUT"]

    # --- small parts and small houses
    cars = np.isin(code, (310012460, 310012463, 310012464)) | is_built("garage", "garages")
    todo = (np.isin(use, (GARAGE, WORKS, OFFICE, CULTURE, SCHOOL, CHURCH, SHOP, HOME, FLATS)) & (look == 0) | (look == L["HALL"]) & (area < 60)
            | np.isin(look, (L["CULTURE"], L["HOME"], L["SHOP"], L["POSTWAR"], L["MODERN"])) & (area < 60) & np.isin(use, (GARAGE, WORKS, OFFICE))
            ) & (area < 90) & ~np.isin(code, list(CANOPIES | WALLS)) & ~described & ~hut & ~glass & ~silo & ~disc
    best, most = np.full(n, -1), np.zeros(n)
    for i, j, t in zip(np.concatenate([a, b]), np.concatenate([b, a]), np.concatenate([touch, touch])):
        if todo[i] and area[j] > 2.5 * area[i] and area[j] > 60 and tall[j] > 4.5 and t > most[i]: best[i], most[i] = j, t
    part = todo & (best >= 0) & (most > 0.22 * border)
    for i in np.flatnonzero(part & ~(cars & (tall < 4.5))):
        j = best[i]
        if tall[i] < 5.0 or area[i] < 14:        # a porch, a stair, a lift
            look[i], host[i] = L["BOX"], j
        else:
            look[i], host[i] = look[j], host[j] if host[j] >= 0 else j
    alone = todo & ~part
    look[alone & cars & (tall >= 5)] = L["BOX"]
    m = alone & ~cars & (np.isin(use, (GARAGE, WORKS, OFFICE, CULTURE, SCHOOL, CHURCH, SHOP)) & (area < 60) | (use == HOME) & (area < 36))
    look[m] = L["BOX"]
    look[m & (flat < 0.4) & (tall < 6) & (use != CHURCH) & (code != 310012500) & (code // 10000 == 31001)] = L["HUT"]
    look[m & (look == L["HUT"]) & centre & ~on("residential")] = L["PAVILION"]
    look[m & (use == CHURCH) & (flat < 0.4)] = L["CHURCH"]
    public = is_built("kiosk", "pavilion", "retail", "shelter", "toilets", "shop", "supermarket")
    look[alone & (tall < 6.5) & (area > 12) & (public | (np.isin(use, (CULTURE, SHOP)) | on("retail", "pedestrian", "park", "village_green") & (code == 310012000)) & (area > 28) & (flat > 0.5))] = L["PAVILION"]
    kiosk = is_built("kiosk", "pavilion") & (tall < 6.5) & (area < 400) & ~np.isin(code, list(CANOPIES))
    look[kiosk] = L["PAVILION"]
    host[kiosk] = -1
    look[fuel & (area > 28)] = L["PAVILION"]
    host[fuel & (area > 28)] = -1

    # what the pictures of the city model showed stays, but for its guesses from the use
    office = np.array([f is not None and f[0] in (14, 15, 17, 19, 20) for f in fact])
    look[~free & ~office & ~kiosk & ~hut & (look != L["BOX"]) & (look != L["CHURCH"])] = 0
    look[np.isin(code, list(CANOPIES | WALLS))] = 0
    for i, name in BY_HAND.items():
        i = index.get(i)
        if i is None: continue
        if name: near = [k for k in range(n) if (house[k].get("name") == name if isinstance(name, str) else use[k] == CULTURE and math.dist(at[i], at[k]) < name)]
        else: near = [i]
        for k in near:
            if code[k] in CANOPIES | WALLS: continue
            look[k], host[k] = 0, -1 if k == i else i
            levels[k] = 0 if use[k] == CHURCH else max(1, round(eave[k] / 3.7))
    for i in np.flatnonzero(host >= 0):
        seen = {i}
        while host[host[i]] >= 0 and host[i] not in seen:
            seen.add(host[i])
            host[i] = host[host[i]]
    use_look = (look > 0) | (host >= 0)
    give = use_look | (levels > 0) & (eave > 5) & free
    give[host[host >= 0]] = True
    order = np.flatnonzero(give)
    order = order[np.argsort(ids[order])]
    place = np.full(n, -1)
    place[order] = np.arange(len(order))
    with open(CITY + "/looks.bin", "wb") as f:
        f.write(b"LOOK" + struct.pack("<I", len(order)) + ids[order].astype("<i8").tobytes()
                + np.where(host[order] >= 0, place[host[order]], -1).astype("<i4").tobytes()
                + look[order].astype("u1").tobytes() + np.minimum(levels[order], 255).astype("u1").tobytes())
    names = {v: k for k, v in L.items()}
    print(len(order), "records;", {names.get(k, k): v for k, v in collections.Counter(look[order].tolist()).most_common()}, "; parts of others:", int((host >= 0).sum()))
    if os.environ.get("DEBUG"):
        import pickle
        pickle.dump(dict(eave=eave, flat=flat, ids=ids, look=look, host=host, old=old, varied=varied, row=row, use=use, area=area, tall=tall, at=at, levels=levels), open(os.environ["DEBUG"], "wb"))


if __name__ == "__main__":
    main()
