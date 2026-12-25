class_name Paving extends RefCounted
## The streets and paths of one square of land with clean edges: roadway, parking strips, kerbs, pavements and markings.
## Runs on worker threads. One rides right on it: Route and Roam take their heights from top().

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
const WAVES := Color("a8b5b8")       # the promenade by the Rhine: ground.gdshader knows it by this colour
const FLAGS := Color("c9c3b8")
const RED := Color("c98474")
const RED_LANE := Color("d0343f")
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
var roads := []                    # [segment (-1: a corner), box, outline, colour, height above the roadway] of every roadway near
var trails := []                   # the same for every path
var bands := []                    # and for every pavement and parking strip: a path that crosses one looks like it
var parked := {}                   # street -> its entries in bands that are parking strips
var ends := []                     # where a path ends at the edge of another one, see _skirt
var rims := []                     # edges beside which land may lie, see _rim
var tints := {}                    # street -> how its colour changes along it, see _tint
var v := PackedVector3Array()
var n := PackedVector3Array()
var c := PackedColorArray()
var edge_v := PackedVector3Array() # the strips that run out into the land
var edge_c := PackedColorArray()
var runs := []                     # [first corner in v, street or -1, whether its edges count]: for the patterns in ground.gdshader


static func tone(streets: Streets, way: int) -> Color:
	var k := streets.kind[way]
	if k in [16, 18] and streets.made[way] == 2 and DYKE.has_point(streets.flat(streets.sa[streets.sway.bsearch(way)])):
		return BRICK
	if k in [14, 16, 17] and streets.made[way] == 2 and LandmarksCenter.wavy(streets.flat(streets.sb[streets.sway.bsearch(way)])):
		return WAVES
	if streets.made[way] == 1 and k in [3, 4, 5, 6, 7]:      # gravel or fine grit between houses, not a field lane of sand
		return GRIT
	return LOOSE if streets.made[way] == 1 else STONES if streets.made[way] == 2 else RED if k == 16 else FLAGS if k in [14, 17] else ASPHALT


static func shows(streets: Streets, s: int) -> bool:
	return streets.kind[streets.sway[s]] < 20 and not streets.has_flag(s, Streets.BRIDGE | Streets.TUNNEL)


## Height of the paving at a node.
static func node_height(streets: Streets, node: int, touching: Array) -> float:
	var y := streets.nodes[node * 3 + 1]
	for s: int in touching:
		if streets.has_flag(s, Streets.BRIDGE):
			return y - HEAD
	return y - LOW


## The same for one node, anywhere.
static func height_at(streets: Streets, node: int) -> float:
	return node_height(streets, node, _touching(streets, node))


## Height of the surface of a street or path at one of its nodes: what the wheels stand on.
static func top(streets: Streets, s: int, node: int) -> float:
	var touching := _touching(streets, node)
	var path := streets.kind[streets.sway[s]] >= 14 and not touching.any(func(x: int) -> bool: return streets.has_flag(x, Streets.BRIDGE))
	return node_height(streets, node, touching) + (PATH if path else 0.0)


static func _touching(streets: Streets, node: int) -> Array:
	var c := Vector2i(((streets.flat(node) - streets._origin) / streets._cell).floor()).clamp(Vector2i.ZERO, streets._dims - Vector2i.ONE)
	var cell := c.y * streets._dims.x + c.x
	var touching := []
	for k in range(streets._gfirst[cell], streets._gfirst[cell + 1]):       # a cell lists all that comes near it
		var s := streets._gseg[k]
		if (streets.sa[s] == node or streets.sb[s] == node) and streets.kind[streets.sway[s]] < 20 and not streets.has_flag(s, Streets.TUNNEL):
			touching.append(s)
	return touching


## {road = arrays, edge = arrays}, either may be empty. Points are metres from the corner of the square.
func build(ground: Image, beds := []) -> Dictionary:
	picture = ground
	_all()
	for b: Array in beds:
		_bed(b[0], b[1], b[2])
	var road := _arrays(v, n, c, base.posmod(4096.0))
	if not road.is_empty():
		_lanes(road)
	return {road = road, edge = _arrays(edge_v, PackedVector3Array(), edge_c, base)}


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


## Where each corner lies in its street, for the patterns: UV2 = metres to the right of its middle and along it, alpha = half the width
## of the roadway or path / 12.8, or 1 where there is no edge.
func _lanes(road: Array) -> void:
	var tones: PackedColorArray = road[Mesh.ARRAY_COLOR]
	var spots: PackedVector2Array = (road[Mesh.ARRAY_TEX_UV] as PackedVector2Array).duplicate()
	var gaps := PackedFloat32Array()      # metres to where the crossings at both ends begin: there the edges of the way end
	gaps.resize(spots.size() * 2)
	gaps.fill(0.0)
	for k in runs.size():
		var s: int = runs[k][1]
		if s < 0:
			break
		var a := net.flat(net.sa[s])
		var t := (net.flat(net.sb[s]) - a).normalized()
		var far := 0.0                 # the pattern goes on from piece to piece
		var w := s - 1
		while w >= 0 and net.sway[w] == net.sway[s]:
			far += net.flat(net.sa[w]).distance_to(net.flat(net.sb[w]))
			w -= 1
		a -= base
		far -= a.dot(t)
		var side := Vector2(-t.y, t.x)
		var off := -a.dot(side)
		var long := net.flat(net.sa[s]).distance_to(net.flat(net.sb[s]))
		var from := _crossing(s, net.sa[s])
		var to := _crossing(s, net.sb[s])
		var half := clampf(net.width[net.sway[s]] / 20.0 / 12.8, 0.02, 0.97) if runs[k][2] else 1.0
		for i in range(runs[k][0], runs[k + 1][0]):
			var p := Vector2(v[i].x, v[i].z)
			spots[i] = Vector2(p.dot(side) + off, p.dot(t) + far)
			tones[i].a = half
			var gone := (p - a).dot(t)
			gaps[i * 2] = gone + from - 100.0           # so that a mesh without these numbers is far from any crossing
			gaps[i * 2 + 1] = long - gone + to - 100.0
	road[Mesh.ARRAY_CUSTOM0] = gaps
	road[Mesh.ARRAY_COLOR] = tones
	road[Mesh.ARRAY_TEX_UV2] = spots


## How far beyond the end `node` of a street the crossing begins there (below zero: before it), 99 when none is near.
func _crossing(s: int, node: int) -> float:
	var gone := 0.0
	while gone < 12.0:
		var others: Array = arms[node].filter(func(o: int) -> bool: return o != s and (net.kind[net.sway[s]] > 13 or net.kind[net.sway[o]] < 14))
		if others.is_empty(): return 99.0
		var dir := (net.flat(net.sb[s] if net.sa[s] == node else net.sa[s]) - net.flat(node)).normalized()
		var ha := net.width[net.sway[s]] / 20.0
		var reach := 0.0
		for o: int in others:
			var phi := absf(dir.angle_to(net.flat(net.sb[o] if net.sa[o] == node else net.sa[o]) - net.flat(node)))
			if others.size() > 1 or phi < 2.4:
				reach = maxf(reach, minf((ha * absf(cos(phi)) + net.width[net.sway[o]] / 20.0) / maxf(sin(phi), 0.15), 8.0) if phi < 2.9 else 0.0)
		if reach > 0.0: return gone - reach - 0.6
		s = others[0]
		gone += net.flat(net.sa[s]).distance_to(net.flat(net.sb[s]))
		node = net.sb[s] if net.sa[s] == node else net.sa[s]
		if not arms.has(node): return 99.0
	return 99.0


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
		var ring := PackedVector2Array()
		var list: Array = x[3]
		for st: PackedFloat32Array in list:
			ring.append(_point(x, st, st[3], 1))
		ring.append(_point(x, list[-1], 0.0, 1))      # the node itself: both sides may bend towards the street
		for i in range(list.size() - 1, -1, -1):
			ring.append(_point(x, list[i], list[i][8], -1))
		ring.append(x[1])
		var road := net.kind[net.sway[s]] < 14
		(roads if road else trails).append([s, _box(ring), ring, tone(net, net.sway[s]), 0.0 if road else PATH])
		if net.kind[net.sway[s]] < 14:
			_bands(x)
	var corners := []
	for node: int in arms:
		if box.grow(8.0).has_point(net.flat(node)):
			corners.append_array(_corners(node))
	for x: Array in corners:           # before the streets, whose pavements they cut
		(roads if x[1] else trails).append([-1, _box(x[0]), x[0], x[3], 0.0 if x[1] else PATH, _is_steep(x)])
	for x: Array in mine:
		runs.append([v.size(), x[0], true])
		_street(x, box)
	for x: Array in corners:
		if box.has_point(x[0][0]):
			runs.append([v.size(), x[8], false])
			_corner(x)
	runs.append([v.size(), -1, false])
	_lay_rims()


