"""Corrects whole kinds of faults in the finished map, city/map/streets.bin. Needs numpy and scipy, none of the original data.

    python3 tools/mend_streets.py land       # paths that cut metres deep into a hillside, or run on a dam that nobody built, go back onto the land
    python3 tools/mend_streets.py room FILE  # at the places in FILE (a line "LAT LON" each) streets give way to the houses, or become narrower there; needs shapely and zstandard too
    python3 tools/mend_streets.py even       # pavements, cycle lanes, middle lines and paving that break off for some metres go through; needs shapely too
    python3 tools/mend_streets.py side       # streets and paths that lie on each other, as where a road forks at a narrow angle, get one height there
    python3 tools/mend_streets.py passage LAT LON [METRES]      # the street there leads through a house, which gets a gate
    python3 tools/mend_streets.py slope LAT LON HEIGHT LAT LON HEIGHT ...   # new heights for a street, even from place to place; - keeps the height there

A second run finds nothing more to do. Single places: tools/edit_streets.py."""
import heapq, sys
from collections import defaultdict
import numpy as np
from scipy.sparse import coo_matrix, diags
from scipy.sparse.linalg import splu
from scipy.spatial import cKDTree
from edit_streets import FILE, level, packed, place, with_points
from round_bends import BRIDGE, LAND, RAIL, ROAD, TUNNEL, read, write

PACK = "city/duesseldorf"


class Land:
    """The surveyed ground (tools/build_city.py) in one grid."""
    def __init__(self, folder=PACK):
        from compression import zstd             # Python 3.14
        import json, struct
        info = json.load(open(folder + "/index.json")); self.step = info["step"]; n = round(info["tile"] / self.step)
        keys = [(int(x), int(y)) for x, y, *_ in info["tiles"]]; self.lo = np.min(keys, 0) * n; size = np.max(keys, 0) * n + n - self.lo + 1
        self.grid = np.zeros((size[1], size[0]), "f4")
        for x, y in keys:
            with open(f"{folder}/{x}_{y}.city", "rb") as f:
                long = struct.unpack("<4I", f.read(20)[4:])[0]; raw = np.frombuffer(zstd.decompress(f.read(long)), np.uint8).astype(float)
            i, j, m = x * n - self.lo[0], y * n - self.lo[1], (n + 1) ** 2
            self.grid[j:j + n + 1, i:i + n + 1] = ((raw[:m] + 256 * raw[m:2 * m]) / 100).reshape(n + 1, n + 1)

    def at(self, p):
        """Height at (n, 2) places, 0 where nothing was surveyed."""
        u, v = (np.clip(p[:, k] / self.step - self.lo[k], 0, self.grid.shape[1 - k] - 1.001) for k in (0, 1))
        i, j = u.astype(int), v.astype(int); u, v, g = u - i, v - j, self.grid
        return (g[j, i] * (1 - u) + g[j, i + 1] * u) * (1 - v) + (g[j + 1, i] * (1 - u) + g[j + 1, i + 1] * u) * v


def off_land(s, P, land):
    """How far each piece lies above (+) or below (-) the land across its width and 3 m more."""
    A, B = s["sa"], s["sb"]; m = (P[A] + P[B]) / 2; d = (P[B] - P[A])[:, [0, 2]]; n = np.c_[-d[:, 1], d[:, 0]] / np.maximum(np.hypot(*d.T), .01)[:, None]
    h = np.array([land.at(m[:, [0, 2]] + n * x) for x in (-3, -1.5, 0, 1.5, 3)]); y = m[:, 1]
    return np.where(h.min(0) < 1, 0, np.maximum(y - h.max(0), 0) + np.minimum(y - h.min(0), 0))


def spread(start, near, far):
    """Metres along the streets from a set of points, up to `far`."""
    best = {int(n): 0.0 for n in start}; todo = [(0.0, n) for n in best]
    while todo:
        d, n = heapq.heappop(todo)
        if d > best[n]: continue
        for m, l in near[n]:
            if d + l < min(best.get(m, 1e9), far): best[m] = d + l; heapq.heappush(todo, (d + l, m))
    return best


