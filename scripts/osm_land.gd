class_name OsmLand extends RefCounted
## One stretch of a route as OpenStreetMap knows it: buildings, areas, ways, trees and lamps,
## sorted into terrain chunks. Built on a worker thread and never changed afterwards.

enum Kind {OPEN, GRASS, WOOD, WATER, HARD, FIELD, SAND, TOWN}
## What it is made of, for the patterns in shaders/ground.gdshader (same order there).
enum Stuff {LAWN, MEADOW, WOOD, ASPHALT, SLABS, COBBLES, GRAVEL, SAND, COURT, PLATES, FIELD, GARDEN, NONE, BRICKS, BAY, WAVES}
const MADE := {"98ca58": Stuff.MEADOW, "74ad52": Stuff.MEADOW, "6fb64f": Stuff.MEADOW,
	"838896": Stuff.ASPHALT, "9a9ba4": Stuff.ASPHALT, "8a90ab": Stuff.ASPHALT, "bab3ac": Stuff.COBBLES, "c39a84": Stuff.BRICKS,
	"b4b3b2": Stuff.PLATES, "b9b9b8": Stuff.PLATES, "b3b2ae": Stuff.PLATES, "a9a8a8": Stuff.PLATES,
	"b4aa9d": Stuff.GRAVEL, "cdbd9c": Stuff.GRAVEL, "c9bfae": Stuff.GRAVEL, "d2c4a4": Stuff.GRAVEL, "d3bd8d": Stuff.GRAVEL, "aaa598": Stuff.GRAVEL, "cbbc9d": Stuff.GRAVEL, "cfa283": Stuff.GRAVEL,
	"dcc797": Stuff.SAND, "d9cdb2": Stuff.SAND, "9b7552": Stuff.SAND, "e3cf9d": Stuff.SAND, "bd9a6c": Stuff.SAND, "b98f63": Stuff.SAND,
	"cd6a44": Stuff.COURT, "c4604c": Stuff.COURT, "4f86b8": Stuff.COURT, "58ab5c": Stuff.COURT, "5f9f46": Stuff.COURT, "74c95a": Stuff.LAWN}
const PAVED := {"sett": "bab3ac", "cobblestone": "bab3ac", "unhewn_cobblestone": "bab3ac", "bricks": "c39a84", "asphalt": "9a9ba4", "concrete": "b3b2ae", "concrete:plates": "b3b2ae",
	"compacted": "d2c4a4", "fine_gravel": "d2c4a4", "gravel": "d2c4a4", "pebblestone": "d2c4a4"}      # squares

const SIZE := ChunkBuilder.SIZE
const PX := 192                    # ground picture per chunk, 0.5 m a pixel
const CLEAR := 3.9                 # nothing solid closer than this to the middle of the road
## What grows on a field, as [share of 1000, colour]: the shader draws the rows. Also in tools/build_overview.py.
const CROPS := [[230, "e3c95c"], [180, "8cc451"], [150, "5fa845"], [110, "a8cf57"], [120, "b98f63"], [70, "d8cb8d"], [50, "d9d271"], [45, "f3dd2f"], [25, "9083cf"], [20, "f0c52e"]]
## The market gardens: lettuce, leek, cabbage, herbs, beet, soil, fleece, cut flowers.
const GREENS := [[150, "9dcf56"], [130, "62a578"], [120, "86ba92"], [130, "4f9b3e"], [80, "7f6a78"], [90, "ab8460"], [90, "8b6b4e"], [170, "eef1ee"], [40, "d9658f"]]
const FLEECE := Color("eef1ee")
const BLOOMS := [Color("f3dd2f"), Color("9083cf"), Color("f0c52e"), Color("d9658f")]      # rape, phacelia, sunflowers, cut flowers
const OUTSIDE := 600.0
const PLOT := 430.0                # beyond the map: plots of about this size
const MARKET := Rect2(-1500, 3450, 3500, 3500)      # Hamm, Volmerswerth and Flehe, east of the Rhine
const WALLS := [Color("fff1d8"), Color("ffe0c4"), Color("f4f1ea"), Color("f6d9a8"), Color("e9c6b0"), Color("dfe6ee"), Color("c9785f"), Color("f2e3b3")]
const ROOFS := [Color("d8604a"), Color("b9503f"), Color("8a5a55"), Color("5d6580"), Color("c9724f")]
## highway -> [width in metres, is it a street with pavements]
const WAYS := {"motorway": [11.0, 0], "trunk": [9.0, 0], "primary": [8.5, 1], "secondary": [7.5, 1], "tertiary": [6.5, 1], "residential": [5.5, 1],
	"unclassified": [5.0, 0], "living_street": [5.0, 1], "motorway_link": [5.0, 0], "trunk_link": [5.0, 0], "primary_link": [5.0, 0], "secondary_link": [5.0, 0], "tertiary_link": [5.0, 0],
	"service": [3.5, 0], "pedestrian": [5.0, 0], "track": [2.8, 0], "cycleway": [2.4, 0], "footway": [1.8, 0], "path": [1.6, 0], "bridleway": [2.0, 0]}
## What build_ground.py saw on the aerial photo or worked out: code -> order, colour, kind
const COVER := {1: [0.6, "c9c3b8", Kind.HARD], 2: [0.7, "86c660", Kind.GRASS], 3: [0.8, "74ad52", Kind.GRASS], 4: [3.9, "e6d8b4", Kind.SAND], 5: [2.6, "9b7552", Kind.HARD], 6: [2.6, "5f9f46", Kind.HARD],
	7: [4.6, "aaa598", Kind.SAND], 8: [5.6, "d9cdb2", Kind.HARD], 9: [0.75, "cbbc9d", Kind.HARD]}
const SPORTS := {"tennis": "clay", "beachvolleyball": "sand", "volleyball": "sand", "equestrian": "sand", "basketball": "asphalt", "table_tennis": "asphalt", "skateboard": "asphalt", "multi": "tartan",
	"boules": "gravel", "athletics": "tartan", "running": "tartan", "bmx": "sand"}
const FLOORS := {"clay": "cd6a44", "tartan": "c4604c", "rubber": "c4604c", "asphalt": "9a9ba4", "concrete": "b3b2ae", "paving_stones": "c3beb4", "paved": "a9a8a8", "sand": "e3cf9d", "gravel": "d2c4a4", "fine_gravel": "d2c4a4",
	"compacted": "d2c4a4", "woodchips": "b98f63", "dirt": "bd9a6c", "ground": "bd9a6c", "unpaved": "d2c4a4", "artificial_turf": "58ab5c", "acrylic": "4f86b8", "hard": "9a9ba4", "tarmac": "9a9ba4"}
const LOOSE := ["gravel", "fine_gravel", "compacted", "unpaved", "ground", "dirt", "earth", "grass", "sand", "pebblestone", "mud"]
const SLENDER := [810519690, 810519691]      # tree rows like a hall: the avenue to Schloss Heltorf
const AIRPORT := [366438007, 366438010, 375090618, 1374245105]      # its fence, see Shore._fence
## Riding arenas of sand that the map does not have: lat, lon, length, width, heading of the length.
const ARENAS := [[51.25717, 6.93945, 57.0, 42.0, 4.0], [51.25747, 6.93895, 60.0, 19.0, 6.0], [51.25693, 6.93870, 34.0, 42.0, 8.0], [51.25863, 6.93885, 16.0, 42.0, 4.0]]
const STONES := ["sett", "cobblestone", "unhewn_cobblestone", "paving_stones"]