## Remembers the parking strips and pavements of a street.
func _bands(x: Array) -> void:
	var list: Array = x[3]
	for i in list.size() - 1:
		var f: PackedFloat32Array = list[i]
		var g: PackedFloat32Array = list[i + 1]
		for side: int in [1, -1]:
			var o := 3 if side > 0 else 8
			for k in 2:
				if f[o + k + 1] + g[o + k + 1] < f[o + k] + g[o + k] + 0.3:
					continue
				var ring := PackedVector2Array([_point(x, f, f[o + k], side), _point(x, f, f[o + k + 1], side), _point(x, g, g[o + k + 1], side), _point(x, g, g[o + k], side)])
				if k == 0:
					parked.get_or_add(x[0], []).append([x[0], _box(ring), ring, PARKING, 0.004])
				bands.append([x[0], _box(ring), ring, PARKING if k == 0 else PAVEMENT, 0.004 if k == 0 else KERB])


## Divides a piece of a path by what it crosses: [[outline, colour], ...].
func _by_band(ring: PackedVector2Array, col: Color) -> Array:
	var out := []
	var left := [ring]
	var around := _box(ring)
	if col != RED:                     # a cycle path stays red all the way
		for b: Array in bands:
			if not around.intersects(b[1]):
				continue
			var next := []
			for part: PackedVector2Array in left:
				var hit := false
				for o in Geometry2D.intersect_polygons(part, b[2]):
					if _area(o) > 0.02:
						out.append([o, b[3]])
						hit = true
				if not hit:
					next.append(part)
					continue
				for o in Geometry2D.clip_polygons(part, b[2]):
					if _area(o) > 0.01 and not Geometry2D.is_polygon_clockwise(o):
						next.append(_without_tongues(o))
			left = next
	for part: PackedVector2Array in left:
		out.append([part, col])
	return out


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
		if x < 0 or phi < 1.7 or phi > 5.0 or _is_corner(node, road, own.x, _levels(net.sway[x], (net.sa[x] == node) == (k == 1)).x, phi):      # a corner: both run on into the junction, as far as the middle of the other one
			var lean := 0.0
			if x >= 0 and phi < 1.45:
				lean = minf(1.0 / tan(maxf(phi, 0.1)), minf(long, net.flat(net.sa[x]).distance_to(net.flat(net.sb[x]))) * 0.45 / own.z)
			out.append_array([lean, own.x, own.y, own.z, 0.0])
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


## A wide and a narrow street that meet at a junction in an obtuse angle: they form a corner too, unless their edges cross behind the node.
func _is_corner(node: int, road: bool, a: float, b: float, phi: float) -> bool:
	return phi < 2.6 and absf(a - b) > 0.3 and a * cos(phi) + b > 0.05 and b * cos(phi) + a > 0.05 \
		and (arms[node] as Array).filter(func(o: int) -> bool: return (net.kind[net.sway[o]] < 14) == road).size() > 2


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
	if net.kind[net.sway[s]] >= 14:    # level with the deck of a bridge
		y0 -= PATH if _on_deck(net.sa[s]) else 0.0
		y1 -= PATH if _on_deck(net.sb[s]) else 0.0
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


func _on_deck(node: int) -> bool:
	return arms[node].any(func(x: int) -> bool: return net.has_flag(x, Streets.BRIDGE))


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
	var others_walk := []              # what the pavement alone has to leave free
	var line := Rect2(x[1], Vector2.ZERO).expand(_point(x, list[-1], 0.0, 1)).grow(net.reach(way) + 1.0)
	for r: Array in roads:
		if r[0] != s and line.intersects(r[1]):
			others.append(r)
	others_walk.append_array(others)
	var crossed := []
	if road and net.walk_r[way] + net.walk_l[way] > 0:
		for k: int in _around_bend(s):
			for b: Array in parked.get(k, []):
				if line.intersects(b[1]):
					others_walk.append(b)
	if not road:
		for r: Array in trails:
			if r[0] != s and line.intersects(r[1]):
				crossed.append(r)
	# stones lie a hair below asphalt, so that two streets never fight for the same place
	var lift := -0.006 * net.made[way]
	var any := false
	var start := c.size()
	for i in list.size() - 1:
		var f: PackedFloat32Array = list[i]
		var g: PackedFloat32Array = list[i + 1]
		if not box.has_point(x[1] + x[2] * ((f[0] + g[0]) / 2.0)):
			continue
		any = true
		if not road:
			_path(x, f, g, others, col, crossed)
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
				_strip(x, f, g, side, o + 1, o + 2, KERB, others_walk, PAVEMENT, true)
			else:
				_skirt(x, f, g, side, o + 1, 0.0, others)
	if any and not tint(s).is_empty():
		_paint(start, col, [s], func(p: Vector2) -> Color: return _shade(s, p))
	if any and road and net.made[way] == 0:
		_marks(x, box)
		_cycle_lanes(x, box)


func _path(x: Array, f: PackedFloat32Array, g: PackedFloat32Array, others: Array, col: Color, crossed: Array) -> void:
	var lift := PATH - _under(x[0])
	var ring := PackedVector2Array([_point(x, f, f[8], -1), _point(x, f, 0.0, 1), _point(x, f, f[3], 1), _point(x, g, g[3], 1), _point(x, g, 0.0, 1), _point(x, g, g[8], -1)])
	var over := crossed.filter(func(r: Array) -> bool: return _yields(x[0], r[0]))
	var left := _cut(ring, others + _deck_ends(x[0]) + over)
	var around := _box(ring)
	if left.size() == 1 and left[0] == ring and not bands.any(func(b: Array) -> bool: return around.intersects(b[1])):
		var m0 := _up(ring[1], f[1] + lift)
		var m1 := _up(ring[4], g[1] + lift)
		_quad(_up(ring[0], f[1] + lift), m0, _up(ring[5], g[1] + lift), m1, col)
		_quad(m0, _up(ring[2], f[1] + lift), m1, _up(ring[3], g[1] + lift), col)
		_skirt(x, f, g, 1, 3, lift, crossed)
		_skirt(x, f, g, -1, 8, lift, crossed)
		return
	for part: PackedVector2Array in left:
		if _area(part) < 20.0 and Array(part).all(func(p: Vector2) -> bool: return absf(_along(x, f, g, p).x - 0.5) < 0.49) \
				and not bands.any(func(b: Array) -> bool: return (b[1] as Rect2).intersects(_box(part)) and not Geometry2D.intersect_polygons(b[2], part).is_empty()):
			_fill(x, f, g, part, -0.004, _between(part, others))      # between two roadways that it crosses: level with them
			continue
		for piece: Array in _by_band(part, col):
			_fill(x, f, g, piece[0], lift, piece[1])
		for i in part.size():
			var p := part[i]
			var q := part[(i + 1) % part.size()]
			if p.distance_squared_to(q) < 0.0004:
				continue
			var a := _along(x, f, g, p)
			var b := _along(x, f, g, q)
			if maxf(a.x, b.x) < 0.004 or minf(a.x, b.x) > 0.996:
				continue                       # an end, where the next piece goes on
			if not over.is_empty():        # a path of another material goes on here: a little way under it, as the two may slope differently
				var out := _outside(p, q, part)
				var in_it := (p + q) / 2.0 + out * 0.05
				if over.any(func(r: Array) -> bool: return Geometry2D.is_point_in_polygon(in_it, r[2])):
					var y0 := lerpf(f[1], g[1], clampf(a.x, 0.0, 1.0)) + lift
					var y1 := lerpf(f[1], g[1], clampf(b.x, 0.0, 1.0)) + lift
					_face(_up(p, y0), _up(q, y1), _up(p + out * 0.25, y0 - 0.08), Vector3.UP, col)
					_face(_up(q, y1), _up(p + out * 0.25, y0 - 0.08), _up(q + out * 0.25, y1 - 0.08), Vector3.UP, col)
					continue
			_run_out(x, f, g, p, q, part, lift, not (_is_at(f, g, a, 3 if a.y > 0.0 else 8) and _is_at(f, g, b, 3 if b.y > 0.0 else 8)))


