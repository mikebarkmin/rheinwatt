class_name Streets extends RefCounted
## The street network of Düsseldorf, Meerbusch and Ratingen (city/map/streets.bin, made by tools/build_streets.py).
## Everything in "city metres": x east, z south of 51.24 N 6.75 E, y above sea level. Read-only, so safe on any thread.

const FILE := "res://city/map/streets.bin"
const LAT := 51.24
const LON := 6.75
const AREA := Rect2(6.56, 51.172, 0.415, 0.194)     # lon, lat, size
const ONEWAY := 1
const BRIDGE := 2
const TUNNEL := 4
const RIDE := 8
const POSTS := 16

static var _shared: Streets
static var _asked := false
static var _city: Variant = null       # measured terrain and buildings (City), if installed

var names := PackedStringArray()
var kinds := PackedStringArray()
var nodes := PackedFloat32Array()       # x, y, z of each node
var sa := PackedInt32Array()            # segments: from node, to node, way, part of the network one can ride
var sb := PackedInt32Array()
var sway := PackedInt32Array()
var sride := PackedByteArray()
var first := PackedInt32Array()         # exits of node n: first[n] ..< first[n + 1]
var to := PackedInt32Array()
var eseg := PackedInt32Array()
var kind := PackedByteArray()           # ways
var width := PackedByteArray()          # decimetres between the kerbs, without parking strips
var lanes := PackedByteArray()          # marked lanes along the way, 0: no markings
var against := PackedByteArray()        # and opposite to it
var bike_r := PackedByteArray()         # cycle lane (inside width), parking strip, pavement: right and left, decimetres
var bike_l := PackedByteArray()
var park_r := PackedByteArray()
var park_l := PackedByteArray()
var walk_r := PackedByteArray()
var walk_l := PackedByteArray()
var masts := PackedFloat32Array()       # 8 numbers for each support of the tram wires, see tools/tram_masts.py
var _trees := PackedFloat32Array()      # x, z, height, crown diameter of the city's trees (city/map/trees.bin)
var _tkind := PackedByteArray()
var _tgrid := {}                        # 96 m cell -> numbers of the trees in it
var _mgrid := {}                        # 96 m cell -> numbers of the masts in it
var centre := PackedByteArray()         # 1: a line parts the two directions, + 2 / 4: posts protect the cycle lane on the right / left
var made := PackedByteArray()           # 0 asphalt, 1 loose, 2 stones
var flags := PackedByteArray()
var wname := PackedInt32Array()
var found := ""                         # the street the last find() has hit
var facing := NAN                     # and the way one should look there, degrees from north; Roam takes it
var districts := []                     # [level, name, box, outlines]
var _gfirst := PackedInt32Array()
var _gseg := PackedInt32Array()
var _origin := Vector2.ZERO
var _dims := Vector2i.ZERO
var _cell := 64.0


## The network, loaded once; null when the city map is not installed.
static func shared() -> Streets:
	if not _asked:
		_asked = true
		if FileAccess.file_exists(FILE):
			_shared = Streets.new()
			_shared._load()
			if ResourceLoader.exists("res://scripts/city.gd"):
				_city = load("res://scripts/city.gd").open()
	return _shared


static func terrain() -> Variant:
	shared()
	return _city


static var _marks := []

## [outlines that modelled landmarks take, lines of the modelled bridges]: [[box, outline], ...], [[from, to, half width], ...]
static func landmarks() -> Array:
	if _marks.is_empty():
		var plots := []
		var lines := []
		for id in Landmarks.ids():
			var s := Landmarks.site(id)
			for ring: PackedVector2Array in s.rings:
				var box := Rect2(ring[0], Vector2.ZERO)
				for p in ring:
					box = box.expand(p)
				plots.append([box, ring])
			if s.has("line"):
				lines.append([project(s.line[0][0], s.line[0][1]), project(s.line[1][0], s.line[1][1]), s.width / 2.0 + 2.0, id])
		_marks = [plots, lines]
	return _marks


static func project(lat: float, lon: float) -> Vector2:
	return Vector2(deg_to_rad(lon - LON) * 6371000.0 * cos(deg_to_rad(LAT)), -deg_to_rad(lat - LAT) * 6371000.0)


