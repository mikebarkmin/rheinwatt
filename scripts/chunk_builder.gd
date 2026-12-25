class_name ChunkBuilder extends RefCounted
## Computes one square of terrain and what grows on it. Runs on worker threads,
## so it only reads the route and returns plain arrays.

const WALLS := [510091700, 510091750]     # free-standing walls in the city's survey
const GLASS := [[51.220376, 6.868957, 110.0]]      # there they are glass screens on a bridge, not to be drawn as concrete
const SIZE := 96.0
const N := 24                 # quads per side
const Q := SIZE / N
const NEAR := Q * 1.42        # corners of a ground triangle that touches a road are at most this far from its edge
const CLEAR := 3.0 + NEAR
const REACH := 96.0           # how far the road influences the land
const FAR := 1.0e9

var route: Route
var noise := FastNoiseLite.new()
var lands: Array[OsmLand] = []       # what the map knows; empty for imaginary land
var real := false
var net: Streets               # set inside the city map: measured terrain, streets everywhere
var city: Variant = null       # City, or null while it is not installed
var things: Things             # street furniture, or null while it is not installed
var landmarks := []            # [box, outline] where a modelled landmark replaces the houses
var _coarse: Array[Vector3] = []   # few points along the route: x, elevation, z


func _init(r: Route, from_map := false, known: Array[OsmLand] = []) -> void:
	route = r
	real = from_map
	lands = known
	Flora.prepare()
	if from_map and r.in_city:
		net = Streets.shared()
		city = Streets.terrain()
		things = Things.shared()
		landmarks = Streets.landmarks()[0]
		return
	noise.seed = 7
	noise.frequency = 0.008
	var every := maxi(1, r.pts.size() / 200)
	for i in range(0, r.pts.size(), every):
		_coarse.append(Vector3(r.pts[i].x, r.ele[i], r.pts[i].y))


## Height of the land far away from any road.
func _far_height(p: Vector2) -> float:
	var sum := 0.0
	var weight := 0.0
	for c in _coarse:
		var w := 1.0 / (p.distance_squared_to(Vector2(c.x, c.z)) + 20000.0)
		sum += w * c.y
		weight += w
	return sum / weight


## Returns x = ground height, y = distance to the nearest road.
func _ground(p: Vector2, near: PackedInt32Array, far_h: float) -> Vector2:
	# weighted mean of the road heights around, fading out at REACH
	var sum := far_h * 1e-7
	var weight := 1e-7
	var rough := FAR
	for k in range(0, near.size(), 4):
		var i := near[k]
		var d2 := p.distance_squared_to(route.pts[i])
		rough = minf(rough, d2)
		if d2 < REACH * REACH:
			var fade := 1.0 - d2 / (REACH * REACH)
			var w := fade * fade / ((d2 + 150.0) * (d2 + 150.0)) * 10.0
			sum += w * route.ele[i]
			weight += w
	var h := sum / weight
	var dist := sqrt(rough)
	if dist < 60.0:
		# exact distance to every separate pass of the road (switchbacks, out and back)
		dist = FAR
		var road_h := 0.0
		var limit := FAR
		var last := -100
		var run_d := FAR
		var run_h := 0.0
		for i in near:
			var a := route.pts[i]
			if absf(a.x - p.x) > 45.0 or absf(a.y - p.y) > 45.0:
				continue
			if i - last > 12:
				limit = minf(limit, run_h + maxf(0.0, run_d - 9.0) * 0.8)
				run_d = FAR
			last = i
			var j := mini(i + 1, route.pts.size() - 1)
			var ab := route.pts[j] - a
			var along := (p - a).dot(ab) / maxf(ab.length_squared(), 0.01)
			var t := clampf(along, 0.0, 1.0)
			var d := p.distance_to(a + ab * t)
			# Outside a bend the nearest point can be a shared endpoint of
			# two segments. Neither projection then falls inside its segment.
			if d < CLEAR:
				var rise := absf(route.ele[j] - route.ele[i]) * absf(along - t)
				limit = minf(limit, lerpf(route.ele[i], route.ele[j], t) + rise)
			if d < run_d:
				run_d = d
				run_h = lerpf(route.ele[i], route.ele[j], t)
			if d < dist:
				dist = d
				road_h = run_h
		limit = minf(limit, run_h + maxf(0.0, run_d - 9.0) * 0.8)
		dist = minf(dist, 60.0)
		if dist < 60.0:
			h = lerpf(road_h, h, smoothstep(9.0, 40.0, dist)) + _hills(p, dist)
			return Vector2(minf(h - 0.18, limit - 0.22), dist)
	return Vector2(h + _hills(p, dist) - 0.18, dist)


func _hills(p: Vector2, dist: float) -> float:
	var n := noise.get_noise_2d(p.x, p.y)
	if real:                  # the map has no heights, so invent only a gentle swell
		return n * 2.0 * smoothstep(9.0, 60.0, dist)
	return n * 9.0 * smoothstep(9.0, 40.0, dist) + (n + 0.35) * 34.0 * smoothstep(30.0, REACH, dist)


## Terrain as measured, pressed flat under every street. Returns [heights, distances to a street].
func _city_ground(base: Vector2, w: int, paving: Paving) -> Array:
	var hs := PackedFloat32Array()
	var ds := PackedFloat32Array()
	for j in w:
		for i in w:
			hs.append(city.height(base + Vector2(i - 1, j - 1) * Q) if city else 0.0)
	ds.resize(w * w)
	ds.fill(FAR)
	var road := PackedFloat32Array()
	road.resize(w * w)
	var cap := PackedFloat32Array()
	cap.resize(w * w)
	cap.fill(FAR)
	var bank := cap.duplicate()       # how high the land beside a cutting may stand
	var box := Rect2(base, Vector2.ONE * SIZE).grow(Q + 14.0)
	var tracks := []
	var walls := _held(base)
	var foot := cap.duplicate()       # how high the coarse ground may stand behind a retaining wall that a street runs along
	for s in net.inside(box):
		var a := net.node(net.sa[s])
		var b := net.node(net.sb[s])
		if net.kind[net.sway[s]] > 19:
			if not net.has_flag(s, Streets.BRIDGE | Streets.TUNNEL):
				tracks.append([a, b])
			continue
		if Paving.shows(net, s):
			a.y = paving.at_node(net.sa[s]) + Paving.LOW
			b.y = paving.at_node(net.sb[s]) + Paving.LOW
		if net.sride[s] == 0:
			if Paving.shows(net, s):
				_lower(cap, w, base, a, b, net.reach(net.sway[s]) + NEAR)
				if net.is_motorway(s):
					_bank(bank, w, base, a, b, net.reach(net.sway[s]) + NEAR)
			continue
		_press(ds, road, cap, w, base, a, b, net.reach(net.sway[s]), net.has_flag(s, Streets.BRIDGE), walls, foot)
	if not route is Roam:             # a recorded track may leave the streets
		for c in range(0, route.pts.size() - 1):
			if route.track.seg[c] < 0 and box.has_point(route.pts[c]):
				_press(ds, road, cap, w, base, Vector3(route.pts[c].x, route.ele[c] + Paving.LOW, route.pts[c].y), Vector3(route.pts[c + 1].x, route.ele[c + 1] + Paving.LOW, route.pts[c + 1].y),
					route.track.half[c] + maxf(route.track.park_r[c] + route.track.walk_r[c], route.track.park_l[c] + route.track.walk_l[c]))
	for t: Array in tracks:            # the ground carries the rails, which run evenly from node to node
		_lower(hs, w, base, t[0], t[1], 4.2, true)
	for k in w * w:
		if ds[k] < 11.0:               # level for some metres beside: tight turns leave the middle of the street
			hs[k] = lerpf(road[k] - Paving.GROUND, hs[k], smoothstep(5.5, 11.0, ds[k]))
		if ds[k] > 6.0 and hs[k] > bank[k] and _slabs_at(base + Vector2(k % w - 1, floori(k / float(w)) - 1) * Q, 12.0).is_empty():
			hs[k] = bank[k]
		hs[k] = minf(hs[k], cap[k] - Paving.GROUND)      # a lower street right beside must not be buried
		cap[k] = hs[k] if ds[k] < Q * 1.5 else cap[k] - Paving.GROUND      # how high the banks of water may lift it
		ds[k] = minf(maxf(ds[k], 0.0) + 3.0, 60.0)
	return [hs, ds, cap, foot]


## Keeps the ground below the paving of a street that nobody rides on, without levelling the land beside it;
## for a track (bank) it is brought right below the sleepers.
func _lower(hs: PackedFloat32Array, w: int, base: Vector2, a: Vector3, b: Vector3, far: float, bank := false) -> void:
	var p := Vector2(a.x, a.z) - base
	var ab := Vector2(b.x, b.z) - base - p
	var l2 := maxf(ab.length_squared(), 0.001)
	var far2 := far * far
	var lo := ((p.min(p + ab) - Vector2.ONE * far) / Q).ceil()
	var hi := ((p.max(p + ab) + Vector2.ONE * far) / Q).floor()
	for j in range(maxi(int(lo.y) + 1, 0), mini(int(hi.y) + 1, w - 1) + 1):
		for i in range(maxi(int(lo.x) + 1, 0), mini(int(hi.x) + 1, w - 1) + 1):
			var q := Vector2(i - 1, j - 1) * Q - p
			var t := clampf(q.dot(ab) / l2, 0.0, 1.0)
			if q.distance_squared_to(ab * t) < far2:
				var k := j * w + i
				var y := lerpf(a.y, b.y, t)
				hs[k] = clampf(hs[k], y - Trams.BED - 0.05, y - Trams.BED) if bank else minf(hs[k], y)


## The high retaining walls close to a point of the land: [foot, top, width, from, to].
func _slabs_at(p: Vector2, far: float) -> Array:
	var out := []
	var here := Vector2i((p / SIZE).floor())
	for land: OsmLand in lands:
		for x in [here.x - 1, here.x, here.x + 1]:
			for y in [here.y - 1, here.y, here.y + 1]:
				for l: Array in (land.cells.get(Vector2i(x, y), {}) as Dictionary).get("slabs", []):
					if l[1] - l[0] > 1.9 and Geometry2D.get_closest_point_to_segment(p, l[3], l[4]).distance_to(p) < far and not out.has(l):
						out.append(l)
	return out


## The retaining walls close to a chunk with higher land right behind them: [from, to, towards the higher land, foot, top].
func _held(base: Vector2) -> Array:
	var out := []
	if not city:
		return out
	for l: Array in _slabs_at(base + Vector2.ONE * SIZE / 2.0, SIZE * 0.85):
		var a: Vector2 = l[3]
		var b: Vector2 = l[4]
		var mid := (a + b) / 2.0
		var side := (b - a).normalized().orthogonal()
		if city.height(mid + side * 4.0) < city.height(mid - side * 4.0):
			side = -side
		if city.height(mid + side * 6.0) > l[0] + 1.85:
			out.append([a, b, side, l[0], l[1]])
	return out


## The grid of the ground is too coarse for a retaining wall: its slope would stick out of the wall like the teeth of a saw. So the land
## stays low right behind it as well, and a strip of ground closes the ditch: [corners as x, y, z, ...] to add to the land.
func _terraces(key: Vector2i, w: int, hs: PackedFloat32Array, ds: PackedFloat32Array, foot: PackedFloat32Array) -> Array:
	var base := Vector2(key) * SIZE
	var was := hs.duplicate()
	var at := func(p: Vector2) -> float:
		if city and not Rect2(base, Vector2.ONE * SIZE).grow(Q).has_point(p):
			return city.height(p) - Paving.GROUND
		var u := ((p - base) / Q + Vector2.ONE).clamp(Vector2.ZERO, Vector2.ONE * (w - 1.001))
		var k := int(u.y) * w + int(u.x)
		return lerpf(lerpf(was[k], was[k + 1], fposmod(u.x, 1.0)), lerpf(was[k + w], was[k + w + 1], fposmod(u.x, 1.0)), fposmod(u.y, 1.0))
	for k in w * w:
		hs[k] = minf(hs[k], foot[k])
	var out := []
	for l: Array in _held(base):
		var a: Vector2 = l[0]
		var b: Vector2 = l[1]
		var side: Vector2 = l[2]
		var low: float = l[3] + 0.55
		var lo := ((a.min(b) - base - Vector2.ONE * 6.0) / Q).ceil() + Vector2.ONE
		var hi := ((a.max(b) - base + Vector2.ONE * 6.0) / Q).floor() + Vector2.ONE
		for j in range(maxi(int(lo.y), 0), mini(int(hi.y), w - 1) + 1):
			for i in range(maxi(int(lo.x), 0), mini(int(hi.x), w - 1) + 1):
				var k := j * w + i
				var p := base + Vector2(i - 1, j - 1) * Q
				if ds[k] > 3.6 and Geometry2D.get_closest_point_to_segment(p, a, b).distance_to(p) < 5.7:
					hs[k] = minf(hs[k], low)
		if Rect2(base, Vector2.ONE * SIZE).has_point((a + b) / 2.0):
			var over := (b - a).normalized() * 0.4
			var rows := []             # level behind the wall, then with the land as far as the ditch may reach
			for c: Vector2 in [a - over, b + over]:
				rows.append([minf(at.call(c + side * 6.0), l[4] - 0.1), at.call(c + side * 6.0) + 0.02, at.call(c + side * 11.4) + 0.02])
			for n in 2:
				var d0: Vector2 = side * [0.0, 6.0, 11.4][n]
				var d1: Vector2 = side * [0.0, 6.0, 11.4][n + 1]
				var strip := []
				for c: Array in [[a - over + d0, rows[0][n]], [b + over + d0, rows[1][n]], [b + over + d1, rows[1][n + 1]], [a - over + d1, rows[0][n + 1]]]:
					strip.append(Vector3(c[0].x - base.x, c[1], c[0].y - base.y))
				out.append(strip)
	return out