## Whether a place (from _along) lies on the line of a level.
func _is_at(f: PackedFloat32Array, g: PackedFloat32Array, u: Vector2, level: int) -> bool:
	return absf(absf(u.y) - lerpf(f[level], g[level], clampf(u.x, 0.0, 1.0))) < 0.05


## How a street goes straight on from a node, over points that only change its height: [Vector2(metres, height), ...].
func _straight(s: int, node: int) -> Array:
	var here := net.flat(node)
	var to := _other(s, here) - here
	var out := [Vector2(0.0, at_node(node)), Vector2(to.length(), at_node(net.sb[s] if net.sa[s] == node else net.sa[s]))]
	var on := s
	var at := net.sb[s] if net.sa[s] == node else net.sa[s]
	while out[-1].x < 16.0 and (arms.get(at, []) as Array).size() == 2:
		var next: int = arms[at][1] if arms[at][0] == on else arms[at][0]
		if net.sway[next] != net.sway[s] or net.has_flag(next, Streets.BRIDGE):
			break
		var there := net.sb[next] if net.sa[next] == at else net.sa[next]
		var ahead := net.flat(there) - net.flat(at)
		if absf(to.angle_to(ahead)) > 0.03 or ahead.length() < 0.05:
			break
		out.append(Vector2(out[-1].x + ahead.length(), at_node(there)))
		on = next
		at = there
	return out


static func _height(run: Array, far: float) -> float:
	for i in range(1, run.size()):
		if far <= run[i].x or i == run.size() - 1:
			return lerpf(run[i - 1].y, run[i].y, (far - run[i - 1].x) / (run[i].x - run[i - 1].x))
	return run[0].y


## What rounds a junction off: [outline, whether it is roadway, heights along the outline, colour, first and last point of its outer edge,
## the two points at a roadway below (-1: none)]. The outline of a corner begins where the edges of its two streets cross.
func _corners(node: int) -> Array:
	var out := []
	var here := net.flat(node)
	var y := at_node(node)
	var around := []                   # [angle, direction, length, slope, right, left edge, road, way]
	for s: int in arms[node]:
		if net.has_flag(s, Streets.BRIDGE):
			return []
		var ahead := net.sa[s] == node
		var other := net.sb[s] if ahead else net.sa[s]
		var to := net.flat(other) - here
		var long := to.length()
		if long < 0.05:
			return []
		var way := net.sway[s]
		var right := _levels(way, ahead)
		var left := _levels(way, not ahead)
		var run := _straight(s, node)
		around.append([to.angle(), to / long, run[-1].x, run, right.x, left.x, net.kind[way] < 14, way, s, right.z, left.z])
	if around.size() < 2:
		return []
	around.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	for i in around.size():
		var a: Array = around[i]
		var b: Array = around[(i + 1) % around.size()]
		var phi := fposmod(b[0] - a[0], TAU)
		var road: bool = a[6] and b[6]
		var mixed: bool = a[6] != b[6]
		var ta: Vector2 = a[1]
		var tb: Vector2 = b[1]
		var na := Vector2(-ta.y, ta.x)     # to the right of a, where b is
		var nb := Vector2(tb.y, -tb.x)
		var first: bool = net.width[a[7]] >= net.width[b[7]] if road else not a[6] if mixed else net.made[a[7]] <= net.made[b[7]]
		var col := tone(net, a[7] if first else b[7])
		var ring := PackedVector2Array()
		var ys := PackedFloat32Array()
		if phi > 5.0 and not mixed:        # a hairpin: round on its outer side
			ring.append(here)
			ys.append(y)
			var turn := fposmod(nb.angle() - na.angle(), TAU)
			for k in 7:
				ring.append(here + na.rotated(turn * k / 6.0) * lerpf(a[4], b[5], k / 6.0))
				ys.append(y)
			out.append([ring, road, ys, col, 1, 7, -1, -1, a[8], b[8], here, here])
			continue
		if mixed and phi > 2.6 and phi < 3.7:      # a street goes on as a path: it becomes narrower bit by bit
			var path: Array = b if a[6] else a
			var wide: float = a[4] if a[6] else b[5]
			var slim: float = b[5] if a[6] else a[4]
			if around.size() > 2 or wide < slim + 0.2:
				continue
			var t: Vector2 = path[1]
			var side := nb if a[6] else na
			var far := minf(maxf((wide - slim) * 2.5, 2.0), path[2] * 0.9)
			var end := _height(path[3], far)
			ring.append_array([here + side * slim, here + t * far + side * slim, here + t * far * 0.45 + side * lerpf(slim, wide, 0.42), here + side * wide])
			ys.append_array([y, end, lerpf(y, end, 0.45), y])
			out.append([ring, false, ys, col, 1, 3, 3, 0, path[8], path[8], here, here, a[8] if a[6] else b[8]])
			continue
		var ha: float = a[4]
		var hb: float = b[5]
		var beside: bool = mixed and (a[9] - a[4] if a[6] else b[10] - b[5]) > 0.3
		if beside:                         # the path comes to a pavement or a parking strip: round at the outer edge of that
			ha = a[9]
			hb = b[10]
		if phi < 0.35 or phi > 2.8:
			if phi < 0.35 and not mixed:   # they part so slowly that the wedge between them is a needle: paved until it is as wide as a step
				var k0: Vector2 = here + ta * ((a[4] * cos(phi) + b[5]) / sin(maxf(phi, 0.02))) + na * a[4]
				var room := minf(a[2], b[2]) - here.distance_to(k0)
				var far := minf(1.2 / (2.0 * sin(maxf(phi, 0.02) / 2.0)), room)
				if far > 0.3:
					ring.append_array([k0, k0 + ta * far, k0 + tb * far])
					for p in ring: ys.append((_height(a[3], here.distance_to(p)) + _height(b[3], here.distance_to(p))) / 2.0)
					out.append([ring, road, ys, col, 1, 2, -1, -1, a[8], b[8], here, k0])
			continue
		var ua: float = (ha * cos(phi) + hb) / sin(phi)
		var ub: float = (hb * cos(phi) + ha) / sin(phi)
		var radius := 1.3 if mixed else 5.0 if not road else 3.2 if 13 in [net.kind[a[7]], net.kind[b[7]]] else 4.5      # as wide as a bicycle turns
		var t := minf(minf(radius / tan(phi / 2.0), 6.0), minf((a[2] - ua) * 0.8, (b[2] - ub) * 0.8))
		if t < 0.25:
			continue
		var k: Vector2 = here + ta * ua + na * ha
		var p: Vector2 = k + ta * t
		var q: Vector2 = k + tb * t
		ring.append(k)
		ys.append((_height(a[3], maxf(ua, 0.0)) + _height(b[3], maxf(ub, 0.0))) / 2.0)
		for j in 7:
			var u := j / 6.0
			ring.append(p.lerp(k, u).lerp(k.lerp(q, u), u))
			ys.append(lerpf(_height(a[3], maxf(ua + t * (1.0 - u), 0.0)), _height(b[3], maxf(ub + t * u, 0.0)), u))
		out.append([ring, road, ys, col, 1, 7, (0 if a[6] else 7) if mixed and not beside else -1, (1 if a[6] else 0) if mixed and not beside else -1, b[8] if mixed and a[6] else a[8], a[8] if mixed and b[6] else b[8], here, k, a[8] if a[6] else b[8]])
	return out


