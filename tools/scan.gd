extends SceneTree
## Looks for faults on the whole city map by calculation: godot --headless --path . -s tools/scan.gd -- OUT.jsonl PART PARTS
## PART 0 ..< PARTS shares the work between processes; the network itself is checked by part 0.
## tools/scan.sh runs all parts and puts the result into the findings list.

var net: Streets
var city: City
var things: Things
var plane := CityMap.new()
var out: FileAccess
var counts := {}
var exits := []                    # node -> [[neighbour, segment], ...] both ways, also in one-way streets


func _init() -> void:
	var a := OS.get_cmdline_user_args()
	net = Streets.shared()
	city = Streets.terrain()
	things = Things.shared()
	out = FileAccess.open(a[0], FileAccess.WRITE)
	var part := a[1].to_int()
	var parts := a[2].to_int()
	var t0 := Time.get_ticks_msec()
	if part == 0:
		_network()
	var route := Roam.new(net, net.find("Luegallee"), "")
	var lo := (Streets.LAND.position / ChunkBuilder.SIZE).floor()
	var hi := (Streets.LAND.end / ChunkBuilder.SIZE).floor()
	if a.size() > 3:                  # only around "lat,lon,metres"
		var w := a[3].split(",")
		var mid := Streets.project(w[0].to_float(), w[1].to_float())
		lo = ((mid - Vector2.ONE * w[2].to_float()) / ChunkBuilder.SIZE).floor()
		hi = ((mid + Vector2.ONE * w[2].to_float()) / ChunkBuilder.SIZE).floor()
	var held := {}
	var done := 0
	# strips of 8 rows, so that the map squares stay in memory
	for band in range(int(lo.y) >> 3, (int(hi.y) >> 3) + 1):
		if posmod(band, parts) != part:
			continue
		for x in range(int(lo.x), int(hi.x) + 1):
			for z in range(maxi(band * 8, int(lo.y)), mini(band * 8 + 7, int(hi.y)) + 1):
				var key := Vector2i(x, z)
				var box := Rect2(Vector2(key) * ChunkBuilder.SIZE, Vector2.ONE * ChunkBuilder.SIZE)
				var segs := Array(net.inside(box)).filter(func(s: int) -> bool: return net.sride[s] == 1 and not net.has_flag(s, Streets.TUNNEL))
				if segs.is_empty():
					continue
				var lands: Array[OsmLand] = []
				for t: Vector2i in plane._around(box.get_center(), 110.0):
					if not held.has(t):
						if held.size() > 14:
							held.clear()
						held[t] = plane._read(t)
					if held[t]:
						lands.append(held[t])
				_piece(key, box, segs, ChunkBuilder.new(route, true, lands).build(key))
				done += 1
				if done % 500 == 0:
					print("part %d: %d pieces, %d s" % [part, done, (Time.get_ticks_msec() - t0) / 1000])
	out.close()
	print("part %d DONE: %d pieces in %d s  %s" % [part, done, (Time.get_ticks_msec() - t0) / 1000, counts])
	quit()


## s: the street to look along, at: city metres
func _note(type: String, severity: int, at: Vector2, y: float, s: int, text: String) -> void:
	counts[type] = counts.get(type, 0) + 1
	var a := net.flat(net.sa[s])
	var b := net.flat(net.sb[s])
	var dir := (b - a).normalized()
	var from := Geometry2D.get_closest_point_to_segment(at, a, b) - dir * 13.0
	var look := at - from
	var m := Landmarks.to_map(from)
	var p := Landmarks.to_map(at)
	out.store_line(JSON.stringify({type = type, severity = severity, lat = snappedf(p.x, 1e-6), lon = snappedf(p.y, 1e-6),
		view = "%.6f, %.6f, %.1f, %.0f, -10" % [m.x, m.y, y + 3.2, fposmod(rad_to_deg(atan2(look.x, -look.y)), 360.0)],
		street = net.name_of(s), kind = net.kinds[net.kind[net.sway[s]]], district = ", ".join(net.place(at).filter(func(t: String) -> bool: return t != "")), text = text}))


