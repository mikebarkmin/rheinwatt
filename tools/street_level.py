"""Heights of streets that touch: where two of them share asphalt they lie level, and none sinks to the foot of the bank at the end of a bridge."""
import collections, heapq
import numpy as np
from scipy.sparse import coo_matrix, diags
from scipy.sparse.linalg import spsolve
from scipy.spatial import cKDTree

BRIDGE, TUNNEL, PASSAGE = 2, 4, 32
SERVICE, PATH, RAIL, LIGHT_RAIL, TRAM = 13, 18, 20, 21, 22


def to_deck(Y, P, A, B, L, K, F, ground, under, reach=200.0, most=.07):
    """The surveyed ground lacks the bank at the end of many bridges, so the road fell into a hole and climbed out of it on the bridge.
    Where the measured deck lies above the end of its bridge and the road comes up again behind the hole, road and bridge run on the deck."""
    use = ((K <= PATH) | (K == LIGHT_RAIL) | (K == TRAM)) & (F & (TUNNEL | PASSAGE) == 0)
    near = collections.defaultdict(list)
    for i in np.flatnonzero(use): near[A[i]].append((int(B[i]), L[i], bool(F[i] & BRIDGE))); near[B[i]].append((int(A[i]), L[i], bool(F[i] & BRIDGE)))

    def deck(p):                                   # None where two bridges lie above each other
        h = ground.deck_at(p)
        return h[0] if h and h[-1] - h[0] < .6 else None

    def ground_deck(a): return deck(P[a]) or 1e9

    roads = {int(n) for i in np.flatnonzero(use & (K <= SERVICE) & (F & BRIDGE > 0)) for n in (A[i], B[i])}

    def spread(a, bridge, far):                    # nodes on this side of the end of the bridge, nearest first
        best, back, heap = {a: 0.0}, {}, [(0.0, a)]
        while heap:
            d, n = heapq.heappop(heap)
            if d > best[n]: continue
            yield d, n, back
            for m, l, b in near[n]:
                if b == bridge and d + l < min(best.get(m, 1e9), far): best[m] = d + l; back[m] = n; heapq.heappush(heap, (d + l, m))

    def raise_to(a, h, d, n, back):                # an even slope from the deck at a to n, d metres away
        way, at = [n], 0.0
        while way[-1] != a: way.append(back[way[-1]])
        if under & set(way): return False
        for x, y in zip(way[::-1], way[-2::-1]):
            lift[x] = max(lift.get(x, -1e9), h + (Y[n] - h) * at / d); at += float(np.hypot(*(P[y] - P[x])))
        done.append(a); return True

    first, lift, done, falls = Y.copy(), {}, [], {}
    for a, l in near.items():
        if len({b for _, _, b in l}) < 2 or a in under: continue
        h = deck(P[a])
        if h is None or not .5 < h - Y[a] < 12: continue
        own = [deck(P[a] + (P[m] - P[a]) * min(1, t / k)) for m, k, b in l if b for t in (4, 8, 12)]
        if any(o is None or abs(o - h) > 1.2 for o in own): continue       # that is another bridge above this one
        for d, n, back in spread(a, False, reach):
            if d > 5 and (h - Y[n]) / d <= most:
                if Y[n] > Y[a] + .3: raise_to(a, h, d, n, back)
                elif a in roads: falls[a] = (h, d, n, dict(back))
                break
    sure = set(done)                               # a slip road starts at the deck too if it leaves a bridge that does
    for a, (h, *rest) in falls.items():
        if any(n in sure and abs(ground_deck(n) - h) < 1.5 for _, n, _ in spread(a, True, 300)): raise_to(a, h, *rest)
    good = set(done)
    for a in done:                                 # the bridge itself; towards an end that stays low it comes down evenly
        nodes = {n: d for d, n, _ in spread(a, True, 1500)}
        low = [n for n in nodes if n not in good and any(not b for _, _, b in near[n])]
        cap = {n: 1e9 for n in nodes}
        for u in low:
            for d, n, _ in spread(u, True, 200): cap[n] = min(cap.get(n, 1e9), max(Y[u], lift.get(u, -1e9)) + most * d)
        for d, n, back in spread(a, True, 1500):   # what leads from one raised end to another stays up, whatever branches off
            if n in good:
                while n != a: cap[n] = 1e9; n = back[n]
        for n in nodes:
            h = deck(P[n])
            if h is not None and n not in under and 0 < h - Y[n] < 12: lift[n] = max(lift.get(n, -1e9), min(h, cap[n]))
    for n, h in lift.items(): Y[n] = max(Y[n], h)
    heap = [(-Y[n], n) for n in lift if Y[n] > first[n] + .05]; heapq.heapify(heap)
    while heap:                                    # side streets come up to it at no more than 10 %
        h, n = heapq.heappop(heap)
        if -h < Y[n] - .01: continue
        for m, l, b in near[n]:
            if m not in under and Y[m] < -h - .1 * l - .02: Y[m] = -h - .1 * l; heapq.heappush(heap, (-Y[m], m))
    return done