## Whether the ways at a corner slope so differently that its surface lies above one of them or below: there one could look through.
func _is_steep(x: Array) -> bool:
	var ys: PackedFloat32Array = x[2]
	return Array(ys).max() - Array(ys).min() > 0.05


func _corner(x: Array) -> void:
	var start := c.size()
	var ring: PackedVector2Array = x[0]
	var ys: PackedFloat32Array = x[2]
	var lift: float = -0.003 if x[1] else PATH - 0.003
	var up := PackedVector3Array()
	for i in ring.size():
		up.append(_up(ring[i], ys[i] + lift))
	for part: PackedVector2Array in ([ring] if x[1] else _cut(ring, roads)):
		for piece: Array in [[part, x[3]]] if x[1] else _by_band(part, x[3]):
			var tops := PackedVector3Array()
			for p: Vector2 in piece[0]:        # the height of the closest point of the outline
				var best := 0
				for m in ring.size():
					if ring[m].distance_squared_to(p) < ring[best].distance_squared_to(p):
						best = m
				tops.append(_up(p, ys[best] + lift))
			var tri := Geometry2D.triangulate_polygon(piece[0]) if piece[0] != ring else PackedInt32Array()
			if tri.is_empty():             # all of it is seen from its first point
				for i in range(1, tops.size() - 1):
					tri.append_array([0, i, i + 1])
			for i in range(0, tri.size(), 3):
				_face(tops[tri[i]], tops[tri[i + 1]], tops[tri[i + 2]], Vector3.UP, piece[1])
	if _is_steep(x):                       # down under the ways on both sides, which may lie lower
		for i: int in [0, ring.size() - 1] if ring.size() == 8 else [0] if ring.size() == 4 else []:
			var j := (i + 1) % ring.size()
			var out := _outside(ring[i], ring[j], ring) * 0.03
			var d := _up(ring[i] + out, ys[i] + lift - 0.3)
			var e := _up(ring[j] + out, ys[j] + lift - 0.3)
			_face(up[i], up[j], d, Vector3.UP, x[3])
			_face(up[j], d, e, Vector3.UP, x[3])
	for i in range(x[4], x[5]):            # the land beside it
		var p := ring[i]
		var q := ring[i + 1]
		var out := _outside(p, q, ring)
		var beyond := (p + q) / 2.0 + out * 0.08
		if roads.any(func(r: Array) -> bool: return (r[1] as Rect2).has_point(beyond) and Geometry2D.is_point_in_polygon(beyond, r[2])):
			continue                       # another roadway lies there: the edge would show on it as a hairline
		if not x[1] and trails.any(func(r: Array) -> bool: return r[2] != ring and (r[1] as Rect2).has_point(beyond) and Geometry2D.is_point_in_polygon(beyond, r[2])):
			continue
		rims.append([p, q, p + out * SKIRT, q + out * SKIRT, ys[i], ys[i + 1], lift, x[3], false, -1.0, -1])
	if x[6] >= 0:                          # down to the roadway
		var i: int = x[6]
		var j: int = x[7]
		var out := _outside(ring[i], ring[j], ring) * 0.6
		var d := _up(ring[i] + out, ys[i] - 0.01)
		var e := _up(ring[j] + out, ys[j] - 0.01)
		var col := _look(x[12], (ring[i] + ring[j]) / 2.0 + out * 0.5, tone(net, net.sway[x[12]]))
		col.b += 0.002
		_face(up[i], up[j], d, Vector3.UP, col)
		_face(up[j], d, e, Vector3.UP, col)
	var own: Color = x[3]
	var a: int = x[8]
	var b: int = x[9]
	if tint(a).is_empty() and tint(b).is_empty():
		return
	var ta := (_other(a, x[10]) - x[10] as Vector2).normalized()
	var tb := (_other(b, x[10]) - x[10] as Vector2).normalized()
	var k: Vector2 = x[11]             # along the edge of each street like that street, and between them a mixture
	_paint(start, own, [a, b], func(p: Vector2) -> Color:
		var ea := absf(ta.cross(p - k))
		var eb := absf(tb.cross(p - k))
		return _shade(a, p) if a == b or ea + eb < 0.001 else _shade(a, p).lerp(_shade(b, p), ea / (ea + eb)))


## Colours what was drawn since `start` in the colour `own`, cut where a fade of one of the streets begins or ends.
func _paint(start: int, own: Color, streets: Array, shade: Callable) -> void:
	var lines := []                    # [place, direction]
	for s: int in streets:
		var a := net.flat(net.sa[s])
		var t := (net.flat(net.sb[s]) - a).normalized()
		for w: Array in tint(s):
			lines.append([a + t * w[0] - base, t])
			lines.append([a + t * w[1] - base, t])
	var points := v.slice(start)
	var ups := n.slice(start)
	var tones := c.slice(start)
	v.resize(start)
	n.resize(start)
	c.resize(start)
	for i in range(0, points.size(), 3):
		if tones[i] != own:
			for k in 3:
				v.append(points[i + k])
				n.append(ups[i + k])
				c.append(tones[i + k])
			continue
		var parts := [PackedVector3Array([points[i], points[i + 1], points[i + 2]])]
		for l: Array in lines:
			var next := []
			for part: PackedVector3Array in parts:
				var d := []
				for p in part: d.append((Vector2(p.x, p.z) - l[0] as Vector2).dot(l[1]))
				if d.max() < 0.02 or d.min() > -0.02:
					next.append(part)
					continue
				var before := PackedVector3Array()
				var after := PackedVector3Array()
				for k in part.size():
					var m := (k + 1) % part.size()
					if d[k] <= 0.0: before.append(part[k])
					if d[k] >= 0.0: after.append(part[k])
					if d[k] * d[m] < 0.0:
						var cut := part[k].lerp(part[m], d[k] / (d[k] - d[m]))
						before.append(cut)
						after.append(cut)
				next.append(before)
				next.append(after)
			parts = next
		for part: PackedVector3Array in parts:
			for k in range(1, part.size() - 1):
				for p: Vector3 in [part[0], part[k], part[k + 1]]:
					v.append(p)
					n.append(ups[i])
					c.append(shade.call(Vector2(p.x, p.z) + base))


## The end of a street that is not at `here`.
func _other(s: int, here: Vector2) -> Vector2:
	var a := net.flat(net.sa[s])
	return net.flat(net.sb[s]) if a.distance_squared_to(here) < 0.01 else a


const BLEND := 7.0                 # metres over which one material fades into another

