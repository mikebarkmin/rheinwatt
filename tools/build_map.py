"""Cuts the offline map of Düsseldorf, Meerbusch and Ratingen out of a regional OpenStreetMap extract.

  pip install osmium shapely
  python tools/build_map.py duesseldorf-regbez-latest.osm.pbf city/map

The extract comes from https://download.geofabrik.de/europe/germany/nordrhein-westfalen/
Map data (c) OpenStreetMap contributors, ODbL. Tiles are 0.01 x 0.016 degrees, named after
their south-west corner (row_col), and hold every element that touches them:
  way:  {type, id, tags, geometry [lat, lon, ...], nodes (streets only)}
  area: {type "rings", id, tags, rings [[lat, lon, ...], ...]}   multipolygons, large ones clipped
  node: {type, id, tags, lat, lon}
places.json has the outlines of districts and towns."""
import collections, gzip, json, math, os, sys
import osmium, shapely
import street_profile
from shapely import wkb

ROW, COL = 0.01, 0.016
R0, R1, C0, C1 = 5117, 5136, 410, 435
MARGIN = 0.0032                     # about 350 m north, 220 m east: more than a terrain chunk and a river bank
WAYS = ("golf", "building", "building:part", "highway", "landuse", "natural", "leisure", "waterway", "railway", "barrier", "man_made", "aeroway", "amenity", "bridge", "place", "area:highway", "route", "tourism")
KEEP = {"golf", "name", "highway", "building", "building:part", "building:levels", "height", "min_height", "building:min_level", "building:colour", "building:material", "roof:shape",
        "roof:colour", "roof:height", "roof:levels", "roof:orientation", "landuse", "natural", "leisure", "waterway", "water", "railway", "barrier", "man_made", "aeroway", "surface", "width",
        "lanes", "layer", "bridge", "bridge:structure", "bridge:name", "tunnel", "covered", "oneway", "oneway:bicycle", "bicycle", "foot", "access", "vehicle", "service", "junction",
        "maxspeed", "cycleway", "cycleway:left", "cycleway:right", "cycleway:both", "is_sidepath", "footway", "segregated", "sidewalk", "motorroad", "tracktype", "area", "amenity", "parking", "shop",
        "tourism", "historic", "religion", "office", "craft", "cuisine", "public_transport", "tram", "leaf_type", "species", "ref", "destination", "lit", "crossing", "embankment",
        "place", "area:highway", "route", "sport", "fence_type", "basin", "intermittent", "mooring"}
ONLY = {"golf": ("bunker", "green", "fairway", "tee"), "place": ("square",), "route": ("ferry",)}     # other values of these say nothing about the ground
BOX = shapely.box(C0 * COL, R0 * ROW, (C1 + 1) * COL, (R1 + 1) * ROW)


def num(v): return round(v, 7)


