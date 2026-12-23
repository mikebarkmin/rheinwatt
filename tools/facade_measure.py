"""Reads the numbers of a street front off its straight picture (see facade_photos.py): storeys, axes of windows, the
size of the windows, how the ground floor differs, colours, brick or plaster. Every number comes with how sure it is;
nothing is invented here, tools/build_facades.py fills the gaps.

  python tools/facade_measure.py reference/city3d       writes reference/city3d/measured.json; needs numpy, scipy, pillow

Storeys come from the table of the model where they fit the height of the wall: by hand it was right nearly wherever
the picture disagreed. Everything else is seen in the picture."""
import io, json, math, os, pickle, re, sys
os.environ.setdefault("OPENBLAS_NUM_THREADS", "1")
import numpy as np
from PIL import Image
from scipy import ndimage as nd, signal

PX = 0.1                                   # metres


def body(pic, foot):
    """The part of the picture that is wall between ground and eaves: rows y0..y1 and the mask of what is painted."""
    m = pic.max(2) > 0
    m = nd.binary_closing(m, np.ones((3, 3))) | m
    end = len(pic) - max(0, int(-foot / PX))
    low = m[max(0, end - 45):max(1, end - 12)].any(0).sum()                         # as wide as it is near the ground
    rows = nd.uniform_filter1d(m.sum(1).astype(float), 3)
    y = max(0, end - 20)
    while y > 0 and rows[y - 1] > low * 0.62: y -= 1                                # dormers and gables end here
    return y, end, m


def smeared(pic, m):
    """Walls no aeroplane saw are filled with slanted streaks. 0 no .. 1 yes"""
    g = nd.gaussian_filter(pic.astype(np.float32).mean(2), 1.0)
    gx, gy = nd.sobel(g, 1), nd.sobel(g, 0)
    in_ = nd.binary_erosion(m, iterations=4)
    if in_.sum() < 100: return 0.0
    gx, gy = gx[in_], gy[in_]
    xx, yy, xy = (gx * gx).sum(), (gy * gy).sum(), (gx * gy).sum()
    return float(2 * abs(xy) / max(xx + yy, 1e-6))


def windows(pic, m):
    """How much a point stands out from the wall around it (0..1), dark positive as well as bright."""
    a = pic.astype(np.float32)
    lum = a @ np.array([0.35, 0.5, 0.15], np.float32)
    small = lum[::3, ::3].copy()
    ms = m[::3, ::3]
    if ms.sum() < 30: return None
    fill = np.median(small[ms])
    small[~ms] = fill
    wall = nd.percentile_filter(small, 60, size=(13, 13), mode="nearest")          # 3.9 m around
    wall = nd.uniform_filter(wall, 5)
    wall = np.kron(wall, np.ones((3, 3), np.float32))
    wall = np.pad(wall, ((0, max(0, len(lum) - len(wall))), (0, max(0, lum.shape[1] - wall.shape[1]))), mode="edge")[:len(lum), :lum.shape[1]]
    d = (lum - wall) / np.maximum(wall, 25)
    d[~m] = 0
    return d, lum, wall


def runs(on):
    e = np.flatnonzero(np.diff(np.r_[0, on.astype(int), 0]))
    return list(zip(e[::2], e[1::2]))


