class_name Houses extends RefCounted
## Buildings that look like what they are. Turns measured houses (roof triangles and wall outlines)
## and houses from OpenStreetMap (an outline and a height) into one mesh per chunk.
## The mesh is cheap; most of the look is drawn by shaders/facade.gdshader:
##   COLOR.rgb  paint, COLOR.a  (Look + 32 * Bit) / 255 (1.0: a plain old wall as OsmLand builds it)
##   walls:  UV metres along / up the wall, UV2 width and height up to the eaves and more, see _pack
##   roofs:  UV.x, UV.y, UV2.x metres to the three sides of the triangle (large where no line is wanted)
##   CUSTOM0-3.r  the four bytes of _skin: colour of frames and stucco, windows side by side, their width, traits
## What photographs tell about a house (or its street) comes from city/facades.json, made by tools/build_facades.py.

enum Use {HOME, FLATS, OFFICE, SHOP, WORKS, CHURCH, SCHOOL, GARAGE, HOTEL, HOSPITAL, STATION, CULTURE}
enum Look {PLAIN, TILES, FLAT, SHEET, AWNING, WINDOW, RAIL, GLASS_ROOF, GLASS_WALL, DECKS, HOME, GRAND, POSTWAR, MODERN, RIBBON, CURTAIN, SHOP, WORKS, CHURCH, SCHOOL, GARAGE, HOTEL, HOSPITAL, STATION, CULTURE, BRICKWORK, VILLAGE, TANK, HALL, HUT, BOX, PAVILION}
enum Bit {BRICK = 1, BLANK = 2, FRONT = 4, DOOR = 8, SHOPFRONT = 16}     # the first three travel in the colour
## The same numbers as in tools/build_facades.py. The shader sees the first eight bits.
enum Trait {GROUND = 7, ARCHED = 8, SHUTTERS = 16, TIMBER = 64, STONE = 128, BRICK = 256, GABLE = 512, GABLE_AT = 4096, BAY = 16384, BALCONY = 131072, DORMERS = 524288, GARDEN = 1048576, KNOWN = 2097152, GLAZED = 4194304, MANSARD = 8388608}
enum Gable {NONE, POINTED, CURVED, STEPPED, ROUND, BROAD}
enum Sign {PLAIN, PHARMACY, FOOD, BAKERY, HOTEL, SHOP, BANK, HEALTH, CULTURE}

const BRICKS := [Color("9c5a47"), Color("8a4e42"), Color("a86d55"), Color("7a473d"), Color("946053")]
const PAINT := {
	Look.HOME: [Color("f1ecdf"), Color("e6dcc6"), Color("f4f2ec"), Color("dcd6ca"), Color("ead9b4"), Color("d3d6d6")],
	Look.GRAND: [Color("f0e5cc"), Color("f5f1e6"), Color("e3cfa6"), Color("d3dacb"), Color("cfd8de"), Color("e8cdbb"), Color("e6e0d4"), Color("d9bd96")],
	Look.POSTWAR: [Color("e8e2d3"), Color("d9d0bd"), Color("dcdcd8"), Color("e6d7b0"), Color("c9cdca")],
	Look.MODERN: [Color("f3f2ee"), Color("e4e2dc"), Color("d2d0ca")],
	Look.RIBBON: [Color("d6d5cf"), Color("bfc3c7"), Color("cdbfa8"), Color("e4e3de")],
	Look.CURTAIN: [Color("8d97a0"), Color("6e7a86"), Color("a7adb0")],
	Look.SHOP: [Color("e6e2d8"), Color("cfcfca"), Color("d9cbb0")],
	Look.WORKS: [Color("b7c1c8"), Color("9eabb2"), Color("cbc8be"), Color("a3b3a6"), Color("8ea6b8")],
	Look.CHURCH: [Color("cdbf9f"), Color("b8a98a"), Color("c4bcae")],
	Look.SCHOOL: [Color("e9e1cc"), Color("dcd9d0"), Color("d8c49c")],
	Look.GARAGE: [Color("dad8d2"), Color("c5c4be"), Color("e4dccb")],
	Look.HOTEL: [Color("efe6d2"), Color("e2d2b4"), Color("dfe0de")],
	Look.HOSPITAL: [Color("f2f2ee"), Color("e2e6e6")],
	Look.STATION: [Color("d8c8a6"), Color("cfc9bd")],
	Look.CULTURE: [Color("d8ceb8"), Color("c9c6bf"), Color("ddd9d0")],
	Look.BRICKWORK: BRICKS,
	Look.VILLAGE: [Color("f6f4ee"), Color("f2ecdc"), Color("efe6d0")],
	Look.DECKS: [Color("c9c8c2"), Color("b9bab8"), Color("d6d3ca")],
	Look.HUT: [Color("8a5f3f"), Color("6f4d36"), Color("a57a50"), Color("5f7a58"), Color("e2dccb"), Color("7d6a58"), Color("9c4f3c")],
	Look.BOX: [Color("e2ded3"), Color("d3d1ca"), Color("c6c8c6"), Color("e8e2d2")],
	Look.PAVILION: [Color("e9e7e0"), Color("6b737b"), Color("d5cdbd"), Color("4f5a62")]}
## How many of a hundred houses are brick.
const BRICK_SHARE := {Look.HOME: 50, Look.POSTWAR: 30, Look.MODERN: 25, Look.GRAND: 10, Look.WORKS: 25, Look.CHURCH: 65, Look.SCHOOL: 45, Look.STATION: 55, Look.GARAGE: 15, Look.SHOP: 20, Look.CULTURE: 15, Look.BOX: 12, Look.VILLAGE: 45}
const TILE := [Color("b4553f"), Color("a2493a"), Color("8a4436"), Color("6f4c43"), Color("4d5260"), Color("5b606b")]
const SLATE := [Color("4d5260"), Color("5b606b"), Color("474b55"), Color("6a5550")]
const GRAVEL := [Color("bcbcb6"), Color("adafb0"), Color("c8c7c0")]
const TRIM := [Color("b24a40"), Color("3f7a5a"), Color("3d5f8f"), Color("c98b3a"), Color("6b4a63"), Color("d8d2c4")]
const STOREY := {Look.HOME: 2.75, Look.GRAND: 3.7, Look.POSTWAR: 2.85, Look.MODERN: 3.0, Look.RIBBON: 3.5, Look.CURTAIN: 3.7, Look.SHOP: 3.9, Look.WORKS: 5.0, Look.CHURCH: 12.0,
	Look.SCHOOL: 3.6, Look.GARAGE: 2.8, Look.HOTEL: 3.2, Look.HOSPITAL: 3.6, Look.STATION: 4.8, Look.CULTURE: 5.0, Look.BRICKWORK: 3.1, Look.VILLAGE: 2.7, Look.DECKS: 2.9, Look.HUT: 2.6, Look.BOX: 12.0, Look.PAVILION: 4.5}
## The left half of a gable from the eaves to the top: half widths and heights, of 1. In steps from below.
const GABLES := {
	Gable.POINTED: [Vector2(1.0, 0.0), Vector2(1.0, 0.16), Vector2(0.0, 1.0)],
	Gable.CURVED: [Vector2(1.0, 0.0), Vector2(1.0, 0.22), Vector2(0.84, 0.34), Vector2(0.78, 0.54), Vector2(0.56, 0.66), Vector2(0.48, 0.84), Vector2(0.26, 0.97), Vector2(0.0, 1.0)],
	Gable.STEPPED: [Vector2(1.0, 0.0), Vector2(1.0, 0.3), Vector2(0.72, 0.3), Vector2(0.72, 0.56), Vector2(0.45, 0.56), Vector2(0.45, 0.8), Vector2(0.2, 0.8), Vector2(0.2, 1.0), Vector2(0.0, 1.0)],
	Gable.ROUND: [Vector2(1.0, 0.0), Vector2(1.0, 0.3), Vector2(0.92, 0.55), Vector2(0.7, 0.8), Vector2(0.38, 0.95), Vector2(0.0, 1.0)],
	Gable.BROAD: [Vector2(1.0, 0.0), Vector2(1.0, 0.64), Vector2(0.5, 1.0), Vector2(0.0, 1.0)]}
const FACTS := "res://city/facades.json"
const LOOKS := "res://city/looks.bin"
## Houses that somebody compared with a photograph: id -> what facts() says of others. The parts of a castle take after one
## of them, see BY_HAND in tools/build_looks.py.
const BY_HAND := {
	217337254935810: [Look.BRICKWORK, "8d7566", "efece4", Trait.KNOWN | Trait.BRICK, "4f4846"],                            # Schloss Heltorf
	123298560572848: [Look.VILLAGE, "e8a08c", "e6dcd4", Trait.KNOWN | Trait.SHUTTERS * 2, "50545f"],                      # Schloss Kalkum
	243407084644660: [Look.GRAND, "ecd896", "f8f5ea", Trait.KNOWN | Trait.DORMERS, "474b55"],                              # Schloss Pesch
	66874641208693: [Look.GRAND, "f0f0ec", "ffffff", Trait.KNOWN | Trait.DORMERS | Trait.GABLE * 4 | Trait.GABLE_AT | Trait.BAY * 2 | 4, "a8503c", 4],     # corner of Belsenplatz
	220534431488331: [Look.CHURCH, "6b4a3c", "a58a72", Trait.KNOWN | Trait.BRICK | Trait.ARCHED, "8f9d96"],                # St. Stephanus, Lank
	273322529342460: [Look.CHURCH, "f0efea", "fbfaf6", Trait.KNOWN | Trait.SHUTTERS, "50545f"],                            # Hubertuskapelle, Angermund
	112643558375008: [Look.CHURCH, "f3f1ea", "fbfaf6", Trait.KNOWN | Trait.SHUTTERS, "7a4f3e"],                            # Christ Church, Nordpark
	13327157689560: [Look.CURTAIN, "dfe6ea", "f4f6f7", Trait.KNOWN, "00000000"],                                                    # pavilion on the harbour
	235048383702603: [Look.RIBBON, "eef0ee", "f7f8f6", Trait.KNOWN, "00000000"],                                          # Vodafone campus, Heerdter Lohweg
	215857828999965: [Look.RIBBON, "eef0ee", "f7f8f6", Trait.KNOWN, "00000000"],                                          # and its round tower
	219746778943081: [Look.POSTWAR, "eceae4", "f7f6f2", Trait.KNOWN, "8d9196"],                                           # opposite the bunker church
	49014218900894: [Look.VILLAGE, "f4f1e8", "f4f1e8", Trait.KNOWN | Trait.TIMBER, "b0563f"],                              # Hölender Weg
	239950669752615: [Look.BOX, "7f6050", "a08a78", Trait.KNOWN | Trait.BRICK, "00000000"],                                # the old mill of Kaiserswerth
	215828953876063: [Look.HOTEL, "665752", "8d807a", Trait.KNOWN, "8d9196"],                                              # hotel at the Seestern
	104052201550896: [Look.HOTEL, "3d3e44", "4a4d55", Trait.KNOWN, "8d9196"]}                                            # the dark tower beside it
const GONE := [174545670386802]    # a mast-like box at the Niederkassel junction that the city's newer model does not have
const NEAR := 30.0                 # houses further from a street get no balconies and such
const NONE := 99.0
const GREENHOUSE := 310012740
const FREE_WALLS := [510091700, 510091750]
const TOWN_WALLS := [510071400, 510071500]
const HUTS := [310011310, 310011311, 310011312, 310011313]     # summer houses
const CANOPIES := [510091610, 510091611]      # roofs on posts in the survey: filling stations, carports

## One wall while the chunk is being built.
class Wall:
	var a: Vector2                 # seen from outside a is on the right and b on the left
	var b: Vector2
	var out: Vector2
	var wide := 0.0
	var foot := 0.0
	var top := 0.0                 # highest point
	var eave := 0.0                # full width up to here
	var gable := false
	var shape := PackedVector2Array()   # metres along and absolute height, if not a rectangle
	var bits := 0
	var open := true               # nobody has built right in front of it
	var front := false
	var run := 0.0                 # width of the front it is a piece of, for bent and round fronts
	var from := 0.0                # where in that front it begins
	var set_back := 0.0            # room for a garden before the street begins
	var pierced := false           # a street passes through it

class House:
	var id := 0
	var like := 0                  # the house whose luck it shares, itself for most
	var use := 0
	var look := 0
	var ring: PackedVector2Array
	var box: Rect2
	var area := 0.0
	var ground := 0.0              # footprint mean during construction, then floor level
	var low := 0.0                 # lowest ground around it
	var under := 0.0               # nothing of the roof is lower than this
	var walls: Array[Wall] = []
	var roof := PackedVector3Array()
	var tight := 0                 # walls shared with a neighbour
	var near := true               # near a street
	var paint := Color.WHITE
	var tiles := Color.WHITE
	var brick := false
	var storey := 3.0
	var seed := 0                  # 0..31, for the shader
	var topped := false            # has its gable
	var trim := Color.WHITE
	var traits := 0                # see Trait
	var columns := 0               # windows side by side on a front `across` metres wide, 0: as usual for the style
	var across := 0.0
	var pane := 0.0                # width of a window in metres, 0: as usual
	var panels := false            # a free wall high enough for a noise barrier
	var squat := false               # windows broader than high
	var measured := false          # storeys were counted, not guessed
	var given: Dictionary

