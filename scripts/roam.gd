class_name Roam extends Route
## A route that is made up while riding: it follows the streets, and the rider picks the way at each junction.
## Coordinates are city metres (see Streets). Only what lies ahead ever changes.

const AHEAD := 760.0               # metres of road planned in front of the rider
const LOCK := 26.0                 # closer than this a junction can no longer be changed
const CUT := 0.7                  # the road leaves the corners of the map by at most this much (metres)
const KERNEL := [1.0, 2.0, 3.0, 3.0, 3.0, 2.0, 1.0]

var net: Streets
var junctions := []                # {arc, index, options = [{nodes, angle, name, turn}], pick}
var changed := INF                 # distance from which the road must be built again
var reversals := PackedFloat32Array()  # distances where the rider changes sides and heads back
var _node := PackedInt32Array()    # the path: node numbers (-1: a mid-street reversal)
var _came := PackedInt32Array()    # the node before each one, so nobody turns round by accident
var _where := PackedVector3Array()
var _arc := PackedFloat32Array()
var _leg := PackedInt32Array()     # segment that leads to each point
var _rise := PackedVector2Array()  # height of the paving at both ends of the piece that leads to each point
var _raw := PackedVector3Array()   # samples before corners are rounded


func _init(streets: Streets, start: int, street := "") -> void:
	net = streets
	track = Track.new(net)
	in_city = true
	name = "Free roam"
	_lat0 = Streets.LAT
	_lon0 = Streets.LON
	_node.append(start)
	_came.append(-1)
	_where.append(net.node(start))
	_arc.append(0.0)
	_leg.append(net.eseg[net.first[start]])
	_rise.append(Vector2.ONE * Paving.top(net, _leg[0], start))
	# set off along the street that was asked for, or else the widest
	var best := net.first[start]
	for e in range(net.first[start], net.first[start + 1]):
		if _worth(e, street) > _worth(best, street):
			best = e
	if is_finite(net.facing):         # a sight one should see at once
		var ahead := Vector2.UP.rotated(deg_to_rad(net.facing))
		for e in range(net.first[start], net.first[start + 1]):
			if _towards(start, e, ahead) > _towards(start, best, ahead):
				best = e
		net.facing = NAN
	_go(net.to[best], net.eseg[best])
	plan(0.0)


func _worth(exit: int, street: String) -> int:
	var seg := net.eseg[exit]
	return net.rank(net.sway[seg]) + (1000 if street != "" and net.name_of(seg) == street else 0)


func _towards(from: int, exit: int, ahead: Vector2) -> float:
	return (net.flat(net.to[exit]) - net.flat(from)).normalized().dot(ahead)


## Keeps enough road ahead of distance d.
func plan(d: float) -> void:
	if _raw.size() * STEP >= d + AHEAD - 100.0:
		return
	var had := _raw.size()
	while not junctions.is_empty() and junctions[0].arc < d - 200.0: junctions.pop_front()      # hours of them would be looked through again and again
	while _sure() < d + AHEAD:
		_extend()
	_sample(had)


## The junction that can still be decided, or {}.
func next_junction(d: float) -> Dictionary:
	for j in junctions:
		if j.arc > d + LOCK:
			return j
	return {}


## Moves the choice at the next junction by one street to the right (1) or left (-1).
func steer(d: float, step: int) -> void:
	var j := next_junction(d)
	if j.is_empty():
		return
	var pick := clampi(j.pick + step, 0, j.options.size() - 1)
	if pick == j.pick:
		return
	j.pick = pick
	_cut(j.index)
	junctions = junctions.filter(func(k): return k.arc <= j.arc)
	_follow(j.options[pick])
	_replan(j.arc, d)


## Turns round on the road shortly ahead. Returns "" or why not.
func turn_back(d: float) -> String:
	var s := d + LOCK + 8.0
	var i := _arc.bsearch(s) - 1
	if i < 0 or i + 1 >= _node.size() or _node[i + 1] < 0 or (_node[i] < 0 and d <= _arc[i] + 6.0):
		return "Already turning round"
	var a := _node[i] if _node[i] >= 0 else _came[i + 1]
	var b := _node[i + 1]
	var back := _edge(b, a)
	if back < 0:
		return "This is a one-way street"
	var t := (s - _arc[i]) / maxf(_arc[i + 1] - _arc[i], 0.01)
	var p := _where[i].lerp(_where[i + 1], t)
	_cut(i)
	junctions = junctions.filter(func(k): return k.arc < s)
	_push(-1, -1, p, back)
	reversals.append(_arc[-1])
	_push(a, b, net.node(a), back)
	# Retrace the approach through nearby junctions that the rider no
	# longer has time to choose. Respect one-way streets on the way back.
	while i > 0 and _arc[-1] < s + LOCK and _node[i] >= 0 and _node[i - 1] >= 0:
		var reverse := _edge(_node[i], _node[i - 1])
		if reverse < 0:
			break
		_go(_node[i - 1], reverse)
		i -= 1
	_replan(s, d)
	return ""


