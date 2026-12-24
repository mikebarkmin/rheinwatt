#!/usr/bin/env python3
"""Finds the tours of the game (scripts/tours.gd): loops of many lengths along places worth seeing, on the streets of city/map/streets.bin.

    python3 tools/build_tours.py [id ...]     needs numpy and scipy, takes about a minute; writes city/map/tours.json

Every tour is a ring of places. For each length the best choice of places is taken: near the length, few metres ridden twice, few corners.
"""
import itertools, json, math, os, struct, sys
from concurrent.futures import ProcessPoolExecutor
import numpy as np
from scipy.sparse import csr_matrix
from scipy.sparse.csgraph import dijkstra

HERE = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
LENGTHS = [5, 10, 15, 20, 25, 30, 40, 50, 60, 80]
LAT, LON = 51.24, 6.75
KX, KZ = 111320 * math.cos(math.radians(LAT)), 110540      # near enough to find the closest street
#        motorway trunk primary secondary tertiary residential unclassified living ...
COST = {0: 9, 1: 6, 2: 1.9, 3: 1.45, 4: 1.1, 5: 1.0, 6: 1.0, 7: 1.05, 13: 1.7, 14: 1.5, 15: 1.0, 16: 0.85, 17: 1.6, 18: 1.35}
CORNER = 14.0                      # metres that a corner costs

# id: name, what it is like, places in the order of the ring: (lat, lon) or metres east / south; "!" always belongs to it
B = lambda x, z: ("m", x, z)
TOURS = {
    "home": ("Oberkassel lap", "Flat, on the left bank: Rhine meadows, Niederkassel, Lörick and Heerdt", 0, [
        (51.2316, 6.7468, "!"), (51.2310, 6.7542), (51.2385, 6.7560), (51.2425, 6.7510), (51.2445, 6.7380), (51.2490, 6.7290), (51.2555, 6.7180), (51.2424, 6.7199),
        (51.2514, 6.6901), (51.2541, 6.6980), (51.2320, 6.7215), (51.2294, 6.6999), (51.2273, 6.7201), (51.2237, 6.7460)]),
    "bridges": ("Rhine and bridges", "Flat, over the river and back: skyline, promenade and harbour", 0, [
        (51.2310, 6.7542, "!"), B(716, 1791), B(1052, 2239, ), (51.2162, 6.7578), (51.2150, 6.7504), (51.2060, 6.7330), B(-1185, 3447), B(-1970, 3704), (51.2255, 6.7701, "!"),
        (51.2321, 6.7726), (51.2430, 6.7690), B(817, -934), B(456, -603), (51.2614, 6.7336), (51.2800, 6.7250), B(-2532, -3904), B(-3679, -4535), (51.2663, 6.6744), (51.2541, 6.6980), (51.2555, 6.7180), (51.2445, 6.7380)]),
    "kaiserswerth": ("Kaiserswerth", "Flat, along the river to the ruins of the imperial palace", 0, [
        (51.2321, 6.7726, "!"), (51.2430, 6.7690), (51.2614, 6.7336), (51.2800, 6.7250), (51.2997, 6.7318, "!"), (51.3180, 6.7400), (51.3380, 6.7480), (51.3120, 6.7620), (51.2990, 6.7600), (51.2789, 6.7705), (51.2620, 6.7560), (51.2499, 6.8006), (51.2369, 6.7750)]),
    "meerbusch": ("Meerbusch fields", "Flat and open: villages, windmills and long lanes between the fields", 0, [
        (51.2514, 6.6901, "!"), (51.2340, 6.6542), (51.2398, 6.6052), (51.2676, 6.6089), (51.2820, 6.6300), (51.3063, 6.6793), (51.3180, 6.6900), (51.2985, 6.7200), (51.2850, 6.7000), (51.2663, 6.6744), (51.2541, 6.6980)]),
    "north": ("Linn and Uerdingen", "Flat and long: Burg Linn, the Rhine at Krefeld and the ferry of Langst", 0, [
        (51.2663, 6.6744, "!"), (51.2820, 6.6300), (51.3150, 6.6200), (51.3330, 6.6347, "!"), (51.3500, 6.6500), (51.3380, 6.6700), (51.3180, 6.6900), (51.3063, 6.6793), (51.2985, 6.7200), (51.2850, 6.7000), (51.2514, 6.6901), (51.2310, 6.7542), (51.2445, 6.7380), (51.2676, 6.6089)]),
    "south": ("Neuss and the south", "Flat: the minster of Neuss, two bridges, the gardens of the south", 0, [
        (51.2162, 6.7578, "!"), (51.2060, 6.7330), B(-1185, 3447), B(-1970, 3704), (51.1990, 6.6933, "!"), (51.1950, 6.7050), (51.1850, 6.7300), B(1684, 6493), B(1775, 5869), (51.1850, 6.8000), (51.1950, 6.8200), (51.2082, 6.7932), (51.2165, 6.7740), (51.2273, 6.7201), (51.2294, 6.6999)]),
    "grafenberg": ("Grafenberg and Aaper Wald", "Hills in the woods, the way of the Tour de France 2017", 1, [
        (51.2372, 6.8629, "!"), (51.2440, 6.8450), (51.2500, 6.8330), (51.2620, 6.8350), (51.2720, 6.8420), (51.2790, 6.8300), (51.2850, 6.8500), (51.2720, 6.8650), (51.2600, 6.8700), (51.2560, 6.8480), (51.2500, 6.8720), (51.2450, 6.8900), (51.2370, 6.9000), (51.2499, 6.8006), (51.2280, 6.8250)]),
    "ratingen": ("Ratingen and Angertal", "Hills on quiet lanes east of the town", 1, [
        (51.2989, 6.8505, "!"), (51.3100, 6.8700), (51.3250, 6.8900), (51.3200, 6.9200), (51.3050, 6.9300), (51.2900, 6.9100), (51.2780, 6.8900), (51.2850, 6.8500), (51.2720, 6.8420), (51.2990, 6.8100), (51.3200, 6.8200), (51.3400, 6.8500), (51.3400, 6.9000), (51.2620, 6.9300)]),
    "neander": ("Neanderthal", "Hills, up the valley of the Düssel to where the Neanderthal was found", 1, [
        (51.2372, 6.8629, "!"), (51.2300, 6.8850), (51.2230, 6.9100), (51.2268, 6.9511, "!"), (51.2400, 6.9500), (51.2520, 6.9400), (51.2560, 6.9100), (51.2450, 6.8900), (51.2560, 6.8480), (51.2100, 6.8900), (51.2050, 6.8500), (51.2280, 6.8250), (51.2700, 6.9200)]),
}