## And back: [lat, lon] of a point in city metres.
static func place_of(p: Vector2) -> Vector2:
	return Vector2(LAT - rad_to_deg(p.y / 6371000.0), LON + rad_to_deg(p.x / (6371000.0 * cos(deg_to_rad(LAT)))))


const LAND := Rect2(-12720, -13410, 28230, 20370)      # as in tools/build_streets.py: streets end where they leave it

## What runs along beside a bridge at p (heading `dir`) on one side (1 right, -1 left): [segment, metres to its middle],
## the nearest that is parallel and just as high, or [-1, reach].
func beside_on_bridge(p: Vector3, dir: Vector2, side: float, reach_out := 14.0) -> Array:
	var here := Vector2(p.x, p.z)
	var right := Vector2(-dir.y, dir.x) * side
	var best := [-1, reach_out]
	for s in inside(Rect2(here, Vector2.ZERO).grow(reach_out)):
		if not has_flag(s, BRIDGE):
			continue
		var a := flat(sa[s])
		var ab := flat(sb[s]) - a
		if absf(ab.normalized().dot(dir)) < 0.94:
			continue
		var t := (here - a).dot(ab) / maxf(ab.length_squared(), 0.0001)
		if t < -0.05 or t > 1.05:
			continue
		var out := (a + ab * t - here).dot(right)
		if out > 1.2 and out < best[1] and absf(height_on(s, clampf(t, 0.0, 1.0)) - p.y) < 1.3:
			best = [s, out]
	return best


func is_road(seg: int) -> bool:
	return seg >= 0 and kind[sway[seg]] < 14


func is_motorway(seg: int) -> bool:
	return seg >= 0 and kinds[kind[sway[seg]]] == "motorway"


## How the bridges look on photos. edge: what stands between road and path; pave: the path; lines: white ones beside the cycle path;
## steel: the railing; wall: between the two directions; bed: below tram tracks.
const LOOKS := {
	"town" = {edge = "kerb", pave = Color("cda995"), lines = true, steel = Color("6f8a80"), wall = Color("b5aaa0"), room = 0.3, lamps = true},
	"motorway" = {edge = "guard", pave = Color("a9a6b0"), lines = true, steel = Color("8d9a98"), wall = Color("dcdbd6"), room = 2.4, lamps = false},
	"rheinknie" = {edge = "wall", pave = Color("c3bcb4"), lines = false, steel = Color("5f7370"), wall = Color("7d6257"), room = 0.55, lamps = true, rust = Color("b0703c"), on_span = true},
	"uerdingen" = {edge = "wall", pave = Color("a9a6b0"), lines = false, steel = Color("7f929a"), wall = Color("b5aaa0"), room = 2.0, lamps = true, rust = Color("8fa1a9"), guard = true},
	"drehbruecke" = {edge = "tubes", pave = Color("a88b70"), lines = false, steel = Color("6f9a98"), wall = Color("b5aaa0"), room = 0.3, lamps = false},
	"frings" = {edge = "tubes", pave = Color("86828a"), lines = false, steel = Color("a5c8a2"), wall = Color("b5aaa0"), room = 0.6, lamps = false, bed = Color("b5824c")},
}

func look(road: int) -> Dictionary:
	if is_motorway(road):
		return LOOKS["motorway"]
	var p := (flat(sa[road]) + flat(sb[road])) / 2.0
	for l: Array in landmarks()[1]:             # the big bridges with their approaches
		if LOOKS.has(l[3]):
			var along: Vector2 = l[1] - l[0]
			var more := along.normalized() * minf(along.length() * 0.45, 260.0)
			if Geometry2D.get_closest_point_to_segment(p, l[0] - more, l[1] + more).distance_to(p) < l[2] + 6.0:
				return LOOKS[l[3]]
	return LOOKS["town"]


## Metres from the middle of a road to the edge of the raised path beside it on a bridge.
func shoulder(seg: int) -> float:
	return width[sway[seg]] / 20.0 + look(seg).room as float


