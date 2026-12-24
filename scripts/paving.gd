class_name Paving extends RefCounted
## The streets and paths of one square of land with clean edges: roadway, parking strips, kerbs, pavements and markings.
## Runs on worker threads. The road being ridden (World) lies LOW above it and hides its own street.

const LOW := 0.26                  # below the height in the map
const HEAD := 0.07                 # the same where a bridge begins
const GROUND := 0.50               # and the land below the streets
const KERB := 0.11
const PATH := 0.12                 # paths lie over the pavement that they cross
const SKIRT := 0.5                 # the strip that runs out into the land
const PIECE := 48.0
const TAPER := 6.0                 # where the width changes from one street to the next

const ASPHALT := Color("7f86a6")
const LOOSE := Color("cbb487")
const GRIT := Color("bdb5a4")
const STONES := Color("b3adb0")
const FLAGS := Color("c9c3b8")
const RED := Color("c98474")
const BRICK := Color("b5705f")
const DYKE := Rect2(-3700, -6750, 1750, 2700)      # city metres: the dyke of Meerbusch, whose paths are paved in red
const PARKING := Color("a19fae")
const PAVEMENT := Color("bfbfca")
const STONE := Color("a9a8b4")
const FACE := Color("7d7c8a")
const WHITE := Color("f4f4f4")

var net: Streets
var base := Vector2.ZERO
var size := 96.0
var picture: Image                 # the painted ground, for the colours of the land
var strips := []                   # the same for level(): start, direction, reach, length, heights of the ends, edges right and left, path, box
var near := []                     # streets in and around the square
var arms := {}                     # node -> its streets
var heights := {}                  # node -> height of the paving there
var mine := []                     # what _stations returns for every street and path here
var roads := []                    # [segment, box, outline] of every roadway near
var v := PackedVector3Array()
var n := PackedVector3Array()
var c := PackedColorArray()
var edge_v := PackedVector3Array() # the strips that run out into the land
var edge_c := PackedColorArray()


static func tone(streets: Streets, way: int) -> Color:
	var k := streets.kind[way]
	if k in [16, 18] and streets.made[way] == 2 and DYKE.has_point(streets.flat(streets.sa[streets.sway.bsearch(way)])):
		return BRICK
	if streets.made[way] == 1 and k in [3, 4, 5, 6, 7]:      # gravel or fine grit between houses, not a field lane of sand
		return GRIT
	return LOOSE if streets.made[way] == 1 else STONES if streets.made[way] == 2 else RED if k == 16 else FLAGS if k in [14, 17] else ASPHALT


static func shows(streets: Streets, s: int) -> bool:
	return streets.kind[streets.sway[s]] < 20 and not streets.has_flag(s, Streets.BRIDGE | Streets.TUNNEL)


## Height of the paving at a node. The ridden road is rounded, so near a hilltop it runs a little lower than its street.
static func node_height(streets: Streets, node: int, touching: Array) -> float:
	var y := streets.nodes[node * 3 + 1]
	var steep := 0.0
	for s: int in touching:
		if streets.has_flag(s, Streets.BRIDGE):
			return y - HEAD
		var a := streets.node(streets.sa[s])
		var b := streets.node(streets.sb[s])
		steep = maxf(steep, absf(b.y - a.y) / maxf(Vector2(b.x - a.x, b.z - a.z).length(), 1.0))
	return y - LOW - minf(steep * 3.0, 0.35)


## The same for one node, anywhere.
static func height_at(streets: Streets, node: int) -> float:
	var c := Vector2i(((streets.flat(node) - streets._origin) / streets._cell).floor()).clamp(Vector2i.ZERO, streets._dims - Vector2i.ONE)
	var cell := c.y * streets._dims.x + c.x
	var touching := []
	for k in range(streets._gfirst[cell], streets._gfirst[cell + 1]):       # a cell lists all that comes near it
		var s := streets._gseg[k]
		if (streets.sa[s] == node or streets.sb[s] == node) and streets.kind[streets.sway[s]] < 20 and not streets.has_flag(s, Streets.TUNNEL):
			touching.append(s)
	return node_height(streets, node, touching)