## The land rises beside a road in a cutting as a bank: a sheer edge would follow the grid of the ground like a saw.
func _bank(top: PackedFloat32Array, w: int, base: Vector2, a: Vector3, b: Vector3, half: float) -> void:
	var p := Vector2(a.x, a.z) - base
	var ab := Vector2(b.x, b.z) - base - p
	var l2 := maxf(ab.length_squared(), 0.001)
	var far := half + 6.0
	var lo := ((p.min(p + ab) - Vector2.ONE * far) / Q).ceil()
	var hi := ((p.max(p + ab) + Vector2.ONE * far) / Q).floor()
	for j in range(maxi(int(lo.y) + 1, 0), mini(int(hi.y) + 1, w - 1) + 1):
		for i in range(maxi(int(lo.x) + 1, 0), mini(int(hi.x) + 1, w - 1) + 1):
			var q := Vector2(i - 1, j - 1) * Q - p
			var t := clampf(q.dot(ab) / l2, 0.0, 1.0)
			var d := q.distance_to(ab * t)
			if d < far:
				top[j * w + i] = minf(top[j * w + i], lerpf(a.y, b.y, t) + maxf(d - half, 0.0) * 1.7)


func _press(ds: PackedFloat32Array, road: PackedFloat32Array, cap: PackedFloat32Array, w: int, base: Vector2, a: Vector3, b: Vector3, half: float, bridge := false, walls := [], foot := PackedFloat32Array()) -> void:
	var p := Vector2(a.x, a.z) - base
	var ab := Vector2(b.x, b.z) - base - p
	var l2 := maxf(ab.length_squared(), 0.001)
	var lo := ((p.min(p + ab) - Vector2.ONE * (half + 11.0)) / Q).ceil()
	var hi := ((p.max(p + ab) + Vector2.ONE * (half + 11.0)) / Q).floor()
	var near := walls.filter(func(l: Array) -> bool: return minf(a.y, b.y) < l[3] + 1.6 and Geometry2D.get_closest_point_to_segment((l[0] + l[1]) / 2.0 - base, p, p + ab).distance_to((l[0] + l[1]) / 2.0 - base) < half + 14.0)
	for j in range(maxi(int(lo.y) + 1, 0), mini(int(hi.y) + 1, w - 1) + 1):
		for i in range(maxi(int(lo.x) + 1, 0), mini(int(hi.x) + 1, w - 1) + 1):
			var q := Vector2(i - 1, j - 1) * Q - p
			var along := q.dot(ab) / l2
			var t := clampf(along, 0.0, 1.0)
			var d := q.distance_to(ab * t) - half
			var k := j * w + i
			if d > 0.0 and d < 11.0 and not near.is_empty():     # the land above a retaining wall does not follow the street at its foot
				var there := base + Vector2(i - 1, j - 1) * Q
				if near.any(func(l: Array) -> bool:
						var over := ((l[1] - l[0]) as Vector2).normalized() * 0.3
						return (l[2] as Vector2).dot(there - l[0]) > 0.0 and Geometry2D.segment_intersects_segment(there, base + p + ab * t, l[0] - over, l[1] + over) != null):
					if d < NEAR + 0.1:
						foot[k] = minf(foot[k], lerpf(a.y, b.y, t) - Paving.GROUND)
					continue
			if absf(along - t) * sqrt(l2) < 2.5 and d < NEAR + 0.1:      # also round the outer side of a bend
				cap[k] = minf(cap[k], lerpf(a.y, b.y, t))
			if d < ds[k] and not bridge:        # the ground only has to stay below a bridge
				ds[k] = d
				road[k] = lerpf(a.y, b.y, t)


func _invent(base: Vector2, w: int, hs: PackedFloat32Array, ds: PackedFloat32Array) -> void:
	var near := PackedInt32Array()
	var c0 := Vector2i(((base - Vector2.ONE * REACH) / Route.CELL).floor())
	var c1 := Vector2i(((base + Vector2.ONE * (SIZE + REACH)) / Route.CELL).floor())
	for cx in range(c0.x, c1.x + 1):
		for cy in range(c0.y, c1.y + 1):
			near.append_array(route.cells.get(Vector2i(cx, cy), PackedInt32Array()))
	near.sort()

	var f := [_far_height(base), _far_height(base + Vector2(SIZE, 0)), _far_height(base + Vector2(0, SIZE)), _far_height(base + Vector2(SIZE, SIZE))]
	for j in w:
		for i in w:
			var u := (i - 1) / float(N)
			var v := (j - 1) / float(N)
			var far_h := lerpf(lerpf(f[0], f[1], u), lerpf(f[2], f[3], u), v)
			var g := _ground(base + Vector2(i - 1, j - 1) * Q, near, far_h)
			hs.append(g.x)
			ds.append(g.y)


## Trees that the map puts into the lane step back to its edge.
func _beside(tree: Vector2, thick := 0.25) -> Vector2:
	if not net:
		return tree
	var p := Things.beside(net, tree, Vector2(thick, thick))
	if p.is_finite() and _blocks_box(p, Vector2.RIGHT * 0.25, Vector2.DOWN * 0.25):
		return Vector2.INF
	if p.is_finite():                      # no trunk grows through the railing of a bridge
		for s in net.inside(Rect2(p, Vector2.ZERO).grow(6.0)):
			if net.has_flag(s, Streets.BRIDGE) and Geometry2D.get_closest_point_to_segment(p, net.flat(net.sa[s]), net.flat(net.sb[s])).distance_to(p) < net.width[net.sway[s]] / 20.0 + 1.2:
				return Vector2.INF
	return p


## A tree beside a street stands behind the kerb, or in a bed in the middle of the parking strip:
## [place, direction of the street, half width of the bed], the last two only for a bed; [] if there is no room.
func _tree_place(tree: Vector2, parking: Array, tall: float) -> Array:
	var p := _beside(tree, clampf(tall * 0.035, 0.25, 0.9))
	if not p.is_finite() or not net:
		return [p] if p.is_finite() else []
	for s: int in parking:
		var way := net.sway[s]
		var a := net.flat(net.sa[s])
		var ab := net.flat(net.sb[s]) - a
		var long := ab.length()
		if long < 0.5:
			continue
		var t := ab / long
		var far := (p - a).dot(t)
		var side := t.cross(p - a)
		var strip := (net.park_r[way] if side > 0.0 else net.park_l[way]) / 10.0
		var half := net.width[way] / 20.0
		if far < 0.0 or far > long or strip < 1.2 or absf(side) > half + strip + 0.45:
			continue
		var out := Vector2(-t.y, t.x) * signf(side)
		var at := a + t * far + out * (half + strip / 2.0)
		var wide := minf(strip / 2.0 - 0.1, 0.95)
		if absf(side) > half + strip - 0.3:      # nearer to the pavement
			at = a + t * far + out * (half + strip + 0.55)
			wide = 0.0
		if _no_street(at, s) and not _blocks_box(at, Vector2.RIGHT * 0.25, Vector2.DOWN * 0.25):
			return [at, t, wide] if wide > 0.0 else [at]
	return [p]


## Whether no other street than s passes there.
func _no_street(p: Vector2, s: int) -> bool:
	for x in net.inside(Rect2(p, Vector2.ZERO).grow(6.0)):
		if x != s and net.sway[x] != net.sway[s] and Paving.shows(net, x) and Geometry2D.get_closest_point_to_segment(p, net.flat(net.sa[x]), net.flat(net.sb[x])).distance_to(p) < net.width[net.sway[x]] / 20.0 + 0.9:
			return false
	return true


## Half the width of a bridge with its pavements; narrow cycle bridges get some room because the rider cuts tight curves a little.
func _deck_half(s: int) -> float:
	var half := net.reach(net.sway[s])
	return half + 0.3 if net.kind[net.sway[s]] > 18 else maxf(half + 0.6, 2.6) if net.sride[s] == 1 else half + 0.6


## Whether the edge of bridge s at p would stand on another bridge at about the same height.
func _in_way(p: Vector3, s: int, bridges: Array) -> bool:
	for x: int in bridges:
		if x == s:
			continue
		var a := net.node(net.sa[x])
		var ab := net.node(net.sb[x]) - a
		var flat := Vector2(ab.x, ab.z)
		var t := clampf(Vector2(p.x - a.x, p.z - a.z).dot(flat) / maxf(flat.length_squared(), 0.01), 0.0, 1.0)
		var c := a + ab * t
		if absf(c.y - p.y) < 2.5 and Vector2(p.x - c.x, p.z - c.z).length() < _deck_half(x) + 0.1:
			return true
	return false


## Whether p lies in the lane of a street on the same deck: no railing may stand there, even where a path joins it.
func _in_lane(p: Vector3, s: int, bridges: Array) -> bool:
	for x: int in bridges:
		if x == s or not net.is_road(x):
			continue
		var a := net.node(net.sa[x])
		var ab := net.node(net.sb[x]) - a
		var flat := Vector2(ab.x, ab.z)
		var t := Vector2(p.x - a.x, p.z - a.z).dot(flat) / maxf(flat.length_squared(), 0.01)
		if t < 0.0 or t > 1.0:
			continue
		var c := a + ab * t
		if absf(c.y - p.y) < 1.2 and Vector2(p.x - c.x, p.z - c.z).length() < net.width[net.sway[x]] / 20.0 - 0.1:
			return true
	return false


## Whether something as high as a railing from p to q (world, on the deck) would stand in a lane that is ridden, on the bridge or up to
## below metres under its edge.
static func _stops_riders(p: Vector3, q: Vector3, rides: Array, below := 1.5) -> bool:
	var a := Vector2(p.x, p.z)
	var b := Vector2(q.x, q.z)
	for l: Array in rides:             # [from, to, half of the free width]
		var c: Vector3 = l[0]
		var d: Vector3 = l[1]
		if minf(c.y, d.y) > maxf(p.y, q.y) + 0.8 or maxf(c.y, d.y) < minf(p.y, q.y) - below:
			continue
		var near := Geometry2D.get_closest_points_between_segments(a, b, Vector2(c.x, c.z), Vector2(d.x, d.z))
		if near[0].distance_to(near[1]) >= l[2]:
			continue
		var long := Vector2(d.x - c.x, d.z - c.z).length()
		var y := lerpf(c.y, d.y, Vector2(c.x, c.z).distance_to(near[1]) / maxf(long, 0.01))
		var wide := a.distance_to(b)
		var edge := lerpf(p.y, q.y, a.distance_to(near[0]) / maxf(wide, 0.01))
		if y < edge + 0.8 and y > edge - below:
			return true
	return false


## How far the street beside a bridge piece is at its two ends, measured from `mid` metres in its middle.
## Without this the edges of lanes that converge would jump at every piece.
func _ends_beside(p: Vector3, q: Vector3, dir: Vector2, side: float, mid: float) -> Vector2:
	var out := Vector2(mid, mid)
	for k in 2:
		var by := net.beside_on_bridge(p if k == 0 else q, dir, side)
		if net.is_road(by[0]) and absf(by[1] - mid) < 2.5:
			out[k] = by[1]
	return out


## A tall lamp with a curved arm over the road. The big river bridges have cables there instead.
func _bridge_lamp(stick: Callable, foot: Vector3, out: Vector3, o: Vector3, big: Array) -> void:
	var here := Vector2(foot.x + o.x, foot.z + o.z)
	if big.any(func(l: Array) -> bool: return Geometry2D.get_closest_point_to_segment(here, l[0], l[1]).distance_to(here) < l[2]):
		return
	if things and Array(things.inside(Rect2(here, Vector2.ZERO).grow(16.0))).any(func(i: int) -> bool: return things.kinds[i] < 3):
		return
	var last := foot
	var thick := 0.085
	for step: Vector2 in [Vector2(0, 4.0), Vector2(0, 7.4), Vector2(0.18, 8.2), Vector2(0.65, 8.75), Vector2(1.35, 8.98), Vector2(2.1, 9.05)]:
		var next := foot + out * step.x + Vector3.UP * step.y
		stick.call(last, next, thick, thick, Color("5d6b78"))
		last = next
		thick = maxf(thick - 0.012, 0.035)
	stick.call(last - out * 0.05, last + out * 0.75, 0.13, 0.05, Color("5d6b78"))
	stick.call(last + out * 0.1 + Vector3.DOWN * 0.06, last + out * 0.65 + Vector3.DOWN * 0.06, 0.1, 0.02, Color("fff0bd"))


## The bridge piece that carries on from s at its end n, or -1.
func _carries_on(s: int, n: int, at_node: Dictionary) -> int:
	var far := net.sb[s] if net.sa[s] == n else net.sa[s]
	var dir := (net.flat(n) - net.flat(far)).normalized()
	var best := -1
	var straight := 0.35
	for x: int in at_node.get(n, []):
		if x == s or (net.kind[net.sway[x]] > 18) != (net.kind[net.sway[s]] > 18) or absf(_deck_half(x) - _deck_half(s)) > 2.5:
			continue
		var other := net.sb[x] if net.sa[x] == n else net.sa[x]
		var along := dir.dot((net.flat(other) - net.flat(n)).normalized()) + (0.2 if net.sway[x] == net.sway[s] else 0.0)
		if along > straight:
			straight = along
			best = x
	return best


## The pieces before and after s that form one deck with it, up to 40 m each way.
func _same_deck(s: int, at_node: Dictionary) -> Dictionary:
	var own := {s: true}
	for start: int in [net.sa[s], net.sb[s]]:
		var now := s
		var n := start
		var far := 0.0
		while far < 40.0:
			now = _carries_on(now, n, at_node)
			if now < 0 or own.has(now):
				break
			own[now] = true
			far += net.flat(net.sa[now]).distance_to(net.flat(net.sb[now]))
			n = net.sb[now] if net.sa[now] == n else net.sa[now]
	return own


