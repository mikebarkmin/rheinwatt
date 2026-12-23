#!/usr/bin/env python3
"""Writes city/facades.json: colour, material and shape of the fronts of single houses, for scripts/houses.gd.

  pip install osmium numpy zstandard
  python tools/fetch_city3d.py reference/city3d && python tools/facade_measure.py reference/city3d
  python tools/build_facades.py duesseldorf-regbez-latest.osm.pbf reference/city3d [--dry]

The textured 3D model of the city tells storeys, windows and colours of nearly every house (function measured). For the
style, and where the pictures show nothing, there are three more sources, the first that knows a house wins:
 1. tools/facades.txt: protected houses, each looked up on a photograph from Wikimedia Commons. Their addresses, years
    and coordinates are from the German Wikipedia's lists of protected buildings (CC BY-SA 4.0). Only what can be seen
    was noted down (colour, gable, bays); the photographs themselves are not used.
 2. OpenStreetMap (ODbL): building:colour, building:material, roof:colour and addresses. Same extract as build_map.py.
 3. The street: a house nobody has described takes after the described ones around it that are as high.

A record is [look, wall, trim, traits, roof, storeys, windows side by side, metres of front, metres of a window (negative:
broader than high)], the last four 0 where they could not be measured, look as in Houses.Look, traits as in Houses.Trait, roof "#00000000" if unknown.
"""
import collections, json, math, os, random, re, struct, sys
import numpy as np
import zstandard

HERE = os.path.dirname(os.path.abspath(__file__))
CITY = os.path.join(HERE, "..", "city")
LAT0, LON0, R = 51.24, 6.75, 6371000.0
BOX = (51.2170, 6.6950, 51.2600, 6.7850)              # the quarters left of the Rhine and the old town: south, west, north, east
QUARTERS = ("Oberkassel", "Niederkassel", "Lörick", "Heerdt")
HOME, FLATS, OFFICE, SHOP, WORKS, CHURCH, SCHOOL, GARAGE, HOTEL, HOSPITAL, STATION, CULTURE = range(12)
L_HOME, L_GRAND, L_POSTWAR, L_MODERN, L_RIBBON, L_CURTAIN = 10, 11, 12, 13, 14, 15
L_BRICK, L_VILLAGE = 25, 26
GLAZED, MANSARD = 4194304, 8388608
ARCHED, SHUTTERS, TIMBER, STONE, BRICK, GABLE, GABLE_AT, BAY, BALCONY, DORMERS, GARDEN, KNOWN = 8, 16, 64, 128, 256, 512, 4096, 16384, 131072, 524288, 1048576, 2097152
TONES = {"=": 0, "g": 1, "s": 2, "d": 3, "w": 4, "l": 5, "b": 6}
GABLES = {"-": 0, "t": 1, "c": 2, "s": 3, "r": 4, "m": 5}
BAYS = {"-": 0, "L": 1, "M": 2, "R": 3, "O": 4, "2": 5}
ROOFS = {"k": ["#4b4648", "#54504f", "#474b55", "#5a4a44"], "r": ["#a4493a", "#b0563f"]}
NAMES = {"white": "f2f1ed", "yellow": "ecd68c", "red": "a8483e", "maroon": "7c3a38", "grey": "b9babb", "gray": "b9babb", "silver": "b9bec2", "black": "3a3c40", "green": "8fa98c",
         "beige": "e6dcc2", "brown": "7a5a48", "orange": "d08a50", "blue": "8fa9c4", "lightgrey": "d2d3d3", "lightgray": "d2d3d3", "darkgrey": "6a6d72", "pink": "e2b8b8"}
VILLAGES = {"Alt-Niederkassel", "Alt-Heerdt", "Alt-Lörick", "Oberlöricker Straße", "Niederkasseler Kirchweg"}
# Front gardens as seen on the photographs.
GARDENS = {"Kaiser-Friedrich-Ring", "Kaiser-Wilhelm-Ring", "Düsseldorfer Straße", "Barmer Straße", "Columbusstraße", "Lohengrinstraße", "Salierstraße", "Glücksburger Straße", "Achillesstraße"}


def place(lat, lon):
    return math.radians(lon - LON0) * R * math.cos(math.radians(LAT0)), -math.radians(lat - LAT0) * R