var route: Route
var first := 0                     # samples of the route this stretch covers
var last := 0
var cells := {}                    # chunk -> {areas, lines, houses, trees, lamps, walls}
var surface := PackedByteArray()   # per sample: 0 asphalt, 1 loose, 2 stones
var posts := PackedByteArray()     # per sample: 1 on fast country roads
var single := PackedByteArray()    # per sample: 1 on one-way roads, which have no centre line
var names := PackedStringArray()   # per sample: street name
var places := []                   # per sample: [district or village, town], either may be ""
var crossings := []                # [sample, street name, goes left, goes right]
var bridge := PackedByteArray()    # per sample: 1 on bridges
var net: Streets                   # city tiles only: the street network, instead of one route
var area := Rect2()                # city tiles only: the square this land covers
var known := false                 # build_ground.py has been here: its water, jetties and car parks count
var cages := {}                    # fences around sports grounds and between meadows: id -> look


## `elements` is the list from the Overpass answer.
## A city tile has no samples of its own (from = to = 0) but a network and an area.
func _init(r: Route, from: int, to: int, elements: Array, streets: Streets = null, tile := Rect2(), ground := {}) -> void:
	net = streets
	area = tile
	known = not ground.is_empty()
	for kind: String in ["cage", "rural"]:
		for i: float in ground.get("cages" if kind == "cage" else kind, []):
			cages[int(i)] = kind
	route = r
	first = from
	last = to
	var roads := []
	var spots := {}                # sample -> admin level -> name
	var spot := first
	for e: Dictionary in elements:
		var tags: Dictionary = e.get("tags", {})
		if e.type == "spot":       # the districts around this sample follow
			spot = str(tags.get("i", first)).to_int()
			spots[spot] = {}
			continue
		if e.type == "area":
			if spots.has(spot):
				spots[spot][str(tags.get("admin_level", "")).to_int()] = tags.get("name", "")
			continue
		if e.type == "node":
			var p := route._project(e.lat, e.lon)
			if tags.get("natural") == "tree" and _free(p):
				_cell(p).trees.append(p)
			elif tags.get("highway") == "street_lamp" and _free(p):
				_cell(p).lamps.append(p)
			elif tags.has("name") and (tags.get("highway") == "bus_stop" or tags.get("railway") == "tram_stop"):
				_add_stop(e.id, p, tags.name)
			elif tags.has("name"):
				_add_poi(e.id, p, tags)
			continue
		var rings := _rings(e)
		if rings.is_empty():
			continue
		if tags.has("name") and (tags.has("amenity") or tags.has("shop") or tags.has("tourism")):
			var mid := Vector2.ZERO
			for p in rings[0]:
				mid += p / rings[0].size()
			_add_poi(e.id, mid, tags)
		if tags.has("building") and tags.building != "no":
			_add_house(e, tags, rings[0])
		elif tags.has("highway") and tags.get("area") != "yes":
			if WAYS.has(tags.highway) and tags.get("tunnel", "no") == "no":
				roads.append([rings[0], tags])
				if net == null:            # in the city the chunks paint them from the street network
					_add_way(e.id, rings[0], tags)
		elif tags.has("railway") or tags.has("waterway") and tags.waterway != "riverbank":
			var wide := {"river": 6.0, "canal": 10.0, "stream": 2.0, "ditch": 1.2, "drain": 1.2}
			if net and tags.has("railway"):     # tracks come from the network; razed ones are gone
				if tags.railway == "platform" and not known:
					_add_line(e.id, rings[0], 3.0, Color("cfcdd2"), Kind.HARD, 8)
			elif tags.has("railway"):
				_add_line(e.id, rings[0], 3.0, Color("a39a92"), Kind.HARD, 8)
				_add_line(e.id + 0.1, rings[0], 1.5, Color("6b6673"), Kind.HARD, 9)
				_add_line(e.id + 0.2, rings[0], 0.6, Color("a39a92"), Kind.HARD, 9.5)
			elif wide.has(tags.waterway) and tags.get("tunnel", "no") == "no" and not str(tags.get("layer", "")).begins_with("-"):
				var broad: float = str(tags.get("width", "")).to_float() if str(tags.get("width", "")).is_valid_float() else wide[tags.waterway]
				if tags.waterway == "stream" and not tags.has("width") and tags.has("name"):
					broad = 3.0
				if broad < 30.0:       # broad rivers have an outline as well, and it fits better
					if known:
						_add_brook(e.id, rings[0], -broad if tags.get("intermittent", "no") == "yes" else broad)
					else:
						_add_line(e.id, rings[0], broad, Color("55b9ec"), Kind.WATER, 3)
		elif tags.get("natural") == "tree_row":
			var slender := int(e.id) in SLENDER
			_along(rings[0], 7.0 if slender else 9.0, func(p, _t): if _free(p): _cell(p)["slender" if slender else "trees"].append(p))
		elif tags.has("barrier"):
			_add_barrier(e.id, rings[0], tags)
			if tags.has("landuse") or tags.has("leisure"):
				_add_area(e.id, tags, rings)
		elif tags.has("aeroway") and tags.aeroway in ["runway", "taxiway", "stopway"]:
			if rings[0][0].distance_to(rings[0][-1]) > 1.0:
				var wide: float = {"runway": 45.0, "taxiway": 21.0}.get(tags.aeroway, 45.0)
				_add_line(e.id, rings[0], wide, Color("8d8f99") if tags.aeroway == "runway" else Color("a5a6ab"), Kind.HARD, 4.6 if tags.aeroway == "runway" else 4.5)
		else:
			_add_area(e.id, tags, rings)
	if known:
		_add_ground(ground)
		for i in ARENAS.size():
			var x: Array = ARENAS[i]
			var mid := route._project(x[0], x[1])
			if area.has_point(mid):
				var ahead := Vector2.UP.rotated(deg_to_rad(x[4])) * float(x[2]) / 2.0
				var side := ahead.orthogonal().normalized() * float(x[3]) / 2.0
				_add_arena(8.0e14 + i * 10.0, PackedVector2Array([mid + ahead + side, mid + ahead - side, mid - ahead - side, mid - ahead + side, mid + ahead + side]))
	if net == null:
		_match_road(roads)
		_name_places(spots)


func _cell(p: Vector2) -> Dictionary:
	return _at(Vector2i((p / SIZE).floor()))


func _at(k: Vector2i) -> Dictionary:
	if not cells.has(k):
		cells[k] = {areas = [], lines = [], houses = [], trees = PackedVector2Array(), slender = PackedVector2Array(), lamps = PackedVector2Array(), walls = [], stops = [], pois = [], fences = [], brooks = [], water = [], items = [], strokes = [], slabs = [], piers = [], decks = [], hedges = [], stages = [], wires = []}
	return cells[k]


## Distance check against the road being ridden.
func _free(p: Vector2, room := CLEAR) -> bool:
	return road_distance(p) > room


func road_distance(p: Vector2) -> float:
	if net:
		return net.room(p) + 3.0
	var best := 1.0e9
	var c := Vector2i((p / Route.CELL).floor())
	for dx in [-1, 0, 1]:
		for dy in [-1, 0, 1]:
			for i in route.cells.get(c + Vector2i(dx, dy), PackedInt32Array()):
				var j := mini(i + 1, route.pts.size() - 1)
				best = minf(best, p.distance_to(Geometry2D.get_closest_point_to_segment(p, route.pts[i], route.pts[j])))
	return best


