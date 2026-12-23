"""Room for the streets between the surveyed houses, which the map does not know exactly: used by build_streets.py.

houses(folder)   outlines, underside and height of the houses of the pack that reach down to a street
shift(...)       moves the middle of streets up to 2 m away from walls; passages through a house stay
free(...)        what is left on the right and on the left of every piece
split(...)       cuts a street where it has to be narrower than the rest"""
import collections, glob, math, struct
import numpy as np
import shapely
import zstandard

OPEN = {510091610, 510091611}                    # roofs on posts, see CANOPIES in houses.gd
WALLS = {510091700, 510091750}
FAR, MOST, STEP, RAMP = 7.0, 2.0, 4.0, 10.0        # metres looked to either side; that a street may move; between points beside a house; around the end of a bridge


def houses(folder):
    shapes, low, tall, unzip = [], [], [], zstandard.ZstdDecompressor()
    for path in sorted(glob.glob(folder + "/*_*.city")):
        b = open(path, "rb").read(); b = unzip.decompress(b[20 + struct.unpack("<I", b[4:8])[0]:])
        n, w, ring, _, _ = struct.unpack("<5I", b[:20]); at = 20 + n * 8 + n * 8
        size = np.frombuffer(b, "<f4", n * 2, at).reshape(-1, 2); at += n * 8
        code = np.frombuffer(b, "<u4", n, at); at += n * 8
        r0 = np.frombuffer(b, "<u4", n + 1, at); at += (n + 1) * 12 + (w + 1) * 4 + w; at += -w % 4
        points = np.frombuffer(b, "<f4", ring * 2, at).reshape(-1, 2).astype(float)
        for i in range(n):
            if int(code[i]) in OPEN or int(code[i]) in WALLS or size[i, 1] < 1.0 or r0[i + 1] - r0[i] < 3: continue
            shapes.append(shapely.Polygon(points[r0[i]:r0[i + 1]])); low.append(size[i, 0]); tall.append(size[i, 1])
    shapes = np.array(shapes, object); bad = ~shapely.is_valid(shapes); shapes[bad] = shapely.make_valid(shapes[bad])
    return shapely.STRtree(shapes), np.array(low, float), np.array(tall, float)


def free(P, Q, homes, y):
    """Metres from the middle of every piece P-Q to the nearest wall on the right and on the left, at most FAR. A house that
    reaches a little over the middle counts as less than 0, one that the street really passes through does not count."""
    tree, low, tall = homes; out = np.full((len(P), 2), FAR)
    d = Q - P; long = np.maximum(np.hypot(*d.T), .01); u = d / long[:, None]; v = np.stack([-u[:, 1], u[:, 0]], 1)
    box = shapely.polygons(np.stack([P - v * FAR, Q - v * FAR, Q + v * FAR, P + v * FAR], 1))
    i, k = tree.query(box, "intersects"); near = (low[k] < y[i] + 2.3) & (low[k] + tall[k] > y[i] + .5); i, k = i[near], k[near]
    part = shapely.intersection(box[i], tree.geometries[k]); keep = shapely.area(part) > .02; i, part = i[keep], part[keep]
    at, which = shapely.get_coordinates(part, return_index=True); o = ((at - P[i[which]]) * v[i[which]]).sum(1)
    least, most = np.full(len(part), 99.0), np.full(len(part), -99.0); np.minimum.at(least, which, o); np.maximum.at(most, which, o)
    through = np.minimum(most, -least) > 2.0; right = most > -least
    a = right & ~through; np.minimum.at(out[:, 0], i[a], least[a])
    a = ~right & ~through; np.minimum.at(out[:, 1], i[a], -most[a])
    return out


