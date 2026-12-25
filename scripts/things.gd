class_name Things extends RefCounted
## Street furniture at its mapped place: city/map/furniture.bin (tools/build_furniture.py) with the models of Furniture.
## All objects of a chunk become two meshes: tall ones (lamps, stops, lights) that are seen from afar, and small ones.

const FILE := "res://city/map/furniture.bin"
const MORE := "res://city/map/life.json"      # terraces, stalls, scooters, herds, see tools/build_life.py
const CELL := 96.0
const TALL := [0, 1, 2, 3, 4, 5, 6, 9, 10, 12, 22, 26, 27, 28]     # numbers in Furniture.KINDS
const STOPS := [3, 4]

static var _shared: Things

var count := 0
var spots := PackedFloat32Array()      # x, z, turn
var kinds := PackedByteArray()
var guessed := PackedByteArray()
var looks := PackedByteArray()         # which one of its kind, see Furniture.looks
var life := {}                         # the rest of life.json: herds, busy, churches
var placed := {}                       # number -> where build() has put it, for those who sit on it or walk round it; guarded by _lock
var _grid := {}                        # cell -> numbers
var _footprints: Array[Vector2] = []
var _parts := []                       # kind -> look -> [points, normals, colours], every triangle on its own
var _lock := Mutex.new()


## Call once on the main thread before chunks are built. Null while the file is not installed.
static func shared() -> Things:
	if _shared == null and FileAccess.file_exists(FILE):
		_shared = Things.new()
		_shared._load()
	return _shared


## Places of one kind of thing (its number in Furniture.KINDS) within some metres.
func stops(p: Vector2, far: float, kind: int) -> PackedVector2Array:
	var out := PackedVector2Array()
	var low := Vector2i(((p - Vector2(far, far)) / CELL).floor())
	var top := Vector2i(((p + Vector2(far, far)) / CELL).floor())
	for x in range(low.x, top.x + 1):
		for y in range(low.y, top.y + 1):
			for i: int in _grid.get(Vector2i(x, y), PackedInt32Array()):
				var q := Vector2(spots[i * 3], spots[i * 3 + 1])
				if kinds[i] == kind and q.distance_to(p) < far: out.append(q)
	return out


func _load() -> void:
	var f := FileAccess.open(FILE, FileAccess.READ)
	f.seek(4)
	count = f.get_32()
	spots = f.get_buffer(count * 12).to_float32_array()
	kinds = f.get_buffer(count)
	guessed = f.get_buffer(count)
	looks.resize(count)
	for i in count:
		looks[i] = (i * 7 + i / 11) % Furniture.looks(kinds[i])
	_read_life()
	for i in count:
		_grid.get_or_add(Vector2i((Vector2(spots[i * 3], spots[i * 3 + 1]) / CELL).floor()), PackedInt32Array()).append(i)
	for k in Furniture.KINDS.size():
		_footprints.append(Vector2.ZERO)
		_parts.append([])
		for look in Furniture.looks(k): _add_part(k, look)


func _read_life() -> void:
	if not FileAccess.file_exists(MORE): return
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(MORE))
	if not data is Dictionary: return
	life = data
	for t: Array in life.things:
		var k := Furniture.KINDS.find(t[0])
		if k < 0: continue
		spots.append_array([t[1], t[2], t[3]])
		kinds.append(k)
		guessed.append(1)
		looks.append(int(t[4]) % Furniture.looks(k))
		count += 1
	life.erase("things")


func _add_part(k: int, look: int) -> void:
	var a := Furniture.mesh(k, look).surface_get_arrays(0)
	var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	# Keep low parts and shelter roofs clear. Tall lamp arms may overhang.
	var extent := Vector2.ZERO
	for point in v:
		if point.y <= 2.8:
			extent = extent.max(Vector2(point.x, point.z).abs())
	_footprints[k] = _footprints[k].max(extent)
	var n: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
	var c: PackedColorArray = a[Mesh.ARRAY_COLOR]
	if a[Mesh.ARRAY_INDEX] != null:
		var fv := PackedVector3Array()
		var fn := PackedVector3Array()
		var fc := PackedColorArray()
		for i: int in a[Mesh.ARRAY_INDEX]:
			fv.append(v[i])
			fn.append(n[i])
			fc.append(c[i])
		_parts[k].append([fv, fn, fc])
	else:
		_parts[k].append([v, n, c])


