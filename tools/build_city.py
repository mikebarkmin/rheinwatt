#!/usr/bin/env -S uv run --script
# /// script
# requires-python = ">=3.11"
# dependencies = ["numpy", "lxml", "pillow", "pyproj", "shapely", "mapbox-earcut", "scipy", "zstandard"]
# ///
"""Builds the offline city pack (city/duesseldorf) from NRW open data.

  uv run --script tools/build_city.py            everything; carries on where it was stopped
  ... --tiles 341_5678 [...] --out DIR           only these 1 km tiles (for trying things out)
  ... --extend OLDDIR                            AREA has grown: take what OLDDIR has and fetch only the rest
  ... --keep                                     keep the converted tiles, to pack again quickly

Buildings: 3D-Gebäudemodell LoD2, ground: DGM1, both Geobasis NRW,
Datenlizenz Deutschland - Zero - Version 2.0 (https://www.govdata.de/dl-de/zero-2-0).

Each 1 km tile is downloaded, converted into the cache and its raw file deleted. At the end all of
them are sorted into 1024 m tiles of city metres (see `to_city`). scripts/city.gd reads the result;
`pack_tile` below describes the format.
"""
import argparse, collections, hashlib, json, math, os, pickle, re, shutil, struct, sys, time, urllib.request
from multiprocessing import Pool
from pathlib import Path

import mapbox_earcut as earcut
import numpy as np
import pyproj
import shapely
import zstandard
from lxml import etree
from PIL import Image
from scipy import ndimage
from shapely.geometry import MultiPolygon, Polygon

BASE = "https://www.opengeodata.nrw.de/produkte/geobasis/"
LOD2 = BASE + "3dg/lod2_gml/lod2_gml/"
DGM = BASE + "hm/dgm1_tiff/dgm1_tiff/"
LAT0, LON0, R = 51.24, 6.75, 6371000.0
AREA = (6.565, 51.176, 6.975, 51.362)    # lon, lat, lon, lat: Düsseldorf's north, Meerbusch, Ratingen
TILE, STEP = 1024, 4                     # metres: side of a packed tile, ground grid
N = TILE // STEP
Q = 64.0                                 # houses are rounded to 1/64 m, which float32 holds exactly
KX = math.radians(1) * R * math.cos(math.radians(LAT0))
KZ = math.radians(1) * R
HOME, FLATS, OFFICE, SHOP, WORKS, CHURCH, SCHOOL, GARAGE, HOTEL, HOSPITAL, STATION, CULTURE = range(12)

_to_geo = pyproj.Transformer.from_crs(25832, 4258, always_xy=True)
_to_utm = pyproj.Transformer.from_crs(4258, 25832, always_xy=True)


def to_city(e, n):
    lon, lat = _to_geo.transform(e, n)
    return (np.asarray(lon) - LON0) * KX, -(np.asarray(lat) - LAT0) * KZ


def to_utm(x, z):
    return _to_utm.transform(np.asarray(x) / KX + LON0, LAT0 - np.asarray(z) / KZ)


# --- what a building is used for

# ALKIS building function (the four digits after 31001_), first match counts
USES = [
    ((1010, 1010), HOME), ((1020, 1024), FLATS), ((1025, 1025), HOTEL), ((1110, 1110), FLATS), ((1121, 1122), FLATS),
    ((1100, 1123), SHOP), ((1130, 1131), FLATS), ((1210, 1223), HOME), ((1310, 1313), GARAGE),
    ((2010, 2010), SHOP), ((2020, 2040), OFFICE), ((2050, 2056), SHOP), ((2060, 2060), CULTURE), ((2070, 2072), HOTEL),
    ((2073, 2074), GARAGE), ((2080, 2083), SHOP), ((2090, 2095), CULTURE), ((2160, 2160), OFFICE), ((2310, 2310), SHOP),
    ((2320, 2320), FLATS), ((2412, 2412), GARAGE), ((2460, 2464), GARAGE), ((2612, 2612), GARAGE), ((2723, 2723), GARAGE),
    ((2100, 2999), WORKS), ((3020, 3024), SCHOOL), ((3030, 3038), CULTURE), ((3044, 3044), CULTURE), ((3040, 3048), CHURCH),
    ((3050, 3053), HOSPITAL), ((3054, 3054), WORKS), ((3060, 3063), CULTURE), ((3064, 3064), FLATS), ((3065, 3065), SCHOOL),
    ((3066, 3066), FLATS), ((3072, 3072), WORKS), ((3073, 3073), FLATS), ((3074, 3074), WORKS), ((3070, 3075), OFFICE),
    ((3080, 3082), CHURCH), ((3090, 3098), STATION), ((3100, 3100), FLATS), ((3210, 3230), WORKS), ((3242, 3242), HOSPITAL),
    ((3200, 3299), CULTURE), ((3000, 3019), OFFICE)]