## Which way the edge of piece s runs from node n for each metre of width, so that it meets the next piece in the corner.
func _mitre(s: int, n: int, right: Vector2, at_node: Dictionary) -> Vector2:
	var x := _carries_on(s, n, at_node)
	if x < 0 or _carries_on(x, n, at_node) != s:
		return right
	var t := (net.flat(net.sb[x]) - net.flat(net.sa[x])).normalized()
	if (net.sa[x] == n) == (net.sa[s] == n):      # drawn the other way round
		t = -t
	var both := (right + Vector2(-t.y, t.x)).normalized()
	return both / maxf(both.dot(right), 0.6)


## Bridges as slabs with parapets: {top, sides} triangles, piers as [position, height, width].
## Whether another street lies level within 5 m of the edge of a deck.
func _street_beyond(p: Vector3, out: Vector3, s: int) -> bool:
	for x in net.inside(Rect2(p.x, p.z, 0, 0).grow(9.0)):
		if x == s or net.sway[x] == net.sway[s] or not net.is_road(x) or net.has_flag(x, Streets.TUNNEL):
			continue
		var a := net.flat(net.sa[x])
		var b := net.flat(net.sb[x])
		var here := Vector2(p.x, p.z)
		var c := Geometry2D.get_closest_point_to_segment(here, a, b)
		var t := a.distance_to(c) / maxf(a.distance_to(b), 0.01)
		if (c - here).dot(Vector2(out.x, out.z)) > 0.5 and c.distance_to(here) < net.width[net.sway[x]] / 20.0 + 5.0 and absf(net.height_on(x, t) - p.y) < 1.0:
			return true
	return false


## The railings without the short leftovers between lanes that merge: less than 5 m in one piece, next to one that was left out.
static func _whole(fences: Array, cuts: PackedVector3Array) -> Array:
	var ends := {}                     # rounded place -> fences that end there
	var spot := func(p: Vector3) -> Vector2i: return Vector2i(roundi(p.x), roundi(p.z))
	for i in fences.size():
		for k in 2:
			ends.get_or_add(spot.call(fences[i][k]), []).append(i)
	var bare := {}
	for c in cuts:
		for x in range(-1, 2):
			for z in range(-1, 2):
				bare[(spot.call(c) as Vector2i) + Vector2i(x, z)] = true
	var seen := {}
	var out := []
	for i in fences.size():
		if seen.has(i):
			continue
		seen[i] = true
		var run := [i]
		var long := 0.0
		var cut := false
		var rim := false
		var at := 0
		while at < run.size():
			var f: Array = fences[run[at]]
			at += 1
			long += (f[0] as Vector3).distance_to(f[1])
			for k in 2:
				var p: Vector3 = f[k]
				rim = rim or minf(p.x, p.z) < -5.0 or maxf(p.x, p.z) > SIZE + 5.0      # goes on further than this can see
				var here: Vector2i = spot.call(p)
				cut = cut or bare.has(here)
				for x in range(-1, 2):
					for z in range(-1, 2):
						for j: int in ends.get(here + Vector2i(x, z), []):
							if not seen.has(j) and minf(p.distance_to(fences[j][0]), p.distance_to(fences[j][1])) < 1.0:
								seen[j] = true
								run.append(j)
		if long >= 5.0 or not cut or rim:
			out.append_array(run.map(func(j: int) -> Array: return fences[j]))
	return out


func _decks(base: Vector2, height: Callable) -> Dictionary:
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var c := PackedColorArray()
	var silent := [false]              # beyond the edge of this piece of land: worked out, not drawn
	var quad := func(p: Array, up: Vector3, tone: Color) -> void:
		if silent[0]:
			return
		var order := [0, 1, 2, 0, 2, 3] if (p[1] - p[0]).cross(p[2] - p[0]).dot(up) < 0.0 else [0, 2, 1, 0, 3, 2]
		for i in order:
			v.append(p[i])
			n.append(up)
			c.append(tone)
	var bars := {v = PackedVector3Array(), c = PackedColorArray(), uv = PackedVector2Array()}
	# a bar from a to b with a square cross-section
	var stick := func(a: Vector3, b: Vector3, wide: float, tall: float, tone: Color) -> void:
		var t := (b - a).normalized()
		var x := t.cross(Vector3.UP if absf(t.y) < 0.9 else Vector3.RIGHT).normalized()
		var y := x.cross(t).normalized()
		for f: Array in [[x * wide, y * tall], [-x * wide, y * tall], [y * tall, x * wide], [-y * tall, x * wide]]:
			quad.call([a + f[0] - f[1], b + f[0] - f[1], b + f[0] + f[1], a + f[0] + f[1]], (f[0] as Vector3).normalized(), tone)
	var box := Rect2(base, Vector2.ONE * SIZE)
	var big: Array = Streets.landmarks()[1]     # these come with piers of their own
	var all := []
	for s in net.inside(box.grow(24.0)):
		if net.has_flag(s, Streets.BRIDGE):
			all.append(s)
	var rides := []
	for s in net.inside(box.grow(12.0)) if not all.is_empty() else PackedInt32Array():
		if net.sride[s] == 1 and not net.has_flag(s, Streets.TUNNEL):
			rides.append([net.node(net.sa[s]), net.node(net.sb[s]), maxf(minf(net.width[net.sway[s]] / 20.0, 3.5) - 0.3, 0.4)])
	var fences := []                   # railings and parapets, drawn once it is known which are only leftovers
	var cuts := PackedVector3Array()   # the ends of those left out
	var at_node := {}
	for s: int in all:
		for m: int in [net.sa[s], net.sb[s]]:
			at_node.get_or_add(m, []).append(s)
	for s: int in all:
		var a := net.node(net.sa[s])
		var b := net.node(net.sb[s])
		var own := _same_deck(s, at_node)
		var others := all.filter(func(x: int) -> bool: return not own.has(x))
		var way := net.sway[s]
		var rail := net.kind[way] > 18
		var half := _deck_half(s)
		var dir := Vector2(b.x - a.x, b.z - a.z)
		var parts := ceili(dir.length() / 4.0)
		dir = dir.normalized()
		var right := Vector2(-dir.y, dir.x)
		if rail:                       # a deck of tracks close beside a street leaves its lane free
			var most := half
			while half > 1.5 and [-1.0, 1.0].any(func(side: float) -> bool: return _stops_riders(a + Vector3(right.x, 0, right.y) * half * side, b + Vector3(right.x, 0, right.y) * half * side, rides, 2.8)):
				half -= 0.3
			if half <= 1.5:
				half = most            # it crosses the street: narrower does not help
		var road := net.is_road(s)
		var path := net.kind[way] > 13 and not rail
		var fast := net.is_motorway(s)
		var solid := rail or net.kind[way] in [0, 1, 8, 9]      # a parapet; everything else has a railing with bars
		var sunk := 0.14 if road and net.sride[s] == 0 else 0.0      # the road lies a kerb lower than the path beside it
		var before := 0.0              # metres from the start of the way, for the rhythm of dashes and lamps
		var w0 := s - 1
		while w0 >= 0 and net.sway[w0] == way:
			before += net.flat(net.sa[w0]).distance_to(net.flat(net.sb[w0]))
			w0 -= 1
		var long := a.distance_to(b)
		var stone := StoneBridge.of(net, s) if path else {}
		var railed := StoneBridge.railed(net, s)
		var from := _mitre(s, net.sa[s], right, at_node)
		var upto := _mitre(s, net.sb[s], right, at_node)
		# where a path leaves the bridge nothing may stand across it
		var opens := [net.sa[s], net.sb[s]].filter(func(m: int) -> bool:
			return range(net.first[m], net.first[m + 1]).any(func(e: int) -> bool: return not net.has_flag(net.eseg[e], Streets.BRIDGE)))
		for k in parts:
			var p := a.lerp(b, k / float(parts))
			var q := a.lerp(b, (k + 1.0) / parts)
			var mid := (p + q) / 2.0
			silent[0] = not box.has_point(Vector2(mid.x, mid.z))
			if silent[0] and not box.grow(8.0).has_point(Vector2(mid.x, mid.z)):
				continue
			if net.sride[s] == 0 and absf(b.y - a.y) > 0.2 * a.distance_to(b) and [p, mid, q].any(func(m): return _in_way(m, s, all)):
				continue               # stairs that start on a ramp must not rise in its lane
			var o := Vector3(base.x, 0, base.y)
			p -= o
			q -= o
			mid -= o
			p.y -= 0.06 + sunk
			q.y -= 0.06 + sunk
			var r := Vector3(right.x, 0, right.y) * half
			var rp := Vector3(from.x, 0, from.y) if k == 0 else r / half          # one metre to the right at either end
			var rq := Vector3(upto.x, 0, upto.y) if k == parts - 1 else r / half
			var deep := Vector3.DOWN * 1.1
			# decks side by side, such as the pavement of a big bridge, meet without a gap
			var gap := {-1.0: 0.0, 1.0: 0.0}
			for side: float in [-1.0, 1.0]:
				for g: float in [0.1, 0.5, 0.9, 1.3, 1.9, 2.5, 3.1, 3.7]:
					if _in_way(mid + o + r * side * (1.0 + g / half), s, others):
						gap[side] = g + 0.4
						break
			var wl: float = half + gap[-1.0]
			var wr: float = half + gap[1.0]
			var wlq := wl                   # and at the far end of the piece
			var wrq := wr
			var look: Dictionary = net.look(s) if road else Streets.LOOKS["town"]
			var tone := Color("8b8794") if rail else Color("8a90ab")
			var d0 := before + long * k / parts
			var d1 := before + long * (k + 1.0) / parts
			var shift := [0.0, 0.0]         # metres to the right that things along the deck move at its two ends
			# a line along the deck, x metres right of its middle, from f to t of this piece
			var strip := func(x: float, wide: float, f: float, t: float, y: float, col: Color) -> void:
				var x0: float = x + shift[0]
				var x1: float = x + shift[1]
				var l0 := (p + rp * (x0 - wide)).lerp(q + rq * (x1 - wide), f) + Vector3.UP * y
				var l1 := (p + rp * (x0 - wide)).lerp(q + rq * (x1 - wide), t) + Vector3.UP * y
				var r0 := (p + rp * (x0 + wide)).lerp(q + rq * (x1 + wide), f) + Vector3.UP * y
				var r1 := (p + rp * (x0 + wide)).lerp(q + rq * (x1 + wide), t) + Vector3.UP * y
				quad.call([l0, l1, r1, r0], Vector3.UP, col)
			var along := func(x: float, y: float, wide: float, tall: float, col: Color) -> void:
				stick.call(p + rp * (x + shift[0]) + Vector3.UP * y, q + rq * (x + shift[1]) + Vector3.UP * y, wide, tall, col)
			if path:
				for side: float in [-1.0, 1.0]:
					var by := net.beside_on_bridge(mid + o, dir, side)
					if not net.is_road(by[0]):
						continue
					var edge: float = maxf(by[1] - net.shoulder(by[0]), net.width[way] / 20.0 + 0.12)
					if by[1] - edge < net.width[net.sway[by[0]]] / 20.0:
						continue
					look = net.look(by[0])
					tone = look.pave
					var least: float = net.width[way] / 20.0 + 0.12
					var ends := _ends_beside(p + o, q + o, dir, side, by[1])
					ends = (ends - Vector2.ONE * net.shoulder(by[0])).max(Vector2.ONE * least)
					shift = [(ends.x - edge) * side, (ends.y - edge) * side]
					if side < 0.0:
						wl = ends.x
						wlq = ends.y
					else:
						wr = ends.x
						wrq = ends.y
					var out := r.normalized() * side
					var ep := rp * side
					quad.call([p + ep * ends.x, q + rq * side * ends.y, q + rq * side * ends.y + Vector3.DOWN * 0.4, p + ep * ends.x + Vector3.DOWN * 0.4], out, Color("77727c"))
					match look.edge if not opens.any(func(m: int) -> bool: return net.node(m).distance_to(mid + o) < 9.0) else "":
						"":
							pass
						"kerb":
							strip.call(side * (edge - 0.14), 0.14, 0.0, 1.0, 0.012, Color("bdb8b8"))
						"wall":            # a low wall of rusty steel with a sloping foot, cobbles before it
							along.call(side * (edge - 0.12), 0.34, 0.10, 0.36, look.rust)
							along.call(side * (edge - 0.12), 0.72, 0.13, 0.03, (look.rust as Color).lightened(0.12))
							along.call(side * (edge + 0.14), -0.06, 0.18, 0.12, (look.rust as Color).darkened(0.25))
							if look.has("guard"):      # and a guard rail along the road
								along.call(side * (edge + 0.75), 0.45, 0.04, 0.15, Color("b3b0ac"))
								stick.call(p + rp * shift[0] + ep * (edge + 0.7) + Vector3.DOWN * 0.2, p + rp * shift[0] + ep * (edge + 0.7) + Vector3.UP * 0.55, 0.05, 0.05, Color("858d9c"))
						_:                 # guard rail towards the cars, tubes towards the path
							along.call(side * (edge - 0.1), 0.62, 0.04, 0.15, Color("a5a9ae"))
							stick.call(p + rp * shift[0] + ep * (edge - 0.17), p + rp * shift[0] + ep * (edge - 0.17) + Vector3.UP * 0.74, 0.05, 0.05, Color("858d9c"))
							var x: float = 1.55 if look.edge == "guard" else edge - 0.75
							var pale := Color("eef0f4") if look.edge == "guard" else Color("c9ccc8")
							if x > 1.1 and edge - x > 0.4:
								for y: float in [0.6, 1.1]:
									along.call(side * x, y, 0.035, 0.035, pale)
								if look.edge == "guard":
									stick.call(p + rp * shift[0] + ep * x, p + rp * shift[0] + ep * x + Vector3.UP * 1.1, 0.035, 0.035, pale)
								else:      # posts that bend towards the road
									stick.call(p + rp * shift[0] + ep * (x + 0.28), p + rp * shift[0] + ep * (x + 0.26) + Vector3.UP * 0.62, 0.035, 0.035, pale)
									stick.call(p + rp * shift[0] + ep * (x + 0.26) + Vector3.UP * 0.62, p + rp * shift[0] + ep * x + Vector3.UP * 1.1, 0.035, 0.035, pale)
									strip.call(side * (edge - 0.42), 0.16, 0.0, 1.0, 0.012, Color("55505a"))
							elif look.edge == "tubes":      # no room beside the path: the tubes stand on top of the guard rail
								for y: float in [0.92, 1.15]:
									along.call(side * (edge - 0.06), y, 0.035, 0.035, pale)
								stick.call(p + rp * shift[0] + ep * (edge - 0.06) + Vector3.UP * 0.7, p + rp * shift[0] + ep * (edge - 0.06) + Vector3.UP * 1.15, 0.035, 0.035, pale)
					shift = [0.0, 0.0]
					if look.lamps and edge > 1.4 and floori(d1 / 36.0) > floori(d0 / 36.0):
						_bridge_lamp(stick, p.lerp(q, (floorf(d1 / 36.0) * 36.0 - d0) / maxf(d1 - d0, 0.01)) + out * (edge - (0.45 if edge > 1.9 else 0.32)), out, o, [] if look.has("on_span") else big)
				if look.lines and tone == look.pave:
					for x: float in [-1.0, 1.0]:
						strip.call(x * net.width[way] / 20.0, 0.06, 0.0, 1.0, 0.014, Color("f4f5fa"))
			elif rail:
				for side: float in [-1.0, 1.0]:
					for f: float in [1.0, 2.0]:      # the tracks lie side by side
						var by := net.beside_on_bridge(mid + o + Vector3(dir.y, 0, -dir.x) * -side * (f - 1.0) * 5.0, dir, side)
						if net.is_road(by[0]) and net.look(by[0]).has("bed"):
							tone = net.look(by[0]).bed
			elif road and net.width[way] > 50:
				var h := net.width[way] / 20.0
				var lanes: int = net.lanes[way] + net.against[way]
				for x: float in [-1.0, 1.0]:
					strip.call(x * (h - 0.2), 0.14 if fast else 0.07, 0.0, 1.0, 0.014, Color("f4f5fa"))
				var beat := 18.0 if fast else 12.0
				for i in range(1, lanes):
					var start := floorf(d0 / beat) * beat
					while start < d1:
						var f := clampf((start - d0) / (d1 - d0), 0.0, 1.0)
						var t := clampf((start + beat / 3.0 - d0) / (d1 - d0), 0.0, 1.0)
						if t > f:
							strip.call(-h + 0.2 + i * (h * 2.0 - 0.4) / lanes, 0.07, f, t, 0.014, Color("f4f5fa"))
						start += beat
				if net.has_flag(s, Streets.ONEWAY) and net.kind[way] < 4:       # the wall between the two directions
					var by := net.beside_on_bridge(mid + o, dir, -1.0)
					if net.is_road(by[0]) and net.has_flag(by[0], Streets.ONEWAY) and by[1] - h - net.width[net.sway[by[0]]] / 20.0 < 3.0 and way < net.sway[by[0]] \
							and _ends_beside(p + o, q + o, dir, -1.0, by[1])[_ends_beside(p + o, q + o, dir, -1.0, by[1]).min_axis_index()] - h - net.width[net.sway[by[0]]] / 20.0 > -0.3:      # not where they merge
						var x: float = -by[1] / 2.0
						var ends := _ends_beside(p + o, q + o, dir, -1.0, by[1])
						shift = [-ends.x / 2.0 - x, -ends.y / 2.0 - x]
						if _stops_riders(p + o - rp * ends.x / 2.0, q + o - rq * ends.y / 2.0, rides):
							pass
						elif fast:
							for e: float in [-0.5, 0.5]:
								along.call(x + e, 0.5, 0.07, 0.5, Color("dcdbd6"))
								along.call(x + e, 1.1, 0.05, 0.07, Color("a3abb8"))
							strip.call(x, 0.45, 0.0, 1.0, 0.3, Color("6f7182"))
						else:
							strip.call(x, 0.62, 0.0, 1.0, 0.03, Color("bcb4ac"))
							along.call(x, 0.14, 0.32, 0.14, (net.look(s).wall as Color).darkened(0.2))
							along.call(x, 0.55, 0.17, 0.32, net.look(s).wall)
						shift = [0.0, 0.0]
			var near_end := opens.any(func(m: int) -> bool: return net.node(m).distance_to(mid + o) < 26.0)
			if stone.has("grass"):
				tone = StoneBridge.GRASS
			quad.call([p - rp * wl, q - rq * wlq, q + rq * wrq, p + rp * wr], Vector3.UP, tone)
			if not stone.is_empty():
				StoneBridge.piece(quad, stone, p, q, rp, rq, half, d0, d1, func(x: float, z: float) -> float: return height.call(x, z)[0])
				if stone.has("grass"):
					strip.call(0.0, net.width[way] / 20.0, 0.0, 1.0, 0.014, Paving.tone(net, way))
					continue               # low, overgrown and without a railing
			else:
				# the underside reaches as far as the top, or light shines through between two decks
				quad.call([p + rp * maxf(wr, half) + deep, q + rq * maxf(wrq, half) + deep, q - rq * maxf(wlq, half) + deep, p - rp * maxf(wl, half) + deep], Vector3.DOWN, Color("a7a9bd"))
			for side: float in [-1.0, 1.0]:
				var e := r * side
				var edges := [p + rp * side * half, q + rq * side * half]
				if near_end and range(4, 9).any(func(g: int) -> bool: return _in_way(mid + o + e * (1.0 + g / half), s, others)):
					cuts.append_array(edges)
					continue           # where a path leaves the road at the end of a bridge no piece of railing is left between them
				if gap[side] > 0.0 or [p, mid, q].any(func(m): return _in_way(m + o + e * (1.0 + 0.5 / half), s, others)):
					cuts.append_array(edges)
					continue           # the next carriageway lies there: no railing in between
				var out := e.normalized()
				var ep := rp * side
				var eq := rq * side
				if stone.is_empty() and not _stops_riders(p + o + ep * half, q + o + eq * half, rides, 2.9):
					quad.call([p + ep * half, q + eq * half, q + eq * half + deep, p + ep * half + deep], out, Color("c6c9d8"))
				if not rail and [p, mid, q].any(func(m: Vector3) -> bool: return _in_lane(m + o + e, s, all)) or _stops_riders(p + o + ep * half, q + o + eq * half, rides):
					cuts.append_array(edges)
					continue
				if road and near_end and _street_beyond(mid + o + e, out, s):
					cuts.append_array(edges)
					continue           # only a narrow island between two lanes that part or meet
				if railed:
					continue
				fences.append([edges[0], edges[1], out, half, not solid or look.edge in ["tubes", "wall"], stone.get("rail", look.steel), d0, d1, ep, eq, silent[0]])
			# a pier now and then, but not in the water and not on a street
			if k % 9 == 4 and stone.is_empty() and not big.any(func(l): return Geometry2D.get_closest_point_to_segment(Vector2(mid.x, mid.z) + base, l[0], l[1]).distance_to(Vector2(mid.x, mid.z) + base) < l[2]):
				var ground: Array = height.call(mid.x, mid.z)
				if mid.y - ground[0] > 3.5 and not ground[1] and [-0.7, -0.35, 0.0, 0.35, 0.7].all(func(u: float) -> bool: return net.room(Vector2(mid.x, mid.z) + base + right * half * u) > 1.2):
					if _blocks_box(Vector2(mid.x, mid.z) + base, right * half * 0.7, dir * 0.6):
						continue
					for f in 4:
						var x: Vector3 = r * 0.7 * [1, 1, -1, -1][f]
						var x2: Vector3 = r * 0.7 * [1, -1, -1, 1][f]
						var z: Vector3 = Vector3(dir.x, 0, dir.y) * 0.6 * [-1, 1, 1, -1][f]
						var z2: Vector3 = Vector3(dir.x, 0, dir.y) * 0.6 * [1, 1, -1, -1][f]
						var foot := Vector3(mid.x, ground[0] - 0.5, mid.z)
						var head := mid + deep
						quad.call([foot + x + z, foot + x2 + z2, head + x2 + z2, head + x + z], (x + x2 + z + z2).normalized(), Color("b9bccb"))
	silent[0] = false
	for f: Array in _whole(fences, cuts):
		if f[10]:
			continue
		var a: Vector3 = f[0]
		var b: Vector3 = f[1]
		if f[4]:                       # a railing: kerb, posts, hand rail and bars
			var steel: Color = f[5]
			stick.call(a + Vector3.UP * 0.05, b + Vector3.UP * 0.05, 0.14, 0.06, Color("c6c9d8"))
			stick.call(a + Vector3.UP * 1.08, b + Vector3.UP * 1.08, 0.05, 0.04, steel)
			stick.call(a + Vector3.UP * 0.2, b + Vector3.UP * 0.2, 0.025, 0.025, steel)
			stick.call(a, a + Vector3.UP * 1.06, 0.035, 0.035, steel)
			var low := Vector3.UP * 0.2
			var high := Vector3.UP * 1.06
			for corner: Array in [[a + low, f[6]], [b + low, f[7]], [b + high, f[7]], [a + low, f[6]], [b + high, f[7]], [a + high, f[6]]]:
				bars.v.append(corner[0])
				bars.c.append(steel.darkened(0.12))
				bars.uv.append(Vector2(corner[1], 0.0))
			continue
		var top := Vector3.UP * 1.05
		var out: Vector3 = f[2]
		var ea: Vector3 = f[8] * 0.12
		var eb: Vector3 = f[9] * 0.12
		quad.call([a + ea, b + eb, b + eb + top, a + ea + top], out, Color("dfe4ee"))
		quad.call([a - ea, b - eb, b - eb + top, a - ea + top], -out, Color("dfe4ee"))
		quad.call([a - ea + top, b - eb + top, b + eb + top, a + ea + top], Vector3.UP, Color("f4f6ff"))
		quad.call([a - ea, b - eb, b + eb, a + ea], Vector3.DOWN, Color("a7a9bd"))      # it stands out over the deck
	return {v = v, n = n, c = c, bars = bars}


