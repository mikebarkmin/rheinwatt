"""Writes the parts of the two small boats of the harbours as Partdown for Claude's 3D Builds.

    python3 art/boats/make.py yacht FOLDER        # or motorboat; FOLDER becomes the project folder of the design

Axes as for the bikes: x = left (port), y = back, z = up, millimetres; z = 0 is the water line. Every part is one colour of the boat.
Export each part as a binary STL and bring them into the game with tools/import_boat.gd, which also holds the colours."""
import math, os, sys

N = 13                      # frames from stern to bow


def num(v): return ("%.1f" % v).rstrip("0").rstrip(".") + " mm" if abs(v) > 0.04 else "0"
def pt(p): return "[" + ", ".join(num(v) for v in p) + "]"
def curve(c): return "[" + ", ".join(pt(p) for p in c) + "]"
def lerp(a, b, t): return a + (b - a) * t
def smooth(t): t = min(max(t, 0), 1); return t * t * (3 - 2 * t)


class Hull:
    """t runs 0 at the stern to 1 at the bow; v is 0 at the water line and 1 at the deck."""
    def __init__(s, long, wide, stern, full, low, rise, lean, flare, bow_flare):
        s.long, s.wide, s.stern, s.full, s.low, s.rise, s.lean, s.flare, s.bow_flare = long, wide, stern, full, low, rise, lean, flare, bow_flare

    def deck(s, t): return s.low + s.rise * smooth((t - 0.25) / 0.75) ** 1.2

    def half(s, t, v=1.0):
        m = 0.42
        f = lerp(s.stern, 1, 1 - ((m - t) / m) ** 2) if t < m else (1 - ((t - m) / (1 - m)) ** s.full) ** 0.86
        k = lerp(s.flare, s.bow_flare, smooth((t - 0.35) / 0.65))
        g = 1 - k * max(1 - v, 0) ** 1.5 if v >= 0 else (1 - k) * (1 - 0.35 * min(-v / 0.4, 1) ** 2)
        return max(s.wide / 2 * f * g, 9)

    def y(s, t, v=1.0): return s.long / 2 - s.long * t + s.lean * t ** 3 * (1 - v)
    def at(s, y): return min(max((s.long / 2 - y) / s.long, 0), 1)

    def p(s, t, v, out=0, side=1):
        return (side * max(s.half(t, v) + out, 4), s.y(t, v) - (out * 1.6 if t > 0.97 else 0), v * s.deck(t))


def sew(name, sections, extra="", hold=""):
    body = "  let sections = [\n    " + ",\n    ".join(curve(c) for c in sections) + "\n  ]\n  %s = sew([sections])\n" % name
    return body + extra


def ring(half):
    """Closed curve from the points of the port side, listed from its first corner; the doubled ones are corners."""
    other = [(-p[0],) + tuple(p[1:]) for p in half[::-1]]
    c = half + other
    return c + [c[0]]


def hull(h):
    out = []
    for i in range(N):
        t = i / (N - 1); d = h.deck(t)
        side = [h.p(t, v) for v in (1, 1, 0.78, 0.5, 0.22, 0.0, -0.3)]
        low = h.p(t, -0.42); side += [(low[0] * 0.72, low[1], low[2]), (low[0] * 0.72, low[1], low[2])]
        o = [(-p[0], p[1], p[2]) for p in side[::-1]]
        out.append(side + o + [(0, h.y(t), d + (45 * h.half(t) / (h.wide / 2) if i < N - 1 else 0)), side[0]])
    return out


def band(h, z0, z1, out, first=0.0):
    """A stripe on both sides; z0 and z1: heights above the water, or as (share of the deck's height, millimetres)."""
    r = []
    for i in range(N):
        t = lerp(first, 1, i / (N - 1)); d = h.deck(t); v = [(z[0] * d + z[1]) / d if isinstance(z, tuple) else z / d for z in (z0, z1)]
        a, b = h.p(t, v[0], out), h.p(t, v[1], out)
        r.append([a, a, b, b, (-b[0], b[1], b[2]), (-b[0], b[1], b[2]), (-a[0], a[1], a[2]), (-a[0], a[1], a[2]), a])
    return r