## Whether two streets that cross have their junction right beside that place.
func _meet_near(s: int, t: int, x: Vector2) -> bool:
	for n: int in [net.sa[s], net.sb[s], net.sa[t], net.sb[t]]:
		if net.flat(n).distance_to(x) < 2.0 and net.first[n + 1] - net.first[n] > 2:
			return true
	return false


## Two streets that share asphalt without crossing must lie level, or one of them ends in a step.
func _step(s: int, t: int, box: Rect2) -> void:
	var a := net.flat(net.sa[s])
	var b := net.flat(net.sb[s])
	var c := net.flat(net.sa[t])
	var d := net.flat(net.sb[t])
	var close := Geometry2D.get_closest_points_between_segments(a, b, c, d)
	var share := (net.width[net.sway[s]] + net.width[net.sway[t]]) / 20.0 - close[0].distance_to(close[1])
	if absf((close[1] - close[0]).dot((b - a).normalized())) > 0.8:
		return                         # one behind the other
	if share < 0.6 or not box.has_point(close[0]) or absf((b - a).normalized().dot((d - c).normalized())) < 0.8 or Geometry2D.segment_intersects_segment(a, b, c, d) != null:
		return
	var apart := absf(_on(s, close[0])[1] - _on(t, close[1])[1])
	if apart > 0.3 and apart < 2.2:
		_note("step", 2, close[0], _on(s, close[0])[1], s, "shares %.1f m of its width with “%s” (%s), which lies %.1f m higher or lower" % [share, net.name_of(t), net.kinds[net.kind[net.sway[t]]], apart])


func _on(s: int, p: Vector2) -> Array:      # [metres from the middle, height there]
	var a := net.node(net.sa[s])
	var b := net.node(net.sb[s])
	var ab := Vector2(b.x - a.x, b.z - a.z)
	var t := clampf((p - Vector2(a.x, a.z)).dot(ab) / maxf(ab.length_squared(), 0.01), 0.0, 1.0)
	return [p.distance_to(Vector2(a.x, a.z) + ab * t), lerpf(a.y, b.y, t)]


