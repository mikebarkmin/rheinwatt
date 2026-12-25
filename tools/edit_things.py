"""Adds and takes away trees and street furniture in the finished map (city/map/trees.bin, life.json). Needs numpy and none of the original data.

    python3 tools/edit_things.py show LAT LON METRES                 # the trees and things of life.json around a place
    python3 tools/edit_things.py tree LAT LON TALL WIDE [KIND]       # KIND as in Flora.of_city: 0 any, 1 plane, 4 poplar, 6 chestnut, 9 clipped to a ball
    python3 tools/edit_things.py thing LAT LON NAME [TURN] [LOOK]    # NAME from Furniture.KINDS, TURN in degrees
    python3 tools/edit_things.py clear LAT LON METRES                # takes both away there

Fly mode (F3) shows the coordinates of a place."""
import json, struct, sys
import numpy as np
from edit_streets import place

TREES, LIFE = "city/map/trees.bin", "city/map/life.json"


def trees():
    b = open(TREES, "rb").read(); n = struct.unpack("<I", b[4:8])[0]
    return np.c_[np.frombuffer(b, "<f4", n * 4, 8).reshape(-1, 4), np.frombuffer(b, "u1", n, 8 + 16 * n)].astype(float)


def save_trees(a):
    with open(TREES, "wb") as f: f.write(b"CTRE" + struct.pack("<I", len(a)) + a[:, :4].astype("<f4").tobytes() + a[:, 4].astype("u1").tobytes())


def life():
    with open(LIFE) as f: return json.load(f)


def save_life(d):
    with open(LIFE, "w") as f: json.dump(d, f, ensure_ascii=False, separators=(",", ":"))


def add_trees(rows): save_trees(np.vstack([trees(), np.array(rows, float)]))       # x, z, height, crown, kind


def add_things(rows): d = life(); d["things"] += [[r[0]] + [round(float(v), 3) for v in r[1:4]] + [int(r[4])] for r in rows]; save_life(d)      # name, x, z, turn, look


def main(what, lat, lon, *rest):
    p = place(lat, lon)
    if what == "tree": return add_trees([[*p, float(rest[0]), float(rest[1]), int(rest[2]) if len(rest) > 2 else 0]])
    if what == "thing": return add_things([[rest[0], *p, np.radians(float(rest[1]) if len(rest) > 1 else 0), rest[2] if len(rest) > 2 else 0]])
    r = float(rest[0]); t = trees(); near = np.hypot(*(t[:, :2] - p).T) < r; d = life(); mine = [x for x in d["things"] if np.hypot(x[1] - p[0], x[2] - p[1]) < r]
    for x in t[near]: print("tree %.1f %.1f  %.1f m high, %.1f m wide, kind %d" % tuple(x))
    for x in mine: print(*x)
    if what == "clear": save_trees(t[~near]); d["things"] = [x for x in d["things"] if x not in mine]; save_life(d)


if __name__ == "__main__":
    if len(sys.argv) < 5: sys.exit(__doc__)
    main(*sys.argv[1:])
