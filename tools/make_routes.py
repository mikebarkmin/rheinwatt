#!/usr/bin/env python3
"""Generates the built-in, fictional sample routes into routes/."""
import math
import pathlib

OUT = pathlib.Path(__file__).parent.parent / "routes"


def write(slug, name, fn, metres, lat=46.5, lon=9.5):
    """fn(distance) -> (heading in degrees, gradient)"""
    x = y = 0.0
    ele = 420.0
    rows = []
    for d in range(0, metres + 1, 8):
        la = lat + math.degrees(y / 6371000)
        lo = lon + math.degrees(x / (6371000 * math.cos(math.radians(lat))))
        rows.append(f'<trkpt lat="{la:.7f}" lon="{lo:.7f}"><ele>{ele:.2f}</ele></trkpt>')
        heading, grade = fn(d)
        x += 8 * math.sin(math.radians(heading))
        y += 8 * math.cos(math.radians(heading))
        ele += 8 * grade
    (OUT / f"{slug}.gpx").write_text(
        '<?xml version="1.0" encoding="UTF-8"?>\n'
        '<gpx version="1.1" creator="Rheinwatt" xmlns="http://www.topografix.com/GPX/1/1">\n'
        f"<trk><name>{name}</name><trkseg>\n" + "\n".join(rows) + "\n</trkseg></trk></gpx>\n")


def steps(d, table):
    """Piecewise-constant gradient: [(until, gradient), ...]"""
    return next((g for until, g in table if d < until), table[-1][1])


def ease(t):
    t = min(max(t, 0), 1)
    return t * t * (3 - 2 * t)


def hills(d):
    return 25 * math.sin(d / 210) + 40 * math.sin(d / 730), steps(d, [
        (400, 0.0), (1000, 0.045), (1300, -0.02), (2000, 0.075), (2300, 0.10),
        (2600, 0.0), (3400, -0.06), (3800, 0.01), (4300, 0.055), (5000, -0.045), (9999, 0.0)])


def meadow(d):   # a closed loop
    return 360 * d / 6000 + 30 * math.sin(2 * math.pi * d / 1500), 0.012 * math.sin(2 * math.pi * d / 2000)


def switchbacks(d):
    leg, turn, lead = 420, 90, 300
    if d < lead:
        return 80, 0.02
    k, r = divmod(d - lead, leg + turn)
    if k >= 9:
        return (-80 if int(k) % 2 else 80) if d < lead + 9 * 510 else -80, 0.03
    a, b = (80, -80) if k % 2 == 0 else (-80, 80)
    return a + (b - a) * ease((r - leg) / turn), 0.08 if r < leg else 0.045


OUT.mkdir(exist_ok=True)
write("rolling_hills", "Rolling Hills", hills, 5400)
write("meadow_loop", "Meadow Loop", meadow, 6000)
write("cloud_pass", "Cloud Pass", switchbacks, 5000)