class Mesher:
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var c := PackedColorArray()
	var a := PackedVector2Array()
	var b := PackedVector2Array()
	var i := PackedInt32Array()
	var t := PackedInt32Array()
	var skin := 0                  # of the house at work: trim and traits in four bytes

	func put(p: Vector3, normal: Vector3, colour: Color, uv: Vector2, size: Vector2) -> void:
		v.append(p)
		n.append(normal)
		c.append(colour)
		a.append(uv)
		b.append(size)
		t.append(skin)

	## Corners clockwise as seen from the front, the first at the bottom.
	func quad(p0: Vector3, p1: Vector3, p2: Vector3, p3: Vector3, normal: Vector3, colour: Color, size := Vector2.ZERO) -> void:
		var k := v.size()
		put(p0, normal, colour, Vector2.ZERO, size)
		put(p1, normal, colour, Vector2(size.x, 0), size)
		put(p2, normal, colour, size, size)
		put(p3, normal, colour, Vector2(0, size.y), size)
		i.append_array([k, k + 1, k + 2, k, k + 2, k + 3])

	func arrays() -> Array:
		if v.is_empty():
			return []
		var out := []
		out.resize(Mesh.ARRAY_MAX)
		out[Mesh.ARRAY_VERTEX] = v
		out[Mesh.ARRAY_NORMAL] = n
		out[Mesh.ARRAY_COLOR] = c
		out[Mesh.ARRAY_TEX_UV] = a
		out[Mesh.ARRAY_TEX_UV2] = b
		# the compatibility renderer passes on only the first byte of four, so each byte gets an array of its own
		var bytes := t.to_byte_array()
		for k in 4:
			out[Mesh.ARRAY_CUSTOM0 + k] = bytes
			bytes = bytes.slice(1)
			bytes.append(0)
		out[Mesh.ARRAY_INDEX] = i
		return out


static var _facts := {}
static var _read := false
static var _look_ids := PackedInt64Array()        # sorted; what follows goes with it
static var _look_hosts := PackedInt32Array()
static var _looks := PackedByteArray()            # all looks, then the storeys of all
static var _lock := Mutex.new()


## What is known of the houses: id -> [Look, wall, trim, traits, roof, storeys, windows side by side, metres of the front
## they stand on, width of a window in metres (negative: broader than high)]. 0 where the last four are not known.
## Any thread may ask; empty without the file.
static func facts() -> Dictionary:
	_lock.lock()
	if not _read:
		if FileAccess.file_exists(FACTS):
			var all: Variant = JSON.parse_string(FileAccess.get_file_as_string(FACTS))
			if all is Dictionary and all.get("version") == 1.0:
				for id: String in all.houses:
					var f: Array = all.houses[id]
					_facts[id.to_int()] = [int(f[0]), Color(f[1]), Color(f[2]), int(f[3]), Color(f[4]),
						int(f[5]) if f.size() > 5 else 0, int(f[6]) if f.size() > 8 else 0, float(f[7]) if f.size() > 8 else 0.0, float(f[8]) if f.size() > 8 else 0.0]
		for table: Dictionary in [BY_HAND, HousesWest.BY_HAND]:
			for id: int in table:
				var f: Array = table[id]
				_facts[id] = [f[0], Color(f[1]), Color(f[2]), f[3], Color(f[4]), f[5] if f.size() > 5 else 0, 0, 0.0, 0.0]
		for id: int in HousesWest.STEELWORKS:
			_facts[id] = [Look.WORKS, Color("9d5240").darkened(pick(id, 9, 5) * 0.03), Color("d8d2c4"), Trait.KNOWN | Trait.BRICK | Trait.ARCHED, Color("b9bcbf"), 0, 0, 0.0, 0.0]
		if FileAccess.file_exists(LOOKS):
			var b := FileAccess.get_file_as_bytes(LOOKS)
			var n := b.decode_u32(4) if b.size() > 8 and b.slice(0, 4).get_string_from_ascii() == "LOOK" else 0
			if b.size() == 8 + n * 14:
				_look_ids = b.slice(8, 8 + n * 8).to_int64_array()
				_look_hosts = b.slice(8 + n * 8, 8 + n * 12).to_int32_array()
				_looks = b.slice(8 + n * 12)
				for id: int in HousesWest.STEELWORKS:
					var i := _look_ids.bsearch(id)
					if i < n and _look_ids[i] == id: _looks[i] = 0
		_read = true
	var out := _facts
	_lock.unlock()
	return out                         # never changed once it has been read


## What tools/build_looks.py found out: (Look or 0, storeys or 0), and the id of the house it takes after.
static func looks(id: int) -> Array:
	facts()
	var i := _look_ids.bsearch(id)
	if i >= _look_ids.size() or _look_ids[i] != id:
		return [0, 0, id]
	var host := _look_hosts[i]
	return [_looks[i], _looks[_look_ids.size() + i], id if host < 0 else _look_ids[host]]


## Runs on a worker thread. `houses`, `garden_walls` and `pois` as in the contract with the City data;
## to_local takes their coordinates to those of the chunk, height.call(x, z) is the ground in the chunk.
## streets: optional, [a, b] pairs in the same coordinates as the houses. With them doors, shop windows
## and signs look at the street; without, a house takes its longest free wall for the front.
## Returns {arrays, signs = [[text, position, turn, Sign, height of the letters in metres], ...]}.
static func build(houses: Array, garden_walls: Array, pois: Array, to_local: Transform3D, height: Callable, streets := []) -> Dictionary:
	var all: Array[House] = []
	for h: Dictionary in houses:
		var house := _take(h, to_local, height)
		if house:
			all.append(house)
	var grid := {}
	for h in all:
		var c0 := Vector2i((h.box.position / 16.0).floor())
		var c1 := Vector2i((h.box.end / 16.0).floor())
		for x in range(c0.x, c1.x + 1):
			for y in range(c0.y, c1.y + 1):
				grid.get_or_add(Vector2i(x, y), []).append(h)
	var ways := PackedVector2Array()
	for s in streets:
		for p: Vector2 in s:
			var q := to_local * Vector3(p.x, 0, p.y)
			ways.append(Vector2(q.x, q.z))
	for h in all:
		if h.given.get("walls") is Array and h.given.get("roof") is PackedVector3Array:
			_measured(h, to_local, height)
		else:
			_guessed(h, grid)
	var known := facts()
	for h in all:
		_look_around(h, grid)
		_join(h)
		_find_front(h, ways)
		if h.given.has("entry_y"):
			h.ground = (to_local * Vector3(0, h.given.entry_y, 0)).y
		else:
			_set_floor(h, height)
		_dress(h, known)
		_pierce(h, to_local)
	var m := Mesher.new()
	var signs := _name(pois, all, grid, to_local)
	for h in all:
		if h.given.get("code", 0) in CANOPIES:
			_canopy(m, h, to_local, grid)
			continue
		_emit(m, h)
		for w in h.walls: _close_up(m, h, w, grid)
		_line_gates(m, h, to_local)
	m.skin = 0
	for w in garden_walls:
		_garden_wall(m, w, to_local, height)
	return {arrays = m.arrays(), signs = signs}


## What the tags of a building in OpenStreetMap say about its use. area in square metres.
static func use_of(tags: Dictionary, area := 100.0) -> int:
	var kind: String = tags.get("building", "yes")
	var amenity: String = tags.get("amenity", "")
	if kind in ["church", "chapel", "cathedral", "temple", "mosque", "synagogue", "monastery"] or amenity == "place_of_worship": return Use.CHURCH
	if kind in ["school", "kindergarten", "university", "college"] or amenity in ["school", "kindergarten", "university", "college"]: return Use.SCHOOL
	if kind == "hospital" or amenity in ["hospital", "clinic"]: return Use.HOSPITAL
	if kind == "hotel" or tags.get("tourism", "") in ["hotel", "hostel"]: return Use.HOTEL
	if kind in ["train_station", "transportation"] or tags.get("railway", "") == "station": return Use.STATION
	if kind in ["civic", "public", "museum", "theatre", "townhall", "sports_hall", "community_centre", "pavilion", "stadium"] or tags.get("tourism", "") == "museum" or amenity in ["theatre", "townhall", "library", "community_centre", "cinema"]: return Use.CULTURE
	if kind in ["garage", "garages", "carport", "shed", "hut", "roof", "service", "annex", "parking"]: return Use.GARAGE if area < 400.0 else Use.WORKS
	if kind in ["industrial", "warehouse", "manufacture", "hangar", "barn", "farm_auxiliary", "construction"]: return Use.WORKS
	if kind in ["office", "commercial"]: return Use.OFFICE
	if kind in ["retail", "supermarket", "shop", "kiosk"]: return Use.SHOP
	if kind in ["apartments", "residential", "dormitory"]: return Use.FLATS
	if kind in ["house", "detached", "semidetached_house", "semi_detached", "terrace", "bungalow", "villa", "farm"]: return Use.HOME
	if area < 32.0: return Use.GARAGE
	var levels := str(tags.get("building:levels", "")).to_float()
	if levels >= 4.0: return Use.FLATS
	return Use.HOME if area < 170.0 else (Use.FLATS if area < 900.0 else Use.OFFICE)


## A number below `count` that stays the same for a house.
static func pick(id: int, salt: int, count: int) -> int:
	return (hash(Vector3i(id & 0xffffff, id >> 24, salt)) >> 3) % count


# --- reading the two kinds of houses

static func _take(h: Dictionary, to_local: Transform3D, height: Callable) -> House:
	var o := House.new()
	o.given = h
	o.id = int(h.id)
	o.like = o.id
	o.use = int(h.get("use", Use.HOME))
	for p: Vector2 in h.ring:
		if not p.is_finite():
			return null
		var q := to_local * Vector3(p.x, 0, p.y)
		o.ring.append(Vector2(q.x, q.z))
	if o.id in GONE or _heap(h):
		return null
	if o.ring.size() < 3 or h.get("code", 0) == 510069999 and absf(h.tall - 9.0) < 0.05 or h.get("code", 0) == 510099999 and absf(h.tall - 3.0) < 0.05:
		return null                    # pools, quays and the like that nobody has measured: 9 m or 3 m by default
	if Geometry2D.is_polygon_clockwise(o.ring):
		o.ring.reverse()
	o.box = Rect2(o.ring[0], Vector2.ZERO)
	o.low = INF
	for i in o.ring.size():
		var p := o.ring[i]
		o.box = o.box.expand(p)
		var y: float = height.call(p.x, p.y)
		o.low = minf(o.low, y)
		o.ground += y / o.ring.size()
		o.area += (p - o.ring[0]).cross(o.ring[(i + 1) % o.ring.size()] - o.ring[0]) / 2.0
	o.area = absf(o.area)
	return o if o.area > 0.5 and is_finite(o.ground) else null


## A "wall" that is nothing but a pointed lid on the ground.
static func _heap(h: Dictionary) -> bool:
	if h.get("code", 0) not in FREE_WALLS or not h.get("roof") is PackedVector3Array or h.ring.size() > 5 or h.tall < 1.2:
		return false
	for p: Vector3 in h.roof:
		if p.y < h.base + 0.3: return true
	return false


## Walls and roof as they were surveyed, set down on the ground of the chunk.
static func _measured(h: House, to_local: Transform3D, height: Callable) -> void:
	var base: float = h.given.get("base", 0.0)
	var level := (to_local * Vector3(h.given.ring[0].x, base, h.given.ring[0].y)).y
	var low_wall := false              # nobody has measured it; most are parapets
	if h.given.has("lifted"):          # stands on a bridge, not on the ground
		h.ground = level
		h.low = h.ground
	elif h.given.get("code", 0) in FREE_WALLS:
		low_wall = absf(h.given.tall - 3.0) < 0.05
		h.panels = level + h.given.tall - h.ground > 2.2
		h.ground = level               # its foot is the lowest ground along it, not the middle: the top must stay where it is
	elif h.given.get("code", 0) in CANOPIES:       # the same, as long as one can walk below
		var under := INF
		for p: Vector3 in h.given.roof: under = minf(under, p.y - base)
		h.ground = maxf(minf(level, h.ground), h.ground + minf(2.6 - under, 0.0))
	var set_down := to_local
	set_down.origin.y += h.ground - (to_local * Vector3(h.given.ring[0].x, base, h.given.ring[0].y)).y
	h.roof = set_down * (h.given.roof as PackedVector3Array)
	h.under = INF
	for p in h.roof:
		h.under = minf(h.under, p.y)
	# The low end of the Lörick café roof leaves 1.44 m for its windows.
	# Keep its ridge and raise the eaves and adjoining walls together.
	var cafe := h.id == 82104846080584 and h.under < h.ground + 2.4
	if cafe:
		_raise_eaves(h.roof, h.ground)
		h.under = h.ground + 2.4
	# some garages took the roof of the house beside them: 8 m on one side, 2 m on the other
	var lid := INF
	var parapet := func(p: Vector3) -> Vector3:
		return Vector3(p.x, minf(p.y, height.call(p.x, p.z) + 1.1), p.z)
	if low_wall:
		for i in h.roof.size(): h.roof[i] = parapet.call(h.roof[i])
	elif h.use == Use.GARAGE and h.area < 60.0 and h.under < h.ground + 3.4 and h.given.tall > 5.0 and h.given.get("code", 0) not in CANOPIES:
		lid = maxf(h.under, h.ground + 2.2) + 0.25
		for i in h.roof.size(): h.roof[i].y = minf(h.roof[i].y, lid)
	var blind: PackedByteArray = h.given.get("blind", PackedByteArray())
	for k in h.given.walls.size():
		var raw: PackedVector3Array = h.given.walls[k]
		if raw.size() < 3:
			continue
		var pts := set_down * raw
		if low_wall:
			for i in pts.size():
				if pts[i].y > h.ground + 1.0: pts[i] = parapet.call(pts[i])
		if lid < INF:
			for i in pts.size(): pts[i].y = minf(pts[i].y, lid)
		if cafe:
			_raise_eaves(pts, h.ground)
		var up := Vector3.ZERO             # the normal of the outline (Newell)
		for i in pts.size():
			up += (pts[i] - pts[0]).cross(pts[(i + 1) % pts.size()] - pts[0])
		var out := Vector2(up.x, up.z)
		if out.length() < 0.1 or not out.is_finite():
			continue
		var w := Wall.new()
		w.out = out.normalized()
		var d := Vector2(-w.out.y, w.out.x)
		var o := Vector2(pts[0].x, pts[0].z)
		var u0 := INF
		var u1 := -INF
		w.foot = INF
		w.top = -INF
		for p in pts:
			var u := (Vector2(p.x, p.z) - o).dot(d)
			u0 = minf(u0, u)
			u1 = maxf(u1, u)
			w.foot = minf(w.foot, p.y)
			w.top = maxf(w.top, p.y)
		w.wide = u1 - u0
		if w.wide < 0.02:
			continue
		w.a = o + d * u0
		w.b = o + d * u1
		if w.foot < h.ground + 1.0:        # the ground is never quite where the survey had it
			w.foot = minf(w.foot, h.low) - 0.6
		var flat := true
		w.eave = w.top
		for p in pts:
			var u := (Vector2(p.x, p.z) - o).dot(d) - u0
			var y := p.y
			if y < h.ground + 0.6:
				y = w.foot
			var end := u < 0.03 or u > w.wide - 0.03
			flat = flat and end and (y < w.foot + 0.03 or y > w.top - 0.03)
			w.shape.append(Vector2(u, y))
			if y > w.foot + 0.3:
				w.eave = minf(w.eave, y)
			if y > w.top - 0.05 and absf(u - w.wide / 2.0) < w.wide * 0.2:
				w.gable = true
		if flat and pts.size() == 4:
			w.shape.clear()
		elif w.top > w.eave + 0.4:
			var u2 := INF                  # a lower annex cuts into some walls: what counts is where most of it ends
			var u3 := -INF
			for p in w.shape:
				if p.y > w.top - 0.3:
					u2 = minf(u2, p.x)
					u3 = maxf(u3, p.x)
			if u3 - u2 > w.wide * (0.3 if u2 < 0.05 or u3 > w.wide - 0.05 else 0.6):      # a step at the end is no gable
				w.gable = false
				if w.top > w.eave + 1.5: w.eave = w.top
		w.gable = w.gable and w.eave < w.top - 0.4 and w.shape.size() > 0
		if k < blind.size() and blind[k] == 1:   # a fire wall above the neighbour
			w.bits |= Bit.BLANK
		h.walls.append(w)


