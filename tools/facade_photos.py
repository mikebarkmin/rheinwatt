"""The city's textured 3D buildings, flattened: turns the tiles that tools/fetch_city3d.py put into reference/city3d into
one straight-on picture of the street front of every house (SCALE pixels per metre), together with what the table of
the model says. Nothing of it goes into the game; tools/facade_measure.py takes its numbers from these pictures.

Source: "Gebäude LoD2 texturiert", Landeshauptstadt Düsseldorf, Vermessungs- und Katasteramt, dl-de/zero-2-0."""
import io, json, math, os, struct, sys
import numpy as np
from PIL import Image
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import build_facades as bf

SCALE = 10
A, E2 = 6378137.0, 0.00669437999014


def geographic(p):
    x, y, z = p.T
    lon, r = np.arctan2(y, x), np.hypot(x, y)
    lat = np.arctan2(z, r * (1 - E2))
    for _ in range(4):
        n = A / np.sqrt(1 - E2 * np.sin(lat) ** 2)
        lat = np.arctan2(z + E2 * n * np.sin(lat), r)
    return np.degrees(lat), np.degrees(lon), r / np.cos(lat) - A / np.sqrt(1 - E2 * np.sin(lat) ** 2)


def city(p):
    """Earth-centred metres to city metres: x east, y above the ellipsoid, z south."""
    lat, lon, h = geographic(p)
    return np.stack([np.radians(lon - bf.LON0) * bf.R * math.cos(math.radians(bf.LAT0)), h, -np.radians(lat - bf.LAT0) * bf.R], 1)


class Glb:
    def __init__(self, d):
        n = struct.unpack("<I", d[12:16])[0]
        self.j = json.loads(d[20:20 + n])
        self.bin = d[28 + n:]

    def view(self, k):
        v = self.j["bufferViews"][k]
        return self.bin[v.get("byteOffset", 0):v.get("byteOffset", 0) + v["byteLength"]], v.get("byteStride")

    def accessor(self, k):
        a = self.j["accessors"][k]
        d, stride = self.view(a["bufferView"])
        t = {5126: "<f4", 5125: "<u4", 5123: "<u2", 5121: "u1"}[a["componentType"]]
        c = {"SCALAR": 1, "VEC2": 2, "VEC3": 3, "VEC4": 4}[a["type"]]
        size = np.dtype(t).itemsize * c
        raw = np.frombuffer(d, "u1")[a.get("byteOffset", 0):]
        rows = np.lib.stride_tricks.as_strided(raw, (a["count"], size), (stride or size, 1)).copy()
        return np.frombuffer(rows.tobytes(), t).reshape(-1, c)

    def table(self):
        x = self.j["extensions"]["EXT_structural_metadata"]
        props = x["schema"]["classes"]["genericClass"]["properties"]
        t = x["propertyTables"][0]
        out = {}
        for name in ("storeysAboveGround", "address", "function", "roofType"):
            p = t["properties"].get(name)
            if not p: continue
            d = self.view(p["values"])[0]
            if props[name]["type"] == "STRING":
                o = np.frombuffer(self.view(p["stringOffsets"])[0], "<u4", t["count"] + 1)
                out[name] = [d[o[i]:o[i + 1]].decode("utf-8", "replace") for i in range(t["count"])]
            else:
                out[name] = np.frombuffer(d, "<i4", t["count"]).tolist()
        return out


def shift(p, box):
    """Where the origin of a tile lies: its houses fill the box (west, south, east, north in degrees) exactly."""
    lon, lat = math.radians((box[0] + box[2]) / 2), math.radians((box[1] + box[3]) / 2)
    n = A / math.sqrt(1 - E2 * math.sin(lat) ** 2)
    up = np.array([math.cos(lat) * math.cos(lon), math.cos(lat) * math.sin(lon), math.sin(lat)])
    east = np.array([-math.sin(lon), math.cos(lon), 0.0])
    north = np.cross(up, east)
    t = np.array([(n + 90) * up[0], (n + 90) * up[1], (n * (1 - E2) + 90) * up[2]]) - (p.min(0) + p.max(0)) / 2
    for _ in range(6):
        la, lo, h = geographic(p + t)
        t = t + east * math.radians((box[0] + box[2]) / 2 - (lo.min() + lo.max()) / 2) * n * math.cos(lat) + north * math.radians((box[1] + box[3]) / 2 - (la.min() + la.max()) / 2) * n
        t = t + up * (80 - np.median(h))
    return t