## The road that a path on a bridge lies beside, or -1.
func path_beside(s: int) -> int:
	if s < 0 or not has_flag(s, BRIDGE) or kind[sway[s]] < 14 or kind[sway[s]] > 18:
		return -1
	var dir := (flat(sb[s]) - flat(sa[s])).normalized()
	for side: float in [-1.0, 1.0]:
		var by := beside_on_bridge((node(sa[s]) + node(sb[s])) / 2.0, dir, side)
		if is_road(by[0]):
			return by[0]
	return -1


## Which way a street would go on that ends at node n because the map does, or ZERO.
func edge_at(n: int) -> Vector2:
	if n < 0 or first[n + 1] - first[n] != 1:
		return Vector2.ZERO
	var here := flat(n)
	for s in inside(Rect2(here, Vector2.ZERO).grow(1.0)):
		if sride[s] == 1 or kind[sway[s]] > 18:
			continue
		var other := sb[s] if sa[s] == n else sa[s] if sb[s] == n else -1
		if other >= 0 and not LAND.has_point(flat(other)):
			return (flat(other) - here).normalized()
	return Vector2.ZERO


var _closed := {}

## Whether one can only come back the same way after riding from node a to its neighbour b.
func is_dead_end(a: int, b: int) -> bool:
	var key := Vector2i(a, b)
	if _closed.has(key):
		return _closed[key]
	var seen := {b: true}
	var todo := [b]
	while not todo.is_empty() and seen.size() < 400:      # so many nodes: a part of the town, not a dead end
		var n: int = todo.pop_back()
		for e in range(first[n], first[n + 1]):
			if to[e] != a and not seen.has(to[e]):
				seen[to[e]] = true
				todo.append(to[e])
	_closed[key] = todo.is_empty()
	return _closed[key]


static func covers(lat: float, lon: float) -> bool:
	return AREA.grow(-0.004).has_point(Vector2(lon, lat))


func _load() -> void:
	var f := FileAccess.open(FILE, FileAccess.READ)
	f.seek(4)
	var head: Dictionary = JSON.parse_string(f.get_buffer(f.get_32()).get_string_from_utf8())
	names = PackedStringArray(head.names)
	kinds = PackedStringArray(head.kinds)
	_origin = Vector2(head.origin[0], head.origin[1])
	_dims = Vector2i(head.dims[0], head.dims[1])
	_cell = head.cell
	var into := {gfirst = "_gfirst", gseg = "_gseg"}
	for a in head.arrays:
		var bytes := f.get_buffer(int(a[2]))
		set(into.get(a[0], a[0]), bytes.to_float32_array() if a[1] == "f4" else bytes.to_int32_array() if a[1] == "i4" else bytes)
	for list: PackedByteArray in [lanes, against, bike_r, bike_l, park_r, park_l, walk_r, walk_l, centre]:
		if list.size() < width.size():     # a network from before these were known
			list.resize(width.size())
	var wood := FileAccess.open("res://city/map/trees.bin", FileAccess.READ)
	if wood:
		wood.seek(4)
		var n := wood.get_32()
		_trees = wood.get_buffer(n * 16).to_float32_array()
		_tkind = wood.get_buffer(n)
		for i in n:
			_tgrid.get_or_add(Vector2i((Vector2(_trees[i * 4], _trees[i * 4 + 1]) / 96.0).floor()), []).append(i)
	for i in masts.size() / 8:
		_mgrid.get_or_add(Vector2i((Vector2(masts[i * 8], masts[i * 8 + 1]) / 96.0).floor()), []).append(i)
	var places: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://city/map/places.json"))
	for p: Dictionary in places if places is Array else []:
		var rings := []
		for r: Array in p.rings:
			var ring := PackedVector2Array()
			for i in range(0, r.size(), 2):
				ring.append(project(r[i], r[i + 1]))
			var box := Rect2(ring[0], Vector2.ZERO)
			for q in ring:
				box = box.expand(q)
			districts.append([int(p.level), p.name, box, ring])


func node(n: int) -> Vector3:
	return Vector3(nodes[n * 3], nodes[n * 3 + 1], nodes[n * 3 + 2])


func flat(n: int) -> Vector2:
	return Vector2(nodes[n * 3], nodes[n * 3 + 2])