## What the colour of a street is drawn to at a node: [metres from the node up to where it is all that colour, the colour], or [].
func _meet(s: int, node: int) -> Array:
	var way := net.sway[s]
	var own := tone(net, way)
	var road := net.kind[way] < 14
	var here := net.flat(node)
	var dir := net.flat(net.sb[s] if net.sa[s] == node else net.sa[s]) - here
	var by := {}
	var alike := 0
	var most := 0.0
	var big := -1
	for x: int in arms.get(node, []):
		var w := net.sway[x]
		if net.kind[w] < 14 and not road:
			if big < 0 or net.width[w] > net.width[net.sway[big]]: big = x
			continue
		if (net.kind[w] < 14) != road:
			continue
		alike += 1
		var h := maxf(net.width[w] / 20.0, 0.75)
		var to := net.flat(net.sb[x] if net.sa[x] == node else net.sa[x]) - here
		var col := tone(net, w)
		by[col] = by.get(col, 0.0) + h
		for y: int in arms[node]:      # what goes straight on counts for more
			if y > x and tone(net, net.sway[y]) == col and (net.kind[net.sway[y]] < 14) == road \
					and absf(to.angle_to(net.flat(net.sb[y] if net.sa[y] == node else net.sa[y]) - here)) > 2.4:
				by[col] += 4.0
		if x != s:
			most = maxf(most, h)
	if big >= 0:                       # a path that comes to a road
		if own == RED and by[own] > 1.6:
			return []                  # a cycle path goes on beyond it
		var to := net.flat(net.sb[big] if net.sa[big] == node else net.sa[big]) - here
		var edge := _levels(net.sway[big], to.cross(dir) > 0.0 == (net.sa[big] == node))
		var slant := clampf(absf(sin(to.angle_to(dir))), 0.4, 1.0)
		return [edge.z / slant + 0.3, PAVEMENT if edge.z > edge.y + 0.3 else tone(net, net.sway[big])]
	if by.size() < 2:
		return []
	if alike == 2:                     # the material changes on the way
		return [0.0, (by.keys()[0] as Color).lerp(by.keys()[1], 0.5)]
	var best: Color = own
	for col: Color in by:
		if by[col] > by[best] + 0.01 or absf(by[col] - by[best]) <= 0.01 and col.to_rgba32() > best.to_rgba32(): best = col
	return [] if best == own else [most, best]


## The nearest change of material from a node on, away from street s: [metres to it, as _meet returns it], or [].
func _change(s: int, node: int) -> Array:
	var gone := 0.0
	var at := node
	var on := s
	for i in 12:
		var met := _meet(on, at)
		if not met.is_empty():
			return [gone, met[0], met[1]]
		var next: Array = arms.get(at, [])
		if next.size() != 2:
			return []
		var other: int = next[1] if next[0] == on else next[0]
		if tone(net, net.sway[other]) != tone(net, net.sway[s]):
			return []
		at = net.sb[other] if net.sa[other] == at else net.sa[other]
		gone += net.flat(net.sa[other]).distance_to(net.flat(net.sb[other]))
		on = other
		if gone > BLEND + 6.0:
			return []
	return []


## How the colour of a street changes: up to two times [from metre (all the other colour), to metre (all its own), the other colour]; [] if it does not.
func tint(s: int) -> Array:
	if tints.has(s):
		return tints[s]
	var long := net.flat(net.sa[s]).distance_to(net.flat(net.sb[s]))
	var a := _change(s, net.sa[s])
	var b := _change(s, net.sb[s])
	var from: float = a[1] - a[0] if a else -INF
	var upto: float = long + b[0] - b[1] if b else INF
	var fade := clampf(upto - from, 0.2, BLEND)
	var out := []
	if a and from + fade > 0.0: out.append([from, from + fade, a[2]])
	if b and upto - fade < long: out.append([upto, upto - fade, b[2]])
	tints[s] = out
	return out


## The colour of a street at a place.
func _shade(s: int, p: Vector2) -> Color:
	var col := tone(net, net.sway[s])
	var a := net.flat(net.sa[s])
	var d := (p - a).dot((net.flat(net.sb[s]) - a).normalized())
	for t: Array in tint(s):
		col = col.lerp(t[2], 1.0 - clampf((d - t[0]) / (t[1] - t[0]), 0.0, 1.0))
	return col


## The streets with which this one makes a bend, not a corner, and those that go on from there around the same bend.
func _around_bend(s: int) -> Array:
	var out := []
	var open := [[s, net.sa[s], 0.0], [s, net.sb[s], 0.0]]
	while not open.is_empty():
		var from: Array = open.pop_back()
		var here := net.flat(from[1])
		var back := _other(from[0], here) - here
		for x: int in arms.get(from[1], []):
			if x == s or out.has(x) or net.kind[net.sway[x]] >= 14:
				continue
			var ahead := _other(x, here) - here
			if absf(back.angle_to(ahead)) < 1.7:
				continue
			out.append(x)
			if from[2] + ahead.length() < 12.0:
				open.append([x, net.sb[x] if net.sa[x] == from[1] else net.sa[x], from[2] + ahead.length()])
	return out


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
			_skirt(x, f, g, side, upto, KERB, others)
			if f[ends] == 0.0:             # nothing goes on here
				_stone(a, b, t)
			if g[ends] == 0.0:
				_stone(d, e, -t)
		return
	var narrow := []
	left = _without_slivers(left, narrow)
	for part: PackedVector2Array in narrow:
		_fill(x, f, g, part, -0.004, _between(part, others))
	for part: PackedVector2Array in left:
		if _area(part) < 14.0 and not _goes_on(x, f, g, part, ends, others):
			_fill(x, f, g, part, -0.004, _between(part, others))      # a splinter between the roadways of a junction
			continue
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
			elif p.distance_squared_to(q) > 0.12:
				_stone(_up(p, lerpf(f[1], g[1], clampf(a.x, 0.0, 1.0)) + lift), _up(q, lerpf(f[1], g[1], clampf(b.x, 0.0, 1.0)) + lift), -_outside(p, q, part))


## Whether a shape reaches an end where the next piece carries on, and not only another roadway.
func _goes_on(x: Array, f: PackedFloat32Array, g: PackedFloat32Array, ring: PackedVector2Array, ends: int, others: Array) -> bool:
	for first: bool in [true, false]:
		if (f if first else g)[ends] == 0.0:
			continue
		var middle := Vector2.ZERO
		var many := 0
		for p in ring:
			var u := _along(x, f, g, p).x
			if u < 0.004 if first else u > 0.996:
				middle += p
				many += 1
		if many == 0:
			continue
		var beyond: Vector2 = middle / many + (x[2] as Vector2) * (-0.15 if first else 0.15)
		if not others.any(func(r: Array) -> bool: return r[4] == 0.0 and (r[1] as Rect2).has_point(beyond) and Geometry2D.is_point_in_polygon(beyond, r[2])):
			return true
	return false


static func _outside(p: Vector2, q: Vector2, ring: PackedVector2Array) -> Vector2:
	var out := (q - p).orthogonal().normalized()
	var turn := 0.0                    # by the way round: to ask for a point close beside the edge is not exact so far from the origin
	for i in range(1, ring.size() - 1):
		turn += (ring[i] - ring[0]).cross(ring[i + 1] - ring[0])
	return out if turn > 0.0 else -out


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


