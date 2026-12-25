"""Corrects single streets in the finished map, city/map/streets.bin. Needs numpy and none of the original data.

    python3 tools/edit_streets.py show LAT LON                 # the streets around a place, with their numbers
    python3 tools/edit_streets.py move LAT LON EAST SOUTH      # moves the nearest point of a street by so many metres, at most 5
    python3 tools/edit_streets.py lift LAT LON UP              # and this one its height
    python3 tools/edit_streets.py join LAT LON                 # makes a junction where two streets cross without one
    python3 tools/edit_streets.py tidy                         # short paths that end nowhere: the tiny ones go, the others cannot be ridden any more
    python3 tools/edit_streets.py level                        # paths and side streets come to a street at its own height as far as its edge
    python3 tools/edit_streets.py snug                         # a path on the pavement of a street lies as high as that
    python3 tools/edit_streets.py halves                       # on divided roads nobody rides against the traffic
    python3 tools/edit_streets.py close WAY ...                # nobody rides there, like on the ramp of an underground car park
    python3 tools/edit_streets.py drop WAY ...                 # takes a way out
    python3 tools/edit_streets.py clean                        # takes out pieces of a few centimetres
    python3 tools/edit_streets.py set WAY FIELD=VALUE ...      # width, park_r, park_l, walk_r, walk_l, bike_r, bike_l in decimetres; made: 0 asphalt, 1 loose, 2 stones

Fly mode (F3) shows the coordinates of a place."""
import math, sys
import numpy as np
from round_bends import LAND, grid_of, read, write

FILE = "city/map/streets.bin"
FIELDS = "width", "park_r", "park_l", "walk_r", "walk_l", "bike_r", "bike_l", "made"


def place(lat, lon):
    return np.array([math.radians(float(lon) - 6.75) * 6371000 * math.cos(math.radians(51.24)), -math.radians(float(lat) - 51.24) * 6371000])


def crossing(s, P, p):
    """The two streets that cross nearest to p without sharing a point: (segment, segment, place)."""
    A, B = s["sa"], s["sb"]; mid = (P[A] + P[B])[:, [0, 2]] / 2; long = np.hypot(*(P[A] - P[B])[:, [0, 2]].T)
    near = np.flatnonzero((np.hypot(*(mid - p).T) < long / 2 + 5) & (s["kind"][s["sway"]] < 20)); best = None
    for k, i in enumerate(near):
        for j in near[k + 1:]:
            if {A[i], B[i]} & {A[j], B[j]}: continue
            a, u, c, v = P[A[i]][[0, 2]], (P[B[i]] - P[A[i]])[[0, 2]], P[A[j]][[0, 2]], (P[B[j]] - P[A[j]])[[0, 2]]; det = u[0] * v[1] - u[1] * v[0]
            if abs(det) < 1e-6: continue
            w = c - a; t, r = (w[0] * v[1] - w[1] * v[0]) / det, (w[0] * u[1] - w[1] * u[0]) / det
            if not (0 <= t <= 1 and 0 <= r <= 1): continue
            x = a + u * t; d = np.hypot(*(x - p)); hi, hj = P[A[i]][1] + t * (P[B[i]] - P[A[i]])[1], P[A[j]][1] + r * (P[B[j]] - P[A[j]])[1]
            if d < 5 and (best is None or d < best[0]): best = (d, int(i), int(j), x, hi, hj)
    if best is None: sys.exit("no two streets cross within 5 m without a junction")
    if abs(best[4] - best[5]) > 1: sys.exit("one passes %.1f m above the other" % abs(best[4] - best[5]))
    return best


