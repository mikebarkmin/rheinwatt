"""Rounds the bends of the finished street network, city/map/streets.bin, in place.

The map draws a curve as a few straight pieces. Where exactly two pieces meet at an angle this puts a short curve in place of the corner,
at most CUT metres inside it. Junctions, bridges, tunnels and rails stay as they are. The network notes that it is done, so a second
run does nothing.

This works on the finished map alone and needs none of the original data:
    python3 tools/round_bends.py [city/map/streets.bin]"""
import json, math, struct, sys
import numpy as np

CUT = 1.1
MARGIN = 6.0                        # metres of slack around a piece in the grid, as tools/build_streets.py has it
ROAD, RAIL = 14, 20
BRIDGE, TUNNEL = 2, 4
LAND = -12720, -13410, 15510, 6960     # as Streets.LAND: beyond it the map ends, and the last piece must reach across


def read(path):
    b = open(path, "rb").read(); n = struct.unpack("<I", b[4:8])[0]; head = json.loads(b[8:8 + n]); at, out = 8 + n, {}
    for name, kind, size in head["arrays"]: out[name] = np.frombuffer(b[at:at + size], "<" + kind); at += size
    return head, out


def write(path, head, data):
    blobs = [np.asarray(data[name]).astype("<" + kind).tobytes() for name, kind, _ in head["arrays"]]
    head = {**head, "arrays": [[a[0], a[1], len(b)] for a, b in zip(head["arrays"], blobs)]}
    text = json.dumps(head, ensure_ascii=False).encode()
    with open(path, "wb") as f: f.write(b"CRST" + struct.pack("<I", len(text)) + text + b"".join(blobs))


def curves(s):
    """Node -> [(share of the first piece, share of the second piece, points on the curve)] for every bend to round."""
    P, A, B, W = s["nodes"].reshape(-1, 3).astype(float), s["sa"], s["sb"], s["sway"]
    many = np.bincount(A, minlength=len(P)) + np.bincount(B, minlength=len(P)); at = {}
    for i in np.flatnonzero((many[A] == 2) | (many[B] == 2)):
        for n in (A[i], B[i]):
            if many[n] == 2: at.setdefault(int(n), []).append(int(i))
    half = s["width"] / 20 + np.maximum(s["park_r"].astype(int) + s["walk_r"], s["park_l"].astype(int) + s["walk_l"]) / 10
    out = {}
    for n, (i, j) in at.items():
        if i == j: continue
        k, l = s["kind"][W[i]], s["kind"][W[j]]
        if k >= ROAD and not (s["sride"][i] and s["sride"][j]): continue       # a footpath beside the road
        if max(k, l) >= RAIL or (k < ROAD) != (l < ROAD) or (s["flags"][W[i]] | s["flags"][W[j]]) & (BRIDGE | TUNNEL): continue
        a, b = P[B[i] if A[i] == n else A[i]], P[B[j] if A[j] == n else A[j]]
        if not all(LAND[0] < p[0] < LAND[2] and LAND[1] < p[2] < LAND[3] for p in (a, P[n], b)): continue
        u, v = P[n] - a, b - P[n]; lu, lv = math.hypot(u[0], u[2]), math.hypot(v[0], v[2])
        if min(lu, lv) < 1.5: continue
        angle = abs(math.atan2(u[0] * v[2] - u[2] * v[0], u[0] * v[0] + u[2] * v[2]))
        if not math.radians(13) < angle < math.radians(120): continue
        r = min(.45 * lu, .45 * lv, 2 * CUT / math.sin(angle / 2), 14)
        if r < .6 or r / math.tan(angle / 2) < max(half[W[i]], half[W[j]]) + .5: continue      # its inner edge would fold over
        p, q = P[n] - u * r / lu, P[n] + v * r / lv
        parts = 2 if angle < math.radians(25) else 4 if angle < math.radians(55) else 6
        out[n] = (i, j, [(1 - t) ** 2 * p + 2 * t * (1 - t) * P[n] + t * t * q for t in (m / parts for m in range(parts + 1))])
    return out