def stripe(h, z0, z1, out):
    """The same as a thin strip: nothing of it inside the hull."""
    move = lambda z, by: (z[0], z[1] + by) if isinstance(z, tuple) else z + by
    return sew("stripe", band(h, z0, z1, out), "  let inner = %s\n  hollow = cut(sew: [inner])\n" % ("[\n    " + ",\n    ".join(curve(c) for c in band(h, move(z0, -30), move(z1, 30), -25)) + "\n  ]"))


def deck(h, inset, thick, y0, y1, up=8):
    """The planks on the deck, leaving a rim of the hull free."""
    r = []; n = N
    for i in range(n):
        y = lerp(y0, y1, i / (n - 1)); t = h.at(y); w = max(h.half(t) - inset, 12); d = h.deck(t); c = 45 * h.half(t) / (h.wide / 2)
        e = d + c * (1 - (w / h.half(t)) ** 2) + up
        r.append([(w, y, e), (w, y, e), (0, y, d + c + up), (-w, y, e), (-w, y, e), (-w, y, e - thick), (-w, y, e - thick), (w, y, e - thick), (w, y, e - thick), (w, y, e)])
    return r


def lines(paths, d, bend=70):
    """Rails and wires: [points] each."""
    out = ""
    for i, p in enumerate(paths):
        out += "  bar_%d = tube(along: %s, d: %s%s)\n" % (i, curve(p), num(d), ", bend: %s" % num(bend) if bend and len(p) > 2 else "")
    return out


def pair(paths): return paths + [[(-q[0],) + tuple(q[1:]) for q in p] for p in paths]


def box(name, x0, x1, y0, y1, z0, z1, corner=0, twice=False):
    s = "  sketch %s_plan on xy(%s) { outline = rect(%s, %s, center: [%s, %s]%s) }\n  %s = extrude(%s_plan, %s)\n" % (
        name, num(z0), num(x1 - x0), num(y1 - y0), num((x0 + x1) / 2), num((y0 + y1) / 2), ", corner: %s" % num(corner) if corner else "", name, name, num(z1 - z0))
    return s + ("  %s_other = mirror(%s, across: yz)\n" % (name, name) if twice else "")


def well(name, x, y0, y1, z, front=None, corner=60):
    """A cut from above down to z: x is half its width, at the front end `front`."""
    q = [(x, y1), (-x, y1), (-(front or x), y0), (front or x, y0)]
    return "  sketch %s_plan on xy(3000 mm) { outline = polygon(%s, corner: %s) }\n  %s = cut(%s_plan, depth: %s)\n" % (name, curve(q), num(corner), name, name, num(3000 - z))


def part(folder, name, title, tone, material, body):
    text = 'partdown 3\npart "%s" {\n  material "%s\n  color "%s"\n  made by mold\n%s  frame seat = place(origin: [0, 0, 0], z: [0, 0, 1], x: [1, 0, 0])\n}\n' % (title, material, tone, body)
    open(os.path.join(folder, name + ".part.txt"), "w").write(text)
    return name


def assembly(folder, title, names):
    s = 'partdown 3\nassembly "%s" {\n' % title
    for n in names: s += '  use %s = part("%s.part")\n' % (n, n)
    s += "  frame origin = place(origin: [0, 0, 0], z: [0, 0, 1], x: [1, 0, 0])\n"
    for n in names: s += "  joint %s_joint = fixed(origin, %s.seat, same_way: true)\n" % (n, n)
    open(os.path.join(folder, "main.asm.txt"), "w").write(s + "}\n")




G, T, C, A, METAL = [('%s" (density: %d kg/m3)' % x) for x in (("Fiberglass", 1850), ("Teak", 660), ("Canvas", 900), ("Acrylic", 1190), ("Aluminium", 2700))]


