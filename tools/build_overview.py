"""Makes what scripts/horizon.gd shows of the land in the distance, from the tiles of the city map:

  pip install pillow
  python tools/build_overview.py city/map          (add "trees" to write only the trees)

overview.png  the whole map painted, 8 m a pixel, x east and y south, first pixel at the corner X0, Z0 (city metres)
far_trees.bin     every mapped tree, tree rows every 9 m and woods on a loose 15 m grid: int32 number of 512 m squares;
              per square int32 column, row, first tree, count; per tree uint16 x, z (1/128 m from the square's corner; the lowest bit of x is 1 in a wood)"""
import glob, gzip, json, math, random, struct, sys
from PIL import Image, ImageDraw

LAT0, LON0, R = 51.24, 6.75, 6371000.0
KX, KZ = math.radians(1) * R * math.cos(math.radians(LAT0)), math.radians(1) * R
X0, Z0, W, H, PX = -13312, -14336, 3712, 2688, 8.0
SS = 2                                             # drawn larger, then reduced
LOOK = {"residential": (0, "#a3bd8c"), "garages": (0, "#a3bd8c"), "cemetery": (0, "#86b873"), "commercial": (0, "#bdbcb8"), "retail": (0, "#bdbcb8"), "industrial": (0, "#bdbcb8"),
        "railway": (0, "#aaa49e"), "construction": (0, "#c2b49b"), "farmland": (1, "#c9c56a"), "farmyard": (1, "#b9b184"), "orchard": (1, "#9cc067"), "plant_nursery": (1, "#9cc067"),
        "park": (1, "#76bf58"), "garden": (2, "#76bf58"), "grass": (2, "#7cc45b"), "meadow": (2, "#8ac95f"), "village_green": (2, "#7cc45b"), "recreation_ground": (2, "#7cc45b"),
        "golf_course": (2, "#86cc66"), "grassland": (2, "#8ac95f"), "allotments": (2, "#7fb562"), "forest": (3, "#3f8f4c"), "wood": (3, "#3f8f4c"), "scrub": (2.5, "#66a34d"),
        "wetland": (2.5, "#66a34d"), "sand": (4.5, "#e4d09a"), "beach": (4.5, "#e4d09a"), "shingle": (4.5, "#d8cdaa"), "water": (4, "#2f78b4"), "basin": (4, "#2f78b4"), "reservoir": (4, "#2f78b4")}
ROADS = {"motorway": 14, "trunk": 11, "primary": 10, "secondary": 9, "tertiary": 8}


def main(folder):
    save_trees(folder)
    if "trees" in sys.argv[2:]: return
    shapes = []
    for path in sorted(glob.glob(folder + "/*_*.json.gz")):
        for e in json.load(gzip.open(path))["elements"]:
            t = e["tags"]
            if e["type"] == "node" or "building" in t: continue
            rings = e.get("rings") or [e["geometry"]]
            use = t.get("landuse") or t.get("natural") or t.get("leisure") or ""
            pts = [[(((r[i + 1] - LON0) * KX - X0) / PX * SS, (-(r[i] - LAT0) * KZ - Z0) / PX * SS) for i in range(0, len(r), 2)] for r in rings]
            if use in LOOK and len(pts[0]) > 3 and rings[0][:2] == rings[0][-2:]: shapes.append((LOOK[use][0], e["id"], LOOK[use][1], pts, 0))
            elif t.get("highway") in ROADS and t.get("tunnel", "no") == "no": shapes.append((6, e["id"], "#8a90a6", pts, ROADS[t["highway"]] / PX * SS))
    shapes.sort(key=lambda s: s[:2])
    im = Image.new("RGB", (W * SS, H * SS), "#93b873"); d = ImageDraw.Draw(im)
    for _, _, c, pts, wide in shapes:
        if wide: d.line(pts[0], fill=c, width=max(1, round(wide))); continue
        if len(pts) == 1: d.polygon(pts[0], fill=c); continue
        # rings of a multipolygon: what lies inside an even number of them is a hole
        x0 = max(0, math.floor(min(p[0] for r in pts for p in r))); y0 = max(0, math.floor(min(p[1] for r in pts for p in r)))
        x1 = min(W * SS, math.ceil(max(p[0] for r in pts for p in r)) + 1); y1 = min(H * SS, math.ceil(max(p[1] for r in pts for p in r)) + 1)
        if x1 <= x0 or y1 <= y0: continue
        mask = Image.new("1", (x1 - x0, y1 - y0))
        for r in pts:
            one = Image.new("1", mask.size); ImageDraw.Draw(one).polygon([(p[0] - x0, p[1] - y0) for p in r], fill=1)
            from PIL import ImageChops
            mask = ImageChops.logical_xor(mask, one)
        im.paste(c, (x0, y0), mask)
    im.resize((W, H), Image.BOX).save(folder + "/overview.png", optimize=True)


