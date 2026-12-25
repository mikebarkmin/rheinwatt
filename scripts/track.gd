class_name Track extends RefCounted
## What the street map says about each 4 m sample of the line being ridden.
## Has the same fields as an OsmLand, so the road builder can use either.

var net: Streets
var first := 0
var last := -1
var seg := PackedInt32Array()      # segment below, -1: none
var back := PackedByteArray()      # 1 where it is ridden against the direction it was drawn in
var line := PackedFloat32Array()   # where the bicycle keeps, metres right of the middle
var half := PackedFloat32Array()   # half the width between the kerbs
var park_r := PackedFloat32Array() # parking strips and pavements to the right and left of the rider
var park_l := PackedFloat32Array()
var walk_r := PackedFloat32Array()
var walk_l := PackedFloat32Array()
var free_r := PackedFloat32Array() # room beside the kerb before a track begins
var free_l := PackedFloat32Array()
var surface := PackedByteArray()   # 0 asphalt, 1 loose, 2 stones
var posts := PackedByteArray()     # 1 on fast country roads
var single := PackedByteArray()    # 1 on one-way roads
var bridge := PackedByteArray()
var names := PackedStringArray()
var places := []                   # [district, town]
var crossings := []                # [sample, street name, goes left, goes right]


func _init(streets: Streets) -> void:
	net = streets


func cut(n: int) -> void:
	last = n - 1
	for list in [surface, posts, single, bridge, seg, back, line, half, park_r, park_l, walk_r, walk_l, free_r, free_l]:
		list.resize(n)
	names.resize(n)
	places.resize(n)
	crossings = crossings.filter(func(c): return c[0] < n)


func add(s: int, p: Vector2) -> void:
	last += 1
	seg.append(s)
	var way := net.sway[s] if s >= 0 else -1
	var flags := net.flags[way] if way >= 0 else 0
	surface.append(net.made[way] if way >= 0 else 0)
	posts.append(1 if flags & Streets.POSTS else 0)
	single.append(1 if flags & Streets.ONEWAY or way >= 0 and net.rank(way) < 45 else 0)   # narrow ways have no centre line either
	bridge.append(1 if flags & Streets.BRIDGE else 0)
	names.append(net.name_of(s))
	places.append(net.place(p) if last % 12 == 0 or places.is_empty() else places[-1])


## Works out the cross-section from sample `from` on, once the line is known.
func finish(from: int, pts: PackedVector2Array) -> void:
	var n := last + 1
	back.resize(n)
	free_r.resize(n)
	free_l.resize(n)
	var lists := [line, half, park_r, park_l, walk_r, walk_l]
	for list in lists:
		list.resize(n)
	var a := maxi(from - 6, 0)
	var raw := []
	var tight := {}                 # sample in a narrow corner -> [metres right of the middle where the wheels stay on the way, whether the line must come from the right]
	for k in range(maxi(a - 4, 0), n):
		var s := seg[k]
		free_r[k] = 99.0
		free_l[k] = 99.0
		if s < 0:
			raw.append([1.3, 3.0, 0.0, 0.0, 0.0, 0.0])
			back[k] = 0
			continue
		var w := net.sway[s]
		var turned := (pts[mini(k + 1, n - 1)] - pts[maxi(k - 1, 0)]).dot(net.flat(net.sb[s]) - net.flat(net.sa[s])) < 0.0
		back[k] = int(turned)
		var h := maxf(net.width[w] / 20.0, 0.75)
		var lane := (net.bike_l[w] if turned else net.bike_r[w]) / 10.0
		var x := h - lane + minf(lane, 2.1) * 0.5 if lane > 0.0 else maxf(h - 1.1, h * 0.35)
		if turned:
			raw.append([x, h, net.park_l[w] / 10.0, net.park_r[w] / 10.0, net.walk_l[w] / 10.0, net.walk_r[w] / 10.0])
		else:
			raw.append([x, h, net.park_r[w] / 10.0, net.park_l[w] / 10.0, net.walk_r[w] / 10.0, net.walk_l[w] / 10.0])
		_leave_rails(k, raw[-1], pts[k], (pts[mini(k + 1, n - 1)] - pts[maxi(k - 1, 0)]).normalized())
		if not net.has_flag(s, Streets.TUNNEL): _leave_walls(raw[-1], pts[k], (pts[mini(k + 1, n - 1)] - pts[maxi(k - 1, 0)]).normalized())
		if k > 0 and k < n - 1 and not net.has_flag(s, Streets.TUNNEL | Streets.BRIDGE) and absf((pts[k] - pts[k - 1]).angle_to(pts[k + 1] - pts[k])) > 0.14:
			var stay := _stay_on(raw[-1][0], pts[k], (pts[k + 1] - pts[k - 1]).normalized())
			if absf(stay - raw[-1][0]) > 0.05: tight[k] = [stay, stay < raw[-1][0]]
	var shift := maxi(a - 4, 0)
	var rides := raw.map(func(row: Array) -> float: return row[0])
	for k in raw.size():            # beside a wall the bicycle has moved over before it gets there
		for m in range(maxi(k - 3, 0), mini(k + 4, raw.size())): raw[k][0] = minf(raw[k][0], rides[m]) if rides[k] >= 0.0 else raw[k][0]
	for j in 6:                     # nothing changes at once: 16 m for the bicycle, 8 m for the kerbs
		var wide := 4 if j == 0 else 2
		var list: PackedFloat32Array = lists[j]
		for k in range(a, n):
			var sum := 0.0
			for m in range(-wide, wide + 1):
				sum += raw[clampi(k + m, shift, n - 1) - shift][j]
			list[k] = sum / (2 * wide + 1)
		if j == 0:                    # out to the middle before a narrow corner, and back again behind it
			for m: int in tight:
				for k in range(maxi(m - 5, a), mini(m + 5, n)):
					var give := 0.45 * (maxi(m - 2 - k, 0) + maxi(k - m, 0))
					list[k] = minf(list[k], tight[m][0] + give) if tight[m][1] else maxf(list[k], tight[m][0] - give)
		set(["line", "half", "park_r", "park_l", "walk_r", "walk_l"][j], list)


