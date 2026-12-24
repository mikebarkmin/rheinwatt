class_name City extends RefCounted
## The offline city pack made by tools/build_city.py: measured houses and ground of Düsseldorf, Meerbusch and Ratingen.
## Everything is in city metres (x east, z south of 51.24 N 6.75 E; y above sea level).
## Any thread may ask. Tiles are read when first needed and the ones not used for longest are dropped.

const KEEP_GROUND := 24            # tiles of 130 KB
const KEEP_HOUSES := 16            # tiles of up to a few MB; the view touches at most four
const CELL := 64.0                 # houses are sorted into these for a quick search
const LAT0 := 51.24
const LON0 := 6.75

var dir := ""
var box := Rect2()                 # where the pack knows ground and houses
const TOPS := {103745483494137: 43.25, 219746778943081: 53.0}      # the real ridge of houses with broken heights in the survey, metres above sea level

var size := 1024.0                 # side of a tile
var step := 4.0                    # ground grid
var _n := 256                      # grid steps along a tile
var _there := {}                   # Vector2i -> true, never changed after opening
var _ground := {}                  # Vector2i -> PackedByteArray, oldest use first
var _houses := {}                  # Vector2i -> Dictionary, see _unpack
var _others := {}                  # bridges and masts of the whole area, with `boxes`
var _structures := {}               # survey id -> tank, hall or golf bunker
var _gardens := {}                # 96 m chunk -> packed local positions, from build_scenery.py
var _lock := Mutex.new()           # guards the two stores, never held while reading a file


## null if the pack is missing.
static func open(from := "res://city/duesseldorf") -> City:
	if not FileAccess.file_exists(from + "/index.json"):
		return null
	var info: Variant = JSON.parse_string(FileAccess.get_file_as_string(from + "/index.json"))
	if not info is Dictionary or info.get("version") != 1.0:
		return null
	var c := City.new()
	c.dir = from
	if from == "res://city/duesseldorf":
		c._read_scenery()
	c.size = info.tile
	c.step = info.step
	c._n = roundi(c.size / c.step)
	c.box = Rect2(info.box[0], info.box[1], info.box[2] - info.box[0], info.box[3] - info.box[1])
	for t in info.tiles:
		c._there[Vector2i(int(t[0]), int(t[1]))] = true
	c._others = _unpack(_read(from + "/others.city", 1), c.size)
	var boxes: Array[Rect2] = []
	for i in c._others.get("n", 0):    # they are long, so the middle alone does not say where they are
		var b := Rect2(c._others.mid[i], Vector2.ZERO)
		for p in c._others.ring.slice(c._others.ring0[i], c._others.ring0[i + 1]):
			b = b.expand(p)
		boxes.append(b)
	c._others.boxes = boxes
	return c


func _read_scenery() -> void:
	var path := "res://city/map/structures.json"
	if FileAccess.file_exists(path):
		var labels: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
		if labels is Dictionary:
			for id: String in labels:
				_structures[id.to_int()] = labels[id]
	var file := FileAccess.open("res://city/map/gardens.bin", FileAccess.READ)
	if not file:
		return
	var data := file.get_buffer(file.get_length())
	var i := 0
	while i + 6 <= data.size():
		var key := Vector2i(data.decode_s16(i), data.decode_s16(i + 2))
		var end := i + 6 + data.decode_u16(i + 4) * 3
		if end > data.size():
			break
		_gardens[key] = data.slice(i + 6, end)
		i = end


func gardens(key: Vector2i) -> PackedByteArray:
	return _gardens.get(key, PackedByteArray())


## Degrees to city metres and back.
static func place(lat: float, lon: float) -> Vector2:
	return Vector2(deg_to_rad(lon - LON0) * 6371000.0 * cos(deg_to_rad(LAT0)), -deg_to_rad(lat - LAT0) * 6371000.0)


func covers(p: Vector2) -> bool:
	return box.has_point(p) and _there.has(Vector2i((p / size).floor()))