## {road = arrays, edge = arrays}, either may be empty. Points are metres from the corner of the square.
func build(ground: Image, beds := []) -> Dictionary:
	picture = ground
	_all()
	for b: Array in beds:
		_bed(b[0], b[1], b[2])
	return {road = _arrays(v, n, c, base.posmod(4096.0)), edge = _arrays(edge_v, PackedVector3Array(), edge_c, base)}


func _init(streets: Streets, from: Vector2, wide: float) -> void:
	net = streets
	base = from
	size = wide
	for s in net.inside(Rect2(base, Vector2.ONE * size).grow(PIECE / 2.0 + 2.0)):
		if net.kind[net.sway[s]] < 20 and not net.has_flag(s, Streets.TUNNEL):
			near.append(s)
			arms.get_or_add(net.sa[s], []).append(s)
			arms.get_or_add(net.sb[s], []).append(s)


func _arrays(points: PackedVector3Array, ups: PackedVector3Array, tones: PackedColorArray, o: Vector2) -> Array:
	if points.is_empty():
		return []
	if ups.is_empty():
		ups.resize(points.size())
		ups.fill(Vector3.UP)
	var spots := PackedVector2Array()
	spots.resize(points.size())
	for i in points.size():
		spots[i] = Vector2(points[i].x + o.x, points[i].z + o.y)
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = points
	a[Mesh.ARRAY_NORMAL] = ups
	a[Mesh.ARRAY_COLOR] = tones
	a[Mesh.ARRAY_TEX_UV] = spots
	return a


func _all() -> void:
	var box := Rect2(base, Vector2.ONE * size)
	var reach := box.grow(8.0)
	for s: int in near:
		if net.has_flag(s, Streets.BRIDGE):
			continue
		if not Rect2(net.flat(net.sa[s]), Vector2.ZERO).expand(net.flat(net.sb[s])).grow(net.reach(net.sway[s])).intersects(reach):
			continue
		var x := _stations(s)
		if x.is_empty():
			continue
		mine.append(x)
		_note(x)
		if net.kind[net.sway[s]] < 14:
			var ring := PackedVector2Array()
			var list: Array = x[3]
			for st: PackedFloat32Array in list:
				ring.append(_point(x, st, st[3], 1))
			ring.append(_point(x, list[-1], 0.0, 1))      # the node itself: both sides may bend towards the street
			for i in range(list.size() - 1, -1, -1):
				ring.append(_point(x, list[i], list[i][8], -1))
			ring.append(x[1])
			roads.append([s, _box(ring), ring])
	for x: Array in mine:
		_street(x, box)


## The topmost paving at a point of this square: [height, 0 roadway, 1 pavement, 2 path], or [NAN, -1] beside the streets.
## `among`: what beside() has found for the surroundings, to ask many points of a small place.
func level(p: Vector2, among: Array = strips) -> Array:
	var best := [NAN, -1]
	for x: Array in among:
		var d: Vector2 = p - x[0]
		var side: float = (x[1] as Vector2).cross(d)
		if absf(side) > x[2]:
			continue
		var far: float = d.dot(x[1]) / x[3]
		if far < 0.0 or far > 1.0:
			continue
		var edge: Vector3 = x[6] if side > 0.0 else x[7]
		if absf(side) > edge.z:
			continue
		var y := lerpf(x[4], x[5], far)
		var what: int = 2 if x[8] else 1 if absf(side) > edge.y else 0
		if what == 0 and absf(side) <= edge.x:       # a roadway cuts through the pavements of others
			return [y, 0]
		y += [0.0, KERB, PATH][what]
		if best[1] < 0 or y > best[0]:
			best = [y, what]
	return best


## The strips level() has to look at for points between a and b.
func beside(a: Vector2, b: Vector2) -> Array:
	var box := Rect2(a, Vector2.ZERO).expand(b).grow(0.1)
	return strips.filter(func(x: Array) -> bool: return box.intersects(x[9]))


func _note(x: Array) -> void:
	var list: Array = x[3]
	var way := net.sway[x[0]]
	var right := _levels(way, true)
	var left := _levels(way, false)
	var most := maxf(right.z, left.z)
	var long: float = list[-1][0]
	strips.append([x[1], x[2], most, long, list[0][1], list[-1][1], right, left, net.kind[way] >= 14, Rect2(x[1], Vector2.ZERO).expand((x[1] as Vector2) + (x[2] as Vector2) * long).grow(most)])