func build(key: Vector2i) -> Dictionary:
	var base := Vector2(key) * SIZE
	var w := N + 3            # one extra ring for seamless normals
	var hs := PackedFloat32Array()
	var ds := PackedFloat32Array()
	var most := PackedFloat32Array()
	var foot := PackedFloat32Array()
	var paving: Paving
	if net:
		paving = Paving.new(net, base, SIZE)
		var both := _city_ground(base, w, paving)
		hs = both[0]
		ds = both[1]
		most = both[2]
		foot = both[3]
	else:
		_invent(base, w, hs, ds)
	var lids := _terraces(key, w, hs, ds, foot) if net else []
	var sea := Shore.flood(lands, key, hs, w, most) if net else {}
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var uvs := PackedVector2Array()
	var idx := PackedInt32Array()
	for j in range(1, N + 2):
		for i in range(1, N + 2):
			var k := j * w + i
			var pos := Vector2(i - 1, j - 1) * Q
			verts.append(Vector3(pos.x, hs[k], pos.y))
			norms.append(Vector3(hs[k - 1] - hs[k + 1], 2 * Q, hs[k - w] - hs[k + w]).normalized())
			uvs.append(base + pos)
			if i <= N and j <= N:
				var o := (j - 1) * (N + 1) + i - 1
				idx.append_array([o, o + 1, o + N + 2, o, o + N + 2, o + N + 1])

	# --- things standing on it
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(key)
	var trees := range(Flora.COUNT).map(func(_k: int) -> PackedFloat32Array: return PackedFloat32Array())
	var rocks := PackedFloat32Array()
	var tufts := PackedFloat32Array()
	var flowers := PackedFloat32Array()
	var houses := []
	var sample := func(x: float, z: float) -> Vector2:
		var i := clampi(int(x / Q), 0, N - 1)
		var j := clampi(int(z / Q), 0, N - 1)
		var u := x / Q - i
		var v := z / Q - j
		var k := (j + 1) * w + i + 1
		return Vector2(
			lerpf(lerpf(hs[k], hs[k + 1], u), lerpf(hs[k + w], hs[k + w + 1], u), v),
			lerpf(lerpf(ds[k], ds[k + 1], u), lerpf(ds[k + w], ds[k + w + 1], u), v))
	if real:
		return _real_things(key, {sea = sea, lids = lids, verts = verts, norms = norms, uvs = uvs, idx = idx, trees = trees, rocks = rocks, tufts = tufts, flowers = flowers, houses = houses}, sample, rng, paving)
	if rng.randf() < 0.3:
		for attempt in 8:
			var x := rng.randf_range(12, SIZE - 12)
			var z := rng.randf_range(12, SIZE - 12)
			var g: Vector2 = sample.call(x, z)
			if g.y > 16.0 and g.y < 45.0:
				houses.append([Vector3(x, g.x, z), rng.randf() * TAU, rng.randi() % 3])
				break
	for i in 34:
		var x := rng.randf() * SIZE
		var z := rng.randf() * SIZE
		var g: Vector2 = sample.call(x, z)
		var forest := noise.get_noise_2d((base.x + x) * 1.7 + 300, (base.y + z) * 1.7)
		if g.y < 8.0 or forest < (-0.05 if i < 22 else -0.4):
			continue
		if houses.any(func(o): return Vector2(o[0].x - x, o[0].z - z).length() < 11.0):
			continue
		if rng.randf() < 0.08:
			_put(rocks, Vector3(x, g.x, z), rng.randf_range(0.5, 1.6), rng.randf() * TAU)
		else:
			var tall := rng.randf_range(6.0, 12.0)
			Flora.put(trees, [Flora.LIME, Flora.BEECH, Flora.SPRUCE, Flora.SPRUCE, Flora.BIRCH, Flora.PINE][rng.randi() % 6], Vector3(x, g.x - 0.1, z), tall, tall * 0.62, rng)
	for i in 2600:
		var x := rng.randf() * SIZE
		var z := rng.randf() * SIZE
		var g: Vector2 = sample.call(x, z)
		if g.y < 3.5 or g.y > 3.6 + pow(rng.randf(), 2.0) * 24.0:
			continue
		if i % 11 == 0:
			_put(flowers, Vector3(x, g.x, z), rng.randf_range(0.8, 1.4), rng.randf() * TAU)
		else:
			_put(tufts, Vector3(x, g.x, z), rng.randf_range(0.6, 1.4), rng.randf() * TAU)
	return {verts = verts, norms = norms, uvs = uvs, idx = idx, trees = trees, rocks = rocks, tufts = tufts, flowers = flowers, houses = houses}


