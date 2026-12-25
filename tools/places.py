"""Writes city/places.json: parks, lakes, castles, museums, stations and other places by which one finds a start,
as [name, lat, lon], the well-known kinds first. From OpenStreetMap (ODbL).

    python3 tools/places.py NAMED.json      a list of [name, "key=value", lat, lon, size in metres]
"""
import json
import math
import re
import sys

# kinds in the order of their weight, and the least size where small ones are not worth a name
KINDS = ["railway=station", "leisure=park", "natural=water", "leisure=water_park", "leisure=stadium", "natural=beach", "historic=castle", "historic=manor",
         "tourism=museum", "tourism=zoo", "leisure=marina", "leisure=nature_reserve", "landuse=forest", "natural=wood", "leisure=garden", "tourism=attraction",
         "tourism=viewpoint", "tourism=camp_site", "amenity=university", "amenity=theatre", "amenity=townhall", "amenity=marketplace", "amenity=hospital",
         "amenity=ferry_terminal", "leisure=golf_course", "leisure=sports_centre", "leisure=horse_riding", "landuse=cemetery", "historic=ruins", "amenity=place_of_worship"]
LEAST = {"natural=water": 90, "leisure=garden": 100, "leisure=park": 60, "leisure=sports_centre": 150, "natural=wood": 100}
# words that name a kind and not a place, and what nobody types
VAGUE = re.compile(r"^(stadion|friedhof|kapelle|wochenmarkt|markt|marktplatz|bauernmarkt|schützenplatz|stadtgraben|mühlengraben|rückhaltebecken|aussichtspunkt|seeblick|moschee|kirche|"
                   r"bürgerbüro|gemeindehaus|städtischer friedhof|evangelischer friedhof|ehemaliger friedhof|poststadion|baggersee|stadtpark|yachthafen|sporthafen|badestrand.*|rathaus|"
                   r"regen.*|rrb.*|hafenbecken.*|.*e\. ?v\..*|.*gmbh.*|.*bezirksverw.*|.*\d{4}.*|.*\d\.\d\d.*|.{0,3}|.{46,}|"
                   r"pfarramt|gemeinde(büro|zentrum)|trauerhalle|alte trauerhalle|ameisen|rotwild|schwarzwild|damwild|fasane|mufflons|waschbär|raubtiere|iltis|rotfuchs|hühner|ziegen|kaninchen|"
                   r"bienen|bienenhaus|wildkatze|mini-schweine|auerochsen|tarpane|wisent|feuerplatz|feuchtbiotop|me 04|großer sportplatz|alter schulhof|begegnungsfläche|skaterbahn|andachtsplatz|"
                   r"jehovas zeugen|königreichssaal.*|orthodoxes gräberfeld|muslimisches gräberfeld|public viewing.*|ausblick medienhafen|gemende.*|heligen.*|historische grabtafeln|schloss landsberg|.*,.*)$", re.I)
AREA = (51.176, 51.362, 6.564, 6.971)      # as Streets.covers


def main():
    best = {}
    for name, kind, lat, lon, size in json.load(open(sys.argv[1])):
        name = re.sub(r'[„“"”]', "", name).strip()
        if kind not in KINDS or VAGUE.match(name) or size < LEAST.get(kind, 0) or not (AREA[0] < lat < AREA[1] and AREA[2] < lon < AREA[3]):
            continue
        far = math.hypot((lat - 51.2383) * 111.2, (lon - 6.7322) * 69.6)
        rank = (KINDS.index(kind), -min(size, 400) / 400 + far / 10)      # of two of one name the nearer or much larger one
        key = name.lower()
        if key not in best or rank < best[key][0]:
            best[key] = (rank, [name, round(lat, 5), round(lon, 5)])
    rows = [r for _, r in sorted(best.values(), key=lambda b: b[0])]
    with open("city/places.json", "w") as f:
        f.write("[\n" + ",\n".join(json.dumps(r, ensure_ascii=False) for r in rows) + "\n]\n")
    print(len(rows), "places")


main()