static func _raise_eaves(points: PackedVector3Array, ground: float) -> void:
	for i in points.size():
		var y := points[i].y - ground
		if y > 1.0 and y < 4.5:
			points[i].y = ground + lerpf(2.4, 4.5, inverse_lerp(1.4375, 4.5, y))


## Walls straight up from the outline and a likely roof.
static func _guessed(h: House, grid: Dictionary) -> void:
	var n := h.ring.size()
	var g := h.given
	var levels: float = g.get("levels", 0.0)
	var shape: String = g.get("shape", "")
	if g.has("hip"):                   # as OsmLand writes them
		shape = "hipped" if g.hip else ("gabled" if g.ridge else "flat")
	var tall: float = g.get("tall", maxf(levels, 1.0) * 3.1 + 0.5)
	if shape == "":
		if h.use in [Use.HOME, Use.CHURCH, Use.HOTEL] or h.use in [Use.FLATS, Use.SCHOOL, Use.STATION] and tall < 19.0 and pick(h.id, 1, 100) < 75:
			shape = "gabled" if n == 4 else "mansard"
		else:
			shape = "flat"
	var pitched := shape != "flat" and h.area > 20.0
	if n != 4 and pitched:
		shape = "mansard"
	var r := h.ring.duplicate()
	var party := PackedByteArray()
	for i in n:
		var p := r[i]
		var q := r[(i + 1) % n]
		party.append(1 if _neighbour(h, (p + q) / 2.0 + (q - p).orthogonal().normalized() * 0.5, grid) else 0)
	var rise := 0.0
	var turn := false
	if n == 4 and pitched:
		var s0 := minf(r[0].distance_to(r[1]), r[2].distance_to(r[3]))
		var s1 := minf(r[1].distance_to(r[2]), r[3].distance_to(r[0]))
		turn = s0 < s1                 # the ridge follows the longer side,
		if party[0] + party[2] != party[1] + party[3]:
			turn = party[0] + party[2] > party[1] + party[3]   # in a row it follows the street
		rise = clampf((s0 if turn else s1) * 0.42, 1.0, 5.5) * (1.6 if h.use == Use.CHURCH else 1.0)
	elif pitched:
		rise = 2.6 if tall > 7.0 else 1.6
	var room := maxf(levels * 2.6, 2.3)
	rise = minf(rise, maxf(tall * 0.6, 1.0))
	var top := h.ground + maxf(tall - rise, minf(room, tall)) - (0.0 if pitched else 0.05)
	h.under = top
	var gables := [1, 3]
	if turn:
		r = PackedVector2Array([r[1], r[2], r[3], r[0]])
	for i in n:
		var w := Wall.new()
		w.a = r[i]
		w.b = r[(i + 1) % n]
		w.wide = w.a.distance_to(w.b)
		if w.wide < 0.02:
			continue
		w.out = (w.b - w.a).orthogonal().normalized()
		w.foot = h.low - 0.6
		w.top = top
		w.eave = top
		if n == 4 and shape == "gabled" and i in gables and pitched:
			w.top = top + rise
			w.gable = true
			w.shape = PackedVector2Array([Vector2(0, w.foot), Vector2(w.wide, w.foot), Vector2(w.wide, top), Vector2(w.wide / 2.0, w.top), Vector2(0, top)])
		h.walls.append(w)
	var up := func(p: Vector2, y: float) -> Vector3: return Vector3(p.x, y, p.y)
	var face := func(p: Array) -> void:         # corners in any order round the face
		for k in range(1, p.size() - 1):
			var t := [p[0], p[k], p[k + 1]]
			if (t[1] - t[0]).cross(t[2] - t[0]).y < 0.0: t = [t[0], t[2], t[1]]
			h.roof.append_array(PackedVector3Array(t))
	if not pitched:
		for i in Geometry2D.triangulate_polygon(r):
			h.roof.append(up.call(r[i], top))
		_turn_up(h.roof)
		return
	if n == 4 and shape != "mansard":
		var e0 := (r[3] + r[0]) / 2.0
		var e1 := (r[1] + r[2]) / 2.0
		var along := (e1 - e0).normalized()
		if shape != "gabled":
			var inset := minf(r[1].distance_to(r[2]), e0.distance_to(e1)) * 0.5 - 0.05
			e0 += along * inset
			e1 -= along * inset
		var over := 0.35
		var drop := rise / maxf(r[1].distance_to(r[2]) / 2.0, 0.1) * over
		var s := (r[1] - r[2]).normalized() * over
		var t0 := up.call(e0, top + rise) as Vector3
		var t1 := up.call(e1, top + rise) as Vector3
		var x0 := along * (0.0 if shape != "gabled" or party[3 if not turn else 0] else 0.3)
		var x1 := along * (0.0 if shape != "gabled" or party[1 if not turn else 2] else 0.3)
		t0 -= Vector3(x0.x, 0, x0.y)
		t1 += Vector3(x1.x, 0, x1.y)
		var c := [up.call(r[0] + s - x0, top - drop), up.call(r[1] + s + x1, top - drop), up.call(r[2] - s + x1, top - drop), up.call(r[3] - s - x0, top - drop)]
		face.call([c[0], c[1], t1, t0])
		face.call([c[2], c[3], t0, t1])
		if shape != "gabled":
			face.call([c[1], c[2], t1])
			face.call([c[3], c[0], t0])
		return
	# any other outline: a steep band all round and a flat lid
	for deep in [1.6, 1.0, 0.5]:
		var inner := PackedVector2Array()
		var good := true
		for i in n:
			var d0 := (r[i] - r[i - 1]).normalized()
			var d1 := (r[(i + 1) % n] - r[i]).normalized()
			var side := -(d0.orthogonal() + d1.orthogonal()).normalized()
			inner.append(r[i] + side * deep / maxf(side.dot(-d0.orthogonal()), 0.4))
		for i in n:
			var j := (i + 1) % n
			good = good and (inner[j] - inner[i]).dot(r[j] - r[i]) > 0.0
		var lid := Geometry2D.triangulate_polygon(inner) if good else PackedInt32Array()
		if lid.is_empty():
			continue
		var y := top + minf(rise, deep * 1.7)
		for i in n:
			var j := (i + 1) % n
			face.call([up.call(r[i], top), up.call(r[j], top), up.call(inner[j], y), up.call(inner[i], y)])
		var flat := PackedVector3Array()
		for i in lid:
			flat.append(up.call(inner[i], y))
		_turn_up(flat)
		h.roof.append_array(flat)
		return
	for i in Geometry2D.triangulate_polygon(r):
		h.roof.append(up.call(r[i], top))
	_turn_up(h.roof)


static func _turn_up(t: PackedVector3Array) -> void:
	for i in range(0, t.size() - 2, 3):
		if (t[i + 1] - t[i]).cross(t[i + 2] - t[i]).y < 0.0:
			var p := t[i + 1]
			t[i + 1] = t[i + 2]
			t[i + 2] = p


# --- what stands around it

static func _neighbour(h: House, p: Vector2, grid: Dictionary) -> House:
	for o: House in grid.get(Vector2i((p / 16.0).floor()), []):
		if o != h and o.box.has_point(p) and Geometry2D.is_point_in_polygon(p, o.ring):
			return o
	return null


## Walls against a neighbour have no windows, and those nobody can see are left out.
static func _look_around(h: House, grid: Dictionary) -> void:
	var kept: Array[Wall] = []
	for w in h.walls:
		var hits := 0
		var high := 0                  # neighbours that leave no room for windows above them
		var hidden := 0
		for f: float in [0.12, 0.5, 0.88]:
			var o := _neighbour(h, w.a.lerp(w.b, f) + w.out * 0.4, grid)
			if o:
				hits += 1
				if o.under - h.ground > (w.top - h.ground) * 0.6:
					high += 1
				if o.under > w.top - 0.05 and o.under < INF:
					hidden += 1
		if hidden == 3 and h.given.get("walls") is Array:
			continue                   # only surveyed neighbours are sure to be there as high as they say
		w.open = hits == 0
		if high > 1 or hits > 1 and w.top < h.ground + 5.0:
			w.bits |= Bit.BLANK
		elif w.wide > 2.5 and hits == 0:
			w.open = _neighbour(h, (w.a + w.b) / 2.0 + w.out * 4.0, grid) == null
		kept.append(w)
	h.walls = kept
	for i in h.ring.size():            # the survey pack has no walls between neighbours, so ask the outline
		var p := h.ring[i]
		var q := h.ring[(i + 1) % h.ring.size()]
		if p.distance_squared_to(q) > 9.0:
			var o := _neighbour(h, (p + q) / 2.0 + (q - p).orthogonal().normalized() * 0.4, grid)
			if o and o.under - h.ground > (h.under - h.ground) * 0.6:
				h.tight += 1


## Pieces of a bent or round front share their windows and have no ink lines between them.
static func _join(h: House) -> void:
	var starts := {}
	var ends := {}
	for w in h.walls:
		w.run = w.wide
		if not w.gable and w.top - w.eave < 0.6:
			starts[Vector2i((w.a * 20.0).round())] = w
			ends[Vector2i((w.b * 20.0).round())] = w
	var next := func(w: Wall) -> Wall:
		var o: Wall = starts.get(Vector2i((w.b * 20.0).round()))
		return o if o and not w.gable and w.top - w.eave < 0.6 and o != w and o.out.dot(w.out) > 0.88 and absf(o.eave - w.eave) < 0.6 and absf(o.foot - w.foot) < 1.5 and (o.bits ^ w.bits) & Bit.BLANK == 0 else null
	var done := {}
	for turn in 2:                     # first from the true beginnings, then full circles
		for w in h.walls:
			if done.has(w):
				continue
			if turn == 0:
				var before: Wall = ends.get(Vector2i((w.a * 20.0).round()))
				if before and next.call(before) == w:
					continue
			var row: Array[Wall] = []
			var x := w
			var wide := 0.0
			while x and not done.has(x):
				done[x] = true
				x.from = wide
				wide += x.wide
				row.append(x)
				x = next.call(x)
			for y in row: y.run = wide


static func _find_front(h: House, ways: PackedVector2Array) -> void:
	var mid := h.box.get_center()
	var reach := NEAR + h.box.size.length() / 2.0
	var close := PackedVector2Array()
	for i in range(0, ways.size() - 1, 2):
		if mid.distance_squared_to(Geometry2D.get_closest_point_to_segment(mid, ways[i], ways[i + 1])) < reach * reach:
			close.append(ways[i])
			close.append(ways[i + 1])
	h.near = ways.is_empty() or not close.is_empty()
	var best: Wall = null
	var most := 0.0
	for w in h.walls:
		if not w.open or w.run < 2.2 or w.wide < 0.4 or w.foot > h.ground + 1.0 or w.top < h.ground + 2.0:
			continue
		var score := w.wide
		if not close.is_empty():
			var p := (w.a + w.b) / 2.0
			var near := INF
			for i in range(0, close.size(), 2):
				var q := Geometry2D.get_closest_point_to_segment(p, close[i], close[i + 1]) - p
				if q.dot(w.out) > q.length() * 0.6:
					near = minf(near, q.length())
			if near > NEAR:
				continue
			w.front = true
			w.set_back = near - 9.0
			score = minf(w.wide, 12.0) + (NEAR - near) * 0.8
		if score > most:
			most = score
			best = w
	if best:
		for w in h.walls:
			if w == best or w.run > w.wide and w.run == best.run:
				w.front = true
				w.bits |= Bit.DOOR


## Keep the surveyed roof and the downhill foundation. Start the windows and doors
## at street level when the yard behind the house lies lower.
static func _set_floor(h: House, height: Callable) -> void:
	if not h.near or h.given.has("lifted") or h.given.get("code", 0) in CANOPIES:
		return
	var level := h.ground
	for w in h.walls:
		if not w.front or w.wide < 2.0 or w.eave < h.ground + 2.5:
			continue
		var p := (w.a + w.b) * 0.5
		var y: float = height.call(p.x, p.y)
		level = maxf(level, minf(y, w.eave - 2.5))
	# A retaining wall or bridge beside a house must not cost it a whole storey.
	h.ground = minf(level, h.ground + 1.8)


