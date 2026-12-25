"""Aerial photos of the whole map as a reference for checking the scenery (Geobasis NRW, licence dl-de/zero-2-0).

  python3 tools/aerial.py fetch                          all squares of the map, once; about 600 polite requests
  python3 tools/aerial.py crop LAT LON METRES OUT.jpg [HEADING]
                                                         a square cut from them (needs ImageMagick), HEADING points up

Only a fixed grid over the whole map is ever asked for, never a place somebody has ridden. Photos stay out of the project.
"""
import math, os, subprocess, sys, time, urllib.parse, urllib.request

HERE = os.path.expanduser("~/.cache/cycloride-city/aerial")
R, LAT, LON = 6371000.0, 51.24, 6.75
AREA = (-12720, -13410, 15510, 6960)       # LAND of build_streets.py: x, z in city metres
SIDE, PX = 1000, 2000
K = math.cos(math.radians(LAT))


def degrees(x, z):
    return LAT - math.degrees(z / R), LON + math.degrees(x / R / K)


def metres(lat, lon):
    return math.radians(lon - LON) * R * K, -math.radians(lat - LAT) * R


def path(i, j):
    return f"{HERE}/{i}_{j}.jpg"


def fetch():
    os.makedirs(HERE, exist_ok=True)
    todo = [(i, j) for i in range(math.floor(AREA[0] / SIDE), math.ceil(AREA[2] / SIDE)) for j in range(math.floor(AREA[1] / SIDE), math.ceil(AREA[3] / SIDE)) if not os.path.exists(path(i, j))]
    print(len(todo), "squares to fetch", flush=True)
    failed = 0
    for n, (i, j) in enumerate(todo):
        north, west = degrees(i * SIDE, j * SIDE)
        south, east = degrees((i + 1) * SIDE, (j + 1) * SIDE)
        q = dict(SERVICE="WMS", REQUEST="GetMap", VERSION="1.3.0", LAYERS="nw_dop_rgb", STYLES="", CRS="EPSG:4326", BBOX=f"{south:.7f},{west:.7f},{north:.7f},{east:.7f}", WIDTH=PX, HEIGHT=PX, FORMAT="image/jpeg")
        ask = urllib.request.Request("https://www.wms.nrw.de/geobasis/wms_nw_dop?" + urllib.parse.urlencode(q), headers={"User-Agent": "aerial-reference/1.0"})
        try:
            data = urllib.request.urlopen(ask, timeout=60).read()
            assert data[:2] == b"\xff\xd8", data[:200]
            with open(path(i, j) + ".part", "wb") as f:
                f.write(data)
            os.rename(path(i, j) + ".part", path(i, j))
            failed = 0
        except Exception as e:
            print("failed", i, j, str(e)[:200], flush=True)
            failed += 1
            if failed > 4:
                sys.exit("the service does not answer, stopped")
            time.sleep(15)
        if n % 50 == 0:
            print(n, "of", len(todo), flush=True)
        time.sleep(0.5)
    print("AERIAL DONE", flush=True)


def crop(lat, lon, size, out, heading=0.0):
    x, z = metres(lat, lon)
    reach = size * 0.75
    i0, i1 = math.floor((x - reach) / SIDE), math.floor((x + reach) / SIDE)
    j0, j1 = math.floor((z - reach) / SIDE), math.floor((z + reach) / SIDE)
    cmd = ["magick", "-size", f"{(i1 - i0 + 1) * PX}x{(j1 - j0 + 1) * PX}", "xc:grey", "-colorspace", "sRGB", "-type", "TrueColor"]
    for i in range(i0, i1 + 1):
        for j in range(j0, j1 + 1):
            if os.path.exists(path(i, j)):
                cmd += [path(i, j), "-geometry", f"+{(i - i0) * PX}+{(j - j0) * PX}", "-composite"]
    s = PX / SIDE
    cx, cy = (x - i0 * SIDE) * s, (z - j0 * SIDE) * s
    r, h = reach * s, size * s / 2
    cmd += ["-crop", f"{2 * r:.0f}x{2 * r:.0f}+{cx - r:.0f}+{cy - r:.0f}", "+repage", "-rotate", f"{-heading}", "-gravity", "center", "-crop", f"{2 * h:.0f}x{2 * h:.0f}+0+0", "+repage", "-resize", "900x900", "-quality", "88", out]
    subprocess.run(cmd, check=True)


if __name__ == "__main__":
    if sys.argv[1:] == ["fetch"]:
        fetch()
    elif len(sys.argv) > 5 and sys.argv[1] == "crop":
        crop(*map(float, sys.argv[2:5]), sys.argv[5], float(sys.argv[6]) if len(sys.argv) > 6 else 0.0)
    else:
        sys.exit(__doc__)