## How important a way is, by its type alone.
const RANK := [110, 90, 85, 75, 65, 55, 50, 50, 50, 50, 50, 50, 50, 35, 50, 28, 24, 18, 20, 20, 50, 40, 35, 40]

func rank(way: int) -> int:
	return RANK[kind[way]]


## From the middle of a street to the outer edge of its pavements, in metres.
func reach(way: int) -> float:
	return width[way] / 20.0 + maxi(park_r[way] + walk_r[way], park_l[way] + walk_l[way]) / 10.0


func name_of(seg: int) -> String:
	return names[wname[sway[seg]]] if seg >= 0 else ""


func has_flag(seg: int, flag: int) -> bool:
	return flags[sway[seg]] & flag != 0


## The city's trees inside a box: [position, height, crown diameter, kind (see tools/build_trees.py)].
func trees_in(box: Rect2) -> Array:
	var out := []
	for x in range(floori(box.position.x / 96.0), floori(box.end.x / 96.0) + 1):
		for y in range(floori(box.position.y / 96.0), floori(box.end.y / 96.0) + 1):
			for i: int in _tgrid.get(Vector2i(x, y), []):
				var p := Vector2(_trees[i * 4], _trees[i * 4 + 1])
				if box.has_point(p):
					out.append([p, _trees[i * 4 + 2], _trees[i * 4 + 3], _tkind[i]])
	return out


## Supports of the tram wires inside a box.
func masts_in(box: Rect2) -> Array:
	var out := []
	for x in range(floori(box.position.x / 96.0), floori(box.end.x / 96.0) + 1):
		for y in range(floori(box.position.y / 96.0), floori(box.end.y / 96.0) + 1):
			for i: int in _mgrid.get(Vector2i(x, y), []):
				if box.has_point(Vector2(masts[i * 8], masts[i * 8 + 1])):
					out.append(i)
	return out


## Segments that come near a box, each once.
func inside(box: Rect2) -> PackedInt32Array:
	var out := PackedInt32Array()
	var seen := {}
	var a := Vector2i(((box.position - _origin) / _cell).floor()).max(Vector2i.ZERO)
	var b := Vector2i(((box.end - _origin) / _cell).floor()).min(_dims - Vector2i.ONE)
	for y in range(a.y, b.y + 1):
		for x in range(a.x, b.x + 1):
			var c := y * _dims.x + x
			for k in range(_gfirst[c], _gfirst[c + 1]):
				var s := _gseg[k]
				if not seen.has(s):
					seen[s] = true
					out.append(s)
	return out


## Nearest segment within `reach`: [segment, place along it 0..1, distance], or [-1, 0, reach].
## With a direction, roads that merely cross count as further away.
func nearest(p: Vector2, reach: float, dir := Vector2.ZERO, ride_only := false) -> Array:
	var best := [-1, 0.0, reach]
	var score := reach
	for s in inside(Rect2(p, Vector2.ZERO).grow(reach)):
		if ride_only and sride[s] == 0 or kind[sway[s]] > 18:      # rails
			continue
		var a := flat(sa[s])
		var ab := flat(sb[s]) - a
		var t := clampf((p - a).dot(ab) / maxf(ab.length_squared(), 0.0001), 0.0, 1.0)
		var d := p.distance_to(a + ab * t)
		var cost := d if dir == Vector2.ZERO else d + 14.0 * (1.0 - absf(dir.dot(ab.normalized())))
		if cost < score:
			score = cost
			best = [s, t, d]
	return best


func height_on(seg: int, t: float) -> float:
	return lerpf(nodes[sa[seg] * 3 + 1], nodes[sb[seg] * 3 + 1], t)


## Metres from the edge of the nearest street one can ride (up to 12).
func room(p: Vector2) -> float:
	var best := 12.0
	for s in inside(Rect2(p, Vector2.ZERO).grow(6.0)):
		if sride[s] == 1:
			best = minf(best, p.distance_to(Geometry2D.get_closest_point_to_segment(p, flat(sa[s]), flat(sb[s]))) - width[sway[s]] / 20.0)
	return best