## The survey often calls both offices and silos commercial buildings.
## Use the same materials on near and distant meshes.
static func industrial(h: Dictionary, look := 0) -> Dictionary:
	var tank: bool = look == Look.TANK or look == 0 and h.industry == "tank"
	var paints := [Color("dcdfde"), Color("c4ccce"), Color("e9e7da"), Color("aab6bd")] if tank else PAINT[Look.WORKS]
	return {look = Look.TANK if tank else Look.HALL, paint = paints[pick(h.id, 4, paints.size())], tiles = GRAVEL[pick(h.id, 6, GRAVEL.size())]}


## The style of a house by what the survey says about it. tight: sides shared with a neighbour. `known` from looks().
static func style(use: int, code: int, eave: float, tall: float, area: float, tight: int, known: Array) -> int:
	if known[0]:
		return known[0]
	var luck := pick(known[2], 2, 100)
	if code == GREENHOUSE:
		return Look.GLASS_WALL
	if code in FREE_WALLS or code in TOWN_WALLS:
		return Look.BOX
	if code in HUTS and area < 75.0:
		return Look.HUT
	match use:
		Use.HOME, Use.FLATS:
			if use == Use.FLATS or eave > 9.5:
				return Look.MODERN if luck % 10 < 3 and eave > 6.0 else Look.POSTWAR
			return Look.BOX if area < 28.0 and tall < 4.0 else Look.HOME
		Use.WORKS: return Look.WORKS if eave < 10.0 else Look.HALL
		Use.OFFICE when tight > 0 and area < 520.0 and eave > 8.0 and eave < 21.0: return Look.MODERN     # a surgery or a law firm in a town house
		Use.OFFICE: return Look.CURTAIN if eave > 26.0 and luck < 75 or luck < 30 else Look.RIBBON
		Use.SHOP: return Look.SHOP if eave < 8.5 else Look.POSTWAR
		Use.GARAGE: return Look.GARAGE if eave < 5.0 else Look.BOX
	return {Use.CHURCH: Look.CHURCH, Use.SCHOOL: Look.SCHOOL, Use.HOTEL: Look.HOTEL, Use.HOSPITAL: Look.HOSPITAL, Use.STATION: Look.STATION, Use.CULTURE: Look.CULTURE}.get(use, Look.HOME)


## Chooses style and paint.
static func _dress(h: House, facts_of: Dictionary) -> void:
	var known := looks(h.id)
	h.like = known[2]
	var fact: Array = facts_of.get(h.id, facts_of.get(h.like, []))
	if known[0] in [Look.TANK, Look.HALL] or known[0] == 0 and fact.is_empty() and h.given.get("industry", "") != "":
		var finish := industrial(h.given, known[0])
		h.look = finish.look
		h.paint = finish.paint if fact.is_empty() or h.look == Look.TANK else fact[1]
		h.tiles = finish.tiles
		h.seed = pick(h.id, 7, 32)
		return
	var eave := 0.0
	var high := h.under
	for w in h.walls:
		if w.wide > 2.0:
			eave = maxf(eave, w.eave - h.ground)
	for p in h.roof:
		high = maxf(high, p.y)
	if eave == 0.0:
		eave = maxf(h.under - h.ground, 2.5)
	h.look = style(h.use, h.given.get("code", 0), eave, high - h.ground, h.area, h.tight, known)
	var taken := h.look                # an annex takes the paint of its house, not the style
	if h.like != h.id and h.look == Look.BOX:
		taken = looks(h.like)[0]
		if taken in [0, Look.BOX]: taken = Look.POSTWAR
	h.brick = pick(h.like, 3, 100) < int(BRICK_SHARE.get(taken, 0))
	var paints: Array = BRICKS if h.brick else PAINT.get(taken, PAINT[Look.WORKS])
	h.paint = paints[pick(h.like, 4, paints.size())]
	h.paint = h.paint.lightened(0.05) if pick(h.like, 5, 2) else h.paint
	var sloping := 0.0                 # by area: one slanting corner does not make a pitched roof
	var whole := 0.001
	for i in range(0, h.roof.size() - 2, 3):
		var c: Vector3 = (h.roof[i + 1] - h.roof[i]).cross(h.roof[i + 2] - h.roof[i])
		var part := absf(c.y)
		whole += part
		if part < 0.95 * c.length():
			sloping += part
	var steep := sloping > 0.12 * whole
	var covers: Array = SLATE if h.look == Look.GRAND or h.look == Look.CHURCH else TILE
	if not steep:
		covers = GRAVEL
	elif h.look == Look.WORKS:
		covers = PAINT[Look.WORKS]
	h.tiles = covers[pick(h.like, 6, covers.size())]
	if h.given.get("wall") is Color:
		h.paint = h.given.wall
		h.brick = h.brick and h.paint.r > h.paint.b * 1.35 and h.paint.v < 0.85
	for key in ["roof", "roof_colour"]:
		if h.given.get(key) is Color:
			h.tiles = h.given[key]
	h.trim = h.paint.lerp(Color.WHITE, 0.62 if h.brick else 0.55)
	if fact.is_empty():
		h.traits = _likely(h, eave)
	else:
		if known[0] == 0: h.look = fact[0]
		h.traits = fact[3]
		h.brick = h.traits & Trait.BRICK != 0
		if not h.given.get("wall") is Color: h.paint = fact[1]
		h.trim = fact[2]
		if steep and fact[4].a > 0.0: h.tiles = fact[4]
		h.columns = fact[6]
		h.across = fact[7]
		h.pane = absf(fact[8])
		h.squat = fact[8] < 0.0
		if h.look == Look.GRAND and fact[0] != Look.GRAND:
			h.traits = h.traits & (Trait.GROUND | Trait.BRICK) | Trait.DORMERS | (Trait.ARCHED if pick(h.like, 15, 3) == 0 else 0)
			h.squat = false
		if h.look == Look.CULTURE and fact[0] != Look.CULTURE:      # tall windows between piers
			h.squat = false
			h.pane = 0.0
			if h.columns and h.across / h.columns > 4.0: h.columns = roundi(h.across / 3.2)
	if h.look == Look.GRAND and h.use == Use.OFFICE and not h.brick and h.traits & Trait.KNOWN == 0:
		h.traits |= Trait.STONE        # banks and stores of 1900 to 1930
	var normal: float = STOREY.get(h.look, 5.0)
	var levels: float = known[1] if known[1] else h.given.get("levels", 0.0)
	var count := maxf(roundf(eave / normal), 1.0)
	if levels >= 1.0 and absf(eave / levels - normal) < (1.0 if known[1] == 0 else 1.4):
		count = levels
	if not fact.is_empty() and h.like == h.id and fact[5] > 0 and eave / fact[5] > 2.2 and eave / fact[5] < 4.8:
		count = fact[5]
		h.measured = true
	h.storey = clampf(eave / count, 2.2, 12.6)
	if h.look in [Look.CHURCH, Look.GARAGE, Look.HUT, Look.BOX, Look.PAVILION]:
		h.storey = 12.6                # one storey, however tall
	h.storey = roundi(h.storey * 20.0) / 20.0
	h.seed = pick(h.like, 7, 32)
	if h.look == Look.PAVILION: h.brick = false
	if h.given.get("code", 0) in FREE_WALLS or h.given.get("code", 0) in TOWN_WALLS:
		h.brick = false
		h.paint = [Color("bdb8ae"), Color("cbc6bb"), Color("a9a59d")][pick(h.id, 4, 3)]
		h.traits = Trait.SHUTTERS      # concrete with a coping
		if h.panels:
			h.traits = Trait.ARCHED    # posts and panels
			h.paint = [Color("b4b8a6"), Color("a9a493"), Color("9fb0a4")][pick(h.id, 4, 3)]
		if h.given.code in TOWN_WALLS:
			h.traits = Trait.STONE
			h.paint = Color("a3927b")
			h.tiles = Color("8f8069")
		for w in h.walls: w.bits &= ~Bit.DOOR
	if h.look == Look.GARAGE:          # the doors are on one side
		for w in h.walls: w.front = w.front and w.bits & Bit.DOOR != 0
	if h.look == Look.SHOP or h.use == Use.SHOP and h.look not in [Look.BOX, Look.HUT, Look.PAVILION, Look.HALL]:
		for w in h.walls:
			if w.front and w.run > 3.0:
				w.bits |= Bit.SHOPFRONT
	elif h.traits & Trait.GLAZED:
		for w in h.walls:
			if w.bits & Bit.DOOR and w.run > 3.0: w.bits |= Bit.SHOPFRONT


## Traits for a house nobody has described.
static func _likely(h: House, eave: float) -> int:
	var luck := pick(h.like, 15, 100)
	if h.look == Look.CHURCH:          # pointed, round or plain windows
		var plain := 50 if h.area < 200.0 else 15
		return (Trait.STONE if not h.brick and luck % 3 else 0) | (Trait.SHUTTERS if luck < plain else (Trait.ARCHED if luck < plain + 38 else 0))
	if h.look == Look.VILLAGE:
		if luck < 30: h.brick = false
		return Trait.TIMBER if luck < 30 else (Trait.SHUTTERS * (1 + luck % 3) if luck < 65 else 0)
	if h.look != Look.GRAND:
		return 0
	var t := pick(h.like, 16, 6) if luck % 2 else 0
	if luck % 5 == 0: t |= Trait.ARCHED
	if luck < 45: t += Trait.GABLE * [1, 2, 2, 5, 5, 4][luck % 6] + Trait.GABLE_AT * pick(h.like, 17, 3)
	if pick(h.like, 18, 100) < 50: t += Trait.BAY * (1 + pick(h.like, 17, 3))
	if pick(h.like, 19, 100) < 40: t += Trait.BALCONY * (1 + pick(h.like, 20, 3))
	return t | Trait.DORMERS


# --- names of shops and such

static func _style(kind: String) -> int:
	match kind:
		"pharmacy", "chemist": return Sign.PHARMACY
		"restaurant", "cafe", "bar", "pub", "fast_food", "ice_cream", "biergarten", "food_court": return Sign.FOOD
		"bakery", "pastry", "confectionery": return Sign.BAKERY
		"hotel", "hostel", "guest_house", "apartment", "motel": return Sign.HOTEL
		"bank", "atm", "insurance", "post_office": return Sign.BANK
		"doctors", "dentist", "hospital", "clinic", "optician", "veterinary", "physiotherapist": return Sign.HEALTH
		"theatre", "cinema", "museum", "library", "arts_centre", "gallery", "school", "kindergarten", "place_of_worship", "townhall", "community_centre", "university", "college", "attraction": return Sign.CULTURE
		"", "company", "lawyer", "office": return Sign.PLAIN
	return Sign.SHOP


static func _name(pois: Array, all: Array[House], grid: Dictionary, to_local: Transform3D) -> Array:
	const MOST := 6                    # in one chunk
	var found := []
	for poi in pois:
		var text := str(poi[1]).strip_edges()
		if text == "" or str(poi[2]) in ["taxi", "parking", "parking_entrance", "bicycle_parking", "shelter", "bus_station", "artwork", "viewpoint", "information"]:
			continue
		var q := to_local * Vector3(poi[0].x, 0, poi[0].y)
		var p := Vector2(q.x, q.z)
		var home := _neighbour(null, p, grid)
		var near: Array = [home] if home else []
		if near.is_empty():
			if Landmarks.near(Rect2(poi[0], Vector2.ZERO)).any(func(id: String) -> bool: return Landmarks.site(id).rings.any(func(r: PackedVector2Array) -> bool: return Geometry2D.is_point_in_polygon(poi[0], r))): continue     # its house is a sight built by hand, not the neighbour
			for x in [-10.0, 0.0, 10.0]:
				for y in [-10.0, 0.0, 10.0]:
					for h in grid.get(Vector2i(((p + Vector2(x, y)) / 16.0).floor()), []):
						if h not in near: near.append(h)
		var best: Wall = null
		var owner: House = null
		var least := 1.0e9 if home else 15.0
		for h: House in near:
			if h.look in [Look.TANK, Look.GARAGE, Look.HUT, Look.BOX, Look.DECKS]: continue
			for w in h.walls:
				if w.bits & Bit.BLANK or not w.open or w.wide < 2.4 or w.foot > h.ground + 1.0 or w.top < h.ground + 2.4:
					continue
				var far := p.distance_to(Geometry2D.get_closest_point_to_segment(p, w.a, w.b)) + (0.0 if w.front else 12.0)
				if far < least:
					least = far
					best = w
					owner = h
		if best:
			found.append([least, text, str(poi[2]), p, best, owner])
	found.sort_custom(func(a, b): return a[0] < b[0] if a[0] != b[0] else a[1] < b[1])
	var signs := []
	var boxes := []                    # [middle, half width]
	for f in found:
		var w: Wall = f[4]
		var h: House = f[5]
		var style := _style(f[2])
		if style in [Sign.PHARMACY, Sign.FOOD, Sign.BAKERY, Sign.SHOP, Sign.BANK] and h.look not in [Look.CHURCH, Look.WORKS, Look.CURTAIN, Look.GARAGE] and w.top > h.ground + 3.5:
			for x in h.walls:
				if x == w or x.run > x.wide and x.run == w.run: x.bits |= Bit.SHOPFRONT
		if signs.size() >= MOST:
			continue
		var text: String = f[1]
		if text.length() > 26:
			text = text.left(25).strip_edges() + "…"
		var tall := clampf((w.wide - 0.8) / (text.length() * 0.6), 0.0, 0.5 if style != Sign.HOTEL else 0.6)
		if tall < 0.2:
			continue
		var half := text.length() * 0.6 * tall / 2.0 + 0.2
		var d := (w.b - w.a) / w.wide
		var at := clampf((f[3] - w.a).dot(d), half + 0.1, maxf(w.wide - half - 0.1, half + 0.1))
		var up := h.ground + minf(3.25, w.eave - h.ground - tall * 0.7)
		var place := Vector3()
		var fits := false
		for shift: float in [0.0, 1.0, -1.0]:
			var u := at + shift * (half * 2.0 + 0.4)
			if u < half or u > w.wide - half:
				continue
			var p := w.a + d * u + w.out * 0.2
			place = Vector3(p.x, up, p.y)
			fits = boxes.all(func(b): return place.distance_to(b[0]) > half + b[1])
			if fits: break
		if fits:
			boxes.append([place, half])
			signs.append([text, place, atan2(w.out.x, w.out.y), style, tall])
	return signs


