"""Turns the bicycle rides of a Polar data export into routes for the game. Everything stays on this computer.

  python3 tools/polar_rides.py polar-user-data-export_... [how many, 20]

Takes rides that run mostly inside the city map (AREA in scripts/streets.gd), the newest version of each tour, and writes
them to my_rides/, where the menu finds them. That folder and the export are in .gitignore. Only training sessions with
a track are read; pulse, power and everything else in the export are not used."""
import glob, json, math, os, re, sys

CYCLING = ("38", "2", "3", "72", "73", "74")       # Polar's numbers; walks with number 3 fall out by their speed
HERE = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))


def area():
    lon, lat, w, h = map(float, re.search(r"const AREA := Rect2\(([^)]*)\)", open(HERE + "/scripts/streets.gd").read()).group(1).split(","))
    return lon + .004, lat + .004, lon + w - .004, lat + h - .004


def rides(folder, box):
    for f in glob.glob(folder + "/training-session_*.json"):
        for e in json.load(open(f)).get("exercises", []):
            far, took = e.get("distanceMeters") or 0, (e.get("durationMillis") or 0) / 1000
            if (e.get("sport") or {}).get("id") not in CYCLING or far < 8000 or far / max(took, 1) < 3.2: continue
            way = ((e.get("routes") or {}).get("route") or {}).get("wayPoints") or []
            way = [(p["latitude"], p["longitude"], p.get("altitude")) for p in way if p.get("latitude") is not None]
            if len(way) < 100: continue
            inside = sum(box[0] < lon < box[2] and box[1] < lat < box[3] for lat, lon, _ in way) / len(way)
            if inside > .6: yield e["startTime"], far, way


def main(folder, count=20):
    out, seen, names, n = HERE + "/my_rides", [], set(), 0
    os.makedirs(out, exist_ok=True)
    for start, far, way in sorted(rides(folder, area()), key=lambda r: r[0], reverse=True):
        cells = {(round(lat * 370), round(lon * 232)) for lat, lon, _ in way}      # about 300 m
        if any(len(cells & other) > .7 * min(len(cells), len(other)) for other in seen): continue      # ridden before
        seen.append(cells)
        name = f"{start[:10]} {far / 1000:.0f} km"
        if os.path.exists(f"{out}/{name}.gpx") and name in names: name += " " + start[11:16].replace(":", "")
        names.add(name)
        with open(f"{out}/{name}.gpx", "w") as f:
            f.write('<?xml version="1.0"?>\n<gpx version="1.1" creator="Cycloride"><trk><trkseg>\n')
            last = None
            for lat, lon, ele in way:                # a point every 5 m is enough
                if last and math.hypot((lat - last[0]) * 111195, (lon - last[1]) * 69600) < 5: continue
                last = lat, lon
                f.write(f'<trkpt lat="{lat:.6f}" lon="{lon:.6f}">' + (f"<ele>{ele:.1f}</ele>" if ele is not None else "") + "</trkpt>\n")
            f.write("</trkseg></trk></gpx>\n")
        n += 1
        if n == count: break
    print(n, "rides written to", out)


if __name__ == "__main__":
    if len(sys.argv) < 2: sys.exit(__doc__)
    main(sys.argv[1], int(sys.argv[2]) if len(sys.argv) > 2 else 20)