func _replan(from: float, d: float) -> void:
	while _sure() < d + AHEAD:
		_extend()
	var n := mini(int((from - 10.0) / STEP), _raw.size())     # the bend at the junction begins before it
	_raw.resize(n)
	track.cut(n)
	_sample(n)


func _edge(a: int, b: int) -> int:
	for e in range(net.first[a], net.first[a + 1]):
		if net.to[e] == b:
			return net.eseg[e]
	return -1


func _push(n: int, came: int, p: Vector3, seg: int) -> void:
	_arc.append(_arc[-1] + maxf(Vector2(p.x - _where[-1].x, p.z - _where[-1].z).length(), 0.01))
	_rise.append(Vector2(_top(seg, _node[-1], _where[-1]), _top(seg, n, p)))
	_node.append(n)
	_came.append(came)
	_where.append(p)
	_leg.append(seg)


## Height of the paving of a segment at one of its nodes, or at p between them (node -1).
func _top(seg: int, node: int, p: Vector3) -> float:
	if node >= 0:
		return Paving.top(net, seg, node)
	var a := net.flat(net.sa[seg])
	var b := net.flat(net.sb[seg])
	return lerpf(Paving.top(net, seg, net.sa[seg]), Paving.top(net, seg, net.sb[seg]), clampf(a.distance_to(Vector2(p.x, p.z)) / maxf(a.distance_to(b), 0.01), 0.0, 1.0))


func _go(n: int, seg: int) -> void:
	_push(n, _node[-1], net.node(n), seg)


func _cut(index: int) -> void:
	reversals.resize(reversals.bsearch(_arc[index], false))
	for list in [_node, _came, _where, _arc, _leg, _rise]:
		list.resize(index + 1)


## Where the road at the turning point d would go on beyond the map, and that point: [direction, node], or [].
func closed_at(d: float) -> Array:
	var i := _arc.bsearch(d - 0.02)
	if i >= _node.size() or absf(_arc[i] - d) > 0.05:
		return []
	var out := net.edge_at(_node[i])
	return [out, _node[i]] if out != Vector2.ZERO else []


## Metres to the closed road ahead, or INF.
func closed_ahead(d: float) -> float:
	var stop := road_span(d).y
	return stop - d if stop - d < 200.0 and not closed_at(stop).is_empty() else INF


## Only one pass over the street should be paved at a time.
func road_span(d: float) -> Vector2:
	var i := reversals.bsearch(d, false)
	return Vector2(reversals[i - 1] if i > 0 else 0.0, reversals[i] if i < reversals.size() else INF)


## Move the bike across the existing road through the turn. The centre
## line already slows and reverses as a result of the smoothing kernel.
func rider_at(d: float, lane: float) -> Vector3:
	var span := road_span(d)
	var pivot := span.x if span.x > 0.0 and d - span.x < span.y - d else span.y
	if absf(d - pivot) >= 6.0:
		return at(d, lane)
	var t := smoothstep(pivot - 6.0, pivot + 6.0, d)
	var before := at(pivot - 6.0, lane) - at(pivot - 6.0)
	var after := at(pivot + 6.0, lane) - at(pivot + 6.0)
	return at(d) + before.lerp(after, t)


func _extend() -> void:
	var n := _node[-1]
	var from := _came[-1]
	var exits := []
	for e in range(net.first[n], net.first[n + 1]):
		if net.to[e] != from:
			exits.append(e)
	if exits.is_empty():               # dead end
		var i := _node.size() - 1
		var back := _edge(n, from)
		reversals.append(_arc[i])
		_push(from, n, net.node(from), back)
	elif exits.size() == 1:
		_go(net.to[exits[0]], net.eseg[exits[0]])
	else:
		var options := _options(n, from)
		var pick := 0
		if options.size() > 1:
			pick = _straight_on(options, _leg[-1])
			junctions.append({arc = _arc[-1], index = _node.size() - 1, options = options, pick = pick})
		_follow(options[pick])


func _follow(option: Dictionary) -> void:
	for n: int in option.nodes:
		_go(n, _edge(_node[-1], n))