# Pylons, wind turbines and cranes: the survey fills their outline to the top, which is no house
MASTS = {510021220, 510021250, 510021251, 510021260, 510021280, 510021330, 510021331, 510021332, 510021333}


def use_of(code: int, area: float, high: float) -> int:
    """`high` is the mean height of the roof. The two commonest codes just say "somebody lives here"
    and "somebody works here", so size has to tell the rest."""
    group, kind = divmod(code, 10000)
    if group == 31001:
        if kind == 1000:
            if area < 36 or high < 3.6 and area < 70:
                return GARAGE
            return FLATS if high >= 9.5 or area >= 300 and high >= 7 else HOME
        if kind in (2000, 9998, 0):
            if high < 4.5 and area < 70 or area < 25:
                return GARAGE
            return OFFICE if high >= 10 else WORKS
        for (a, b), use in USES:
            if a <= kind <= b:
                return use
    if code == 510011002:
        return CHURCH
    if group == 51006 and area > 400:
        return CULTURE
    return WORKS if group in (51001, 51002, 51003) else GARAGE     # canopies, walls, monuments: no windows


# --- one 1 km tile of buildings

B, G = "{http://www.opengis.net/citygml/building/1.0}", "{http://www.opengis.net/gml}"


def read_gml(path, count):
    """[[gml id, [solid, ...]], ...]; a solid is [code, {Wall|Roof|Ground: [[ring, ...], ...]}] with rings as (n, 3) arrays x, z, y."""
    out, rings = [], []
    for _, el in etree.iterparse(str(path), tag=B + "Building", huge_tree=True):
        solids = []
        code = _code(el, 0)
        for s in [el] + el.findall(f"{B}consistsOfBuildingPart/{B}BuildingPart"):
            faces = collections.defaultdict(list)
            for bound in s.findall(B + "boundedBy"):
                for surface in bound:
                    kind = etree.QName(surface).localname.removesuffix("Surface")
                    for poly in surface.iter(G + "Polygon"):
                        face = []
                        for ring in poly.iter(G + "LinearRing"):
                            text = ring.findtext(G + "posList")
                            pts = np.array(text.split(), float).reshape(-1, 3)[:-1]
                            if len(pts) >= 3:
                                face.append(len(rings))
                                rings.append(pts)
                            elif not face:
                                break
                        if face:
                            faces[kind].append(face)
            if faces:
                solids.append([_code(s, code), faces])
            elif s is not el or len(el.findall(B + "consistsOfBuildingPart")) == 0:
                count["without faces"] += 1
        if solids:
            out.append([el.get(G + "id"), solids])
        el.clear()
        parent = el.getparent()
        while parent is not None and parent.getprevious() is not None:
            del parent.getparent()[0]
    if rings:        # one projection call for the whole tile
        flat = np.concatenate(rings)
        x, z = to_city(flat[:, 0], flat[:, 1])
        flat = np.column_stack([x, z, flat[:, 2]])
        rings = np.split(flat, np.cumsum([len(r) for r in rings])[:-1])
    for _, solids in out:
        for s in solids:
            for kind in s[1]:
                s[1][kind] = [[rings[i] for i in f] for f in s[1][kind]]
    return out


def _code(el, default):
    m = re.fullmatch(r"\s*(\d{5})_(\d{4})\s*", el.findtext(B + "function") or "")
    return int(m[1] + m[2]) if m else default


def normal(ring):
    """Newell's normal in (x, y up, z); its length is twice the area."""
    p = ring[:, [0, 2, 1]] - ring[0, [0, 2, 1]]
    return np.cross(p, np.roll(p, -1, 0)).sum(0)