## Pavement without what is narrower than a kerbstone or two: such slivers remain where roadways cut it at a flat angle.
## They are put into `narrow`, to become roadway: without anything the ground would show through.
static func _without_slivers(parts: Array, narrow: Array) -> Array:
	var out := []
	for part: PackedVector2Array in parts:
		var wide := []
		var area := 0.0
		for core in Geometry2D.offset_polygon(part, -0.2, Geometry2D.JOIN_MITER):
			if Geometry2D.is_polygon_clockwise(core):
				continue
			for o in Geometry2D.offset_polygon(core, 0.2, Geometry2D.JOIN_MITER):
				wide.append(o)
				area += _area(o)
		if _area(part) - area < 0.06:
			out.append(part)               # nothing narrow: the outline stays exactly as it is
			continue
		out.append_array(wide)
		var rest := [part]
		for o: PackedVector2Array in wide:
			var next := []
			for r: PackedVector2Array in rest:
				next.append_array(Geometry2D.clip_polygons(r, o))
			rest = next
		for r: PackedVector2Array in rest:
			if _area(r) > 0.02 and not Geometry2D.is_polygon_clockwise(r):
				narrow.append(r)
	return out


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
	if tri.is_empty() and _area(ring) > 0.05:       # it touches itself somewhere: a hair smaller it does not
		for part in Geometry2D.offset_polygon(ring, -0.01):
			if not Geometry2D.triangulate_polygon(part).is_empty() and not Geometry2D.is_polygon_clockwise(part):
				_fill(x, f, g, part, lift, col)
		return
	for i in range(0, tri.size(), 3):
		_face(up[tri[i]], up[tri[i + 1]], up[tri[i + 2]], Vector3.UP, col)


## A tree pit in a parking strip: a kerb round some green.
func _bed(p: Vector2, along: Vector2, wide: float) -> void:
	var y: float = level(p)[0]
	if is_nan(y):
		return
	y += 0.12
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
func _skirt(x: Array, f: PackedFloat32Array, g: PackedFloat32Array, side: int, level: int, lift: float, others := []) -> void:
	var a := _point(x, f, f[level], side)
	var b := _point(x, g, g[level], side)
	var p := _point(x, f, f[level] + SKIRT, side)
	var q := _point(x, g, g[level] + SKIRT, side)
	var left := [PackedVector2Array([a, b])]
	for r: Array in others:            # none on the roadway of another street: it would show there as a splinter
		if not Rect2(a, Vector2.ZERO).expand(b).grow(0.1).intersects(r[1]):
			continue
		var next := []
		for line: PackedVector2Array in left:
			next.append_array(Geometry2D.clip_polyline_with_polygon(line, r[2]))
			if r[0] >= 0 and lift != KERB:
				for on: PackedVector2Array in Geometry2D.intersect_polyline_with_polygon(line, r[2]):
					ends.append([[a, b, p, q, f[1], g[1], lift, tone(net, net.sway[x[0]]), false, 0.0, x[0]], on[0], on[-1], (p - a).normalized(), r])
		left = next
	var long := maxf(a.distance_to(b), 0.001)
	var reach := (1.9 if lift == 0.0 else 0.9) / SKIRT
	_close(a, b, ((p - a) * reach).limit_length(2.8), ((q - b) * reach).limit_length(2.8), f[1] + lift, g[1] + lift, others, tone(net, net.sway[x[0]]))
	for line: PackedVector2Array in left:
		var u := a.distance_to(line[0]) / long
		var v := a.distance_to(line[-1]) / long
		var y0 := lerpf(f[1], g[1], u)
		var y1 := lerpf(f[1], g[1], v)
		rims.append([line[0], line[-1], p.lerp(q, u), p.lerp(q, v), y0, y1, lift, PAVEMENT if lift == KERB else tone(net, net.sway[x[0]]), lift == KERB, lift if lift == KERB else PATH if net.kind[net.sway[x[0]]] >= 14 else 0.0, -1 if lift == KERB else x[0]])



## Paves the needle between the edge a, b of a street and another one of its kind that is no farther than oa at a and ob at b.
func _close(a: Vector2, b: Vector2, oa: Vector2, ob: Vector2, y0: float, y1: float, others: Array, col: Color) -> void:
	var box := Rect2(a, Vector2.ZERO).expand(b).expand(a + oa).expand(b + ob)
	var by := others.filter(func(r: Array) -> bool: return box.intersects(r[1]))
	if by.is_empty():
		return
	var within := func(p: Vector2) -> bool: return by.any(func(r: Array) -> bool: return Geometry2D.is_point_in_polygon(p, r[2]))
	var many := maxi(1, ceili(a.distance_to(b) / 0.8))
	var gap := PackedFloat32Array()        # how far it is to the other street at every step, as a share of the way out; -1: too far
	var high := PackedFloat32Array()       # and how high that is
	for i in many + 1:
		var share := float(i) / many
		var p := a.lerp(b, clampf(share, 0.002, 0.998))
		var out := oa.lerp(ob, share)
		var far := -1.0
		var y := lerpf(y0, y1, share)
		high.append(y)
		if not within.call(p + out * 0.02):
			for k in range(1, 11):
				if within.call(p + out * k / 10.0):
					var other := level(p + out * k / 10.0)
					if other[1] >= 0 and absf(other[0] - y) < 0.35:
						high[i] = other[0]
						var low := (k - 1) / 10.0
						far = k / 10.0
						for j in 4:
							var half := (low + far) / 2.0
							if within.call(p + out * half): far = half
							else: low = half
						far += 0.02
					break
		else:
			far = 0.0
		gap.append(far)
	for i in range(1, many):               # a ray may just miss the other street where that bends
		if gap[i] < 0.0 and gap[i - 1] >= 0.0:
			for k in range(i + 1, mini(i + 4, many + 1)):
				if gap[k] >= 0.0:
					gap[i] = lerpf(gap[i - 1], gap[k], 1.0 / (k - i + 1))
					high[i] = lerpf(high[i - 1], high[k], 1.0 / (k - i + 1))
					break
	for i in many:
		if gap[i] < 0.0 or gap[i + 1] < 0.0 or gap[i] + gap[i + 1] == 0.0:
			continue
		var p := a.lerp(b, float(i) / many)
		var q := a.lerp(b, float(i + 1) / many)
		var u := _up(p, lerpf(y0, y1, float(i) / many) - 0.001)
		var w := _up(q, lerpf(y0, y1, float(i + 1) / many) - 0.001)
		var d := _up(p + oa.lerp(ob, float(i) / many) * gap[i], high[i] - 0.001)
		var e := _up(q + oa.lerp(ob, float(i + 1) / many) * gap[i + 1], high[i + 1] - 0.001)
		if gap[i] > 0.0: _face(u, w, d, Vector3.UP, col)
		if gap[i + 1] > 0.0: _face(w, d, e, Vector3.UP, col)


## The same for one edge of a shape that was cut. A path goes down to the road that cuts it without a step.
func _run_out(x: Array, f: PackedFloat32Array, g: PackedFloat32Array, p: Vector2, q: Vector2, ring: PackedVector2Array, lift: float, to_road: bool) -> void:
	var out := _outside(p, q, ring)
	var y0 := lerpf(f[1], g[1], clampf(_along(x, f, g, p).x, 0.0, 1.0))
	var y1 := lerpf(f[1], g[1], clampf(_along(x, f, g, q).x, 0.0, 1.0))
	var on := _road_at((p + q) / 2.0 + out * 0.1) if to_road else []
	if not on.is_empty():
		var col := _look(on[0], (p + q) / 2.0 + out * 0.3, on[3])
		col.b += 0.002                     # so that _paint does not take it for a part of the path
		var a := _up(p, y0 + lift)
		var b := _up(q, y1 + lift)
		var d := _up(p + out * 0.6, y0 - 0.01)
		var e := _up(q + out * 0.6, y1 - 0.01)
		_face(a, b, d, Vector3.UP, col)
		_face(b, d, e, Vector3.UP, col)
		return
	var kerb := lift == KERB
	rims.append([p, q, p + out * SKIRT, q + out * SKIRT, y0, y1, lift, PAVEMENT if kerb else tone(net, net.sway[x[0]]), kerb, KERB if kerb else PATH, -1 if kerb else x[0]])


const NARROW := 0.7                # metres of land between two pavings that are paved as well

