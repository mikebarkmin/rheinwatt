"""Estimate garden and park trees and identify industrial structures offline.
Run from the project root after build_city, build_map and build_trees.
Uses build_city's dependencies and the cached NRW images from aerial.py.
No imagery goes into the pack. Fields and sports pitches stay open, but the rows of trees along their edges are kept.
"""
import gzip
import json
import math
import struct
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw
from scipy import ndimage
import zstandard
import aerial
from build_city import KX, KZ, LAT0, LON0, unpack_houses, _houses_of

MAP = Path("city/map")
CITY = Path("city/duesseldorf")
# Two metres per pixel, in the same frame as the 1 km aerial squares.
X, Z, W, H = -13000, -14000, 14500, 11000


# Trees that had no leaves yet when the photo was taken: {way in the middle: metres to the rows, + right of it, - left}, every 9 m.
ROWS = {1255047177: (2.9, -4.4)}           # the green strip of Poststraße in Büderich
GIANTS = [(51.307408, 6.651337)]   # the old willow in the fields west of Lank


def by_hand():
    out, seen = [((lon - LON0)*KX, (LAT0 - lat)*KZ, 4) for lat, lon in GIANTS], set()
    for path in sorted(MAP.glob("*_*.json.gz")):
        with gzip.open(path) as f:
            for e in json.load(f)["elements"]:
                if e["type"] != "way" or e["id"] not in ROWS or e["id"] in seen:
                    continue
                seen.add(e["id"])
                g, gone = e["geometry"], 0.0
                line = [((b-LON0)*KX, (LAT0-a)*KZ) for a,b in zip(g[::2],g[1::2])]
                for (ax,az),(bx,bz) in zip(line,line[1:]):
                    long = math.dist((ax,az),(bx,bz))
                    ux,uz = (bx-ax)/long,(bz-az)/long
                    while gone < long:
                        out += [(ax+ux*gone-uz*w, az+uz*gone+ux*w, 5) for w in ROWS[e["id"]]]
                        gone += 9
                    gone -= long
    return [(round(x),round(z),k) for x,z,k in out]


def pixel(x, z):
    return int((x-X)/2), int((z-Z)/2)


def xy(lat, lon):
    return pixel((lon-LON0)*KX, (LAT0-lat)*KZ)


def masks():
    plots = Image.new("L", (W, H), 3)      # 1 homes, 2 parks, 3 open land: belts beside roads, orchards, meadows with trees
    blocked = Image.new("1", plots.size)
    works = Image.new("L", plots.size)
    strict = Image.new("1", plots.size)    # yards, schools, fields: only where the photo shows a closed crown
    crops = Image.new("1", plots.size)
    shrubs = Image.new("1", plots.size)
    plant, avoid, industry, sure, corn, bushes = map(ImageDraw.Draw, (plots, blocked, works, strict, crops, shrubs))
    bunkers = Image.new("1", plots.size)
    sand = ImageDraw.Draw(bunkers)
    # Specific building tags take precedence over a site's general land use.
    buildings = []
    seen = set()
    for path in sorted(MAP.glob("*_*.json.gz")):
        with gzip.open(path) as f:
            elements = json.load(f)["elements"]
        for e in elements:
            t = e["tags"]
            if e["type"] == "node":
                if t.get("natural") == "tree":
                    avoid.circle(xy(e["lat"], e["lon"]), 3, 1)
                continue
            key = e["type"], e["id"]
            if key in seen:
                continue
            seen.add(key)
            rings = [[xy(a,b) for a,b in zip(g[::2],g[1::2])] for g in e.get("rings") or [e["geometry"]]]
            line = rings[0]
            if len(line) < 2:
                continue
            use = t.get("landuse") or t.get("natural") or t.get("leisure")
            if "highway" in t or "railway" in t or "waterway" in t or use == "tree_row":
                avoid.line(line, 1, 7 if t.get("highway") in ("trunk","primary","secondary","motorway") or use == "tree_row" else 3 if t.get("highway") in ("path","footway","cycleway","track","bridleway","steps") else 4)
            if len(line) < 4 or line[0] != line[-1]:
                continue
            if t.get("golf") == "bunker":
                sand.polygon(line, 1)
            if t.get("golf") in ("fairway", "green", "tee", "bunker"):
                avoid.polygon(line, 1)
            if use == "golf_course":
                plant.polygon(line, 2)
            if use == "industrial":
                industry.polygon(line, 1)
            if t.get("building") in ("industrial","warehouse","manufacture","silo","storage_tank") or t.get("man_made") in ("silo","storage_tank"):
                buildings.append((line, 2))
            if t.get("building") in ("office","commercial","apartments","hotel","retail"):
                buildings.append((line, 3))
            if use in ("residential","park","garden","village_green"):
                plant.polygon(line, 1 if use == "residential" else 2)
                for hole in rings[1:]:
                    if len(hole) > 2:
                        avoid.polygon(hole, 1)
            if ("building" in t or "building:part" in t or "aeroway" in t or "highway" in t
                or t.get("amenity") in ("parking","fuel")
                or use in ("water","basin","wood","forest","pitch","track","playground","pool","swimming_pool","parking","greenhouse_horticulture")):
                avoid.polygon(line, 1)
            if t.get("amenity") in ("school","hospital","place_of_worship") or use in ("industrial","commercial","retail","railway","construction","allotments"):
                sure.polygon(line, 1)
            if use in ("farmland", "plant_nursery"):
                corn.polygon(line, 1)
            if use == "scrub":
                bushes.polygon(line, 1)
    for line, kind in buildings:
        industry.polygon(line, kind)
    with (MAP/"trees.bin").open("rb") as f:
        f.read(4)
        n, = struct.unpack("<I", f.read(4))
        for x,z,_,width in np.fromfile(f, "<f4", n*4).reshape(-1,4).tolist():
            avoid.circle(pixel(x,z), max(3, width/4+1), 1)
    # A row of trees stands on the edge of a field, never further in.
    field = np.asarray(crops)
    core = ndimage.binary_erosion(field, iterations=8)
    blocked = Image.fromarray(np.asarray(blocked) | core)
    strict = Image.fromarray(np.asarray(strict) | field)
    return plots, blocked, works, bunkers, strict, shrubs