def houses(path, box):
    """The houses of one tile: [{pts, tris: [(corners 3x3, uv 3x2, picture, normal, area)], storeys, address}]."""
    g = Glb(open(path, "rb").read())
    info = g.table()
    prims = []
    for prim in g.j["meshes"][0]["primitives"]:
        at = prim["attributes"]
        p = g.accessor(at["POSITION"]).astype(float)
        prims.append((prim, np.stack([p[:, 0], -p[:, 2], p[:, 1]], 1)))
    t = shift(np.concatenate([p for _, p in prims]), box)
    out = {}
    for prim, p in prims:
        at = prim["attributes"]
        if "TEXCOORD_0" not in at: continue
        p = city(p + t)
        uv = g.accessor(at["TEXCOORD_0"]).astype(float)
        f = g.accessor(at["_FEATURE_ID_0"])[:, 0].astype(int)
        idx = g.accessor(prim["indices"])[:, 0].astype(int) if "indices" in prim else np.arange(len(p))
        tri = idx.reshape(-1, 3)
        tex = g.j["materials"][prim["material"]]["pbrMetallicRoughness"]["baseColorTexture"]["index"]
        img = np.asarray(Image.open(io.BytesIO(g.view(g.j["images"][g.j["textures"][tex]["source"]]["bufferView"])[0])).convert("RGB"))
        q = p[tri]
        n = np.cross(q[:, 1] - q[:, 0], q[:, 2] - q[:, 0])
        size = np.linalg.norm(n, axis=1)
        for k in np.flatnonzero(size > 0.02):
            one = int(f[tri[k, 0]])
            h = out.setdefault(one, dict(tris=[], address=info["address"][one] if "address" in info else "", storeys=info["storeysAboveGround"][one] if "storeysAboveGround" in info else 0))
            h["tris"].append((q[k], uv[tri[k]], img, n[k] / size[k], size[k] / 2))
    for h in out.values():
        h["pts"] = np.concatenate([x[0] for x in h["tris"]])
        h["low"] = h["pts"][:, 1].min()
        foot = h["pts"][h["pts"][:, 1] < h["low"] + 1.5]
        h["mid"] = (foot[:, [0, 2]].min(0) + foot[:, [0, 2]].max(0)) / 2
    return list(out.values())


def paint(tris, d, o):
    """Straight-on picture of all these triangles, seen against o; d points to the left. Black where nothing is.
    Returns picture, u at its left edge, top height."""
    all = np.concatenate([x[0] for x in tris])
    u = all @ d
    u1, y1 = u.max(), all[:, 1].max()
    W, H = int((u1 - u.min()) * SCALE) + 1, int((y1 - all[:, 1].min()) * SCALE) + 1
    pic, depth = np.zeros((H, W, 3), "u1"), np.full((H, W), -1e9)
    for q, t, img, _, _ in tris:
        x, y, z = (u1 - q @ d) * SCALE, (y1 - q[:, 1]) * SCALE, q @ o
        lo, hi = np.floor([x.min(), y.min()]).astype(int), np.ceil([x.max(), y.max()]).astype(int) + 1
        gx, gy = np.meshgrid(np.arange(max(lo[0], 0), min(hi[0], W)), np.arange(max(lo[1], 0), min(hi[1], H)))
        den = (y[1] - y[2]) * (x[0] - x[2]) + (x[2] - x[1]) * (y[0] - y[2])
        if abs(den) < 1e-6 or not gx.size: continue
        a = ((y[1] - y[2]) * (gx - x[2]) + (x[2] - x[1]) * (gy - y[2])) / den
        b = ((y[2] - y[0]) * (gx - x[2]) + (x[0] - x[2]) * (gy - y[2])) / den
        c = 1 - a - b
        zz = a * z[0] + b * z[1] + c * z[2]
        ok = (a > -0.02) & (b > -0.02) & (c > -0.02) & (zz > depth[gy, gx])
        s = a[..., None] * t[0] + b[..., None] * t[1] + c[..., None] * t[2]
        ih, iw = img.shape[:2]
        pic[gy[ok], gx[ok]] = np.maximum(img[np.clip((s[..., 1] * ih).astype(int), 0, ih - 1), np.clip((s[..., 0] * iw).astype(int), 0, iw - 1)][ok], 1)
        depth[gy[ok], gx[ok]] = zz[ok]
    return pic, u1, y1


def views(h):
    """The sides of a house, all planes of one direction no more than 3.5 m apart in one picture:
    [{out, wide, foot, top (metres above the ground), at (its middle), pic}]."""
    walls = [t for t in h["tris"] if abs(t[3][1]) < 0.35]
    sides = []
    for t in sorted(walls, key=lambda t: -t[4]):
        o = t[3] * [1, 0, 1]
        o = o / np.linalg.norm(o)
        z = float(t[0].mean(0) @ o)
        for s in sides:
            if s[0] @ o > 0.97 and abs(float(t[0].mean(0) @ s[0]) - s[1]) < 3.5:
                s[2].append(t)
                break
        else: sides.append((o, z, [t]))
    out = []
    for o, z, tris in sides:
        d = np.array([-o[2], 0, o[0]])
        # the model turns left into right for one who stands in the street: d points to the left
        pic, u1, y1 = paint(tris, d, o)
        if pic.shape[1] < 2.0 * SCALE or pic.shape[0] < 2.0 * SCALE or pic.shape[1] > 150 * SCALE: continue
        wide = pic.shape[1] / SCALE
        at = d * (u1 - wide / 2) + o * z
        out.append(dict(out=o[[0, 2]], wide=wide, top=y1 - h["low"], foot=y1 - pic.shape[0] / SCALE - h["low"], at=at[[0, 2]], left=u1, size=sum(t[4] for t in tris), pic=pic))
    return out


def roof(h):
    """The colour in the middle half of the sloping roofs, or of flat ones."""
    got = []
    for q, t, img, n, size in h["tris"]:
        if n[1] < 0.35: continue
        for w in ((1, 1, 1), (4, 1, 1), (1, 4, 1), (1, 1, 4), (3, 3, 1), (1, 3, 3), (3, 1, 3)):
            s = (t * np.array(w)[:, None]).sum(0) / sum(w)
            got.append((size, n[1], *img[min(int(np.clip(s[1], 0, 1) * img.shape[0]), img.shape[0] - 1), min(int(np.clip(s[0], 0, 1) * img.shape[1]), img.shape[1] - 1)]))
    return np.array(got, float).reshape(-1, 5)