def settle(M, goal, D, c, turns=1500):
    """The heights y with the least (y - goal)' M (y - goal) for which no |D y| is more than c (alternating directions)."""
    r = 3 * M.diagonal().mean() * np.minimum(1 / np.maximum(c, .05), 20) ** 2 * .1; R = diags(r); solve = splu((M + D.T @ R @ D).tocsc()).solve
    b = M @ goal; y = goal.copy(); u = np.zeros(len(c)); z = np.clip(D @ y, -c, c)
    for k in range(turns):
        y = solve(b + D.T @ (r * (z - u))); d = D @ y; z = np.clip(d + u, -c, c); u += d - z
        if k % 25 == 24 and np.maximum(np.abs(d) - c, 0).max() < .01: break
    print(k + 1, "turns, steps left over the limit: %.3f m" % np.maximum(np.abs(d) - c, 0).max())
    return y


def overlaps(P, A, B, half, use, most=1.0):
    """Points that lie on or right beside another street: [(point, end of that street, metres between them)], for streets at one level."""
    i = np.asarray(use); size = np.maximum(1, np.ceil(np.hypot(*(P[B[i]] - P[A[i]])[:, [0, 2]].T) / 3).astype(int)); q = np.repeat(i, size)
    t = (np.concatenate([np.arange(k) for k in size]) + .5) / np.repeat(size, size); Q = P[A[q]] * (1 - t)[:, None] + P[B[q]] * t[:, None]
    nodes = np.unique(np.r_[A[i], B[i]]); own = np.zeros(len(P)); np.maximum.at(own, A[i], half[i]); np.maximum.at(own, B[i], half[i])
    hits = cKDTree(Q[:, [0, 2]]).query_ball_point(P[nodes][:, [0, 2]], own[nodes] + half.max(initial=0, where=np.isin(np.arange(len(half)), i)) + .5); out = []
    for n, h in zip(nodes, hits):
        for k in h:
            j = q[k]
            if n in (A[j], B[j]) or np.hypot(*(Q[k] - P[n])[[0, 2]]) > own[n] + half[j] + .3 or abs(Q[k][1] - P[n][1]) > most: continue
            e = A[j] if t[k] < .5 else B[j]; out.append((int(n), int(e), float(np.hypot(*(P[e] - P[n])[[0, 2]]))))
    return out


MOST = {5: .15, 6: .16, 7: .15, 13: .16, 14: .13, 15: .22, 16: .15, 17: .24, 18: .24}     # how steep each kind may become if it is not so already; streets .13