def fill(Y, P, A, B, L, K, F, ground, under, reach=95.0):
    """The ground model shows the street below where a bridge ends, so the road seemed to dive between the bank and the deck.
    Raises such a hollow to the lower of its two rims, but never above what was surveyed within 10 m."""
    road = (K <= SERVICE) | (K == LIGHT_RAIL) | (K == TRAM)
    use = road & (F & (TUNNEL | PASSAGE) == 0)
    near = collections.defaultdict(list)
    for i in np.flatnonzero(use): near[A[i]].append((int(B[i]), L[i], int(i))); near[B[i]].append((int(A[i]), L[i], int(i)))
    ends = [a for a, l in near.items() if len({bool(F[i] & BRIDGE) for _, _, i in l}) == 2]
    todo, close = [(0.0, a) for a in ends], {a: 0.0 for a in ends}
    while todo:
        d, a = heapq.heappop(todo)
        if d > close[a]: continue
        for b, l, _ in near[a]:
            if d + l < min(close.get(b, 1e9), 35): close[b] = d + l; heapq.heappush(todo, (d + l, b))
    ring = np.array([(r * np.cos(t), r * np.sin(t)) for r in (0, 3, 6, 10) for t in np.arange(8) * np.pi / 4])
    new = {}
    for a in close:
        if a in under: continue
        rims = []
        for b, l, i in near[a]:                    # the highest point on each way out
            best, seen, heap = -1e9, {a: 0.0, b: l}, [(l, b)]
            while heap:
                d, n = heapq.heappop(heap)
                if d > seen[n]: continue
                best = max(best, Y[n] - .01 * d)
                for m, k, j in near[n]:
                    if (K[j] >= LIGHT_RAIL) == (K[i] >= LIGHT_RAIL) and d + k < min(seen.get(m, 1e9), reach): seen[m] = d + k; heapq.heappush(heap, (d + k, m))
            rims.append(best)
        if len(rims) < 2: continue
        rim = sorted(rims)[-2]
        if rim < Y[a] + .35: continue
        known = [*ground.at(P[a] + ring), *(h for q in ring[[0, 8, 10, 12, 14]] for h in ground.deck_at(P[a] + q))]
        known = [h for h in known if h < rim + 1.5]
        if known and min(rim, max(known)) > Y[a] + .3: new[a] = min(rim, max(known))
    for a, h in new.items(): Y[a] = h
    # between its ends a bridge does not sag into the cutting that it spans
    deck = {a: [(b, l) for b, l, i in near[a]] for a in near if all(F[i] & BRIDGE for _, _, i in near[a])}
    span = collections.defaultdict(list)
    for i in np.flatnonzero(use & (F & BRIDGE > 0)): span[A[i]].append((int(B[i]), L[i])); span[B[i]].append((int(A[i]), L[i]))
    first = Y.copy()
    for a in deck:
        rims = []
        for b, l in span[a]:
            far, seen, heap = [], {a: 0.0, b: l}, [(l, b)]
            while heap:
                d, n = heapq.heappop(heap)
                if d > seen[n]: continue
                far.append((d, first[n]))
                for m, k in span[n]:
                    if d + k < min(seen.get(m, 1e9), 120): seen[m] = d + k; heapq.heappush(heap, (d + k, m))
            rims.append(far)
        if len(rims) < 2: continue
        best = first[a]                            # the highest straight line over the hollow
        for x in range(len(rims)):
            for z in range(x):
                for d, h in rims[x]:
                    for e, k in rims[z]: best = max(best, min(h, k), (h * e + k * d) / (d + e) - .4)
        if best > first[a] + .35: Y[a] = new[a] = best
    return new