## Outlines in route metres. A multipolygon's member ways are joined end to end.
func _rings(e: Dictionary) -> Array[PackedVector2Array]:
	var open: Array[PackedVector2Array] = []
	if e.type == "rings":
		for r in e.rings:
			open.append(_line(r))
		return open
	if e.type == "way":
		open.append(_line(e.get("geometry", [])))
	else:
		for m: Dictionary in e.get("members", []):
			if m.type == "way" and m.has("geometry"):
				open.append(_line(m.geometry))
	var done: Array[PackedVector2Array] = []
	if e.type == "way":
		return open if open[0].size() > 1 else done
	while not open.is_empty():
		var ring: PackedVector2Array = open.pop_back()
		var grown := true
		while grown and ring.size() > 1 and ring[0].distance_to(ring[-1]) > 0.05:
			grown = false
			for i in open.size():
				var next := open[i]
				if next.size() < 2:
					continue
				if next[-1].distance_to(ring[-1]) < 0.05:
					next.reverse()
				if next[0].distance_to(ring[-1]) < 0.05:
					ring.append_array(next.slice(1))
					open.remove_at(i)
					grown = true
					break
		if ring.size() > 3:
			done.append(ring)
	return done


func _line(geometry: Array) -> PackedVector2Array:
	var out := PackedVector2Array()
	if not geometry.is_empty() and geometry[0] is float:      # city tiles: lat, lon, lat, lon ...
		for i in range(0, geometry.size(), 2):
			out.append(route._project(geometry[i], geometry[i + 1]))
		return out
	for g in geometry:
		if g != null:
			out.append(route._project(g.lat, g.lon))
	return out


## Calls f.call(point, direction) at even steps.
func _along(line: PackedVector2Array, step: float, f: Callable) -> void:
	var next := 0.0
	var done := 0.0
	for i in range(1, line.size()):
		var seg := line[i - 1].distance_to(line[i])
		while seg > 0.0 and next <= done + seg:
			f.call(line[i - 1].lerp(line[i], (next - done) / seg), (line[i] - line[i - 1]) / seg)
			next += step
		done += seg


# --- what covers the ground: [id, order, colour, kind, rings]

func _add_area(id: float, tags: Dictionary, rings: Array) -> void:
	var use: String = tags.get("landuse", tags.get("natural", tags.get("leisure", "")))
	var look := []                 # order, colour, kind
	match use:
		"residential", "garages", "cemetery", "education", "religious", "military": look = [0, Color("a9cf86"), Kind.TOWN]
		"commercial", "retail", "industrial", "depot": look = [0, Color("b4b3b2"), Kind.HARD]
		"railway": look = [0, Color("b4aa9d"), Kind.HARD]
		"construction", "brownfield", "landfill", "quarry": look = [0, Color("cdbd9c"), Kind.HARD]
		"fairground": look = [0, Color("c9bfae"), Kind.HARD]
		"farmyard": look = [1.2, Color("c9bfae"), Kind.HARD]
		"farmland", "vineyard", "plant_nursery": look = [1, Color("e3c95c"), Kind.FIELD]
		"meadow", "grassland": look = [2, Color("98ca58"), Kind.GRASS]
		"grass", "orchard", "village_green", "recreation_ground", "park", "garden", "golf_course", "allotments", "nature_reserve", "flowerbed": look = [2 if use not in ["park", "nature_reserve"] else 1, Color("7fd257"), Kind.GRASS]
		"forest", "wood": look = [3, Color("8f9a55"), Kind.WOOD]      # old leaves and moss
		"scrub", "heath", "wetland", "shrubbery": look = [2.5, Color("6fb64f"), Kind.GRASS]
		"water", "basin", "reservoir", "bay", "swimming_pool": look = [4, Color("55b9ec"), Kind.WATER]
		"sand", "beach", "shingle": look = [4.5, Color("f0dca2"), Kind.SAND]
		"bare_rock", "scree": look = [4.5, Color("b9bccb"), Kind.SAND]
		"horse_riding": look = [2.1, Color("dcc797"), Kind.HARD]
		"pitch", "track", "playground": look = [5, _floor(use, tags), Kind.HARD]
	match tags.get("golf"):
		"bunker": look = [4.5, Color("efdda8"), Kind.SAND]
		"green", "tee": look = [3.7, Color("94d762"), Kind.GRASS]
		"fairway": look = [3.5, Color("72bd52"), Kind.GRASS]
	if tags.get("waterway") == "riverbank":
		look = [4, Color("55b9ec"), Kind.WATER]
	if known and look and look[2] == Kind.WATER and use not in ["bay", "swimming_pool"] and _size(rings[0]) >= 40.0:
		return                     # Shore draws it
	if tags.get("highway") in ["pedestrian", "footway", "service", "path", "platform", "living_street"] or tags.get("place") == "square" and look.is_empty() or tags.get("amenity") == "marketplace":
		look = [5 if tags.has("highway") else 0.9, Color(str(PAVED.get(tags.get("surface", ""), "c9c3b8"))), Kind.HARD]
	elif tags.has("area:highway") and look.is_empty():
		match tags["area:highway"]:
			"footway", "pedestrian", "path", "steps", "ramp", "cycleway", "living_street": look = [5, Color("c9c3b8"), Kind.HARD]
			"traffic_island", "island": look = [7.2, Color("c3c4cf"), Kind.HARD]
			"track": look = [5, Color("d3bd8d"), Kind.HARD]
			_: look = [5.4, Color("8a90ab"), Kind.HARD]
	elif tags.get("aeroway") in ["apron", "helipad"]:
		look = [4.4, Color("b9b9b8"), Kind.HARD]
	var parking: bool = tags.get("amenity") == "parking" and not str(tags.get("layer", "")).begins_with("-") and tags.get("parking", "surface") == "surface"
	if parking:
		look = [5.1, Color("838896"), Kind.HARD]
	if look.is_empty() or use == "nature_reserve" and look[1] == Color("7fd257"):
		return
	var box := Rect2(rings[0][0], Vector2.ZERO)
	for ring in rings:
		if ring.size() < 4 or ring[0].distance_to(ring[-1]) > 1.0:
			return                 # not closed, so not an area
		for p in ring:
			box = box.expand(p)
	if look[2] == Kind.FIELD:          # the rows run along its longest edge, in one of 7 directions; the alpha carries the number
		var edge := Vector2.RIGHT
		for ring in rings:
			for i in range(1, ring.size()):
				if id > 2.0e9 and (absf(ring[i].x - ring[i - 1].x) < 0.05 or absf(ring[i].y - ring[i - 1].y) < 0.05):
					continue           # where build_map.py cut it
				if ring[i].distance_squared_to(ring[i - 1]) > edge.length_squared():
					edge = ring[i] - ring[i - 1]
		look[1].a = (244 + roundi(fposmod(edge.angle() + PI / 2.0, PI) / (PI / 7.0)) % 7) / 255.0
		_spread(box, "areas", [id, look[0], look[1], look[2], rings, int(id) / 1000 if id > 2.0e9 else int(id), use == "plant_nursery" or MARKET.has_point(box.get_center()) and use == "farmland"])
	else:
		var facts := [id, look[0], look[1], look[2], rings]
		var purpose := _purpose(use, tags)
		if purpose != "": facts.append(purpose)
		_spread(box, "areas", facts)
	if known and use == "pitch" and tags.get("sport") == "equestrian" and rings.size() == 1:
		_fence_round(id + 0.5, rings[0])
	if parking and rings.size() == 1:      # cars stand on them by build_ground.py, which knows these rows
		_bays(id, rings[0])


## What Gardens puts on an area.
static func _purpose(use: String, tags: Dictionary) -> String:
	if use == "pitch":
		var sport := str(tags.get("sport", "")).get_slice(";", 0)
		return "hoop" if sport in ["basketball", "multi", "streetball"] else "table_tennis" if sport == "table_tennis" else ""
	return use if use in ["playground", "allotments", "meadow"] else ""


func _add_arena(id: float, ring: PackedVector2Array) -> void:
	var box := Rect2(ring[0], Vector2.ZERO)
	for p in ring:
		box = box.expand(p)
	_spread(box, "areas", [id, 5.05, Color(FLOORS.sand as String), Kind.SAND, [ring]])
	_fence_round(id + 1.0, ring)