def lay(head, s):
    """Paths in the hills were made no steeper than 13 %, so they left the land by up to 10 m. Around such places every height is worked out
    again: the land itself where it is no steeper than a path may be, and else as near to it as the steepness lets it."""
    land = Land(); P = s["nodes"].reshape(-1, 3).astype(float); kind, flags = s["kind"][s["sway"]], s["flags"][s["sway"]]
    mid = (P[s["sa"]] + P[s["sb"]])[:, [0, 2]] / 2; apart = cKDTree(mid[flags & (BRIDGE | TUNNEL) > 0]).query(mid)[0]
    off = off_land(s, P, land); bad = (s["sride"] > 0) & (kind < RAIL) & (flags & (BRIDGE | TUNNEL) == 0) & (np.abs(off) > .8) & (apart > 60)
    print(int(bad.sum()), "pieces off the land, up to %.1f m" % np.abs(off[bad]).max(initial=0))
    if not bad.any(): return s

    def graph(s, P):
        A, B = s["sa"], s["sb"]; long = np.hypot(*(P[A] - P[B])[:, [0, 2]].T); near = defaultdict(list)
        for i in np.flatnonzero((s["kind"][s["sway"]] < RAIL) & (s["flags"][s["sway"]] & TUNNEL == 0)): near[int(A[i])].append((int(B[i]), long[i])); near[int(B[i])].append((int(A[i]), long[i]))
        return near
    start = np.unique(np.r_[s["sa"][bad], s["sb"][bad]]); reach = spread(start, graph(s, P), 220)
    long = np.hypot(*(P[s["sa"]] - P[s["sb"]])[:, [0, 2]].T); split = {}
    for i in np.flatnonzero((kind >= ROAD) & (kind < RAIL) & (flags & (BRIDGE | TUNNEL) == 0) & (long > 9)):      # short enough to follow the land
        if reach.get(int(s["sa"][i]), 1e9) < 150 and reach.get(int(s["sb"][i]), 1e9) < 150: k = int(np.ceil(long[i] / 7)); split[i] = [(x / k, None) for x in range(1, k)]
    s = with_points(head, s, P, split); P = s["nodes"].reshape(-1, 3).astype(float); A, B, W = s["sa"], s["sb"], s["sway"]; kind, flags = s["kind"][W], s["flags"][W]
    near = graph(s, P); reach = spread(start, near, 220); half = np.maximum(s["width"][W] / 20, .75)
    close = cKDTree(mid[apart == 0]).query(P[:, [0, 2]])[0]           # to a bridge or tunnel
    lie = land.at(P[:, [0, 2]]); free = {n for n in reach if close[n] > 45 and lie[n] > 1}
    use = np.flatnonzero((kind < RAIL) & (flags & TUNNEL == 0) & (np.isin(A, list(reach)) | np.isin(B, list(reach))))
    cost, most = defaultdict(list), np.array([MOST.get(k, .13) for k in range(30)])[kind]; long = np.hypot(*(P[A] - P[B])[:, [0, 2]].T)
    for i in use:
        c = max(most[i] * long[i], abs(P[A[i], 1] - P[B[i], 1])); cost[int(A[i])].append((int(B[i]), c)); cost[int(B[i])].append((int(A[i]), c))
    for n, e, d in overlaps(P, A, B, half, use): cost[n].append((e, .1 * d)); cost[e].append((n, .1 * d))      # side by side they stay level
    at = set(cost); y = P[:, 1].copy(); fixed = {n: y[n] for n in at if n not in free}
    # along the way the land itself is rough: a mean over a few metres
    goal = lie.copy()
    for _ in range(3):
        g = goal.copy()
        for n in free: l = near[n]; w = [np.exp(-(k / 7) ** 2) for _, k in l]; g[n] = (goal[n] + .5 * sum(a * goal[m] for a, (m, _) in zip(w, l))) / (1 + .5 * sum(w))
        goal = g
    # near to the land, softly from one slope to the next, and nowhere too steep
    nodes = sorted(at); ix = {n: k for k, n in enumerate(nodes)}; rows = []
    for n in free:
        l = near[n]
        for a in range(len(l)):
            for b in range(a):
                (p, k), (q, m) = l[a], l[b]
                if k > .05 and m > .05 and p in ix and q in ix and (P[p] - P[n])[[0, 2]] @ (P[q] - P[n])[[0, 2]] < -.7 * k * m: rows.append((ix[p], ix[n], ix[q], 1 / max(k, .5), 1 / max(m, .5), max((k + m) / 2, .5)))
    a, x, b, k, m, w = (np.array(c) for c in zip(*rows)); e = np.arange(len(rows))
    C = coo_matrix((np.r_[k, m, -k - m], (np.r_[e, e, e], np.r_[a, b, x])), (len(e), len(nodes))).tocsr()
    moves = np.array([n in free for n in nodes]); first = np.where(moves, goal[nodes], y[nodes])
    size = np.array([min(sum(l for _, l in near[n]) / 2, 20) + .2 for n in nodes])
    i, j, c = (np.array(v) for v in zip(*[(ix[n], ix[m], c) for n in nodes for m, c in cost[n] if n < m])); c = np.where(moves[i] | moves[j], c, 1e3)
    e = np.arange(len(i)); D = coo_matrix((np.r_[np.ones(len(i)), -np.ones(len(i))], (np.r_[e, e], np.r_[i, j])), (len(i), len(nodes))).tocsr()
    soft = settle((6.0 ** 4 / 4 * C.T @ diags(1 / w) @ C + diags(np.where(moves, size, 1e4))).tocsr(), first, D, np.maximum(c, .01))
    was = P[:, 1].copy(); P[np.array(nodes)[moves], 1] = soft[moves]
    left = off_land(s, P, land); mine = np.isin(A, list(free)) & np.isin(B, list(free)) & (s["sride"] > 0)
    print("%d points set, %d put in; now %d pieces more than 0.8 m off, up to %.1f m; steepest %.2f" % (len(free), sum(map(len, split.values())), (np.abs(left[mine]) > .8).sum(), np.abs(left[mine]).max(), (np.abs(P[A, 1] - P[B, 1]) / np.maximum(long, .3))[mine].max()))
    s["nodes"] = P.astype("f4"); return level(head, s, P, np.abs(P[:, 1] - was) > .05)