static func _box(ring: PackedVector2Array) -> Rect2:
	var around := Rect2(ring[0], Vector2.ZERO)
	for p in ring:
		around = around.expand(p)
	return around


## Height of the paving at a node.
func at_node(node: int) -> float:
	if not heights.has(node):
		var inner := Rect2(base, Vector2.ONE * size).grow(PIECE / 2.0).has_point(net.flat(node))
		heights[node] = node_height(net, node, arms[node]) if inner else height_at(net, node)
	return heights[node]


## Distances from the middle of a street to the edge of its roadway, its parking strip and its pavement, on one side.
func _levels(way: int, right: bool) -> Vector3:
	var h := maxf(net.width[way] / 20.0, 0.75)
	var q := h + (net.park_r[way] if right else net.park_l[way]) / 10.0
	return Vector3(h, q, q + (net.walk_r[way] if right else net.walk_l[way]) / 10.0)


## How a street ends at a node, looking away from it. For its right and then its left side: slant, three levels, 1 if it goes on there.
func _end(s: int, node: int) -> PackedFloat32Array:
	var way := net.sway[s]
	var ahead := net.sa[s] == node
	var here := net.flat(node)
	var far := net.flat(net.sb[s] if ahead else net.sa[s])
	var dir := (far - here).angle()
	var long := here.distance_to(far)
	var road := net.kind[way] < 14
	var best := [-1, -1]
	var angle := [TAU, TAU]
	for x: int in arms.get(node, []):
		if x == s or (net.kind[net.sway[x]] < 14) != road:
			continue
		var there := net.flat(net.sb[x] if net.sa[x] == node else net.sa[x])
		var turn := fposmod((there - here).angle() - dir, TAU)
		if turn < angle[0]:
			angle[0] = turn
			best[0] = x
		if TAU - turn < angle[1]:
			angle[1] = TAU - turn
			best[1] = x
	var out := PackedFloat32Array()
	for k in 2:
		var own := _levels(way, ahead == (k == 0))
		var x: int = best[k]
		var phi: float = angle[k]
		if x < 0 or phi < 1.7 or phi > 5.0:      # a corner: both run on into the junction and are cut there
			out.append_array([0.0, own.x, own.y, own.z, 0.0])
			continue
		var other := _levels(net.sway[x], (net.sa[x] == node) == (k == 1))
		var h := (own.x + other.x) / 2.0
		var q := (own.y + other.y) / 2.0
		var o := q
		if own.z > own.y + 0.05:
			o = (own.z + other.z) / 2.0 if other.z > other.y + 0.05 else q + own.z - own.y
		var room := minf(long, net.flat(net.sa[x]).distance_to(net.flat(net.sb[x]))) * 0.45 / o
		out.append_array([minf(1.0 / tan(phi / 2.0), room), h, q, o, 1.0])
	return out


## [segment, start, direction, stations]. A station is [metres along, height, and for the right and the left side
## slant, edge of the roadway, of the parking strip, of the pavement, 1 if it goes on].
func _stations(s: int) -> Array:
	var a := net.flat(net.sa[s])
	var b := net.flat(net.sb[s])
	var long := a.distance_to(b)
	if long < 0.05:
		return []
	var from := _end(s, net.sa[s])
	var upto := _end(s, net.sb[s])
	var r := _levels(net.sway[s], true)
	var l := _levels(net.sway[s], false)
	var y0 := at_node(net.sa[s])
	var y1 := at_node(net.sb[s])
	var list := [PackedFloat32Array([0.0, y0]) + from]
	if long > TAPER * 2.4:
		var cuts := PackedFloat32Array()
		if _differs(from, r, l):
			cuts.append(TAPER)
		var many := ceili(long / PIECE)
		for i in range(1, many):
			cuts.append(long * i / many)
		if _differs(upto, l, r):
			cuts.append(long - TAPER)
		cuts.sort()
		for d in cuts:
			if d > list[-1][0] + 1.0:
				list.append(PackedFloat32Array([d, lerpf(y0, y1, d / long), 0.0, r.x, r.y, r.z, 1.0, 0.0, l.x, l.y, l.z, 1.0]))
	# seen from the far end right and left are swapped, and the slant points back
	list.append(PackedFloat32Array([long, y1, -upto[5], upto[6], upto[7], upto[8], upto[9], -upto[0], upto[1], upto[2], upto[3], upto[4]]))
	return [s, a, (b - a) / long, list]


