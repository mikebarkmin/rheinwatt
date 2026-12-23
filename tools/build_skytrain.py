"""The beams of the SkyTrain at Düsseldorf airport, from OpenStreetMap: city/map/skytrain.json for scripts/skytrain.gd.

  python tools/build_skytrain.py duesseldorf-regbez-latest.osm.pbf city/duesseldorf        (needs osmium and what city_terrain.py needs)

Lines as [x, y, z, ...] in city metres, a point every 6 m or less, y = underside of the beam. The course is mapped; the heights are
estimated: 9 m above the ground, 13 m where the map puts the line on the third level at the terminals, evened out along the line."""
import json, math, sys
import numpy as np, osmium
import aerial
from city_terrain import Terrain


class Beams(osmium.SimpleHandler):
    def __init__(self): super().__init__(); self.lines = []

    def way(self, w):
        if w.tags.get("railway") != "monorail" or w.tags.get("tunnel", "no") != "no": return
        ps = [(n.ref, *aerial.metres(n.lat, n.lon)) for n in w.nodes]
        if -13000 < ps[0][1] < 15000 and -13500 < ps[0][2] < 7000: self.lines.append((float(w.tags.get("layer", "1")), ps))


beams = Beams(); beams.apply_file(sys.argv[1], locations=True); land = Terrain(sys.argv[2])
at, lines = {}, []
for layer, ps in beams.lines:
    line = []
    for (a, ax, az), (b, bx, bz) in zip(ps, ps[1:]):
        n = max(1, math.ceil(math.dist((ax, az), (bx, bz)) / 6))
        for k in range(n):
            key = a if k == 0 else (a, b, k); at.setdefault(key, [ax + (bx - ax) * k / n, az + (bz - az) * k / n, layer]); line.append(key)
    at.setdefault(b, [bx, bz, layer]); line.append(b); lines.append(line)
near = {k: set() for k in at}
for line in lines:
    for a, b in zip(line, line[1:]): near[a].add(b); near[b].add(a)
keys = list(at); y = dict(zip(keys, land.at(np.array([at[k][:2] for k in keys])) + np.array([13.0 if at[k][2] >= 3 else 9.0 for k in keys])))
for _ in range(150): y = {k: .5 * y[k] + .5 * sum(y[n] for n in near[k]) / len(near[k]) for k in keys}
json.dump([[round(v, 2) for k in line for v in (at[k][0], y[k], at[k][1])] for line in lines], open("city/map/skytrain.json", "w"), separators=(",", ":"))
print(len(lines), "beams,", round(sum(math.dist(at[a][:2], at[b][:2]) for l in lines for a, b in zip(l, l[1:]))), "m")