def lying_on(s, P, least=.3, most=.6):
    """Places every 2 m where a street lies at least `least` metres on another one that runs the same way at nearly its height:
    (piece, share of its length, other piece, share, higher by). Not on bridges, and not beyond the edge of the map."""
    A, B, W = s["sa"], s["sb"], s["sway"]; p = P[:, [0, 2]]; inner = ((p > np.array(LAND[:2]) + 20) & (p < np.array(LAND[2:]) - 20)).all(1)
    use = np.flatnonzero((s["kind"][W] < RAIL) & (s["flags"][W] & (BRIDGE | TUNNEL) == 0) & inner[A] & inner[B])
    a, d = p[A[use]], (p[B] - p[A])[use]; long = np.maximum(np.hypot(*d.T), .01); u = d / long[:, None]; half = np.maximum(s["width"][W[use]] / 20, .75)
    many = np.maximum(1, np.ceil(long / 2)).astype(int); q = np.repeat(np.arange(len(use)), many); t = (np.concatenate([np.arange(k) for k in many]) + .5) / np.repeat(many, many)
    Q = a[q] + d[q] * t[:, None]; i, j = cKDTree(Q).query_pairs(9, output_type="ndarray").T; i, j = np.r_[i, j], np.r_[j, i]; k, l = q[i], q[j]
    ok = (W[use][k] != W[use][l]) & (np.abs((u[k] * u[l]).sum(1)) > .8); i, k, l = i[ok], k[ok], l[ok]; pair = np.unique(np.c_[i, l], axis=0); i, l = pair.T; k = q[i]
    w = Q[i] - a[l]; r = (w * d[l]).sum(1) / long[l] ** 2; off = u[l][:, 0] * w[:, 1] - u[l][:, 1] * w[:, 0]; road = s["kind"][W[use]] < ROAD; edge = half[l]
    beside = np.where(off > 0, *((s["park_" + x][W[use[l]]].astype(float) + s["walk_" + x][W[use[l]]]) / 10 for x in "rl")); edge = edge + np.where(road[l] & ~road[k], beside, 0)
    ok = (r >= 0) & (r <= 1) & (half[k] + edge - np.abs(off) > least)          # a path may lie on the pavement of a street as well
    i, k, l, r = i[ok], use[k[ok]], use[l[ok]], r[ok]; t = t[i]; up = P[A[k], 1] * (1 - t) + P[B[k], 1] * t - P[A[l], 1] * (1 - r) - P[B[l], 1] * r; ok = np.abs(up) < most
    return k[ok], t[ok], l[ok], r[ok], up[ok]


