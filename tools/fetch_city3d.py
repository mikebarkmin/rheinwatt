"""Downloads the city's textured 3D buildings as reference for facades: about 1 GB for the default area.

  python tools/fetch_city3d.py reference/city3d [WEST SOUTH EAST NORTH]

Source: Landeshauptstadt Düsseldorf, Vermessungs- und Katasteramt, Datenlizenz Deutschland Zero 2.0
(https://duesseldorf.virtualcitymap.de, layer "Gebäude LoD2 texturiert"). One file at a time, with pauses; start it
again to go on where it stopped. Each .glb holds the houses of a 95 m square with photos of their walls and a table of
addresses, storeys and roof types. index.json lists the squares: file -> [west, south, east, north]."""
import gzip, json, math, os, sys, time, urllib.parse, urllib.request

ROOT = "https://duesseldorf.virtualcitymap.de/public/datasource-data/31cdc36b-6110-42c5-98c3-150940c98b7a/tileset.json"
AREA = (6.70, 51.215, 6.785, 51.262)     # Heerdt, Lörick, Niederkassel, Oberkassel and the old town


def get(url):
    for k in range(5):
        time.sleep(.8 + 20 * k)
        try: b = urllib.request.urlopen(urllib.request.Request(url, headers={"User-Agent": "cycling-game/1.0"}), timeout=40).read(); break
        except OSError as e:
            print("again", e, flush=True)
            if k == 4: raise
    return gzip.decompress(b) if b[:2] == b"\x1f\x8b" else b


def main(folder, area):
    os.makedirs(folder, exist_ok=True)
    index, todo = {}, [ROOT]

    def walk(t, url):
        r = t["boundingVolume"].get("region"); box = [math.degrees(v) for v in r[:4]] if r else None
        if box and (box[0] > area[2] or box[2] < area[0] or box[1] > area[3] or box[3] < area[1]): return
        for c in ([t["content"]] if t.get("content") else []) + t.get("contents", []):
            v = urllib.parse.urljoin(url, c.get("uri") or c.get("url"))
            if v.endswith(".json"): todo.append(v)
            elif not t.get("children"): index["_".join(v.split("/")[-3:])] = [v, box]
        for k in t.get("children", []): walk(k, url)
    while todo:
        u = todo.pop(); walk(json.loads(get(u))["root"], u)
    json.dump({k: v[1] for k, v in sorted(index.items())}, open(os.path.join(folder, "index.json"), "w"), indent=0)
    print(len(index), "squares", flush=True)
    total = 0
    for n, (name, (url, _)) in enumerate(sorted(index.items())):
        path = os.path.join(folder, name)
        if not os.path.exists(path):
            b = get(url)
            with open(path + ".part", "wb") as f: f.write(b)
            os.replace(path + ".part", path)
        total += os.path.getsize(path)
        if n % 50 == 0: print(n, round(total / 1e6), "MB", flush=True)
    print("DONE", len(index), round(total / 1e6), "MB")


if __name__ == "__main__": main(sys.argv[1], tuple(map(float, sys.argv[2:6])) if len(sys.argv) > 5 else AREA)