## Where object i really stands, or null while its piece of land is not there.
func spot_of(i: int) -> Variant:
	_lock.lock()
	var p: Variant = placed.get(i)
	_lock.unlock()
	return p


## Numbers of the objects inside a box.
func inside(box: Rect2) -> PackedInt32Array:
	var out := PackedInt32Array()
	for x in range(floori(box.position.x / CELL), floori(box.end.x / CELL) + 1):
		for y in range(floori(box.position.y / CELL), floori(box.end.y / CELL) + 1):
			for i: int in _grid.get(Vector2i(x, y), PackedInt32Array()):
				if box.has_point(place(i)):
					out.append(i)
	return out


## Whether p lies below the roof of a stop, or so close that a trunk there would stand in it.
func roofed(p: Vector2) -> bool:
	for i in inside(Rect2(p, Vector2.ZERO).grow(5.0)):
		if not Furniture.KINDS[kinds[i]].ends_with("shelter"): continue
		var q := (p - place(i)).rotated(spots[i * 3 + 2]).abs()
		if q.x < _footprints[kinds[i]].x + 0.7 and q.y < _footprints[kinds[i]].y + 0.7: return true
	return false


## The nearest stop post, -1 if there is none.
func stop_near(p: Vector2) -> int:
	var best := 14.0
	var found := -1
	for i in inside(Rect2(p, Vector2.ZERO).grow(best)):
		if kinds[i] in STOPS and place(i).distance_to(p) < best:
			best = place(i).distance_to(p)
			found = i
	return found


func place(i: int) -> Vector2:
	return Vector2(spots[i * 3], spots[i * 3 + 1])


## Project the rotated footprint onto the direction away from each street.
## Check again after moving at junctions. Omit an object if there is no room nearby.
static func beside(net: Streets, origin: Vector2, extent: Vector2, angle := 0.0) -> Vector2:
	var nearby := net.inside(Rect2(origin, Vector2.ZERO).grow(20.0))
	var axis := Vector2.from_angle(-angle)
	var p := origin
	for attempt in 5:
		var moved := false
		for s in nearby:
			var way := net.sway[s]
			if net.kind[way] > 19 or net.has_flag(s, Streets.TUNNEL):
				continue
			var a := net.flat(net.sa[s])
			var b := net.flat(net.sb[s])
			var delta := p - Geometry2D.get_closest_point_to_segment(p, a, b)
			var gap := delta.length()
			var half := maxf(net.width[way] / 20.0, 1.25 if net.sride[s] == 1 else 0.75)      # room to pass on a narrow path
			if gap > half + extent.length() + Roam.CUT:
				continue
			var normal := delta / gap if gap > 0.001 else (b - a).orthogonal().normalized()
			var span := absf(normal.dot(axis)) * extent.x + absf(normal.cross(axis)) * extent.y
			var need := half + span + Roam.CUT
			if gap < need:
				p += normal * (need - gap + 0.01)
				if p.distance_squared_to(origin) > 16.0:
					return Vector2.INF
				moved = true
		if not moved:
			return p
	return Vector2.INF


## walls: [[box, outline], ...] of the houses, see ChunkBuilder.outlines. What the map puts inside a house stands in front of the wall.
func roadside(net: Streets, i: int, blocked := Callable(), walls := []) -> Vector2:
	var angle := spots[i * 3 + 2]
	var extent := _footprints[kinds[i]]
	var p := beside(net, place(i), extent, angle)
	if p.is_finite() and not walls.is_empty() and inside_house(p, walls) >= 0:
		p = _before_wall(p, walls[inside_house(p, walls)][1], minf(extent.x, extent.y) + 0.15)
		p = beside(net, p, extent, angle) if p.is_finite() else p
		if not p.is_finite() or inside_house(p, walls) >= 0:
			return Vector2.INF
	if p.is_finite() and blocked.is_valid():
		var axis := Vector2.from_angle(-angle)
		if blocked.call(p, axis * extent.x, axis.orthogonal() * extent.y):
			return Vector2.INF
	return p


## Number of the house around p, -1 outside.
static func inside_house(p: Vector2, walls: Array) -> int:
	for k in walls.size():
		if (walls[k][0] as Rect2).has_point(p) and Geometry2D.is_point_in_polygon(p, walls[k][1]):
			return k
	return -1