def side(head, s, seen=.025):
    """Where two streets part at a narrow angle, or a path runs along the edge of a road, they share some of their paving. Each had its own
    height there, and one stuck out of the other. They come to the same height; the wider one moves less, and what follows moves softly with it."""
    P = s["nodes"].reshape(-1, 3).astype(float); k, t, l, r, up = lying_on(s, P); print("%d places, %d of them more than %.0f mm apart" % (len(up), (np.abs(up) > seen).sum(), seen * 1000))
    long = np.hypot(*(P[s["sa"]] - P[s["sb"]])[:, [0, 2]].T); cut = np.unique(np.r_[k, l][np.abs(np.r_[up, up]) > seen]); cut = cut[long[cut] > 7]
    s = with_points(head, s, P, {int(i): [(x / n, None) for x in range(1, n)] for i in cut for n in [int(np.ceil(long[i] / 5))]})
    P = s["nodes"].reshape(-1, 3).astype(float); A, B, W = s["sa"], s["sb"], s["sway"]; kind, flags = s["kind"][W], s["flags"][W]; long = np.maximum(np.hypot(*(P[A] - P[B])[:, [0, 2]].T), .05)
    k, t, l, r, up = lying_on(s, P); bad = np.abs(up) > seen; near = defaultdict(list); use = np.flatnonzero((kind < RAIL) & (flags & TUNNEL == 0))
    for i in use: near[int(A[i])].append((int(B[i]), long[i])); near[int(B[i])].append((int(A[i]), long[i]))
    reach = spread(np.unique(np.r_[A[k[bad]], B[k[bad]], A[l[bad]], B[l[bad]]]), near, 60); inner = np.zeros(len(P), bool); inner[list(reach)] = True
    use = use[inner[A[use]] | inner[B[use]]]; nodes = np.unique(np.r_[A[use], B[use]]); ix = np.full(len(P), -1); ix[nodes] = np.arange(len(nodes)); fixed = ~inner
    for i in np.flatnonzero(flags & (BRIDGE | TUNNEL) > 0): fixed[[A[i], B[i]]] = True
    i, j, m = ix[A[use]], ix[B[use]], len(use); e = np.arange(m); y = P[nodes, 1]; firm = np.where(kind[use] < 13, 12., np.where(kind[use] == 13, 4., 1.)); mass = np.full(len(nodes), .02)
    for x in (i, j): np.add.at(mass, x, firm * long[use] / 2)
    D = coo_matrix((np.r_[np.ones(m), -np.ones(m)], (np.r_[e, e], np.r_[i, j])), (m, len(nodes))).tocsr(); ok = (ix[A[k]] >= 0) & (ix[B[k]] >= 0) & (ix[A[l]] >= 0) & (ix[B[l]] >= 0)
    k, t, l, r = k[ok], t[ok], l[ok], r[ok]; e = np.arange(len(k)); O = coo_matrix((np.r_[1 - t, t, r - 1, -r], (np.r_[e, e, e, e], np.r_[ix[A[k]], ix[B[k]], ix[A[l]], ix[B[l]]])), (len(k), len(nodes))).tocsr()
    M = D.T @ diags(100 * firm / long[use]) @ D + diags(np.where(fixed[nodes], 1e6, mass)); N = (M + 600 * O.T @ O).tocsr(); goal = splu(N.tocsc()).solve(M @ y)
    steep = np.array([MOST.get(x, .13) for x in range(30)])[kind[use]] * long[use]; new = settle(N, goal, D, np.maximum(np.maximum(steep, np.abs(D @ y) + .01 * long[use]), .004))
    new = np.where(fixed[nodes] | (np.abs(new - y) < .004), y, new); P[nodes, 1] = new; left = np.abs(lying_on(s, P)[4])
    print("%d points moved, up to %.2f m; now %d places more than %.0f mm apart, up to %.2f m" % ((new != y).sum(), np.abs(new - y).max(), (left > seen).sum(), seen * 1000, left.max()))
    return {**s, "nodes": P.astype("f4")}


WAY = "kind", "width", "lanes", "against", "bike_r", "bike_l", "park_r", "park_l", "walk_r", "walk_l", "centre", "made", "flags", "wname"

def own_way(s, segs, **fields):
    """Gives pieces of one street a cross-section of their own."""
    s = dict(s); s["sway"] = np.array(s["sway"]); way = int(s["sway"][segs[0]]); s["sway"][segs] = len(s["kind"])
    for k in WAY: s[k] = np.append(s[k], np.asarray(fields.get(k, s[k][way]), s[k].dtype))
    return s


SHIFT = 1.6                                        # metres that a street may move