## Wooden rails round a riding arena, with a way in.
func _fence_round(id: float, ring: PackedVector2Array) -> void:
	for i in range(1, ring.size()):
		var n := ceili(ring[i - 1].distance_to(ring[i]) / 5.0)
		for k in n:
			var p := ring[i - 1].lerp(ring[i], k / float(n))
			var q := ring[i - 1].lerp(ring[i], (k + 1.0) / n)
			if (i > 1 or k > 0) and area.has_point((p + q) / 2.0) and _free(p, 4.2) and _free(q, 4.2):
				_cell((p + q) / 2.0).fences.append([id + i * 1.0e-3 + k * 1.0e-6, p, q, "wood", 1.2])


## The floor of a sports ground or playground.
static func _floor(use: String, tags: Dictionary) -> Color:
	var made: String = tags.get("surface", "")
	if made == "":
		made = SPORTS.get(str(tags.get("sport", "")).get_slice(";", 0), "sand" if use == "playground" else "grass")
	return Color(str(FLOORS.get(made, "74c95a")))


static func _size(ring: PackedVector2Array) -> float:
	var sum := 0.0
	for i in ring.size():
		sum += (ring[i - 1] - ring[0]).cross(ring[i] - ring[0])
	return absf(sum) / 2.0


## A stream too narrow for the ground grid: short pieces [id, from, to, the way across at both ends, width (negative: dry most of the time)] for Shore.
func _add_brook(id: float, line: PackedVector2Array, wide: float) -> void:
	var across := PackedVector2Array()
	for i in line.size():
		var d := (line[mini(i + 1, line.size() - 1)] - line[maxi(i - 1, 0)]).normalized()
		across.append(Vector2(-d.y, d.x))
	for i in range(1, line.size()):
		var n := ceili(line[i - 1].distance_to(line[i]) / 3.0)
		for k in n:
			var f := k / float(n)
			var t := (k + 1.0) / n
			var p := line[i - 1].lerp(line[i], f)
			var q := line[i - 1].lerp(line[i], t)
			_cell((p + q) / 2.0).brooks.append([id + i * 1.0e-3 + k * 1.0e-6, p, q, across[i - 1].lerp(across[i], f), across[i - 1].lerp(across[i], t), wide])


## Sorts what tools/build_ground.py found into the chunks.
func _add_ground(ground: Dictionary) -> void:
	var points := func(flat: Array, from: int) -> PackedVector2Array:
		var out := PackedVector2Array()
		for i in range(from, flat.size() - 1, 2):
			out.append(Vector2(flat[i], flat[i + 1]))
		return out
	var count := 0
	for c: Array in ground.get("cover", []) + ground.get("bays", []).map(func(b: Array) -> Array: return [-1, b[1], b[0]]):
		var rings := []
		for ring: Array in c[1]:
			rings.append(points.call(ring, 0))
		var box := Rect2(rings[0][0], Vector2.ZERO)
		for p: Vector2 in rings[0]:
			box = box.expand(p)
		count += 1
		var id := 9.0e14 + (floorf(box.position.x) + 20000.0) * 5.0e6 + (floorf(box.position.y) + 20000.0) * 100.0 + count % 100
		if c[0] < 0:
			var paint := Color("838896")
			paint.a8 = 252
			paint.b8 = int(c[2])
			_spread(box, "areas", [id, 5.2, paint, Kind.HARD, rings])
			continue
		var look: Array = COVER[int(c[0])]
		_spread(box, "areas", [id, look[0], Color(look[1] as String), look[2], rings])
	for w: Array in ground.get("water", []):
		var rings: Array[PackedVector2Array] = []
		for ring: Array in w[3]:
			rings.append(points.call(ring, 0))
		var box := Rect2(w[2][0], w[2][1], w[2][2] - w[2][0], w[2][3] - w[2][1])
		_spread(box.grow(6.0), "water", [int(w[0]), w[1], box, rings, area])
	# a tile keeps only what lies in it: its neighbour has the rest
	for i: Array in ground.get("items", []):
		_cell(Vector2(i[1], i[2])).items.append(i)
	for list: String in ["strokes", "slabs", "piers", "hedges"]:
		for l: Array in ground.get(list, []):
			var from := 3 if list == "slabs" else 1
			var line: PackedVector2Array = points.call(l, from)
			for i in range(1, line.size()):
				var mid := (line[i - 1] + line[i]) / 2.0
				if area.has_point(mid):
					_cell(mid)[list].append(l.slice(0, from) + [line[i - 1], line[i], i == 1, i == line.size() - 1])
	for g: Array in ground.get("stages", []):
		if area.has_point(Vector2(g[0], g[1])):
			_cell(Vector2(g[0], g[1])).stages.append(g)
	for l: Array in ground.get("wires", []):      # a span in pieces: [line, from 0..1, to]
		var parts := ceili(Vector2(l[0], l[1]).distance_to(Vector2(l[5], l[6])) / 40.0)
		for k in parts:
			var mid := Vector2(l[0], l[1]).lerp(Vector2(l[5], l[6]), (k + 0.5) / parts)
			if area.has_point(mid):
				_cell(mid).wires.append([l, k / float(parts), (k + 1.0) / parts])
	for d: Array in ground.get("decks", []):
		var ring: PackedVector2Array = points.call(d, 0)
		if area.has_point(ring[0]):
			_cell(ring[0]).decks.append(ring)


## Suggest bays on the two long sides, leaving the centre for cars to turn.
func _bays(id: float, ring: PackedVector2Array) -> void:
	var longest := Vector2.ZERO
	for i in range(1, ring.size()):
		var edge := ring[i] - ring[i - 1]
		if edge.length_squared() > longest.length_squared():
			longest = edge
	if longest.length() < 10.0:
		return
	var along := longest.normalized()
	var across := along.orthogonal()
	var bounds := Rect2(Vector2.ZERO, Vector2.ZERO)
	for p in ring:
		var q := p - ring[0]
		bounds = bounds.expand(Vector2(q.dot(along), q.dot(across)))
	if bounds.size.y < 10.0 or bounds.size.x > 150.0:
		return
	# Mark a band, not individual stripes. The shader draws the thin lines at
	# screen resolution. Blue encodes the direction in degrees, alpha flags it.
	var paint := Color("838896")
	paint.a8 = 252
	paint.b8 = roundi(fposmod(rad_to_deg(along.angle()), 180.0))
	for side in (2 if bounds.size.y >= 15.0 else 1):
		var depth := across * (1.0 if side == 0 else -1.0)
		var start := ring[0] + along * bounds.position.x + across * (bounds.position.y if side == 0 else bounds.end.y)
		var a := start + depth * 0.6
		var b := a + along * bounds.size.x
		var band := PackedVector2Array([a, b, b + depth * 4.2, a + depth * 4.2])
		var clipped := Geometry2D.intersect_polygons(ring, band)
		if not clipped.is_empty():
			_spread(Rect2(a, Vector2.ZERO).expand(b).grow(5.0), "areas", [id + (side + 1) * 0.01, 5.2, paint, Kind.HARD, clipped])


func _add_way(id: float, line: PackedVector2Array, tags: Dictionary) -> void:
	var w: Array = WAYS[tags.highway]
	var c := Color("8a90ab")
	if tags.get("surface", "") in ["asphalt", "concrete"] and tags.highway in ["footway", "path"]:
		c = Color("8a90ab")
	elif tags.get("surface", "") in LOOSE or tags.highway in ["track", "bridleway"] and not tags.has("surface"):
		c = Color("d3bd8d")
	elif tags.get("surface", "") in STONES or tags.highway in ["footway", "pedestrian", "path"]:
		c = Color("c9c3b8")
	elif tags.highway == "cycleway":
		c = Color("c98474")
	if w[1]:
		_add_line(id + 0.1, line, w[0] + 4.0, Color("c3c4cf"), Kind.HARD, 6)
	_add_line(id, line, w[0], c, Kind.HARD, 7)