def classify(h, zone):
    code = h["code"]
    if zone == 3 or h["tall"] < 4 or not (code in (510031201,510031205,310012700) or zone in (1,2) and code in (310012000,310012100,310012112,310012113)):
        return None
    r = h["ring"].astype(float) - h["mid"]
    s = np.roll(r, 1, axis=0)
    area = abs(np.sum(r[:,0]*s[:,1] - r[:,1]*s[:,0])) / 2
    length = np.linalg.norm(r-s,axis=1).sum()
    if len(r) >= 8 and area > 6 and 4*math.pi*area > 0.87*length**2:
        return "tank"
    if (zone == 2 or zone == 1 and area >= 500) and h["tall"] >= 10 and code == 310012000:
        return "hall"


def survey(blocked, works, bunkers):
    avoid = ImageDraw.Draw(blocked)
    labels = {}
    decoder = zstandard.ZstdDecompressor()
    for path in sorted(CITY.glob("*_*.city")):
        for h in unpack_houses(decoder.decompress(_houses_of(path))):
            ring = [pixel(x,z) for x,z in h["ring"].tolist()]
            if len(ring) < 3:
                continue
            avoid.polygon(ring, 1)
            avoid.line(ring+[ring[0]], 1, 4)
            p = pixel(*h["mid"])
            if 0 <= p[0] < W and 0 <= p[1] < H:
                if h["code"] == 510069999 and (bunkers.getpixel(p) or
                        sum(bunkers.getpixel(q) for q in ring if 0 <= q[0] < W and 0 <= q[1] < H) > len(ring) / 2):
                    labels[h["id"]] = "bunker"
                    continue
                kind = classify(h, works.getpixel(p))
                if kind:
                    labels[h["id"]] = kind
    return labels


def canopy(photo):
    """Where the photo (1 m a pixel) shows crowns: green, darker than a meadow and rough. Photos taken in spring are paler."""
    rgb = np.asarray(photo.convert("RGB").resize((1000,1000)), dtype=np.float32)
    light = rgb.mean(2)
    shade = ndimage.uniform_filter(light, 7)
    grain = np.sqrt(np.maximum(ndimage.uniform_filter(light*light, 7) - shade*shade, 0))
    r,g,b = (ndimage.uniform_filter(rgb[:,:,i], 7) for i in range(3))
    green = g - (r+b)/2
    leaves = (shade < 105) & (grain > 9) & (green > 3) & (r-b > -22) | (shade < 130) & (grain > 13) & (green > 4.5)
    leaves = ndimage.binary_opening(leaves, iterations=3)
    # Shares of 9 and 15 m squares, then 2 m a pixel like the masks. In mapped scrub only lawns, sand and water are bare.
    thicket = (shade > 45) & (shade < 135) & (grain > 6) & ((green < 6) | leaves)
    return [ndimage.uniform_filter(m.astype(np.float32), n)[1::2,1::2] for m,n in ((leaves,9),(leaves,15),(thicket,9))]