def room(head, s, places):
    """The middle of a street keeps away from the walls beside it; where two houses leave too little for both, the street is narrower."""
    import street_room
    homes = street_room.houses(PACK); P = s["nodes"].reshape(-1, 3).astype(float); A, B, W = s["sa"], s["sb"], s["sway"]
    ok = lambda s: (s["sride"] > 0) & (s["kind"][s["sway"]] < RAIL) & (s["flags"][s["sway"]] & (BRIDGE | TUNNEL | 32) == 0)
    need = lambda s: s["width"][s["sway"]] / 20 * .75 + .15
    def space(s, P, i): A, B = s["sa"][i], s["sb"][i]; return street_room.free(P[A][:, [0, 2]], P[B][:, [0, 2]], homes, (P[A, 1] + P[B, 1]) / 2)
    i = np.flatnonzero(ok(s)); r = space(s, P, i); i = i[(r.min(1) < need(s)[i] - .35)]          # the houses give way by up to half a metre themselves
    at = cKDTree([place(*l.split()[:2]) for l in open(places)]); mid = (P[A[i]] + P[B[i]])[:, [0, 2]] / 2; i = i[at.query(mid)[0] < 15 + np.hypot(*(P[A[i]] - P[B[i]])[:, [0, 2]].T) / 2]
    print(len(i), "pieces in a wall")
    if not len(i): return s
    long = np.hypot(*(P[A] - P[B])[:, [0, 2]].T); start = set(A[i]) | set(B[i]); near = defaultdict(list)
    for k in np.flatnonzero(s["kind"][W] < RAIL): near[int(A[k])].append((int(B[k]), long[k])); near[int(B[k])].append((int(A[k]), long[k]))
    reach = set(spread(start, near, 14)); split = {int(k): [(x / n, None) for x in range(1, n)] for k in np.flatnonzero(ok(s) & (long > 5)) if A[k] in reach and B[k] in reach for n in [int(np.ceil(long[k] / 4))]}
    s = with_points(head, s, P, split); P = s["nodes"].reshape(-1, 3).astype(float); A, B, W = s["sa"], s["sb"], s["sway"]; first = P.copy(); near = defaultdict(list)
    for k in np.flatnonzero(s["kind"][W] < RAIL): l = float(np.hypot(*(P[A[k]] - P[B[k]])[[0, 2]])); near[int(A[k])].append((int(B[k]), l)); near[int(B[k])].append((int(A[k]), l))
    free = np.zeros(len(P), bool); free[list(spread(start, near, 20))] = True; flags = s["flags"][W]
    for k in np.flatnonzero(flags & (BRIDGE | TUNNEL | 32) > 0): free[[A[k], B[k]]] = False
    i = np.flatnonzero(ok(s) & (free[A] | free[B])); a, b, half = A[i], B[i], s["width"][W[i]] / 20
    for turn in range(16):
        r, l = space(s, P, i).T; d = (P[b] - P[a])[:, [0, 2]]; u = d / np.maximum(np.hypot(*d.T), .01)[:, None]; v = np.stack([-u[:, 1], u[:, 0]], 1); want = half + .2
        x = np.where(r < l, -np.clip(np.minimum(want - r, (l - r) / 2), 0, .8), np.clip(np.minimum(want - l, (r - l) / 2), 0, .8)); add, count = np.zeros((len(P), 2)), np.zeros(len(P))
        for n in (a, b): np.add.at(add, n, v * x[:, None]); np.add.at(count, n, np.abs(x) > .02)
        move = P[:, [0, 2]] - first[:, [0, 2]] + add / np.maximum(count, 1)[:, None]; around, many = np.zeros_like(move), np.zeros(len(P))
        for n, m in ((a, b), (b, a)): np.add.at(around, n, move[m]); np.add.at(many, n, 1)
        soft = many > 1; move[soft] = .6 * move[soft] + .4 * around[soft] / many[soft, None]; move *= np.minimum(1, SHIFT / np.maximum(np.hypot(*move.T), .01))[:, None]; move[~free] = 0
        P[:, 0], P[:, 2] = first[:, 0] + move[:, 0], first[:, 2] + move[:, 1]
    r = space(s, P, i); tight = (r.min(1) < need(s)[i] - .3) & (r.min(1) > .3); ways = defaultdict(list)
    for k, x in zip(i[tight], r[tight]): ways[int(W[k])].append((int(k), x))
    for way, l in ways.items():
        least = np.min([x for _, x in l], 0); ks = sorted(k for k, _ in l); ks = list(range(ks[0], ks[-1] + 1)) if ks[-1] - ks[0] < 12 else ks; wide = int(max(least.min(), .6) * 20)
        big = {k: 0 for k in ("lanes", "against", "bike_r", "bike_l", "park_r", "park_l", "walk_r", "walk_l", "centre")}; s = own_way(s, ks, **{**big, "width": min(wide, int(s["width"][way]))})
        print("way %d %s: %d pieces now %.1f m wide" % (way, head["names"][s["wname"][way]], len(ks), min(wide, s["width"][way]) / 10))
    print(int((np.hypot(*(P - first)[:, [0, 2]].T) > .05).sum()), "points moved, at most %.1f m" % np.hypot(*(P - first)[:, [0, 2]].T).max())
    return packed(head, {**s, "nodes": P.astype("f4")})