def triangles(face, count):
    """Triangles (n, 3, 3) as x, y, z of a roof face, holes cut out, facing the way the face does."""
    n = normal(face[0])
    size = np.linalg.norm(n)
    if size < 0.02:
        count["sliver roofs"] += 1
        return np.zeros((0, 3, 3))
    n /= size
    pts = np.round(np.concatenate(face) * Q) / Q
    p = pts[:, [0, 2, 1]]
    drop = int(np.argmax(np.abs(n)))
    flat = np.delete(p, drop, 1)
    t = earcut.triangulate_float64(flat, np.cumsum([len(r) for r in face]).astype(np.uint32)).reshape(-1, 3)
    if not len(t):
        count["roofs not triangulated"] += 1
        return np.zeros((0, 3, 3))
    tri = p[t]
    c = np.cross(tri[:, 1] - tri[:, 0], tri[:, 2] - tri[:, 0])
    back = c @ n < 0
    tri[back] = tri[back][:, [0, 2, 1]]
    longest = np.linalg.norm(tri - np.roll(tri, -1, 1), axis=2).max(1)
    return tri[np.linalg.norm(c, axis=1) > np.maximum(0.004, longest * 0.03)]      # needles under 3 cm


class Wall:
    """An upright face as a polygon in its own plane: s to the right as seen from outside, and height."""
    __slots__ = ("n", "r", "d", "poly", "house", "blind")

    def __init__(self, n, d, poly, house):
        self.n, self.d, self.poly, self.house, self.blind = n, d, poly, house, 0
        self.r = np.array([n[1], -n[0]])     # up x n, in x and z

    def ends(self):
        a, _, b, _ = self.poly.bounds
        o = self.n * self.d
        return o + self.r * a, o + self.r * b


def polys(g):
    return [p for p in shapely.get_parts(g) if p.geom_type == "Polygon" and p.area > 0.02]


def walls_of(faces, house, count):
    """Walls of one house; pieces lying in one plane and touching become one wall."""
    found = []
    odd = []
    for face in faces:
        n = normal(face[0])
        size = np.linalg.norm(n)
        if size < 0.02:
            count["sliver walls"] += 1
            continue
        n /= size
        if abs(n[1]) > 0.02:                 # leaning: keep it as it is
            odd.append(face[0][:, [0, 2, 1]])
            continue
        found.append((size, np.array([n[0], n[2]]) / math.hypot(n[0], n[2]), face))
    found.sort(key=lambda f: -f[0])
    planes = []
    for _, n, face in found:
        for pn, pd, members in planes:
            if pn @ n > 0.9998 and np.abs(face[0][:, :2] @ pn - pd).max() < 0.05:
                members.append(face)
                break
        else:
            planes.append((n, float((face[0][:, :2] @ n).mean()), [face]))
    out = []
    for n, d, members in planes:
        r = np.array([n[1], -n[0]])
        flat = [shapely.make_valid(Polygon(np.column_stack([f[0][:, :2] @ r, f[0][:, 2]]))) for f in members]
        whole = shapely.union_all(flat, grid_size=0.005) if len(flat) > 1 else flat[0]
        for p in polys(whole):
            count["walls with holes"] += len(p.interiors) > 0
            p = Polygon(p.exterior).simplify(0.02)
            if min(p.bounds[2] - p.bounds[0], p.bounds[3] - p.bounds[1]) < 0.05:
                count["sliver walls"] += 1
                continue
            out.append(Wall(n, d, p, house))
    return out, odd


def hide(walls, count):
    """Drops walls that stand completely against a neighbour and marks party walls showing above one."""
    lines = [shapely.linestrings(np.array(w.ends())) for w in walls]
    tree = shapely.STRtree(lines)
    near = collections.defaultdict(list)
    for i, j in zip(*tree.query(lines, predicate="dwithin", distance=0.06)):
        a, b = walls[i], walls[j]
        if a.n @ b.n < -0.9995 and max(abs(e @ a.n - a.d) for e in b.ends()) < 0.06:
            near[i].append(j)
    gone = set()
    for i, others in near.items():
        a = walls[i]
        covers, strangers = [], []
        for j in others:
            b = walls[j]
            q = shapely.get_coordinates(b.poly)      # b's plane coordinates run the other way
            at = b.n * b.d + q[:, :1] * b.r
            p = Polygon(np.column_stack([at @ a.r, q[:, 1]])).buffer(0.04, join_style="mitre")
            covers.append(p)
            if b.house != a.house:
                strangers.append(p)
        if a.poly.difference(shapely.union_all(covers)).area < 0.03 * a.poly.area:
            gone.add(i)
        elif strangers:
            a.blind = int(a.poly.intersection(shapely.union_all(strangers)).area > 0.5 * a.poly.area)
    count["hidden walls"] += len(gone)
    return [w for i, w in enumerate(walls) if i not in gone]