## The nearest place in front of a wall, up to 2 m away.
static func _before_wall(p: Vector2, ring: PackedVector2Array, gap: float) -> Vector2:
	var best := 2.0
	var out := Vector2.INF
	for k in ring.size():
		var q := Geometry2D.get_closest_point_to_segment(p, ring[k - 1], ring[k])
		if q.distance_to(p) < best:
			best = q.distance_to(p)
			out = q + ((q - p).normalized() if best > 0.01 else Vector2.ZERO) * gap
	return out


## Height an object stands at: on the pavement of its street, else on the ground.
static func stand(net: Streets, p: Vector2, ground: float) -> float:
	var best := INF
	var y := ground
	for s in net.inside(Rect2(p, Vector2.ZERO).grow(12.0)):
		if net.sride[s] == 0 or net.has_flag(s, Streets.TUNNEL):
			continue
		var a := net.node(net.sa[s])
		var b := net.node(net.sb[s])
		var ab := Vector2(b.x - a.x, b.z - a.z)
		var t := clampf((p - Vector2(a.x, a.z)).dot(ab) / maxf(ab.length_squared(), 0.01), 0.0, 1.0)
		var beyond := p.distance_to(Vector2(a.x, a.z) + ab * t) - net.reach(net.sway[s])
		var over := net.has_flag(s, Streets.BRIDGE)
		var far := beyond + (3.0 if over else 0.0)      # what stands below a bridge belongs to the street there
		if beyond < (0.6 if over else 1.6) and far < best:
			best = far
			var h := lerpf(a.y, b.y, t) + 0.08
			y = h if over else maxf(ground, h - 0.6 * clampf(beyond / 1.6, 0.0, 1.0))
	return y


## A shelter moves up to a metre forwards or back, so that all its posts stand on the platform.
func _all_on(i: int, p: Vector2, base: Vector2, height: Callable) -> Vector2:
	var side := Vector2.from_angle(-spots[i * 3 + 2])
	var size := _footprints[kinds[i]] - Vector2(0.25, 0.25)
	var y: float = height.call(p.x - base.x, p.y - base.y)
	var best := p
	var most := -1
	for k: int in [0, 1, -1, 2, -2, 3, -3, 4, -4, 5, -5]:
		var c := p + side.orthogonal() * k * 0.2
		var on := 0
		for e: Vector2 in [Vector2(1, 1), Vector2(1, -1), Vector2(-1, 1), Vector2(-1, -1)]:
			var q := c + side * e.x * size.x + side.orthogonal() * e.y * size.y - base
			var h: float = height.call(q.x, q.y)
			if h > y - 0.2: on += 1
		if on > most:
			most = on
			best = c
	return best


## {tall, small}: arrays of one mesh each, empty if there is nothing. height: ground at a point of the chunk.
func build(net: Streets, base: Vector2, size: float, height: Callable, blocked := Callable(), walls := []) -> Dictionary:
	var out := {tall = [], small = []}
	var v := [PackedVector3Array(), PackedVector3Array()]
	var n := [PackedVector3Array(), PackedVector3Array()]
	var c := [PackedColorArray(), PackedColorArray()]
	for i in inside(Rect2(base, Vector2.ONE * size)):
		if kinds[i] == 12 and LandmarksCenter.is_pillar(place(i)): continue      # with a figure on top: a sight
		if kinds[i] == 1 and LandmarksCenter.replaces(place(i)): continue
		var p := roadside(net, i, blocked, walls)
		if not p.is_finite():
			continue
		if Furniture.KINDS[kinds[i]].ends_with("shelter"): p = _all_on(i, p, base, height)
		var q := p - base
		var turn := Basis(Vector3.UP, spots[i * 3 + 2])
		var m := 0 if kinds[i] in TALL else 1
		var part: Array = _parts[kinds[i]][looks[i]]
		var y := stand(net, p, height.call(q.x, q.y))
		_lock.lock()
		placed[i] = Vector3(p.x, y, p.y)
		_lock.unlock()
		v[m].append_array(Transform3D(turn, Vector3(q.x, y, q.y)) * (part[0] as PackedVector3Array))
		n[m].append_array(Transform3D(turn, Vector3.ZERO) * (part[1] as PackedVector3Array))
		c[m].append_array(part[2])
	for m in 2:
		if not v[m].is_empty():
			var a := []
			a.resize(Mesh.ARRAY_MAX)
			a[Mesh.ARRAY_VERTEX] = v[m]
			a[Mesh.ARRAY_NORMAL] = n[m]
			a[Mesh.ARRAY_COLOR] = c[m]
			out[["tall", "small"][m]] = a
	return out