## Every way out of the junction at node n: follows all branches for 45 m, so that the two halves
## of a dual carriageway and the links between them count as one junction.
func _options(n: int, from: int) -> Array:
	var here := net.flat(n)
	var dir := (here - net.flat(from)).normalized()
	# the last metre can bend; look back along the path as well
	for i in range(_node.size() - 1, -1, -1):
		if _arc[-1] - _arc[i] > 15.0:
			dir = (here - Vector2(_where[i].x, _where[i].z)).normalized()
			break
	var ends := {}                 # last step -> option
	var todo := [[[n], 0.0, from]]
	var least := {}                # a piece of street -> the shortest way that has led through it: only a shorter one looks further
	var spent := 0
	while spent < todo.size() and spent < 400:
		var now: Array = todo[spent]
		spent += 1
		var at: int = now[0][-1]
		var before: int = now[0][-2] if now[0].size() > 1 else from
		var out := 0
		if now.size() > 3 and least[now[3]] < now[1]: continue        # overtaken
		for e in range(net.first[at], net.first[at + 1]):
			var m := net.to[e]
			if m == before or m == from or now[0].has(m):
				continue
			out += 1
			var far: float = now[1] + net.flat(at).distance_to(net.flat(m))
			if far < 45.0:
				if least.get(e, INF) <= far: continue
				least[e] = far
				todo.append([now[0] + [m], far, at, e])
			else:
				_note(ends, now[0] + [m], far, net.eseg[e])
		if out == 0 and now[0].size() > 1:
			_note(ends, now[0], now[1], _edge(before, at))
	for o: Dictionary in ends.values(): _describe(o, here, dir)
	var all: Array = ends.values()
	var ahead := all.filter(func(o): return absf(o.angle) < 150.0)
	if not ahead.is_empty():
		all = ahead
	# At a turning circle both arcs can curl back along the approach.
	# Prefer the exits over circling back if there is a way through.
	var through := all.filter(func(o): return not o.returning)
	if not through.is_empty():
		all = through
	all.sort_custom(func(a, b): return a.far - 12.0 * int(a.name != "") < b.far - 12.0 * int(b.name != ""))
	var keep := []
	for o in all:
		if not keep.any(func(k): return k.name == o.name and absf(k.angle - o.angle) < 24.0):
			keep.append(o)
	if keep.is_empty():            # a tangle of tiny loops: just take any exit
		for e in range(net.first[n], net.first[n + 1]):
			if net.to[e] != from:
				_note(ends, [n, net.to[e]], 1.0, net.eseg[e])
				_describe(ends.values()[0], here, dir)
				return ends.values()
	keep = keep.slice(0, 5)
	keep.sort_custom(func(a, b): return a.angle < b.angle)
	return keep


func _note(ends: Dictionary, path: Array, far: float, seg: int) -> void:
	var key := Vector2i(path[-2], path[-1])
	if not ends.has(key) or ends[key].far > far: ends[key] = {path = path, far = far, seg = seg}


## What the rider is told about an exit.
func _describe(o: Dictionary, here: Vector2, dir: Vector2) -> void:
	var path: Array = o.path
	var far: float = o.far
	var seg: int = o.seg
	# measured 45 m out, not at the far end of a long segment
	var last := net.flat(path[-1])
	var before := net.flat(path[-2])
	var end := last.move_toward(before, maxf(far - 45.0, 0.0)) - here
	var returning := end.length() < 32.0 and end.dot(last - before) < 0.0
	var name_out := net.name_of(seg)
	# The access from Am Hochofen to the Rhine embankment is unnamed.
	if name_out == "" and last.distance_to(Streets.project(51.2273089, 6.7201144)) < 2.0:
		name_out = "Rheinufer"
	o.erase("path")
	o.merge({nodes = path.slice(1), angle = rad_to_deg(dir.angle_to(end)), name = name_out, dead_end = net.is_dead_end(path[-2], path[-1]), small = net.rank(net.sway[seg]) < 45, returning = returning})


## Which way counts as "keep going".
func _straight_on(options: Array, seg: int) -> int:
	var best := 0
	var least := INF
	for i in options.size():
		var o: Dictionary = options[i]
		var cost := absf(o.angle)
		if o.name != "" and o.name == net.name_of(seg):
			cost -= 30.0
		if net.rank(net.sway[o.seg]) < net.rank(net.sway[seg]) - 15:
			cost += 25.0
		if cost < least:
			least = cost
			best = i
	return best


# --- samples