def houses():
    """The measured houses of the area out of the city pack; for its format see City._unpack."""
    index = json.load(open(CITY + "/duesseldorf/index.json"))
    x0, z1 = place(BOX[0], BOX[1])
    x1, z0 = place(BOX[2], BOX[3])
    out = []
    for tx, tz in (map(int, t[:2]) for t in index["tiles"]):
        s = index["tile"]
        if tx * s > x1 or (tx + 1) * s < x0 or tz * s > z1 or (tz + 1) * s < z0:
            continue
        f = open(f"{CITY}/duesseldorf/{tx}_{tz}.city", "rb")
        assert f.read(4) == b"CITY"
        n = struct.unpack("<4I", f.read(16))
        f.seek(n[0], 1)
        d = zstandard.ZstdDecompressor().decompress(f.read(n[2]), max_output_size=n[3])
        count = np.frombuffer(d, "<i4", 5)
        at = [20]

        def cut(kind, much):
            a = np.frombuffer(d, kind, much, at[0])
            at[0] += a.nbytes
            return a
        c = int(count[0])
        ids, mid, base = cut("<i8", c), cut("<f4", c * 2).reshape(-1, 2), cut("<f4", c * 2).reshape(-1, 2)
        code, use = cut("<i4", c), cut("<i4", c)
        ring0, roof0, wall0 = cut("<i4", c + 1), cut("<i4", c + 1), cut("<i4", c + 1)
        cut("<i4", count[1] + 1)
        cut("u1", -(-int(count[1]) // 4) * 4)
        ring, roof = cut("<f4", count[2] * 2).reshape(-1, 2), cut("<f4", count[3] * 3).reshape(-1, 3)
        for i in range(c):
            r = ring[ring0[i]:ring0[i + 1]].astype(float)
            t = roof[roof0[i]:roof0[i + 1]].astype(float)
            if not (x0 < mid[i][0] < x1 and z0 < mid[i][1] < z1) or len(r) < 3 or len(t) < 3:
                continue
            p, q = t[0::3], t[1::3]
            m = np.cross(q - p, t[2::3] - p)
            size = np.linalg.norm(m, axis=1) / 2
            up = np.abs(m[:, 1]) / np.maximum(np.linalg.norm(m, axis=1), 1e-9)
            area = abs(np.dot(r[:, 0], np.roll(r[:, 1], -1)) - np.dot(r[:, 1], np.roll(r[:, 0], -1))) / 2
            out.append(dict(id=str(ids[i]), ring=r, mid=r.mean(0), use=int(use[i]), area=area, eave=float(t[:, 1].min() - base[i][0]), top=float(t[:, 1].max() - base[i][0]),
                            flat=float(size[up > 0.97].sum() / max(size.sum(), 1e-6)), steep=float(size[up < 0.75].sum() / max(size.sum(), 1e-6))))
    return out


def inside(p, r):
    a, b = r, np.roll(r, 1, axis=0)
    with np.errstate(divide="ignore", invalid="ignore"):
        hit = ((a[:, 1] > p[1]) != (b[:, 1] > p[1])) & (p[0] < (b[:, 0] - a[:, 0]) * (p[1] - a[:, 1]) / (b[:, 1] - a[:, 1]) + a[:, 0])
    return hit.sum() % 2 == 1


def far(p, r):
    if inside(p, r):
        return 0.0
    a, b = r, np.roll(r, 1, axis=0)
    d = b - a
    t = np.clip(((p - a) * d).sum(1) / np.maximum((d * d).sum(1), 1e-9), 0, 1)
    return float(np.linalg.norm(a + d * t[:, None] - p, axis=1).min())


class Find:
    """Which house stands at a point?"""
    def __init__(self, all):
        self.grid = collections.defaultdict(list)
        for h in all:
            lo, hi = (h["ring"].min(0) // 25).astype(int), (h["ring"].max(0) // 25).astype(int)
            for x in range(lo[0], hi[0] + 1):
                for z in range(lo[1], hi[1] + 1):
                    self.grid[x, z].append(h)

    def near(self, p, reach):
        k = int(math.ceil(reach / 25))
        cx, cz = int(p[0] // 25), int(p[1] // 25)
        seen = {h["id"]: h for x in range(cx - k, cx + k + 1) for z in range(cz - k, cz + k + 1) for h in self.grid.get((x, z), [])}
        return sorted(((d, h) for h in seen.values() if (d := far(np.array(p), h["ring"])) <= reach), key=lambda x: (x[0], -x[1]["area"]))


def street_of(address):
    return re.sub(r"\s+\d.*$", "", address).strip().replace("’", "'")


def described():
    """tools/facades.txt, see the head of that file."""
    for line in open(HERE + "/facades.txt", encoding="utf-8"):
        if line.strip() and not line.startswith("#"):
            address, year, lat, lon, look = line.split("|")[:5]
            yield address.strip(), year.strip(), float(lat), float(lon), look.split()


def record(look, id, garden=False):
    wall, trim, base, gable, bay, balcony, roof, flags = look
    flags = [] if flags == "." else flags.split(",")
    kind = L_BRICK if "B" in flags else (L_VILLAGE if "V" in flags else (L_POSTWAR if "P" in flags else (L_MODERN if "M" in flags else L_GRAND)))
    t = KNOWN | TONES[base] | GABLES[gable[0].lower()] * GABLE | BAYS[bay] * BAY | BAYS[balcony if balcony in "LMR-" else "M"] * BALCONY
    if gable != "-":
        t |= GABLE_AT * (3 if gable[0].isupper() else "LMR".index(gable[1]))
    for f, bit in (("a", ARCHED), ("t", TIMBER), ("p", STONE), ("b", BRICK), ("h", SHUTTERS), ("w", 2 * SHUTTERS), ("w2", 2 * SHUTTERS), ("w3", 3 * SHUTTERS)):
        if f in flags:
            t |= bit
    if kind == L_GRAND:
        t |= DORMERS
    if garden:
        t |= GARDEN
    if trim == ".":
        trim = mix(wall, "ffffff", 0.62 if "b" in flags else 0.5)
    tiles = ROOFS[roof][int(id) % len(ROOFS[roof])]
    return [kind, "#" + wall, "#" + trim, t, tiles]


def mix(a, b, t):
    return "".join("%02x" % round(int(a[i:i + 2], 16) * (1 - t) + int(b[i:i + 2], 16) * t) for i in (0, 2, 4))


def colour(text):
    text = text.strip().lower()
    if re.fullmatch(r"#[0-9a-f]{6}", text): return text[1:]
    if re.fullmatch(r"#[0-9a-f]{3}", text): return "".join(c * 2 for c in text[1:])
    return NAMES.get(text)


def openstreetmap(path):
    import osmium
    found = []

    class Take(osmium.SimpleHandler):
        def node(self, n):
            if "addr:housenumber" in n.tags and BOX[0] < n.location.lat < BOX[2] and BOX[1] < n.location.lon < BOX[3]:
                found.append((n.tags.get("addr:street", ""), n.tags["addr:housenumber"], n.location.lat, n.location.lon, {}))

        def way(self, w):
            if "building" in w.tags or "addr:housenumber" in w.tags:
                try:
                    p = [(n.lat, n.lon) for n in w.nodes]
                except osmium.InvalidLocationError:
                    return
                lat, lon = (sum(q[k] for q in p[:-1]) / max(len(p) - 1, 1) for k in (0, 1))
                if BOX[0] < lat < BOX[2] and BOX[1] < lon < BOX[3]:
                    found.append((w.tags.get("addr:street", ""), w.tags.get("addr:housenumber", ""), lat, lon, {t.k: t.v for t in w.tags}))
    Take().apply_file(path, locations=True, idx="flex_mem")
    return found


def quarters():
    out = []
    for q in json.load(open(CITY + "/map/places.json", encoding="utf-8")):
        if q["name"] in QUARTERS:
            out += [(q["name"], np.array([place(r[i], r[i + 1]) for i in range(0, len(r), 2)])) for r in q["rings"]]
    return out


class Streets:
    """Tells where the street is, by the offline map."""
    def __init__(self):
        import glob, gzip
        cells, seen = collections.defaultdict(list), set()
        for t in glob.glob(CITY + "/map/*.json.gz"):
            for e in json.load(gzip.open(t))["elements"]:
                if e["type"] != "way" or e["id"] in seen or e["tags"].get("highway") not in ("primary", "secondary", "tertiary", "residential", "living_street", "unclassified", "pedestrian"): continue
                seen.add(e["id"])
                g = [place(*p) for p in zip(e["geometry"][::2], e["geometry"][1::2])]
                name = plain(e["tags"].get("name", ""))
                for p, q in zip(g, g[1:]):
                    for x in range(int(min(p[0], q[0]) // 50), int(max(p[0], q[0]) // 50) + 1):
                        for z in range(int(min(p[1], q[1]) // 50), int(max(p[1], q[1]) // 50) + 1): cells[x, z].append((*p, *q, name))
        self.cells = cells

    def towards(self, mid, name=""):
        """Unit vector from here to the street of that name, or to the nearest one. None: there is none."""
        x, z = int(mid[0] // 50), int(mid[1] // 50)
        near = [s for i in (-1, 0, 1) for j in (-1, 0, 1) for s in self.cells.get((x + i, z + j), ())]
        if not near: return None
        a = np.array([s[:4] for s in near])
        p, d = a[:, :2], a[:, 2:] - a[:, :2]
        t = np.clip(((mid - p) * d).sum(1) / np.maximum((d * d).sum(1), 1e-9), 0, 1)
        v = p + d * t[:, None] - mid
        far = np.linalg.norm(v, axis=1)
        k = (far * np.where([name != "" and s[4] == plain(name) for s in near], 0.4, 1.0)).argmin()
        return v[k] / far[k] if far[k] > 0.5 else None


def plain(name):
    name = name.lower().replace("’", "").replace("'", "").replace("-", " ").strip()
    return re.sub(r"(str\.|strasse)$", "straße", name)


def main(pbf, dry, model=None):
    all = houses()
    find = Find(all)
    by_id = {h["id"]: h for h in all}
    areas = quarters()
    for h in all:
        h["quarter"] = next((n for n, r in areas if inside(h["mid"], r)), "")
    marks = openstreetmap(pbf)
    for street, number, lat, lon, tags in sorted(marks, key=lambda m: bool(m[4])):
        near = find.near(place(lat, lon), 6.0)
        if near:
            h = near[0][1]
            if street: h.setdefault("street", street); h.setdefault("numbers", set()).add(number.lower())
            if near[0][0] == 0.0: h.setdefault("tags", {}).update(tags)

    rows(all, find)

    # 1. the described houses
    known, agree, differ, lost = {}, 0, [], []
    for address, year, lat, lon, look in described():
        near = [(d, h) for d, h in find.near(place(lat, lon), 12.0) if h["use"] != GARAGE and h["area"] > 25]
        if not near:
            lost.append(address)
            continue
        street = street_of(address)
        numbers = set()
        for a, b in re.findall(r"(\d+[a-z]?)(?:\s*[–-]\s*(\d+))?", address[len(street):]):
            numbers.add(a)
            if b: numbers.update(str(n) for n in range(int(re.sub(r"\D", "", a)), int(b) + 1, 2))
        hit = [near[0][1]] if near[0][0] < 12.0 else []
        for d, h in find.near(place(lat, lon), 60.0):           # an address OpenStreetMap knows as well
            if h.get("street", "").replace("’", "'") == street and h["numbers"] & numbers and h["use"] != GARAGE and h not in hit:
                if not (hit[0].get("numbers", set()) & numbers and hit[0].get("street", "").replace("’", "'") == street) or len(numbers) > 1: hit.append(h)
        first = hit[0]
        if "street" in first:
            if first["street"].replace("’", "'") == street and first["numbers"] & numbers: agree += 1
            else: differ.append((address, first["street"], sorted(first["numbers"])))
            if len(hit) > 1 and len(numbers) == 1: hit = hit[1:2]           # the address wins over the point
        for h in hit:
            known[h["id"]] = record(look, h["id"], street in GARDENS)
            h["year"] = year
            h.setdefault("street", street)
    print(f"described: {len(known)} houses; address in OpenStreetMap agrees for {agree}, differs for {len(differ)}, not found {lost}")
    for d in differ: print("  ", d)

    # 2. what OpenStreetMap tells
    out = dict(known)
    told = 0
    for h in all:
        t = h.get("tags", {})
        wall = colour(t.get("building:colour", ""))
        stuff = t.get("building:material", "")
        if h["id"] in out or not (wall or stuff) or h["use"] in (CHURCH, GARAGE):
            continue
        rng = random.Random(int(h["id"]))
        brick = stuff in ("brick", "bricks")
        if stuff == "glass" or h["use"] == OFFICE: look = L_CURTAIN if stuff == "glass" else L_RIBBON
        elif h["use"] == SHOP or h["use"] > SHOP: continue
        elif h["quarter"] == "Oberkassel" and h["steep"] > 0.1 and h["eave"] > 8: look = L_GRAND
        elif h["eave"] < 7 and h["flat"] < 0.5: look = L_VILLAGE if h.get("street") in VILLAGES else L_HOME
        else: look = L_MODERN if h["flat"] > 0.5 else L_POSTWAR
        wall = wall or (rng.choice(["8a4e42", "9c5a47", "7f4b40"]) if brick else rng.choice(["f2f0ea", "ece6d8"]))
        roof = colour(t.get("roof:colour", ""))
        out[h["id"]] = [look, "#" + wall, "#" + mix(wall, "ffffff", 0.6), KNOWN | (BRICK if brick else 0), "#" + roof if roof else "#00000000"]
        told += 1
    print("told by OpenStreetMap:", told)

    # 3. the neighbours
    examples = [by_id[i] for i in known]
    count = collections.Counter()
    for h in sorted(all, key=lambda h: h["id"]):
        if h["id"] in out or not h["quarter"] or h["use"] not in (HOME, FLATS, OFFICE, SHOP, HOTEL) or h["area"] < 30 or h["eave"] < 2.6:
            continue
        r = guess(h, examples, known, random.Random(int(h["id"])))
        if r:
            out[h["id"]] = r
            count[h["quarter"], r[0]] += 1
    print("after their neighbours:", sorted(count.items()))
    # 4. what the textured city model shows
    if model: measured(model, all, out, known)
    if not dry:
        text = ",\n".join(f'"{i}": {json.dumps(r, separators=(",", ":"))}' for i, r in sorted(out.items(), key=lambda x: int(x[0])))
        with open(CITY + "/facades.json", "w") as f:
            f.write('{"version": 1, "credit": "Protected buildings: German Wikipedia (CC BY-SA 4.0). Colours and materials also from OpenStreetMap contributors (ODbL). Storeys, windows and colours measured in the textured 3D city model: Landeshauptstadt Düsseldorf, Vermessungs- und Katasteramt (dl-de/zero-2-0)",\n"houses": {\n' + text + "\n}}\n")
        print(len(out), "houses,", os.path.getsize(CITY + "/facades.json") // 1024, "KB")


def usable(s):
    """Can the windows of this side be counted?"""
    return bool(s.get("columns")) and s["smear"] < 0.3 and s["score"] > 0.2 and s["agree"] >= 0.5 and s["contrast"] > 0.2 and 1.1 < s["wide"] / s["columns"] < 8 and s["hidden"] < 2


def hexa(c):
    return "#" + "".join("%02x" % int(round(min(max(v, 0), 1) * 255)) for v in c)


def lively(c, by=1.18):
    """A little more colour than the haze leaves; what is nearly white stays so."""
    m = float(np.mean(c))
    return np.clip(m + (np.array(c) - m) * by, 0.05, 0.97)


def plain_look(h, storey):
    """The style of a house nobody described: by use, height of the storeys and kind of roof."""
    use, eave = h["use"], h["eave"]
    if use in (HOME, FLATS):
        if h["area"] < 28 and h["top"] < 4: return 20
        if h["quarter"] in ("Oberkassel", "") and storey >= 3.35 and eave > 7.5 and h["steep"] > 0.05: return L_GRAND
        if eave < 7.2 and h["flat"] < 0.6: return L_HOME
        return L_MODERN if h["flat"] > 0.6 and storey > 2.95 else (L_POSTWAR if eave > 5.5 else L_HOME)
    if use == OFFICE: return L_RIBBON
    if use == SHOP: return 16 if eave < 8.5 else L_POSTWAR
    return {WORKS: 17 if eave <= 12.5 else 19, CHURCH: 18, 6: 19, GARAGE: 20 if eave < 5 else 17, HOTEL: 21, 9: 22, 10: 23, 11: 24}[use]


def measured(folder, all, out, known):
    """Lays the numbers of tools/facade_measure.py over the guesses. What somebody described keeps its colours and style."""
    import facade_colours as fc
    D = json.load(open(folder + "/measured.json"))
    by_id = {h["id"]: h for h in all}
    fc.prepare(D, {i: h["mid"] for i, h in by_id.items()})
    rgb = lambda t: np.array([int(t[k:k + 2], 16) / 255 for k in (1, 3, 5)])
    paint = fc.Colours(D, {i: rgb(r[1]) for i, r in known.items()})
    told = {i for i, r in out.items() if r[3] & KNOWN}
    n = collections.Counter()
    for i, e in D.items():
        h = by_id.get(i)
        if h is None: continue
        area = h["quarter"] or "around"
        s = e["sides"][0]
        n[area, "houses"] += 1
        storeys = s["fits"] if s.get("fits") else (s["storeys"] if s.get("score", 0) > 0.5 and s["smear"] < 0.3 else 0)
        if not storeys and e["table"] > 0 and 2.3 < h["eave"] / e["table"] < 5.2: storeys = e["table"]
        each = h["eave"] / storeys if storeys else 3.0
        made = i in told
        if i in out: r = out[i][:5]
        else: r = [plain_look(h, each), "#e8e2d3", "#f4f3ef", 0, "#00000000"]
        t = r[3]
        if not made and h["use"] in (HOME, FLATS) and r[0] in (L_GRAND, L_POSTWAR, L_MODERN, L_HOME) and storeys:
            look = plain_look(h, each)                     # the height of a storey tells the age better than luck
            if look != r[0]:
                if L_GRAND in (look, r[0]): t = DORMERS if look == L_GRAND else 0
                r[0] = look
        # colours
        got = paint.wall(e)
        if got and i not in known:
            c, trust, side = got
            brick = fc.is_brick(side["rel_wall"], side["sunny"], 0.58 if h["quarter"] in ("Heerdt", "Lörick", "Niederkassel") else 0.5)
            n[area, "colour"] += 1
            if brick: c = fc.brick(side["rel_wall"])
            elif not side["sunny"]:                        # described plaster in the shade was this much paler and warmer
                dull = float(np.clip((0.80 - c.mean()) / 0.2, 0, 1))
                c = np.clip(lively(c, 1 + 0.4 * dull) + 0.11 * dull, 0, 0.97)
            r[1] = hexa(c if brick else lively(c))
            t = t & ~BRICK | (BRICK if brick else 0)
            r[2] = hexa(np.clip(c + (1 - c) * (0.72 if brick else 0.6), 0, 0.97))
            t &= ~7
            if side["rel_ground"] and side["green"] < 0.25 and h["eave"] > 5:
                g = paint.true(side["rel_ground"], side["sunny"])
                off = g - c
                if np.abs(off).mean() > 0.12 and not (brick and g.mean() < 0.62):                # the ground floor is something else
                    base = 6 if fc.is_brick(side["rel_ground"], side["sunny"]) and not brick else (3 if g.mean() < 0.42 else (4 if g.mean() > 0.84 and g.max() - g.min() < 0.1 else (2 if g[0] - g[2] > 0.12 else (1 if off.mean() < 0 or brick else 4))))
                    if g.mean() < 0.42 and g.mean() < c.mean() - 0.3 and not side["sunny"]: base = 5     # rather shadow than paint
                    t |= base
                    n[area, "ground floor"] += 1
        if e["tiles"] and h["flat"] < 0.7 and (i not in known or out[i][4] == "#00000000"):
            c = np.array(e["tiles"]) / 255
            m = float(c.mean())
            red = c[0] - c[2] > 0.045 and c[0] - c[1] > 0.02      # tiles; the rest is slate, tar and grey tiles, bluish in the haze
            if not red: c[1] = min(c[1], (c[0] + c[2]) / 2)
            r[4] = hexa(lively(np.clip(c * (np.interp(m, [0.2, 0.3, 0.4, 0.6], [0.24, 0.29, 0.40, 0.55]) / max(m, 0.05)), 0, 0.8), 2.3 if red else 0.8))
            n[area, "roof"] += 1
        # storeys and windows
        columns, wide, pane = 0, 0.0, 0.0
        if storeys:
            n[area, "storeys"] += 1
            band = s.get("band")
            slate = band and s["wall"] and np.mean(band) < 0.62 * np.mean(s["wall"]) and np.mean(band) < 125 and s["tall"] / storeys > 3.6 and h["quarter"] == "Oberkassel"
            t &= ~MANSARD
            if slate and h["eave"] / (storeys + 1) > 2.6: storeys += 1; t |= MANSARD | DORMERS
        if usable(s) and r[0] not in (17, 18, 20):
            n[area, "windows"] += 1
            columns, wide = s["columns"], round(s["wide"], 1)
            pitch = wide / columns
            pane = float(np.clip(np.median([w for _, w in s["axes"]]) - 0.1, 0.55, min(pitch * 0.82, 4.0)))
            if s.get("high") and s["high"] < pane * 0.8: pane = -pane
            pane = round(pane, 1)
        up = [u for u in s.get("upper", []) if u[2] > 1.0]
        if up and r[0] in (L_GRAND, L_BRICK, L_POSTWAR, L_VILLAGE) and s["smear"] < 0.3:
            big = [u for u in up if u[1] > 2.6 and u[2] > 2.4 and u[1] < s["wide"] * 0.75 and not u[4]]
            if r[0] == L_GRAND and i not in known:
                t &= ~(GABLE * 7 | GABLE_AT * 3)
                if big:
                    u = max(big, key=lambda u: u[1] * u[2])
                    at = 0 if u[0] < s["wide"] * 0.36 else (2 if u[0] > s["wide"] * 0.64 else 1)
                    t |= GABLE * (1 if u[3] < 0.35 else (5 if u[3] < 0.7 else 4)) | GABLE_AT * at
                    n[area, "gable"] += 1
            if any(u[1] < 3.5 for u in up): t |= DORMERS
        elif r[0] == L_GRAND and i not in known and s["smear"] < 0.3 and s["cover"] > 0.8 and not s.get("upper"):
            t &= ~(GABLE * 7 | GABLE_AT * 3)
        if s.get("glazed", 0) > 0.42 and s["glazed_up"] < 0.3 and storeys > 1 and s["green"] < 0.2 and s["smear"] < 0.2 and h["use"] in (HOME, FLATS, OFFICE, SHOP) and h["eave"] > 8.5:
            t |= GLAZED
            n[area, "shop windows"] += 1
        r[3] = t
        out[i] = r + [storeys, columns, wide, pane]
    for a in sorted({k[0] for k in n}): print("measured,", a + ":", ", ".join(f"{k[1]} {v}" for k, v in sorted(n.items(), key=lambda x: -x[1]) if k[0] == a))


def rows(all, find):
    """Houses that touch form a row; notes its members' first id, its length and how deep and long the house is."""
    top = {h["id"]: h["id"] for h in all}

    def root(i):
        while top[i] != i: i = top[i]
        return i
    big = {h["id"]: h for h in all if h["use"] in (HOME, FLATS, OFFICE, SHOP) and h["area"] > 40 and h["eave"] > 4.5}
    for h in big.values():
        for p, q in zip(h["ring"], np.roll(h["ring"], -1, axis=0)):
            if np.linalg.norm(q - p) < 3: continue
            for d, o in find.near((p + q) / 2, 0.4):
                if o is not h and o["id"] in big: top[max(root(o["id"]), root(h["id"]))] = min(root(o["id"]), root(h["id"]))
    size = collections.Counter(root(i) for i in big)
    for h in all:
        h["row"] = root(h["id"])
        h["mates"] = size[h["row"]]
        e = np.roll(h["ring"], -1, axis=0) - h["ring"]
        k = np.linalg.norm(e, axis=1).argmax()
        u = e[k] / max(np.linalg.norm(e[k]), 1e-6)
        a, b = h["ring"] @ u, h["ring"] @ np.array([-u[1], u[0]])
        h["long"], h["deep"] = sorted((np.ptp(a), np.ptp(b)), reverse=True)


def guess(h, examples, known, rng):
    """A front for a house nobody has described, or None to leave it to houses.gd."""
    street = h.get("street", "")
    near = [(float(np.linalg.norm(e["mid"] - h["mid"])), e) for e in examples]
    near = [(d * (0.5 if e.get("street") == street else 1.0), e) for d, e in near if d < 160]
    alike = sorted(((d + 14 * abs(e["eave"] - h["eave"]), e) for d, e in near if abs(e["eave"] - h["eave"]) < 4.5), key=lambda x: x[0])[:6]
    village = street in VILLAGES or not street and h["quarter"] == "Niederkassel" and h["mid"][1] < 60 and h["mid"][0] < 330 and h["mid"][0] > -80
    if village and h["eave"] < 7.5 and h["flat"] < 0.6 and h["use"] in (HOME, FLATS, SHOP):
        brick = rng.random() < 0.45
        wall = rng.choice(["8a5a48", "7a4a3e", "9a6650"]) if brick else rng.choice(["f4f2ec", "f2ecdc", "eee6d2", "f0f0ee"])
        t = (BRICK if brick else 0) | (rng.choice([1, 1, 2, 3]) * SHUTTERS if rng.random() < 0.45 else 0) | (TIMBER if rng.random() < 0.12 else 0) | (3 if not brick and rng.random() < 0.3 else 0)
        return [L_VILLAGE, "#" + wall, "#" + ("f1efe9" if brick or rng.random() < 0.7 else "5a4a42"), t, rng.choice(["#5a4640", "#8a4a3c", "#4d4a4e", "#6b4a40"])]
    if alike and alike[0][1]["id"] in known and known[alike[0][1]["id"]][0] == L_BRICK and alike[0][0] < 70 and h["use"] in (HOME, FLATS):
        return list(known[alike[0][1]["id"]][:3]) + [BRICK, known[alike[0][1]["id"]][4]]
    if h["use"] in (HOME, FLATS) and (h["quarter"] != "Oberkassel" or len(alike) < 2) and 7.0 < h["eave"] < 14.5 and h["flat"] < 0.35 and h["mates"] < 9 and 8 < h["deep"] < 15 and h["long"] > 11:
        block = random.Random(int(h["row"]))            # estates of the 1930s to 50s: long blocks on lawns, all of a row alike
        brick = block.random() < (0.65 if h["quarter"] == "Heerdt" or street == "Hansaallee" else 0.5)
        wall = block.choice(["96523f", "a05a45", "8c4c3c"]) if brick else block.choice(["efe9da", "ece0c4", "e6e4de", "e9d9b6", "dfe3df"])
        return [L_BRICK if brick else L_POSTWAR, "#" + wall, "#f1efe9", (BRICK if brick else 0) | DORMERS | BALCONY * 2, block.choice(["#5a4a42", "#6a4f45", "#54504f"])]
    if h["quarter"] != "Oberkassel" or len(alike) < 2 or h["eave"] < 5.5 or h["area"] > 900:
        return None
    old = 0.85 if h["steep"] > 0.12 else (0.12 if h["flat"] > 0.7 else 0.62)
    if h["use"] == OFFICE and h["area"] > 450: old *= 0.5
    if rng.random() > old:                              # filled in after the war: plain, light, broad windows
        wall = rng.choice(["ece8de", "e4ddcd", "f0eee8", "d9d6cf", "e9dfc4", "9a6450"])
        return [L_MODERN if h["flat"] > 0.6 else L_POSTWAR, "#" + wall, "#f4f3ef", BRICK if wall == "9a6450" else 0, "#00000000"]
    if street == "Luegallee" and rng.random() < 0.45:   # red-brown brick over sandstone, with bays and loggias (a photograph of the street)
        return [L_GRAND, rng.choice(["#8a5442", "#94604a", "#7c4a3c"]), "#d6c096", 2 | BRICK | rng.choice([1, 2, 4]) * BAY | rng.choice([1, 2, 3]) * BALCONY | DORMERS | rng.choice([0, 1, 1, 3]) * GABLE | GABLE_AT, rng.choice(ROOFS["k"])]
    a, b, c = (known[rng.choice(alike)[1]["id"]] for _ in range(3))     # colours from one, shapes from others
    if a[0] != L_GRAND: a = [L_GRAND, "#efe9da", "#f7f4ec", 0, a[4]]
    t = a[3] & (7 | BRICK | STONE) | b[3] & (ARCHED | GABLE * 7 | GABLE_AT * 3) | c[3] & (BAY * 7 | BALCONY * 3) | DORMERS
    if b[0] != L_GRAND or h["steep"] < 0.05 and h["top"] - h["eave"] < 3: t &= ~(GABLE * 7 | GABLE_AT * 3)
    if t & (GABLE * 7) and rng.random() < 0.35: t &= ~(GABLE * 7 | GABLE_AT * 3)      # the listed ones are the showy ones
    if street in GARDENS: t |= GARDEN
    wall = mix(a[1][1:], rng.choice(["ffffff", "e8d8b8", "d8d8dc"]), rng.uniform(0.05, 0.22))
    if t & BRICK: wall = a[1][1:]
    return [L_GRAND, "#" + wall, a[2], t, rng.choice(ROOFS["k"] + ROOFS["r"][:1])]


if __name__ == "__main__":
    names = [a for a in sys.argv[1:] if not a.startswith("-")]
    main(names[0], "--dry" in sys.argv, names[1] if len(names) > 1 else None)