def wall_points(w):
    q = np.array(shapely.geometry.polygon.orient(w.poly, 1.0).exterior.coords)[:-1]
    low = q[:, 1].min()
    first = min((i for i in range(len(q)) if q[i, 1] < low + 0.02), key=lambda i: q[i, 0])
    q = np.roll(q, -first, 0)
    at = w.n * w.d + q[:, :1] * w.r
    return np.round(np.column_stack([at[:, 0], q[:, 1], at[:, 1]]) * Q) / Q


def convert_houses(path):
    count = collections.Counter()
    houses, bridges, walls = [], [], []
    for gml, solids in read_gml(path, count):
        count["buildings"] += 1
        count["parts"] += len(solids) if len(solids) > 1 else 0
        bridge = solids[0][0] // 10000 == 53001
        ground = []
        for _, faces in solids:
            g = [shapely.make_valid(Polygon(f[0][:, :2], [h[:, :2] for h in f[1:]])) for f in faces["Ground"]]
            ground.append(shapely.union_all(g, grid_size=0.01) if g else None)
        whole = shapely.union_all([g for g in ground if g is not None], grid_size=0.01).buffer(0.02, join_style="mitre").buffer(-0.02, join_style="mitre")
        for k, foot in enumerate(sorted(polys(whole), key=lambda p: -p.area)):
            mine = [s for s, g in zip(solids, ground) if g is not None and (len(shapely.get_parts(whole)) == 1 or foot.distance(g.representative_point()) < 0.05)]
            if not mine or foot.area < 1.0:
                count["too small"] += 1
                continue
            low = min(f[0][:, 2].min() for s in mine for f in s[1]["Ground"])
            tri = [triangles(f, count) for s in mine for f in s[1]["Roof"]]
            tri = np.concatenate(tri) if tri else np.zeros((0, 3, 3))
            if not len(tri):
                count["without roof"] += 1
                continue
            plan = np.abs(np.cross(tri[:, 1] - tri[:, 0], tri[:, 2] - tri[:, 0])[:, 1])
            high = float((tri[:, :, 1].mean(1) * plan).sum() / max(plan.sum(), 1e-6) - low)
            ring = np.array(shapely.geometry.polygon.orient(Polygon(foot.exterior).simplify(0.1), 1.0).exterior.coords)[:-1]
            code = mine[0][0]
            base = round(low * Q) / Q
            h = {"id": int.from_bytes(hashlib.blake2b(f"{gml}/{k}".encode(), digest_size=6).digest(), "little"),
                 "gml": gml, "code": code, "use": use_of(code, foot.area, high), "ring": np.round(ring * Q) / Q,
                 "mid": np.array(foot.centroid.coords[0]), "base": base, "roof": tri.reshape(-1, 3),
                 "tall": float(tri[:, :, 1].max()) - base, "walls": [], "blind": [], "area": foot.area}
            if bridge:
                bridges.append(h)
                continue
            w, odd = walls_of([f for s in mine for f in s[1]["Wall"]], len(houses), count)
            walls += w
            for o in odd:
                n = np.cross(o - o[0], np.roll(o, -1, 0) - o[0]).sum(0)
                right = np.array([n[2], 0, -n[0]])
                first = min((i for i in range(len(o)) if o[i, 1] < o[:, 1].min() + 0.02), key=lambda i: o[i] @ right)
                h["walls"].append(np.round(np.roll(o, -first, 0) * Q) / Q)
                h["blind"].append(0)
            houses.append(h)
    for w in hide(walls, count) if walls else []:
        houses[w.house]["walls"].append(wall_points(w))
        houses[w.house]["blind"].append(w.blind)
    count["houses"], count["bridges"] = len(houses), len(bridges)
    return houses, bridges, count