## [district, town] at a point; "" where unknown.
func place(p: Vector2) -> Array:
	var by := {}
	for d: Array in districts:
		if d[2].has_point(p) and not by.has(d[0]) and Geometry2D.is_point_in_polygon(p, d[3]):
			by[d[0]] = d[1]
	var town: String = by.get(8, by.get(6, ""))
	var part: String = by.get(10, by.get(9, ""))
	return [part if part != town else "", town]


## Where to begin: a map link, "lat, lon", or a street name. Returns a node one can ride from, or -1.
func find(text: String) -> int:
	found = ""
	facing = NAN
	text = text.strip_edges()
	var re := RegEx.create_from_string("(-?\\d+\\.\\d+)[/,;&\\s]+(?:mlon=|lon=)?(-?\\d+\\.\\d+)")
	var m := re.search(text)
	if m:
		var lat := m.get_string(1).to_float()
		var lon := m.get_string(2).to_float()
		return start_near(project(lat, lon)) if covers(lat, lon) else -1
	# "Dorfstraße, Büderich": the place after the comma
	var within := []
	if "," in text:
		var town := _plain(text.get_slice(",", 1).strip_edges())
		within = districts.filter(func(d: Array) -> bool: return _plain(d[1]) == town)
		if within.is_empty() and town != "":
			return -1
		text = text.get_slice(",", 0)
	var want := _plain(text)
	if want.length() < 3:
		return -1
	for name: String in CENTRES:
		if within.is_empty() and _plain(name) == want:
			var n := find(CENTRES[name] if "," in CENTRES[name] else CENTRES[name] + ", " + name)
			found = ""
			if n >= 0: return n
	for name: String in PLACES:
		if _plain(name) == want:
			var at := project(PLACES[name][0], PLACES[name][1])
			if within.is_empty() or within.any(func(d: Array) -> bool: return Geometry2D.is_point_in_polygon(at, d[3])):
				facing = PLACES[name][2] if PLACES[name].size() > 2 else NAN
				return start_near(at)
	for id: String in SIGHTS:
		for name: String in SIGHTS[id]:
			if _plain(name) == want:
				var line: Array = Landmarks.site(id).get("line", [])      # bridges: start on the bank
				var at: Array = line[0] if not line.is_empty() else [Landmarks.site(id).lat, Landmarks.site(id).lon]
				found = ""
				return start_near(project(at[0], at[1]))
	for d: Array in districts:
		if within.is_empty() and _plain(d[1]) == want:
			return _heart(d)
	var hit := -1
	for i in names.size():
		var have := _plain(names[i])
		if have == want or hit < 0 and have.begins_with(want):
			hit = i
			if have == want: break
	if within.is_empty() and (hit < 0 or _plain(names[hit]) != want):
		# "Volksgarten" is the park and not the street behind it; "Flingern" the district and "Strandbad" the lido
		var at := _spot(want, true)
		if at == Vector2.INF and want.length() > 3:
			for d: Array in districts:
				if _plain(d[1]).begins_with(want):
					return _heart(d)
			if hit < 0: at = _spot(want, false)
		if at != Vector2.INF:
			return start_near(at)
	if hit >= 0:
		var all := PackedInt32Array()
		for s in sa.size():
			if sride[s] == 1 and wname[sway[s]] == hit:
				if within.is_empty() or within.any(func(d: Array) -> bool: return d[2].has_point(flat(sa[s])) and Geometry2D.is_point_in_polygon(flat(sa[s]), d[3])):
					all.append(s)
		if not all.is_empty():
			# many towns have a street of that name: the one nearest to Oberkassel, unless told otherwise
			var near := all[0]
			for s in all:
				if flat(sa[s]).length_squared() < flat(sa[near]).length_squared():
					near = s
			var here := flat(sa[near])
			all = PackedInt32Array(Array(all).filter(func(s: int) -> bool: return flat(sa[s]).distance_to(here) < 2500.0))
			var s := all[all.size() / 2]
			found = names[hit]
			return sa[s] if first[sa[s] + 1] > first[sa[s]] else sb[s]
	var square := _spot(want, true) if within.is_empty() else Vector2.INF       # a square of that name without a way of its own
	return start_near(square) if square != Vector2.INF else -1


