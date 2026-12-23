"""Prepares the city's photo-textured houses (tools/fetch_city3d.py) for tools/real.gd: python tools/real_tiles.py
Writes ~/.cache/cycloride-city/real/*.bin in city metres with real heights. Reference only, nothing goes into the game."""
import json, os, struct, sys
from multiprocessing import Pool
import numpy as np
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import facade_photos as fp

HERE = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "reference", "city3d")
OUT = os.path.expanduser("~/.cache/cycloride-city/real")


def one(job):
    name, box = job
    g = fp.Glb(open(os.path.join(HERE, name), "rb").read())
    x = g.j["extensions"]["EXT_structural_metadata"]["propertyTables"][0]
    ground = np.frombuffer(g.view(x["properties"]["Bodenhoehe"]["values"])[0], "<f8", x["count"])
    prims = []
    for prim in g.j["meshes"][0]["primitives"]:
        p = g.accessor(prim["attributes"]["POSITION"]).astype(float)
        prims.append((prim, np.stack([p[:, 0], -p[:, 2], p[:, 1]], 1)))
    t = fp.shift(np.concatenate([p for _, p in prims]), box)
    done, low = [], {}
    for prim, p in prims:
        p = fp.city(p + t)
        f = g.accessor(prim["attributes"]["_FEATURE_ID_0"])[:, 0].astype(int)
        for k in np.unique(f):
            low[k] = min(low.get(k, 1e9), p[f == k, 1].min())
        i = g.accessor(prim["indices"])[:, 0].astype(int) if "indices" in prim else np.arange(len(p))
        uv = g.accessor(prim["attributes"]["TEXCOORD_0"]) if "TEXCOORD_0" in prim["attributes"] else np.zeros((len(p), 2))
        m = g.j["materials"][prim["material"]].get("pbrMetallicRoughness", {}).get("baseColorTexture")
        pic = g.view(g.j["images"][g.j["textures"][m["index"]]["source"]]["bufferView"])[0] if m and "TEXCOORD_0" in prim["attributes"] else b""
        done.append((p[i], uv[i], pic))
    up = [ground[k] - y for k, y in low.items() if k < len(ground) and 5 < ground[k] < 250]
    if not up:
        return 0
    with open(os.path.join(OUT, name[:-4] + ".bin"), "wb") as f:
        f.write(struct.pack("<i", len(done)))
        for p, uv, pic in done:
            p = p + [0, np.median(up), 0]
            f.write(struct.pack("<ii", len(p), len(pic)) + p.astype("<f4").tobytes() + uv.astype("<f4").tobytes() + bytes(pic))
    return 1


if __name__ == "__main__":
    os.makedirs(OUT, exist_ok=True)
    index = json.load(open(os.path.join(HERE, "index.json")))
    jobs = [j for j in index.items() if os.path.exists(os.path.join(HERE, j[0]))]
    with Pool(8) as p:
        n = sum(p.imap_unordered(one, jobs, 4))
    places = {}
    for name, b in jobs:
        a = fp.bf
        x = lambda lon: np.radians(lon - a.LON0) * a.R * np.cos(np.radians(a.LAT0))
        z = lambda lat: -np.radians(lat - a.LAT0) * a.R
        places[name[:-4]] = [float(x(b[0])), float(z(b[3])), float(x(b[2])), float(z(b[1]))]
    json.dump(places, open(os.path.join(OUT, "index.json"), "w"))
    print(n, "squares")