def main(src, out):
    tiles = collections.defaultdict(list)
    places = []
    fab = osmium.geom.WKBFactory()

    def spread(x0, y0, x1, y1):
        for r in range(max(R0, math.floor(y0 / ROW)), min(R1, math.floor(y1 / ROW)) + 1):
            for c in range(max(C0, math.floor(x0 / COL)), min(C1, math.floor(x1 / COL)) + 1):
                yield r, c

    # assembling every multipolygon of the region is slow, so first find those that matter
    areas = osmium.filter.KeyFilter("landuse", "natural", "leisure", "waterway", "building", "building:part", "boundary", "man_made", "highway", "area:highway", "place", "amenity", "aeroway", "tourism")
    for o in osmium.FileProcessor(src).with_locations().with_areas(areas).with_filter(osmium.filter.EmptyTagFilter()):
        tags = {k: v for k, v in o.tags if k in KEEP}
        for k, good in ONLY.items():
            if tags.get(k) not in good: tags.pop(k, None)
        if not o.is_node() and tags.get("tourism") not in ("camp_site", "caravan_site") and not any(k in tags for k in WAYS[:-1]): tags.pop("tourism", None)
        if o.is_way() and "highway" in tags: tags["cs"] = ",".join(map(str, street_profile.profile(dict(o.tags))))      # the street's cross-section
        if o.is_node():
            if not BOX.bounds[0] <= o.lon < BOX.bounds[2] or not BOX.bounds[1] <= o.lat < BOX.bounds[3]: continue
            named = tags.get("name") and any(k in tags for k in ("amenity", "shop", "tourism", "historic", "railway", "office", "craft", "leisure", "man_made"))
            if named or tags.get("natural") == "tree" or tags.get("highway") in ("street_lamp", "bus_stop", "traffic_signals", "crossing") or tags.get("railway") in ("tram_stop", "level_crossing"):
                tiles[math.floor(o.lat / ROW), math.floor(o.lon / COL)].append({"type": "node", "id": o.id, "tags": tags, "lat": num(o.lat), "lon": num(o.lon)})
        elif o.is_way():
            if not any(k in tags for k in WAYS) or tags.get("tunnel") == "building_passage" and "highway" not in tags: continue
            pts = [(n.ref, n.lat, n.lon) for n in o.nodes if n.location.valid()]
            if len(pts) < 2: continue
            la = [p[1] for p in pts]; lo = [p[2] for p in pts]
            where = list(spread(min(lo), min(la), max(lo), max(la)))
            if not where: continue
            e = {"type": "way", "id": o.id, "tags": tags, "geometry": [num(v) for p in pts for v in p[1:]]}
            if "highway" in tags: e["nodes"] = [p[0] for p in pts]
            for t in where: tiles[t].append(e)
        elif o.is_area() and not o.from_way():
            if not tags and o.tags.get("boundary") != "administrative": continue
            try: g = wkb.loads(fab.create_multipolygon(o), hex=True)
            except RuntimeError: continue
            if not g.intersects(BOX): continue
            if o.tags.get("boundary") == "administrative" and o.tags.get("admin_level") in ("6", "8", "9", "10"):
                s = g.intersection(BOX.buffer(0.002)).simplify(0.00003)
                rings = [[num(v) for x, y in p.exterior.coords for v in (y, x)] for p in getattr(s, "geoms", [s]) if p.geom_type == "Polygon"]
                places.append({"level": int(o.tags["admin_level"]), "name": o.tags.get("name", ""), "rings": rings})
            if not any(k in tags for k in WAYS): continue
            big = shapely.get_num_coordinates(g) > 200
            if big: g = shapely.make_valid(g)
            for r, c in spread(*g.bounds):
                h = shapely.clip_by_rect(g, c * COL - MARGIN, r * ROW - MARGIN, (c + 1) * COL + MARGIN, (r + 1) * ROW + MARGIN) if big else g
                polys = [p for p in getattr(h, "geoms", [h]) if p.geom_type == "Polygon" and not p.is_empty]
                if not polys: continue
                rings = [[num(v) for x, y in q.coords for v in (y, x)] for p in polys for q in [p.exterior, *p.interiors]]
                # a clipped piece is its own thing: another tile holds another part of the same area
                tiles[r, c].append({"type": "rings", "id": o.orig_id() * 1000 + (((r - R0) * 32 + c - C0) if big else 999), "tags": tags, "rings": rings})
    # the outline of Meerbusch is broken in the extract: put it together from its districts
    if not any(p["name"] == "Meerbusch" for p in places):
        parts = {"Osterath", "Büderich", "Strümp", "Lank-Latum", "Langst-Kierst", "Ilverich", "Nierst", "Ossum", "Bösinghoven", "Ossum-Bösinghoven"}
        places.append({"level": 8, "name": "Meerbusch", "rings": [r for p in places if p["name"] in parts and p["level"] >= 9 for r in p["rings"]]})
    os.makedirs(out, exist_ok=True)
    total = 0
    for (r, c), what in sorted(tiles.items()):
        with gzip.GzipFile(f"{out}/{r}_{c}.json.gz", "wb", 9, mtime=0) as f:
            f.write(json.dumps({"elements": what}, ensure_ascii=False, separators=(",", ":")).encode())
        total += os.path.getsize(f"{out}/{r}_{c}.json.gz")
    with open(f"{out}/places.json", "w") as f: json.dump(places, f, ensure_ascii=False, separators=(",", ":"))
    print(len(tiles), "tiles", round(total / 1e6, 1), "MB;", len(places), "places;", max(map(len, tiles.values())), "elements in the fullest")


main(*sys.argv[1:3])