def join(head, s, P, p):
    _, i, j, x, hi, hj = crossing(s, P, p); split = (i, j); n = len(P)
    close = [(int(m), other) for one, other in ((i, j), (j, i)) for m in (s["sa"][one], s["sb"][one]) if np.hypot(*(P[m][[0, 2]] - x)) < .5]
    if len(close) > 1: sys.exit("they meet there already, by way of a piece of a few centimetres")
    if close: n, split = close[0][0], (close[0][1],)          # a point that is there already
    if n == len(P): P = np.vstack([P, [x[0], (hi + hj) / 2, x[1]]]).astype("f4")
    A, B, W, R = (s[k].tolist() for k in ("sa", "sb", "sway", "sride")); F, T, E = (s[k].tolist() for k in ("first", "to", "eseg"))
    exits = {}                                   # node -> its new exits; every other node keeps its own
    get = lambda m: exits.setdefault(m, list(zip(T[F[m]:F[m + 1]], E[F[m]:F[m + 1]])))
    mine = exits.setdefault(n, []) if n >= len(F) - 1 else get(n)
    for i in split:
        a, b, k = A[i], B[i], len(A); A.append(n); B.append(b); W.append(W[i]); R.append(R[i]); B[i] = n
        out_a, out_b = get(a), get(b)
        for q, (_, e) in enumerate(out_a):       # along the street, and against it
            if e == i: out_a[q] = (n, i); mine.append((b, k))
        for q, (_, e) in enumerate(out_b):
            if e == i: out_b[q] = (n, k); mine.append((a, i))
    to, seg, first, at = [], [], [0], 0
    for m in sorted(exits):
        if m < len(F) - 1: to += T[F[at]:F[m]]; seg += E[F[at]:F[m]]; first += [len(to) - F[m] + f for f in F[at + 1:m + 1]]; at = m + 1
        else: to += T[F[at]:]; seg += E[F[at]:]; first += [len(to) - F[-1] + f for f in F[at + 1:]]
        to += [e[0] for e in exits[m]]; seg += [e[1] for e in exits[m]]; first.append(len(to))
    if at < len(F) - 1 and n < len(F) - 1: to += T[F[at]:]; seg += E[F[at]:]; first += [len(to) - F[-1] + f for f in F[at + 1:]]
    print("junction", n, "at", x.round(2), "with", len(mine), "ways out")
    return packed(head, {**s, "nodes": P, "sa": A, "sb": B, "sway": W, "sride": R, "first": first, "to": to, "eseg": seg})


def packed(head, s, keep=None):
    """Without the segments that are not kept, in the order of their streets, with the exits and the grid to match. What cannot be ridden has no exits."""
    A, B, W, R, F, T, E = (np.asarray(s[k]) for k in ("sa", "sb", "sway", "sride", "first", "to", "eseg")); P = np.asarray(s["nodes"]).reshape(-1, 3)
    keep = np.ones(len(A), bool) if keep is None else keep
    order = np.argsort(W, kind="stable"); order = order[keep[order]]; new = np.full(len(A), -1); new[order] = np.arange(len(order))
    stays = keep[E] & (R[E] > 0); node = np.repeat(np.arange(len(F) - 1), np.diff(F))[stays]
    first = np.concatenate([[0], np.cumsum(np.bincount(node, minlength=len(F) - 1))])
    A, B = A[order], B[order]; gfirst, gseg = grid_of(head, P.astype(float), A, B)
    return {**s, "sa": A, "sb": B, "sway": W[order], "sride": R[order], "first": first, "to": T[stays], "eseg": new[E[stays]], "gfirst": gfirst, "gseg": gseg}


SIDE = 5, 6, 7, 13                           # residential, unclassified, living street, service: not the carriageways of a large junction
STEP, MOST, STEEP = .03, .3, .12              # metres of a step that nobody sees, of a change that is too much, and how steep a path may become