PAIRS = ("walk_r", "walk_l"), ("bike_r", "bike_l"), ("park_r", "park_l")
GAP = {"walk": 45, "bike": 60, "park": 9, "centre": 60, "made": 14, "width": 30}      # metres that a break may be long
WIDER = 25                                         # decimetres by which a short piece may become wider or narrower

def even(head, s):
    """A pavement, a cycle lane, the middle line, the paving or the width that breaks off for some metres and then goes on goes through. The map
    has its streets in many short pieces, and some of them did not say all that the pieces before and after them say."""
    import street_room
    P = s["nodes"].reshape(-1, 3).astype(float); A, B, W, K = s["sa"], s["sb"], s["sway"], s["kind"]; flags = s["flags"]; P2 = P[:, [0, 2]]
    ways = np.flatnonzero(np.bincount(W, minlength=len(K)) > 0); at = np.searchsorted(W, np.arange(len(K) + 1)); long = np.hypot(*(P2[A] - P2[B]).T); at_node = defaultdict(list)
    size = np.add.reduceat(long, at[ways]); size = dict(zip(ways.tolist(), size.tolist()))
    for w in ways:                                 # both ends, and the direction out of the street there
        if K[w] >= RAIL: continue
        i, j = at[w], at[w + 1] - 1
        for n, m, end in ((A[i], B[min(i + 1, j)], 0), (B[j], A[max(j - 1, i)], 1)):
            d = P2[n] - P2[m]; at_node[int(n)].append((int(w), end, d / max(np.hypot(*d), .01)))
    link = {}                                      # (way, end) -> (way that goes straight on, its end there)
    for n, e in at_node.items():
        c = sorted((float(a[2] @ b[2]), i, j) for i, a in enumerate(e) for j, b in enumerate(e) if i < j and a[0] != b[0] and s["wname"][a[0]] == s["wname"][b[0]]
            and (K[a[0]] == K[b[0]] or s["wname"][a[0]] >= 0 and K[a[0]] < ROAD and K[b[0]] < ROAD or min(K[a[0]], K[b[0]]) > ROAD))
        used = set()
        for d, i, j in c:
            if d > -.75 or i in used or j in used: continue
            used |= {i, j}; link[e[i][0], e[i][1]] = e[j][:2]; link[e[j][0], e[j][1]] = e[i][:2]
    fields = {k: np.array(s[k]) for k in WAY}; count = defaultdict(int); wider = []
    def other(way, end): return link.get((way, 1 - end))      # entered at `end`, leaves at the other one
    def side(name, turned): return next((p[1 - p.index(name)] for p in PAIRS if name in p), name) if turned else name
    for name, most in [(n, GAP[p[0][:4]]) for p in PAIRS for n in p] + [(k, GAP[k]) for k in ("centre", "made", "width")]:
        for w in ways:
            for end in (0, 1):                     # end: where the break begins, coming from the street before
                before = link.get((int(w), end))
                if before is None: continue
                turned = lambda e, first=end: e != first       # a street drawn the other way round has its right on the left
                v = int(fields[side(name, before[1] == end)][before[0]]); run, far, here = [], 0., (int(w), end)
                while here and far + size[here[0]] <= most and len(run) < 8:
                    if int(fields[side(name, here[1] != end)][here[0]]) == v: break
                    run.append(here); far += size[here[0]]; here = other(*here)
                if not run or here is None or here[0] in [r[0] for r in run] or int(fields[side(name, here[1] != end)][here[0]]) != v: continue
                if any(flags[r[0]] & (BRIDGE | TUNNEL | 32) for r in run) or (v and any(K[r[0]] >= ROAD for r in run) and name not in ("made", "width")): continue
                if name == "width" and any(abs(int(fields[name][r[0]]) - v) > WIDER for r in run) or name in ("made", "width") and any(K[r[0]] != K[before[0]] for r in run): continue
                if name == "width": wider += [r[0] for r in run if v > fields[name][r[0]]]
                for r in run: fields[side(name, r[1] != end)][r[0]] = v; count[name] += 1
    if wider:                                      # not into a wall
        i = np.flatnonzero(np.isin(W, wider)); r = street_room.free(P2[A[i]], P2[B[i]], street_room.houses(PACK), (P[A[i], 1] + P[B[i], 1]) / 2).min(1)
        tight = np.unique(W[i[r < fields["width"][W[i]] / 20]]); fields["width"][tight] = s["width"][tight]; count["width"] -= len(tight)
    print("breaks closed:", dict(count)); return {**s, **fields}