## Places without a street or outline of that name, or whose middle is not where one would start: lat, lon and the way to look,
## in degrees from north, if it matters. Famous streets start at their famous part.
const PLACES := {"Ratingen": [51.2972, 6.8497], "Meerbusch": [51.2526, 6.6908], "Aaper Wald": [51.2690, 6.8420], "Grafenberger Wald": [51.2490, 6.8330], "Blauer See": [51.3090, 6.8560],
	"Königsallee": [51.22452, 6.77847, 181], "Rathausufer": [51.22491, 6.77006, 20], "Rheinuferpromenade": [51.22426, 6.76966, 20], "Rheinwerft": [51.22480, 6.76950, 20],
	"Burgplatz": [51.22712, 6.77211, 250], "Marktplatz": [51.22615, 6.77226, 173], "Bolkerstraße": [51.22567, 6.77236, 266], "Altstadt": [51.22744, 6.77354, 250],
	"Carlsplatz": [51.22377, 6.77290, 181], "Medienhafen": [51.21577, 6.75547, 60], "Neuer Zollhof": [51.21577, 6.75547, 60], "Gehry-Bauten": [51.21577, 6.75547, 60],
	"Hofgarten": [51.22932, 6.78254, 64], "Schloss Jägerhof": [51.22966, 6.78363, 64], "Nordpark": [51.25694, 6.74677, 79], "Aquazoo": [51.25534, 6.74711, 352], "Japanischer Garten": [51.25441, 6.74604, 349],
	"Rheinpark": [51.24005, 6.76904, 331], "Ratinger Straße": [51.22861, 6.77516, 171], "Konrad-Adenauer-Platz": [51.22093, 6.79130, 121], "Hauptbahnhof": [51.22093, 6.79130, 121], "Hbf": [51.22093, 6.79130, 121],
	"K20": [51.22787, 6.77709, 270], "Ehrenhof": [51.23397, 6.77254, 0], "Mannesmannufer": [51.22213, 6.76850, 20], "Schadowstraße": [51.22552, 6.77932, 91], "Kö": [51.22452, 6.77847, 181], "Kasematten": [51.22500, 6.76970, 20], "Unterbacher See": [51.19780, 6.88900], "Schwanenspiegel": [51.21970, 6.77330],
	"Universität": [51.19030, 6.79450], "Heinrich-Heine-Universität": [51.19030, 6.79450], "Botanischer Garten": [51.18660, 6.80320], "Freibad Lörick": [51.24930, 6.73940], "Löricker See": [51.24930, 6.73940],
	"Zoo": [51.24132, 6.80548], "Areal Böhler": [51.24480, 6.71419], "Wildpark": [51.24676, 6.84299], "Rheinstadion": [51.26163, 6.73315], "Flughafen": [51.27597, 6.76718], "Galopprennbahn": [51.25191, 6.85999]}

## The street in the old middle of a district, where one starts when its name is typed.
const CENTRES := {"Niederkassel": "Alt-Niederkassel", "Heerdt": "Alt-Heerdt", "Lörick": "Oberlöricker Straße", "Oberkassel": "Luegallee", "Lank": "Hauptstraße", "Lank-Latum": "Hauptstraße, Lank", "Kaiserswerth": "Kaiserswerther Markt", "Büderich": "Dorfstraße", "Osterath": "Hochstraße", "Lintorf": "Speestraße", "Hösel": "Heiligenhauser Straße", "Homberg": "Dorfstraße"}