def main(path):
    head, s = read(path)
    if head.get("rounded"): return print("the bends are rounded already")
    bends = curves(s)
    P = [tuple(p) for p in s["nodes"].reshape(-1, 3).tolist()]
    chain = {}                                       # segment -> new nodes at its start and at its end, in its direction
    for n, (i, j, points) in bends.items():
        mid = len(points) // 2; P[n] = tuple(points[mid])       # the node itself moves to the middle of the curve
        before = list(range(len(P), len(P) + mid)); P += [tuple(p) for p in points[:mid]]
        after = list(range(len(P), len(P) + mid)); P += [tuple(p) for p in points[mid + 1:]]
        for seg, inner in ((i, before[::-1]), (j, after)):      # both from the node outwards
            ends = chain.setdefault(seg, [[], []])
            if s["sa"][seg] == n: ends[0] = inner
            else: ends[1] = inner[::-1]
    A, B, W, R, first_of, last_of = [], [], [], [], [], []
    for i, (a, b, w, r) in enumerate(zip(s["sa"].tolist(), s["sb"].tolist(), s["sway"].tolist(), s["sride"].tolist())):
        way = [a] + sum(chain.get(i, [[], []]), []) + [b]
        first_of.append(len(A))
        for x, y in zip(way, way[1:]): A.append(x); B.append(y); W.append(w); R.append(r)
        last_of.append(len(A) - 1)
    first, to, seg = [0], [], []                     # exits keep their order; the new nodes come last
    F, T, E = s["first"].tolist(), s["to"].tolist(), s["eseg"].tolist()
    old, inner = len(F) - 1, {}
    fore, aft = set(), set()                         # segments that may be ridden along their direction, and against it
    for n in range(old):
        for e in range(F[n], F[n + 1]):
            i = E[e]; ahead = s["sa"][i] == n; (fore if ahead else aft).add(i)
            k = first_of[i] if ahead else last_of[i]
            to.append(B[k] if ahead else A[k]); seg.append(k)
        first.append(len(to))
    for i in chain:
        for k in range(first_of[i], last_of[i]):     # the node between piece k and piece k + 1
            inner[B[k]] = ([(B[k + 1], k + 1)] if i in fore else []) + ([(A[k], k)] if i in aft else [])
    for n in range(old, len(P)):
        for m, k in inner[n]: to.append(m); seg.append(k)
        first.append(len(to))
    P = np.array(P); A, B = np.array(A), np.array(B); gfirst, gseg = grid_of(head, P, A, B)
    write(path, {**head, "rounded": True}, {**s, "nodes": P, "sa": A, "sb": B, "sway": W, "sride": R, "first": first, "to": to, "eseg": seg, "gfirst": gfirst, "gseg": gseg})
    print(len(bends), "bends rounded;", len(s["sa"]), "->", len(A), "segments,", old, "->", len(P), "nodes")


def grid_of(head, P, A, B):
    lo, dims, cell = np.array(head["origin"]), head["dims"], head["cell"]
    grid = {}                                        # as before: a piece is listed in every cell its box touches
    a, b = P[A][:, [0, 2]], P[B][:, [0, 2]]
    c0 = np.clip(((np.minimum(a, b) - MARGIN - lo) / cell).astype(int), 0, np.array(dims) - 1)
    c1 = np.clip(((np.maximum(a, b) + MARGIN - lo) / cell).astype(int), 0, np.array(dims) - 1)
    for i, (x0, y0, x1, y1) in enumerate(np.column_stack([c0, c1]).tolist()):
        for y in range(y0, y1 + 1):
            for x in range(x0, x1 + 1): grid.setdefault(y * dims[0] + x, []).append(i)
    gfirst, gseg = [0], []
    for c in range(dims[0] * dims[1]): gseg += grid.get(c, []); gfirst.append(len(gseg))
    return gfirst, gseg


if __name__ == "__main__": main(sys.argv[1] if len(sys.argv) > 1 else "city/map/streets.bin")
