"""Corrects single streets in the finished map, city/map/streets.bin. Needs numpy and none of the original data.

    python3 tools/edit_streets.py show LAT LON                 # the streets around a place, with their numbers
    python3 tools/edit_streets.py move LAT LON EAST SOUTH      # moves the nearest point of a street by so many metres, at most 5
    python3 tools/edit_streets.py lift LAT LON UP              # and this one its height
    python3 tools/edit_streets.py set WAY FIELD=VALUE ...      # width, park_r, park_l, walk_r, walk_l, bike_r, bike_l in decimetres; made: 0 asphalt, 1 loose, 2 stones

Fly mode (F3) shows the coordinates of a place."""
import math, sys
import numpy as np
from round_bends import read, write

FILE = "city/map/streets.bin"
FIELDS = "width", "park_r", "park_l", "walk_r", "walk_l", "bike_r", "bike_l", "made"


def place(lat, lon):
    return np.array([math.radians(float(lon) - 6.75) * 6371000 * math.cos(math.radians(51.24)), -math.radians(float(lat) - 51.24) * 6371000])


def main(what, *rest):
    head, s = read(FILE)
    if what == "set":
        way = int(rest[0])
        for pair in rest[1:]:
            name, value = pair.split("=")
            if name not in FIELDS or not 0 <= int(value) <= 255: sys.exit("cannot set " + pair)
            s[name] = s[name].copy(); print(name, s[name][way], "->", value); s[name][way] = int(value)
        return write(FILE, head, s)
    P = s["nodes"].reshape(-1, 3).copy(); p = place(*rest[:2]); far = np.hypot(*(P[:, [0, 2]] - p).T)
    if what == "show":
        a, b = P[s["sa"]][:, [0, 2]], P[s["sb"]][:, [0, 2]]; d = b - a
        t = np.clip(((p - a) * d).sum(1) / np.maximum((d * d).sum(1), .01), 0, 1); off = np.hypot(*(a + d * t[:, None] - p).T)
        seen = set()
        for i in np.argsort(off)[:60]:
            w = int(s["sway"][i])
            if off[i] > 25 or w in seen: continue
            seen.add(w); print("way %d, %.1f m away: %s %s," % (w, off[i], head["kinds"][s["kind"][w]], head["names"][s["wname"][w]]), *("%s=%d" % (f, s[f][w]) for f in FIELDS))
        return
    n = int(far.argmin())
    if far[n] > 5: sys.exit("no point of a street within 5 m, the nearest is %.1f m away" % far[n])
    old = P[n].copy()
    if what == "move":
        east, south = float(rest[2]), float(rest[3])
        if math.hypot(east, south) > 5: sys.exit("at most 5 m")
        P[n, 0] += east; P[n, 2] += south
    elif what == "lift": P[n, 1] += float(rest[2])
    else: sys.exit(__doc__)
    print("point", n, old.round(2), "->", P[n].round(2)); s["nodes"] = P; write(FILE, head, s)


if __name__ == "__main__":
    if len(sys.argv) < 4: sys.exit(__doc__)
    main(*sys.argv[1:])