def level(head, s, P, only=None):
    """A street lies flat across its whole width, but what comes to it used to rise or fall from its middle on, and so lay some centimetres
    above or below its pavement. This puts a point at its edge, as high as the street is there. Does nothing where that is so already.
    only: the points to look at, one truth value for each."""
    P = P.astype(float).copy(); A, B, W, R = s["sa"], s["sb"], s["sway"], s["sride"]; kind, flags = s["kind"][W], s["flags"][W]
    half = np.maximum(s["width"][W] / 20, .75); use = np.flatnonzero((kind < 20) & (flags & 4 == 0))
    N, G, O = np.concatenate([A[use], B[use]]), np.concatenate([use, use]), np.concatenate([B[use], A[use]]); o = np.argsort(N, kind="stable")
    N, G, O = N[o], G[o], O[o]; at = np.searchsorted(N, np.arange(len(P) + 1)); many = np.diff(at)
    on_road = np.zeros(len(P), bool); on_road[A[use][kind[use] < 14]] = True; on_road[B[use][kind[use] < 14]] = True
    split, moved, was = {}, {}, P[:, 1].copy()
    for n in np.flatnonzero((many >= 2) if only is None else (many >= 2) & only):
        g, far = G[at[n]:at[n + 1]], O[at[n]:at[n + 1]]; road = kind[g] < 14
        trail = not road.any()                       # only paths meet here
        if (flags[g] & 2).any() or trail and len(g) < 3: continue
        v = P[far] - P[n]; long = np.hypot(v[:, 0], v[:, 2])
        if long.min() < .05: continue
        u = v[:, [0, 2]] / long[:, None]
        if trail:                                    # the widest of those that go straight on
            on = [k for k in range(len(g)) if (u @ u[k]).min() < -.8]
            if not on: continue
            m = max(on, key=lambda k: half[g[k]])
        else: m = int(np.flatnonzero(road)[np.argmax(half[g][road])])
        w = W[g[m]]; t = u[m]
        back = [k for k in range(len(g)) if (road[k] or trail) and u[k] @ t < -.8]; ahead = A[g[m]] == n
        for k in range(len(g)):
            along, across = u[k] @ t, t[0] * u[k][1] - t[1] * u[k][0]
            if k == m or road[k] and (W[g[k]] == w or kind[g[k]] not in SIDE) or trail and k in back or abs(across) < (.6 if road[k] else .35): continue
            right = (across > 0) == ahead; i, e = int(g[k]), int(far[k])
            wide = half[g[m]] + (0 if road[k] or trail else (int(s["park_r" if right else "park_l"][w]) + int(s["walk_r" if right else "walk_l"][w])) / 10)
            d = wide / abs(across) + .4 + half[i] * abs(along) / abs(across); lead = m if along >= 0 or not back else back[0]
            slope = 0. if long[lead] < 1 else min(max(v[lead][1] / long[lead], -.1), .1) * (u[k] @ u[lead]); own = v[k][1] / long[k]
            if abs(own - slope) * min(d, long[k]) < STEP: continue
            run, gone, a = [], 0., n                     # points on the way to the edge
            while True:
                far_ = float(np.hypot(*(P[e] - P[a])[[0, 2]]))
                if d < gone + far_ - 1.5:                 # the edge lies on this piece
                    share = (d - gone) / far_; old = was[a] + (was[e] - was[a]) * share; to = was[n] + slope * d
                    most = max(STEEP, abs(was[e] - was[a]) / far_ + .04) * (far_ - (d - gone)); y = min(max(to, was[e] - most), was[e] + most)
                    y = min(max(y, old - MOST), old + MOST)
                    if abs(y - old) >= STEP: split.setdefault(i, []).append((share if A[i] == a else 1 - share, y))
                    part = (y - old) / (to - old) if abs(to - old) > .001 else 1.
                    for x, dist in run: moved.setdefault(x, []).append(was[x] + (was[n] + slope * dist - was[x]) * min(max(part, 0), 1))
                    break
                gone += far_; near = G[at[e]:at[e + 1]]
                if far_ < .05 or (flags[near] & 2).any() or many[e] > (2 if road[k] or trail or on_road[e] else 3): break
                run.append((e, gone))
                if gone >= d or many[e] != 2:
                    for x, dist in run: moved.setdefault(x, []).append(was[n] + slope * dist)
                    break
                i, a = int(near[0] if near[1] == i else near[1]), e; e = int(B[i] if A[i] == a else A[i])
    for e, ys in moved.items(): P[e][1] = was[e] + min(max(sum(ys) / len(ys) - was[e], -MOST), MOST)
    for _ in range(6):                       # not at the price of a ramp beside it
        for e in moved:
            for i in G[at[e]:at[e + 1]]:
                a, b = A[i], B[i]; far_ = max(np.hypot(*(P[a] - P[b])[[0, 2]]), .3)
                if abs(P[a][1] - P[b][1]) / far_ > max(STEEP, abs(was[a] - was[b]) / far_ + .02): P[e][1] = (P[e][1] + was[e]) / 2; break
    for i, cuts in split.items():
        a, b = P[A[i]], P[B[i]]; cuts.sort()
        if len(cuts) == 2 and (cuts[1][0] - cuts[0][0]) * np.hypot(*(b - a)[[0, 2]]) < 1.5: split[i] = [((cuts[0][0] + cuts[1][0]) / 2, (cuts[0][1] + cuts[1][1]) / 2)]
    print(sum(map(len, split.values())), "points put in,", len(moved), "moved up or down")
    return with_points(head, s, P, split)


