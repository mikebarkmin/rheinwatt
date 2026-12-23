"""Where the masts of the tram and light rail lines stand. The map has the tracks but hardly any masts, so they are
placed as usual: between two tracks, else beside a track of its own; where the tracks lie in a street, poles on both
pavements with a wire across. Used by build_streets.py. One row per support:
x, z, direction x, z, kind (0 mast, 1 span wire), a, b, height of the rails
kind 0: the mast stands at x, z and holds wires a and b metres to the right (0: none);
kind 1: poles stand a and b metres to the right of x, z;
kind 2: a street lamp hangs above x, z on a wire between a and b metres to the right."""
import collections, math
import numpy as np

EVERY = 32.0


def place(P, Y, A, B, W, tracks, streets, paths, half, edge, lamps=()):
    """tracks, streets: segment numbers; half, edge: metres from the middle of way w to the kerb and to the outer edge."""
    size = 24.0
    grid = {}
    for name, segs in (("t", tracks), ("s", streets), ("p", paths)):
        g = collections.defaultdict(list)
        for i in segs:
            a, b = P[A[i]], P[B[i]]
            lo, hi = np.floor((np.minimum(a, b) - 10) / size).astype(int), np.floor((np.maximum(a, b) + 10) / size).astype(int)
            for x in range(lo[0], hi[0] + 1):
                for y in range(lo[1], hi[1] + 1): g[x, y].append(i)
        grid[name] = g

    def around(name, p): return grid[name].get((math.floor(p[0] / size), math.floor(p[1] / size)), ())

    def offset(i, p, u):                           # how far right of p segment i passes, if it runs along u
        a, b = P[A[i]], P[B[i]]; d = b - a; l = math.hypot(*d)
        if l < .1 or abs(d @ u) < .9 * l: return None
        t = (p - a) @ d / l
        if t < -1 or t > l + 1: return None
        q = a + d * (t / l) - p
        return -u[1] * q[0] + u[0] * q[1]

    rows, taken = [], collections.defaultdict(list)
    run, last = 0.0, None
    for i in tracks:
        a, b = P[A[i]], P[B[i]]; l = math.hypot(*(b - a))
        if l < .1: continue
        run = run if last == W[i] else EVERY / 2
        last = W[i]
        u = (b - a) / l; right = np.array([-u[1], u[0]])
        while run < l:
            p = a + u * run; y = Y[A[i]] + (Y[B[i]] - Y[A[i]]) * run / l
            run += EVERY
            near = [o for o in (offset(j, p, u) for j in around("t", p) if W[j] != W[i] or j == i) if o is not None and 2.2 < abs(o) < 7.5]
            other = min(near, key=abs) if near else 0.0
            key = tuple(np.floor(p / 40).astype(int))
            mid = p + right * other / 2
            if any(math.hypot(mid[0] - q[0], mid[1] - q[1]) < EVERY * .55 for x in (-1, 0, 1) for z in (-1, 0, 1) for q in taken[key[0] + x, key[1] + z]): continue
            inside = []
            for j in around("s", p):
                o = offset(j, p, u)
                if o is not None and abs(o) < half[W[j]] + .3: inside.append((o, edge[W[j]]))
            if inside:                             # in the street
                r = max(o + e for o, e in inside) - .5; s = min(o - e for o, e in inside) + .5
                rows.append((*p, *u, 1, min(s, other - 2.2, -2.2), max(r, other + 2.2, 2.2), y))
            elif abs(other) >= 2.9:                # between the tracks
                rows.append((*mid, *u, 0, -other / 2, other / 2, y))
            else:                                  # beside
                side = 2.4 if other <= 0 else -2.4
                rows.append((*(p + right * side), *u, 0, -side, (other - side) if other else 0, y))
            taken[key].append(mid)
        run -= l
    for i in lamps:                                # lamps on wires across the street
        a, b = P[A[i]], P[B[i]]; l = math.hypot(*(b - a))
        if l < .1: continue
        u = (b - a) / l; run = EVERY / 2 if last != W[i] else run; last = W[i]
        while run < l:
            p = a + u * run; run += EVERY
            rows.append((*p, *u, 2, -half[W[i]] - 5, edge[W[i]] + .3, Y[A[i]] + (Y[B[i]] - Y[A[i]]) * run / l if run < l else Y[B[i]]))
        run -= l
    # none in the lane of a cross street or on a path: it moves along the track until it stands free
    good = []
    for r in rows:
        ends_of = lambda r: [] if r[4] == 2 else [r[:2]] if r[4] == 0 else [(r[0] - r[3] * k, r[1] + r[2] * k) for k in r[5:7]]
        def blocked(q):
            q = np.array(q)
            for j in (*around("s", q), *around("p", q)):
                a, b = P[A[j]], P[B[j]]; d = b - a
                t = min(max((q - a) @ d / max(d @ d, .01), 0), 1)
                if math.hypot(*(a + d * t - q)) < half[W[j]] + .25: return True
            return False
        for go in (0, 2, -2, 4, -4, 6, -6):
            at = (r[0] + r[2] * go, r[1] + r[3] * go, *r[2:])
            if not any(blocked(q) for q in ends_of(at)): good.append(at); break
    return np.array(good or np.zeros((0, 8)), float)