def load():
    f = open(os.path.join(HERE, "city/map/streets.bin"), "rb")
    f.read(4)
    head = json.loads(f.read(struct.unpack("<I", f.read(4))[0]))
    return head, {a[0]: np.frombuffer(f.read(int(a[2])), {"f4": "<f4", "i4": "<i4"}.get(a[1], "u1")) for a in head["arrays"]}


class Net:
    def __init__(self):
        self.head, a = load()
        self.P = a["nodes"].reshape(-1, 3).astype(float)
        self.first, self.to, self.eseg = a["first"], a["to"], a["eseg"]
        n = len(self.P)
        self.frm = np.repeat(np.arange(n), np.diff(self.first))
        way = a["sway"][self.eseg]
        self.kind, self.flags = a["kind"][way], a["flags"][way]
        self.length = np.hypot(*(self.P[self.to][:, [0, 2]] - self.P[self.frm][:, [0, 2]]).T)
        cost = np.array([COST.get(int(k), 1.1) for k in range(256)])[self.kind]
        cost = cost * np.where(a["made"][way] > 0, 1.12, 1.0)
        self.cost = self.length * cost + 0.01
        self.cost[(self.flags & 4) > 0] = 1e6          # tunnels
        deg = np.diff(self.first)
        self.cost += np.where(deg[self.to] > 2, 4.0, 0.0)
        self.edge = {}
        for e, (u, v) in enumerate(zip(self.frm.tolist(), self.to.tolist())): self.edge.setdefault((u, v), e)
        self.n = n
        # places that one can leave and reach
        self.good = np.zeros(n, bool)
        g = csr_matrix((self.cost, (self.frm, self.to)), (n, n))
        start = self.near(0, 0, all=True)
        for m in (g, g.T.tocsr()): self.good |= False
        a_, b_ = (np.isfinite(dijkstra(m, indices=start, limit=4e5)) for m in (g, g.T.tocsr()))
        self.good = a_ & b_

    def near(self, x, z, all=False):
        d = np.hypot(self.P[:, 0] - x, self.P[:, 2] - z) + np.where(np.diff(self.first) == 0, 1e9, 0)
        if not all: d = d + np.where(self.good, 0, 1e9)
        return int(d.argmin())

    def path(self, cost, a, b):
        m = csr_matrix((cost, (self.frm, self.to)), (self.n, self.n))
        _, before = dijkstra(m, indices=a, return_predecessors=True, limit=1.5e5)
        out = [b]
        while out[-1] != a:
            if before[out[-1]] < 0: return None
            out.append(int(before[out[-1]]))
        return out[::-1]


def ring(net, stops):
    """The way through all stops and back, with as little as possible ridden twice. Returns nodes, or None."""
    cost = net.cost.copy()
    out = [stops[0]]
    for a, b in zip(stops, stops[1:] + stops[:1]):
        if a == b: continue
        leg = net.path(cost, a, b)
        if leg is None: return None
        out += leg[1:]
        P = net.P
        for u, v in zip(leg, leg[1:]):
            for key in ((u, v), (v, u)):
                if key in net.edge: cost[net.edge[key]] += net.length[net.edge[key]] * 3.0
    return prune(out)


def prune(p):
    """Takes out spurs: there and back again."""
    out = []
    for n in p:
        if len(out) > 1 and out[-2] == n: out.pop()
        else: out.append(n)
    while len(out) > 3 and out[1] == out[-2]: out = out[1:-1]
    return out