## Sights that can be typed as a starting place, as named in scripts/landmarks.gd.
const SIGHTS := {
	kaiserpfalz = ["Kaiserpfalz", "Kaiserpfalz Kaiserswerth", "Burgruine Kaiserswerth"], neanderthal = ["Neanderthal Museum", "Neandertal"],
	uerdingen = ["Krefeld-Uerdinger Brücke", "Uerdinger Rheinbrücke"], drehbruecke = ["Drehbrücke"], hafenbruecke = ["Hafenbrücke", "Hafeneinfahrtsbrücke"],
	theodor_heuss = ["Theodor-Heuss-Brücke"], oberkassel = ["Oberkasseler Brücke"], rheinknie = ["Rheinkniebrücke", "Kniebrücke"],
	rheinturm = ["Rheinturm", "Fernsehturm"], zollhof = ["Neuer Zollhof", "Gehry-Bauten", "Medienhafen"], stadttor = ["Stadttor"], landtag = ["Landtag"],
	schlossturm = ["Schlossturm"], lambertus = ["St. Lambertus", "Lambertuskirche"], rathaus = ["Rathaus"], tonhalle = ["Tonhalle"], rheinterrasse = ["Rheinterrasse"], aquazoo = ["Aquazoo", "Löbbecke-Museum"],
	dreischeibenhaus = ["Dreischeibenhaus"], schauspielhaus = ["Schauspielhaus"], koe_bogen = ["Kö-Bogen"], johanneskirche = ["Johanneskirche"],
	hauptbahnhof = ["Hauptbahnhof", "Hbf"], arena = ["Arena", "Stadion", "Merkur Spiel-Arena"], airport_tower = ["Flughafen"], antonius = ["St. Antonius", "Antoniuskirche"],
	mauritius = ["St. Mauritius"], haus_meer = ["Haus Meer"], victoria = ["Victoria-Turm"], arag = ["ARAG-Tower"], sky_office = ["Sky Office"], staendehaus = ["Ständehaus", "K21"],
	belsenplatz = ["Alter Bahnhof Oberkassel", "Alter Bahnhof"], benediktus = ["St. Benediktus", "Benediktuskirche"], sakrament = ["Bunkerkirche", "Sankt Sakrament"],
	burg_linn = ["Burg Linn"], dicker_turm = ["Dicker Turm"],
	margareta = ["St. Margareta", "Basilika St. Margareta"], hoehlenblick = ["Höhlenblick", "Neanderthal-Turm"], zeitfeld = ["Zeitfeld"], triton = ["Tritonenbrunnen"],
	osterath_mill = ["Osterather Windmühle"], lauvenburg = ["Lauvenburg"],
	auferstehung = ["Auferstehungskirche"], eko_haus = ["EKO-Haus", "Haus der Japanischen Kultur"], brueckenschloss = ["Brückenschlösschen"],
	philippus = ["Philippuskirche"], maria_hilfe = ["St. Maria Hilfe der Christen"], heerdt_water_tower = ["Wasserturm Heerdt"], prinzenpark = ["Prinzenpark"], heiligenhaus = ["Heiligenhäuschen Oberkassel"],
	uerdingen_peter = ["St. Peter Uerdingen"], haus_zum_haus = ["Haus zum Haus Ratingen", "Wasserburg Haus zum Haus"], obertor = ["Obertor Neuss", "Clemens Sels Museum"], trinsenturm = ["Trinsenturm Ratingen"], peter_paul = ["St. Peter und Paul Ratingen", "Pfarrkirche St. Peter und Paul"], suitbertus = ["St. Suitbertus Kaiserswerth", "Basilika St. Suitbertus"], zollhaus = ["Altes Zollhaus Kaiserswerth", "Zollhaus Kaiserswerth"],
	stephanus = ["St. Stephanus Lank", "Sankt Stephanus"], nikolaus = ["St. Nikolaus Osterath", "Sankt Nikolaus"], lank_water_tower = ["Wasserturm Lank", "Lanker Wasserturm"],
	boehler_tower = ["Wasserturm Böhler", "Böhler-Stahlwerk"], myriameterstein = ["Myriameterstein"],
	friedhof_heerdt = ["Friedhofskapelle Heerdt"], moschee = ["Moschee Hansaallee", "Beyazit-Moschee"],
	durchdringung = ["Durchdringung"], anker = ["Admiralsanker"], goldstapel = ["First Appearance, Second Thoughts"], schutzsegel = ["Schutzsegel"], amboss = ["Amboß-Denkmal"], figuren = ["Figuren vor Block"],
}


const BEYOND := ["Weckhoven", "Wedau", "Norf", "Heidhausen", "Krefeld-Hüls", "Rheinhausen"]      # districts with an outline here but no street
const NAMED := "res://city/places.json"
static var _spots := []       # [plain name, name, lat, lon] of parks, lakes, castles and so on, see tools/places.py

