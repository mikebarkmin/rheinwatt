class_name Trams extends RefCounted
## Tracks, overhead wires and masts of one square of land. Runs on worker threads.
## Where the masts stand is worked out by tools/tram_masts.py.

const GAUGE := 0.7175              # half of 1435 mm
const WIRE := 5.5                  # contact wire above the rails
const TOP := 0.24                 # rails on sleepers below the height in the map, level with the paving of a crossing
const BED := 0.40                 # and the gravel below them
const STEEL := Color("8d93a6")
const GROOVE := Color("565a72")
const POLE := Color("6f7f7c")


static func is_live(net: Streets, s: int) -> bool:      # trams and light rail in the open; main lines have rails only
	var k := net.kind[net.sway[s]]
	return k == 21 or k == 22


## height: ground at x, z inside the square; walls: see Things.roadside. Returns {solid = arrays, wires = arrays}, either may be empty.
static func build(net: Streets, base: Vector2, size: float, height: Callable, paving: Paving, walls := []) -> Dictionary:
	var solid := [PackedVector3Array(), PackedVector3Array(), PackedColorArray()]
	var wires := [PackedVector3Array(), PackedVector3Array(), PackedVector2Array()]
	var box := Rect2(base, Vector2.ONE * size)
	var o := Vector3(base.x, 0, base.y)
	var streets := []
	var tracks := []
	for s in net.inside(box):
		var k := net.kind[net.sway[s]]
		if k > 19 and not net.has_flag(s, Streets.TUNNEL):
			tracks.append(s)
		elif k < 15:
			streets.append(s)
	SkyTrain.add(solid, net, box, o, height)
	if tracks.is_empty() and net.masts_in(box).is_empty() and solid[0].is_empty():
		return {solid = [], wires = []}
	for s: int in tracks:
		var a := net.node(net.sa[s])
		var b := net.node(net.sb[s])
		var bridge := net.has_flag(s, Streets.BRIDGE)
		var mid := (a + b) / 2.0
		if is_live(net, s) and box.has_point(Vector2(mid.x, mid.z)):
			wire(wires, a - o + Vector3.UP * WIRE, b - o + Vector3.UP * WIRE, 0.03)
			if net.kind[net.sway[s]] == 21:
				wire(wires, a - o + Vector3.UP * (WIRE + 1.0), b - o + Vector3.UP * (WIRE + 1.0), 0.03)
		var long := Vector2(b.x - a.x, b.z - a.z).length()
		if long < 0.05:
			continue
		var t := Vector3(b.x - a.x, 0, b.z - a.z) / long
		var n := Vector3(-t.z, 0, t.x)
		var parts := ceili(long / 3.0)
		var around := paving.beside(Vector2(a.x, a.z), Vector2(b.x, b.z))
		var tops := func(p: Vector3) -> Array: return _rail_top(net, p, bridge, streets + tracks if bridge else streets, paving, around)
		var last: Array = tops.call(a)
		for i in parts:
			var p := a.lerp(b, i / float(parts))
			var q := a.lerp(b, (i + 1.0) / parts)
			var m := (p + q) / 2.0
			var steps := [[p, last]]
			last = tops.call(q)
			if not box.has_point(Vector2(m.x, m.z)):
				continue
			_halve(steps, tops, p, q, last, 0)
			steps.append([q, last])
			var from: Array = steps[0]
			for k in range(1, steps.size()):          # one piece for as long as the rails lie on the same thing
				if k + 1 < steps.size() and steps[k + 1][1][1] == from[1][1]:
					continue
				if steps[k][1][1] != from[1][1]:
					from = steps[k]
					continue
				var u: Vector3 = from[0] - o
				var v: Vector3 = steps[k][0] - o
				u.y = from[1][0]
				v.y = steps[k][1][0]
				_rails(solid, u, v, from[1][1] >= 0, t, n, bridge or in_grass(net, s, streets, Vector2(m.x, m.z)))
				if k + 1 < steps.size():
					from = steps[k + 1]
	for r: int in net.masts_in(box):
		var i := r * 8
		var f := net.masts
		var at := Vector3(f[i], f[i + 7], f[i + 1]) - o
		var n := Vector3(-f[i + 3], 0, f[i + 2])
		var up := Vector3.UP
		if f[i + 4] < 0.5:
			if Things.inside_house(Vector2(f[i], f[i + 1]), walls) >= 0:
				continue
			pole(solid, at, 7.0)
			for x: float in [f[i + 5], f[i + 6]]:
				if absf(x) < 0.5:
					continue
				var tip := at + n * x
				beam(solid, at + up * 6.45, tip + n * signf(x) * 0.3 + up * 6.45, 0.05, POLE)
				beam(solid, at + up * 6.95, at + n * x * 0.6 + up * 6.45, 0.025, POLE)
				beam(solid, tip + up * 6.45, tip + up * WIRE, 0.03, Color("d9d3c4"))
		elif f[i + 4] > 1.5:           # a street lamp on a wire
			wire(wires, at + n * f[i + 5] + up * 8.6, at + up * 8.2, 0.03)
			wire(wires, at + up * 8.2, at + n * f[i + 6] + up * 8.6, 0.03)
			beam(solid, at - n * 0.45 + up * 8.05, at + n * 0.45 + up * 8.05, 0.10, Color("8d93a0"))
			beam(solid, at - n * 0.38 + up * 7.93, at + n * 0.38 + up * 7.93, 0.07, Color("fff4cf"))
		else:
			var l := at + n * f[i + 5]
			var w := at + n * f[i + 6]
			for end: Vector3 in [l, w]:      # where a house stands, the wire hangs on its wall
				if Things.inside_house(Vector2(end.x, end.z) + base, walls) < 0:
					pole(solid, end, 7.3)
			var pts := [l + up * 7.0, l.lerp(w, 0.3) + up * (WIRE + 0.12), l.lerp(w, 0.7) + up * (WIRE + 0.12), w + up * 7.0]
			for j in 3:
				wire(wires, pts[j], pts[j + 1], 0.025)
	var out := {solid = [], wires = []}
	if not solid[0].is_empty():
		out.solid = arrays(solid)
		out.solid[Mesh.ARRAY_COLOR] = solid[2]
	if not wires[0].is_empty():
		out.wires = arrays(wires)
		out.wires[Mesh.ARRAY_TEX_UV] = wires[2]
	return out