def judge(net, p):
    q = net.P[p]
    d = np.hypot(*np.diff(q[:, [0, 2]], axis=0).T)
    seen, twice = set(), 0.0
    for u, v, l in zip(p, p[1:], d):
        k = (min(u, v), max(u, v))
        if k in seen: twice += l
        seen.add(k)
    # corners: the direction 15 m before and after each point
    s = np.concatenate([[0], np.cumsum(d)])
    at = np.arange(0, s[-1], 10.0)
    x, z = np.interp(at, s, q[:, 0]), np.interp(at, s, q[:, 2])
    h = np.unwrap(np.arctan2(np.diff(z), np.diff(x)))
    turn = np.abs(h[3:] - h[:-3])
    corners = int((np.diff((turn > 0.9).astype(int)) == 1).sum())
    y = np.convolve(np.interp(at, s, q[:, 1]), np.ones(9) / 9, "valid")
    up = float(np.maximum(np.diff(y), 0).sum())
    return s[-1], twice / s[-1], corners / (s[-1] / 1000), up


_net = None

def solve(job):
    global _net
    if _net is None: _net = Net()
    net = _net
    key, km = job
    name, text, hilly, places = TOURS[key]
    spots, must = [], []
    for i, p in enumerate(places):
        if p[0] == "m": x, z = p[1], p[2]
        else: x, z = (p[1] - LON) * KX, -(p[0] - LAT) * KZ
        n = net.near(x, z)
        off = math.hypot(net.P[n, 0] - x, net.P[n, 2] - z)
        if off > 400: print("  far from any street:", key, p, round(off), flush=True)
        spots.append(n)
        if p[-1] == "!": must.append(i)
    g = csr_matrix((net.cost, (net.frm, net.to)), (net.n, net.n))
    D = dijkstra(g, indices=spots)[:, spots] / 1.12
    want = km * 1000.0
    cand = []
    rest = [i for i in range(len(spots)) if i not in must]
    for r in range(0, len(rest) + 1):
        for c in itertools.combinations(rest, r):
            s = sorted(must + list(c))
            if len(s) < 2: continue
            l = sum(D[a, b] for a, b in zip(s, s[1:] + s[:1]))
            if 0.78 * want < l < 1.25 * want: cand.append((abs(l / want - 1.0), s))
    cand.sort(key=lambda t: t[0])
    best = None
    picked = cand[:12] + cand[12:500:33]
    for _, s in picked:
        p = ring(net, [spots[i] for i in s])
        if p is None: continue
        l, twice, corners, up = judge(net, p)
        bad = abs(l / want - 1) * 4 + twice * 5 + corners * 0.09 - (min(up / l * 1000, 14) * 0.03 if hilly else 0) - 0.02 * len(s)
        if abs(l / want - 1) > 0.09: bad += 2
        if best is None or bad < best[0]: best = (bad, p, l, twice, corners, up, s)
    if best is None or abs(best[2] / want - 1) > 0.09 or best[3] > 0.16: return key, km, None, (best[2:6] if best else None)
    p = best[1]
    q = net.P[p]
    keep = [0]                                    # points on a straight line are not needed
    for i in range(1, len(p) - 1):
        a, b = q[keep[-1], [0, 2]], q[i + 1, [0, 2]]
        mid = q[keep[-1] + 1:i + 1][:, [0, 2]]
        t = b - a
        L = np.hypot(*t)
        if L < 0.1 or L > 60 or np.abs((mid[:, 0] - a[0]) * t[1] - (mid[:, 1] - a[1]) * t[0]).max() / L > 0.15: keep.append(i)
    keep.append(len(p) - 1)
    xy = np.round(q[keep][:, [0, 2]] * 10).astype(int)
    step = np.vstack([xy[:1], np.diff(xy, axis=0)])
    return key, km, {"m": round(best[2]), "up": round(best[5]), "line": step.ravel().tolist()}, best[2:6]


if __name__ == "__main__":
    only = sys.argv[1:]
    jobs = [(k, l) for k in TOURS for l in LENGTHS if not only or k in only]
    out = {}
    with ProcessPoolExecutor(12) as pool:
        for key, km, got, how in pool.map(solve, jobs):
            print("%-13s %3d km  %s" % (key, km, "%s  %.1f km, twice %.0f %%, corners %.1f a km, up %.0f m" % ("ok " if got else "-- ", how[0] / 1000, how[1] * 100, how[2], how[3]) if how else "nothing"), flush=True)
            if got: out.setdefault(key, {"name": TOURS[key][0], "text": TOURS[key][1], "hilly": bool(TOURS[key][2]), "km": {}})["km"][str(km)] = got
    if out:
        path = os.path.join(HERE, "city/map/tours.json")
        if only: out = {**json.load(open(path)), **out}      # the others stay
        json.dump(out, open(os.path.join(HERE, "city/map/tours.json"), "w"), separators=(",", ":"), ensure_ascii=False)
        print(os.path.getsize(os.path.join(HERE, "city/map/tours.json")) // 1000, "kB")