def yacht(f):
    h = Hull(8000, 2620, 0.80, 2.15, 830, 270, 1050, 0.13, 0.42)
    parts = []
    add = lambda *a: parts.append(part(f, *a))
    bench, floor = 600, 330
    wells = well("cockpit", 800, 760, 3380, bench, 760) + well("footwell", 330, 700, 3050, floor)
    add("hull", "Hull", "#f2f3f0", G, sew("shell", hull(h), wells))
    add("boot", "Boot stripe", "#2f5b9c", G, stripe(h, 25, 120, 9))
    add("line", "Line under the deck", "#2f5b9c", G, stripe(h, (1, -190), (1, -120), 8))
    add("planks", "Deck planks", "#c9a878", T, sew("planks", deck(h, 85, 60, 3900, -3700), well("cockpit", 960, 690, 3500, 500, 900)))
    # the cabin: low at the front, a step up from the deck at the back
    def cabin(out, ny=9):
        r = []
        for i in range(ny):
            u = i / (ny - 1); y = lerp(-2500, 760, u); d = h.deck(h.at(y))
            w = min(h.half(h.at(y)) * 0.70, 880) * lerp(0.55, 1, smooth(u * 2.6)) + out
            top = d + 45 + (lerp(20, 1335 - d - 45, smooth(u * 1.55) ** 0.8)) + out
            e = lerp(d, top, 0.72)
            half = [(w, y, d - 60), (w, y, d - 60), (w * 0.93, y, e), (w * 0.84, y, lerp(d, top, 0.93))]
            r.append(half + [(0, y, top)] + [(-p[0], p[1], p[2]) for p in half[::-1]] + [half[0]])
        return r
    hatch = box("hatch", -270, 270, -1750, -1290, 1120, 1300, 60) + box("slide", -340, 340, -120, 790, 1250, 1385, 50)
    coaming = ""
    for s, n in ((1, "left"), (-1, "right")):
        q = [(s * 790, 740), (s * 910, 740), (s * 930, 2300), (s * 880, 3480), (s * 770, 3480), (s * 800, 2300)]
        coaming += "  sketch coaming_%s_plan on xy(790 mm) { outline = polygon(%s, corner: 25 mm) }\n  coaming_%s = extrude(coaming_%s_plan, 235 mm)\n" % (n, curve(q), n, n)
    add("cabin", "Cabin", "#f7f7f4", G, sew("roof", cabin(0), hatch + coaming))
    win = []
    for y0, y1, z0, z1 in ((-1560, -860, 1090, 1190), (-740, 60, 1085, 1215), (180, 560, 1085, 1220)):
        win.append("polygon(%s, corner: 30 mm)" % curve([(y0, z0 + (8 if y0 < -1000 else 0)), (y1, z0), (y1, z1), (y0 + 50, z1 - (12 if y0 < -1000 else 6))]))
    add("panes", "Windows", "#2f4d69", A, sew("roof", cabin(9), "  sketch panes_plan on yz {\n" + "".join("    pane_%d = %s\n" % (i, w) for i, w in enumerate(win)) + "  }\n  panes = cut(panes_plan, outside: true)\n"))
    add("skylight", "Skylight and door", "#33506b", A, box("skylight", -215, 215, -1695, -1345, 1200, 1309, 40) + box("door", -270, 270, 740, 772, 640, 1260, 0))
    add("seats", "Cockpit planks", "#b98f60", T, box("bench", 345, 775, 800, 3040, bench - 10, bench + 22, 0, True) + box("aft_bench", -770, 770, 3080, 3350, bench - 10, bench + 22) + box("floor", -315, 315, 790, 3030, floor - 10, floor + 16))
    # mast and boom
    my = -520
    add("mast", "Mast and boom", "#c9ced6", METAL, lines([[(0, my, 1200), (0, my + 90, 10600)]], 125) + lines([[(0, my + 60, 1960), (0, 2560, 2010)]], 95).replace("bar_0", "boom")
        + lines(pair([[(0, my + 50, 6300), (800, my + 150, 6360)]]), 45).replace("bar_", "spreader_") + lines([[(0, -3795, 1140), (0, -3770, 1330)]], 130).replace("bar_0", "furler"))
    cover = []
    for i in range(7):
        u = i / 6; y = lerp(my + 90, 2480, u); w = lerp(118, 62, u); hgt = lerp(430, 190, u ** 0.8); z = lerp(1890, 1945, u) - 10
        half = [(w * 0.45, y, z), (w, y, z + 90), (w * 0.8, y, z + hgt * 0.65), (w * 0.25, y, z + hgt)]
        cover.append(half + [(-p[0], p[1], p[2]) for p in half[::-1]] + [half[0]])
    add("cover", "Sail cover", "#2f5b9c", C, sew("cover", cover))
    hood = []
    for i in range(6):
        u = i / 5; y = lerp(-60, 930, u); up = lerp(60, 520, math.sin(min(u * 1.25, 1) * math.pi / 2)); w = lerp(700, 860, u); z = lerp(1290, 1010, smooth(u * 1.6))
        hood.append([(w * math.cos(a) if abs(math.cos(a)) > 1e-6 else 0, y - 60 * math.sin(a), z + (1335 + up - z) * math.sin(a) ** 0.62) for a in [math.pi * k / 8 for k in range(9)]])
    add("hood", "Spray hood", "#2f5b9c", C, "  let arches = [\n    " + ",\n    ".join(curve(c) for c in hood) + "\n  ]\n  hood = skin(arches, thick: 22 mm)\n")
    g0, g1 = (0, -3765, 1330), (0, my - 5 + 0, 10250)
    at = lambda t: tuple(lerp(a, b, t) for a, b in zip(g0, g1))
    roll = []
    for i in range(8):
        t = i / 7; c = at(lerp(0.012, 0.93, t)); r = lerp(72, 26, t) if t > 0 else 58
        roll.append([(c[0] + r * math.cos(2 * math.pi * k / 8), c[1] + r * math.sin(2 * math.pi * k / 8), c[2]) for k in range(8)]); roll[-1].append(roll[-1][0])
    add("genoa", "Rolled foresail", "#f4f3ec", C, sew("roll", roll))
    rail = lambda y, inset=75: (h.half(h.at(y)) - inset, y, h.deck(h.at(y)) + 10)
    up = lambda p, z=560: (p[0], p[1], p[2] + z)
    st = [-2350, -1100, 150, 1500, 2700]
    a, b, c = rail(-2750), rail(-3250), rail(-3700, 40)
    q, r = rail(3000), rail(3880, 120)
    pul = [[up(a), up(c, 590), (0, -3890, up(c)[2] + 45)], [a, up(a)], [c, up(c, 590)]]
    push = [[up(q), up(r), (0, 3890, r[2] + 560)], [q, up(q)], [r, up(r)], [up(q, 290), up(r, 290), (250, 3890, r[2] + 290)]]
    add("rails", "Rails", "#dfe3e6", METAL, lines(pair(pul + push + [[rail(y), up(rail(y))] for y in st]), 28))
    chain = [up(a)] + [up(rail(y)) for y in st] + [up(q)]
    top = (0, my + 88, 10350); tip = (800, my + 150, 6360)
    wires = [[chain[i], chain[i + 1]] for i in range(len(chain) - 1)] + [[up(chain[i], -280), up(chain[i + 1], -280)] for i in range(len(chain) - 1)]
    wires += [[top, tip], [tip, (1200, my + 190, 900)], [(0, my + 50, 6250), (1180, my - 160, 910)], [(0, my + 88, 10560), (0, 2600, 3000)], [(0, 2600, 3000), (520, 3900, 870)]]
    add("wires", "Rigging", "#6f7883", METAL, lines(pair(wires), 13))
    fend = ""
    for i, y in enumerate((-900, 1500)):
        for s in (1, -1):
            t = h.at(y); x = s * (h.half(t, 0.55) + 120)
            fend += "  sketch fender_%d%s_plan on xy(180 mm) { outline = circle(d: 200 mm, center: [%s, %s]) }\n  fender_%d%s = extrude(fender_%d%s_plan, 520 mm)\n" % (i, "ab"[s < 0], num(x), num(y), i, "ab"[s < 0], i, "ab"[s < 0])
            fend += "  round_%d%s = fillet(edges(fender_%d%s, circular), 85 mm)\n" % (i, "ab"[s < 0], i, "ab"[s < 0])
    add("fenders", "Fenders", "#e9e7dc", C, fend)
    add("helm", "Tiller and winches", "#8a5f3c", T, lines([[(0, 3560, 1010), (0, 2350, 1130)]], 52) + "".join("  sketch winch_%d_plan on xy(1020 mm) { outline = circle(d: 130 mm, center: [%s, 1500 mm]) }\n  winch_%d = extrude(winch_%d_plan, 120 mm)\n" % (i, num(x), i, i) for i, x in enumerate((860, -860))))
    add("rudder", "Rudder", "#f2f3f0", G, box("blade", -25, 25, 3990, 4330, -350, 760, 0) + box("head", -45, 45, 3560, 4250, 760, 1030, 0))
    motor = box("clamp", 420, 560, 4000, 4120, 420, 820, 20) + box("leg", 440, 540, 4100, 4260, -300, 640, 20) + box("cowl", 350, 630, 4060, 4500, 640, 1080, 90)
    add("motor", "Outboard motor", "#2b3340", METAL, motor)
    return "Sailing yacht", parts