# --- the mesh

static func _emit(m: Mesher, h: House) -> void:
	for w in h.walls:
		m.skin = _skin(h, w.run)
		if w.front: w.bits |= Bit.FRONT
		if h.brick: w.bits |= Bit.BRICK
		var paint := Color(h.paint, _alpha(h.look, w.bits))
		if h.look == Look.GLASS_WALL:
			paint = Color("8baebb")
			paint.a = _alpha(Look.GLASS_WALL)
		var rise := 0.0 if w.top < w.eave + 0.05 else (w.top - w.eave if w.gable else 0.5)
		var size := _pack(h, w.run, w.eave - h.ground, w.bits, rise) if h.look != Look.DECKS else Vector2(w.run, w.eave - h.ground)
		var out := Vector3(w.out.x, 0, w.out.y)
		if w.shape.is_empty():
			var k := m.v.size()
			for p: Vector2 in [Vector2(0, w.foot), Vector2(w.wide, w.foot), Vector2(w.wide, w.top), Vector2(0, w.top)]:
				var q := w.a if p.x == 0.0 else w.b
				m.put(Vector3(q.x, p.y, q.y), out, paint, Vector2(w.from + p.x, p.y - h.ground), size)
			m.i.append_array([k, k + 1, k + 2, k, k + 2, k + 3])
		else:
			var idx := Geometry2D.triangulate_polygon(w.shape)
			if idx.is_empty():
				for i in range(1, w.shape.size() - 1):
					idx.append_array([0, i, i + 1])
			var d := (w.b - w.a) / w.wide
			var k := m.v.size()
			for p in w.shape:
				var q := w.a + d * p.x
				m.put(Vector3(q.x, p.y, q.y), out, paint, Vector2(w.from + p.x, p.y - h.ground), size)
			for i in range(0, idx.size() - 2, 3):
				var turned := (w.shape[idx[i + 1]] - w.shape[idx[i]]).cross(w.shape[idx[i + 2]] - w.shape[idx[i]]) < 0.0
				m.i.append_array([k + idx[i], k + idx[i + (2 if turned else 1)], k + idx[i + (1 if turned else 2)]])
		if w.front and h.near and not w.pierced and h.look not in [Look.TANK, Look.HALL, Look.GLASS_WALL, Look.DECKS]:
			m.skin = _skin(h, 0.0)
			_adorn(m, h, w)
	m.skin = _skin(h, 0.0)
	if h.near and not h.topped and h.look == Look.GRAND and h.traits & Trait.KNOWN and h.traits & Trait.GABLE * 7:
		_gable_over_all(m, h)
	_roof(m, h)


## Where the roof of a garage beside the house would cut through a window, that window is bricked up.
static func _close_up(m: Mesher, h: House, w: Wall, grid: Dictionary) -> void:
	const PITCH := {Look.HOME: 2.9, Look.POSTWAR: 3.0, Look.MODERN: 3.4, Look.VILLAGE: 2.9, Look.BRICKWORK: 2.6}      # as in the shader
	if w.open or w.pierced or w.wide < 1.0 or w.bits & (Bit.BLANK | Bit.DOOR) or not PITCH.has(h.look):
		return
	var cell := w.run / _columns(h, w.run, PITCH[h.look])
	var d := (w.b - w.a) / w.wide
	var out := Vector3(w.out.x, 0, w.out.y)
	for k in range(floori(w.from / cell), ceili((w.from + w.wide) / cell)):
		var u := (k + 0.5) * cell - w.from
		var from := maxf(u - cell / 2.0, 0.0)
		var to := minf(u + cell / 2.0, w.wide)
		if to - from < 0.5:
			continue
		var roof := INF
		var hits := 0
		for e: float in [0.2, 0.5, 0.8]:
			var o := _neighbour(h, w.a + d * lerpf(from, to, e) + w.out * 0.4, grid)
			if o and not o.given.get("code", 0) in CANOPIES + FREE_WALLS and o.under > o.ground + o.given.tall - 1.5:      # flat roofs only
				roof = minf(roof, o.under - h.ground)
				hits += 1
		if hits < 2 or roof < 0.5:
			continue
		var y0 := floorf(roof / h.storey) * h.storey
		var y1 := y0 + minf(2.55, h.storey - 0.1)
		if roof < y0 + 0.6 or roof > y0 + 2.35 or y1 > w.eave - h.ground - 0.1:
			continue
		m.skin = _skin(h, w.run)
		var paint := Color(h.paint, _alpha(h.look, w.bits | Bit.BLANK))
		var size := _pack(h, w.run, w.eave - h.ground, w.bits)
		var s := m.v.size()
		for p: Vector2 in [Vector2(from, y0 + 0.5), Vector2(to, y0 + 0.5), Vector2(to, y1), Vector2(from, y1)]:
			var q := w.a + d * p.x + w.out * 0.04
			m.put(Vector3(q.x, h.ground + p.y, q.y), out, paint, Vector2(w.from + p.x, p.y), size)
		m.i.append_array([s, s + 1, s + 2, s, s + 2, s + 3])


## True if a house stands at one of the sides.
static func _leans(h: House, grid: Dictionary) -> bool:
	for i in h.ring.size():
		var p := h.ring[i - 1]
		var q := h.ring[i]
		var out := (q - p).orthogonal().normalized() * 0.8
		for t: float in [0.1, 0.5, 0.9]:
			if _neighbour(h, p.lerp(q, t) + out, grid) or _neighbour(h, p.lerp(q, t) - out, grid): return true
	return false


## A roof on posts, with a narrow band along its edge.
static func _canopy(m: Mesher, h: House, to_local: Transform3D, grid: Dictionary) -> void:
	m.skin = _skin(h, 0.0)
	var paint := Color(PAINT[Look.WORKS][pick(h.like, 5, 5)], _alpha(Look.PLAIN, Bit.BLANK))
	var from_here := m.v.size()
	var post := Color("8b929c")
	post.a = _alpha(Look.PLAIN, Bit.BLANK)
	for i in range(0, h.roof.size() - 2, 3):         # seen from above and from below
		var a := h.roof[i]
		var b := h.roof[i + 1]
		var c := h.roof[i + 2]
		var n := (b - a).cross(c - a).normalized()
		if n == Vector3.ZERO or not n.is_finite():
			continue
		if n.y < 0.0: n = -n
		var grey := Color(GRAVEL[pick(h.like, 6, 3)], _alpha(Look.PLAIN, Bit.BLANK))
		for side: float in [1.0, -1.0]:
			var k := m.v.size()
			for p: Vector3 in [a, b, c]:
				m.put(p - Vector3.UP * (0.0 if side > 0.0 else 0.28), n * side, grey if side > 0.0 else paint, Vector2.ZERO, Vector2.ZERO)
			# Godot draws the side from which the corners run clockwise
			var up := (b - a).cross(c - a).y > 0.0
			m.i.append_array([k, k + 2, k + 1] if up == (side > 0.0) else [k, k + 1, k + 2])
	# a tree above a small one was taken for its roof
	var drop := 0.0
	if h.area < 60.0 and h.under > h.ground + 4.4 and not h.given.has("lifted") and not _leans(h, grid):
		drop = h.under - h.ground - 2.9
	for i in range(from_here, m.v.size() if drop > 0.0 else 0): m.v[i].y -= drop
	for w in h.walls:
		w.eave -= drop
		var up := Vector3.UP * 0.32
		var a := Vector3(w.a.x, w.eave, w.a.y)
		var b := Vector3(w.b.x, w.eave, w.b.y)
		m.quad(a - up, b - up, b, a, Vector3(w.out.x, 0, w.out.y), paint)
		var many := maxi(1, ceili(w.wide / 6.0)) if w.wide > 1.5 else 0
		for i in many:
			var p := w.a.lerp(w.b, i / float(many)) - w.out * 0.25 + (w.b - w.a) / w.wide * 0.25
			var free := true
			for l: Array in h.given.get("lanes", []):
				var from := to_local * Vector3(l[0].x, 0, l[0].y)
				var to := to_local * Vector3(l[1].x, 0, l[1].y)
				if Geometry2D.get_closest_point_to_segment(p, Vector2(from.x, from.z), Vector2(to.x, to.z)).distance_to(p) < l[2] + 0.35:
					free = false
			# no post through a house or beside its wall; high up a roof hangs on the wall
			if not free or not Geometry2D.is_point_in_polygon(p, h.ring) or w.eave > h.ground + 9.0:
				continue
			if _neighbour(h, p, grid) or _neighbour(h, p + w.out * 1.0, grid):
				continue
			for e: Vector2 in [Vector2.RIGHT, Vector2.LEFT, Vector2.UP, Vector2.DOWN]:
				var x := Vector2(-e.y, e.x) * 0.08
				var q := p + e * 0.08
				m.quad(Vector3(q.x - x.x, h.low - 0.4, q.y - x.y), Vector3(q.x + x.x, h.low - 0.4, q.y + x.y), Vector3(q.x + x.x, w.eave - 0.1, q.y + x.y), Vector3(q.x - x.x, w.eave - 0.1, q.y - x.y), Vector3(e.x, 0, e.y), post)


## Opens the walls where streets pass through the house: h.given.lanes = [[from, to, half width, height there, height of the opening], ...]
static func _pierce(h: House, to_local: Transform3D) -> void:
	if h.given.get("code", 0) in CANOPIES:
		return
	for l: Array in h.given.get("lanes", []):
		var from3 := to_local * Vector3(l[0].x, l[3], l[0].y)
		var to3 := to_local * Vector3(l[1].x, l[3], l[1].y)
		var from := Vector2(from3.x, from3.z)
		var to := Vector2(to3.x, to3.z)
		var along := (to - from).normalized()
		var cuts := []                           # [wall, metres along it, half the opening]
		for w in h.walls:
			var facing := absf(w.out.dot(along))
			if facing < 0.17:                    # runs along the street: no balcony in the lane
				var mid := (w.a + w.b) / 2.0
				if Geometry2D.get_closest_point_to_segment(mid, from, to).distance_to(mid) < l[2] + 1.6:
					w.pierced = true
				if absf((mid - from).cross(along)) < l[2] - 0.05 and w.foot < from3.y + l[4]:      # a wall between two houses, in the middle of the passage
					var t0 := (w.a - from).dot(along)
					var t1 := (w.b - from).dot(along)
					var u0 := clampf(inverse_lerp(t0, t1, -0.3), 0.0, 1.0) * w.wide
					var u1 := clampf(inverse_lerp(t0, t1, from.distance_to(to) + 0.3), 0.0, 1.0) * w.wide
					if absf(u1 - u0) > 0.1: cuts.append([w, (u0 + u1) / 2.0, absf(u1 - u0) / 2.0])
				continue
			var d := (w.b - w.a) / w.wide
			var x: Variant = Geometry2D.line_intersects_line(from, along, w.a, d)
			if x == null:
				continue
			# the street may begin just inside the wall
			if ((x as Vector2) - from).dot(along) < -1.0 or ((x as Vector2) - to).dot(along) > 1.0:
				continue
			var at: Vector2 = x
			var u := (at - w.a).dot(d)
			var half: float = l[2] / facing
			if u + half < 0.05 or u - half > w.wide - 0.05 or w.foot > from3.y + l[4]:
				continue
			cuts.append([w, u, half])
			if w.eave - from3.y > 2.6:           # stay below the edge of the roof
				l[4] = minf(l[4], w.eave - 0.25 - from3.y)
		for c: Array in cuts:
			var w: Wall = c[0]
			var u: float = c[1]
			var half: float = c[2]
			var body := w.shape if not w.shape.is_empty() else PackedVector2Array([Vector2(0, w.foot), Vector2(w.wide, w.foot), Vector2(w.wide, w.top), Vector2(0, w.top)])
			var hole := PackedVector2Array([Vector2(u - half, w.foot - 5.0), Vector2(u + half, w.foot - 5.0), Vector2(u + half, from3.y + l[4]), Vector2(u - half, from3.y + l[4])])
			var left := Geometry2D.clip_polygons(body, hole)
			w.pierced = true
			w.shape = left[0] if not left.is_empty() else PackedVector2Array([Vector2.ZERO, Vector2(0.001, 0), Vector2(0, 0.001)])
			for k in range(1, left.size()):
				var more := Wall.new()
				for what in ["a", "b", "out", "wide", "foot", "top", "eave", "gable", "bits", "open", "run", "from", "set_back", "front"]:
					more.set(what, w.get(what))
				more.pierced = true
				more.shape = left[k]
				h.walls.append(more)


