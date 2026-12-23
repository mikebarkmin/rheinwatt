"""True colours from the aeroplane's pictures. White plaster is overexposed on the sunny side and blue-grey in the shade,
so every wall is compared with the palest walls near it that look the same way (most plaster here is close to white).
What is left is taken out with the houses somebody described from the street (tools/facades.txt): one map for the sunny
sides, one for the others."""
import collections
import numpy as np


def prepare(D, mids):
    """Adds side["rel"], side["rel_ground"], ..: colours relative to white plaster in the same light."""
    cells = collections.defaultdict(list)
    for i, e in D.items():
        if i not in mids: continue
        for s in e["sides"]:
            s["sunny"] = 75 < s["bearing"] < 260 and s["bright"] > 200
            if s["wall"] and s["smear"] < 0.3 and s["size"] > 25: cells[int(mids[i][0] // 120), int(mids[i][1] // 120), int(s["bearing"] // 45)].append(s["wall"])
    white = {}

    def light(x, z, b):
        if (x, z, b) not in white:
            for r in (1, 2, 4, 8):
                near = [w for i in range(-r, r + 1) for j in range(-r, r + 1) for w in cells.get((x + i, z + j, b), ())]
                if len(near) >= 25: break
            if len(near) < 8: white[x, z, b] = None
            else:
                a = np.array(near); a = a[a.mean(1).argsort()]
                white[x, z, b] = a[int(len(a) * 0.72):int(len(a) * 0.95) + 1].mean(0)
        return white[x, z, b]
    for i, e in D.items():
        if i not in mids: continue
        for s in e["sides"]:
            w = light(int(mids[i][0] // 120), int(mids[i][1] // 120), int(s["bearing"] // 45))
            for k in ("wall", "ground", "band", "trim"): s["rel_" + k] = (np.array(s[k]) / w).tolist() if w is not None and s.get(k) else None


def trust(s, main):
    if not s["rel_wall"] or s["smear"] > 0.3 or s["green"] > 0.5: return 0.0
    return (2.5 if main else 1.0) * (1.25 if s["sunny"] else 1.0) * min(s["size"], 150) ** 0.4 * (1, 0.5, 0.2)[s["hidden"]] * (1 - s["green"]) * (0.4 + max(s["facing"], 0))


def terms(c):
    m = float(np.mean(c))
    return np.array([*c, 1.0, m * m])


class Colours:
    def __init__(self, D, truth):
        self.maps = {}
        for sunny in (True, False):
            X, Y = [], []
            for i, t in truth.items():
                for k, s in enumerate(D[i]["sides"] if i in D else ()):
                    if s["sunny"] == sunny and s["facing"] > 0.6 and trust(s, True) > 3: X.append(terms(s["rel_wall"])); Y.append(t)
            X, Y = np.array(X), np.array(Y)
            first = np.zeros((5, 3)); first[:3] = np.eye(3) * 0.95
            w = np.ones(len(X))
            for _ in range(10):                       # some pictures show scaffolds or trees: those weigh less
                A = X * w[:, None]
                m = np.linalg.solve(A.T @ X + 1.0 * np.eye(5), A.T @ Y + 1.0 * first)
                w = 1 / (1 + (np.linalg.norm(X @ m - Y, axis=1) / 0.12) ** 2)
            self.maps[sunny] = m
            self.used = getattr(self, "used", 0) + len(X)

    def true(self, rel, sunny):
        return np.clip(terms(rel) @ self.maps[sunny], 0.08, 0.97)

    def wall(self, e):
        """(colour, trust, side) of a house, or None."""
        got = [(trust(s, k == 0), s) for k, s in enumerate(e["sides"])]
        t, s = max(got, key=lambda x: x[0])
        return (self.true(s["rel_wall"], s["sunny"]), t, s) if t > 1.2 else None


def is_brick(rel, sunny, limit=0.5):
    """rel: against white plaster. In the shade what is less than half as bright as plaster is brick
    (18 of 20 described houses); in the sun it has to be red as well.
    limit: higher where brick is common."""
    m = float(np.mean(rel))
    if not sunny: return m < limit and rel[0] - rel[2] < 0.17 or m < 0.62 and rel[0] - rel[2] > 0.09 and rel[0] - rel[1] > 0.05
    return m < 0.70 and rel[0] - rel[2] > 0.10 and rel[0] - rel[1] > 0.05


def brick(rel):
    """Bricks as a painter would have them, as bright and as red as this wall is among others."""
    v = float(np.clip(np.mean(rel), 0.34, 0.66)) ** 0.8
    warm = float(np.clip((rel[1] - rel[2]) * 2, 0, 0.12))                    # towards ochre
    return np.array([v * 1.06, v * (0.62 + warm), v * 0.52])