## Ground above sea level, 0 where there is no tile. Bridges are not part of it.
func height(p: Vector2) -> float:
	var key := Vector2i((p / size).floor())
	var g := _ground_of(key)
	if g.is_empty():
		return 0.0
	var q := (p - Vector2(key) * size) / step
	var x := clampi(int(q.x), 0, _n - 1)
	var y := clampi(int(q.y), 0, _n - 1)
	var i := y * (_n + 1) + x
	var j := i + _n + 1
	var hi := (_n + 1) * (_n + 1)      # low bytes first, then all high bytes
	var u := q.x - x
	var a := lerpf(g[i] + 256 * g[hi + i], g[i + 1] + 256 * g[hi + i + 1], u)
	var b := lerpf(g[j] + 256 * g[hi + j], g[j + 1] + 256 * g[hi + j + 1], u)
	return lerpf(a, b, q.y - y) * 0.01


## Houses whose footprint middle lies in `area`, as described in Houses. Beyond that:
##   code: int               ALKIS function, e.g. 310013041 for a church, 510091610 for a canopy
##   blind: PackedByteArray  per wall: 1 for a party wall that stands above the neighbour, windowless in reality
## Call it from a worker: a tile that is not loaded yet takes some milliseconds.
func houses(area: Rect2) -> Array:
	var out := []
	var a := Vector2i((area.position / size).floor())
	var b := Vector2i((area.end / size).floor())
	for x in range(a.x, b.x + 1):
		for y in range(a.y, b.y + 1):
			var key := Vector2i(x, y)
			var t := _houses_of(key)
			if t.is_empty():
				continue
			var corner := Vector2(key) * size
			var c0 := Vector2i(((area.position - corner) / CELL).floor()).clampi(0, t.cells - 1)
			var c1 := Vector2i(((area.end - corner) / CELL).floor()).clampi(0, t.cells - 1)
			var starts: PackedInt32Array = t.starts
			var mids: PackedVector2Array = t.mid
			for row in range(c0.y, c1.y + 1):
				for i in range(starts[row * t.cells + c0.x], starts[row * t.cells + c1.x + 1]):
					if area.has_point(mids[i]) and _structures.get(t.id[i]) != "bunker":
						out.append(_house(t, i))
	return out


## Bridges that touch `area`: like houses, `roof` being the deck (real height and slope) and `walls` empty.
## The survey gives every deck a thickness of 1 m, so `base` is not the ground below.
func bridges(area: Rect2) -> Array:
	return _other(area, true)


## Pylons (code 510021251), other masts, wind turbines and cranes: `ring`, `base` and `tall` are measured,
## `roof` is just the outline at the top and `walls` is empty. houses() leaves them out.
func masts(area: Rect2) -> Array:
	return _other(area, false)


func _other(area: Rect2, bridge: bool) -> Array:
	var out := []
	for i in _others.get("n", 0):
		if (_others.code[i] / 10000 == 53001) == bridge and area.intersects(_others.boxes[i], true):
			out.append(_house(_others, i))
	return out


## The survey stores some bridge pylons as solid blocks; scripts/landmarks.gd has the real shapes.
static func is_pylon(h: Dictionary) -> bool:
	return h.tall > 25.0 and Streets.landmarks()[1].any(func(l): return Geometry2D.get_closest_point_to_segment(h.ring[0], l[0], l[1]).distance_to(h.ring[0]) < l[2] + 4.0)


## Call this on a worker to have the ground around p ready for height() on the main thread.
func prepare(p: Vector2, around := 600.0) -> void:
	var a := Vector2i(((p - Vector2.ONE * around) / size).floor())
	var b := Vector2i(((p + Vector2.ONE * around) / size).floor())
	for x in range(a.x, b.x + 1):
		for y in range(a.y, b.y + 1):
			_ground_of(Vector2i(x, y))


func _ground_of(key: Vector2i) -> PackedByteArray:
	_lock.lock()
	var g: PackedByteArray = _ground.get(key, PackedByteArray())
	_lock.unlock()
	if g.is_empty() and _there.has(key):
		g = _read(_path(key), 0)
		_store(_ground, key, g, KEEP_GROUND)
	return g


func _houses_of(key: Vector2i) -> Dictionary:
	if not _there.has(key):
		return {}
	_lock.lock()
	var t: Dictionary = _houses.get(key, {})
	if not t.is_empty():
		_houses.erase(key)             # to the end of the queue
		_houses[key] = t
	_lock.unlock()
	if t.is_empty():
		t = _unpack(_read(_path(key), 1), size)
		_store(_houses, key, t, KEEP_HOUSES)
	return t


## Two threads may read the same tile at once; that costs a little time and nothing else.
func _store(into: Dictionary, key: Vector2i, what: Variant, keep: int) -> void:
	_lock.lock()
	into[key] = what
	while into.size() > keep:
		into.erase(into.keys()[0])
	_lock.unlock()