def level(Y, P, A, B, L, K, H, F, ride, keep, land):
    """Streets that overlap side by side come to one height; the correction fades out along them."""
    S = np.flatnonzero(((K <= PATH) | (K == LIGHT_RAIL) | (K == TRAM)) & (F & (TUNNEL | PASSAGE) == 0))
    n = np.maximum(1, (L[S] / 2).astype(int)); s = np.repeat(S, n); t = (np.concatenate([np.arange(k) for k in n]) + .5) / np.repeat(n, n)
    Q = P[A[s]] * (1 - t)[:, None] + P[B[s]] * t[:, None]; D = (P[B] - P[A]) / np.maximum(L, .01)[:, None]
    pair = cKDTree(Q).query_pairs(9, output_type="ndarray"); u, v = pair[:, 0], pair[:, 1]; i, j = s[u], s[v]
    apart = np.hypot(*(Q[u] - Q[v]).T); along = np.abs((D[i] * D[j]).sum(1))
    # the points must lie beside each other, not one behind the other
    ok = (H[i] + H[j] - apart > .3) & (A[i] != A[j]) & (A[i] != B[j]) & (B[i] != A[j]) & (B[i] != B[j]) & (ride[i] | ride[j]) & ((K[i] <= SERVICE) | (K[j] <= SERVICE) | (K[i] >= LIGHT_RAIL) | (K[j] >= LIGHT_RAIL))
    ok &= (np.abs(((Q[u] - Q[v]) * D[i]).sum(1)) < 1.5) | (along < .7)
    u, v, i, j, along = u[ok], v[ok], i[ok], j[ok], along[ok]
    near = collections.defaultdict(list)
    for k in S: near[A[k]].append((int(B[k]), L[k])); near[B[k]].append((int(A[k]), L[k]))
    around = {}

    def linked(a, b):                              # metres along the streets, up to 70
        if a not in around:
            far, heap = {a: 0.0}, [(0.0, a)]
            while heap:
                d, m = heapq.heappop(heap)
                if d > far[m]: continue
                for q, l in near[m]:
                    if d + l < min(far.get(q, 1e9), 70): far[q] = d + l; heapq.heappush(heap, (d + l, q))
            around[a] = far
        return around[a].get(b, 1e9)

    gap = np.abs(Y[A[i]] * (1 - t[u]) + Y[B[i]] * t[u] - Y[A[j]] * (1 - t[v]) - Y[B[j]] * t[v])
    same = (gap < .12) | ((gap < 1.0) & (along > .85))
    for k in np.flatnonzero(~same & (gap < 2.6) & ((along > .7) | (gap < .7))):
        same[k] = min(linked(int(A[i[k]]), int(A[j[k]])), linked(int(A[i[k]]), int(B[j[k]])), linked(int(B[i[k]]), int(A[j[k]])), linked(int(B[i[k]]), int(B[j[k]]))) < 60
    u, v, i, j, gap = u[same], v[same], i[same], j[same], gap[same]
    if not len(u): return np.zeros(len(Y))
    first = Y.copy(); m = len(u); rows = np.tile(np.arange(m), 4)
    C = coo_matrix((np.concatenate([1 - t[u], t[u], t[v] - 1, -t[v]]), (rows, np.concatenate([A[i], B[i], A[j], B[j]]))), (m, len(Y))).tocsr()
    k = np.flatnonzero(L > 0); e = np.arange(len(k)); E = coo_matrix((np.r_[np.ones(len(k)), -np.ones(len(k))], (np.r_[e, e], np.r_[A[k], B[k]])), (len(k), len(Y))).tocsr()
    road = np.zeros(len(Y), bool); road[A[K <= SERVICE]] = road[B[K <= SERVICE]] = True
    # what lies on the surveyed land stays there and the other one comes to it, first of all tracks and paths to the road
    hold = np.where(np.abs(Y - land) < .4, np.where(road, 1.0, .1), .004)
    hold[list(keep)] = 5.0
    M = (8 * C.T @ C + E.T @ diags(4.0 / np.maximum(L[k], 1.0)) @ E + diags(hold)).tocsc()
    Y += spsolve(M, -8 * (C.T @ (C @ Y)))
    print("%d places where streets share asphalt, %d of them more than 0.3 m apart before and %d after" % (m, (gap > .3).sum(), (np.abs(C @ Y) > .3).sum()))
    return Y - first


