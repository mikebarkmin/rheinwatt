"""Reads ground heights and measured bridge decks from the city pack (format: tools/build_city.py)."""
import json, struct
import numpy as np
import zstandard


class Terrain:
    def __init__(self, folder):
        self.folder = folder
        info = json.load(open(folder + "/index.json"))
        self.size, self.step = info["tile"], info["step"]
        self.n = round(self.size / self.step)
        self.there = {tuple(map(int, t[:2])) for t in info["tiles"]}
        self.grids = {}
        self.decks = self._decks()

    def _part(self, name, part):
        with open(f"{self.folder}/{name}.city", "rb") as f:
            assert f.read(4) == b"CITY"
            s = struct.unpack("<4I", f.read(16))
            if part: f.seek(s[0], 1)
            return zstandard.ZstdDecompressor().decompress(f.read(s[part * 2]), max_output_size=s[part * 2 + 1])

    def _grid(self, key):
        if key not in self.grids:
            if key not in self.there: self.grids[key] = None
            else:
                raw = np.frombuffer(self._part("%d_%d" % key, 0), np.uint8); w = self.n + 1
                self.grids[key] = (raw[:w * w].astype(float) + 256.0 * raw[w * w:2 * w * w]).reshape(w, w) / 100
        return self.grids[key]

    def at(self, p):
        """Ground height at an (n, 2) array of city metres; 0 outside the pack."""
        p = np.asarray(p, float); out = np.zeros(len(p))
        keys = np.floor(p / self.size).astype(int)
        for key in {tuple(k) for k in keys}:
            g = self._grid(key)
            if g is None: continue
            m = (keys == key).all(1)
            q = (p[m] - np.array(key) * self.size) / self.step
            i = np.clip(q.astype(int), 0, self.n - 1); u, v = (q - i).T; x, y = i.T
            out[m] = (g[y, x] * (1 - u) + g[y, x + 1] * u) * (1 - v) + (g[y + 1, x] * (1 - u) + g[y + 1, x + 1] * u) * v
        return out

    def _decks(self):
        d = self._part("others", 1); n, walls, ring, roof, wall = struct.unpack("<5I", d[:20])
        code = np.frombuffer(d, "<i4", n, 20 + n * 24); roof0 = np.frombuffer(d, "<i4", n + 1, 20 + n * 32 + n * 4 + 4)
        at = 20 + n * 32 + 3 * (n * 4 + 4) + walls * 4 + 4 + (walls + 3) // 4 * 4 + ring * 8
        t = np.frombuffer(d, "<f4", roof * 3, at).reshape(-1, 3).astype(float)
        t = np.concatenate([t[roof0[k]:roof0[k + 1]] for k in range(n) if code[k] // 10000 == 53001]).reshape(-1, 3, 3)   # the rest are masts
        up = np.cross(t[:, 1] - t[:, 0], t[:, 2] - t[:, 0])
        return t[np.abs(up[:, 1]) > 0.5 * np.linalg.norm(up, axis=1)]

    def deck_at(self, p):
        """Heights of all measured decks above one point."""
        t = self.decks
        near = t[((t[:, :, 0].min(1) <= p[0]) & (t[:, :, 0].max(1) >= p[0]) & (t[:, :, 2].min(1) <= p[1]) & (t[:, :, 2].max(1) >= p[1]))]
        out = []
        for a, b, c in near:
            m = np.array([[b[0] - a[0], c[0] - a[0]], [b[2] - a[2], c[2] - a[2]]]); det = np.linalg.det(m)
            if abs(det) < 1e-6: continue
            u, v = np.linalg.solve(m, [p[0] - a[0], p[1] - a[2]])
            if u >= -.01 and v >= -.01 and u + v <= 1.01: out.append(a[1] + u * (b[1] - a[1]) + v * (c[1] - a[1]))
        return sorted(out)