func _piece(key: Vector2i, box: Rect2, segs: Array, c: Dictionary) -> void:
	var base := box.position
	var ground := func(p: Vector2) -> float:
		var q := (p - base) / ChunkBuilder.Q
		var i := clampi(int(q.x), 0, ChunkBuilder.N - 1)
		var j := clampi(int(q.y), 0, ChunkBuilder.N - 1)
		var u := q.x - i
		var v := q.y - j
		var k := j * (ChunkBuilder.N + 1) + i
		var h: PackedVector3Array = c.verts
		var h00 := h[k].y
		var h10 := h[k + 1].y
		var h01 := h[k + ChunkBuilder.N + 1].y
		var h11 := h[k + ChunkBuilder.N + 2].y
		return h00 + u * (h10 - h00) + v * (h11 - h10) if u > v else h00 + v * (h01 - h00) + u * (h11 - h01)
	# --- the land over the road; bridge parts standing in the lane
	var cells := {}
	var deck: PackedVector3Array = c.decks.v if c.has("decks") else PackedVector3Array()
	for m in range(0, deck.size(), 3):
		var tri := Rect2(deck[m].x, deck[m].z, 0, 0).expand(Vector2(deck[m + 1].x, deck[m + 1].z)).expand(Vector2(deck[m + 2].x, deck[m + 2].z))
		for cx in range(int(tri.position.x) >> 3, (int(tri.end.x) >> 3) + 1):
			for cz in range(int(tri.position.y) >> 3, (int(tri.end.y) >> 3) + 1):
				cells.get_or_add(Vector2i(cx, cz), []).append(m)
	for s: int in segs:
		var way := net.sway[s]
		var a := net.node(net.sa[s])
		var b := net.node(net.sb[s])
		var flat := Vector2(b.x - a.x, b.z - a.z)
		var side := flat.normalized().orthogonal()
		var half := net.width[way] / 20.0
		var over := net.has_flag(s, Streets.BRIDGE)
		var buried := 0.0
		var where := Vector2.ZERO
		var blocked := false
		var n := maxi(1, ceili(flat.length() / 3.0))
		for i in n:
			var mid := a.lerp(b, (i + 0.5) / n)
			var p := Vector2(mid.x, mid.z)
			if not box.has_point(p):
				continue
			if not over:
				for lane: float in [-half + 0.1, 0.0, half - 0.1]:
					var q := p + side * lane
					if box.has_point(q) and ground.call(q) - mid.y > buried:
						buried = ground.call(q) - mid.y
						where = q
			if not blocked and not cells.is_empty():
				var l := mid - Vector3(base.x, 0, base.y)
				var reach := maxf(minf(half, 3.5) - 0.5, 0.35)
				var e := Vector3(side.x, 0, side.y) * reach
				for m: int in cells.get(Vector2i(int(l.x) >> 3, int(l.z) >> 3), []):
					for up: float in [0.8, 1.7]:
						if Geometry3D.segment_intersects_triangle(l - e + Vector3.UP * up, l + e + Vector3.UP * up, deck[m], deck[m + 1], deck[m + 2]) != null:
							blocked = true
					if blocked:
						_note("bridge_in_lane", 3, p, mid.y, s, "part of a bridge stands in the lane")
						break
		if buried > 0.03:
			_note("ground_over_road", 3 if buried > 0.3 else 2, where, a.y, s, "land %.2f m above the road" % buried)
	# --- houses
	var marks: Array = Streets.landmarks()[0]
	var homes := city.houses(box).filter(func(h: Dictionary) -> bool: return not City.is_pylon(h) and h.code not in ChunkBuilder.WALLS and ChunkBuilder.make_way(net, h))
	var boxes := homes.map(func(h: Dictionary) -> Rect2:
		var r := Rect2(h.ring[0], Vector2.ZERO)
		for p: Vector2 in h.ring:
			r = r.expand(p)
		return r)
	for i in homes.size():
		var h: Dictionary = homes[i]
		var mid: Vector2 = boxes[i].get_center()
		if marks.any(func(l: Array) -> bool: return l[0].intersects(boxes[i])):
			for l: Array in marks:
				if not l[0].intersects(boxes[i]):
					continue
				if ChunkBuilder.in_a_sight(h, marks):
					break
				var centre := mid
				var shared := _size(Geometry2D.intersect_polygons(h.ring, l[1]))
				if shared > 6.0:
					var s0 := _nearest(segs, centre)
					_note("house_in_landmark", 2, centre, _on(s0, centre)[1], s0, "a house (%d) overlaps a modelled sight by %.0f m²" % [h.code, shared])
		for s: int in net.inside(boxes[i].grow(4.0)):
			if net.sride[s] == 0 or net.has_flag(s, Streets.TUNNEL) or h.code in Houses.CANOPIES:
				continue
			var a := net.flat(net.sa[s])
			var b := net.flat(net.sb[s])
			var half := net.width[net.sway[s]] / 20.0
			var side := (b - a).normalized().orthogonal()
			var y: float = _on(s, mid)[1]
			if h.base > y + 2.3 or h.base + h.tall < y + 0.5:
				continue
			var worst := 0.0
			var at := Vector2.ZERO
			for lane: float in [0.0, half * 0.75, -half * 0.75]:
				for line: PackedVector2Array in Geometry2D.intersect_polyline_with_polygon(PackedVector2Array([a + side * lane, b + side * lane]), h.ring):
					var long := line[0].distance_to(line[-1])
					if lane == 0.0 or h.get("lanes", []).any(func(l: Array) -> bool: return l[0] == a and l[1] == b):
						continue                 # Houses opens a gate there
					if long > worst:
						worst = long
						at = (line[0] + line[-1]) / 2.0
			if worst > 0.7:
				_note("house_in_road", 3 if net.kind[net.sway[s]] < 14 else 2, at, y, s, "a house (%d, %.1f m tall) covers %.1f m of the lane" % [h.code, h.tall, worst])
		for k in range(i + 1, homes.size()):
			var g: Dictionary = homes[k]
			if not boxes[i].intersects(boxes[k]) or minf(h.base + h.tall, g.base + g.tall) - maxf(h.base, g.base) < 1.0:
				continue
			var shared := _size(Geometry2D.intersect_polygons(h.ring, g.ring))
			var least := minf(absf(ChunkBuilder.size_of(h.ring)), absf(ChunkBuilder.size_of(g.ring)))
			# houses in the survey often reach into each other; only two roofs at one height flicker
			if shared > 5.0 and shared > least * 0.2 and absf(h.base + h.tall - g.base - g.tall) < 0.12 and h.code not in Houses.CANOPIES and g.code not in Houses.CANOPIES:
				var s1 := _nearest(segs, mid)
				if _on(s1, mid)[0] < 45.0:
					_note("houses_overlap", 1, mid, _on(s1, mid)[1], s1, "two houses (%d, %d) share %.0f m², %.0f%% of the smaller one" % [h.code, g.code, shared, shared / least * 100])
	var walls := ChunkBuilder.outlines(city, box)
	# --- trees and street furniture in the lane or inside houses
	for kind: PackedFloat32Array in c.trees:
		for o in range(0, kind.size(), 16):
			_thing("tree", base + Vector2(kind[o + 3], kind[o + 11]), 0.25, segs, homes, boxes, marks)
	for i in things.inside(box):
		var p := things.roadside(net, i, Callable(), walls)
		if p.is_finite():
			_thing(str(Furniture.KINDS[things.kinds[i]]), p, 0.15, segs, homes, boxes, marks)
	for m: int in net.masts_in(box):
		var i := m * 8                 # kind 1: only a wire, its poles stand to the right and left; kind 2: a lamp on a wire
		var right := Vector2(-net.masts[i + 3], net.masts[i + 2])
		for off: float in [0.0] if net.masts[i + 4] < 0.5 else [net.masts[i + 5], net.masts[i + 6]] if net.masts[i + 4] < 1.5 else []:
			var foot := Vector2(net.masts[i], net.masts[i + 1]) + right * off
			if Things.inside_house(foot, walls) < 0:      # Trams leaves the others out
				_thing("tram mast", foot, 0.1, segs, homes, boxes, marks)
	# --- bridges too low over what is not ridden: motorways, railways; and footbridges too low over the lane
	for t: int in net.inside(box):
		if net.sride[t] == 1 or net.has_flag(t, Streets.TUNNEL) or net.kinds[net.kind[net.sway[t]]] == "subway":
			continue
		for s: int in segs:
			if net.has_flag(s, Streets.BRIDGE) == net.has_flag(t, Streets.BRIDGE) or net.sa[s] in [net.sa[t], net.sb[t]] or net.sb[s] in [net.sa[t], net.sb[t]]:
				continue
			var x: Variant = Geometry2D.segment_intersects_segment(net.flat(net.sa[s]), net.flat(net.sb[s]), net.flat(net.sa[t]), net.flat(net.sb[t]))
			if x == null or not box.has_point(x):
				continue
			var over := s if net.has_flag(s, Streets.BRIDGE) else t
			var gap: float = _on(over, x)[1] - _on(t if over == s else s, x)[1]
			# 0.3: streets at one level that a bridge begins beside
			if absf(gap) > 0.3 and absf(gap) < (3.0 if net.kind[net.sway[t if over == s else s]] >= 13 else 3.5):
				_note("bridge_too_low", 3, x, _on(s, x)[1], s, "only %.1f m between a bridge and the %s below" % [gap, net.kinds[net.kind[net.sway[t if over == s else s]]]])
	# --- streets that cross without a junction, and bridges too low to pass below
	for i in segs.size():
		for k in range(i + 1, segs.size()):
			var s: int = segs[i]
			var t: int = segs[k]
			if net.sa[s] in [net.sa[t], net.sb[t]] or net.sb[s] in [net.sa[t], net.sb[t]]:
				continue
			_step(s, t, box)
			var x: Variant = Geometry2D.segment_intersects_segment(net.flat(net.sa[s]), net.flat(net.sb[s]), net.flat(net.sa[t]), net.flat(net.sb[t]))
			if x == null or not box.has_point(x) or absf((net.flat(net.sb[s]) - net.flat(net.sa[s])).normalized().cross((net.flat(net.sb[t]) - net.flat(net.sa[t])).normalized())) < 0.01:
				continue               # nothing, or two pieces of one straight street
			var apart: float = absf(_on(s, x)[1] - _on(t, x)[1])
			var bridge := net.has_flag(s, Streets.BRIDGE) or net.has_flag(t, Streets.BRIDGE)
			if bridge and apart < 2.6:
				_note("bridge_too_low", 3, x, minf(_on(s, x)[1], _on(t, x)[1]), s if not net.has_flag(s, Streets.BRIDGE) else t, "only %.1f m between a bridge and the street below" % apart)
			elif not bridge and apart < 2.6 and not _meet_near(s, t, x):
				_note("no_junction", 2, x, _on(s, x)[1], s, "crosses “%s” (%s) without a junction, %.1f m apart in height" % [net.name_of(t), net.kinds[net.kind[net.sway[t]]], apart])