def ease(Y, A, B, L, ride, before, most=.13):
    """Levelling makes no street steeper than 13 %; trails that were steeper before stay as they are."""
    i = np.flatnonzero(ride); a, b, l = A[i], B[i], L[i]
    most = np.maximum(most, np.abs(before[b] - before[a]) / np.maximum(l, .01))
    n = np.maximum(np.bincount(np.r_[a, b], minlength=len(Y)), 1)
    for _ in range(600):
        d = Y[b] - Y[a]; over = np.sign(d) * np.maximum(np.abs(d) - most * l, 0) * .5
        if np.abs(over).max() < .01: break
        Y += (np.bincount(a, over, len(Y)) - np.bincount(b, over, len(Y))) / n


def rails(Y, P, A, B, L, K, F, land, keep, reach=22.0):
    """Railways run level or in long even slopes, whatever the ground does that they lie on: hollows shorter than about `reach` metres
    are bridged and humps cut. Bridges, crossings with streets and `keep` stay as they are; where nothing was surveyed the slope runs on."""
    mine = np.flatnonzero((K >= RAIL) & (K <= LIGHT_RAIL) & (F & TUNNEL == 0) & (L > 0))
    near = collections.defaultdict(list)
    for i in mine: near[int(A[i])].append((int(B[i]), L[i])); near[int(B[i])].append((int(A[i]), L[i]))
    nodes = np.array(sorted(near)); at = {int(n): x for x, n in enumerate(nodes)}
    fixed = set(np.r_[A[K <= PATH], B[K <= PATH]].tolist()) | set(np.r_[A[K == TRAM], B[K == TRAM]].tolist()) | {n for i in mine if F[i] & BRIDGE for n in (int(A[i]), int(B[i]))} | set(keep)
    rows, w = [], np.zeros(len(nodes))
    for x, n in enumerate(nodes):
        l = near[int(n)]; w[x] = sum(k for _, k in l) / 2 * (1e4 if int(n) in fixed else land[n] > 1)
        for p in range(len(l)):
            for q in range(p):                     # the change of slope from each piece to each one that carries it on
                (a, k), (b, m) = l[p], l[q]
                if (P[a] - P[n]) @ (P[b] - P[n]) < -.8 * k * m: rows.append((at[a], x, at[b], 1 / k, 1 / m, max((k + m) / 2, 1.0)))
    a, x, b, k, m, long = (np.array(c) for c in zip(*rows)); e = np.arange(len(rows))
    C = coo_matrix((np.r_[k, m, -k - m], (np.r_[e, e, e], np.r_[a, b, x])), (len(e), len(nodes))).tocsr()
    portal = [at[n] for i in np.flatnonzero((K >= RAIL) & (F & TUNNEL > 0)) for n in (int(A[i]), int(B[i])) if n in at and land[n] > 1]
    first = Y[nodes]; first[portal] = land[nodes[portal]]                 # tunnels are not drawn, so the track does not dive towards them
    M = (reach ** 4 * C.T @ diags(1 / long) @ C + diags(w + 1e-3)).tocsc()
    Y[nodes] = spsolve(M, (w + 1e-3) * np.where((w > 0) | (first > 1), first, np.median(first)))
    lost = land[nodes] <= 1; Y[nodes[lost]] = np.clip(Y[nodes[lost]], 15, 200)
    return Y[nodes] - first