def trees(plots, blocked, strict, shrubs):
    rng = np.random.default_rng(42)
    spots = []
    for i in range(-13,16):
        for j in range(-14,8):
            x0,z0 = pixel(i*1000,j*1000)
            box = x0,z0,x0+500,z0+500
            # One jittered candidate per 12 m square. Prefer dark, textured
            # patches to lawns. Shadows can also be dark, so exclude walls.
            path = Path(aerial.path(i,j))
            if not path.exists():
                continue
            land = np.asarray(plots.crop(box))
            free = ~np.asarray(blocked.crop(box),dtype=bool)
            only = np.asarray(strict.crop(box),dtype=bool)
            bush = np.asarray(shrubs.crop(box),dtype=bool)
            with Image.open(path) as photo:
                photo.draft("RGB", (1000,1000))
                rgb = np.asarray(photo.convert("RGB").resize((100,100)), dtype=np.float32)
                green = rgb[:,:,1] - (rgb[:,:,0]+rgb[:,:,2]) / 2
                grey = np.asarray(photo.convert("L").resize((1000,1000)), dtype=np.float32)
                leaves,closed,thicket = canopy(photo)
            patches = grey.reshape(100,10,100,10)
            shade = patches.mean((1,3))
            grain = patches.std((1,3))
            dense = (closed > np.where(land == 1, 0.6, 0.7)) | only | bush      # planted closer, below
            z,x = np.mgrid[1:498:6,1:498:6]
            z,x = (a+rng.integers(0,4,a.shape) for a in (z,x))
            k = land[z,x]
            keep = (shade[z//5,x//5] < 132) & (grain[z//5,x//5] > 9)
            keep &= (green[z//5,x//5] > 3) | (shade[z//5,x//5] < 82)
            # Open land needs clearer signs, and so do gardens, unless the photo is from the winter.
            gardens = (land == 1) | (land == 2)
            winter = gardens.any() and leaves[gardens].mean() < 0.08
            keep &= (k != 3) & (winter | (closed[z,x] > 0.1))
            sure = leaves[z,x] > 0.55
            keep = (keep | sure) & (k>0) & free[z,x] & ~dense[z,x]
            k = np.where(sure & (k == 1), 8, k)
            for u,v,park in zip(x[keep],z[keep],k[keep]):
                spots.append((i*1000+int(u)*2+1,j*1000+int(v)*2+1, int(park)))
            # Belts, strips of wood beside roads and scrub: one per 8 m square.
            z,x = np.mgrid[0:500:4,0:500:4]
            z,x = (a+rng.integers(0,3,a.shape) for a in (z,x))
            keep = np.where(bush[z,x], thicket[z,x] > 0.4, leaves[z,x] > 0.5) & dense[z,x] & free[z,x]
            for u,v,wild in zip(x[keep],z[keep],bush[z,x][keep]):
                spots.append((i*1000+int(u)*2+1,j*1000+int(v)*2+1, 7 if wild else 6))
    return spots


def pack(spots):
    """Chunks of x, z in metres and the kind: 1 home, 2 park, 3 open land, 4 a giant, 5 a row set by hand that may stand close to a street,
    6 a belt or a strip of wood, also on the edge of a field or a yard, 7 scrub,
    8 as 1, but so clear in the photo that it may stand on paved ground."""
    # Signed chunk coordinates, count, then three bytes per tree (local x, z, kind).
    chunks = {}
    for x,z,k in spots:
        chunks.setdefault((x//96,z//96), bytearray()).extend((x%96,z%96,k))
    return b"".join(struct.pack("<hhH",x,z,len(buf)//3)+buf for (x,z),buf in sorted(chunks.items()))


if __name__ == "__main__":
    plots, blocked, works, bunkers, strict, shrubs = masks()
    print("Map read",flush=True)
    labels = survey(blocked, works, bunkers)
    print("Classified",len(labels),flush=True)
    spots = trees(plots, blocked, strict, shrubs) + by_hand()
    print("Trees",len(spots),flush=True)
    print("by kind", np.bincount([s[2] for s in spots]), flush=True)
    if not spots:
        raise SystemExit("No garden trees found. Check the local aerial cache.")
    (MAP/"structures.json").write_text(json.dumps(labels,sort_keys=True))
    (MAP/"gardens.bin").write_bytes(pack(spots))