def with_points(head, s, P, split):
    """Puts points into streets. split: segment -> [(share of its length, height or None for the even slope), ...]"""
    A, B, W, R = s["sa"], s["sb"], s["sway"], s["sride"]
    new, parts, count = [], {}, len(P)       # parts: segment -> its nodes in turn
    for i, cuts in split.items():
        a, b = P[A[i]], P[B[i]]; run = [int(A[i])]; near = .5 / max(np.hypot(*(b - a)[[0, 2]]), .01)      # no crumbs at the ends
        cuts = sorted((c for c in cuts if near < c[0] < 1 - near), key=lambda c: c[0])
        for share, y in cuts:
            p = a + (b - a) * share; p[1] = p[1] if y is None else y; new.append(p); run.append(count); count += 1
        parts[i] = run + [int(B[i])]
    if not new: return {**s, "nodes": P.astype("f4")}
    size = np.ones(len(A), int); size[list(parts)] = [len(r) - 1 for r in parts.values()]; begin = np.concatenate([[0], np.cumsum(size)])[:-1]
    a2, b2 = np.repeat(A, size), np.repeat(B, size)
    for i, r in parts.items(): a2[begin[i]:begin[i] + size[i]], b2[begin[i]:begin[i] + size[i]] = r[:-1], r[1:]
    F, T, E = (np.asarray(s[k]).copy() for k in ("first", "to", "eseg")); from_ = np.repeat(np.arange(len(F) - 1), np.diff(F)); old = E.copy()
    start = A[old] == from_; E = np.where(start, begin[old], begin[old] + size[old] - 1); T = np.where(start, b2[E], a2[E])
    n2, t2, e2 = [], [], []                  # and the way on from the new points
    for x in np.flatnonzero(size[old] > 1):
        r, i = parts[int(old[x])], int(begin[old[x]])
        for k in range(1, len(r) - 1):
            n2.append(r[k]); t2.append(r[k + 1] if start[x] else r[k - 1]); e2.append(i + k if start[x] else i + k - 1)
    n3 = np.concatenate([from_, np.array(n2, int)]); o = np.argsort(n3, kind="stable")
    return packed(head, {**s, "nodes": np.concatenate([P, np.array(new)]).astype("f4"), "sa": a2, "sb": b2, "sway": np.repeat(W, size), "sride": np.repeat(R, size),
        "first": np.concatenate([[0], np.cumsum(np.bincount(n3, minlength=count))]),
        "to": np.concatenate([T, np.array(t2, int)])[o], "eseg": np.concatenate([E, np.array(e2, int)])[o]})


