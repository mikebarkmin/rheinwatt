"""The trees on public ground in Düsseldorf, from the city's 3D map: city/map/trees.bin

  pip install numpy
  python tools/build_trees.py CACHE_FOLDER city/map
  python tools/build_trees.py mend city/map          only corrects the file that is there, without downloads

Source: Landeshauptstadt Düsseldorf, Vermessungs- und Katasteramt, Datenlizenz Deutschland Zero 2.0
(https://duesseldorf.virtualcitymap.de, layer "Bäume im öffentlichen Raum"). About 250 small files, fetched one by one.
Layout: "CTRE", count, then x, z (metres, see build_streets.py), height, crown diameter as float32 and the kind as uint8."""
import collections, gzip, json, math, os, re, struct, sys, time, urllib.parse, urllib.request
import numpy as np

ROOT = "https://duesseldorf.virtualcitymap.de/public/datasource-data/af7adf07-335b-4a54-aaf0-ac1c03c38db2/tileset.json"
BOX = [math.radians(v) for v in (6.56, 51.17, 6.98, 51.37)]
LAT0, LON0, R = 51.24, 6.75, 6371000.0
# kind: 0 broad crown, 1 plane tree, 2 conifer, 3 light and airy (birch, robinia), 4 column, 5 red leaves, 6 dark and dense, 7 blossom tree
KINDS = [(5, r"atropurp|purpurea|royal red|crimson|^prunus.*nigra|schwedleri|faassen"), (4, r"fastigiata|columnar|italica|pyramidalis|stricta|erecta"),
         (2, r"^(pinus|picea|abies|cedrus|larix|taxus|thuja|metaseq|taxodium|sequoia|chamaecy|pseudotsuga|cupress|tsuga|juniper)"),
         (1, r"^platanus"), (3, r"^(betula|robinia|gleditsia|salix|sophora|styphnolob|fraxinus|sorbus|populus|alnus)"),
         (7, r"^(prunus|malus|magnolia|crataegus|pyrus|amelanchier|cercis)"), (6, r"^(aesculus|quercus|fagus|castanea|juglans)")]


def fetch(url, cache):
    path = os.path.join(cache, urllib.parse.quote(url.split("38db2/")[1], safe=""))
    if os.path.exists(path): return open(path, "rb").read()
    for k in range(4):
        time.sleep(.6 + 15 * k)
        try: b = urllib.request.urlopen(urllib.request.Request(url, headers={"User-Agent": "cycling-game/1.0"}), timeout=30).read(); break
        except OSError:
            if k == 3: raise
    b = gzip.decompress(b) if b[:2] == b"\x1f\x8b" else b
    open(path, "wb").write(b)
    return b


def leaves(tile, url, cache, place=np.eye(4)):
    """Address and placement of every tile in the area."""
    if "transform" in tile: place = place @ np.array(tile["transform"], float).reshape(4, 4).T
    r = tile["boundingVolume"].get("region")
    if r and not (r[0] <= BOX[2] and r[2] >= BOX[0] and r[1] <= BOX[3] and r[3] >= BOX[1]): return
    for c in ([tile["content"]] if tile.get("content") else []) + tile.get("contents", []):
        v = urllib.parse.urljoin(url, c.get("uri") or c.get("url"))
        if v.endswith(".json"): yield from leaves(json.loads(fetch(v, cache))["root"], v, cache, place)
        else: yield v, place
    for k in tile.get("children", []): yield from leaves(k, url, cache, place)


def matrix(n):
    if "matrix" in n: return np.array(n["matrix"], float).reshape(4, 4).T
    m = np.eye(4)
    if "rotation" in n:
        x, y, z, w = n["rotation"]
        m[:3, :3] = [[1 - 2 * (y * y + z * z), 2 * (x * y - z * w), 2 * (x * z + y * w)], [2 * (x * y + z * w), 1 - 2 * (x * x + z * z), 2 * (y * z - x * w)], [2 * (x * z - y * w), 2 * (y * z + x * w), 1 - 2 * (x * x + y * y)]]
    m[:3, :3] *= n.get("scale", [1, 1, 1]); m[:3, 3] = n.get("translation", [0, 0, 0])
    return m