## Adds the points between p and q (whose rail top is known) where the rails go over from one thing to the next.
static func _halve(steps: Array, tops: Callable, p: Vector3, q: Vector3, at_q: Array, deep: int) -> void:
	var m := (p + q) / 2.0
	var here: Array = tops.call(m)
	var at_p: Array = steps[-1][1]
	if here[1] != at_p[1] and deep < 6:
		_halve(steps, tops, p, m, here, deep + 1)
	steps.append([m, here])
	if here[1] != at_q[1] and deep < 6:
		_halve(steps, tops, m, q, at_q, deep + 1)


## Rails at a point of a track: [height, what they lie flush in (see Paving.level), or -1 on sleepers].
static func _rail_top(net: Streets, p: Vector3, bridge: bool, streets: Array, paving: Paving, around: Array) -> Array:
	var here := Vector2(p.x, p.z)
	if bridge:                         # the deck, whatever runs below it
		var top := p.y                 # never below the asphalt of any street that shares the deck, nor below the other track
		var shared := false
		for s: int in streets:
			var a := net.node(net.sa[s])
			var b := net.node(net.sb[s])
			if not net.has_flag(s, Streets.BRIDGE) or absf(a.y - p.y) > 2.0:
				continue
			var flat := Vector2(a.x, a.z)
			var on := Geometry2D.get_closest_point_to_segment(here, flat, Vector2(b.x, b.z))
			if on.distance_to(here) > net.width[net.sway[s]] / 20.0 + 0.9:       # half a track wide
				continue
			shared = shared or net.kind[net.sway[s]] < 15
			top = maxf(top, net.height_on(s, flat.distance_to(on) / maxf(flat.distance_to(Vector2(b.x, b.z)), 0.01)) - (0.14 if net.is_road(s) and net.sride[s] == 0 else 0.0))
		if not shared:
			return [p.y + 0.19, -1]
		return [top + 0.022, 0]
	var on: Array = paving.level(here, around)
	return [on[0] + 0.022, on[1]] if on[1] >= 0 else [p.y - TOP, -1]