## In built-up streets the pavement reaches the house fronts.
func _pave(base: Vector2, found: Dictionary) -> void:
	var box := Rect2(base, Vector2.ONE * SIZE)
	var fronts := PackedVector2Array()
	var lawns := PackedByteArray()       # of each: 1 before flats, which have a front garden on most residential streets if there is room for one, see Gardens
	for h in city.houses(box.grow(14.0)):
		if h.use in [Houses.Use.FLATS, Houses.Use.OFFICE, Houses.Use.SHOP, Houses.Use.HOTEL]:
			for i in h.ring.size():
				var a: Vector2 = h.ring[i]
				var b: Vector2 = h.ring[(i + 1) % h.ring.size()]
				for k in maxi(1, int(a.distance_to(b) / 6.0)):
					fronts.append(a.move_toward(b, k * 6.0))
					lawns.append(int(h.use == Houses.Use.FLATS))
	for s in net.inside(box.grow(14.0)):
		var way := net.sway[s]
		if net.kind[way] < 2 or net.kind[way] > 8 and net.kind[way] != 14 or net.has_flag(s, Streets.BRIDGE | Streets.TUNNEL):
			continue
		var a := net.flat(net.sa[s])
		var b := net.flat(net.sb[s])
		var half := net.width[way] / 20.0
		var parts := ceili(a.distance_to(b) / 12.0)
		for k in parts:
			var p := a.lerp(b, k / float(parts))
			var q := a.lerp(b, (k + 1.0) / parts)
			var side := (q - p).normalized().orthogonal()
			for turn: float in [-1.0, 1.0]:
				var far := 0.0
				var walk := half + (net.walk_l[way] + net.park_l[way] if turn > 0.0 else net.walk_r[way] + net.park_r[way]) / 10.0
				for i in fronts.size():
					var o := fronts[i] - (p + q) / 2.0
					var out := o.dot(side) * turn
					if lawns[i] and net.kind[way] in [4, 5, 6, 7] and out > walk + 2.2 and absi(hash(Vector2i(way, int(turn)))) % 10 < 8:
						continue
					if out > half and out < half + 13.0 and absf(o.cross(side)) < 9.0:
						far = maxf(far, out)
				if far > 0.0:
					var e := side * turn * (far + 0.5)
					var on := (q - p).normalized() * 1.5
					found.lines.append([s + k * 0.001 + turn * 0.0001, 1.5, Color("c9c5bf"), OsmLand.Kind.HARD, [PackedVector2Array([p - on, q + on, q + on + e, p - on + e])]])


## Paints the streets with their pavements and parking strips.
func _streets(base: Vector2, found: Dictionary) -> void:
	var near := net.inside(Rect2(base, Vector2.ONE * SIZE).grow(14.0))
	var roads := Array(near).filter(func(s): return net.kind[net.sway[s]] < 15)
	var market: bool = found.areas.any(func(x: Array) -> bool: return x[3] == OsmLand.Kind.FIELD and x[6])      # grass between the beds and the way
	for s in near:
		var way := net.sway[s]
		var k := net.kind[way]
		if net.has_flag(s, Streets.BRIDGE | Streets.TUNNEL):
			continue
		var a := net.flat(net.sa[s])
		var b := net.flat(net.sb[s])
		var t := (b - a).normalized()
		var n := Vector2(-t.y, t.x)              # to the right
		var half := net.width[way] / 20.0
		var r := half + net.park_r[way] / 10.0
		var l := half + net.park_l[way] / 10.0
		var band := func(id: float, order: float, x0: float, x1: float, c: Color) -> void:
			if k < 20:                   # the paving on top has the clean edge
				if x0 <= -half: x0 = minf(x0 + 0.5, -0.3)
				if x1 >= half: x1 = maxf(x1 - 0.5, 0.3)
			var e := t * minf(x1 - x0, 6.0) * 0.4    # the ends overlap, so bends have no gaps
			found.lines.append([s + id, order, c, OsmLand.Kind.HARD, [PackedVector2Array([a - e + n * x0, a + n * x0, b + n * x0, b + e + n * x0, b + e + n * x1, a - e + n * x1])]])
		if market and k < 20 and Rect2(base, Vector2.ONE * SIZE).grow(maxf(l, r) + 2.4).intersects(Rect2(a, Vector2.ZERO).expand(b).grow(0.1)):
			var along := t * 1.2
			found.lines.append([s + 0.6, 1.4, Color("8cc257"), OsmLand.Kind.GRASS, [PackedVector2Array([a - along - n * (l + 2.4), b + along - n * (l + 2.4), b + along + n * (r + 2.4), a - along + n * (r + 2.4)])]])
		if k > 19:                     # tracks: a bed of gravel, unless they lie in the street
			if not Trams.in_street(net, roads, (a + b) / 2.0):
				if Trams.in_grass(net, s, roads, (a + b) / 2.0):
					found.lines.append([s + 0.1, 5.7, Color("86c251"), OsmLand.Kind.GRASS, [PackedVector2Array([a - n * 5.5, b - n * 5.5, b + n * 5.5, a + n * 5.5])]])
					band.call(0.2, 6.2, -1.6, 1.6, Color("86c251"))      # and no pavement on the track itself
				else:
					band.call(0.1, 5.8, -1.7, 1.7, Color("aaa39c"))
			continue
		if net.walk_r[way]: band.call(0.1, 6.0, half, r + net.walk_r[way] / 10.0, Color("c3c4cf"))
		if net.walk_l[way]: band.call(0.2, 6.0, -l - net.walk_l[way] / 10.0, -half, Color("c3c4cf"))
		if net.park_r[way]: band.call(0.3, 6.5, half, r, Color("a5a4b2"))
		if net.park_l[way]: band.call(0.4, 6.5, -l, -half, Color("a5a4b2"))
		band.call(0.5, 7.0 if k < 14 else 5.5, -half, half, Paving.tone(net, way))


## The survey lets a wall begin on the lowest ground below it. One on the edge of a bridge would close the street
## underneath, so it starts at the deck. False if it is to be left out: exactly 3 m tall means that nobody
## measured it, and on a bridge that is the railing, which _decks builds anyway.
func _on_the_bridge(h: Dictionary) -> bool:
	if GLASS.any(func(g: Array) -> bool: return Landmarks.to_city(g[0], g[1]).distance_to(h.ring[0]) < g[2]):
		return false
	h.blind.fill(1)
	var box := Rect2(h.ring[0], Vector2.ZERO)
	for p: Vector2 in h.ring:
		box = box.expand(p)
	for b in city.bridges(box.grow(1.5)):
		if b.base < h.base + 1.0 or not Geometry2D.offset_polygon(b.ring, 1.5).any(func(ring: PackedVector2Array) -> bool: return not Geometry2D.intersect_polygons(ring, h.ring).is_empty()):
			continue
		if absf(h.tall - 3.0) < 0.001:
			return false
		var deck: float = b.base
		var far := INF
		for v: Vector3 in b.roof:
			var d := Vector2(v.x, v.z).distance_squared_to(box.get_center())
			if d < far:
				far = d
				deck = v.y
		if not Array(net.inside(box)).any(func(s: int) -> bool:
				return not net.has_flag(s, Streets.BRIDGE | Streets.TUNNEL) and net.node(net.sa[s]).y < deck - 2.0 and not Geometry2D.intersect_polyline_with_polygon(PackedVector2Array([net.flat(net.sa[s]), net.flat(net.sb[s])]), h.ring).is_empty()):
			continue                     # an abutment: no street below it
		var low := deck - 0.4
		if h.base + h.tall < deck + 0.5:
			return false
		for k in h.walls.size():
			var w: PackedVector3Array = h.walls[k]
			for i in w.size():
				w[i].y = maxf(w[i].y, low)
			h.walls[k] = w
		h.tall += h.base - low
		h.base = low
		h.lifted = true
		return true
	return true


## [[box, outline], ...] of the houses that reach into a box, for all that must not stand inside them.
static func outlines(town: City, box: Rect2) -> Array:
	var out := []
	for h: Dictionary in town.houses(box.grow(30.0)):
		if City.is_pylon(h) or h.code in WALLS or h.code in Houses.CANOPIES:
			continue
		var r := Rect2(h.ring[0], Vector2.ZERO)
		for p: Vector2 in h.ring:
			r = r.expand(p)
		if r.intersects(box):
			out.append([r, h.ring])
	return out


## Square metres inside an outline. Taken from its first corner: far from the middle of the map the products of whole
## coordinates are only good to 8 m².
static func size_of(ring: PackedVector2Array) -> float:
	var sum := 0.0
	for i in range(1, ring.size() - 1):
		sum += (ring[i] - ring[0]).cross(ring[i + 1] - ring[0])
	return sum / 2.0


static func _box_of(ring: PackedVector2Array) -> Rect2:
	var box := Rect2(ring[0], Vector2.ZERO)
	for p in ring:
		box = box.expand(p)
	return box


## True if a modelled sight stands where the house is: its middle or half of it lies on the plots of the sights ([[box, outline], ...]).
static func in_a_sight(h: Dictionary, plots: Array) -> bool:
	var ring: PackedVector2Array = h.ring
	var mid := Vector2.ZERO
	for p in ring:
		mid += p / ring.size()
	var box := _box_of(ring)
	var left := [Transform2D(0.0, -mid) * ring]
	var touched := false
	for l: Array in plots:
		if not (l[0] as Rect2).intersects(box):
			continue
		if Geometry2D.is_point_in_polygon(mid, l[1]):
			return true
		var plot := Transform2D(0.0, -mid) * (l[1] as PackedVector2Array)
		var rest := []
		for piece: PackedVector2Array in left:
			for part in Geometry2D.clip_polygons(piece, plot):
				if not Geometry2D.is_polygon_clockwise(part):
					rest.append(part)
		left = rest
		touched = true
	var open := 0.0
	for piece: PackedVector2Array in left:
		open += absf(size_of(piece))
	return touched and open < 0.5 * absf(size_of(ring))


## True for a free-standing wall that lies on the asphalt of a street: a quarter of it is enough.
static func in_the_street(streets: Streets, h: Dictionary) -> bool:
	var ring: PackedVector2Array = h.ring
	var inside := 0.0
	for s in streets.inside(_box_of(ring).grow(8.0)):
		var a := streets.flat(streets.sa[s])
		var b := streets.flat(streets.sb[s])
		var y := (streets.node(streets.sa[s]).y + streets.node(streets.sb[s]).y) / 2.0
		if streets.sride[s] == 0 or streets.has_flag(s, Streets.TUNNEL) or a.distance_to(b) < 0.1 or h.base > y + 2.0 or h.base + h.tall < y + 0.3:
			continue
		var n := (b - a).orthogonal().normalized() * maxf(streets.width[streets.sway[s]] / 20.0 - 0.2, 0.4)
		for part: PackedVector2Array in Geometry2D.intersect_polygons(PackedVector2Array([a + n, b + n, b - n, a - n]), ring):
			inside += size_of(part)
	return absf(inside) > 0.25 * absf(size_of(ring))


## The street whose pavement lies under p: [way outwards, metres from its middle, outer edge of the pavement, its number],
## or [] if there is none. What the land of a street really holds there is narrower than the pavement the game adds.
static func _pavement(streets: Streets, p: Vector2) -> Array:
	var out := []
	var least := INF
	for s in streets.inside(Rect2(p, Vector2.ZERO).grow(9.0)):
		var way := streets.sway[s]
		if streets.sride[s] == 0 or streets.kind[way] > 13 or streets.has_flag(s, Streets.TUNNEL):
			continue
		var a := streets.flat(streets.sa[s])
		var b := streets.flat(streets.sb[s])
		var q := Geometry2D.get_closest_point_to_segment(p, a, b)
		var far := p.distance_to(q)
		if far >= least or far < 0.1:
			continue
		least = far
		out = []
		var half := streets.width[way] / 20.0
		var left := (b - a).orthogonal().dot(p - q) > 0.0
		var walk := (streets.walk_l[way] if left else streets.walk_r[way]) / 10.0
		var edge := half + (streets.park_l[way] if left else streets.park_r[way]) / 10.0 + walk
		if walk > 0.0 and far > half - 0.3 and far < edge:
			out = [(p - q) / far, far, edge, s]
	return out


## Moves the corners of a surveyed outline by `by` and takes roof and walls along.
static func _bend(h: Dictionary, by: PackedVector2Array) -> void:
	var ring: PackedVector2Array = h.ring
	var moved := func(points: PackedVector3Array) -> PackedVector3Array:
		for i in points.size():
			var p := Vector2(points[i].x, points[i].z)
			var least := 0.4
			var add := Vector2.ZERO
			for k in ring.size():
				var a := ring[k - 1]
				var ab := ring[k] - a
				var t := clampf((p - a).dot(ab) / maxf(ab.length_squared(), 0.0001), 0.0, 1.0)
				var far := p.distance_to(a + ab * t)
				if far < least:
					least = far
					add = by[k - 1].lerp(by[k], t)
			points[i] += Vector3(add.x, 0, add.y)
		return points
	if h.has("walls"):
		h.roof = moved.call(h.roof)
		for k in h.walls.size():
			h.walls[k] = moved.call(h.walls[k])
	for i in ring.size():
		ring[i] += by[i]
	h.ring = ring