def passage(head, s, lat, lon, far="6"):
    """The pieces within `far` metres (cut there) lead through the houses, which open a gate for them."""
    P = s["nodes"].reshape(-1, 3).astype(float); A, B, W = s["sa"], s["sb"], s["sway"]; p = place(lat, lon); far = float(far)
    a, d = P[A][:, [0, 2]], (P[B] - P[A])[:, [0, 2]]; t = np.clip(((p - a) * d).sum(1) / np.maximum((d * d).sum(1), .01), 0, 1); i = int(np.where((s["sride"] > 0) & (s["kind"][W] < RAIL), np.hypot(*(a + d * t[:, None] - p).T), 1e9).argmin()); way = W[i]
    split = {}
    for k in np.flatnonzero(W == way):
        dd = d[k] @ d[k]; b = 2 * (a[k] - p) @ d[k]; c = (a[k] - p) @ (a[k] - p) - far * far; q = b * b - 4 * dd * c
        if q > 0: split[int(k)] = [((-b + x * q ** .5) / 2 / dd, None) for x in (-1, 1)]
    s = with_points(head, s, P, split); P = s["nodes"].reshape(-1, 3); m = (P[s["sa"]] + P[s["sb"]])[:, [0, 2]] / 2
    k = np.flatnonzero((s["sway"] == way) & (np.hypot(*(m - p).T) < far)); print(len(k), "pieces of way", way, "lead through a house")
    return packed(head, own_way(s, k, flags=int(s["flags"][way]) | 32))


def slope(head, s, *at):
    """The street from the first place to the last (LAT LON HEIGHT each) rises and falls evenly from one to the next. What meets it on the way moves with it at that point."""
    P = s["nodes"].reshape(-1, 3).astype(float); A, B, k = s["sa"], s["sb"], s["kind"][s["sway"]]; use = np.flatnonzero(k < RAIL); F = np.r_[A[use], B[use]]; T = np.r_[B[use], A[use]]
    from scipy.sparse.csgraph import dijkstra
    from scipy.sparse import csr_matrix
    long = np.hypot(*(P[F] - P[T])[:, [0, 2]].T) + .01; net = csr_matrix((long, (F, T)), shape=(len(P), len(P))); on = np.zeros(len(P), bool); on[F] = True; stops = []
    for lat, lon, y in zip(at[::3], at[1::3], at[2::3]):
        n = int(np.where(on, np.hypot(*(P[:, [0, 2]] - place(lat, lon)).T), 1e9).argmin()); stops.append((n, P[n, 1] if y == "-" else float(y)))
    for (a, y), (b, z) in zip(stops, stops[1:]):
        far, before = dijkstra(net, directed=False, indices=a, return_predecessors=True, limit=3000); n = b
        if not np.isfinite(far[b]): sys.exit("no way from one place to the next")
        while n >= 0:
            old = P[n, 1]; P[n, 1] = y + (z - y) * far[n] / far[b]; print("  %6.1f m: %.2f -> %.2f" % (far[n], old, P[n, 1])); n = before[n] if n != a else -1
    return {**s, "nodes": P.astype("f4")}


def main(what, *rest):
    path = rest[-1] if rest and rest[-1].endswith(".bin") else FILE; head, s = read(path)
    s = {"land": lay, "room": room, "passage": passage, "slope": slope, "even": even, "side": side}[what](head, s, *(x for x in rest if x != path))
    write(path, head, s)


if __name__ == "__main__":
    if len(sys.argv) < 2 or sys.argv[1] not in ("land", "room", "passage", "slope", "even", "side"): sys.exit(__doc__)
    main(*sys.argv[1:])