func _add_line(id: float, line: PackedVector2Array, width: float, c: Color, kind: int, order: float) -> void:
	for i in range(1, line.size()):
		var a := line[i - 1]
		var b := line[i]
		var t := (b - a).normalized() * width / 2.0
		var n := Vector2(-t.y, t.x)
		var quad := PackedVector2Array([a - t * 0.6 + n * 0.8, a - t + n * 0.4, a - t - n * 0.4, a - t * 0.6 - n * 0.8, a - n, b - n, b + t * 0.6 - n * 0.8, b + t - n * 0.4, b + t + n * 0.4, b + t * 0.6 + n * 0.8, b + n, a + n])
		var box := Rect2(a, Vector2.ZERO).expand(b).grow(width)
		_spread(box, "lines", [id + i * 1.0e-4, order, c, kind, [quad]])


func _spread(box: Rect2, list: String, what: Array) -> void:
	var a := Vector2i((box.position / SIZE).floor())
	var b := Vector2i((box.end / SIZE).floor())
	if net:                    # a chunk on the border gets both squares
		var ours := area
		if list == "areas":    # at the edge of the map fields and woods go on as far as their outline is known
			var all := limit()
			ours = ours.grow_individual(OUTSIDE if area.position.x < all.position.x + 1.0 else 0.0, OUTSIDE if area.position.y < all.position.y + 1.0 else 0.0,
				OUTSIDE if area.end.x > all.end.x - 1.0 else 0.0, OUTSIDE if area.end.y > all.end.y - 1.0 else 0.0)
		a = a.max(Vector2i((ours.position / SIZE).floor()))
		b = b.min(Vector2i((ours.end / SIZE).floor()))
		for x in range(a.x, b.x + 1):
			for y in range(a.y, b.y + 1):
				_at(Vector2i(x, y))[list].append(what)
		return
	# only chunks that can be seen from this stretch
	var seen := Rect2(route.pts[first], Vector2.ZERO)
	for i in range(first, last + 1, 5):
		seen = seen.expand(route.pts[i])
	var s0 := Vector2i((seen.position / SIZE).floor()) - Vector2i.ONE * 7
	var s1 := Vector2i((seen.end / SIZE).floor()) + Vector2i.ONE * 7
	for x in range(maxi(a.x, s0.x), mini(b.x, s1.x) + 1):
		for y in range(maxi(a.y, s0.y), mini(b.y, s1.y) + 1):
			_at(Vector2i(x, y))[list].append(what)


# --- buildings: {id, ring, tall, wall, roof, ridge, box}

func _add_house(e: Dictionary, tags: Dictionary, ring: PackedVector2Array) -> void:
	if ring.size() < 4:
		return
	ring = ring.duplicate()
	if ring[0].distance_to(ring[-1]) < 0.05:
		ring.resize(ring.size() - 1)
	# corners that hardly bend are not corners
	var i := 0
	while ring.size() > 4 and i < ring.size():
		var a := ring[posmod(i - 1, ring.size())]
		var b := ring[(i + 1) % ring.size()]
		if ring[i].distance_to(Geometry2D.get_closest_point_to_segment(ring[i], a, b)) < 0.25:
			ring.remove_at(i)
		else:
			i += 1
	if Geometry2D.is_polygon_clockwise(ring):
		ring.reverse()
	var mid := Vector2.ZERO
	var area := 0.0
	for k in ring.size():
		var p := ring[k]
		var q := ring[(k + 1) % ring.size()]
		mid += p / ring.size()
		area += (p - ring[0]).cross(q - ring[0]) / 2.0
		for t in ceili(p.distance_to(q) / 4.0):
			if not _free(p.move_toward(q, t * 4.0)):
				return             # the track is not exact; never ride through a wall
	if absf(area) < 4.0:
		return
	var kind: String = tags.building
	var pick := int(e.id)
	var small := kind in ["garage", "garages", "shed", "carport", "hut", "kiosk", "roof", "service"] or absf(area) < 32.0
	var levels := {"apartments": 4, "office": 5, "house": 2, "detached": 2, "semidetached_house": 2, "terrace": 2, "church": 5, "industrial": 2, "warehouse": 2, "retail": 1}.get(kind, 2 + pick % 2 if absf(area) < 400.0 else 3) as float
	if small:
		levels = 1.0
	if str(tags.get("building:levels", "")).is_valid_float():
		levels = clampf(str(tags["building:levels"]).to_float(), 1.0, 60.0)
	var tall := levels * 3.1 + 0.5 if not small else 2.7
	var said := str(tags.get("height", "")).trim_suffix("m").strip_edges()
	if said.is_valid_float():
		tall = clampf(said.to_float(), 2.0, 300.0)
	var shape: String = tags.get("roof:shape", "")
	var pitched := shape not in ["", "flat"] or shape == "" and not small and levels <= 5.0 and kind not in ["office", "industrial", "warehouse", "retail", "commercial"]
	_cell(mid).houses.append({id = int(e.id), ring = ring, tall = tall, small = small, levels = levels, townhouse = kind in ["house", "terrace"] and tags.has("building:levels"), shape = shape, use = Houses.use_of(tags, absf(area)),
		wall = _color(tags.get("building:colour", ""), Color("d98a6f") if tags.get("building:material") == "brick" else WALLS[pick % WALLS.size()]),
		roof = _color(tags.get("roof:colour", ""), ROOFS[pick / 7 % ROOFS.size()] if pitched else Color("a9adbd")),
		ridge = pitched and ring.size() == 4, hip = shape in ["hipped", "pyramidal"]})


## Colours as people write them in the map; lifted a little so nothing turns into a black block.
static func _color(text: String, or_else: Color) -> Color:
	var c := Color.from_string(text.strip_edges(), Color.TRANSPARENT)
	if c.a < 1.0:
		return or_else
	c.s = minf(c.s, 0.5)       # "green" is meant as paint, not as a signal
	return c.lerp(Color.WHITE, 0.18)


func _add_barrier(id: float, line: PackedVector2Array, tags: Dictionary) -> void:
	var kind: String = tags.barrier
	if known and kind == "guard_rail":
		kind = "fence"
	var look: Array = {"hedge": [1.5, 0.45, Color("3f9d4c")], "wall": [1.7, 0.14, Color("cfc8bb")], "city_wall": [5.0, 0.6, Color("cfc8bb")], "fence": [1.1, 0.05, Color("b98d63")], "retaining_wall": [1.0, 0.2, Color("b9bccb")]}.get(kind, [])
	if look.is_empty() or str(tags.get("layer", "")).begins_with("-") or known and kind == "retaining_wall":
		return
	var tall: float = look[0]
	if str(tags.get("height", "")).is_valid_float():
		tall = clampf(str(tags.height).to_float(), 0.3, 6.0)
	for i in range(1, line.size()):
		var a := line[i - 1]
		var b := line[i]
		var n := ceili(a.distance_to(b) / 6.0)
		for k in n:                # short pieces follow the ground
			var p := a.lerp(b, k / float(n))
			var q := a.lerp(b, (k + 1.0) / n)
			if _free(p, 4.2) and _free(q, 4.2) and _free((p + q) / 2.0, 4.2):      # a way may slip through between the ends
				var number := id + i * 1.0e-3 + k * 1.0e-6
				if known and kind == "fence":
					_cell((p + q) / 2.0).fences.append([number, p, q, "airport" if int(id) in AIRPORT else cages.get(int(id), "") if cages.get(int(id), "") == "cage" or not tags.has("fence_type") else tags.fence_type, tall])
				else:
					_cell((p + q) / 2.0).walls.append([number, p, q, tall, look[1], look[2]])