func _thing(what: String, p: Vector2, r: float, segs: Array, homes: Array, boxes: Array, marks: Array) -> void:
	for s: int in segs:
		if net.has_flag(s, Streets.BRIDGE):
			continue
		var d: float = _on(s, p)[0]
		if d < net.width[net.sway[s]] / 20.0 - r * 0.5:
			_note("thing_in_road", 3, p, _on(s, p)[1], s, "%s stands in the lane, %.1f m from its middle" % [what, d])
			return
	for i in homes.size():
		if homes[i].code not in Houses.CANOPIES and boxes[i].has_point(p) and Geometry2D.is_point_in_polygon(p, homes[i].ring):
			var s0 := _nearest(segs, p)
			if _on(s0, p)[0] < 30.0:
				_note("thing_in_house", 1, p, _on(s0, p)[1], s0, "%s inside a house (%d, %.0f m tall)" % [what, homes[i].code, homes[i].tall])
			return
	for l: Array in marks:
		if l[0].has_point(p) and Geometry2D.is_point_in_polygon(p, l[1]):
			var s2 := _nearest(segs, p)
			_note("thing_in_landmark", 2, p, _on(s2, p)[1], s2, "%s inside a modelled sight" % what)
			return


func _nearest(segs: Array, p: Vector2) -> int:
	var best := -1
	var far := INF
	for s: int in segs:
		var d: float = _on(s, p)[0]
		if d < far:
			far = d
			best = s
	return best