func _differs(end: PackedFloat32Array, r: Vector3, l: Vector3) -> bool:
	return absf(end[1] - r.x) + absf(end[2] - r.y) + absf(end[3] - r.z) + absf(end[6] - l.x) + absf(end[7] - l.y) + absf(end[8] - l.z) > 0.2


## The place x metres beside the middle at a station; side 1 right, -1 left.
func _point(street: Array, st: PackedFloat32Array, x: float, side: int) -> Vector2:
	var t: Vector2 = street[2]
	return street[1] + t * (st[0] + st[2 if side > 0 else 7] * x) + Vector2(-t.y, t.x) * (x * side)


func _street(x: Array, box: Rect2) -> void:
	var s: int = x[0]
	var way := net.sway[s]
	var road := net.kind[way] < 14
	var col := tone(net, way)
	var list: Array = x[3]
	var others := []
	var line := Rect2(x[1], Vector2.ZERO).expand(_point(x, list[-1], 0.0, 1)).grow(net.reach(way) + 1.0)
	for r: Array in roads:
		if r[0] != s and line.intersects(r[1]):
			others.append(r)
	# stones lie a hair below asphalt, so that two streets never fight for the same place
	var lift := -0.006 * net.made[way]
	var any := false
	for i in list.size() - 1:
		var f: PackedFloat32Array = list[i]
		var g: PackedFloat32Array = list[i + 1]
		if not box.has_point(x[1] + x[2] * ((f[0] + g[0]) / 2.0)):
			continue
		any = true
		if not road:
			_path(x, f, g, others, col)
			continue
		var m0 := _up(_point(x, f, 0.0, 1), f[1] + lift)
		var m1 := _up(_point(x, g, 0.0, 1), g[1] + lift)
		for side: int in [1, -1]:
			var o := 3 if side > 0 else 8
			var e0 := _up(_point(x, f, f[o], side), f[1] + lift)
			var e1 := _up(_point(x, g, g[o], side), g[1] + lift)
			if side > 0:
				_quad(m0, e0, m1, e1, col)
			else:
				_quad(e0, m0, e1, m1, col)
			if f[o + 1] + g[o + 1] > f[o] + g[o] + 0.3:
				_strip(x, f, g, side, o, o + 1, 0.004, others, PARKING, false)
			if f[o + 2] + g[o + 2] > f[o + 1] + g[o + 1] + 0.3:
				_strip(x, f, g, side, o + 1, o + 2, KERB, others, PAVEMENT, true)
			else:
				_skirt(x, f, g, side, o + 1, 0.0)
	if any and road and net.made[way] == 0:
		_marks(x, box)


func _path(x: Array, f: PackedFloat32Array, g: PackedFloat32Array, others: Array, col: Color) -> void:
	var ring := PackedVector2Array([_point(x, f, f[8], -1), _point(x, f, 0.0, 1), _point(x, f, f[3], 1), _point(x, g, g[3], 1), _point(x, g, 0.0, 1), _point(x, g, g[8], -1)])
	var left := _cut(ring, others + _deck_ends(x[0]))
	if left.size() == 1 and left[0] == ring:
		var m0 := _up(ring[1], f[1] + PATH)
		var m1 := _up(ring[4], g[1] + PATH)
		_quad(_up(ring[0], f[1] + PATH), m0, _up(ring[5], g[1] + PATH), m1, col)
		_quad(m0, _up(ring[2], f[1] + PATH), m1, _up(ring[3], g[1] + PATH), col)
		_skirt(x, f, g, 1, 3, PATH)
		_skirt(x, f, g, -1, 8, PATH)
		return
	for part: PackedVector2Array in left:
		_fill(x, f, g, part, PATH, col)
		for i in part.size():
			var p := part[i]
			var q := part[(i + 1) % part.size()]
			if p.distance_squared_to(q) < 0.0004:
				continue
			var a := _along(x, f, g, p)
			var b := _along(x, f, g, q)
			if maxf(a.x, b.x) < 0.004 or minf(a.x, b.x) > 0.996:
				continue                       # an end, where the next piece goes on
			_run_out(x, f, g, p, q, part, PATH, not (_is_at(f, g, a, 3 if a.y > 0.0 else 8) and _is_at(f, g, b, 3 if b.y > 0.0 else 8)))