func _path(key: Vector2i) -> String:
	return "%s/%d_%d.city" % [dir, key.x, key.y]


## Part 0 is the ground, part 1 the houses.
static func _read(path: String, part: int) -> PackedByteArray:
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null or f.get_buffer(4).get_string_from_ascii() != "CITY":
		push_error("cannot read " + path)
		return PackedByteArray()
	var sizes: Array[int] = []
	for i in 4:
		sizes.append(f.get_32())
	if part == 1:
		f.seek(f.get_position() + sizes[0])
	return f.get_buffer(sizes[part * 2]).decompress(sizes[part * 2 + 1], FileAccess.COMPRESSION_ZSTD)


## Cuts the block written by pack_houses in build_city.py into typed arrays, which the engine does natively.
static func _unpack(data: PackedByteArray, side: float) -> Dictionary:
	if data.size() < 20:
		return {}
	var at := [20]
	var cut := func(bytes: int) -> PackedByteArray:
		at[0] += bytes
		return data.slice(at[0] - bytes, at[0])
	var count := data.slice(0, 20).to_int32_array()
	var n := count[0]
	var t := {n = n, id = cut.call(n * 8).to_int64_array(), mid = cut.call(n * 8).to_vector2_array(), base = cut.call(n * 8).to_vector2_array(),
		code = cut.call(n * 4).to_int32_array(), use = cut.call(n * 4).to_int32_array(),
		ring0 = cut.call(n * 4 + 4).to_int32_array(), roof0 = cut.call(n * 4 + 4).to_int32_array(), wall0 = cut.call(n * 4 + 4).to_int32_array(),
		point0 = cut.call(count[1] * 4 + 4).to_int32_array(), blind = cut.call(ceili(count[1] / 4.0) * 4),
		cells = roundi(side / CELL)}
	t.ring = cut.call(count[2] * 8).to_vector2_array()
	t.roof = cut.call(count[3] * 12).to_vector3_array()
	t.wall = cut.call(count[4] * 12).to_vector3_array()
	# the file is sorted by cell, row by row; note where each cell starts
	var starts := PackedInt32Array()
	starts.resize(t.cells * t.cells + 1)
	starts.fill(n)
	var next := 0
	for i in n:
		var c := Vector2i((t.mid[i].posmod(side) / CELL).floor())
		while next <= c.y * t.cells + c.x:
			starts[next] = i
			next += 1
	t.starts = starts
	return t


## A house whose survey has single roof corners far above the real ridge.
func _lowered(t: Dictionary, i: int, walls: Array[PackedVector3Array], w0: int, w1: int) -> Dictionary:
	var top: float = TOPS[t.id[i]]
	var roof: PackedVector3Array = t.roof.slice(t.roof0[i], t.roof0[i + 1])
	for n in roof.size():
		roof[n].y = minf(roof[n].y, top)
	for wall in walls.size():
		var points := walls[wall]
		for n in points.size():
			points[n].y = minf(points[n].y, top)
		walls[wall] = points
	return {id = t.id[i], industry = _structures.get(t.id[i], ""), use = t.use[i], code = t.code[i], base = t.base[i].x, tall = minf(t.base[i].y, top - t.base[i].x),
		ring = t.ring.slice(t.ring0[i], t.ring0[i + 1]), roof = roof, walls = walls, blind = t.blind.slice(w0, w1)}


func _house(t: Dictionary, i: int) -> Dictionary:
	var w0: int = t.wall0[i]
	var w1: int = t.wall0[i + 1]
	var walls: Array[PackedVector3Array] = []
	var points: PackedVector3Array = t.wall
	var from: PackedInt32Array = t.point0
	for k in range(w0, w1):
		walls.append(points.slice(from[k], from[k + 1]))
	if TOPS.has(t.id[i]):
		return _lowered(t, i, walls, w0, w1)
	return {id = t.id[i], industry = _structures.get(t.id[i], ""), use = t.use[i], code = t.code[i], base = t.base[i].x, tall = t.base[i].y,
		ring = t.ring.slice(t.ring0[i], t.ring0[i + 1]), roof = t.roof.slice(t.roof0[i], t.roof0[i + 1]),
		walls = walls, blind = t.blind.slice(w0, w1)}