## Lays the edges, now that all paving is known. Where other paving lies beside one they join: a kerb or a ramp down to it, or nothing if it is as high.
## Everywhere else the edge runs out into the land. A rim: its ends, its outer ends, heights of the roadway, height above it, colour, whether it has a kerb,
## the height of what _close has already dealt with, and its street if its colour may change (-1: none).
func _lay_rims() -> void:
	const CELL := 8.0
	var cells := {}
	for list: Array in [roads, trails, bands]:      # in the order in which they cover each other
		for r: Array in list:
			var from := Vector2i(((r[1] as Rect2).position / CELL).floor())
			var upto := Vector2i(((r[1] as Rect2).end / CELL).floor())
			for cx in range(from.x, upto.x + 1):
				for cy in range(from.y, upto.y + 1):
					cells.get_or_add(Vector2i(cx, cy), []).append(r)
	for e: Array in ends:              # a path that comes to another one lower than that lies
		_join(e[0], e[1], e[2], e[3], e[4])
	for m: Array in rims:
		var a: Vector2 = m[0]
		var b: Vector2 = m[1]
		var long := a.distance_to(b)
		if long < 0.02:
			continue
		var out := ((m[2] + m[3] - a - b) as Vector2)
		out = (out - (b - a) * out.dot(b - a) / (long * long)).normalized()
		var box := Rect2(a, Vector2.ZERO).expand(b).expand(a + out * NARROW).expand(b + out * NARROW)
		var by := []
		var from := Vector2i((box.position / CELL).floor())
		var upto := Vector2i((box.end / CELL).floor())
		for cx in range(from.x, upto.x + 1):
			for cy in range(from.y, upto.y + 1):
				for r: Array in cells.get(Vector2i(cx, cy), []):
					if box.intersects(r[1]) and not by.has(r):
						by.append(r)
		var left := [PackedVector2Array([a + out * 0.03, b + out * 0.03])]
		for r: Array in by:
			var next := []
			for line: PackedVector2Array in left:
				var shared := Geometry2D.intersect_polyline_with_polygon(line, r[2]).filter(func(on: PackedVector2Array) -> bool:
					var p := (on[0] + on[-1]) / 2.0        # not where it lies on a ramp above or below
					return absf(_base(r, p, 0.0) - lerpf(m[4], m[5], a.distance_to(p) / long)) < 0.35 or r[0] < 0)
				if shared.is_empty():
					next.append(line)
					continue
				for on: PackedVector2Array in shared:
					_join(m, on[0] - out * 0.03, on[-1] - out * 0.03, out, r)
				next.append_array(Geometry2D.clip_polyline_with_polygon(line, r[2]))
			left = next
		var land := _land((a + b + m[2] + m[3]) / 4.0, (m[2] + m[3] - a - b) / 2.0) if not left.is_empty() else ASPHALT
		var others := by.filter(func(r: Array) -> bool: return r[4] != m[9]) if not left.is_empty() else []
		for line: PackedVector2Array in left:
			var u := a.distance_to(line[0] - out * 0.03) / long
			var w := a.distance_to(line[-1] - out * 0.03) / long
			var y0 := lerpf(m[4], m[5], u)
			var y1 := lerpf(m[4], m[5], w)
			var p := a.lerp(b, u)
			var q := a.lerp(b, w)
			if not others.is_empty() and w - u > 0.001:
				_close(p, q, (((m[2] as Vector2).lerp(m[3], u) - p) * NARROW / SKIRT).limit_length(1.2), (((m[2] as Vector2).lerp(m[3], w) - q) * NARROW / SKIRT).limit_length(1.2), y0 + m[6], y1 + m[6], others, _look(m[10], (p + q) / 2.0, m[7]))
			_run(_up(p, y0 + m[6] - 0.002), _up(q, y1 + m[6] - 0.002), _up((m[2] as Vector2).lerp(m[3], u), y0 - SKIRT), _up((m[2] as Vector2).lerp(m[3], w), y1 - SKIRT), (q - p).cross(out) > 0.0, land)


## Height of the roadway to which a paving belongs.
func _base(r: Array, p: Vector2, y: float) -> float:
	if r[0] < 0:
		return y
	var a := net.flat(net.sa[r[0]])
	var t := net.flat(net.sb[r[0]]) - a
	return lerpf(at_node(net.sa[r[0]]), at_node(net.sb[r[0]]), clampf((p - a).dot(t) / t.length_squared(), 0.0, 1.0))


func _look(s: int, p: Vector2, col: Color) -> Color:
	return col if s < 0 or tint(s).is_empty() else _shade(s, p)


## Leads from an edge down to the paving beside it.
func _join(m: Array, p: Vector2, q: Vector2, out: Vector2, r: Array) -> void:
	var long := (m[0] as Vector2).distance_to(m[1])
	var y0 := lerpf(m[4], m[5], (m[0] as Vector2).distance_to(p) / long)
	var y1 := lerpf(m[4], m[5], (m[0] as Vector2).distance_to(q) / long)
	var a := _up(p, y0 + m[6])
	var b := _up(q, y1 + m[6])
	var low0: float = _base(r, p, y0) + r[4]
	var low1: float = _base(r, q, y1) + r[4]
	if r[0] < 0 and not m[8] and r[4] == (PATH if m[6] > 0.05 else 0.0) and r[5] and p.distance_squared_to(q) > 0.0004:      # the surface of a corner may lie lower
		var own := _look(m[10], (p + q) / 2.0, m[7])
		var foot := _up(p + out * 0.03, a.y - 0.3)
		_face(a, b, foot, Vector3.UP, own)
		_face(b, foot, _up(q + out * 0.03, b.y - 0.3), Vector3.UP, own)
		return
	if maxf(a.y - low0, b.y - low1) < 0.02 or p.distance_squared_to(q) < 0.0004:
		return
	if m[8] and r[4] != PATH:
		_stone(a, b, -out)
		return
	var d := _up(p + out * 0.3, low0 - 0.01)
	var e := _up(q + out * 0.3, low1 - 0.01)
	var col := _look(r[0] if r[4] in [0.0, PATH] else -1, (p + q) / 2.0 + out * 0.3, r[3])
	_face(a, b, d, Vector3.UP, col)
	_face(b, d, e, Vector3.UP, col)


## From the edge a, b down to p, q; `right`: that lies to the right of a -> b.
func _run(a: Vector3, b: Vector3, p: Vector3, q: Vector3, right: bool, col: Color) -> void:
	var shift := Vector3(base.x, 0, base.y)
	a -= shift
	b -= shift
	p -= shift
	q -= shift
	edge_v.append_array([a, q, p, a, b, q] if right else [a, p, q, a, q, b])
	edge_c.append_array([col, col, col, col, col, col])


## The roadway at a place, or []: a path ends in a clean line where it meets a road, and the way down to it looks like the road.
func _road_at(p: Vector2) -> Array:
	for r: Array in roads:
		if (r[1] as Rect2).has_point(p) and Geometry2D.is_point_in_polygon(p, r[2]):
			return r
	return []


## The colour of a splinter between roadways: that of the one it touches longest.
func _between(ring: PackedVector2Array, others: Array) -> Color:
	var by := {}
	for i in ring.size():
		var p := ring[i]
		var q := ring[(i + 1) % ring.size()]
		var beyond := (p + q) / 2.0 + _outside(p, q, ring) * 0.08
		for r: Array in others:
			if (r[1] as Rect2).has_point(beyond) and Geometry2D.is_point_in_polygon(beyond, r[2]):
				var col := _look(r[0], beyond, r[3])
				by[col] = by.get(col, 0.0) + p.distance_to(q)
				break
	var best := ASPHALT
	for col: Color in by:
		if by[col] > by.get(best, 0.0): best = col
	return best


var _depths := {}