static func _load_spots() -> void:
	if not _spots.is_empty() or not FileAccess.file_exists(NAMED): return
	for p: Array in JSON.parse_string(FileAccess.get_file_as_string(NAMED)):
		_spots.append([_plain(p[0]), p[0], p[1], p[2]])


## Where the park, lake, castle … of this plain name is; INF when there is none. Not `whole`: a part of the name will do.
static func _spot(want: String, whole: bool) -> Vector2:
	_load_spots()
	var far := Vector2.INF
	for p: Array in _spots:
		if p[0] == want or not whole and p[0].begins_with(want):
			return project(p[2], p[3])
		if not whole and far == Vector2.INF and want in p[0]: far = project(p[2], p[3])
	return far


var _known := []        # [plain name, name] of all that can be typed, the well-known first

## Up to `count` places whose name begins with the text, then those that have it somewhere inside.
func suggest(text: String, count: int) -> PackedStringArray:
	var want := _plain(text.strip_edges())
	var out := PackedStringArray()
	if want.length() < 2 or "," in text: return out
	if _known.is_empty():
		_load_spots()
		var all: Array = districts.map(func(d: Array) -> String: return d[1]).filter(func(n: String) -> bool: return not ("bezirk" in n or "Kreis" in n or "/" in n or n in BEYOND)) + PLACES.keys()
		for id: String in SIGHTS: all.append_array(SIGHTS[id])
		all.append_array(_spots.map(func(p: Array) -> String: return p[1]))
		var ridden := {}
		for i in sa.size():
			if sride[i] == 1 and wname[sway[i]] >= 0: ridden[wname[sway[i]]] = true
		for i: int in ridden: all.append(names[i])
		var seen := {}
		for n: String in all:
			var key := _plain(n)
			if key != "" and not seen.has(key):
				seen[key] = true
				_known.append([key, n])
	var later := PackedStringArray()
	for k: Array in _known:
		var at: int = k[0].find(want)
		if at == 0:
			out.append(k[1])
			if out.size() == count: return out
		elif at > 0 and want.length() > 2 and later.size() < count: later.append(k[1])
	for n in later:
		if out.size() < count: out.append(n)
	return out


static func _plain(t: String) -> String:
	return t.to_lower().replace("straße", "str").replace("strasse", "str").replace("str.", "str").replace("ß", "ss").replace("ä", "ae").replace("ö", "oe").replace("ü", "ue").replace("-", "").replace(" ", "")


## Where to start in a district: on a named street in the thick of its streets, not on a bridge or in a field.
func _heart(d: Array) -> int:
	var spots := PackedInt32Array()
	var cells := {}
	for s in inside(d[2]):
		if sride[s] == 1 and wname[sway[s]] >= 0 and name_of(s) != "" and kinds[kind[sway[s]]] in ["residential", "living_street", "tertiary", "unclassified"] and not has_flag(s, BRIDGE | TUNNEL):
			var p := flat(sa[s])
			if first[sa[s] + 1] > first[sa[s]] and Geometry2D.is_point_in_polygon(p, d[3]):
				spots.append(sa[s])
				var c := Vector2i((p / 150.0).floor())
				cells[c] = cells.get(c, 0) + 1
	var best := -1
	var most := -1
	for n in spots:
		var c := Vector2i((flat(n) / 150.0).floor())
		var count := 0
		for x in range(-1, 2):
			for y in range(-1, 2):
				count += cells.get(c + Vector2i(x, y), 0)
		if count > most:
			most = count
			best = n
	return best if best >= 0 else start_near(d[2].get_center())


func start_near(p: Vector2) -> int:
	for reach in [60.0, 250.0, 900.0]:
		var best := -1
		var far: float = reach
		for s in inside(Rect2(p, Vector2.ZERO).grow(reach)):
			if sride[s] == 1:
				for n in [sa[s], sb[s]]:
					if flat(n).distance_to(p) < far and first[n + 1] > first[n]:
						far = flat(n).distance_to(p)
						best = n
		if best >= 0:
			return best
	return -1