## How far from the corner at point i its curve begins and ends. The map draws a curved street as straight pieces; gentle
## corners are spread over the whole pieces, so that one long bend comes out instead of many small ones.
func _spread(i: int) -> float:
	if i <= 0 or i >= _where.size() - 1:
		return 0.0
	var a := _where[i] - _where[i - 1]
	var b := _where[i + 1] - _where[i]
	var angle := absf(Vector2(a.x, a.z).angle_to(Vector2(b.x, b.z)))
	var most := 40.0 if not junctions.any(func(j): return j.index == i) else 10.0
	var cut := 0.3 if track.net.has_flag(_leg[i], Streets.BRIDGE) or track.net.has_flag(_leg[i + 1], Streets.BRIDGE) else CUT
	var slope := absf(b.y / maxf(Vector2(b.x, b.z).length(), 0.01) - a.y / maxf(Vector2(a.x, a.z).length(), 0.01))
	most = minf(most, 0.5 / maxf(slope, 0.001))      # hilltops keep their height within 12 cm
	return minf(minf(_arc[i] - _arc[i - 1], _arc[i + 1] - _arc[i]) / 2.0, minf(most, 2.0 * cut / maxf(sin(angle / 2.0), 0.001)))


## The path at arc s, which lies between the points i - 1 and i.
func _on_curve(i: int, s: float) -> Vector3:
	for c: int in [i - 1, i]:
		var r := _spread(c)
		if absf(s - _arc[c]) < r:
			var p := _where[c].lerp(_where[c - 1], r / maxf(_arc[c] - _arc[c - 1], 0.001))
			var q := _where[c].lerp(_where[c + 1], r / maxf(_arc[c + 1] - _arc[c], 0.001))
			var t := (s - _arc[c] + r) / (2.0 * r)
			return p.lerp(_where[c], t).lerp(_where[c].lerp(q, t), t)
	return _where[i - 1].lerp(_where[i], (s - _arc[i - 1]) / maxf(_arc[i] - _arc[i - 1], 0.001))


## Up to here the path no longer depends on what comes after the last point.
func _sure() -> float:
	return _arc[-1] - minf(40.0, (_arc[-1] - _arc[-2]) / 2.0) if _arc.size() > 1 else 0.0


## Rebuilds the road from sample `from` on.
func _sample(from: int) -> void:
	var i := maxi(_arc.bsearch(from * STEP), 1)
	var new := from
	var top := _sure()
	while from * STEP <= top:
		var s := from * STEP
		while _arc[i] < s:
			i += 1
		var p := _on_curve(i, s)
		p.y = lerpf(_rise[i].x, _rise[i].y, clampf((s - _arc[i - 1]) / maxf(_arc[i] - _arc[i - 1], 0.001), 0.0, 1.0))
		_raw.append(p)
		track.add(_leg[i], Vector2(_raw[-1].x, _raw[-1].z))
		from += 1
	var n := _raw.size()
	var start := maxi(new - 4, 0)
	pts.resize(n)
	ele.resize(n)
	grade.resize(n)
	side.resize(n)
	for k in range(start, n):
		var sum := Vector3.ZERO
		for w in 7:
			sum += _raw[clampi(k + w - 3, 0, n - 1)] * KERNEL[w]
		sum /= 15.0
		# on bridges stay closer to the middle: there are parapets, also inside the curve of a ramp
		var up := 0.0
		for w in 7:
			up += track.bridge[clampi(k + w - 3, 0, n - 1)] / 7.0
		up = maxf(up, 0.6 if track.seg[k] >= 0 and net.kind[net.sway[track.seg[k]]] >= 14 else 0.35)      # nor cut the corners of narrow paths
		if up > 0.0:
			sum = sum.lerp((_raw[maxi(k - 1, 0)] + _raw[k] * 2.0 + _raw[mini(k + 1, n - 1)]) / 4.0, up)
		pts[k] = Vector2(sum.x, sum.z)
		ele[k] = (_raw[maxi(k - 1, 0)].y + _raw[k].y * 2.0 + _raw[mini(k + 1, n - 1)].y) / 4.0      # the wheels stay on the paving
	for k in range(maxi(start - 4, 0), n):
		var a := maxi(k - 1, 0)
		var b := mini(k + 1, n - 1)
		var t := pts[b] - pts[a]
		t = t.normalized() if t.length() > 0.01 else Vector2(side[a].y, -side[a].x)
		side[k] = Vector2(-t.y, t.x)
		a = maxi(k - 4, 0)
		b = mini(k + 4, n - 1)
		grade[k] = clampf((ele[b] - ele[a]) / maxf((b - a) * STEP, 1.0), -MAX_GRADE, MAX_GRADE)
	track.finish(start, pts)
	length = (n - 1) * STEP
	changed = minf(changed, maxf((start - 4) * STEP, 0.0))
	min_ele = ele[0]
	max_ele = ele[0]