func _size(rings: Array[PackedVector2Array]) -> float:
	var sum := 0.0
	for r in rings:
		sum += ChunkBuilder.size_of(r)
	return absf(sum)


## Heights, dead ends just before another street, and parts one cannot reach.
func _network() -> void:
	var many := net.nodes.size() / 3
	exits.resize(many)
	for s in net.sa.size():
		if net.sride[s] == 1:
			for pair: Array in [[net.sa[s], net.sb[s]], [net.sb[s], net.sa[s]]]:
				if exits[pair[0]] == null:
					exits[pair[0]] = []
				exits[pair[0]].append([pair[1], s])
	var group := PackedInt32Array()
	group.resize(many)
	group.fill(-1)
	var sizes := []
	for n in many:
		if group[n] >= 0 or exits[n] == null:
			continue
		var todo := PackedInt32Array([n])
		group[n] = sizes.size()
		var long := 0.0
		var i := 0
		while i < todo.size():
			var at := todo[i]
			i += 1
			for e: Array in exits[at]:
				long += net.flat(at).distance_to(net.flat(e[0])) / 2.0
				if group[e[0]] < 0:
					group[e[0]] = group[n]
					todo.append(e[0])
		sizes.append([long, n])
	var main_group := 0
	for g in sizes.size():
		if sizes[g][0] > sizes[main_group][0]:
			main_group = g
	print("network: %d separate parts, the largest %.0f km" % [sizes.size(), sizes[main_group][0] / 1000.0])
	for g in sizes.size():
		if g != main_group and sizes[g][0] > 250.0:
			var n: int = sizes[g][1]
			_note("island", 2, net.flat(n), net.node(n).y, exits[n][0][1], "%.1f km of streets without a connection to the rest" % (sizes[g][0] / 1000.0))
	for n in many:
		if exits[n] == null or exits[n].size() != 1 or net.edge_at(n) != Vector2.ZERO:
			continue
		var p := net.node(n)
		var own: int = exits[n][0][1]
		for s in net.inside(Rect2(net.flat(n), Vector2.ZERO).grow(9.0)):
			if net.sride[s] == 0 or s == own or n in [net.sa[s], net.sb[s]] or net.sa[s] in [net.sa[own], net.sb[own]] or net.sb[s] in [net.sa[own], net.sb[own]]:
				continue
			var hit := _on(s, net.flat(n))
			if hit[0] < 9.0 and absf(hit[1] - p.y) < 1.5 and _way_round(n, s) > 150.0:
				_note("missing_link", 2, net.flat(n), p.y, own, "ends %.1f m before “%s” (%s)" % [hit[0], net.name_of(s), net.kinds[net.kind[net.sway[s]]]])
				break
	for s in net.sa.size():
		if net.sride[s] == 0:
			continue
		var a := net.node(net.sa[s])
		var b := net.node(net.sb[s])
		var long := Vector2(b.x - a.x, b.z - a.z).length()
		var mid := (a + b) / 2.0
		if long > 3.0 and absf(b.y - a.y) / long > (0.22 if net.kind[net.sway[s]] < 15 else 0.26):      # forest trails may be steep
			_note("steep", 3 if absf(b.y - a.y) / long > 0.4 else 2, Vector2(mid.x, mid.z), minf(a.y, b.y), s, "%.0f%% over %.0f m" % [absf(b.y - a.y) / long * 100, long])
		if not net.has_flag(s, Streets.BRIDGE) and not net.has_flag(s, Streets.TUNNEL):
			var side := Vector2(a.z - b.z, b.x - a.x).normalized()
			var low := INF
			var high := -INF
			for x: float in [-3.0, -1.5, 0.0, 1.5, 3.0]:      # on a slope the middle alone says little
				var h: float = city.height(Vector2(mid.x, mid.z) + side * x)
				low = minf(low, h)
				high = maxf(high, h)
			var off := maxf(mid.y - high, low - mid.y)
			# ramps and underpasses leave the land on purpose
			if off > 3.0 and low > 1.0 and not Array(net.inside(Rect2(mid.x, mid.z, 0, 0).grow(90.0))).any(func(x: int) -> bool: return net.has_flag(x, Streets.BRIDGE | Streets.TUNNEL)):
				_note("off_the_land", 2, Vector2(mid.x, mid.z), mid.y, s, "the street lies %.1f m %s the surveyed land and is no bridge" % [off, "above" if mid.y > high else "below"])


## Metres to ride from node n to segment s, up to 150.
func _way_round(n: int, s: int) -> float:
	var far := {n: 0.0}
	var todo := [n]
	while not todo.is_empty():
		var at: int = todo.pop_front()
		if at == net.sa[s] or at == net.sb[s]:
			return far[at]
		for e: Array in exits[at]:
			var d: float = far[at] + net.flat(at).distance_to(net.flat(e[0]))
			if d < 150.0 and d < far.get(e[0], INF):
				far[e[0]] = d
				todo.append(e[0])
	return INF