## Whether a place (from _along) lies on the line of a level.
func _is_at(f: PackedFloat32Array, g: PackedFloat32Array, u: Vector2, level: int) -> bool:
	return absf(absf(u.y) - lerpf(f[level], g[level], clampf(u.x, 0.0, 1.0))) < 0.05


## A band beside the roadway between two levels (indices into a station), without what lies in other roadways.
func _strip(x: Array, f: PackedFloat32Array, g: PackedFloat32Array, side: int, from: int, upto: int, lift: float, others: Array, col: Color, kerb: bool) -> void:
	var ring := PackedVector2Array([_point(x, f, f[from], side), _point(x, f, f[upto], side), _point(x, g, g[upto], side), _point(x, g, g[from], side)])
	var left := _cut(ring, others)
	var ends := 6 if side > 0 else 11
	if left.size() == 1 and left[0] == ring:
		var a := _up(ring[0], f[1] + lift)
		var b := _up(ring[1], f[1] + lift)
		var d := _up(ring[3], g[1] + lift)
		var e := _up(ring[2], g[1] + lift)
		if side > 0:
			_quad(a, b, d, e, col)
		else:
			_quad(b, a, e, d, col)
		if kerb:
			var t: Vector2 = x[2]
			_stone(a, d, Vector2(-t.y, t.x) * side)
			_skirt(x, f, g, side, upto, KERB)
			if f[ends] == 0.0:             # nothing goes on here
				_stone(a, b, t)
			if g[ends] == 0.0:
				_stone(d, e, -t)
		return
	for part: PackedVector2Array in left:
		if _area(part) < 5.0 and not _goes_on(x, f, g, part, ends):
			continue                       # a splinter between the roadways of a divided junction
		_fill(x, f, g, part, lift, col)
		if not kerb:
			continue
		for i in part.size():
			var p := part[i]
			var q := part[(i + 1) % part.size()]
			if p.distance_squared_to(q) < 0.0004:
				continue
			var a := _along(x, f, g, p)
			var b := _along(x, f, g, q)
			if maxf(a.x, b.x) < 0.004 and f[ends] > 0.0 or minf(a.x, b.x) > 0.996 and g[ends] > 0.0:
				continue
			if _is_at(f, g, a, upto) and _is_at(f, g, b, upto):
				_run_out(x, f, g, p, q, part, lift, false)
			else:
				_stone(_up(p, lerpf(f[1], g[1], clampf(a.x, 0.0, 1.0)) + lift), _up(q, lerpf(f[1], g[1], clampf(b.x, 0.0, 1.0)) + lift), -_outside(p, q, part))


## Whether a shape reaches an end where the next piece carries on.
func _goes_on(x: Array, f: PackedFloat32Array, g: PackedFloat32Array, ring: PackedVector2Array, ends: int) -> bool:
	for p in ring:
		var u := _along(x, f, g, p).x
		if u < 0.004 and f[ends] > 0.0 or u > 0.996 and g[ends] > 0.0:
			return true
	return false


static func _outside(p: Vector2, q: Vector2, ring: PackedVector2Array) -> Vector2:
	var out := (q - p).orthogonal().normalized()
	return -out if Geometry2D.is_point_in_polygon((p + q) / 2.0 + out * 0.02, ring) else out


## What is left of a shape outside the other roadways; the shape itself if none lies in it.
func _cut(ring: PackedVector2Array, others: Array) -> Array:
	if others.is_empty():
		return [ring]
	var around := _box(ring)
	var left := [ring]
	for r: Array in others:
		if not around.intersects(r[1]):
			continue
		var next := []
		for part: PackedVector2Array in left:
			var hit := 0.0
			for o in Geometry2D.intersect_polygons(part, r[2]):
				hit += _area(o)
			if hit < 0.02:
				next.append(part)
				continue
			for o in Geometry2D.clip_polygons(part, r[2]):
				if _area(o) > 0.03 and not Geometry2D.is_polygon_clockwise(o):       # clockwise: a hole
					next.append(_without_tongues(o))
		left = next
	return left