## Low walls of the survey that would stand in the middle of a pavement go to its outer edge.
static func _off_the_pavement(streets: Streets, h: Dictionary) -> void:
	var ring: PackedVector2Array = h.ring
	var by := PackedVector2Array()
	var on := 0
	for i in ring.size():
		var hit := _pavement(streets, ring[i])
		if hit.is_empty() or streets.has_flag(hit[3], Streets.BRIDGE) or absf(streets.node(streets.sa[hit[3]]).y - h.base) > 1.5:
			by.append(Vector2.ZERO)
			continue
		on += 1
		var out: Vector2 = hit[0]
		var inner := Geometry2D.is_point_in_polygon(ring[i] + out * 0.06, ring)
		by.append(out * (hit[2] - hit[1] + (0.05 if inner else 0.35)))
	if on * 2 > ring.size():
		_bend(h, by)


## A small roof where the map has a bus or tram shelter: that one is drawn by Things.
func _is_shelter(h: Dictionary) -> bool:
	if things == null or not h.code in Houses.CANOPIES:
		return false
	var box := Rect2(h.ring[0], Vector2.ZERO)
	for p: Vector2 in h.ring:
		box = box.expand(p)
	return box.get_area() < 60.0 and Array(things.inside(box.grow(6.0))).any(func(i: int) -> bool: return things.kinds[i] in [5, 6])


## Notes in h.lanes which streets pass through a house: Houses opens a gate for them. A house that only reaches into
## the lane with a corner or a wall gives way by up to GIVE metres, for map and survey differ by that much.
## False for a shed or garage that still stands in the way: then the street wins. The same for small buildings
## that are too low to ride through or stand on the asphalt with a quarter of their area or more.
const GIVE := 0.5
const PASSAGE := 32                # flag of streets that the map leads through a house, see tools/build_streets.py


static func make_way(streets: Streets, h: Dictionary) -> bool:
	if h.has("lifted") or h.code in WALLS:
		return true
	var ring: PackedVector2Array = h.ring
	var box := _box_of(ring)
	var roof: bool = h.code in Houses.CANOPIES
	var small := box.get_area() < 60.0
	var lanes := []
	var beside := []                 # [from, to, metres to keep free, the side the house is on]
	for s in streets.inside(box.grow(1.5)):
		if streets.sride[s] == 0 or streets.has_flag(s, Streets.TUNNEL):
			continue
		var from := streets.node(streets.sa[s])
		var to := streets.node(streets.sb[s])
		var a := Vector2(from.x, from.z)
		var b := Vector2(to.x, to.z)
		var y := maxf(from.y, to.y)
		var clear: float = h.base + h.tall - y
		if h.base > y + 3.0 or clear < 0.5 or a.distance_to(b) < 0.1:       # one that starts higher spans the street; the walls of the others reach the ground
			continue
		var half := streets.width[streets.sway[s]] / 20.0
		var long := 0.0
		for line in Geometry2D.intersect_polyline_with_polygon(PackedVector2Array([a, b]), ring):
			long += line[0].distance_to(line[-1])
		var side := (b - a).orthogonal().normalized()
		if not roof:
			var least := INF           # how far the house goes to both sides here
			var most := -INF
			var e := side * 2.5
			for part in Geometry2D.intersect_polygons(PackedVector2Array([a + e, b + e, b - e, a - e]), ring):
				for p in part:
					least = minf(least, (p - a).dot(side))
					most = maxf(most, (p - a).dot(side))
			if streets.has_flag(s, PASSAGE):      # both houses of a row have their part of it
				if clear > 2.9 and minf(most, half * 0.75) - maxf(least, -half * 0.75) > 0.05 and most > least:
					lanes.append([a, b, maxf(half, 1.0) + 0.35, y, minf(3.6, clear - 0.35)])
					continue
			elif minf(most, -least) < 1.0:
				if most > least and (most + least > 0.0 and least < half or most + least <= 0.0 and -most < half):
					beside.append([a, b, minf(half * 0.75 + 0.08, 1.35), side if most + least > 0.0 else -side, half, y, clear])
				continue
		if long < 0.4:
			continue
		if clear < 2.9 if not roof else small and streets.kind[streets.sway[s]] < 14:
			return false
		lanes.append([a, b, maxf(half, 1.0) + 0.35, y, minf(3.6, clear - 0.35)])
	if roof:                           # its posts stand beside the pavement
		for s in streets.inside(box.grow(4.0)):
			if streets.sride[s] == 1 and streets.kind[streets.sway[s]] < 14 and not streets.has_flag(s, Streets.TUNNEL | Streets.BRIDGE):
				lanes.append([streets.flat(streets.sa[s]), streets.flat(streets.sb[s]), streets.reach(streets.sway[s]) - 0.2, streets.node(streets.sa[s]).y, 3.0])
	elif not beside.is_empty() and not _give_way(h, beside, small and h.tall < 5.5):
		return false
	for l: Array in beside:            # GIVE was not enough: a gate after all
		if l[6] > 2.9 and Geometry2D.intersect_polyline_with_polygon(PackedVector2Array([l[0], l[1]]), h.ring).any(func(line: PackedVector2Array) -> bool: return line[0].distance_to(line[-1]) > 0.3):
			lanes.append([l[0], l[1], maxf(l[4], 1.0) + 0.35, l[5], minf(3.6, l[6] - 0.35)])
	if not lanes.is_empty():
		h.lanes = lanes
	elif small and not roof and in_the_street(streets, h):
		return false               # a shed on the asphalt, or a small tower that comes up through a bridge
	return true


## See make_way. False if it is `small` and not even that helps.
static func _give_way(h: Dictionary, beside: Array, small: bool) -> bool:
	var ring: PackedVector2Array = h.ring
	var by := PackedVector2Array()
	by.resize(ring.size())
	for turn in 3:
		for l: Array in beside:
			var a: Vector2 = l[0]
			var along: Vector2 = ((l[1] as Vector2) - a).normalized()
			var long: float = a.distance_to(l[1])
			var side: Vector2 = l[3]
			for i in ring.size():        # both ends of a wall move as far as its worst place asks for
				var p := ring[i - 1] + by[i - 1]
				var q := ring[i] + by[i]
				var t0 := 0.0
				var t1 := 1.0
				var u0 := (p - a).dot(along)
				var u1 := (q - a).dot(along)
				if absf(u1 - u0) < 0.001:
					if u0 < 0.0 or u0 > long:
						continue
				else:
					t0 = clampf(minf(-u0 / (u1 - u0), (long - u0) / (u1 - u0)), 0.0, 1.0)
					t1 = clampf(maxf(-u0 / (u1 - u0), (long - u0) / (u1 - u0)), 0.0, 1.0)
					if t1 - t0 < 0.0001:
						continue
				var need: float = l[2] - minf((p.lerp(q, t0) - a).dot(side), (p.lerp(q, t1) - a).dot(side))
				if need < 0.01 or need > 3.0:
					continue
				if (p - a).dot(side) < l[2] + 0.02 or t0 < 0.5: by[i - 1] += side * need * (1.0 if t0 < 0.5 else 0.5)
				if (q - a).dot(side) < l[2] + 0.02 or t1 > 0.5: by[i] += side * need * (1.0 if t1 > 0.5 else 0.5)
		for i in by.size():
			by[i] = by[i].limit_length(GIVE)
	var most := Vector2.ZERO
	for v in by:
		if v.length() > most.length(): most = v
	if small:                          # as a whole, so that it keeps its shape
		by.fill(most)
	if most != Vector2.ZERO:
		_bend(h, by)
	if not small:
		return true
	ring = h.ring
	for l: Array in beside:
		var a: Vector2 = l[0]
		var e: Vector2 = l[3] * maxf(l[2] - 0.35, 0.3)
		for line in Geometry2D.intersect_polyline_with_polygon(PackedVector2Array([a + e, l[1] + e]), ring):
			if line[0].distance_to(line[-1]) > 0.3:
				return false
	return true


## A piece of a garden wall of the map, [number, from, to, ...], moved off the pavement that the game adds. [] beside a bridge, which has railings.
func _beside_pavement(w: Array) -> Array:
	var out := w.duplicate()
	for k in [1, 2]:
		var hit := _pavement(net, w[k])
		if hit.is_empty():
			continue
		if net.has_flag(hit[3], Streets.BRIDGE):
			return []
		out[k] = (w[k] as Vector2) + (hit[0] as Vector2) * (hit[2] - hit[1] + w[4] + 0.05)
	return out


## True on the roadway, the parking strip or the pavement of a street.
static func on_a_street(streets: Streets, p: Vector2) -> bool:
	for s in streets.inside(Rect2(p, Vector2.ZERO).grow(9.0)):
		var way := streets.sway[s]
		if streets.sride[s] == 0 or streets.kind[way] > 13 or streets.has_flag(s, Streets.TUNNEL | Streets.BRIDGE):
			continue
		var a := streets.flat(streets.sa[s])
		var b := streets.flat(streets.sb[s])
		var o := p - Geometry2D.get_closest_point_to_segment(p, a, b)
		var left := (b - a).orthogonal().dot(o) > 0.0
		if o.length() < streets.width[way] / 20.0 + ((streets.park_l[way] + streets.walk_l[way]) if left else (streets.park_r[way] + streets.walk_r[way])) / 10.0 - 0.05:
			return true
	return false


## What is left of a hedge or fence, [something, from, to, ...]: one along the pavement moves to its outer edge, one across it ends there.
static func clear_of_streets(streets: Streets, f: Array) -> Array:
	var ends := [_pavement(streets, f[1]), _pavement(streets, f[2])]
	var g := f.duplicate()
	if not ends[0].is_empty() and not ends[1].is_empty() and (ends[0][0] as Vector2).dot(ends[1][0]) > 0.8:
		for k in 2: g[k + 1] = (f[k + 1] as Vector2) + (ends[k][0] as Vector2) * (ends[k][2] - ends[k][1] + 0.3)
	var a: Vector2 = g[1]
	var b: Vector2 = g[2]
	var parts := maxi(1, ceili(a.distance_to(b) / 0.5))
	var out := []
	var from := -1
	for i in parts + 1:
		var good := i < parts and not on_a_street(streets, a.lerp(b, (i + 0.5) / parts))
		if good and from < 0: from = i
		elif not good and from >= 0:
			if from == 0 and i == parts: return [g]
			if i - from > 1:
				var h := g.duplicate()
				h[1] = a.lerp(b, from / float(parts))
				h[2] = a.lerp(b, i / float(parts))
				out.append(h)
			from = -1
	return out


func _blocks_box(p: Vector2, x: Vector2, z: Vector2) -> bool:
	return not route is Roam and _blocks_track(PackedVector2Array([p + x + z, p + x - z, p - x - z, p - x + z]))


## A recorded track can leave the mapped streets. Check the actual road
## against nearby footprints, including the chase camera behind the start.
func _blocks_track(ring: PackedVector2Array) -> bool:
	if route is Roam or not route.track:
		return false
	var box := Rect2(ring[0], Vector2.ZERO)
	for p in ring:
		box = box.expand(p)
	var search := box.grow(16.0 + Route.STEP)
	var lo := Vector2i((search.position / Route.CELL).floor())
	var hi := Vector2i((search.end / Route.CELL).floor())
	for x in range(lo.x, hi.x + 1):
		for z in range(lo.y, hi.y + 1):
			for i in route.cells.get(Vector2i(x, z), PackedInt32Array()):
				if i + 1 >= route.pts.size() or not search.has_point(route.pts[i]) or route.track.bridge[i]:
					continue
				var a := route.pts[i]
				var b := route.pts[i + 1]
				var radius := maxf(route.track.half[i], route.track.half[i + 1])
				if i == 0:
					a -= (b - a).normalized() * 4.0
					radius = maxf(radius, route.track.line[0] + 1.0)
				if not box.grow(radius).intersects(Rect2(a, b - a).abs(), true):
					continue
				if Geometry2D.is_point_in_polygon(a, ring):
					return true
				for k in ring.size():
					var pair := Geometry2D.get_closest_points_between_segments(a, b, ring[k - 1], ring[k])
					if pair[0].distance_squared_to(pair[1]) < radius * radius:
						return true
	return false


## In Heerdt the survey still has temporary roofs over the east wing.
## Split at the two party walls of OSM 1346444064. The passage is estimated
## from the courtyard mark. It is scenery, not a new rideable street.
const HEERDT_BLOCK := 37947263558835
const PASSAGE_A := Vector2(-2207, -252)
const PASSAGE_B := Vector2(-2181, -226)


static func _heerdt_wings(h: Dictionary) -> Array:
	var r: PackedVector2Array = h.ring
	if r.size() != 30 or r[0].distance_to(Vector2(-2193, -269)) > 1.0:
		return [h]  # the survey has changed
	var east := Vector2(-2183.03, -257.73)
	var south := Vector2(-2194.55, -229.25)
	var wings := [PackedVector2Array([east]) + r.slice(26) + r.slice(0, 3),
		PackedVector2Array([south]) + r.slice(4, 24),
		PackedVector2Array([east, r[3], south, r[23], r[24], r[25], r[26]])]
	var out := []
	for i in wings.size():
		var passage := i == 2
		var part := {id = h.id + i, code = h.code, use = Houses.Use.FLATS, base = h.base,
			ring = wings[i], tall = 15.5 if passage else h.tall, levels = 5 if passage else 3, shape = "flat"}
		if passage:
			part.lanes = [[PASSAGE_A, PASSAGE_B, 2.15, 32.2, 2.95]]
			part.entry_y = 34.6  # street floor above the lower courtyard
		out.append(part)
	return out