## Where the wheels stay on the ways when the bicycle would ride x metres right of the middle at p: x itself or as near to it as there is room.
func _stay_on(x: float, p: Vector2, along: Vector2) -> float:
	var ways := []
	for s in net.inside(Rect2(p, Vector2.ZERO).grow(5.0)):
		var w := net.sway[s]
		if net.kind[w] < 20: ways.append([net.flat(net.sa[s]), net.flat(net.sb[s]), net.width[w] / 20.0, net.park_l[w] / 10.0, net.park_r[w] / 10.0])
	var side := Vector2(-along.y, along.x)
	var best := x
	var least := INF
	for i in 21:
		var at := x + 0.2 * ((i + 1) / 2) * (-1.0 if i % 2 == 1 else 1.0)
		var q := p + side * at
		var off := 9.0
		for w: Array in ways:
			off = minf(off, Geometry2D.get_closest_point_to_segment(q, w[0], w[1]).distance_to(q) - w[2] - (w[3] if (w[1] - w[0]).cross(q - w[0]) < 0.0 else w[4]))
		if off < least - 0.02:
			least = off
			best = at
		if off < -0.35: break
	return best


var _rails := {}                   # cells of 32 m -> tracks in and around them

## Parking strips and pavements end before a tram or railway track beside the road.
func _leave_rails(k: int, row: Array, p: Vector2, along: Vector2) -> void:
	var cell := Vector2i((p / 32.0).floor())
	if not _rails.has(cell):
		_rails[cell] = Array(net.inside(Rect2(Vector2(cell) * 32.0, Vector2.ONE * 32.0).grow(14.0))).filter(func(s: int) -> bool:
			return net.kind[net.sway[s]] > 19 and not net.has_flag(s, Streets.TUNNEL | Streets.BRIDGE))
	for s: int in _rails[cell]:
		var to := Geometry2D.get_closest_point_to_segment(p, net.flat(net.sa[s]), net.flat(net.sb[s])) - p
		var side := along.cross(to)       # right is positive
		if absf(to.dot(along)) > 3.0 or absf(side) < row[1] + 0.3:
			continue
		var left := int(side < 0.0)
		var room := maxf(absf(side) - 1.6 - row[1], 0.0)
		if left:
			free_l[k] = minf(free_l[k], room)
		else:
			free_r[k] = minf(free_r[k], room)
		row[2 + left] = minf(row[2 + left], room)
		row[4 + left] = minf(row[4 + left], room - row[2 + left])