## Where two outlines only touch, clipping leaves tongues without any width between them.
static func _without_tongues(ring: PackedVector2Array) -> PackedVector2Array:
	var out := ring.duplicate()
	var i := 0
	while i < out.size() and out.size() > 3:
		var p := out[i - 1]
		var q := out[i]
		var next := out[(i + 1) % out.size()]
		if p.distance_squared_to(q) < 0.0001 or (q - p).dot(next - q) < 0.0 and absf((q - p).normalized().cross((next - q).normalized())) < 0.03:
			out.remove_at(i)
			i = maxi(i - 2, 0)
		else:
			i += 1
	return out


## The first metres of the roadway on bridges that begin at an end of a path: it stops there as at any other street.
func _deck_ends(s: int) -> Array:
	var out := []
	for node: int in [net.sa[s], net.sb[s]]:
		for x: int in arms.get(node, []):
			if net.has_flag(x, Streets.BRIDGE) and net.kind[net.sway[x]] < 14:
				var here := net.flat(node)
				var t := (net.flat(net.sb[x] if net.sa[x] == node else net.sa[x]) - here).normalized() * 8.0
				var w := t.orthogonal().normalized() * (net.width[net.sway[x]] / 20.0)
				var ring := PackedVector2Array([here + w, here - w, here + t - w, here + t + w])
				out.append([x, _box(ring), ring])
	return out


static func _area(ring: PackedVector2Array) -> float:
	var sum := 0.0
	for i in ring.size():
		sum += (ring[i - 1] - ring[0]).cross(ring[i] - ring[0])
	return absf(sum) / 2.0


## x: 0 ... 1 between two stations, y: metres to the right.
func _along(x: Array, f: PackedFloat32Array, g: PackedFloat32Array, p: Vector2) -> Vector2:
	var d: Vector2 = p - x[1]
	var t: Vector2 = x[2]
	var side := t.cross(d)
	var o := 2 if side > 0.0 else 7
	var from := f[0] + f[o] * absf(side)
	return Vector2((d.dot(t) - from) / maxf(g[0] + g[o] * absf(side) - from, 0.01), side)


func _fill(x: Array, f: PackedFloat32Array, g: PackedFloat32Array, ring: PackedVector2Array, lift: float, col: Color) -> void:
	var up := PackedVector3Array()
	for p in ring:
		up.append(_up(p, lerpf(f[1], g[1], clampf(_along(x, f, g, p).x, 0.0, 1.0)) + lift))
	var tri := Geometry2D.triangulate_polygon(ring)
	for i in range(0, tri.size(), 3):
		_face(up[tri[i]], up[tri[i + 1]], up[tri[i + 2]], Vector3.UP, col)


## A tree pit in a parking strip: a kerb round some green, high enough for the ridden road as well.
func _bed(p: Vector2, along: Vector2, wide: float) -> void:
	var y: float = level(p)[0]
	if is_nan(y):
		return
	y += LOW + 0.09
	var across := along.orthogonal()
	var outer := []
	var inner := []
	for k: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
		outer.append(p + along * k.x * 1.15 + across * k.y * wide)
		inner.append(p + along * k.x * 1.0 + across * k.y * (wide - 0.15))
	for i in 4:
		var j := (i + 1) % 4
		_face(_up(outer[i], y), _up(outer[j], y), _up(inner[j], y), Vector3.UP, STONE)
		_face(_up(outer[i], y), _up(inner[j], y), _up(inner[i], y), Vector3.UP, STONE)
		var out := ((outer[i] + outer[j]) / 2.0 - p).normalized() as Vector2
		_face(_up(outer[i], y), _up(outer[j], y), _up(outer[j], y - 0.7), _up(out, 0.0), FACE)
		_face(_up(outer[i], y), _up(outer[j], y - 0.7), _up(outer[i], y - 0.7), _up(out, 0.0), FACE)
	_face(_up(inner[0], y - 0.02), _up(inner[1], y - 0.02), _up(inner[2], y - 0.02), Vector3.UP, Color("86a84a"))
	_face(_up(inner[0], y - 0.02), _up(inner[2], y - 0.02), _up(inner[3], y - 0.02), Vector3.UP, Color("86a84a"))


