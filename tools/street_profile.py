"""The cross-section of a street from its OpenStreetMap tags, in decimetres. Used by build_map.py, which stores it
in the tiles as the tag "cs"; build_streets.py and the game read it there.

Typical German widths stand in where the map has none (lanes 2.75 to 3.3 m, parked cars 2 m, pavements 2.2 m).
The tag ends with one more number that says what was not in the map: 1 parking on the right, 2 on the left,
4 the width, 8 / 16 the pavement on the right / left. fit() settles those by the space between the houses."""

FIELDS = ["drive", "lanes", "against", "bike_r", "bike_l", "park_r", "park_l", "walk_r", "walk_l", "centre"]
# drive: width between the kerbs or parking strips, with cycle lanes; lanes, against: marked lanes along the way and
# opposite to it (0: no markings); bike_*, park_*, walk_*: cycle lane (inside drive), parking strip, pavement beside it;
# centre: 1 where a line parts the two directions, + 2 / 4 where posts protect the cycle lane on the right / left.
# r and l as seen along the way.
LANE = {"motorway": 3.6, "trunk": 3.5, "primary": 3.3, "secondary": 3.25, "tertiary": 3.0, "unclassified": 2.9}
PLAIN = {"motorway_link": 4.5, "trunk_link": 4.5, "primary_link": 4.0, "secondary_link": 4.0, "tertiary_link": 3.8, "residential": 5.5, "living_street": 4.5, "service": 3.5,
         "pedestrian": 6.0, "track": 2.8, "cycleway": 2.2, "footway": 1.8, "path": 2.0, "bridleway": 2.0}
SMALL = ("pedestrian", "track", "cycleway", "footway", "path", "bridleway", "steps")
PARK = {"parallel": 2.0, "diagonal": 4.2, "perpendicular": 4.8}


def metres(v):
    try: return float(v.replace("m", "").replace(",", ".").strip())
    except (AttributeError, ValueError): return 0.0


def whole(v): return int(v) if v and v.isdigit() else 0