def shift(ways, xz, homes, ground, wide):
    """ways: {id: [tags, kind, nodes]}, changed in place like xz; wide(tags, kind): metres the street takes, 0: leave it alone."""
    fixed, todo = set(), []
    for key, (t, k, ns) in ways.items():
        w = wide(t, k)
        if w: todo.append((key, w))
        elif t.get("railway") or t.get("bridge", "no") != "no" or t.get("tunnel", "no") != "no" or t.get("covered") == "yes": fixed.update(ns)
    P = np.array(xz); ends = [n for t, k, ns in ways.values() if t.get("bridge", "no") != "no" for n in (ns[0], ns[-1])]
    if ends: fixed.update(shapely.STRtree(shapely.points(P)).query(shapely.points(P[ends]), "dwithin", distance=RAMP)[1].tolist())      # ramps keep their length
    segs = [(a, b, w, key) for key, w in todo for a, b in zip(ways[key][2], ways[key][2][1:]) if a != b]
    a, b, w = (np.array([s[i] for s in segs]) for i in range(3)); y = ground.at((P[a] + P[b]) / 2)
    tight = free(P[a], P[b], homes, y).min(1) < w / 2 + .3
    cut = {}                                       # points beside the houses, so that a street gives way only there
    for p, q in {(min(s[0], s[1]), max(s[0], s[1])) for s, x in zip(segs, tight) if x}:
        n = math.ceil(math.dist(xz[p], xz[q]) / STEP); mid = []
        for j in range(1, n): mid.append(len(xz)); xz.append(tuple(c + (e - c) * j / n for c, e in zip(xz[p], xz[q])))
        cut[p, q] = mid
    for key, way in ways.items():
        ns = way[2]; fine = ns[:1]
        for p, q in zip(ns, ns[1:]): fine += cut.get((p, q)) or cut.get((q, p), [])[::-1]; fine.append(q)
        way[2] = fine
    P = np.array(xz); start = P.copy(); segs = [(p, q, w) for key, w in todo for p, q in zip(ways[key][2], ways[key][2][1:]) if p != q]
    a, b, w = (np.array([s[i] for s in segs]) for i in range(3))
    hold = np.zeros(len(P), bool); hold[list(fixed)] = True
    reach = np.zeros(len(P), bool)                 # only what lies near a tight place is looked at again
    x = free(P[a], P[b], homes, ground.at((P[a] + P[b]) / 2)).min(1) < w / 2 + .3; reach[a[x]] = reach[b[x]] = True
    for _ in range(3): x = reach[a] | reach[b]; reach[a[x]] = reach[b[x]] = True
    x = reach[a] | reach[b]; a, b, w = a[x], b[x], w[x]; y = ground.at((P[a] + P[b]) / 2)
    move = np.zeros_like(P)
    for turn in range(16):
        A, B = start[a] + move[a], start[b] + move[b]; r, l = free(A, B, homes, y).T
        d = B - A; u = d / np.maximum(np.hypot(*d.T), .01)[:, None]; v = np.stack([-u[:, 1], u[:, 0]], 1)
        need = w / 2 + .25; s = np.where(r < l, -np.clip(np.minimum(need - r, (l - r) / 2), 0, 1.0), np.clip(np.minimum(need - l, (r - l) / 2), 0, 1.0))
        add, count = np.zeros_like(P), np.zeros(len(P))
        for n in (a, b): np.add.at(add, n, v * s[:, None]); np.add.at(count, n, np.abs(s) > .02)
        move += add / np.maximum(count, 1)[:, None]
        around, n_ = np.zeros_like(P), np.zeros(len(P)); np.add.at(around, a, move[b]); np.add.at(around, b, move[a]); np.add.at(n_, a, 1); np.add.at(n_, b, 1)
        soft = n_ > 1; move[soft] = .5 * move[soft] + .5 * around[soft] / n_[soft, None]      # no kinks
        far = np.hypot(*move.T); move *= np.minimum(1, MOST / np.maximum(far, .01))[:, None]; move[hold] = 0
    for n in np.flatnonzero(np.hypot(*move.T) > .02): xz[n] = tuple((start[n] + move[n]).tolist())
    print(int(tight.sum()), "pieces of street too close to a house;", int((np.hypot(*move.T) > .1).sum()), "points moved, by", round(float(np.hypot(*move.T).max()), 2), "m at most", flush=True)


def split(ways, P, homes, ground, wide):
    """[(tags, kind, nodes)] with streets cut at tight places; the pieces there have the tag "room": free metres right and left,
    and all pieces "whole": the nodes of the street before, whose cross-section they share."""
    segs = [(i, j, a, b) for i, (t, k, ns) in enumerate(ways) if wide(t, k) for j, (a, b) in enumerate(zip(ns, ns[1:])) if a != b]
    a, b = np.array([s[2] for s in segs]), np.array([s[3] for s in segs]); room = free(P[a], P[b], homes, ground.at((P[a] + P[b]) / 2))
    tight = collections.defaultdict(dict)
    for (i, j, _, _), r in zip(segs, room):
        if r.min() < wide(*ways[i][:2]) / 2 + .1: tight[i][j] = r
    out = []; cuts = 0
    for i, (t, k, ns) in enumerate(ways):
        if i not in tight: out.append((t, k, ns)); continue
        runs = []                                  # tight pieces less than 12 m apart belong together
        for j in sorted(tight[i]):
            if runs and sum(math.dist(P[ns[m]], P[ns[m + 1]]) for m in range(runs[-1][1] + 1, j)) < 12: runs[-1][1] = j
            else: runs.append([j, j])
        at = 0
        for f, l in runs:
            if f > at: out.append(({**t, "whole": ns}, k, ns[at:f + 1]))
            r = np.min([tight[i][j] for j in range(f, l + 1) if j in tight[i]], 0); out.append(({**t, "room": (float(r[0]), float(r[1])), "whole": ns}, k, ns[f:l + 2])); at = l + 1; cuts += 1
        if at < len(ns) - 1: out.append(({**t, "whole": ns}, k, ns[at:]))
    print(cuts, "narrow places", flush=True)
    return out


def squeeze(cs, room, small):
    """A cross-section (decimetres) that fits between the houses."""
    cs = list(cs); half = max(min(room) - .1, .7 if small else 1.3); cs[0] = min(cs[0], round(half * 20))
    for free_, park, walk in ((room[0], 5, 7), (room[1], 6, 8)):
        left = free_ * 10 - cs[0] / 2
        if cs[park] and cs[park] > left: cs[park] = 0
        cs[walk] = max(0, min(cs[walk], round(left - cs[park])))
        if cs[walk] < 4: cs[walk] = 0
    if cs[0] < 45: cs[1] = cs[2] = 0; cs[9] = 0
    return cs