def loft(name, *rings):
    """Joins outlines (height, corners, radius) one above the other."""
    out = ""
    for i, (z, q, r) in enumerate(rings): out += "  sketch %s_%d on xy(%s) { outline = polygon(%s, corner: %s) }\n" % (name, i, num(z), curve(q), num(r))
    return out + "  %s = loft([%s])\n" % (name, ", ".join("%s_%d" % (name, i) for i in range(len(rings))))


def both(q): return q + [(-x, y) for x, y in q[::-1]]


def motorboat(f):
    h = Hull(7900, 2900, 0.90, 2.5, 940, 400, 900, 0.10, 0.50)
    parts = []
    add = lambda *a: parts.append(part(f, *a))
    floor = 560
    wells = well("cockpit", 1010, 1250, 3330, floor)
    add("hull", "Hull", "#f2f3f0", G, sew("shell", hull(h), wells))
    add("boot", "Boot stripe", "#2f5b9c", G, stripe(h, 25, 130, 9))
    add("line", "Broad stripe", "#2f5b9c", G, stripe(h, (1, -330), (1, -190), 9))
    add("guard", "Rubbing strake", "#6a707b", C, stripe(h, (1, -75), (1, -15), 28))
    add("planks", "Deck", "#ddd6c4", G, sew("planks", deck(h, 110, 60, 3830, -3600), well("cockpit", 1080, 1000, 3420, 500)))
    side = lambda y, inset: h.half(h.at(y)) - inset
    # the low cabin under the foredeck
    r = []
    for i in range(8):
        u = i / 7; y = lerp(-2850, -500, u); d = h.deck(h.at(y)); w = min(side(y, 330), 960) * lerp(0.62, 1, smooth(u * 2.2))
        top = lerp(d + 40, 1590, smooth(u * 1.15) ** 0.75); e = lerp(d, top, 0.7)
        half = [(w, y, d - 60), (w, y, d - 60), (w * 0.95, y, e), (w * 0.86, y, lerp(d, top, 0.93))]
        r.append(half + [(0, y, top + 25)] + [(-p[0], p[1], p[2]) for p in half[::-1]] + [half[0]])
    low = both([(1040, 1330), (1040, -520), (820, -900)])
    house = loft("wall", (960, both([(1075, 1330), (1075, -560), (850, -960)]), 60), (1590, low, 60))
    coam = "".join("  sketch side_%d_plan on xy(900 mm) { outline = polygon(%s, corner: 25 mm) }\n  side_%d = extrude(side_%d_plan, 330 mm)\n" % (i, curve([(s * 1000, 1300), (s * 1130, 1300), (s * 1130, 2500), (s * 1090, 3450), (s * 980, 3450)]), i, i) for i, s in enumerate((1, -1)))
    add("cabin", "Cabin", "#f7f7f4", G, sew("roof", r, house + coam + box("stern", -1080, 1080, 3330, 3470, 900, 1230, 25)))
    glass_top = both([(860, 1270), (860, -20), (700, -330)])
    inner = lambda q, d: [(x - d * (1 if x > 0 else -1), y + (d if y < 0 else -d * 0.3)) for x, y in q]
    add("panes", "Windows", "#2f4d69", A, loft("glass", (1580, inner(low, 28), 50), (2110, inner(glass_top, 28), 50)))
    posts = [[(1035, 1300, 1590), (850, 1240, 2120)], [(1035, 350, 1590), (850, 430, 2120)], [(1015, -520, 1590), (842, -40, 2120)], [(800, -885, 1590), (690, -315, 2120)]]
    add("posts", "Window posts", "#f7f7f4", G, lines(pair(posts), 85) + lines([[(0, -905, 1590), (0, -335, 2120)]], 60).replace("bar_0", "middle"))
    over = both([(900, 1980), (930, 1300), (930, -60), (760, -420)])
    add("top", "Hard top", "#f7f7f4", G, loft("top", (2095, over, 110), (2165, [(x * 0.99, y * 0.99) for x, y in over], 110), (2215, [(x * 0.86, y * 0.9 + 40) for x, y in over], 110))
        + lines(pair([[(870, 1900, 2110), (1060, 2330, 1200)]]), 60).replace("bar_", "strut_") + box("hatch", -260, 260, 200, 700, 2190, 2245, 40))
    add("mast", "Lamp and aerial", "#dfe3e6", METAL, lines(pair([[(420, 1250, 2170), (330, 1420, 2560)]]) + [[(-345, 1420, 2550), (345, 1420, 2550)]], 55) + lines([[(0, 1420, 2550), (0, 1440, 2950)]], 40).replace("bar_0", "stick")
        + "  sketch radar_plan on xy(2575 mm) { outline = circle(d: 420 mm, center: [0, 1380 mm]) }\n  radar = extrude(radar_plan, 130 mm)\n")
    pad = []
    for i in range(6):
        u = i / 5; y = lerp(-2380, -1180, u); d = h.deck(h.at(y)); uu = (y + 2850) / 2350; top = lerp(d + 40, 1590, smooth(uu * 1.15) ** 0.75) + 14; w = lerp(330, 560, u)
        half = [(w, y, top - 60), (w, y, top - 60), (w * 0.98, y, top + 45), (w * 0.8, y, top + 85)]
        pad.append(half + [(-p[0], p[1], p[2]) for p in half[::-1]] + [half[0]])
    add("pads", "Sun pad", "#e8dfcb", C, sew("pad", pad))
    add("seats", "Seats", "#2f5b9c", C, box("bench", -960, 960, 2830, 3300, 900, 1000, 40) + box("back", -960, 960, 3240, 3360, 960, 1330, 40) + box("pilot", 330, 850, 1500, 1950, 960, 1060, 40, True) + box("pilot_back", 330, 850, 1900, 2000, 1010, 1500, 40, True))
    add("chests", "Seat boxes and floor", "#c3a57a", T, box("bench", -940, 940, 2860, 3320, floor - 5, 910) + box("pilot", 380, 800, 1540, 1920, floor - 5, 965, 0, True) + box("floor", -985, 985, 1340, 3320, floor - 10, floor + 16))
    add("platform", "Bathing platform", "#b98f60", T, "  sketch platform_plan on xy(230 mm) { outline = polygon(%s, corner: 160 mm) }\n  platform = extrude(platform_plan, 90 mm)\n" % curve(both([(1130, 3900), (1050, 4560)])))
    add("door", "Cabin door", "#33506b", A, box("door", -300, 300, 1325, 1352, 640, 2060))
    rail = lambda y, inset=90: (side(y, inset), y, h.deck(h.at(y)) + 10)
    up = lambda p, z=520: (p[0] * 0.98, p[1], p[2] + z)
    a, b, c, d = rail(300), rail(-1100), rail(-2500), rail(-3450)
    bow = [[(a[0], a[1] + 250, a[2]), up(a, 430), up(b)], [up(b), up(c)], [up(c), up(d)], [up(d), (0, -3830, d[2] + 560)], [b, up(b)], [c, up(c)], [d, up(d)], [(0, -3640, d[2] + 20), (0, -3830, d[2] + 560)]]
    ladder = [[(700, 4540, 330), (700, 4600, 850), (1000, 4600, 850), (1000, 4540, 330)]]
    add("rails", "Rails", "#dfe3e6", METAL, lines(pair(bow[:-1]) + bow[-1:], 32) + lines(ladder, 32).replace("bar_0", "ladder"))
    fend = ""
    for i, y in enumerate((-1000, 900, 2700)):
        for s in (1, -1):
            n = "%d%s" % (i, "ab"[s < 0]); x = s * (h.half(h.at(y), 0.55) + 125)
            fend += "  sketch fender_%s_plan on xy(170 mm) { outline = circle(d: 210 mm, center: [%s, %s]) }\n  fender_%s = extrude(fender_%s_plan, 560 mm)\n  round_%s = fillet(edges(fender_%s, circular), 90 mm)\n" % (n, num(x), num(y), n, n, n, n)
    add("fenders", "Fenders", "#e9e7dc", C, fend)
    return "Motor cruiser", parts


if __name__ == "__main__":
    what, folder = sys.argv[1:3]
    os.makedirs(folder, exist_ok=True)
    title, parts = {"yacht": yacht, "motorboat": motorboat}[what](folder)
    assembly(folder, title, parts)
    print(title, len(parts), "parts")