## Side walls and ceiling of the passages.
static func _line_gates(m: Mesher, h: House, to_local: Transform3D) -> void:
	for l: Array in h.given.get("lanes", []):
		var from3 := to_local * Vector3(l[0].x, l[3], l[0].y)
		var to3 := to_local * Vector3(l[1].x, l[3], l[1].y)
		var from := Vector2(from3.x, from3.z)
		var to := Vector2(to3.x, to3.z)
		var along := (to - from).normalized()
		var right := Vector2(-along.y, along.x)
		var top: float = from3.y + l[4]
		var paint := Color(h.paint.darkened(0.12), _alpha(Look.PLAIN, Bit.BLANK))
		m.skin = _skin(h, 0.0)
		for side: float in [-1.0, 1.0]:
			var e: Vector2 = right * l[2] * side
			for line in Geometry2D.intersect_polyline_with_polygon(PackedVector2Array([from + e, to + e]), h.ring):
				var a := line[0]
				var b := line[-1]
				if (b - a).dot(along) * side < 0.0:           # seen from the lane
					var other := a
					a = b
					b = other
				m.quad(Vector3(a.x, h.low - 0.6, a.y), Vector3(b.x, h.low - 0.6, b.y), Vector3(b.x, top, b.y), Vector3(a.x, top, a.y), Vector3(-right.x * side, 0, -right.y * side), paint)
		var strip := PackedVector2Array([from - right * l[2], to - right * l[2], to + right * l[2], from + right * l[2]])
		for piece in Geometry2D.intersect_polygons(strip, h.ring):
			var idx := Geometry2D.triangulate_polygon(piece)
			var k := m.v.size()
			for p in piece:
				m.put(Vector3(p.x, top, p.y), Vector3.DOWN, Color(paint.darkened(0.2), paint.a), Vector2.ZERO, Vector2.ZERO)
			for i in range(0, idx.size() - 2, 3):
				var clock := (piece[idx[i + 1]] - piece[idx[i]]).cross(piece[idx[i + 2]] - piece[idx[i]]) > 0.0
				m.i.append_array([k + idx[i], k + idx[i + (2 if clock else 1)], k + idx[i + (1 if clock else 2)]])


## Windows side by side on a wall this wide; `usual` metres apart where nobody has counted them.
static func _columns(h: House, wide: float, usual: float) -> float:
	var n := _counted(h, wide)
	return float(n) if n else maxf(1.0, floorf((wide - 0.6) / usual))


static func _counted(h: House, wide: float) -> int:
	if h.columns == 0 or wide < 2.2:
		return 0
	if absf(wide - h.across) < 1.0 + h.across * 0.08:
		return mini(h.columns, 31)
	return clampi(roundi(wide * h.columns / h.across), 1, 31)


## Four bytes for the shader: colour of frames and stucco (5 bits each), windows broader than high (1),
## windows side by side (5) and how much of the wall they take (3; 0 for both: as usual), Trait (8).
static func _skin(h: House, wide: float) -> int:
	var n := _counted(h, wide)
	var share := 0
	if n and h.pane > 0.0: share = clampi(roundi((h.pane * n / wide - 0.2) / 0.1), 1, 7)
	return h.trim.r8 >> 3 | (h.trim.g8 >> 3) << 5 | (h.trim.b8 >> 3) << 10 | (1 << 15 if h.squat and n else 0) | n << 16 | share << 21 | (h.traits & 255) << 24


static func _alpha(look: int, bits := 0) -> float:
	return (look + 32 * (bits & 7)) / 255.0


## A float holds whole numbers of 24 bits, and the compatibility renderer reads no other array for us:
## x = width in 2 cm (14 bits), height of the gable in 0.5 m (5), seed (5)
## y = height up to the eaves in cm (14), height of a storey in 5 cm (8), door, shop front
static func _pack(h: House, wide: float, eave: float, bits: int, rise := 0.0) -> Vector2:
	return Vector2(clampi(roundi(wide * 50.0), 1, 16383) | clampi(ceili(rise * 2.0), 0, 31) << 14 | h.seed << 19,
		clampi(roundi(eave * 100.0), 10, 16383) | clampi(roundi(h.storey * 20.0), 1, 255) << 14 | (1 << 22 if bits & Bit.DOOR else 0) | (1 << 23 if bits & Bit.SHOPFRONT else 0))


static func _roof(m: Mesher, h: House) -> void:
	var r := h.roof
	var slopes := PackedVector3Array()
	var sides := {}                    # middle of a side -> slope of the first triangle there, zero if it lies in one plane
	for i in range(0, r.size() - 2, 3):
		var n := (r[i + 1] - r[i]).cross(r[i + 2] - r[i]).normalized()
		slopes.append(n)
		for k in 3:
			var mid := r[i + k] + r[i + (k + 1) % 3]
			if sides.has(mid):
				if n.dot(sides[mid]) > 0.985: sides[mid] = Vector3.ZERO
			else:
				sides[mid] = n
	var peak := 0
	for i in r.size():
		if r[i].y > r[peak].y: peak = i
	for i in range(0, r.size() - 2, 3):
		var n := slopes[i / 3]
		if n == Vector3.ZERO or not n.is_finite():
			continue
		var c := h.tiles
		var look := Look.TILES
		if n.y > 0.97:
			look = Look.FLAT
			if c.v < 0.7: c = GRAVEL[h.id % 3]
		elif h.look == Look.WORKS or n.y > 0.94:
			look = Look.SHEET
		if h.look == Look.GLASS_WALL:
			c = Color("c4dfe3")
			look = Look.GLASS_ROOF
		elif n.y > 0.94 and h.look == Look.HUT:
			c = Color("6b6660") if h.id % 2 else Color("7d6f62")      # roofing felt
		c.a = look / 255.0
		var d := PackedFloat32Array([NONE, NONE, NONE])      # height of corner k over the side across
		for k in 3:
			var p := r[i + (k + 1) % 3]
			var q := r[i + (k + 2) % 3]
			if sides[p + q] != Vector3.ZERO and p.distance_squared_to(q) > 0.0001:
				d[k] = r[i + k].distance_to(p + (q - p) * ((r[i + k] - p).dot(q - p) / (q - p).length_squared()))
		var s := m.v.size()
		for k in 3:
			m.put(r[i + k], n, c, Vector2(d[0] if k == 0 or d[0] == NONE else 0.0, d[1] if k == 1 or d[1] == NONE else 0.0), Vector2(d[2] if k == 2 or d[2] == NONE else 0.0, 0))
		m.i.append_array([s, s + 2, s + 1])
	if r.is_empty() or not h.near:
		return
	if h.look in [Look.HOME, Look.GRAND, Look.BRICKWORK, Look.VILLAGE, Look.POSTWAR] and slopes[peak / 3].y < 0.94:
		# the ridge: from the highest corner to the furthest other one as high
		var far := r[peak]
		for p in r:
			if p.y > r[peak].y - 0.15 and p.distance_to(r[peak]) > far.distance_to(r[peak]): far = p
		var count := 2 if h.look == Look.GRAND and far.distance_to(r[peak]) > 5.0 else 1
		var d := (far - r[peak]).normalized() if far != r[peak] else Vector3.RIGHT
		var out := Vector2(-d.z, d.x)
		for k in count:
			var p := r[peak].lerp(far, [0.18, 0.8][(k + pick(h.id, 8, 2)) % 2])
			var c := Color("8a4a3c") if pick(h.id, 9, 3) else Color("cfc8ba")
			_box(m, Vector2(p.x, p.z) - Vector2(d.x, d.z) * 0.4 + out * 0.3, Vector2(d.x, d.z), 0.8, 0.6, p.y - 0.9, p.y + 0.85, c, false, true)


## A box standing out from a wall: `at` its corner on the wall's a side, d along the wall, deep outwards.
static func _box(m: Mesher, at: Vector2, d: Vector2, wide: float, deep: float, y0: float, y1: float, c: Color, under := true, back := false, bay: House = null, piece: Wall = null) -> void:
	c.a = _alpha(bay.look, Bit.FRONT | (Bit.BRICK if bay.brick else 0)) if bay else 0.0
	var o := d.orthogonal() * deep
	var p := [at, at + o, at + o + d * wide, at + d * wide]
	for k in 4 if back else 3:
		if piece and (k == 0 and piece.from > 0.0 or k == 2 and piece.from + piece.wide < piece.run - 0.01):
			continue
		var a: Vector2 = p[k]
		var b: Vector2 = p[(k + 1) % 4]
		var n := (b - a).orthogonal().normalized()
		var size := Vector2(a.distance_to(b), y1 - y0)
		var s := m.v.size()
		m.quad(Vector3(a.x, y0, a.y), Vector3(b.x, y0, b.y), Vector3(b.x, y1, b.y), Vector3(a.x, y1, a.y), Vector3(n.x, 0, n.y), c, size)
		if piece and k == 1:       # a cornice goes on over the pieces of a front
			_shift(m, s, piece)
		if bay:                    # storeys go on as on the wall behind
			for i in 4:
				m.a[s + i].y += y0 - bay.ground
				m.b[s + i] = _pack(bay, size.x, y1 - bay.ground, 0)
	c.a = 0.0
	var top := Vector2(wide, deep)
	var lid := m.v.size()
	m.quad(Vector3(p[1].x, y1, p[1].y), Vector3(p[2].x, y1, p[2].y), Vector3(p[3].x, y1, p[3].y), Vector3(p[0].x, y1, p[0].y), Vector3.UP, c, top)
	if under:
		m.quad(Vector3(p[0].x, y0, p[0].y), Vector3(p[3].x, y0, p[3].y), Vector3(p[2].x, y0, p[2].y), Vector3(p[1].x, y0, p[1].y), Vector3.DOWN, c.darkened(0.12), top)
	if piece:
		_shift(m, lid, piece)


static func _shift(m: Mesher, from: int, piece: Wall) -> void:
	for i in range(from, m.v.size()):
		m.a[i].x += piece.from
		m.b[i].x = piece.run


## The few things on a front that need to stick out: cornices, bays, balconies, awnings.
static func _adorn(m: Mesher, h: House, w: Wall) -> void:
	var d := (w.b - w.a) / w.wide
	var tall := w.eave - h.ground
	var floors := floori((tall + 0.35) / h.storey)
	if w.bits & Bit.SHOPFRONT and w.wide > 3.4 and tall > 3.3 and pick(h.like, 10, 100) < 60:
		var wide := minf(w.wide - 0.8, 9.0)
		var a := w.a + d * (w.wide - wide) / 2.0
		var b := a + d * wide
		var o := w.out * 1.15
		var c: Color = TRIM[pick(h.like, 11, TRIM.size())]
		c.a = Look.AWNING / 255.0
		var y := h.ground + 2.92
		var n := Vector3(w.out.x * 0.5, 0.9, w.out.y * 0.5).normalized()
		m.quad(Vector3(a.x + o.x, y - 0.5, a.y + o.y), Vector3(b.x + o.x, y - 0.5, b.y + o.y), Vector3(b.x, y, b.y), Vector3(a.x, y, a.y), n, c, Vector2(wide, 1.25))
		m.quad(Vector3(a.x + o.x, y - 0.72, a.y + o.y), Vector3(b.x + o.x, y - 0.72, b.y + o.y), Vector3(b.x + o.x, y - 0.5, b.y + o.y), Vector3(a.x + o.x, y - 0.5, a.y + o.y), Vector3(w.out.x, 0, w.out.y), c, Vector2(wide, 0.22))
	var whole := w.run == w.wide       # on a piece of a front nothing would line up with the windows
	if h.traits & Trait.GARDEN: _front_garden(m, h, w, d)
	if not whole and h.look not in [Look.GRAND, Look.BRICKWORK]:
		return
	match h.look:
		Look.GRAND:
			if w.gable or w.wide < 3.0 and whole:
				return
			_grand(m, h, w, d, floors, whole)
		Look.BRICKWORK:
			_box(m, w.a, d, w.wide, 0.3, w.eave - 0.22, w.eave + 0.05, h.trim, true, false, null, w)
			_top_out(m, h, w, d, 0.0, 0.0, w.eave)
			if h.traits & Trait.BALCONY * 3 and w.wide > 8.0 and floors > 1 and w.top < w.eave + 0.6:
				_steel_balconies(m, h, w, d, floors)
		Look.POSTWAR, Look.MODERN:
			_attic(m, h, w, d)
			if floors < 2 or w.wide < 7.0 or pick(h.like, 12, 100) > 62 or w.gable:
				return
			var pitch: float = 3.0 if h.look == Look.POSTWAR else 3.4
			var n := _columns(h, w.wide, pitch)
			var cell := w.wide / n
			var c := h.paint.lerp(Color.WHITE, 0.5) if h.look == Look.POSTWAR else Color("6f7880")
			if h.look == Look.POSTWAR and pick(h.like, 14, 3) == 0: c = TRIM[pick(h.like, 11, TRIM.size())].lerp(Color("c8c4ba"), 0.45)
			var step := 3 if n > 5 else 2
			var stairs := floori((h.seed + 0.5) / 32.0 * n) if h.look == Look.POSTWAR and w.bits & Bit.DOOR and n > 2.0 else -1
			var open := pick(h.like, 23, 3) == 0      # bars and flower boxes instead of a parapet
			for k in range(1 if n > 2 else 0, int(n), step):
				if k / step > 3: break
				if k == stairs: continue
				for f in range(2 if w.bits & Bit.SHOPFRONT else 1, mini(floors, 7)):    # the name of the shop goes first
					var at := w.a + d * (cell * k + 0.1)
					var y := h.ground + h.storey * f
					if open:
						_box(m, at, d, cell - 0.2, 1.15, y - 0.15, y + 0.05, c)
						_rail(m, h, at, d, cell - 0.2, 1.15, y + 0.05, 0.9)
						if pick(h.like, 24 + f * 8 + k, 5) < 2: _flowers(m, at + d * 0.2 + w.out * 1.17, d, cell - 0.6, y + 0.7, pick(h.like, 24 + f, 3))
					else:
						_box(m, at, d, cell - 0.2, 1.15, y - 0.15, y + 0.85, c)
		Look.HOTEL, Look.CULTURE, Look.HOSPITAL:
			if w.bits & Bit.DOOR and w.wide > 5.0 and tall > 3.6:
				var n := _columns(h, w.wide, {Look.HOTEL: 2.7, Look.HOSPITAL: 3.3, Look.CULTURE: 3.2}[h.look])
				var wide := minf(4.0, w.wide * 0.4)
				var at := clampf((floorf((h.seed + 0.5) / 32.0 * n) + 0.5) * w.wide / n - wide / 2.0, 0.0, w.wide - wide)
				_box(m, w.a + d * at, d, wide, 1.7, h.ground + 2.85, h.ground + 3.1, Color("e9e6de") if h.look != Look.HOTEL else Color("7c3b3b"))
		Look.HOME, Look.VILLAGE:
			_attic(m, h, w, d)
			if w.bits & Bit.DOOR and w.wide > 3.0:      # a little roof over the door
				var n := _columns(h, w.wide, 2.9)
				var cell := w.wide / n
				var k := floorf((h.seed + 0.5) / 32.0 * n)
				_box(m, w.a + d * (cell * (k + 0.5) - 0.8), d, 1.6, 0.8, h.ground + 2.4, h.ground + 2.52, Color("5a5f68"))