## A survey made during construction sometimes records only a shared slab.
## Require a row of mapped homes covering it, even across a chunk boundary.
func _townhouses(slab: Dictionary, key: Vector2i) -> Array:
	var row := []
	var seen := {}
	var centre := slab.ring[0] as Vector2
	var area := 0.0
	for i in slab.ring.size():
		var a: Vector2 = slab.ring[i]
		var b: Vector2 = slab.ring[i - 1]
		if centre.distance_to(a) > 60.0:
			return []
		area += (b - centre).cross(a - centre) * 0.5
	var covered := 0.0
	for land in lands:
		for x in range(key.x - 1, key.x + 2):
			for y in range(key.y - 1, key.y + 2):
				for home: Dictionary in land.cells.get(Vector2i(x, y), {}).get("houses", []):
					if not home.townhouse or home.levels < 2 or seen.has(home.id):
						continue
					seen[home.id] = true
					var mid := Vector2.ZERO
					for p: Vector2 in home.ring:
						mid += p / home.ring.size()
					if not Geometry2D.is_point_in_polygon(mid, slab.ring):
						continue
					var overlap := Geometry2D.intersect_polygons(slab.ring, home.ring)
					if overlap.size() != 1:
						continue
					var part := overlap[0]
					var footprint := 0.0
					for i in home.ring.size():
						footprint += (home.ring[i - 1] - mid).cross(home.ring[i] - mid) * 0.5
					var shared := 0.0
					for i in part.size():
						shared += (part[i - 1] - mid).cross(part[i] - mid) * 0.5
					if absf(shared) < absf(footprint) * 0.8:
						continue
					covered += absf(shared)
					var house := home.duplicate()
					house.code = slab.code
					house.base = slab.base
					if house.shape == "":
						house.ridge = false
					row.append(house)
	return row if row.size() >= 2 and covered > absf(area) * 0.75 else []


## Cars on the parking strips of the streets, on one place out of five. They leave junctions, crossing paths, tree beds, bus stops
## and driveways free. A place always has the same car.
func _parked(base: Vector2, paving: Paving, beds: Array, stops: Array, walls: Array) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	var here := Rect2(base, Vector2.ONE * SIZE)
	for s in net.inside(here.grow(4.0)):
		var way := net.sway[s]
		if net.kind[way] > 13 or net.park_r[way] + net.park_l[way] == 0 or not Paving.shows(net, s) or net.has_flag(s, Streets.BRIDGE | Streets.TUNNEL):
			continue
		var a := net.flat(net.sa[s])
		var b := net.flat(net.sb[s])
		var long := a.distance_to(b)
		if long < 0.05:
			continue
		var t := (b - a) / long
		var from := 0.0                # metres from the start of the way: the places run on from piece to piece
		var w := s - 1
		while w >= 0 and net.sway[w] == way:
			from += net.flat(net.sa[w]).distance_to(net.flat(net.sb[w]))
			w -= 1
		var others := []               # what may cross: [from, to, half the width]
		var bends := []                # the pieces of the same street around this one
		for x in net.inside(Rect2(a, Vector2.ZERO).expand(b).grow(9.0)):
			if net.sway[x] != way and net.kind[net.sway[x]] < 20 and not net.has_flag(x, Streets.BRIDGE | Streets.TUNNEL):
				others.append([net.flat(net.sa[x]), net.flat(net.sb[x]), net.width[net.sway[x]] / 20.0])
			elif net.sway[x] == way and x != s:
				bends.append([net.flat(net.sa[x]), net.flat(net.sb[x])])
		for side: int in [1, -1]:
			var away := Vector2(-t.y, t.x) * side
			var deep: float = (net.park_r[way] if side > 0 else net.park_l[way]) / 10.0
			if deep < 1.7:
				continue
			var across := deep > 4.0   # nose to the kerb
			var step := 2.7 if across else 6.1
			var half := Vector2(0.95, 2.2) if across else Vector2(2.25, 0.9)      # along the street and across it
			for i in range(ceili((from - step / 2.0) / step), ceili((from + long - step / 2.0) / step)):
				var luck := hash([way, i, side])
				if luck % 5 > 0:
					continue
				var m := (i + 0.5) * step - from
				var c := a + t * m + away * (net.width[way] / 20.0 + deep / 2.0)
				if not here.has_point(c):
					continue
				if beds.any(func(spot: Array) -> bool: return c.distance_to(spot[0]) < half.x + 1.6) or stops.any(func(stop: Array) -> bool: return c.distance_to(stop[1]) < 16.0):
					continue
				if others.any(func(x: Array) -> bool:
						var near := Geometry2D.get_closest_points_between_segments(c - t * (half.x + 3.0), c + t * (half.x + 3.0), x[0], x[1])
						return near[0].distance_to(near[1]) < x[2] + half.y + 0.2):
					continue
				if bends.any(func(x: Array) -> bool:           # on the inner side of a bend it would stand on the way round the corner
						return [-1.0, 1.0].any(func(e: float) -> bool:
							var end := c + t * e * (half.x + 0.8)
							return Geometry2D.get_closest_point_to_segment(end, x[0], x[1]).distance_to(end) < net.width[way] / 20.0 + deep / 2.0 - 0.35)):
					continue
				var among := paving.beside(c - t * 3.0, c + t * 3.0)
				var y := INF
				for k: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
					var on: Array = paving.level(c + t * k.x * half.x + away * k.y * half.y, among)
					y = minf(y, on[0] if on[1] == 0 else -INF)      # on the asphalt with all four wheels
				if y == -INF or Things.inside_house(c, walls) >= 0:
					continue
				var nose: Vector2 = away if across else t * (1.0 if side > 0 or net.has_flag(s, Streets.ONEWAY) else -1.0)
				Shore._put(out, "car", Vector3(c.x - base.x, y, c.y - base.y), atan2(nose.x, nose.y), (luck >> 4) % 90)
	return out