def grid(d, m, table):
    """Finds the rows and columns. d as from windows(), only the wall. Returns a dict or None."""
    H, W = d.shape
    tall = H * PX
    dark = d < -0.22
    best = None
    for on, kind in ((dark, "dark"), (np.abs(d) > 0.2, "any")):
        on = nd.binary_opening(nd.binary_closing(on & m, np.ones((3, 3))), np.ones((4, 4)))
        lab, n = nd.label(on)
        if n == 0: continue
        keep = np.zeros(n + 1, bool)
        box = nd.find_objects(lab)
        area = nd.sum(on, lab, np.arange(n + 1))
        for k, (sy, sx) in enumerate(box, 1):
            h, w = (sy.stop - sy.start) * PX, (sx.stop - sx.start) * PX
            full = area[k] * PX * PX / (h * w)
            if 0.5 <= h <= 3.3 and 0.4 <= w <= 6.0 and full > 0.5 and h / w < 5: keep[k] = True
        if not keep.any(): continue
        b = keep[lab]
        r = nd.gaussian_filter1d(b.sum(1).astype(float), 2.0)
        r = r / max(r.max(), 1e-6)
        # storeys: the comb of rows that catches the windows and leaves the stripes between them free
        r = r[::-1]                                                    # from the ground up
        sum_ = np.r_[0, np.cumsum(r)]

        def mean(lo, hi):                                              # of r between these heights
            lo, hi = np.clip(np.round(np.array([lo, hi]) / PX), 0, H).astype(int)
            return (sum_[hi] - sum_[lo]) / np.maximum(hi - lo, 1), np.maximum(hi - lo, 0)
        for s in np.arange(2.45, 4.75, 0.1):
            if table > 0 and not table * s - 2.2 < tall < table * s + 3.6: continue
            for p0 in np.arange(0.9, 2.9, 0.2):                        # middle of the lowest windows
                mids = p0 + s * np.arange(int(np.ceil((tall - p0 - 0.6) / s)))
                mids = mids[mids < tall - 0.55]
                if not len(mids) or table > 0 and len(mids) != table: continue
                rows, _ = mean(mids - 0.45, mids + 0.45)
                gap, much = mean(np.r_[max(p0 - s / 2 - 0.35, 0.6), mids + s / 2 - 0.35], np.r_[max(p0 - s / 2 + 0.35, 0.6), mids + s / 2 + 0.35])
                gap = float((gap * much).sum() / max(much.sum(), 1))
                w = np.ones(len(mids)); w[0] = 0.35                    # trees and shops hide the ground floor
                score = (np.minimum(rows, 0.8) * w).sum() / w.sum() - 1.1 * gap - 0.04 * abs(s - 3.1)
                if best is None or score > best["score"]:
                    best = dict(score=float(score), storeys=len(mids), s=float(s), p0=float(p0), kind=kind, b=b, rows=rows)
    return best