## What people have built into their roofs since: broad dormers with a flat lid, or windows that lie in the slope.
static func _attic(m: Mesher, h: House, w: Wall, d: Vector2) -> void:
	if w.gable or w.wide < 5.0 or w.top > w.eave + 0.6 or h.traits & Trait.KNOWN:
		return
	var luck := pick(h.like, 21, 100)
	if luck > 80:
		return
	var rise := _pitch(h, w)
	var room := 0.0
	for p in h.roof: room = maxf(room, p.y - w.eave)
	if rise < 0.5 or rise > 2.2 or room < 2.5:
		return
	if luck < 42 and room > 3.0 and w.wide > 6.5:
		var wide := 1.7 if pick(h.like, 22, 2) else 2.5
		var y := w.eave + 0.75
		var count := clampi(floori((w.wide - 2.0) / (wide * 2.0)), 1, 4)
		for k in count:
			var u := 1.0 + (w.wide - 2.0) * (k + 0.5) / count - wide / 2.0
			_dormer(m, h, w.a + d * u - w.out * (0.75 / rise), d, w.out, y, 1.4, rise, wide)
		return
	var n := Vector3(w.out.x * rise, 1.0, w.out.y * rise).normalized()
	var tall := 1.15 / sqrt(1.0 + rise * rise)       # as much of it lies inwards
	var from := (room * 0.42) / rise
	var many := clampi(floori((w.wide - 2.0) / 3.2), 1, 5)
	for k in many:
		if pick(h.like, 30 + k, 4) == 0: continue
		var u := 1.0 + (w.wide - 2.0) * (k + 0.5) / many
		var a := w.a + d * (u - 0.42) - w.out * from
		var b := a + d * 0.84
		var back := -w.out * tall
		var y := w.eave + from * rise
		var up := n * 0.09
		m.quad(Vector3(a.x, y, a.y) + up, Vector3(b.x, y, b.y) + up, Vector3(b.x + back.x, y + tall * rise, b.y + back.y) + up, Vector3(a.x + back.x, y + tall * rise, a.y + back.y) + up, n, Color(0.36, 0.38, 0.42, Look.WINDOW / 255.0), Vector2(0.84, 1.15))


## A box of geraniums on the rail of a balcony.
static func _flowers(m: Mesher, at: Vector2, d: Vector2, wide: float, y: float, kind: int) -> void:
	_box(m, at, d, wide, 0.2, y, y + 0.17, Color("8a5a44"))
	var from := m.c.size()
	_box(m, at + d * 0.03, d, wide - 0.06, 0.24, y + 0.17, y + 0.36, [Color("c8453f"), Color("d9678f"), Color("5f9a50")][kind])
	for i in range(from, m.c.size()): m.c[i].a = _alpha(Look.PLAIN, Bit.BLANK)      # the shader makes them evergreen in winter


## A front of 1890 to 1914: cornices, bays, balconies and what stands on the eaves.
static func _grand(m: Mesher, h: House, w: Wall, d: Vector2, floors: int, whole: bool) -> void:
	var n := _columns(h, w.wide, 2.15)
	var cell := w.wide / n
	var band := h.trim
	var high := w.eave
	for p in h.roof: high = maxf(high, p.y)
	var brow := w.eave                 # where the wall ends for the eye
	if whole and h.traits & Trait.DORMERS and floors > 2 and (h.traits & Trait.MANSARD if h.measured else high < w.eave + 2.2) and w.wide > 4.4 and w.top < w.eave + 0.6:
		brow = w.eave - h.storey * 0.92     # the survey takes a steep mansard for a wall
		floors -= 1
		var a := w.a + w.out * 0.07
		var b := w.b + w.out * 0.07
		if h.tiles.v > 0.6: h.tiles = SLATE[h.id % SLATE.size()]
		var c := Color(h.tiles, Look.TILES / 255.0)
		var normal := Vector3(w.out.x, 0, w.out.y)
		var s := m.v.size()
		for p in [Vector3(a.x, brow, a.y), Vector3(b.x, brow, b.y), Vector3(b.x, w.eave, b.y), Vector3(a.x, w.eave, a.y)]:
			m.put(p, normal, c, Vector2(NONE, NONE), Vector2(NONE, 0))
		m.i.append_array([s, s + 1, s + 2, s, s + 2, s + 3])
	var span := Vector2.ZERO           # the gable from here to there
	if h.traits & Trait.GABLE * 7 and whole and w.wide > 4.4 and w.top < w.eave + 0.6 and w.eave > high - 9.0 and w.eave > h.ground + 5.0 and (high > brow + 1.9 or h.traits & Trait.KNOWN):
		span = _gable_span(h, w)
		h.topped = h.topped or w.bits & Bit.DOOR != 0
	var y := brow - 0.32
	if span.y > span.x:                # the cornice stops at the gable
		if span.x > 0.4: _box(m, w.a, d, span.x, 0.38, y, brow + 0.05, band)
		if w.wide - span.y > 0.4: _box(m, w.a + d * span.y, d, w.wide - span.y, 0.38, y, brow + 0.05, band)
	else:
		_box(m, w.a, d, w.wide, 0.38, y, brow + 0.05, band, true, false, null, w)
	_box(m, w.a, d, w.wide, 0.16, h.ground + h.storey - 0.12, h.ground + h.storey + 0.1, band, false, false, null, w)
	_top_out(m, h, w, d, span.x, span.y, brow)
	if floors < 2 or w.wide < 4.6 or not whole:
		return
	if w.bits & Bit.DOOR and w.bits & Bit.SHOPFRONT == 0:      # as wide as the shader spaces the windows
		var doors := _columns(h, w.wide, 2.7 if h.seed > 17 else 2.15)
		var x := (floorf((h.seed + 0.5) / 32.0 * doors) + 0.5) * w.wide / doors
		_box(m, w.a + d * (x - 0.95), d, 1.9, 0.42, h.low - 0.3, h.ground + 0.1, Color("bdb7ab"), false)
	var low := h.ground + h.storey + 0.02
	var bay := h.traits / Trait.BAY & 7
	var wide := clampf(w.wide * 0.34, 2.3, 3.6)
	var spots := PackedFloat32Array()  # left edges, seen from a
	match bay:
		1: spots = [w.wide - wide - 0.35]
		2: spots = [(w.wide - wide) / 2.0]
		3: spots = [0.35]
		4, 5:
			if w.wide < 8.0: spots = [(w.wide - wide) / 2.0]
			elif bay == 4: spots = [0.4, w.wide - wide - 0.4]
			else: spots = [w.wide / 2.0 - wide - 0.25, w.wide / 2.0 + 0.25]
	var balcony := h.traits / Trait.BALCONY & 3
	var up := mini(floors - 1, 3 if floors > 3 and bay != 2 and h.seed % 3 == 0 else 2)
	for at in spots:
		var here := absf(at + wide / 2.0 - w.wide * [0.0, 0.8, 0.5, 0.2][balcony]) < w.wide * 0.2
		_bay(m, h, w, d, at, wide, low, h.ground + h.storey * (1 + up) - 0.25, balcony > 0 and here, up < floors - 1)
		if here: balcony = 0
	if balcony:
		var deep := 0.85
		wide = minf(cell * (2.0 if n > 3.0 else 1.0) - 0.2, 3.6)
		var at := clampf(w.wide * [0.0, 0.8, 0.5, 0.2][balcony] - wide / 2.0, 0.1, w.wide - wide - 0.1)
		for f in range(1, mini(floors, 4)):
			if spots.size() and f > 1 and h.seed % 2: break
			_box(m, w.a + d * at, d, wide, deep, h.ground + h.storey * f - 0.12, h.ground + h.storey * f + 0.06, band)
			_rail(m, h, w.a + d * at, d, wide, deep, h.ground + h.storey * f + 0.06, 0.92)


static func _gable_span(h: House, w: Wall) -> Vector2:
	var place := h.traits / Trait.GABLE_AT & 3
	var part := 0.52 if h.traits / Trait.GABLE & 7 == Gable.BROAD or h.traits & Trait.KNOWN else 0.44
	var half := (w.wide * 0.92 if place == 3 else clampf(w.wide * part, 3.0, 6.5)) / 2.0
	var mid := w.wide / 2.0 if place in [1, 3] else (w.wide - half - 0.25 if place == 0 else half + 0.25)     # a is on the right
	return Vector2(mid - half, mid + half)


## A front broken up by bays that are part of the survey still has one gable.
static func _gable_over_all(m: Mesher, h: House) -> void:
	var best: Wall = null
	for w in h.walls:
		if w.front and w.top > h.ground + 5.0 and not w.gable and (best == null or w.wide > best.wide): best = w
	if best == null:
		return
	var d := (best.b - best.a) / best.wide
	var u0 := 0.0
	var u1 := best.wide
	for w in h.walls:
		if w.gable and w.out.dot(best.out) > 0.9:
			return
		if w.front and w.out.dot(best.out) > 0.9 and absf((w.a - best.a).dot(best.out)) < 3.0:
			u0 = minf(u0, (w.a - best.a).dot(d))
			u1 = maxf(u1, (w.b - best.a).dot(d))
	if u1 - u0 < 4.4:
		return
	var all := Wall.new()
	all.a = best.a + d * u0
	all.b = best.a + d * u1
	all.out = best.out
	all.wide = u1 - u0
	all.eave = best.eave
	all.top = best.eave
	var span := _gable_span(h, all)
	_top_out(m, h, all, d, span.x, span.y, all.eave)


## Stacks of balconies on steel posts with fronts of pale glass, hung before the blocks of the 1930s to 50s.
static func _steel_balconies(m: Mesher, h: House, w: Wall, d: Vector2, floors: int) -> void:
	const WIDE := 3.4
	const DEEP := 1.4
	var steel := Color("8b959b")
	var count := clampi(floori(w.wide / 13.0), 1, 4)
	for k in count:
		var at := w.a + d * (w.wide * (k + 0.5) / count - WIDE / 2.0)
		var top := h.ground + h.storey * (floors - 1) + 1.0
		for u in [0.0, WIDE - 0.1]:
			_box(m, at + d * u + w.out * (DEEP - 0.1), d, 0.1, 0.1, h.low - 0.3, top, steel, false)
		for f in range(1, mini(floors, 6)):
			var y := h.ground + h.storey * f
			_box(m, at, d, WIDE, DEEP, y - 0.2, y, steel.lightened(0.25))
			_box(m, at + d * 0.05, d, WIDE - 0.1, DEEP - 0.05, y + 0.08, y + 0.98, Color("b9d2cc"), false)


## Iron bars round three sides; between them the wall is painted, not seen.
static func _rail(m: Mesher, h: House, at: Vector2, d: Vector2, wide: float, deep: float, y: float, tall: float) -> void:
	var o := d.orthogonal() * deep
	var p := [at, at + o, at + o + d * wide, at + d * wide]
	var c := Color(h.paint, Look.RAIL / 255.0)
	for k in 3:
		var a: Vector2 = p[k]
		var b: Vector2 = p[k + 1]
		var n := (b - a).orthogonal().normalized()
		m.quad(Vector3(a.x, y, a.y), Vector3(b.x, y, b.y), Vector3(b.x, y + tall, b.y), Vector3(a.x, y + tall, a.y), Vector3(n.x, 0, n.y), c, Vector2(a.distance_to(b), tall))