var _walls := {}                   # cells of 32 m -> outlines of the houses in and around them

## Where a house stands close to the way, the bicycle keeps off its wall, and between two walls in the middle.
func _leave_walls(row: Array, p: Vector2, along: Vector2) -> void:
	var cell := Vector2i((p / 32.0).floor())
	if not _walls.has(cell):
		var town: City = Streets.terrain()
		_walls[cell] = ChunkBuilder.outlines(town, Rect2(Vector2(cell) * 32.0, Vector2.ONE * 32.0).grow(4.0)) if town else []
	var right := along.orthogonal() * -1.0
	var room := [4.0, 4.0]             # to the right and to the left
	var box := Rect2(p, Vector2.ZERO).grow(4.0)
	for wall: Array in _walls[cell]:
		if not (wall[0] as Rect2).intersects(box): continue
		var ring: PackedVector2Array = wall[1]
		if Geometry2D.is_point_in_polygon(p, ring): continue       # a gateway
		for i in ring.size():
			var u := Vector2((ring[i - 1] - p).dot(along), (ring[i - 1] - p).dot(right))
			var v := Vector2((ring[i] - p).dot(along), (ring[i] - p).dot(right))
			if maxf(u.x, v.x) < -2.5 or minf(u.x, v.x) > 2.5: continue
			if absf(u.x - v.x) > 0.01:
				var c := u.lerp(v, clampf((-2.5 - u.x) / (v.x - u.x), 0.0, 1.0))
				v = u.lerp(v, clampf((2.5 - u.x) / (v.x - u.x), 0.0, 1.0))
				u = c
			if maxf(u.y, v.y) > 0.0 and minf(u.y, v.y) >= 0.0: room[0] = minf(room[0], minf(u.y, v.y))
			elif minf(u.y, v.y) < 0.0 and maxf(u.y, v.y) <= 0.0: room[1] = minf(room[1], -maxf(u.y, v.y))
	if row[0] > room[0] - 0.7: row[0] = maxf(room[0] - 0.7, minf((room[0] - room[1]) / 2.0, 0.0))


## Value of one of the lists at distance d.
func at(list: PackedFloat32Array, d: float) -> float:
	var f := clampf(d / Route.STEP, 0.0, list.size() - 1.001)
	return lerpf(list[int(f)], list[int(f) + 1], f - int(f))


## Lane markings below sample i as seen by the rider: [lanes along, lanes against, cycle lane right, left, centre line, kind of way], widths in metres.
func marks(i: int) -> Array:
	if seg[i] < 0:
		return [0, 0, 0.0, 0.0, 0, 5]
	var w := net.sway[seg[i]]
	if back[i]:
		return [net.against[w], net.lanes[w], net.bike_l[w] / 10.0, net.bike_r[w] / 10.0, (net.centre[w] & 1) + (net.centre[w] & 2) * 2 + (net.centre[w] & 4) / 2, net.kind[w]]
	return [net.lanes[w], net.against[w], net.bike_r[w] / 10.0, net.bike_l[w] / 10.0, net.centre[w], net.kind[w]]


## Notes the named streets that leave node n while travelling along dir.
func cross(sample: int, n: int, dir: Vector2) -> void:
	var here := net.flat(n)
	var sides := {}
	var own := [names[clampi(sample - 6, 0, last)], names[clampi(sample + 6, 0, last)]]
	for s in net.inside(Rect2(here, Vector2.ZERO).grow(1.0)):
		var other := net.sb[s] if net.sa[s] == n else net.sa[s] if net.sb[s] == n else -1
		var name := net.name_of(s)
		if other < 0 or name == "" or name in own:
			continue
		var turn := dir.cross((net.flat(other) - here).normalized())
		if absf(turn) > 0.35:
			sides.get_or_add(name, [false, false])[int(turn > 0.0)] = true
	for name in sides:
		for c in crossings:            # the second carriageway of the same street
			if c[1] == name and sample - c[0] < 12:
				c[2] = c[2] or sides[name][0]
				c[3] = c[3] or sides[name][1]
				sides[name] = null
				break
		if sides[name] != null:
			crossings.append([sample, name, sides[name][0], sides[name][1]])