def snug(head, s, P):
    """A path of its own that runs along the pavement of a street comes to lie as high as the pavement. Both were measured apart, and
    a few centimetres between them look like broken slabs."""
    P = P.astype(float).copy(); A, B, W = s["sa"], s["sb"], s["sway"]; kind, flags = s["kind"][W], s["flags"][W]; half = s["width"][W] / 20
    walks = np.flatnonzero((kind < 14) & (flags & 6 == 0) & (s["walk_r"][W].astype(int) + s["walk_l"][W] > 0))
    use = (kind < 20) & (flags & 4 == 0); road, bridge, path = (np.zeros(len(P), bool) for _ in range(3)); inside = np.zeros(len(P))
    for on, which in ((road, use & (kind < 14)), (bridge, use & (flags & 2 > 0)), (path, use & (kind >= 14))): on[A[which]] = True; on[B[which]] = True
    for e in (A, B): np.maximum.at(inside, e[use], half[use])
    grid = {}
    for i in walks:
        a, b = P[A[i]], P[B[i]]; many = int(np.hypot(*(b - a)[[0, 2]]) // 8) + 1
        for c in {(int(x // 16), int(z // 16)) for x, z in zip(np.linspace(a[0], b[0], many + 1), np.linspace(a[2], b[2], many + 1))}: grid.setdefault(c, []).append(i)
    was, moved = P[:, 1].copy(), {}
    for n in np.flatnonzero(path & ~road & ~bridge):
        x, y, z = P[n]; cx, cz = int(x // 16), int(z // 16); best = None
        for i in {i for p in (-1, 0, 1) for q in (-1, 0, 1) for i in grid.get((cx + p, cz + q), ())}:
            a, b = P[A[i]], P[B[i]]; dx, dz = b[0] - a[0], b[2] - a[2]; long = math.hypot(dx, dz)
            if long < .3: continue
            t = ((x - a[0]) * dx + (z - a[2]) * dz) / long / long
            if not -.02 <= t <= 1.02: continue
            off = (dx * (z - a[2]) - dz * (x - a[0])) / long; side = "r" if off > 0 else "l"; w = W[i]; walk = s["walk_" + side][w] / 10
            inner = half[i] + s["park_" + side][w] / 10; to = a[1] + (b[1] - a[1]) * min(max(t, 0), 1)
            if walk == 0 or not inner - .3 < abs(off) < inner + walk + inside[n] * .6 or abs(to - y) > .5: continue
            if best is None or abs(off) - inner < best[0]: best = abs(off) - inner, to
        if best and abs(best[1] - y) > .015: moved[n] = best[1]
    for n, y in moved.items(): P[n][1] = y
    at = {}
    for i in np.flatnonzero(use & (np.isin(A, list(moved)) | np.isin(B, list(moved)))): at.setdefault(int(A[i]), []).append(i); at.setdefault(int(B[i]), []).append(i)
    for _ in range(6):                       # not at the price of a ramp beside it
        for n in moved:
            for i in at.get(int(n), []):
                a, b = A[i], B[i]; far = max(np.hypot(*(P[a] - P[b])[[0, 2]]), .3)
                if abs(P[a][1] - P[b][1]) / far > max(STEEP, abs(was[a] - was[b]) / far + .02): P[n][1] = (P[n][1] + was[n]) / 2; break
    print(len(moved), "points of paths laid level with the pavement beside them"); return {**s, "nodes": P.astype("f4")}


def halves(head, s, P):
    """Some carriageways of divided roads may be ridden both ways, as a cycle path runs beside them. Without that path one rides towards the cars:
    there the way back is only the other carriageway."""
    A, B, W, F, T, E = (np.asarray(s[k]) for k in ("sa", "sb", "sway", "first", "to", "eseg")); start = np.repeat(np.arange(len(F) - 1), np.diff(F))
    kind = s["kind"][W]; one = (s["flags"][W] & 1 > 0) & (kind < 5); back = np.zeros(len(A), bool); back[E[start == B[E]]] = True
    d = (P[B] - P[A])[:, [0, 2]]; long = np.maximum(np.hypot(*d.T), .01); u = d / long[:, None]; mid = (P[A] + P[B])[:, [0, 2]] / 2; keep, shut = np.ones(len(E), bool), {}
    for w in np.unique(W[one & back & (s["bike_l"][W] == 0)]):
        mine = np.flatnonzero(W == w); found = 0.
        for i in mine:
            r = mid[i] - mid; near = np.flatnonzero(one & (W != w) & (np.hypot(*r.T) < long / 2 + 30) & (u @ u[i] < -.9))
            along = np.abs((r[near] * u[near]).sum(1)) < long[near] / 2 + 8; to_left = u[i][0] * -r[near][:, 1] - u[i][1] * -r[near][:, 0] < 0
            if (along & to_left).any(): found += long[i]
        if found > .6 * long[mine].sum(): shut[int(w)] = long[mine].sum()
    for w, m in shut.items(): print("way %d %s: %d m" % (w, head["names"][s["wname"][w]], m))
    keep[np.isin(W[E], list(shut)) & (start == B[E])] = False
    print(len(shut), "carriageways,", int((~keep).sum()), "ways back closed")
    return {**s, "first": np.concatenate([[0], np.cumsum(np.bincount(start[keep], minlength=len(F) - 1))]).astype(F.dtype), "to": T[keep], "eseg": E[keep]}


def close(head, s, ways):
    A, B, W, F, T, E = (np.asarray(s[k]) for k in ("sa", "sb", "sway", "first", "to", "eseg")); start = np.repeat(np.arange(len(F) - 1), np.diff(F))
    keep = ~np.isin(W[E], ways); flags = np.array(s["flags"]); flags[ways] &= 247; ride = np.array(s["sride"]); ride[np.isin(W, ways)] = 0
    left = np.bincount(start[keep], minlength=len(F) - 1); ends = {int(n) for i in np.flatnonzero(np.isin(W, ways)) for n in (A[i], B[i]) if left[n] == 1}
    print(int((~keep).sum()), "exits closed; new ends:", [list(np.round(s["nodes"].reshape(-1, 3)[n], 1)) for n in ends])
    return {**s, "flags": flags, "sride": ride, "first": np.concatenate([[0], np.cumsum(left)]).astype(F.dtype), "to": T[keep], "eseg": E[keep]}


CRUMB = .4                                    # metres

def clean(head, s):
    """Takes out pieces of a few centimetres, which bend and jolt the way that is ridden, and points that nothing uses."""
    A, B, W, R, F, T, E = (np.asarray(s[k]).copy() for k in ("sa", "sb", "sway", "sride", "first", "to", "eseg")); P = np.asarray(s["nodes"]).reshape(-1, 3).astype(float)
    start = np.repeat(np.arange(len(F) - 1), np.diff(F)); ahead, back = np.zeros(len(A), bool), np.zeros(len(A), bool)
    ahead[E[start == A[E]]] = True; back[E[start == B[E]]] = True; many = np.bincount(np.r_[A, B], minlength=len(P))
    at = {}; keep = np.ones(len(A), bool); short = np.flatnonzero(np.hypot(*(P[A] - P[B])[:, [0, 2]].T) < CRUMB)
    look = set(A[short].tolist()) | set(B[short].tolist())
    for i in np.flatnonzero(np.isin(A, list(look)) | np.isin(B, list(look))): at.setdefault(int(A[i]), []).append(int(i)); at.setdefault(int(B[i]), []).append(int(i))
    for i in short:
        a, b = int(A[i]), int(B[i])
        if a == b: keep[i] = False; continue
        gone, stay = (a, b) if many[a] == 2 else (b, a)
        if many[gone] != 2: continue
        other = [j for j in at[gone] if j != i and keep[j]]
        if len(other) != 1 or W[other[0]] != W[i] and (s["flags"][W[i]] ^ s["flags"][W[other[0]]]) & 6: continue      # where a bridge begins
        j = other[0]
        if stay in (A[j], B[j]) or R[i] != R[j]: continue
        (A if A[j] == gone else B)[j] = stay; keep[i] = False; at[stay] = [k for k in at.get(stay, []) if k != i] + [j]
        if many[stay] == 2: P[stay, 1] = (P[stay, 1] + P[gone, 1]) / 2
    used = np.unique(np.r_[A[keep], B[keep]]); new = np.full(len(P), -1); new[used] = np.arange(len(used)); A, B = new[A], new[B]
    i = np.flatnonzero(keep); f, b = i[ahead[i]], i[back[i]]; frm, to, seg = np.r_[A[f], B[b]], np.r_[B[f], A[b]], np.r_[f, b]; o = np.lexsort((seg, frm))
    print(int((~keep).sum()), "crumbs and", len(P) - len(used), "unused points taken out")
    return packed(head, {**s, "nodes": P[used].astype("f4"), "sa": A, "sb": B, "first": np.concatenate([[0], np.cumsum(np.bincount(frm, minlength=len(used)))]), "to": to[o], "eseg": seg[o]}, keep)


STUB, SHORT = 8, 80                          # metres

def tidy(head, s, P):
    """Paths that end nowhere: below STUB metres they are taken out, below SHORT metres one cannot ride into them. Bridges, tunnels, streets
    for cars and what the edge of the map cuts off stay as they are."""
    A, B, W = s["sa"], s["sb"], s["sway"]; long = np.hypot(*(P[A] - P[B])[:, [0, 2]].T); kind, flags = s["kind"][W], s["flags"][W]
    inner = lambda n: LAND[0] + 60 < P[n][0] < LAND[2] - 60 and LAND[1] + 60 < P[n][2] < LAND[3] - 60
    def ends(on, most):                      # the pieces of every chain up to `most` metres from an open end to the next junction
        out = []
        at = {}
        for i in np.flatnonzero(on):
            at.setdefault(int(A[i]), []).append(int(i)); at.setdefault(int(B[i]), []).append(int(i))
        for n, by in at.items():
            if len(by) != 1 or not inner(n): continue
            run, far, i, m = [], 0.0, by[0], n
            while kind[i] >= 13 and not flags[i] & 6:
                run.append(i); far += long[i]; m = int(B[i]) if A[i] == m else int(A[i])
                if far >= most or len(at[m]) != 2: break
                i = [x for x in at[m] if x != i][0]
            else: continue                   # it goes on as a bridge or as a street: no dead end of its own
            if far < most and len(at[m]) > 2: out.append(run)
        return out
    keep = np.ones(len(A), bool); ride = np.array(s["sride"]).copy()
    for run in ends(kind < 20, STUB): keep[run] = False
    before = int((ride[keep] > 0).sum())
    for _ in range(4):                       # what is left of a fork may be a dead end again
        runs = ends(keep & (ride > 0), SHORT)
        for run in runs: ride[run] = 0
        if not runs: break
    print(int((~keep).sum()), "pieces of tiny stubs taken out,", before - int((ride[keep] > 0).sum()), "pieces of short dead ends closed for riding")
    return packed(head, {**s, "sride": ride}, keep)


def main(what, *rest):
    head, s = read(FILE)
    if what == "set":
        way = int(rest[0])
        for pair in rest[1:]:
            name, value = pair.split("=")
            if name not in FIELDS or not 0 <= int(value) <= 255: sys.exit("cannot set " + pair)
            s[name] = s[name].copy(); print(name, s[name][way], "->", value); s[name][way] = int(value)
        return write(FILE, head, s)
    if what == "level": return write(FILE, head, level(head, s, s["nodes"].reshape(-1, 3)))
    if what == "snug": return write(FILE, head, snug(head, s, s["nodes"].reshape(-1, 3)))
    if what == "halves": return write(FILE, head, halves(head, s, s["nodes"].reshape(-1, 3)))
    if what == "close": return write(FILE, head, close(head, s, [int(w) for w in rest]))
    if what == "drop": return write(FILE, head, packed(head, s, ~np.isin(s["sway"], [int(w) for w in rest])))
    if what == "clean": return write(FILE, head, clean(head, s))
    if what == "tidy": return write(FILE, head, tidy(head, s, s["nodes"].reshape(-1, 3)))
    P = s["nodes"].reshape(-1, 3).copy(); p = place(*rest[:2]); far = np.hypot(*(P[:, [0, 2]] - p).T)
    if what == "join": return write(FILE, head, join(head, s, P, p))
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
    if len(sys.argv) < 4 and sys.argv[1:2] not in (["close"], ["drop"]) and sys.argv[1:] not in (["tidy"], ["level"], ["snug"], ["halves"], ["clean"]): sys.exit(__doc__)
    main(*sys.argv[1:])