def save_trees(folder):
    seen, spots, woods = set(), [], []
    for path in sorted(glob.glob(folder + "/*_*.json.gz")):
        for e in json.load(gzip.open(path))["elements"]:
            t = e["tags"]
            use = t.get("natural") or t.get("landuse")
            if use not in ("tree", "tree_row", "wood", "forest") or (e["type"], e["id"]) in seen: continue
            seen.add((e["type"], e["id"]))
            if e["type"] == "node":
                if use == "tree": spots.append(((e["lon"] - LON0) * KX, -(e["lat"] - LAT0) * KZ))
                continue
            rings = [[((r[i + 1] - LON0) * KX, -(r[i] - LAT0) * KZ) for i in range(0, len(r), 2)] for r in e.get("rings") or [e["geometry"]]]
            if use == "tree_row":
                left = 0.0
                for a, b in zip(rings[0], rings[0][1:]):
                    long = math.dist(a, b)
                    while left < long: spots.append((a[0] + (b[0] - a[0]) * left / long, a[1] + (b[1] - a[1]) * left / long)); left += 9.0
                    left -= long
            elif rings[0][0] == rings[0][-1]: woods.append(rings)
    rng, filled = random.Random(1), set()
    for rings in woods:                             # scanline by scanline, holes by the even-odd rule
        for row in range(math.ceil(min(p[1] for r in rings for p in r) / 15.0), math.floor(max(p[1] for r in rings for p in r) / 15.0) + 1):
            z = row * 15.0 + 0.01
            cuts = sorted(a[0] + (z - a[1]) / (b[1] - a[1]) * (b[0] - a[0]) for r in rings for a, b in zip(r, r[1:]) if (a[1] > z) != (b[1] > z))
            for x0, x1 in zip(cuts[::2], cuts[1::2]):
                for col in range(math.ceil(x0 / 15.0), math.floor(x1 / 15.0) + 1):
                    if (col, row) not in filled:
                        filled.add((col, row)); spots.append((col * 15.0 + rng.uniform(-5, 5), z + rng.uniform(-5, 5), 1))
    squares = {}
    for x, z, *wood in spots: squares.setdefault((math.floor(x / 512), math.floor(z / 512)), []).append((x, z, len(wood)))
    head, body, first = [struct.pack("<i", len(squares))], [], 0
    for (cx, cz), list_ in sorted(squares.items()):
        rng.shuffle(list_)                          # so that any first part of them is spread evenly
        head.append(struct.pack("<4i", cx, cz, first, len(list_))); first += len(list_)
        body += [struct.pack("<2H", int((x - cx * 512) * 128) & 65534 | wood, int((z - cz * 512) * 128) & 65535) for x, z, wood in list_]
    with open(folder + "/far_trees.bin", "wb") as f: f.write(b"".join(head + body))
    print(first, "trees in", len(squares), "squares;", len(filled), "of them in woods; fullest", max(map(len, squares.values())))


main(sys.argv[1])
