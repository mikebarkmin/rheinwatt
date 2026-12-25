#!/usr/bin/env python3
"""Which trams and buses run where, for the signs on their fronts: city/map/lines.json, from the route relations of an OpenStreetMap extract.
    python tools/build_lines.py EXTRACT.osm.pbf city/map        (needs osmium and shapely)
Each line and direction: [number, destination, 0 tram / 1 light rail / 2 bus, colour, [x, z, x, z, ...]] with whole metres in the game's coordinates, in the order it is driven."""
import collections, json, math, re, sys
import osmium
from shapely.geometry import LineString

LAT, LON = 51.24, 6.75                                      # as in scripts/streets.gd
X0, Z0, X1, Z1 = -12720, -13410, 15510, 6960
KINDS = {"tram": 0, "light_rail": 1, "subway": 1, "bus": 2}
SKIP = re.compile(r"^(N|E|TB|SEV|AST|BB|O\d|R\d|SL|F-|T\d|DL)|E$|T$|/|,| ")      # night buses, school runs, replacements


def place(lat, lon):
    return math.radians(lon - LON) * 6371000 * math.cos(math.radians(LAT)), -math.radians(lat - LAT) * 6371000


def short(name):
    """As a sign on a tram would have it."""
    name = re.sub(r"\(.*?\)|, .*", "", name or "").strip()
    name = re.sub(r"^(Düsseldorf|D-|Neuss,|D\.)[ -]?(?=\S)", "", name) if not name.endswith(("Düsseldorf Hbf",)) else "Düsseldorf Hbf"
    name = name if name != "Hbf" else "Düsseldorf Hbf"
    name = re.sub(r"^.*MERKUR.*$", "Arena/Messe Nord", name)
    name = re.sub(r"^(Meerbusch|Ratingen|Mettmann|Erkrath|Hilden|Haan|Langenfeld|Monheim|Kaarst|Korschenbroich)[ ,-]+(\1)", r"\1", name)
    name = name.replace("Straße", "Str").replace("straße", "str").replace("Bahnhof", "Bf").replace("Hauptbf", "Hbf").replace("Hauptbahnhof", "Hbf").replace("Busbahnhof", "Busbf").replace("S-Bf", "S").replace("  ", " ").replace("Flughafen Terminal S U", "Flughafen Terminal")
    name = re.split(r" ?/ ?", name)[0] if len(name) > 24 else name
    return name.strip(" -/")


class Read(osmium.SimpleHandler):
    def __init__(self):
        super().__init__(); self.lines = []; self.need = set()

    def relation(self, r):
        t = dict(r.tags)
        if t.get("type") != "route" or t.get("route") not in KINDS or not t.get("ref") or not t.get("to") or t.get("network") not in ("VRR", "Verkehrsverbund Rhein-Ruhr") or KINDS[t["route"]] == 2 and SKIP.search(t["ref"]): return
        ways = [m.ref for m in r.members if m.type == "w" and not m.role.startswith("platform") and not m.role.startswith("stop")]
        self.lines.append((t["ref"], short(t["to"]), KINDS[t["route"]], t.get("colour", ""), ways)); self.need.update(ways)


class Ways(osmium.SimpleHandler):
    def __init__(self, need):
        super().__init__(); self.need = need; self.at = {}

    def way(self, w):
        if w.id in self.need: self.at[w.id] = [(n.ref, *place(n.lat, n.lon)) for n in w.nodes if n.location.valid()]


def main():
    r = Read(); r.apply_file(sys.argv[1])
    w = Ways(r.need); w.apply_file(sys.argv[1], locations=True)
    out, seen = [], set()
    for ref, to, kind, colour, ways in r.lines:
        ways = [w.at[i] for i in ways if len(w.at.get(i, [])) > 1]
        run = []; runs = []
        for k, way in enumerate(ways):                       # members are in order, but each way points where it likes
            if run and way[0][0] == run[-1][0]: run += way[1:]
            elif run and way[-1][0] == run[-1][0]: run += way[::-1][1:]
            else:
                if len(run) > 1: runs.append(run)
                on = {p[0] for p in ways[k + 1]} if k + 1 < len(ways) else set()
                run = list(way[::-1]) if way[0][0] in on and way[-1][0] not in on else list(way)
        if len(run) > 1: runs.append(run)
        for run in runs:
            part = []                                        # what lies on the map
            for p in run + [None]:
                if p and X0 < p[1] < X1 and Z0 < p[2] < Z1: part.append(p[1:]); continue
                if len(part) > 1 and LineString(part).length > 250:
                    line = [round(c) for q in LineString(part).simplify(4).coords for c in q]
                    if (key := (ref, to, tuple(line))) not in seen: seen.add(key); out.append([ref, to, kind, colour.lstrip("#").lower(), line])
                part = []
    out.sort(key=lambda x: (x[2], x[0], x[1]))
    path = sys.argv[2] + "/lines.json"
    open(path, "w").write("[\n" + ",\n".join(json.dumps(x, ensure_ascii=False, separators=(",", ":")) for x in out) + "\n]\n")
    print(len(out), "pieces of", len({x[0] for x in out}), "lines;", collections.Counter(x[2] for x in out), sorted({x[0] + " " + x[1] for x in out}))


main()