# --- the road being ridden

## Finds the mapped way under every sample, for its surface and its name.
func _match_road(roads: Array) -> void:
	var n := last - first + 1
	surface.resize(n)
	posts.resize(n)
	bridge.resize(n)
	single.resize(n)
	names.resize(n)
	var grid := {}                 # Route.CELL sized cells -> [a, b, tags]
	for r in roads:
		var line: PackedVector2Array = r[0]
		for i in range(1, line.size()):
			var box := Rect2(line[i - 1], Vector2.ZERO).expand(line[i]).grow(12.0)
			var c0 := Vector2i((box.position / Route.CELL).floor())
			var c1 := Vector2i((box.end / Route.CELL).floor())
			for x in range(c0.x, c1.x + 1):
				for y in range(c0.y, c1.y + 1):
					grid.get_or_add(Vector2i(x, y), []).append([line[i - 1], line[i], r[1]])
	for k in n:
		var p := route.pts[first + k]
		var dir := Vector2(route.side[first + k].y, -route.side[first + k].x)
		var best := 12.0
		var tags := {}
		for s in grid.get(Vector2i((p / Route.CELL).floor()), []):
			var off := p.distance_to(Geometry2D.get_closest_point_to_segment(p, s[0], s[1]))
			off += 14.0 * (1.0 - absf(dir.dot((s[1] - s[0]).normalized())))   # crossing roads do not count
			if off < best:
				best = off
				tags = s[2]
		if tags.is_empty():
			continue
		names[k] = tags.get("name", "")
		if tags.get("surface", "") in LOOSE or tags.highway == "track" and not tags.has("surface"):
			surface[k] = 1
		elif tags.get("surface", "") in STONES:
			surface[k] = 2
		if tags.get("oneway", "no") in ["yes", "1", "true", "-1"] or tags.get("junction") == "roundabout":
			single[k] = 1
		if tags.get("bridge", "no") != "no":
			bridge[k] = 1
		if str(tags.get("maxspeed", "")).to_int() >= 70:
			posts[k] = 1


	_find_crossings(grid)


## Named streets that meet the road, and to which sides they go.
func _find_crossings(grid: Dictionary) -> void:
	var near := {}                 # name -> [sample, distance] of the pass being looked at
	var close := func(name: String) -> void:
		var i: int = near[name][0]
		near.erase(name)
		var p := route.pts[first + i]
		var sides := [false, false]
		for x in [-1, 0, 1]:
			for y in [-1, 0, 1]:
				for s in grid.get(Vector2i((p / Route.CELL).floor()) + Vector2i(x, y), []):
					if s[2].get("name", "") != name:
						continue
					for q: Vector2 in [s[0], s[1]]:
						var from: Vector2 = Geometry2D.get_closest_point_to_segment(p, s[0], s[1])
						q = from.move_toward(q, 25.0)
						if q.distance_to(p) < 45.0 and absf((q - p).dot(route.side[first + i])) > 7.0:
							sides[int((q - p).dot(route.side[first + i]) > 0.0)] = true
		if sides[0] or sides[1]:
			crossings.append([first + i, name, sides[0], sides[1]])
	for k in names.size():
		var p := route.pts[first + k]
		var dir := Vector2(route.side[first + k].y, -route.side[first + k].x)
		for s in grid.get(Vector2i((p / Route.CELL).floor()), []):
			var name: String = s[2].get("name", "")
			if name == "" or name == names[k] or absf(dir.dot((s[1] - s[0]).normalized())) > 0.85:
				continue
			var off := p.distance_to(Geometry2D.get_closest_point_to_segment(p, s[0], s[1]))
			if off < 5.0 and (not near.has(name) or off < near[name][1]):
				near[name] = [k, off]
		for name: String in near.keys():
			if k - near[name][0] > 10:
				close.call(name)
	for name: String in near.keys():
		close.call(name)
	# turning into a street is no crossing: it gets its own sign
	crossings = crossings.filter(func(c):
		for k in range(maxi(c[0] - first - 8, 0), mini(c[0] - first + 9, names.size())):
			if names[k] == c[1]: return false
		return true)


func _name_places(spots: Dictionary) -> void:
	var now := ["", ""]
	for k in range(first, last + 1):
		if spots.has(k):
			var by: Dictionary = spots[k]
			var town: String = by.get(8, by.get(6, by.get(7, "")))
			var part: String = by.get(10, by.get(9, ""))
			now = [part if part != town else "", town]
		places.append(now)


func _add_poi(id: float, p: Vector2, tags: Dictionary) -> void:
	for key in ["amenity", "shop", "tourism", "historic", "railway", "office", "craft", "leisure", "man_made"]:
		if tags.has(key):
			_cell(p).pois.append([id, p, tags.name, tags[key] if tags[key] != "yes" else key])
			return


func _add_stop(id: float, p: Vector2, name: String) -> void:
	if net:
		var s := net.nearest(p, 20.0, Vector2.ZERO, true)
		if s[0] >= 0 and _free(p):
			var ab := (net.flat(net.sb[s[0]]) - net.flat(net.sa[s[0]])).normalized()
			var right := Vector2(-ab.y, ab.x)
			if right.dot(p - net.flat(net.sa[s[0]])) < 0.0:
				right = -right
			_cell(p).stops.append([id, p, name, atan2(right.y, -right.x) + PI])
		return
	var best := 20.0
	var turn := 0.0
	var c := Vector2i((p / Route.CELL).floor())
	for dx in [-1, 0, 1]:
		for dy in [-1, 0, 1]:
			for i in route.cells.get(c + Vector2i(dx, dy), PackedInt32Array()):
				if p.distance_to(route.pts[i]) < best:
					best = p.distance_to(route.pts[i])
					turn = atan2(route.side[i].y, -route.side[i].x) + PI
	if best < 20.0 and best > CLEAR:
		_cell(p).stops.append([id, p, name, turn])


# --- painting a chunk

## Everything the given stretches know about a chunk, each thing once.
static func gather(lands: Array, key: Vector2i) -> Dictionary:
	var out := {areas = [], lines = [], houses = [], trees = PackedVector2Array(), slender = PackedVector2Array(), lamps = PackedVector2Array(), walls = [], stops = [], pois = [], fences = [], brooks = []}
	for list: String in ["water", "items", "strokes", "slabs", "piers", "decks", "hedges", "stages", "wires"]:
		out[list] = []
	var seen := {}
	for land: OsmLand in lands:
		var c: Dictionary = land.cells.get(key, {})
		if c.is_empty():
			continue
		if out.water.is_empty():   # every square knows all the water around it
			out.water = c.water
		for list: String in ["items", "strokes", "slabs", "piers", "decks", "hedges", "stages", "wires"]:
			out[list].append_array(c[list])
		for list in ["areas", "lines", "houses", "walls", "stops", "pois", "fences", "brooks"]:
			for x in c[list]:
				if list in ["walls", "fences"] and LandmarksCenter.replaces(x[1]) and LandmarksCenter.replaces(x[2]): continue
				var id := "%s%.6f" % [list, x.id if x is Dictionary else x[0]]
				if not seen.has(id):
					seen[id] = true
					out[list].append(x)
		for list in ["trees", "slender", "lamps"]:
			for p: Vector2 in c[list]:
				if not seen.has(p):
					seen[p] = true
					out[list].append(p)
	return out