static func _rails(solid: Array, p: Vector3, q: Vector3, sunk: bool, t: Vector3, n: Vector3, plain: bool) -> void:
	for side: float in [-GAUGE, GAUGE]:
		var e := n * side
		if sunk:                       # the groove
			var low := Vector3.DOWN * 0.012
			quad(solid, p + e + low - n * 0.10, q + e + low - n * 0.10, q + e + low + n * 0.10, p + e + low + n * 0.10, Vector3.UP, GROOVE)
			quad(solid, p + e - n * 0.04, q + e - n * 0.04, q + e + n * 0.04, p + e + n * 0.04, Vector3.UP, STEEL)
		else:
			slab(solid, p + e - t * 0.03, q + e + t * 0.03, n * 0.045, 0.30, STEEL)      # deep enough for uneven ground
	var long := p.distance_to(q)
	if sunk or plain or long < 0.4:
		return
	var many := maxi(1, roundi(long / 0.75))
	for j in many:
		var c := p.lerp(q, (j + 0.5) / many) + Vector3.DOWN * 0.15
		quad(solid, c - n * 1.25 - t * 0.12, c + n * 1.25 - t * 0.12, c + n * 1.25 + t * 0.12, c - n * 1.25 + t * 0.12, Vector3.UP, Color("6e6670"))


static func arrays(from: Array) -> Array:
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = from[0]
	a[Mesh.ARRAY_NORMAL] = from[1]
	return a


## Trams that run beside a street have grass between the rails, elsewhere gravel. A guess: the map rarely says.
static func in_grass(net: Streets, s: int, streets: Array, p: Vector2) -> bool:
	if not is_live(net, s):
		return false
	var t := (net.flat(net.sb[s]) - net.flat(net.sa[s])).normalized()
	for r: int in streets:
		var a := net.flat(net.sa[r])
		var b := net.flat(net.sb[r])
		if net.kind[net.sway[r]] < 8 and absf((b - a).normalized().dot(t)) > 0.94 and Geometry2D.get_closest_point_to_segment(p, a, b).distance_to(p) < 13.0:
			return true
	return false


## Whether a track at p lies in the roadway of a street.
static func in_street(net: Streets, streets: Array, p: Vector2) -> bool:
	for s: int in streets:
		var c := Geometry2D.get_closest_point_to_segment(p, net.flat(net.sa[s]), net.flat(net.sb[s]))
		if c.distance_to(p) < net.width[net.sway[s]] / 20.0 + 0.4:
			return true
	return false


static func wire(to: Array, a: Vector3, b: Vector3, thick: float) -> void:
	var t := (b - a).normalized()
	to[0].append_array([a, a, b, a, b, b])
	to[1].append_array([t, t, t, t, t, t])
	to[2].append_array([Vector2(-1, thick), Vector2(1, thick), Vector2(1, thick), Vector2(-1, thick), Vector2(1, thick), Vector2(-1, thick)])


static func quad(to: Array, a: Vector3, b: Vector3, c: Vector3, d: Vector3, up: Vector3, tone: Color) -> void:
	if (b - a).cross(c - a).dot(up) > 0.0:      # clockwise is the front
		var x := b
		b = d
		d = x
	to[0].append_array([a, b, c, a, c, d])
	to[1].append_array([up, up, up, up, up, up])
	to[2].append_array([tone, tone, tone, tone, tone, tone])


## A rail: top and both sides.
static func slab(to: Array, p: Vector3, q: Vector3, half: Vector3, deep: float, tone: Color) -> void:
	var down := Vector3.DOWN * deep
	quad(to, p - half, q - half, q + half, p + half, Vector3.UP, tone)
	quad(to, p + half, q + half, q + half + down, p + half + down, half.normalized(), tone.darkened(0.35))
	quad(to, p - half, q - half, q - half + down, p - half + down, -half.normalized(), tone.darkened(0.35))


static func beam(to: Array, a: Vector3, b: Vector3, r: float, tone: Color) -> void:
	var t := (b - a).normalized()
	var u := t.cross(Vector3.UP if absf(t.y) < 0.9 else Vector3.RIGHT).normalized()
	var v := t.cross(u)
	for i in 4:
		var e: Vector3 = [u, v, -u, -v][i]
		var f: Vector3 = [v, -u, -v, u][i]
		quad(to, a + (e + f) * r, b + (e + f) * r, b + (e - f) * r, a + (e - f) * r, e, tone)


static func pole(to: Array, at: Vector3, tall: float) -> void:
	for i in 6:
		var d0 := Vector3(cos(i * TAU / 6), 0, sin(i * TAU / 6))
		var d1 := Vector3(cos((i + 1) * TAU / 6), 0, sin((i + 1) * TAU / 6))
		var low := at + Vector3.DOWN * 0.9
		var top := at + Vector3.UP * tall
		quad(to, low + d0 * 0.15, low + d1 * 0.15, top + d1 * 0.09, top + d0 * 0.09, (d0 + d1).normalized(), POLE)