# --- one 1 km tile of ground

def convert_ground(path, e0, n0):
    """The packed 4 m grid where it falls into this tile: [column, row, centimetres]. Each value is the
    mean of 3 x 3 m, small enough to keep the crown of a dike."""
    Image.MAX_IMAGE_PIXELS = None
    a = np.asarray(Image.open(path), dtype=np.float32)
    assert a.shape == (1000, 1000), a.shape
    x, z = to_city(np.array([e0, e0 + 1000, e0, e0 + 1000]), np.array([n0, n0, n0 + 1000, n0 + 1000]))
    ci, ri = np.meshgrid(np.arange(math.floor(x.min() / STEP), math.ceil(x.max() / STEP) + 1), np.arange(math.floor(z.min() / STEP), math.ceil(z.max() / STEP) + 1))
    ci, ri = ci.ravel(), ri.ravel()
    e, n = to_utm(ci * float(STEP), ri * float(STEP))
    own = (e >= e0) & (e < e0 + 1000) & (n >= n0) & (n < n0 + 1000)
    ci, ri, e, n = ci[own], ri[own], e[own], n[own]
    hole = a < -100
    if hole.all():
        return ci[:0], ri[:0], ci[:0]
    a = np.where(hole, 0.0, a)
    pad, weight = np.pad(a, 1, "edge"), np.pad((~hole).astype(np.float32), 1, "edge")
    box = lambda m: sum(m[1 + i:1001 + i, 1 + j:1001 + j] for i in (-1, 0, 1) for j in (-1, 0, 1))
    total, weight = box(pad), box(weight)
    mean = np.where(weight > 0, total / np.maximum(weight, 1), np.nan)
    c = np.clip(e - e0 - 0.5, 0, 998.999)
    r = np.clip(n0 + 1000 - n - 0.5, 0, 998.999)
    c0, r0 = c.astype(int), r.astype(int)
    fc, fr = c - c0, r - r0
    y = (mean[r0, c0] * (1 - fc) + mean[r0, c0 + 1] * fc) * (1 - fr) + (mean[r0 + 1, c0] * (1 - fc) + mean[r0 + 1, c0 + 1] * fc) * fr
    good = np.isfinite(y)
    return ci[good], ri[good], np.round(y[good] * 100).astype(int)


# --- fetching

def fetch(url, to):
    for attempt in range(4):
        try:
            with urllib.request.urlopen(urllib.request.Request(url, headers={"User-Agent": "cycling-game"}), timeout=60) as r, open(to, "wb") as f:
                shutil.copyfileobj(r, f, 1 << 20)
                if f.tell() != int(r.headers.get("Content-Length", f.tell())):
                    raise OSError("short file")
            return
        except OSError as problem:
            if attempt == 3:
                raise
            print("again:", url, problem, flush=True)
            time.sleep(5 * (attempt + 1))


def file_list(cache, name, url, pattern):
    path = cache / (name + ".json")
    if not path.exists():
        fetch(url + "index.json", path)
    out = {}
    for d in json.loads(path.read_text())["datasets"]:
        for f in d["files"]:
            m = re.match(pattern, f["name"], re.I)
            if m:           # the newest survey sorts last
                out[(int(m[1]), int(m[2]))] = max(out.get((int(m[1]), int(m[2])), ("", 0)), (f["name"], int(f["size"])))
    return out


def work(job):
    key, cache, gml, tif = job
    done = cache / f"{key[0]}_{key[1]}.pickle"
    if done.exists():
        return key, None
    raw = cache / f"raw_{key[0]}_{key[1]}"
    start = time.time()
    try:
        houses, bridges, count, ground = [], [], collections.Counter(), None
        if gml:
            fetch(LOD2 + gml[0], raw)
            houses, bridges, count = convert_houses(raw)
        if tif:
            fetch(DGM + tif[0], raw)
            ground = convert_ground(raw, key[0] * 1000, key[1] * 1000)
    finally:
        raw.unlink(missing_ok=True)
    part = done.with_suffix(".part")
    part.write_bytes(pickle.dumps((houses, bridges, dict(count), ground)))
    part.rename(done)
    return key, f"{time.time() - start:.0f} s {dict(count)}"


# --- packing