## Returns [colour picture, kind picture] of the ground. The second holds kind + 8 * stuff in red and the direction of paving in green.
static func paint(key: Vector2i, found: Dictionary) -> Array[Image]:
	var look := Image.create_empty(PX, PX, false, Image.FORMAT_RGBA8)
	var kinds := Image.create_empty(PX, PX, false, Image.FORMAT_RG8)
	var base := Vector2(key) * SIZE
	var list: Array = found.areas + found.lines
	list.sort_custom(func(a, b): return a[1] < b[1] if a[1] != b[1] else a[0] < b[0])
	for x in list:
		if x[3] == Kind.FIELD:
			_sow(look, kinds, base, x)
		else:
			_fill(look, kinds, base, x[4], x[2], x[3])
	LandmarksCenter.grit(key, look, kinds)
	for w: Array in found.get("water", []):      # a sheet of its own, see Shore: here only so that nothing grows on it
		_fill(null, kinds, base, w[3], Color.WHITE, Kind.WATER)
	LandmarksCenter.pave(key, kinds)
	return [look, kinds]


## The square that tools/build_map.py cut out.
static func limit() -> Rect2:
	var a := Streets.project(51.37, 6.56)
	return Rect2(a, Streets.project(51.17, 6.976) - a)


## Beyond the map the land goes on as invented fields, meadows and woods, so that it does not end in a line. Also in tools/build_overview.py.
static func beyond(key: Vector2i, found: Dictionary) -> void:
	var here := Rect2(Vector2(key) * SIZE, Vector2.ONE * SIZE)
	var known_land := limit()
	if known_land.encloses(here):
		return
	var rim := PackedVector2Array([known_land.position, Vector2(known_land.end.x, known_land.position.y), known_land.end, Vector2(known_land.position.x, known_land.end.y)])
	var corner := func(x: int, y: int) -> Vector2: return Vector2(x + (dice(x, y, 1) - 500) * 0.0005, y + (dice(x, y, 2) - 500) * 0.0005) * PLOT
	var from := Vector2i((here.position / PLOT).floor()) - Vector2i.ONE
	for x in range(from.x, from.x + 4):
		for y in range(from.y, from.y + 4):
			var ring := PackedVector2Array([corner.call(x, y), corner.call(x + 1, y), corner.call(x + 1, y + 1), corner.call(x, y + 1)])
			var luck := dice(x, y, 3)
			for part: PackedVector2Array in Geometry2D.clip_polygons(ring, rim):
				if luck < 620:
					found.areas.append([-1.0 - luck, -1.0, Color(Color("e3c95c"), (244 + luck % 7) / 255.0), Kind.FIELD, [part], luck, false])
				elif luck < 800:
					found.areas.append([-1.0 - luck, -1.0, Color("7fd257"), Kind.GRASS, [part]])
				else:
					found.areas.append([-1.0 - luck, -1.0, Color("8f9a55"), Kind.WOOD, [part]])


## A number below 1000 for a place on a grid; the same in tools/build_overview.py.
static func dice(a: int, b: int, c: int) -> int:
	var h := ((a * 73856093) ^ (b * 19349663) ^ (c * 83492791)) & 0x7fffffff
	h = ((h ^ (h >> 13)) * 1274126177) & 0x7fffffff
	return (h >> 8) % 1000


static func crop(list: Array, luck: int) -> Color:
	for x: Array in list:
		luck -= x[0]
		if luck < 0:
			return Color(x[1] as String)
	return Color(list[0][1] as String)


## The parcels of a field side by side, each with a crop of its own. x: as made by _add_area.
static func _sow(look: Image, kinds: Image, base: Vector2, x: Array) -> void:
	var tone: Color = x[2]
	var start: int = x[5]
	var market: bool = x[6]
	var way := (roundi(tone.a * 255.0) - 244) * PI / 7.0
	var u := Vector2.from_angle(way)           # across the rows
	var v := Vector2(-u.y, u.x)
	var frame := PackedVector2Array([base, base + Vector2(SIZE, 0), base + Vector2(SIZE, SIZE), base + Vector2(0, SIZE)])
	var rings := []
	var boxes: Array[Rect2] = []        # of the rings, across and along the rows
	for ring: PackedVector2Array in x[4]:
		for part: PackedVector2Array in Geometry2D.intersect_polygons(ring, frame):
			var around := Rect2(Vector2(part[0].dot(u), part[0].dot(v)), Vector2.ZERO)
			for p in part:
				around = around.expand(Vector2(p.dot(u), p.dot(v)))
			rings.append(part)
			boxes.append(around)
	if rings.is_empty():
		return
	_fill(null, kinds, base, rings, tone, Kind.FIELD)
	var box := boxes[0]
	for around in boxes:
		box = box.merge(around)
	var wide := 17.0 if market else 130.0
	var long := 190.0 if market else 460.0
	var edge := func(k: int) -> float: return (k + (dice(k, start, 5) - 500) * 0.0007) * wide
	for k in range(floori(box.position.x / wide) - 1, floori(box.end.x / wide) + 2):
		var a: float = edge.call(k)
		var b: float = edge.call(k + 1)
		if b < box.position.x or a > box.end.x:
			continue
		var shift := dice(k, start, 9) * 0.001 * long
		for m in range(floori((box.position.y - shift) / long), floori((box.end.y - shift) / long) + 1):
			var c := m * long + shift
			var lot := PackedVector2Array([u * a + v * c, u * b + v * c, u * b + v * (c + long), u * a + v * (c + long)])
			var paint := crop(GREENS if market else CROPS, dice(k, m, start))
			paint.a = tone.a if paint != FLEECE else tone.a - 8.0 / 255.0
			var inside := []
			for i in rings.size():
				if boxes[i].intersects(Rect2(a, c, b - a, long)):
					inside.append_array(Geometry2D.intersect_polygons(rings[i] as PackedVector2Array, lot))
			if not inside.is_empty():
				_fill(look, null, base, inside, paint, Kind.FIELD)


static func _stuff(c: Color, kind: int) -> int:
	match kind:
		Kind.WOOD: return Stuff.WOOD
		Kind.WATER: return Stuff.NONE
		Kind.FIELD: return Stuff.FIELD
	return MADE.get(c.to_html(false), [Stuff.LAWN, Stuff.LAWN, 0, 0, Stuff.SLABS, 0, Stuff.SAND, Stuff.LAWN][kind])


## The direction of the longest edge, 0..254/255 for half a turn: paving lies along it.
static func _turn(rings: Array) -> float:
	var edge := Vector2.RIGHT * 0.01
	for ring: PackedVector2Array in rings:
		for i in range(1, ring.size()):
			if ring[i].distance_squared_to(ring[i - 1]) > edge.length_squared():
				edge = ring[i] - ring[i - 1]
	return fposmod(edge.angle(), PI) / PI * 254.0 / 255.0