def trees(b):
    size = struct.unpack("<I", b[12:16])[0]; g = json.loads(b[20:20 + size]); start = 20 + size + 8
    offset, buffers = start, []
    for x in g["buffers"]:                         # one after the other in the binary chunk, or a single one
        buffers.append(offset)
    views = g["bufferViews"]

    def raw(i): v = views[i]; o = buffers[v.get("buffer", 0)] + v.get("byteOffset", 0); return b[o:o + v["byteLength"]]

    def access(i):
        a = g["accessors"][i]; t = {5126: "<f4", 5123: "<u2", 5125: "<u4", 5121: "u1", 5122: "<i2", 5120: "i1"}[a["componentType"]]
        w = {"SCALAR": 1, "VEC2": 2, "VEC3": 3, "VEC4": 4}[a["type"]]
        v = views[a["bufferView"]]; d = raw(a["bufferView"])[a.get("byteOffset", 0):]; step = v.get("byteStride", 0); s = np.dtype(t).itemsize * w
        if step and step != s: d = b"".join(d[k * step:k * step + s] for k in range(a["count"]))
        return np.frombuffer(d[:s * a["count"]], t).reshape(a["count"], w)

    table = g["extensions"]["EXT_structural_metadata"]["propertyTables"][0]; n = table["count"]

    def text(k):
        p = table["properties"][k]; o = np.frombuffer(raw(p["stringOffsets"])[:4 * (n + 1)], "<u4"); s = raw(p["values"])
        return [s[o[i]:o[i + 1]].decode("utf-8", "replace") for i in range(n)]

    def number(k): return np.frombuffer(raw(table["properties"][k]["values"])[:8 * n], "<f8")
    high, crown, species, ident, kind, state = number("height"), number("crownDiameter"), text("species"), text("id"), text("typ"), text("status")
    out = []

    def visit(i, m):
        node = g["nodes"][i]; m = m @ matrix(node); e = node.get("extensions", {})
        if "EXT_mesh_gpu_instancing" in e:
            at = e["EXT_mesh_gpu_instancing"]["attributes"]
            pos = access(at["TRANSLATION"]).astype(float); ids = access(at["_FEATURE_ID_0"])[:, 0].astype(int)
            pos = (m @ np.c_[pos, np.ones(len(pos))].T).T[:, :3]
            for p, f in zip(pos, ids): out.append((ident[f], p[0], -p[2], p[1], high[f], crown[f], species[f], kind[f], state[f]))
        for c in node.get("children", []): visit(c, m)
    for i in g["scenes"][g.get("scene", 0)]["nodes"]: visit(i, np.eye(4))
    return out


def plane(x, y, z):                                # earth-centred to city metres
    a, f = 6378137.0, 1 / 298.257223563; e = f * (2 - f); p = math.hypot(x, y); lat = math.atan2(z, p * (1 - e))
    for _ in range(4):
        n = a / math.sqrt(1 - e * math.sin(lat) ** 2); lat = math.atan2(z + e * n * math.sin(lat), p)
    return math.radians(math.degrees(math.atan2(y, x)) - LON0) * R * math.cos(math.radians(LAT0)), -math.radians(math.degrees(lat) - LAT0) * R


def mend(a):
    """Slips in the register: heights typed ten times too high."""
    slip = (a[:, 2] >= 15) & (a[:, 2] >= 14 * a[:, 3])
    a[slip, 2] /= 10
    print(slip.sum(), "heights corrected")
    return a


def save(a, folder):
    with open(os.path.join(folder, "trees.bin"), "wb") as f:
        f.write(b"CTRE" + struct.pack("<I", len(a)) + a[:, :4].astype("<f4").tobytes() + a[:, 4].astype("u1").tobytes())


def again(folder):
    """Applies mend() to the file that is there."""
    b = open(os.path.join(folder, "trees.bin"), "rb").read(); n = struct.unpack("<I", b[4:8])[0]
    save(mend(np.c_[np.frombuffer(b, "<f4", n * 4, 8).reshape(-1, 4).astype(float), np.frombuffer(b, "u1", n, 8 + 16 * n)]), folder)


def main(cache, folder):
    os.makedirs(cache, exist_ok=True)
    seen, rows, count = set(), [], collections.Counter()
    for url, place in leaves(json.loads(fetch(ROOT, cache))["root"], ROOT, cache):
        for ident, x, y, z, high, crown, species, typ, state in trees(fetch(url, cache)):
            if ident in seen: continue
            x, y, z = (place @ [x, y, z, 1])[:3]
            seen.add(ident); count[state] += 1
            if state not in ("Baum vorhanden", "", "NODATA"): continue
            s = species.lower()
            k = next((k for k, r in KINDS if re.search(r, s)), 2 if typ == "Nadelbaum" else 0)
            high = high if 1.5 < high < 50 else 8.0; crown = crown if .8 < crown < 35 else high * .5
            rows.append((*plane(x, y, z), high, crown, k))
    a = mend(np.array(rows))
    print(len(a), "trees", count.most_common(5), "x", a[:, 0].min(), a[:, 0].max(), "z", a[:, 1].min(), a[:, 1].max(), "median height, crown", np.median(a[:, 2]), np.median(a[:, 3]), "kinds", np.bincount(a[:, 4].astype(int)))
    save(a, folder)


if __name__ == "__main__": again(sys.argv[2]) if sys.argv[1] == "mend" else main(*sys.argv[1:3])