def f32(a):
    return np.asarray(a, dtype="<f4").tobytes()


def u32(a):
    return np.asarray(a, dtype="<u4").tobytes()


def pack_houses(houses):
    """All counts and offsets are in points, not bytes. Little endian.
    u32: houses n, walls w, ring points, roof points, wall points
    s64[n] id; f32[n*2] middle; f32[n*2] base, tall; u32[n] ALKIS code; u32[n] use
    u32[n+1] ring starts, u32[n+1] roof starts, u32[n+1] first wall, u32[w+1] wall starts, u8[w] blind, up to 3 zeros
    f32 ring points x z, roof points x y z, wall points x y z"""
    walls = [w for h in houses for w in h["walls"]]
    starts = lambda sizes: u32(np.concatenate([[0], np.cumsum(sizes)]) if len(sizes) else [0])
    points = lambda l, k: f32(np.concatenate(l) if l else np.zeros((0, k)))
    rings, roofs = [h["ring"] for h in houses], [h["roof"] for h in houses]
    size = lambda l: sum(len(a) for a in l)
    return b"".join([
        u32([len(houses), len(walls), size(rings), size(roofs), size(walls)]),
        np.array([h["id"] for h in houses], "<i8").tobytes(), f32([h["mid"] for h in houses]), f32([[h["base"], h["tall"]] for h in houses]),
        u32([h["code"] for h in houses]), u32([h["use"] for h in houses]),
        starts([len(r) for r in rings]), starts([len(r) for r in roofs]), starts([len(h["walls"]) for h in houses]), starts([len(w) for w in walls]),
        bytes(b for h in houses for b in h["blind"]) + bytes(-len(walls) % 4),
        points(rings, 2), points(roofs, 3), points(walls, 3)])


def _houses_of(path):
    b = path.read_bytes()
    return b[20 + struct.unpack("<I", b[4:8])[0]:]


def pack_tile(ground, houses, squeeze):
    """"CITY", then u32: length of the ground packed and unpacked, of the houses packed and unpacked; then both, each zstd.
    Ground: (N+1)^2 low bytes then as many high bytes of the height in centimetres, rows from north to south."""
    g = ground.astype("<u2")
    a = (g & 255).astype(np.uint8).tobytes() + (g >> 8).astype(np.uint8).tobytes()
    b = pack_houses(houses)
    pa, pb = squeeze(a), squeeze(b)
    return b"CITY" + struct.pack("<4I", len(pa), len(a), len(pb), len(b)) + pa + pb


def unpack_houses(b):
    """The reverse of pack_houses, as far as pack_houses needs it."""
    n, w, ring, roof, wall = struct.unpack("<5I", b[:20])
    at = 20
    def take(kind, count, shape=(-1,)):
        nonlocal at
        a = np.frombuffer(b, kind, count, at).reshape(shape)
        at += a.nbytes
        return a
    ids, mid, size, code, use = take("<i8", n), take("<f4", n * 2, (-1, 2)), take("<f4", n * 2, (-1, 2)), take("<u4", n), take("<u4", n)
    r0, f0, w0, p0, blind = take("<u4", n + 1), take("<u4", n + 1), take("<u4", n + 1), take("<u4", w + 1), take("u1", w)
    at += -w % 4
    rings, roofs, walls = take("<f4", ring * 2, (-1, 2)), take("<f4", roof * 3, (-1, 3)), take("<f4", wall * 3, (-1, 3))
    return [{"id": int(ids[i]), "mid": mid[i], "base": size[i, 0], "tall": size[i, 1], "code": int(code[i]), "use": int(use[i]), "ring": rings[r0[i]:r0[i + 1]], "roof": roofs[f0[i]:f0[i + 1]],
             "walls": [walls[p0[k]:p0[k + 1]] for k in range(w0[i], w0[i + 1])], "blind": blind[w0[i]:w0[i + 1]].tolist()} for i in range(n)]


def area_box():
    return [(AREA[0] - LON0) * KX, -(AREA[3] - LAT0) * KZ, (AREA[2] - LON0) * KX, -(AREA[1] - LAT0) * KZ]


def all_tiles():
    b = [math.floor(v / TILE) for v in area_box()]
    return [(x, z) for z in range(b[1], b[3] + 1) for x in range(b[0], b[2] + 1)]