static func _fill(look: Variant, kinds: Variant, base: Vector2, rings: Array, c: Color, kind: int) -> void:
	var frame := PackedVector2Array([base, base + Vector2(SIZE, 0), base + Vector2(SIZE, SIZE), base + Vector2(0, SIZE)])
	var edges := []
	var top := float(PX)
	var low := 0.0
	for ring: PackedVector2Array in rings:
		var parts: Array = [ring]
		if ring.size() > 40:       # large outlines: only the piece inside this chunk
			parts = Geometry2D.intersect_polygons(ring, frame)
		for part: PackedVector2Array in parts:
			for i in part.size():
				var a := (part[i - 1] - base) * (PX / SIZE)
				var b := (part[i] - base) * (PX / SIZE)
				if a.y != b.y:
					edges.append([a, b] if a.y < b.y else [b, a])
					top = minf(top, minf(a.y, b.y))
					low = maxf(low, maxf(a.y, b.y))
	var stuff := _stuff(c, kind)
	var turn := 0.0
	if c.a8 == 252:                # parking bays: blue is their direction in degrees, see _bays
		stuff = Stuff.BAY
		turn = (c.b8 % 180) / 180.0 * 254.0 / 255.0
		c = Color("838896")
	var tone := Color((kind + 8 * stuff) / 255.0, _turn(rings) if stuff in [Stuff.SLABS, Stuff.COBBLES, Stuff.BRICKS, Stuff.PLATES] else turn, 0)
	if kind == Kind.WATER:         # the shader knows water by its alpha
		c = Color(c.r * 0.8, c.g * 0.8, c.b * 0.8, 0.8)
	elif kind == Kind.FIELD:       # and a field, where it draws the rows
		c = Color(c.r * c.a, c.g * c.a, c.b * c.a, c.a)
	for y in range(maxi(0, floori(top)), mini(PX, ceili(low))):
		var row := y + 0.5
		var xs := PackedFloat32Array()
		for e in edges:
			if e[0].y <= row and e[1].y > row:
				xs.append(e[0].x + (row - e[0].y) / (e[1].y - e[0].y) * (e[1].x - e[0].x))
		xs.sort()
		for i in range(0, xs.size() - 1, 2):
			var x0 := clampi(roundi(xs[i]), 0, PX)
			var x1 := clampi(roundi(xs[i + 1]), 0, PX)
			if x1 > x0:
				if look:
					(look as Image).fill_rect(Rect2i(x0, y, x1 - x0, 1), c)
				if kinds:
					(kinds as Image).fill_rect(Rect2i(x0, y, x1 - x0, 1), tone)


# --- building meshes

## All houses and garden walls of a chunk as mesh arrays, or [] if there are none.
## UV is metres along and up a wall (up is negative where there are no windows), UV2 the wall's size.
static func build_houses(key: Vector2i, found: Dictionary, height: Callable) -> Array:
	var m := {v = PackedVector3Array(), n = PackedVector3Array(), c = PackedColorArray(), a = PackedVector2Array(), b = PackedVector2Array()}
	var base := Vector2(key) * SIZE
	for h: Dictionary in found.houses:
		var ring := PackedVector2Array()
		var ground := INF
		var high := -INF
		for p: Vector2 in h.ring:
			ring.append(p - base)
			var y: float = height.call(p.x - base.x, p.y - base.y)
			ground = minf(ground, y)
			high = maxf(high, y)
		var top: float = maxf(ground + h.tall, high + 1.5)
		var n := ring.size()
		var windows: bool = not h.small
		for i in n:
			_wall(m, ring[i], ring[(i + 1) % n], ground - 1.0, (ground + high) / 2.0, top, h.wall, windows)
		if h.ridge:
			_ridge_roof(m, ring, top, h.roof, h.wall, h.hip)
		else:
			var tri := Geometry2D.triangulate_polygon(ring)
			for i in tri:
				_put(m, Vector3(ring[i].x, top, ring[i].y), Vector3.UP, h.roof)
	for w in found.walls:
		var p: Vector2 = w[1] - base
		var q: Vector2 = w[2] - base
		var side: Vector2 = (q - p).orthogonal().normalized() * w[4]
		var y0: float = height.call(p.x, p.y)
		var y1: float = height.call(q.x, q.y)
		var box := [p + side, q + side, q - side, p - side]
		var up := [y0, y1, y1, y0]
		for i in 4:
			var j := (i + 1) % 4
			var a: Vector2 = box[i]
			var b: Vector2 = box[j]
			var out := (b - a).orthogonal().normalized()
			_quad(m, [Vector3(a.x, up[i] - 0.4, a.y), Vector3(b.x, up[j] - 0.4, b.y), Vector3(b.x, up[j] + w[3], b.y), Vector3(a.x, up[i] + w[3], a.y)], Vector3(out.x, 0, out.y), w[5])
		var lid := []
		for i in 4:
			lid.append(Vector3(box[i].x, up[i] + w[3], box[i].y))
		_quad(m, lid, Vector3.UP, w[5].lightened(0.12))
	if m.v.is_empty():
		return []
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = m.v
	arrays[Mesh.ARRAY_NORMAL] = m.n
	arrays[Mesh.ARRAY_COLOR] = m.c
	arrays[Mesh.ARRAY_TEX_UV] = m.a
	arrays[Mesh.ARRAY_TEX_UV2] = m.b
	return arrays


static func _put(m: Dictionary, p: Vector3, n: Vector3, c: Color, uv := Vector2(0, -1), size := Vector2.ZERO) -> void:
	m.v.append(p)
	m.n.append(n)
	m.c.append(c)
	m.a.append(uv)
	m.b.append(size)


static func _quad(m: Dictionary, p: Array, n: Vector3, c: Color) -> void:
	for i in [0, 1, 2, 0, 2, 3]:
		_put(m, p[i], n, c)


static func _wall(m: Dictionary, a: Vector2, b: Vector2, foot: float, ground: float, top: float, c: Color, windows: bool) -> void:
	var wide := a.distance_to(b)
	var out := (b - a).orthogonal() / maxf(wide, 0.01)
	var size := Vector2(wide, top - ground)
	var n := Vector3(out.x, 0, out.y)
	for k in [[a, foot], [b, foot], [b, top], [a, foot], [b, top], [a, top]]:
		var p: Vector2 = k[0]
		_put(m, Vector3(p.x, k[1], p.y), n, c, Vector2(0.0 if p == a else wide, k[1] - ground), size if windows else -size)


## Pitched roof on a four-cornered house, with the ridge along its longer side.
static func _ridge_roof(m: Dictionary, r: PackedVector2Array, y: float, c: Color, wall: Color, hip: bool) -> void:
	if r[0].distance_to(r[1]) < r[1].distance_to(r[2]):
		r = PackedVector2Array([r[1], r[2], r[3], r[0]])
	var wide := r[1].distance_to(r[2])
	var long := r[0].distance_to(r[1])
	var rise := clampf(wide * 0.42, 1.0, 5.5)
	var e0 := (r[3] + r[0]) / 2.0
	var e1 := (r[1] + r[2]) / 2.0
	var along := (e1 - e0).normalized()
	var over := 0.35                # eaves
	if hip:
		var inset := minf(wide * 0.5, long * 0.5 - 0.05)
		e0 += along * inset
		e1 -= along * inset
	else:
		for g in [[r[1], r[2], e1, along], [r[3], r[0], e0, -along]]:
			var n := Vector3(g[3].x, 0, g[3].y)
			for p in [Vector3(g[0].x, y, g[0].y), Vector3(g[1].x, y, g[1].y), Vector3(g[2].x, y + rise, g[2].y)]:
				_put(m, p, n, wall)
		e0 -= along * over
		e1 += along * over
	var top0 := Vector3(e0.x, y + rise, e0.y)
	var top1 := Vector3(e1.x, y + rise, e1.y)
	for s in [[r[0], r[1], top1, top0], [r[2], r[3], top0, top1]]:
		var d: Vector2 = (s[1] - s[0]).normalized()
		var o: Vector2 = d.orthogonal() * over
		var ext: Vector2 = d * over
		var drop := rise / (wide / 2.0) * over
		var a := Vector3(s[0].x + o.x - ext.x, y - drop, s[0].y + o.y - ext.y)
		var b := Vector3(s[1].x + o.x + ext.x, y - drop, s[1].y + o.y + ext.y)
		var n: Vector3 = (b - a).cross(s[3] - a).normalized()
		_quad(m, [a, b, s[2], s[3]], n if n.y > 0 else -n, c)
	if hip:
		for g in [[r[1], r[2], top1], [r[3], r[0], top0]]:
			var a := Vector3(g[0].x, y, g[0].y)
			var b := Vector3(g[1].x, y, g[1].y)
			var n: Vector3 = (b - a).cross(g[2] - a).normalized()
			for p in [a, b, g[2]]:
				_put(m, p, n if n.y > 0 else -n, c.darkened(0.08))