def columns(g, d, m, tall):
    """Axes of windows in the upper storeys: their middles and widths in metres."""
    H = len(d)
    e = np.abs(d)
    prof = []
    for j in range(1, g["storeys"]) if g["storeys"] > 1 else (0,):
        mid = H - (g["p0"] + g["s"] * j) / PX
        lo, hi = int(max(0, mid - 8)), int(max(1, mid + 8))
        if hi - lo < 4 or m[lo:hi].mean() < 0.4: continue
        x = nd.uniform_filter1d(e[lo:hi].mean(0), 3)
        prof.append(np.minimum(x / max(np.percentile(x, 93), 0.12), 1.2))
    if not prof: return None
    p = np.array(prof)

    def peaks(x):
        c = nd.gaussian_filter1d(np.pad(x, 8), 4)
        lo = np.percentile(c, 10)
        r = np.percentile(c, 95) - lo
        return signal.find_peaks(c, prominence=0.18 * r, distance=12, height=lo + 0.25 * r)[0] - 8
    c = np.median(p, 0) if len(p) > 2 else p.mean(0)
    k = peaks(c)
    if not len(k): return None
    fine = nd.gaussian_filter1d(c, 0.8)
    floor = np.percentile(fine, 15)
    axes = []
    for i, x in enumerate(k):                                                        # as wide as it stands out by half
        x = int(np.clip(x, 0, len(c) - 1))
        lo = (k[i - 1] + x) // 2 if i else 0
        hi = (k[i + 1] + x) // 2 if i + 1 < len(k) else len(c)
        part = fine[max(lo, 0):hi]
        axes.append((x * PX, float((part > (floor + part.max()) / 2).sum() * PX)))
    agree = float(np.mean([abs(len(peaks(x)) - len(k)) <= max(1, len(k) // 5) for x in p]))
    return dict(n=len(k), axes=axes, agree=agree, contrast=float(np.percentile(fine, 95) - floor))


def above(m):
    """What stands above the eaves: [middle, width, height, width at the top as a share, does it touch the wall?]"""
    if len(m) < 8: return []
    lab, n = nd.label(m)
    out = []
    for k, (sy, sx) in enumerate(nd.find_objects(lab), 1):
        w, h = (sx.stop - sx.start) * PX, (sy.stop - sy.start) * PX
        if w < 0.8 or h < 0.8 or w > 40: continue
        on = lab[sy, sx] == k
        up = on[max(1, len(on) // 10)].sum() * PX
        out.append([round((sx.start + sx.stop) / 2 * PX, 1), round(w, 1), round(h, 1), round(float(up / w), 2), bool(sy.stop >= len(m) - 2)])
    return out


def tone(px, sunny=True):
    """The usual colour of these pixels. On the sunny side of the brighter half, for shadows of trees do not count."""
    if len(px) < 60: return None
    lum = px.mean(1)
    lo, hi = np.percentile(lum, [50, 88] if sunny else [25, 75])
    return np.median(px[(lum >= lo) & (lum <= hi)], 0).round(1).tolist()


def measure(pic, foot, table=0, sunny=True):
    """pic, metres of its lower edge above the ground, storeys by the table. None if there is nothing to see."""
    y0, y1, m = body(pic, foot)
    upper = above(m[:y0])
    pic, m = pic[y0:y1], m[y0:y1]
    if len(pic) < 22 or pic.shape[1] < 25 or m.mean() < 0.4: return None
    d, lum, wall = windows(pic, m) or (None, None, None)
    if d is None: return None
    tall, wide = len(pic) * PX, pic.shape[1] * PX
    fits = table if table > 0 and 2.3 < tall / table < 5.2 else 0
    g = grid(d, m, fits)
    out = dict(tall=tall, wide=wide, smear=smeared(pic, m), cover=float(m.mean()), upper=upper)
    a = pic.astype(float)
    r_, g_, b_ = a[..., 0], a[..., 1], a[..., 2]
    green = (g_ > r_ * 1.03) & (g_ > b_ * 1.10)
    out["green"] = float((green & m).sum() / m.sum())
    calm = nd.binary_erosion(m, iterations=2) & (np.abs(d) < 0.12) & ~green
    s = g["s"] if g else 3.0
    floor1 = max(5, len(pic) - int(s / PX))                                          # above it: the upper storeys
    top = int(2.0 / PX) if tall > 7 else 0
    up, down = np.zeros_like(m), np.zeros_like(m)
    up[top:floor1] = True
    down[max(floor1 + 4, len(pic) - 26):len(pic) - 6] = True
    out["wall"] = tone(a[calm & up], sunny) or tone(a[calm], sunny)
    out["ground"] = tone(a[calm & down], sunny)
    out["glazed"] = float((d < -0.25)[down & m].mean()) if (down & m).any() else 0.0
    out["glazed_up"] = float((d < -0.25)[up & m].mean()) if (up & m).any() else 0.0
    if tall > 7:
        band = np.zeros_like(m); band[3:18] = True
        out["band"] = tone(a[calm & band], sunny)
    out["trim"] = tone(a[m & (d > 0.18) & up])
    px = a[m & ~green]
    out["bright"] = float(np.percentile(px.mean(1), 96)) if len(px) else 0.0
    if g:
        c = columns(g, d, m, tall)
        rows = g["rows"]
        # the height of the windows: how much of a storey stands out in the middle of the axes
        high = None
        if c:
            e = np.maximum(-d, 0)
            spans = []
            for j in range(1 if g["storeys"] > 1 else 0, g["storeys"]):
                mid = len(pic) - (g["p0"] + g["s"] * j) / PX
                lo, hi = int(max(0, mid - s / PX / 2)), int(min(len(pic), mid + s / PX / 2))
                for x, w in c["axes"]:
                    p = np.abs(d[lo:hi, int(max(0, (x - w * 0.3) / PX)):int((x + w * 0.3) / PX) + 1]).mean(1)
                    if len(p) > 8 and p.max() > 0.2:
                        q = [k for k in runs(nd.gaussian_filter1d(p, 1) > p.max() * 0.45)]
                        spans.append(max((k[1] - k[0]) for k in q) * PX if q else 0)
            if spans: high = float(np.median(spans))
        out.update(score=g["score"], storeys=g["storeys"], s=g["s"], table=table, fits=fits, high=high,
                   columns=c and c["n"], axes=c and [(round(x, 2), round(w, 2)) for x, w in c["axes"]], agree=c and c["agree"], contrast=c and c["contrast"])
    return out


HOUSES = FIND = FRONT = BOXES = None


def look_at(name):
    import facade_photos as fp
    folder, tile = os.path.split(name)
    out = {}
    for h in fp.houses(name, BOXES[tile]):
        near = FIND.near(h["mid"], 3)
        if not near: continue
        g = near[0][1]
        if g["area"] < 30 or g["eave"] < 2.4: continue
        o = FRONT.towards(g["mid"], re.sub(r"\s*\d.*$", "", h["address"].split(",")[0]))
        rows = []
        for v in sorted(fp.views(h), key=lambda v: -v["size"])[:7]:
            d = np.array([-v["out"][1], v["out"][0]])
            hidden = sum(any(x["id"] != g["id"] and x["area"] > 15 and x["eave"] > 0.45 * v["top"] for _, x in FIND.near(v["at"] + v["out"] * 1.5 + d * v["wide"] * t, 0)) for t in (-0.35, 0, 0.35))
            if hidden == 3: continue
            bearing = math.degrees(math.atan2(v["out"][0], -v["out"][1])) % 360
            r = measure(v["pic"], v["foot"], max(h["storeys"], 0), 75 < bearing < 260)
            if r is None: continue
            facing = float(v["out"] @ o) if o is not None else 0.5
            good = min(max(r.get("score", 0.0), 0.0), 0.8) * (0.3 if r["smear"] > 0.3 else 1.0)
            r.update(hidden=hidden, facing=round(facing, 2), size=round(v["size"], 1), bearing=round(bearing), at=v["at"].round(1).tolist(), foot=round(v["foot"], 2),
                     rank=float((max(facing, 0) + 0.04) * min(v["size"], 160) ** 0.5 * (1, 0.4, 0.1)[hidden] * (0.25 + good)))
            z = io.BytesIO()
            Image.fromarray(v["pic"]).save(z, "PNG")
            r["pic"] = z.getvalue()
            rows.append(r)
        if not rows: continue
        rows.sort(key=lambda r: -r["rank"])
        for r in rows[1:]: r.pop("pic")
        e = dict(address=h["address"], table=h["storeys"], size=sum(r["size"] for r in rows), sides=rows, roof=fp.roof(h))
        if g["id"] not in out or out[g["id"]]["size"] < e["size"]: out[g["id"]] = e
    return out


def main(folder, pictures=None):
    global HOUSES, FIND, FRONT, BOXES
    from multiprocessing import get_context
    import build_facades as bf
    HOUSES = bf.houses()
    FIND = bf.Find(HOUSES)
    FRONT = bf.Streets()
    BOXES = json.load(open(folder + "/index.json"))
    all = {}
    with get_context("fork").Pool(8) as p:
        for r in p.imap_unordered(look_at, [folder + "/" + n for n in BOXES if os.path.exists(folder + "/" + n)]):
            for i, e in r.items():
                if i not in all or all[i]["size"] < e["size"]: all[i] = e
    if pictures: pickle.dump({i: (e["sides"][0]["pic"], e["sides"][0]["foot"]) for i, e in all.items()}, open(pictures, "wb"))
    for e in all.values():
        e["sides"][0].pop("pic")
        r = e.pop("roof")
        flat, steep = r[r[:, 1] > 0.97], r[r[:, 1] <= 0.94]
        e["tiles"] = np.median(np.repeat(steep, np.clip(steep[:, 0].astype(int), 1, 40), axis=0)[:, 2:], 0).tolist() if len(steep) else None
    json.dump(all, open(folder + "/measured.json", "w"), default=float)
    print(len(all), "houses measured")


if __name__ == "__main__": main(sys.argv[1], *sys.argv[2:3])