def finished(old):
    """Tiles of an older pack that would not gain anything: all of them that lies in AREA was in the old area too."""
    info = json.loads((old / "index.json").read_text())
    was, now = info["box"], area_box()
    good = lambda t: all(max(t[i] * TILE, now[i]) >= was[i] - .1 and min((t[i] + 1) * TILE, now[i + 2]) <= was[i + 2] + .1 for i in (0, 1))
    return {tuple(t[:2]) for t in info["tiles"] if good(t)}


def pack(cache, keys, out, whole, old=None):
    kept = finished(old) if old else set()
    west, east = math.floor((AREA[0] - LON0) * KX / TILE), math.floor((AREA[2] - LON0) * KX / TILE)
    north, south = math.floor(-(AREA[3] - LAT0) * KZ / TILE), math.floor(-(AREA[1] - LAT0) * KZ / TILE)
    ground = np.zeros(((south - north + 1) * N + 1, (east - west + 1) * N + 1), np.int32)
    tiles, others, seen, count = collections.defaultdict(list), {}, {}, collections.Counter()
    for key in keys:
        houses, over, c, g = pickle.loads((cache / f"{key[0]}_{key[1]}.pickle").read_bytes())
        count.update(c)
        for h in houses:
            other = seen.setdefault(h["id"], h["gml"])
            if other is not h["gml"]:
                assert other == h["gml"], "two buildings share an id"
                count["listed in two tiles"] += 1
                continue
            if h["code"] in MASTS:
                h["walls"], h["blind"] = [], []
                others[h["id"]] = h
                count["masts"] += 1
                continue
            if h["area"] < 30 and h["tall"] < 5:
                h["use"] = GARAGE            # the shed of a school is no school
            t = (math.floor(h["mid"][0] / TILE), math.floor(h["mid"][1] / TILE))
            if west <= t[0] <= east and north <= t[1] <= south:
                tiles[t].append(h)
                count[f"use {h['use']}"] += 1
        for h in over:
            others[h["id"]] = h
        if g is not None:
            c, r = g[0] - west * N, g[1] - north * N
            ok = (c >= 0) & (c < ground.shape[1]) & (r >= 0) & (r < ground.shape[0])
            ground[r[ok], c[ok]] = g[2][ok]
    # outside the area nothing was fetched; stretch the edge so that the last tiles are not cliffs
    known = ground > 0
    inside = np.zeros_like(known)
    x0, x1 = [round((l - LON0) * KX / STEP) - west * N for l in (AREA[0], AREA[2])]
    z0, z1 = [round(-(l - LAT0) * KZ / STEP) - north * N for l in (AREA[3], AREA[1])]
    inside[z0:z1, x0:x1] = True
    for tx, tz in kept:
        inside[(tz - north) * N:(tz - north + 1) * N + 1, (tx - west) * N:(tx - west + 1) * N + 1] = False
    count["ground points missing inside"] = int((inside & ~known).sum())
    if not known.all():
        r, c = ndimage.distance_transform_edt(~known, return_distances=False, return_indices=True)
        ground = ground[r, c]
    out.mkdir(parents=True, exist_ok=True)
    for old in out.glob("*.city"):
        old.unlink()
    packer = zstandard.ZstdCompressor(level=19)
    index, total = [], 0
    for tz in range(north, south + 1):
        for tx in range(west, east + 1):
            c, r = (tx - west) * N, (tz - north) * N
            if (tx, tz) in kept:
                shutil.copyfile(old / f"{tx}_{tz}.city", out / f"{tx}_{tz}.city")
                index.append([tx, tz])
                total += (out / f"{tx}_{tz}.city").stat().st_size
                continue
            if not whole and not tiles.get((tx, tz)):
                continue
            # neighbours on the map next to each other in the file, for shorter reads and better packing
            houses = sorted(tiles.get((tx, tz), []), key=lambda h: (h["mid"][1] // 64, h["mid"][0] // 64, h["id"]))
            data = pack_tile(ground[r:r + N + 1, c:c + N + 1], houses, packer.compress)
            (out / f"{tx}_{tz}.city").write_bytes(data)
            index.append([tx, tz])
            total += len(data)
    if old:
        b = (old / "others.city").read_bytes()
        s = struct.unpack("<4I", b[4:20])
        for h in unpack_houses(zstandard.ZstdDecompressor().decompress(b[20 + s[0]:], max_output_size=s[3])):
            others.setdefault(h["id"], h)
    over = pack_houses(sorted(others.values(), key=lambda h: h["id"]))
    packed = packer.compress(over)
    (out / "others.city").write_bytes(b"CITY" + struct.pack("<4I", 0, 0, len(packed), len(over)) + packed)
    box = [(AREA[0] - LON0) * KX, -(AREA[3] - LAT0) * KZ, (AREA[2] - LON0) * KX, -(AREA[1] - LAT0) * KZ]
    (out / "index.json").write_text(json.dumps({
        "version": 1, "tile": TILE, "step": STEP, "box": [round(v, 2) for v in box], "tiles": index, "houses": sum(struct.unpack("<I", zstandard.ZstdDecompressor().decompress(_houses_of(out / f"{x}_{z}.city"), max_output_size=1 << 30)[:4])[0] for x, z in index),
        "source": "Geobasis NRW (3D-Gebäudemodell LoD2, DGM1), Datenlizenz Deutschland - Zero - Version 2.0, https://www.govdata.de/dl-de/zero-2-0"}, ensure_ascii=False))
    print(f"{len(index)} tiles, {sum(len(t) for t in tiles.values())} houses, {len(others)} bridges and masts, {(total + len(packed)) / 1e6:.1f} MB")
    print(dict(sorted(count.items())))


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--cache", type=Path, default=Path.home() / ".cache/cycloride-city")
    ap.add_argument("--out", type=Path, default=Path(__file__).resolve().parent.parent / "city/duesseldorf")
    ap.add_argument("--tiles", nargs="*", help="1 km tiles as EAST_NORTH, e.g. 341_5678")
    ap.add_argument("--jobs", type=int, default=3, choices=(1, 2, 3))
    ap.add_argument("--extend", type=Path)
    ap.add_argument("--keep", action="store_true")
    o = ap.parse_args()
    o.cache.mkdir(parents=True, exist_ok=True)
    gml = file_list(o.cache, "lod2", LOD2, r"LoD2_32_(\d+)_(\d+)_1_NW\.gml")
    tif = file_list(o.cache, "dgm1", DGM, r"dgm1_32_(\d+)_(\d+)_1_nw_\d+\.tif")
    if o.tiles:
        keys = [tuple(int(v) for v in t.split("_")) for t in o.tiles]
    else:                # every tile the area touches; its edges are not parallel to the UTM grid
        lon, lat = np.meshgrid(np.linspace(AREA[0], AREA[2], 2400), np.linspace(AREA[1], AREA[3], 2000))
        e, n = _to_utm.transform(lon.ravel(), lat.ravel())
        if o.extend:
            x, z = (lon - LON0) * KX, -(lat - LAT0) * KZ
            kept = np.array(sorted(finished(o.extend)))
            new = np.ones(x.size, bool)
            for t in kept:       # 8 m more, because neighbours share their edge
                new &= ~((x.ravel() > t[0] * TILE + 8) & (x.ravel() < (t[0] + 1) * TILE - 8) & (z.ravel() > t[1] * TILE + 8) & (z.ravel() < (t[1] + 1) * TILE - 8))
            e, n = e[new], n[new]
        keys = sorted(set(zip((e // 1000).astype(int).tolist(), (n // 1000).astype(int).tolist())))
    print(len(keys), "tiles,", sum(gml.get(k, ("", 0))[1] + tif.get(k, ("", 0))[1] for k in keys) // 10**6, "MB to fetch", flush=True)
    with Pool(o.jobs, maxtasksperchild=8) as pool:
        for i, (key, said) in enumerate(pool.imap_unordered(work, [(k, o.cache, gml.get(k), tif.get(k)) for k in keys])):
            if said:
                print(f"{i + 1}/{len(keys)}", key, said, flush=True)
    pack(o.cache, keys, o.out, not o.tiles, o.extend)
    if not o.keep and not o.tiles:
        for k in keys:
            (o.cache / f"{k[0]}_{k[1]}.pickle").unlink()
        for name in ("lod2.json", "dgm1.json"):
            (o.cache / name).unlink()


if __name__ == "__main__":
    main()