## Stands the mapped things on the chunk instead of invented ones.
func _real_things(key: Vector2i, out: Dictionary, sample: Callable, rng: RandomNumberGenerator, paving: Paving = null) -> Dictionary:
	var base := Vector2(key) * SIZE
	var found := OsmLand.gather(lands, key)
	if net:
		_streets(base, found)
	if net and city:
		_pave(base, found)
		if Rect2(base, Vector2.ONE * SIZE).grow(20.0).has_point((PASSAGE_A + PASSAGE_B) / 2.0):
			var side := (PASSAGE_B - PASSAGE_A).orthogonal().normalized() * 1.9
			found.lines.append([HEERDT_BLOCK, 5.3, Color("c3bdb3"), OsmLand.Kind.HARD,
				[PackedVector2Array([PASSAGE_A + side, PASSAGE_B + side, PASSAGE_B - side, PASSAGE_A - side])]])
	if net:
		OsmLand.beyond(key, found)
		Shore.strand(found, out.sea, base)
	var pictures := OsmLand.paint(key, found)
	out.ground = pictures[0]
	out.stuffs = pictures[1]
	out.lamps = PackedFloat32Array()
	out.stops = []
	var height := func(x: float, z: float) -> float: return sample.call(clampf(x, 0.0, SIZE), clampf(z, 0.0, SIZE)).x
	out.signs = []
	var homes: Array = found.houses
	if city:
		homes = city.houses(Rect2(base, Vector2.ONE * SIZE)).filter(func(h):
			return not City.is_pylon(h) and not _blocks_track(h.ring) and not in_a_sight(h, landmarks))
		var additions := []
		for i in range(homes.size() - 1, -1, -1):
			var h: Dictionary = homes[i]
			if h.id == HEERDT_BLOCK:
				homes.remove_at(i)
				additions.append_array(_heerdt_wings(h))
			elif h.code == 310011000 and h.tall < 2.3:
				var row := _townhouses(h, key)
				if not row.is_empty() and not row.any(func(o): return _blocks_track(o.ring)):
					homes.remove_at(i)
					additions.append_array(row)
		homes.append_array(additions)
		if net:
			homes = homes.filter(func(h: Dictionary) -> bool: return not h.code in WALLS or _on_the_bridge(h) and not in_the_street(net, h))
			for h: Dictionary in homes:
				if h.code in WALLS and not h.has("lifted"):
					_off_the_pavement(net, h)
			for list: String in ["hedges", "fences"]:
				var left := []
				for f: Array in found[list]: left.append_array(clear_of_streets(net, f))
				found[list] = left
			found.walls = found.walls.map(_beside_pavement).filter(func(w: Array) -> bool: return not w.is_empty())
		if net:
			homes = homes.filter(func(h: Dictionary) -> bool: return make_way(net, h) and not _is_shelter(h))
		found.houses = homes          # nothing grows inside them
		out.rings = homes.map(func(h: Dictionary) -> PackedVector2Array: return h.ring)
	var walls := outlines(city, Rect2(base, Vector2.ONE * SIZE)) if net and city else []
	out.walls = walls
	if net:
		var ways := []
		for s in net.inside(Rect2(base, Vector2.ONE * SIZE).grow(20.0)):
			if net.sride[s] == 1 or net.kind[net.sway[s]] < 9:
				ways.append([net.flat(net.sa[s]), net.flat(net.sb[s])])
		# A house belongs to the chunk of its centre, but its corners can be well outside.
		var lot := func(x: float, z: float) -> float:
			if city and (x < 0.0 or z < 0.0 or x > SIZE or z > SIZE):
				var p := base + Vector2(x, z)
				if city.covers(p):
					return city.height(p)
			return height.call(x, z)
		var done := Houses.build(homes, found.walls, found.pois.map(func(p): return [p[1], p[2], p[3]]), Transform3D(Basis.IDENTITY, Vector3(-base.x, 0, -base.y)), lot, ways)
		out.buildings = done.arrays
		out.signs = done.signs
	else:
		out.buildings = OsmLand.build_houses(key, found, height)
	var kind := func(x: float, z: float) -> int:
		return roundi(pictures[1].get_pixel(mini(int(x * 2.0), OsmLand.PX - 1), mini(int(z * 2.0), OsmLand.PX - 1)).r * 255.0) & 7
	var known := []                # trees measured by the city: real sizes and kinds
	var places := []
	if net:
		var here := Rect2(base, Vector2.ONE * SIZE)
		var beds := []
		var parking := Array(net.inside(here.grow(12.0))).filter(func(s: int) -> bool:
			var way := net.sway[s]
			return net.kind[way] < 14 and net.park_r[way] + net.park_l[way] > 0 and not net.has_flag(s, Streets.BRIDGE | Streets.TUNNEL))
		for t: Array in net.trees_in(here.grow(6.0)):
			known.append(t)
			if here.has_point(t[0]):
				var spot := _tree_place(t[0], parking, t[1])
				places.append(spot)
				if spot.size() > 1:
					beds.append(spot)
			else:
				places.append([])
		out.paving = paving.build(pictures[0], beds)
		out.trams = Trams.build(net, base, SIZE, height, paving, walls)
		out.decks = _decks(base, func(x: float, z: float) -> Array: return [height.call(x, z), x < 0.0 or z < 0.0 or x >= SIZE or z >= SIZE or kind.call(x, z) == OsmLand.Kind.WATER])
	if net:
		out.shore = Shore.build(out, out.sea, found, base, height, kind)
		if paving:
			var cars := _parked(base, paving, places.filter(func(spot: Array) -> bool: return spot.size() > 1), found.stops, walls)
			if not cars.is_empty():
				out.shore.items.car = (out.shore.items.get("car", PackedFloat32Array()) as PackedFloat32Array) + cars
		for strip: Array in out.lids:
			var from: int = out.verts.size()
			for p: Vector3 in strip:
				out.verts.append(p)
				out.norms.append(Vector3.UP)
				out.uvs.append(base + Vector2(p.x, p.z))
			var round := (strip[1] - strip[0] as Vector3).cross(strip[2] - strip[0]).y < 0.0
			out.idx.append_array([from, from + 1, from + 2, from, from + 2, from + 3] if round else [from, from + 2, from + 1, from, from + 3, from + 2])
	var sights := []               # small sights that replace no house: nothing grows in them
	if net:
		for id: String in Landmarks.ids():
			var sight := Landmarks.site(id)
			if sight.reach < 25.0:
				var middle := Landmarks.to_city(sight.lat, sight.lon)
				if Rect2(base, Vector2.ONE * SIZE).grow(sight.reach).has_point(middle):
					sights.append([middle, sight.reach + 1.0])
	var indoors := func(p: Vector2) -> bool:
		return sights.any(func(l: Array) -> bool: return p.distance_to(l[0]) < l[1]) or Things.inside_house(p, walls) >= 0 \
				or walls.is_empty() and found.houses.any(func(h): return Geometry2D.is_point_in_polygon(p, h.ring))
	var stages := []              # raised platforms: [outline, top]
	for g: Array in found.stages:
		var ring := PackedVector2Array()
		var top := 0.0
		for i in g.size() / 4:
			ring.append(Vector2(g[i * 4], g[i * 4 + 1]))
			top += float(g[i * 4 + 2]) / (g.size() / 4)
		stages.append([ring, top])
	var upon := func(x: float, z: float) -> float:       # the ground, or the platform on it
		var y: float = height.call(x, z)
		for l: Array in stages:
			if l[1] > y and Geometry2D.is_point_in_polygon(base + Vector2(x, z), l[0]): y = l[1]
		return y
	var roofed := func(p: Vector2) -> bool: return things != null and things.roofed(p)
	var near_rhine := net != null and Flora.by_the_rhine(base + Vector2.ONE * SIZE / 2.0)
	var damp := func(q: Vector2) -> bool:               # meadows by the river; willows grow neither on squares nor between houses
		return near_rhine and int(kind.call(clampf(q.x, 0.0, SIZE - 0.1), clampf(q.y, 0.0, SIZE - 0.1))) not in [OsmLand.Kind.HARD, OsmLand.Kind.TOWN]
	for i in known.size():
		var t: Array = known[i]
		if places[i].is_empty():
			continue
		if Things.inside_house(places[i][0], walls) >= 0 or roofed.call(places[i][0]):
			continue
		var q: Vector2 = places[i][0] - base
		var sort := Flora.of_city(t[3], t[1], t[2], t[0], damp.call(q))
		Flora.put(out.trees, sort, Vector3(q.x, height.call(q.x, q.y) - 0.1, q.y), t[1], t[2], rng, Flora.tint(sort, Color("6a3440")) if t[3] == 5 else Color.WHITE)
	for tree: Vector2 in found.trees + found.slender:
		if known.any(func(t): return t[0].distance_squared_to(tree) < 36.0):
			continue
		var p := _beside(tree)
		if not p.is_finite() or Things.inside_house(p, walls) >= 0 or roofed.call(p):
			continue
		var q := p - base
		var at := Vector3(q.x, height.call(q.x, q.y) - 0.1, q.y)
		if found.slender.has(tree):
			Flora.put(out.trees, Flora.BEECH, at, rng.randf_range(22.0, 26.0), 7.0, rng)
			continue
		var tall := rng.randf_range(6.0, 9.5)
		var on_square: bool = int(kind.call(clampf(q.x, 0.0, SIZE - 0.1), clampf(q.y, 0.0, SIZE - 0.1))) == OsmLand.Kind.HARD
		var sort: int = Flora.PLANE if on_square and absi(hash(Vector2i((p / 170.0).floor()))) % 100 < 50 else Flora.of_city(0, tall, tall * 0.75, p, damp.call(q))
		Flora.put(out.trees, sort, at, tall, tall * 0.75, rng)
	var blocked := Callable() if route is Roam else _blocks_box
	if things:
		out.things = things.build(net, base, SIZE, upon, blocked, walls)
	for p: Vector2 in found.lamps if not things else PackedVector2Array():
		var q := p - base
		_put(out.lamps, Vector3(q.x, height.call(q.x, q.y), q.y), 1.0, rng.randf() * TAU)
	for t in found.stops:
		var q: Vector2 = t[1] - base
		var y: float = height.call(q.x, q.y)
		var turn: float = t[3]
		var i := things.stop_near(t[1]) if things else -1
		if things and i < 0:
			continue
		if i >= 0:                 # the name hangs on the post of the stop
			var post := things.roadside(net, i, blocked, walls)
			if not post.is_finite():
				continue
			q = post - base
			y = Things.stand(net, post, upon.call(q.x, q.y))
			turn = things.spots[i * 3 + 2]
		out.stops.append([Vector3(q.x, y, q.y), t[2], turn])
	var decks := Array(net.inside(Rect2(base, Vector2.ONE * SIZE).grow(4.0))).filter(func(s: int) -> bool: return net.has_flag(s, Streets.BRIDGE)) if net else []
	var on_deck := func(p: Vector2) -> bool:      # `sample` knows only the streets on the ground
		return decks.any(func(s: int) -> bool:
			return p.distance_to(Geometry2D.get_closest_point_to_segment(p, net.flat(net.sa[s]), net.flat(net.sb[s]))) < net.width[net.sway[s]] / 20.0 + 2.5)
	var gardens: PackedByteArray = city.gardens(key) if city is City else PackedByteArray()
	if not gardens.is_empty():
		var leaves := RandomNumberGenerator.new()
		leaves.seed = hash(key) ^ 681
		for i in range(0, gardens.size(), 3):
			var q := Vector2(gardens[i], gardens[i + 1])
			var p := base + q
			var sort := gardens[i + 2]       # see build_scenery.py
			var floor_is: int = kind.call(q.x, q.y)
			if sort < 4 and floor_is not in [OsmLand.Kind.GRASS, OsmLand.Kind.TOWN, OsmLand.Kind.OPEN] or sort > 5 and floor_is in [OsmLand.Kind.WATER, OsmLand.Kind.WOOD, OsmLand.Kind.SAND]:
				continue
			var g: Vector2 = sample.call(q.x, q.y)
			if (g.y < 5.0 if sort != 5 or net == null else net.room(p) < 0.8) or indoors.call(p) or on_deck.call(p) or _blocks_box(p, Vector2.RIGHT, Vector2.DOWN):
				continue
			if sort > 5 and net and net.room(p) < 1.0:       # paths as well
				continue
			if sort in [6, 7]:                     # a belt is closed below by bushes
				var low := (q + Vector2.from_angle(leaves.randf() * TAU) * 2.6).clamp(Vector2.ZERO, Vector2.ONE * (SIZE - 0.1))
				var under: Vector2 = sample.call(low.x, low.y)
				if out.has("shore") and under.y > 5.0 and kind.call(low.x, low.y) in [OsmLand.Kind.GRASS, OsmLand.Kind.TOWN, OsmLand.Kind.OPEN] and not indoors.call(base + low) and not on_deck.call(base + low):
					Shore._put(out.shore.items.get_or_add("shrub", PackedFloat32Array()), "shrub", Vector3(low.x, under.x - 0.15, low.y), leaves.randf() * TAU, leaves.randi() % 105)
				if sort == 7 and leaves.randf() < 0.45:
					Shore._put(out.shore.items.get_or_add("shrub", PackedFloat32Array()), "shrub", Vector3(q.x, g.x - 0.15, q.y), leaves.randf() * TAU, leaves.randi() % 105)
					continue
				var high := leaves.randf_range(9.0, 15.0) if sort == 6 else leaves.randf_range(4.5, 10.0)
				Flora.put(out.trees, [Flora.LIME, Flora.BIRCH, Flora.BEECH, Flora.WILLOW if damp.call(q) else Flora.LIME][leaves.randi() % 4], Vector3(q.x, g.x - 0.12, q.y), high, leaves.randf_range(6.4, 9.2) * (1.0 if sort == 6 else 0.7), leaves)
				continue
			var tall := 7.6 * leaves.randf_range(0.9, 1.55) * ([1.0, 1.0, 1.35, 1.35, 2.3, 1.0, 1.0, 1.0, 1.1][sort] as float)
			var what := Flora.of_garden(leaves.randf())
			if sort == 4: what = Flora.WILLOW
			elif sort == 5: what = Flora.LIME          # rows set by hand
			elif sort in [2, 3]: what = Flora.of_city(0, tall, tall * 0.7, p, damp.call(q))
			elif what in [Flora.FRUIT, Flora.BALL]: tall *= 0.6
			Flora.put(out.trees, what, Vector3(q.x, g.x - 0.12, q.y), tall, tall * leaves.randf_range(0.62, 0.86), leaves)
	for i in 140:                  # woods, and here and there a garden tree
		var x := rng.randf() * SIZE
		var z := rng.randf() * SIZE
		var k: int = kind.call(x, z)
		if k != OsmLand.Kind.WOOD and not (k == OsmLand.Kind.TOWN and i < 8 and gardens.is_empty()):
			continue
		var g: Vector2 = sample.call(x, z)
		if g.y < 5.5 or indoors.call(base + Vector2(x, z)) or on_deck.call(base + Vector2(x, z)):
			continue
		if k == OsmLand.Kind.WOOD and net:      # the hills here carry old beeches: high stems, few spruces, young trees below
			if i % 4 == 0:
				var young := rng.randf_range(2.6, 5.0)
				Flora.put(out.trees, Flora.LIME if rng.randf() < 0.7 else Flora.SPRUCE, Vector3(x, g.x - 0.4, z), young, young * 0.75, rng, Color(1.15, 1.1, 0.85))
			else:
				var high := rng.randf_range(15.0, 23.0)
				Flora.put(out.trees, Flora.of_wood(rng.randf()), Vector3(x, g.x - 0.1, z), high, rng.randf_range(5.8, 8.6), rng)
			continue
		var tall := rng.randf_range(5.5, 10.0)
		Flora.put(out.trees, Flora.of_garden(rng.randf()), Vector3(x, g.x - 0.1, z), tall, tall * 0.75, rng)
	if net:
		for shape in Flora.COUNT: out.trees[shape] = _off_decks(out.trees[shape], base, shape)
		var standing := PackedVector2Array()      # posts, benches and trees: no fence through them
		for i: int in things.inside(Rect2(base, Vector2.ONE * SIZE).grow(3.0)) if things else PackedInt32Array():
			standing.append(things.place(i))
		for spot: Array in places:
			if not spot.is_empty(): standing.append(spot[0])
		out.gardens = Gardens.build(net, base, found, homes, walls, pictures[1], standing, height, kind, func(p: Vector2) -> bool: return indoors.call(p) or on_deck.call(p) or _blocks_box(p, Vector2.RIGHT, Vector2.DOWN))
	var tall_grass := func(x: float, z: float) -> bool:
		return roundi((pictures[1] as Image).get_pixel(mini(int(x * 2.0), OsmLand.PX - 1), mini(int(z * 2.0), OsmLand.PX - 1)).r * 255.0) >> 3 == OsmLand.Stuff.MEADOW
	for i in 2600:
		var x := rng.randf() * SIZE
		var z := rng.randf() * SIZE
		var g: Vector2 = sample.call(x, z)
		if g.y < 3.5 or g.y > 3.6 + pow(rng.randf(), 2.0) * 24.0:
			continue
		var k: int = kind.call(x, z)
		if k == OsmLand.Kind.WOOD and i % 3 != 0:
			continue
		if k == OsmLand.Kind.FIELD and out.has("shore") and g.y > 4.4 and not on_deck.call(base + Vector2(x, z)):
			_bloom(out, pictures[0], base, Vector2(x, z), kind, height, rng)
			continue
		if k in [OsmLand.Kind.WATER, OsmLand.Kind.HARD, OsmLand.Kind.SAND, OsmLand.Kind.FIELD] or indoors.call(base + Vector2(x, z)) or on_deck.call(base + Vector2(x, z)):
			continue
		var high: bool = tall_grass.call(x, z)
		_put(out.flowers if i % (6 if high else 11) == 0 else out.tufts, Vector3(x, g.x, z), rng.randf_range(1.1, 2.1) if high else rng.randf_range(0.6, 1.4), rng.randf() * TAU)
	return out


## Flower heads in the fields that bloom, where a way passes.
func _bloom(out: Dictionary, look: Image, base: Vector2, p: Vector2, kind: Callable, height: Callable, rng: RandomNumberGenerator) -> void:
	var c := look.get_pixel(mini(int(p.x * 2.0), OsmLand.PX - 1), mini(int(p.y * 2.0), OsmLand.PX - 1))
	c = Color(c.r / c.a, c.g / c.a, c.b / c.a)
	var deep := func(q: Vector2) -> bool:      # nothing but field around: spares the search for streets
		return [Vector2.LEFT, Vector2.RIGHT, Vector2.UP, Vector2.DOWN].all(func(d: Vector2) -> bool:
			var to := (q + d * 1.2).clamp(Vector2.ZERO, Vector2.ONE * (SIZE - 0.1))
			return kind.call(to.x, to.y) == OsmLand.Kind.FIELD)
	for i in OsmLand.BLOOMS.size():
		var tone: Color = OsmLand.BLOOMS[i]
		if absf(c.r - tone.r) + absf(c.g - tone.g) + absf(c.b - tone.b) > 0.05:
			continue
		var what := "sunflower" if i == 2 else "bloom"
		for k in 3:
			var q := p + Vector2(rng.randf_range(-1.6, 1.6), rng.randf_range(-1.6, 1.6)) if k > 0 else p
			if Rect2(0, 0, SIZE, SIZE).has_point(q) and kind.call(q.x, q.y) == OsmLand.Kind.FIELD and (net == null or deep.call(q) or net.room(base + q) > 0.5):
				Shore._put(out.shore.items.get_or_add(what, PackedFloat32Array()), what, Vector3(q.x, height.call(q.x, q.y), q.y), rng.randf_range(0.4, 1.0) if i == 2 else rng.randf() * TAU, [0, 1, 0, 2][i])
		return


## Cuts back the crowns that grow into the lane of a bridge: narrower beside it, or lower below it; what then is no tree any more goes.
func _off_decks(buf: PackedFloat32Array, base: Vector2, shape: int) -> PackedFloat32Array:
	var decks := Array(net.inside(Rect2(base, Vector2.ONE * SIZE).grow(10.0))).filter(func(s: int) -> bool: return net.has_flag(s, Streets.BRIDGE) and net.kind[net.sway[s]] < 20)
	if decks.is_empty() or buf.is_empty():
		return buf
	var high: float = Flora.KINDS[shape].high       # of the model
	var broad: float = Flora.KINDS[shape].broad
	var out := PackedFloat32Array()
	for i in range(0, buf.size(), 16):
		var one := buf.slice(i, i + 16)
		var p := base + Vector2(one[3], one[11])
		var foot := one[7]
		var wide := Vector2(one[0], one[2]).length()
		var tall := one[5]
		var new_wide := wide
		var new_tall := tall
		for s: int in decks:
			var a := net.node(net.sa[s])
			var b := net.node(net.sb[s])
			var q := Geometry2D.get_closest_point_to_segment(p, Vector2(a.x, a.z), Vector2(b.x, b.z))
			var room := p.distance_to(q) - net.width[net.sway[s]] / 20.0 - 0.6
			if room > broad * new_wide:
				continue
			var deck := lerpf(a.y, b.y, Vector2(a.x, a.z).distance_to(q) / maxf(Vector2(a.x, a.z).distance_to(Vector2(b.x, b.z)), 0.01))
			if deck - 0.8 > foot + high * new_tall or deck + 3.5 < foot + 0.2 * high * new_tall:
				continue                       # below the deck, or its crown begins above the riders
			if room > broad * wide * 0.5: new_wide = minf(new_wide, room / broad)
			else: new_tall = minf(new_tall, (deck - 0.8 - foot) / high)
		if new_tall < 0.3:
			continue
		new_wide = minf(new_wide, maxf(new_tall * 1.5, 0.3)) if new_tall < tall else new_wide
		if new_wide != wide or new_tall != tall:
			for k: int in [0, 2, 8, 10]: one[k] *= new_wide / wide
			one[5] = new_tall
		out.append_array(one)
	return out


## Appends one MultiMesh transform (3 rows of 4).
func _put(buf: PackedFloat32Array, p: Vector3, s: float, turn: float) -> void:
	var c := cos(turn) * s
	var n := sin(turn) * s
	buf.append_array([c, 0.0, n, p.x, 0.0, s, 0.0, p.y, -n, 0.0, c, p.z])