def profile(t):
    k = t.get("highway", "")
    wide = metres(t.get("width:carriageway")) or metres(t.get("width"))
    if k in SMALL or k not in LANE and k not in PLAIN:
        w = wide if 0.8 <= wide <= 25 else PLAIN.get(k, 2.0)
        if k == "cycleway" and not wide and t.get("oneway") == "yes": w = 1.8
        return [round(w * 10)] + [0] * 10
    one = t.get("oneway") in ("yes", "1", "true", "-1") or t.get("junction") == "roundabout"
    quiet = k in ("residential", "living_street", "service")
    side = {}
    open_ = 0 if 2.2 <= wide <= 30 else 4
    for s, name in (("r", "right"), ("l", "left")):
        # cycle lanes painted on the road; tracks beside it are ways of their own or part of the pavement
        c = t.get("cycleway:" + name) or t.get("cycleway:both") or (t.get("cycleway") if s == "r" or not one else None)
        kind = t.get(f"cycleway:{name}:lane") or t.get("cycleway:both:lane") or t.get("cycleway:lane")
        side["bike" + s] = 0 if c != "lane" or kind == "pictogram" else 2.1 if kind == "exclusive" else 1.6
        track = c == "track"
        p = t.get("parking:" + name) or t.get("parking:both") or ""
        way = t.get(f"parking:{name}:orientation") or t.get("parking:both:orientation") or "parallel"
        old = t.get("parking:lane:" + name) or t.get("parking:lane:both") or ""
        if not p and old in PARK: p, way = "lane", old
        if p in ("", "separate"): open_ |= 1 if s == "r" else 2
        side["park" + s] = PARK.get(way, 2.0) if p in ("lane", "street_side", "on_kerb", "half_on_kerb", "yes") else 0
        side["in" + s] = side["park" + s] if p in ("lane", "half_on_kerb", "yes") else 0
        guard = t.get(f"cycleway:{name}:separation:left" if s == "r" else f"cycleway:{name}:separation:right") or t.get(f"cycleway:{name}:separation:left") or t.get("cycleway:both:separation:left") or ""
        side["guard" + s] = side["bike" + s] > 2 and any(x in guard for x in ("flex_post", "bump", "bollard", "kerb", "separation"))
        if side["bike" + s] > 2 and side["park" + s]: side["bike" + s] += 0.7      # a buffer to the car doors
        w = t.get(f"sidewalk:{name}") or t.get("sidewalk:both") or ""
        both = t.get("sidewalk", "")
        if not w: w = "yes" if both in ("both", name, "yes") else both if both in ("separate", "no", "none") else "no" if both else ""
        known = metres(t.get(f"sidewalk:{name}:width") or t.get("sidewalk:both:width"))
        if w == "yes" or w == "" and k in ("residential", "tertiary", "secondary", "primary") and not (one and s == "l" and k != "residential"): side["walk" + s] = known if 0.8 < known < 8 else 2.2
        else: side["walk" + s] = 0
        if not 0.8 < known < 8 and side["walk" + s]: open_ |= 8 if s == "r" else 16
        if track and side["walk" + s]: side["walk" + s] += 1.6
    n = whole(t.get("lanes"))
    fore, back = whole(t.get("lanes:forward")), whole(t.get("lanes:backward"))
    if one: fore, back = n or (0 if quiet else 1), 0
    elif not fore and not back:
        if not n and not quiet: n = 2
        back = n // 2; fore = n - back
    elif not fore: fore = max(1, n - back)
    elif not back: back = max(1, n - fore) if n else fore
    if n == 1 and not one: fore = back = 0
    marked = t.get("lane_markings") != "no" and not quiet
    lane = LANE.get(k, 2.9)
    bikes = side["biker"] + side["bikel"] + 0.6 * (side["guardr"] + side["guardl"])
    if 2.2 <= wide <= 30:
        drive = max(wide - side["inr"] - side["inl"], (3.0 if one else 4.5) + side["biker"] + side["bikel"])
    elif quiet or k in PLAIN:
        drive = {"residential": 3.8 if one else 5.5, "living_street": 3.8 if one else 4.5}.get(k, PLAIN.get(k, 5.0))
        if k == "service": drive = {"alley": 3.0, "driveway": 2.8, "parking_aisle": 5.0}.get(t.get("service"), 3.5)
        if k.endswith("_link") and fore > 1: drive = fore * 3.25
        drive += bikes
    else:
        drive = max(1 if one else 1.5, fore + back) * lane + bikes + (0.6 if one and fore == 1 else 0)
    if not marked: fore = back = 0
    out = [drive, 0, 0, side["biker"], side["bikel"], side["parkr"], side["parkl"], side["walkr"], side["walkl"], 0]
    out = [min(255, round(x * 10)) for x in out]
    out[1], out[2] = min(fore, 9), min(back, 9)
    out[9] = 1 if marked and not one and (fore + back >= 2) and drive >= 5 else 0
    out[9] += 2 * side["guardr"] + 4 * side["guardl"]
    if t.get("oneway") == "-1": out[1], out[2] = 0, out[1]
    return out + [open_]


def fit(cs, kind, right, left, country=False):
    """Settles what the map leaves open; right, left: free metres from the middle of the street to the houses, or 0;
    country: hardly any house far and wide, so there are no pavements and no parked cars unless the map says so."""
    cs, open_ = cs[:10], cs[10]
    if country:
        for bit, i in ((8, 7), (16, 8)):
            if open_ & bit: cs[i] = 0
        if open_ & 4 and cs[1] + cs[2] == 0 and kind in ("residential", "unclassified", "service"): cs[0] = min(cs[0], 45)
        return cs
    if kind not in ("residential", "living_street", "unclassified", "tertiary") or not (right and left): return cs
    drive, room = cs[0] / 10, right + left
    if open_ & 4 and cs[1] + cs[2] == 0:           # lanes in the old villages are narrower than the usual street
        drive = max(3.0, min(drive, room - 1.6))
    spare = room - drive - cs[5] / 10 - cs[6] / 10 - 3.4
    if kind != "unclassified":
        for bit, i in ((1, 5), (2, 6)):            # parked cars on both sides if they fit, else on the right
            if open_ & bit and cs[i] == 0 and spare >= 2.0: cs[i] = 20; spare -= 2.0
    cs[0] = round(drive * 10)
    w = (room - drive - cs[5] / 10 - cs[6] / 10) / 2       # the mapped line is rarely quite in the middle
    for bit, i in ((8, 7), (16, 8)):
        if open_ & bit: cs[i] = round(10 * (2.4 if w > 4 else max(w, 0.8)))      # more than 4 m: front gardens
    return cs