## The kerb along an edge: its face, and the stone on top. `into` points to the pavement.
func _stone(a: Vector3, b: Vector3, into: Vector2) -> void:
	var up := Vector3.UP * 0.003
	var on := Vector3(into.x, 0.02, into.y) * 0.15
	var low := Vector3.DOWN * (KERB + 0.03)
	_face(a + up, b + up, b + on, Vector3.UP, STONE)
	_face(a + up, b + on, a + on, Vector3.UP, STONE)
	var out := Vector3(-into.x, 0, -into.y)
	_face(a + up, b + up, b + low, out, FACE)
	_face(a + up, b + low, a + low, out, FACE)


## The land beside a street, from its edge down below the ground.
func _skirt(x: Array, f: PackedFloat32Array, g: PackedFloat32Array, side: int, level: int, lift: float) -> void:
	var a := _point(x, f, f[level], side)
	var b := _point(x, g, g[level], side)
	var p := _point(x, f, f[level] + SKIRT, side)
	var q := _point(x, g, g[level] + SKIRT, side)
	_run(_up(a, f[1] + lift - 0.002), _up(b, g[1] + lift - 0.002), _up(p, f[1] - SKIRT), _up(q, g[1] - SKIRT), side > 0, _land((a + b + p + q) / 4.0, (p + q - a - b) / 2.0))


## The same for one edge of a shape that was cut. A path goes down to the road that cuts it without a step.
func _run_out(x: Array, f: PackedFloat32Array, g: PackedFloat32Array, p: Vector2, q: Vector2, ring: PackedVector2Array, lift: float, to_road: bool) -> void:
	var out := _outside(p, q, ring)
	var y0 := lerpf(f[1], g[1], clampf(_along(x, f, g, p).x, 0.0, 1.0))
	var y1 := lerpf(f[1], g[1], clampf(_along(x, f, g, q).x, 0.0, 1.0))
	if to_road:
		var col := tone(net, net.sway[x[0]])
		var a := _up(p, y0 + lift)
		var b := _up(q, y1 + lift)
		var d := _up(p + out * 0.6, y0 - 0.01)
		var e := _up(q + out * 0.6, y1 - 0.01)
		_face(a, b, d, Vector3.UP, col)
		_face(b, d, e, Vector3.UP, col)
		return
	_run(_up(p, y0 + lift - 0.002), _up(q, y1 + lift - 0.002), _up(p + out * SKIRT, y0 - SKIRT), _up(q + out * SKIRT, y1 - SKIRT), (q - p).cross(out) > 0.0, _land((p + q) / 2.0, out * SKIRT))


## From the edge a, b down to p, q; `right`: that lies to the right of a -> b.
func _run(a: Vector3, b: Vector3, p: Vector3, q: Vector3, right: bool, col: Color) -> void:
	var shift := Vector3(base.x, 0, base.y)
	a -= shift
	b -= shift
	p -= shift
	q -= shift
	edge_v.append_array([a, q, p, a, b, q] if right else [a, p, q, a, q, b])
	edge_c.append_array([col, col, col, col, col, col])


## Colour of the land beside an edge.
func _land(p: Vector2, out: Vector2) -> Color:
	var px := picture.get_width()
	var first := Color("6cc644")
	for far: float in [1.8, 0.4, 3.2]:       # in a narrow median the first may already be the next street
		var q := (p + out * far - base) * (px / size)
		var got := picture.get_pixel(clampi(int(q.x), 0, px - 1), clampi(int(q.y), 0, px - 1))
		if got.a < 0.5:
			return Color("6cc644")
		got = Color(got.r / got.a, got.g / got.a, got.b / got.a)
		if far == 1.8:
			first = got
		if absf(got.r - ASPHALT.r) + absf(got.g - ASPHALT.g) + absf(got.b - ASPHALT.b) > 0.05:
			return got
	return first