## How deep a path lies below others that it meets: one that ends at another goes under it, so that its end is not seen.
func _under(s: int) -> float:
	if not _depths.has(s):
		_depths[s] = _depth(s)
	return _depths[s]


func _depth(s: int) -> float:
	var own_way := net.sway[s]
	var deep := 0.006 * net.made[own_way]
	for node: int in [net.sa[s], net.sb[s]]:
		var here := net.flat(node)
		var own := net.flat(net.sb[s] if net.sa[s] == node else net.sa[s]) - here
		var on := false
		var ways := []                 # [direction, colour]
		for x: int in arms.get(node, []):
			if x == s or net.kind[net.sway[x]] < 14:
				continue
			var to := net.flat(net.sb[x] if net.sa[x] == node else net.sa[x]) - here
			on = on or absf(own.angle_to(to)) > 2.6
			ways.append([to, tone(net, net.sway[x])])
		var col := tone(net, own_way)
		for a: Array in ways:
			for b: Array in ways:      # two others go straight on: they are one path if this one does not, or is of another material than both
				if absf((a[0] as Vector2).angle_to(b[0])) > 2.2 and (not on or a[1] == b[1] and a[1] != col):
					return deep + 0.013
	return deep


## Whether path s ends at the edge of path t instead of lying across it. Only where one sees the difference.
func _yields(s: int, t: int) -> bool:
	if t < 0 or net.sway[s] == net.sway[t] or tone(net, net.sway[s]) == tone(net, net.sway[t]):
		return false
	var a := _under(s)
	var b := _under(t)
	return a > b or a == b and net.sway[s] > net.sway[t]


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


## Lane markings by what the map says.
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


## What belongs to the cycle lanes of a street: red where cars turn across them, a painted bicycle now and then, posts and bumps.
func _cycle_lanes(x: Array, box: Rect2) -> void:
	var s: int = x[0]
	var way := net.sway[s]
	if net.bike_r[way] + net.bike_l[way] == 0:
		return
	var long: float = x[3][-1][0]
	var t: Vector2 = x[2]
	var across := Vector2(-t.y, t.x)
	var at := func(d: float, side: float, lift: float) -> Vector3:
		return _up(x[1] + t * d + across * side, lerpf(x[3][0][1], x[3][-1][1], clampf(d / long, 0.0, 1.0)) + lift)
	var band := func(d0: float, d1: float, u: float, w: float, lift: float, col: Color) -> void:
		if box.has_point(x[1] + t * ((d0 + d1) / 2.0)):
			_quad(at.call(d0, minf(u, w), lift), at.call(d0, maxf(u, w), lift), at.call(d1, minf(u, w), lift), at.call(d1, maxf(u, w), lift), col)
	var from := minf(_free_from(s, net.sa[s]), long)
	var upto := maxf(long - _free_from(s, net.sb[s]), from)
	var h := net.width[way] / 20.0
	for k in 2:
		var lane := (net.bike_r[way] if k == 0 else net.bike_l[way]) / 10.0
		if lane <= 0.0:
			continue
		var side := 1.0 - 2.0 * k
		var inner := h - lane
		var outer := h - maxf(lane - 2.1, 0.0) - (0.12 if lane > 1.7 else 0.0)
		for e: Array in [[net.sa[s], 0.0, from, t, side], [net.sb[s], upto, long, -t, -side]]:
			if e[2] - e[1] < 0.5 or not _crossed(s, e[0], e[3], e[4]):
				continue
			band.call(e[1], e[2], side * inner, side * outer, 0.009, RED_LANE)
			var d: float = e[1]
			while d < e[2] - 0.5:      # blocks instead of a line
				for u: float in [inner, outer]:
					band.call(d, d + 0.5, side * (u - 0.12), side * (u + 0.12), 0.013, WHITE)
				d += 1.0
		var mid := (inner + outer) / 2.0
		var ahead := side if net.against[way] > 0 or k == 0 else 1.0
		for i in range(ceili((from + 4.0) / 70.0), floori((upto - 4.0) / 70.0) + 1) if upto - from > 80.0 else [0]:
			var d: float = i * 70.0 if upto - from > 80.0 else from + 4.0
			if d + 3.0 < upto and long > 14.0:
				_bicycle(at, d, side * mid, ahead, box, x[1] + t * d)
		if net.centre[way] & (2 << k):
			var u := side * (inner - 0.28)
			for i in range(ceili(from / 4.0), floori((upto - 1.0) / 4.0) + 1):
				var d := i * 4.0
				if not box.has_point(x[1] + t * d):
					continue
				var a: Vector3 = at.call(d, u, 0.0)
				var b: Vector3 = at.call(d + 0.9, u, 0.0)
				_block(a, b, across * 0.12, 0.11, Color("f3f3ee"))
				if i % 3 == 0:
					_block(b + _up(t * 0.2, 0.0), b + _up(t * 0.29, 0.0), across * 0.045, 0.9, Color("f08a3c"))


## Whether a cycle lane goes on beyond the junction at a node while a street leaves on its side; dir: from there into this street.
func _crossed(s: int, node: int, dir: Vector2, side: float) -> bool:
	var on := false
	var off := false
	for x: int in arms.get(node, []):
		var way := net.sway[x]
		if x == s or net.kind[way] > 12:
			continue
		var turn := dir.angle_to(net.flat(net.sb[x] if net.sa[x] == node else net.sa[x]) - net.flat(node))
		if absf(turn) > 2.4:
			on = on or net.bike_r[way] + net.bike_l[way] > 0
		elif absf(turn) > 0.5 and turn * side > 0.0:
			off = true
	return on and off


## A small box on the paving from a to b.
func _block(a: Vector3, b: Vector3, half: Vector2, tall: float, col: Color) -> void:
	var w := _up(half, 0.0)
	var up := Vector3.UP * tall
	_quad(a - w + up, a + w + up, b - w + up, b + w + up, col)
	for f: Array in [[a - w, b - w, -w], [a + w, b + w, w], [a - w, a + w, a - b], [b - w, b + w, b - a]]:
		var out := (f[2] as Vector3).normalized()
		_face(f[0], f[1], f[1] + up, out, col)
		_face(f[0], f[1] + up, f[0] + up, out, col)


## The bicycle on a lane, upright for whoever rides towards it. at: place d metres along and x beside the middle.
func _bicycle(at: Callable, d: float, x: float, ahead: float, box: Rect2, spot: Vector2) -> void:
	if not box.has_point(spot):
		return
	var line := func(a: Vector2, b: Vector2) -> void:
		var w := Vector2(-(b - a).y, (b - a).x).normalized() * 0.035
		var p := []
		for q: Vector2 in [a - w, a + w, b - w, b + w]:
			p.append(at.call(d + q.y * 1.5 * ahead, x + q.x * ahead, 0.016))
		_face(p[0], p[1], p[2], Vector3.UP, WHITE)
		_face(p[1], p[2], p[3], Vector3.UP, WHITE)
	for w: float in [-0.42, 0.42]:
		for i in 10:
			line.call(Vector2(w, 0.26) + Vector2.from_angle(i * TAU / 10) * 0.25, Vector2(w, 0.26) + Vector2.from_angle((i + 1) * TAU / 10) * 0.25)
	for p: Array in [[-0.42, 0.26, -0.18, 0.66], [-0.18, 0.66, 0.26, 0.66], [0.42, 0.26, 0.24, 0.74], [-0.18, 0.66, 0.02, 0.26], [0.02, 0.26, 0.26, 0.62], [-0.42, 0.26, 0.02, 0.26], [-0.28, 0.76, -0.10, 0.76], [0.14, 0.78, 0.30, 0.74]]:
		line.call(Vector2(p[0], p[1]), Vector2(p[2], p[3]))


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