## A bay with slanted cheeks on a corbel, under a little roof or a balcony.
static func _bay(m: Mesher, h: House, w: Wall, d: Vector2, at: float, wide: float, y0: float, y1: float, balcony: bool, roofed: bool) -> void:
	const DEEP := 0.8
	const SLANT := 0.55
	var a := w.a + d * at
	var o := w.out * DEEP
	var p := [a, a + d * SLANT + o, a + d * (wide - SLANT) + o, a + d * wide]
	var c := Color(h.paint, _alpha(h.look, Bit.FRONT | (Bit.BRICK if h.brick else 0)))
	var under := Color(h.paint.darkened(0.14), 0.0)
	var mid := a + d * wide / 2.0
	var foot := y0 - (0.4 if w.bits & Bit.SHOPFRONT else 0.8)
	for k in 3:
		var q: Vector2 = p[k]
		var e: Vector2 = p[k + 1]
		var n2 := (e - q).orthogonal().normalized()
		var n := Vector3(n2.x, 0, n2.y)
		var s := m.v.size()
		var size := Vector2(q.distance_to(e), y1 - y0)
		m.quad(Vector3(q.x, y0, q.y), Vector3(e.x, y0, e.y), Vector3(e.x, y1, e.y), Vector3(q.x, y1, q.y), n, c, size)
		var packed := _pack(h, size.x, y1 - h.ground, 0)
		for i in range(s, s + 4):
			m.a[i].y += y0 - h.ground
			m.b[i] = packed
		var q0 := q.lerp(mid, 0.45) - w.out * w.out.dot(q.lerp(mid, 0.45) - mid)      # the corbel runs in to the wall
		var e0 := e.lerp(mid, 0.45) - w.out * w.out.dot(e.lerp(mid, 0.45) - mid)
		# a console lit like the wall: a true normal would leave it a grey slab in the shade
		_bent(m, Vector3(q0.x, foot, q0.y), Vector3(e0.x, foot, e0.y), Vector3(e.x, y0, e.y), Vector3(q.x, y0, q.y), under, n)
		m.quad(Vector3(q.x, y0, q.y) + n * 0.05, Vector3(e.x, y0, e.y) + n * 0.05, Vector3(e.x, y0 + 0.17, e.y) + n * 0.05, Vector3(q.x, y0 + 0.17, q.y) + n * 0.05, n, Color(h.trim, 0.0), Vector2(size.x, 0.17))
		if roofed and not balcony:
			var top := y1 + 0.7
			var tile := Color(h.tiles.lightened(0.06), 0.0)
			_bent(m, Vector3(q.x, y1 + 0.12, q.y), Vector3(e.x, y1 + 0.12, e.y), Vector3(e0.x, top, e0.y), Vector3(q0.x, top, q0.y), tile)
	var lip := [a - d * 0.08, a + d * (SLANT - 0.1) + o + w.out * 0.12, a + d * (wide - SLANT + 0.1) + o + w.out * 0.12, a + d * (wide + 0.08)]
	var trim := Color(h.trim, 0.0)
	for k in 3:
		var q: Vector2 = lip[k]
		var e: Vector2 = lip[k + 1]
		var n2 := (e - q).orthogonal().normalized()
		m.quad(Vector3(q.x, y1 - 0.12, q.y), Vector3(e.x, y1 - 0.12, e.y), Vector3(e.x, y1 + 0.14, e.y), Vector3(q.x, y1 + 0.14, q.y), Vector3(n2.x, 0, n2.y), trim, Vector2(q.distance_to(e), 0.26))
	m.quad(Vector3(lip[1].x, y1 + 0.14, lip[1].y), Vector3(lip[2].x, y1 + 0.14, lip[2].y), Vector3(lip[3].x, y1 + 0.14, lip[3].y), Vector3(lip[0].x, y1 + 0.14, lip[0].y), Vector3.UP, trim)
	if balcony:
		_rail(m, h, a + d * 0.3, d, wide - 0.6, DEEP - 0.1, y1 + 0.14, 0.9)


## Four corners as for Mesher.quad that need not lie in one plane.
static func _bent(m: Mesher, a: Vector3, b: Vector3, c: Vector3, e: Vector3, colour: Color, towards := Vector3.ZERO) -> void:
	for t in [[a, b, c], [a, c, e]]:
		var n: Vector3 = (t[2] - t[0]).cross(t[1] - t[0]).normalized()
		if n == Vector3.ZERO:
			continue
		if towards != Vector3.ZERO and n.angle_to(towards) > 0.01:
			n = n.slerp(towards, minf(0.95 / n.angle_to(towards), 1.0)).normalized()
		var k := m.v.size()
		for p: Vector3 in t: m.put(p, n, colour, Vector2.ZERO, Vector2.ZERO)
		m.i.append_array([k, k + 1, k + 2])


## How steeply the roof goes up behind this wall: metres up for a metre in. 0: there is none.
static func _pitch(h: House, w: Wall) -> float:
	var best := 0.0
	var mid := (w.a + w.b) / 2.0
	var least := 9.0
	for i in range(0, h.roof.size() - 2, 3):
		var n := (h.roof[i + 1] - h.roof[i]).cross(h.roof[i + 2] - h.roof[i])
		var out := n.x * w.out.x + n.z * w.out.y
		if n.y <= 0.001 or out < n.y * 0.3 or absf(n.x * w.out.y - n.z * w.out.x) > out * 0.3:
			continue
		for k in 3:                    # it must begin at the eaves of this wall
			var p := h.roof[i + k]
			var far := absf(p.y - w.eave) + absf((Vector2(p.x, p.z) - mid).dot(w.out))
			if far < least:
				least = far
				best = out / n.y
	return best if least < 2.0 else 0.0


## Gable and dormers over a front that ends at `brow`, set back into the roof as far as it takes.
static func _top_out(m: Mesher, h: House, w: Wall, d: Vector2, g0: float, g1: float, brow: float) -> void:
	var dormers := h.traits & Trait.DORMERS != 0
	if not dormers and g1 <= g0 or w.gable:
		return
	var painted := brow < w.eave - 0.1       # that roof is only painted on the wall
	var rise := 20.0 if painted else _pitch(h, w)
	if g1 > g0:
		_gable(m, h, w, d, g0, g1, rise, brow)
	if dormers and rise > 0.8 and w.wide > 4.0:
		var tall := 1.75
		var room := 0.0
		for p in h.roof: room = maxf(room, p.y - brow)
		if room < tall + 0.7:
			return
		var y := brow + 0.45
		for span in [[0.0, g0], [g1, w.wide]] if g1 > g0 else [[0.0, w.wide]]:
			var count := mini(floori((span[1] - span[0]) / 2.6), 4)
			for k in count:
				var u: float = span[0] + (span[1] - span[0]) * (k + 0.5) / count
				_dormer(m, h, w.a + d * (u - 0.75) - w.out * (0.45 / rise if not painted else -0.4), d, w.out, y, tall, rise if not painted else 4.0)


static func _dormer(m: Mesher, h: House, at: Vector2, d: Vector2, out: Vector2, y: float, tall: float, rise: float, wide := 1.5) -> void:
	var a := at
	var b := at + d * wide
	var back := -out * tall / rise
	var top := y + tall
	var n := Vector3(out.x, 0, out.y)
	m.quad(Vector3(a.x, y, a.y), Vector3(b.x, y, b.y), Vector3(b.x, top, b.y), Vector3(a.x, top, a.y), n, Color(h.trim, Look.WINDOW / 255.0), Vector2(wide, tall))
	var side := Color(h.tiles.darkened(0.12), 0.0)
	var k := m.v.size()
	for q: Array in [[a, y], [a, top], [a + back, top]]: m.put(Vector3(q[0].x, q[1], q[0].y), Vector3(-d.x, 0, -d.y), side, Vector2.ZERO, Vector2.ZERO)
	for q: Array in [[b, y], [b, top], [b + back, top]]: m.put(Vector3(q[0].x, q[1], q[0].y), Vector3(d.x, 0, d.y), side, Vector2.ZERO, Vector2.ZERO)
	m.i.append_array([k, k + 1, k + 2, k + 3, k + 5, k + 4])
	var c := [a - d * 0.15 + out * 0.2, b + d * 0.15 + out * 0.2, b + d * 0.15 + back, a - d * 0.15 + back]
	var roof := Color(h.tiles, 0.0)
	m.quad(Vector3(c[0].x, top, c[0].y), Vector3(c[1].x, top, c[1].y), Vector3(c[1].x, top + 0.2, c[1].y), Vector3(c[0].x, top + 0.2, c[0].y), n, roof, Vector2(wide + 0.3, 0.2))
	m.quad(Vector3(c[0].x, top + 0.2, c[0].y), Vector3(c[1].x, top + 0.2, c[1].y), Vector3(c[2].x, top + 0.2, c[2].y), Vector3(c[3].x, top + 0.2, c[3].y), Vector3.UP, roof)


static func _gable(m: Mesher, h: House, w: Wall, d: Vector2, g0: float, g1: float, rise: float, brow: float) -> void:
	var kind := h.traits / Trait.GABLE & 7
	var high := brow
	for p in h.roof: high = maxf(high, p.y)
	var half := (g1 - g0) / 2.0
	var tall := clampf(half * (2.0 if kind == Gable.CURVED or kind == Gable.STEPPED else 1.6), 1.8, maxf(high - brow - 0.05, h.storey * 1.3 if h.traits & Trait.KNOWN else 1.8))
	var mid := w.a + d * (g0 + half) + w.out * 0.1
	var line: Array = GABLES[kind]
	var n := Vector3(w.out.x, 0, w.out.y)
	var framed := h.traits & Trait.TIMBER != 0       # beams and windows come from the shader, else there are real panes
	var c := Color(h.paint, _alpha(h.look, Bit.FRONT | (Bit.BRICK if h.brick else 0) | (0 if framed else Bit.BLANK)))
	var packed := _pack(h, half * 2.0, brow - h.ground, 0, tall)
	var rim := Color(h.trim, 0.0)
	var cover := Color(h.tiles, 0.0)
	if not framed and tall > 2.3:
		var count := 1 if half < 1.9 else (2 if half < 3.4 else 3)
		var size := Vector2(1.25, minf(tall * 0.5, 2.0))
		for k in count:
			var at := mid + d * ((k - (count - 1) / 2.0) * 1.7 - size.x / 2.0) + w.out * 0.04
			var b := at + d * size.x
			var y := brow + 0.4
			m.quad(Vector3(at.x, y, at.y), Vector3(b.x, y, b.y), Vector3(b.x, y + size.y, b.y), Vector3(at.x, y + size.y, at.y), n, Color(h.trim, Look.WINDOW / 255.0), size)
	for k in line.size() - 1:
		var p: Vector2 = line[k]
		var q: Vector2 = line[k + 1]
		var y0 := brow + p.y * tall - (0.3 if k == 0 else 0.0)
		var y1 := brow + q.y * tall
		var tiled := kind == Gable.BROAD and k == 1
		if q.y > p.y:                  # a slice of the front
			var s := m.v.size()
			for e: Vector2 in [Vector2(-p.x, y0), Vector2(p.x, y0), Vector2(q.x, y1), Vector2(-q.x, y1)]:
				var at := mid + d * half * e.x
				m.put(Vector3(at.x, e.y, at.y), n, cover if tiled else c, Vector2(half * (1.0 + e.x), e.y - h.ground), Vector2.ZERO if tiled else packed)
			m.i.append_array([s, s + 1, s + 2, s, s + 2, s + 3])
		# the edge: a coping that stands out a little and runs back to the roof
		var into := func(y: float) -> float: return 0.35 + ((y - brow) / rise if rise > 0.0 else 1.2) + (1.6 if y > brow + tall * 0.6 and rise > 1.0 else 0.0)
		for side: float in [-1.0, 1.0]:
			var a := mid + d * half * side * p.x + w.out * 0.14
			var b := mid + d * half * side * q.x + w.out * 0.14
			var a1 := a - w.out * clampf(into.call(y0), 0.1, 7.0)
			var b1 := b - w.out * clampf(into.call(y1), 0.1, 7.0)
			var up := (Vector3(d.x, 0, d.y) * side * (y1 - y0) + Vector3.UP * (p.x - q.x) * half).normalized()
			if not up.is_finite() or up == Vector3.ZERO:
				continue
			var c0 := [Vector3(a.x, y0, a.y), Vector3(b.x, y1, b.y), Vector3(b1.x, y1, b1.y), Vector3(a1.x, y0, a1.y)]
			if side > 0.0: m.quad(c0[0], c0[3], c0[2], c0[1], up, cover)
			else: m.quad(c0[0], c0[1], c0[2], c0[3], up, cover)
			if k > 0 or p.y > 0.0:     # the coping seen from the front
				var t := up * 0.2
				var f0: Vector3 = c0[0] - t
				var f1: Vector3 = c0[1] - t
				if side > 0.0: m.quad(f0, c0[0], c0[1], f1, n, rim)
				else: m.quad(c0[0], f0, f1, c0[1], n, rim)


## A low wall with a hedge behind it, where the house stands back from the street.
static func _front_garden(m: Mesher, h: House, w: Wall, d: Vector2) -> void:
	if w.set_back < 2.0 or w.wide < 4.0:
		return
	var deep := minf(w.set_back, 3.5)
	var wide := w.wide - 0.2
	var gate := wide * (h.seed + 0.5) / 32.0
	var c := h.trim.lerp(Color("b9b2a5"), 0.5)
	for span in [[0.1, gate - 0.6], [gate + 0.6, wide]]:
		if span[1] - span[0] < 0.6:
			continue
		var at: Vector2 = w.a + d * span[0] + w.out * (deep - 0.25)
		_box(m, at, d, span[1] - span[0], 0.25, h.low - 0.4, h.ground + 0.55, c, false, true)
		_box(m, at - w.out * 0.6, d, span[1] - span[0], 0.55, h.low - 0.4, h.ground + 1.0, Color("4f9a52") if h.seed % 3 else Color("3f8a58"), false, true)


static func _garden_wall(m: Mesher, w: Array, to_local: Transform3D, height: Callable) -> void:
	var p3 := to_local * Vector3(w[1].x, 0, w[1].y)
	var q3 := to_local * Vector3(w[2].x, 0, w[2].y)
	var p := Vector2(p3.x, p3.z)
	var q := Vector2(q3.x, q3.z)
	if p.distance_squared_to(q) < 0.0001:
		return
	var side: Vector2 = (q - p).orthogonal().normalized() * w[4]
	var y0: float = height.call(p.x, p.y)
	var y1: float = height.call(q.x, q.y)
	var c := Color(w[5], 0.0)
	var box := [p + side, q + side, q - side, p - side]
	var up := [y0, y1, y1, y0]
	for i in 4:
		var j := (i + 1) % 4
		var a: Vector2 = box[i]
		var b: Vector2 = box[j]
		var out := (b - a).orthogonal().normalized()
		m.quad(Vector3(a.x, up[i] - 0.4, a.y), Vector3(b.x, up[j] - 0.4, b.y), Vector3(b.x, up[j] + w[3], b.y), Vector3(a.x, up[i] + w[3], a.y), Vector3(out.x, 0, out.y), c)
	m.quad(Vector3(box[0].x, up[0] + w[3], box[0].y), Vector3(box[1].x, up[1] + w[3], box[1].y), Vector3(box[2].x, up[2] + w[3], box[2].y), Vector3(box[3].x, up[3] + w[3], box[3].y), Vector3.UP, c.lightened(0.12))