## Lane markings by what the map says, as World._mark has them on the ridden road.
func _marks(x: Array, box: Rect2) -> void:
	var s: int = x[0]
	var way := net.sway[s]
	var many := net.lanes[way] + net.against[way]
	var posts := net.has_flag(s, Streets.POSTS)
	if many == 0 and not posts and net.bike_r[way] + net.bike_l[way] == 0:
		return
	var long: float = x[3][-1][0]
	var from := _free_from(s, net.sa[s])
	var upto := long - _free_from(s, net.sb[s])
	if upto - from < 1.0:
		return
	var h := net.width[way] / 20.0
	var before := 0.0                  # metres from the start of the way, for the rhythm of the dashes
	var w := s - 1
	while w >= 0 and net.sway[w] == way:
		before += net.flat(net.sa[w]).distance_to(net.flat(net.sb[w]))
		w -= 1
	var across := Vector2(-x[2].y, x[2].x)
	var line := func(at: float, wide: float, beat := 0.0, dash := 0.0) -> void:
		var d := from if beat == 0.0 else floorf((before + from) / beat) * beat - before
		while d < upto:
			var a := maxf(d, from)
			var b := minf(d + (dash if beat > 0.0 else PIECE), upto)
			d += beat if beat > 0.0 else PIECE
			if b - a < 0.2 or not box.has_point(x[1] + x[2] * ((a + b) / 2.0)):
				continue
			var y0 := lerpf(x[3][0][1], x[3][-1][1], a / long) + 0.012
			var y1 := lerpf(x[3][0][1], x[3][-1][1], b / long) + 0.012
			var p: Vector2 = x[1] + x[2] * a
			var q: Vector2 = x[1] + x[2] * b
			_quad(_up(p + across * (at - wide), y0), _up(p + across * (at + wide), y0), _up(q + across * (at - wide), y1), _up(q + across * (at + wide), y1), WHITE)
	if posts:
		line.call(h - 0.37, 0.05)
		line.call(0.37 - h, 0.05)
	var room := [h, h]
	for k in 2:
		var lane := (net.bike_r[way] if k == 0 else net.bike_l[way]) / 10.0
		var side := 1.0 - 2.0 * k
		if lane <= 0.0:
			if many > 0 and (net.park_r[way] if k == 0 else net.park_l[way]) > 6:
				line.call(side * (h - 0.28), 0.06)
			continue
		var guarded := net.centre[way] & (2 << k) != 0
		room[k] = h - lane - (0.6 if guarded else 0.0)
		if lane > 1.7:                 # a lane of its own
			line.call(side * (h - lane), 0.11)
			if guarded:
				line.call(side * (h - lane - 0.55), 0.09)
			if lane > 2.18:
				line.call(side * (h - lane + 1.98), 0.11)
		else:
			line.call(side * (h - lane), 0.06, 4.0, 1.9)
	if many < 2:
		return
	var each: float = (room[0] + room[1]) / many
	for k in range(1, many):
		var at: float = room[0] - k * each
		if k != net.lanes[way]:
			line.call(at, 0.06, 12.0, 3.9)
		elif net.centre[way] & 1:
			if many > 2:
				line.call(at, 0.07)
			else:
				line.call(at, 0.06, 12.0, 3.9)


## Metres from a node to where markings may begin: outside the junction.
func _free_from(s: int, node: int) -> float:
	var out := 0.0
	var many := 0
	for x: int in arms.get(node, []):
		if x != s and net.kind[net.sway[x]] < 13:
			many += 1
			out = maxf(out, net.width[net.sway[x]] / 20.0 + 1.0)
	return out if many > 1 else 0.0


func _up(p: Vector2, y: float) -> Vector3:
	return Vector3(p.x, y, p.y)


## a, b: near end from left to right; d, e: far end. Faces up.
func _quad(a: Vector3, b: Vector3, d: Vector3, e: Vector3, col: Color) -> void:
	var shift := Vector3(base.x, 0, base.y)
	a -= shift
	e -= shift
	v.append_array([a, e, b - shift, a, d - shift, e])
	n.append_array([Vector3.UP, Vector3.UP, Vector3.UP, Vector3.UP, Vector3.UP, Vector3.UP])
	c.append_array([col, col, col, col, col, col])


## A triangle that faces `up`, whichever way round its corners are given.
func _face(a: Vector3, b: Vector3, d: Vector3, up: Vector3, col: Color) -> void:
	var shift := Vector3(base.x, 0, base.y)
	if (b - a).cross(d - a).dot(up) > 0.0:
		var e := b
		b = d
		d = e
	v.append_array([a - shift, b - shift, d - shift])
	n.append_array([up, up, up])
	c.append_array([col, col, col])
