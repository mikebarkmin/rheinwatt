class_name Life extends Node3D
## What moves in the mapped city: trams on their rails, people on pavements and promenades, now and then a cyclist or a car coming the
## other way, and ships on the Rhine. All of them turn up out of sight, keep clear of the way ahead of the rider and are forgotten again.
## Children stand at city positions; the node itself takes the floating origin away.

const RAILS := [21, 22]
const MOST := Crowd.WALKING + Crowd.STILL      # people at the same time
const TRAM_LONG := 28.8
const BUSES := 0.3                      # so often it is a bus instead of a car, where a bus line runs

var net: Streets
var trams: Array[Mover] = []
var cars: Array[Mover] = []
var bikes: Array[Mover] = []
var crowd: Crowd
var people: Array[Crowd.Walker]:          # everybody on foot, see Crowd
	get: return crowd.people
var ships := {}                         # number -> node
var river := 0.0                        # 1 at the water
var night := false
var animals: Animals
var ambience: Ambience
var posters: Posters
var weather := {}                       # Weather.look
var dim := 0.0                          # how much the street lamps are lit
var sound: Sound
var loaded := {}                        # the pieces of land around, see World.chunks
var stream := PackedVector3Array()      # the middle of the Rhine downstream: x, level, z
var _reach := PackedFloat32Array()      # metres along it
var _way := PackedVector3Array()        # where the rider will be, from a little behind to 80 m ahead
var _rng := RandomNumberGenerator.new()
var _wait := {tram = 1.0, car = 25.0, bike = 14.0, way = 0.0}
var _clock := 0.0
var _spare: Array[Cyclist] = []
var _ready_things := []              # see _make_ready
var _ready_frames := 0
var _here := Vector3.ZERO
var _speed := 0.0                        # of the rider
var _ahead := Vector2.ZERO               # the way of the rider 165 and 290 m further on
var _far_ahead := Vector2.ZERO


## A line to follow, laid piece by piece along the network. Keeps to the right by what `aside` says.
class Path:
	var net: Streets
	var pts := PackedVector3Array()
	var cum := PackedFloat32Array()
	var node := -1                      # where it ends for now
	var seg := -1
	var kinds: Callable                 # (segment, start node, turn in radians) -> how good a way on, 0 or less: none
	var aside: Callable                 # (segment, along a to b) -> [metres to the right, metres above the way]
	var cut := 0.0                      # corners are cut this far before the node
	var open := true

	func _init(streets: Streets, s: int, from: int, good: Callable, beside: Callable, corner: float) -> void:
		net = streets
		kinds = good
		aside = beside
		cut = corner
		_lay(s, from)

	func _lay(s: int, from: int) -> void:
		var on := net.sb[s] if net.sa[s] == from else net.sa[s]
		var a := net.flat(from)
		var b := net.flat(on)
		var long := a.distance_to(b)
		if long > 0.05:
			var dir := (b - a) / long
			var x: Array = aside.call(s, net.sa[s] == from)
			var o := Vector2(-dir.y, dir.x) * float(x[0])
			var rails: bool = net.kind[net.sway[s]] in RAILS
			var ya := net.nodes[from * 3 + 1] - Trams.TOP if rails else Paving.top(net, s, from) + float(x[1])
			var yb := net.nodes[on * 3 + 1] - Trams.TOP if rails else Paving.top(net, s, on) + float(x[1])
			var c := minf(cut, long * 0.4) / long
			for t: float in ([c, 1.0 - c] if cut > 0.0 else [0.0, 1.0]):
				var p := a.lerp(b, t) + o
				_add(Vector3(p.x, lerpf(ya, yb, t), p.y))
		node = on
		seg = s

	func _add(p: Vector3) -> void:
		if pts.is_empty(): cum.append(0.0)
		elif pts[-1].distance_to(p) < 0.03: return
		else: cum.append(cum[-1] + pts[-1].distance_to(p))
		pts.append(p)

	## Ways on from a node. Looks at one cell of the map, since rails and some footpaths have no exits in the network.
	func ways(n: int) -> Array:
		var out := []
		for s in net.inside(Rect2(net.flat(n), Vector2.ZERO).grow(0.3)):
			if s != seg and (net.sa[s] == n or net.sb[s] == n): out.append(s)
		return out

	func reach(s: float) -> void:
		var tries := 0
		while open and cum[-1] < s and tries < 40:
			tries += 1
			var back := net.sb[seg] if net.sa[seg] == node else net.sa[seg]
			var dir := (net.flat(node) - net.flat(back)).normalized()
			var best := 0.0
			var on := -1
			for x: int in ways(node):
				var far := net.sb[x] if net.sa[x] == node else net.sa[x]
				var good: float = kinds.call(x, node, absf(dir.angle_to((net.flat(far) - net.flat(node)).normalized())))
				if good > best:
					best = good
					on = x
			if on < 0: open = false
			else: _lay(on, node)

	func at(s: float) -> Vector3:
		var i := clampi(cum.bsearch(s), 1, pts.size() - 1) if pts.size() > 1 else 0
		return pts[0] if i == 0 else pts[i - 1].lerp(pts[i], clampf((s - cum[i - 1]) / (cum[i] - cum[i - 1]), 0.0, 1.0))

	## Facing the way it goes, softened over `soft` metres.
	func pose(s: float, soft: float, forward := -1.0) -> Transform3D:
		var a := at(s - soft)
		var b := at(s + soft)
		var z := (b - a).normalized() * forward
		if z.length_squared() < 0.5: z = Vector3.BACK
		return Transform3D(Basis(Vector3.UP.cross(z).normalized(), z.cross(Vector3.UP.cross(z).normalized()), z), (a + b) / 2.0)


class Mover:
	var path: Path
	var s := 0.0
	var speed := 0.0
	var top := 8.0
	var parts: Array[Node3D] = []
	var held := 0.0                     # seconds it has been waiting
	var heard := false
	var rung := false
	var gone := false
	var dodge := Vector2.ZERO           # a cyclist leaves the line to give the rider room
	var brake := 0.0                    # how brightly its brake lamps shine
	var wide := 1.75                    # metres it keeps from the way of the rider
	var long := 4.4
	var line := []                      # of a tram or a bus, see TransitLines
	var halt := INF                     # where along its path the next stop is
	var seen := 0.0                     # so far it has looked for stops
	var stood := 0.0                    # seconds it has been there
	var lead := -1.0                    # metres its tail keeps ahead of the rider while it is chased, below 0: rides as it likes


func _init() -> void:
	TransitLines.prepare()
	_rng.randomize()
	var line: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://city/map/rhine.json"))
	for p: Array in line if line is Array else []:
		stream.append(Vector3(p[0], p[2], p[1]))
		_reach.append(0.0 if _reach.is_empty() else _reach[-1] + stream[-1].distance_to(stream[-2]))
	crowd = Crowd.new(self)
	add_child(crowd)
	animals = Animals.new(self)
	add_child(animals)
	ambience = Ambience.new(self)
	posters = Posters.new(self)
	add_child(posters)


## Nothing moves outside the map, and after a jump everything starts anew.
func clear() -> void:
	for list: Array[Mover] in [trams, cars, bikes]:
		for m: Mover in list: _drop(m)
		list.clear()
	crowd.clear()
	animals.clear()
	for k: int in ships: (ships[k] as Node3D).queue_free()
	ships.clear()
	river = 0.0
	_wait.way = 0.0


func _drop(m: Mover) -> void:
	for p in m.parts:
		if p is Cyclist:
			p.hide()
			_spare.append(p)
		else: p.queue_free()


## d: where the rider is along the route; fly: the place looked at in the fly mode, or null.
func update(dt: float, streets: Streets, route: Route, d: float, moving: bool, fly: Variant = null) -> void:
	visible = streets != null
	if streets == null:
		if net: clear()
		net = null
		return
	if net == null: _make_ready()
	if _ready_frames > 0: _show_ready()
	net = streets
	position = Vector3(-route.origin.x, 0, -route.origin.y)
	var o := Vector3(route.origin.x, 0, route.origin.y)
	var here: Vector3 = fly if fly != null else route.at(d) + o
	if here.distance_to(_here) > 150.0: clear()
	elif dt > 0.0: _speed = lerpf(_speed, minf(here.distance_to(_here) / dt, 25.0), 1.0 - exp(-dt * 4.0))
	_here = here
	_clock += dt
	for k: String in _wait: _wait[k] -= dt
	if _wait.way <= 0.0:
		_wait.way = 0.2
		_way.clear()
		_ahead = _place_ahead(route, d, 165.0)
		_far_ahead = _place_ahead(route, d, 290.0)
		if fly == null:
			for i in range(-3, 28):
				if d + i * 3.0 > 0.0 and d + i * 3.0 < route.length: _way.append(_line(route, d + i * 3.0) + o)
	_update_ships()
	crowd.update(dt)
	animals.update(dt)
	ambience.update(dt)
	posters.update(dt)
	if _wait.tram <= 0.0:
		_wait.tram = 0.4
		if trams.size() < 3: _new_tram()
	if moving and _wait.car <= 0.0:
		_wait.car = _rng.randf_range(45.0, 110.0) * (2.0 if night else 1.0) if cars.size() < 2 and _new_car() else 3.0
	if moving and _wait.bike <= 0.0:
		_wait.bike = _rng.randf_range(25.0, 70.0) * (3.0 if night else 1.0) if bikes.size() < 2 and _new_bike() else 2.0
	for m in trams: _drive(m, dt, 2.3, TRAM_LONG, 420.0)
	for m in cars: _drive(m, dt, m.wide, m.long, 330.0)
	for m in bikes: _drive(m, dt, 0.95, 1.7, 220.0)
	for list: Array[Mover] in [trams, cars, bikes]:
		for i in range(list.size() - 1, -1, -1):
			if list[i].gone:
				_drop(list[i])
				list.remove_at(i)


## Where the route is after so many metres; further than it is known, straight on.
func _place_ahead(route: Route, d: float, far: float) -> Vector2:
	var end := minf(d + far, route.length - 1.0)
	var p := route.at(end)
	var on := (p - route.at(end - 12.0)).normalized() * (d + far - end)
	return Vector2(p.x + on.x, p.z + on.z) + route.origin


func _line(route: Route, d: float) -> Vector3:
	return route.rider_at(d, route.line_at(d)) if route is Roam else route.at(d, route.line_at(d))


## Distance from a place to the way ahead of the rider.
func _off_way(p: Vector3) -> float:
	var best := INF
	for q in _way:
		if absf(q.y - p.y) < 3.5: best = minf(best, Vector2(q.x - p.x, q.z - p.z).length_squared())
	return sqrt(best)


## A tram that goes the rider's way, `gap` metres ahead. Null where no rails run beside the way for a while.
func hunt_tram(route: Route, d: float, gap: float) -> Mover:
	if net == null or d + gap + 40.0 > route.length: return null
	var o := route.origin
	var a := route.at(d + gap)
	var b := route.at(d + gap + 30.0)
	var p := Vector2(a.x, a.z) + o
	var dir := Vector2(b.x - a.x, b.z - a.z).normalized()
	var best := -1
	var near := 14.0
	for s in net.inside(Rect2(p, Vector2.ZERO).grow(20.0)):
		if not net.kind[net.sway[s]] in RAILS or absf((net.flat(net.sb[s]) - net.flat(net.sa[s])).normalized().dot(dir)) < 0.95: continue
		var q := Geometry2D.get_closest_point_to_segment(p, net.flat(net.sa[s]), net.flat(net.sb[s])) - p
		var off := q.length() - (3.0 if q.dot(Vector2(-dir.y, dir.x)) > 0.0 else 0.0)      # rather the track on the right
		if q.length() < 14.0 and off < near:
			near = off
			best = s
	if best < 0: return null
	var from := net.sa[best] if (net.flat(net.sb[best]) - net.flat(net.sa[best])).dot(dir) > 0.0 else net.sb[best]
	var m := Mover.new()
	m.path = Path.new(net, best, from, _good_rail, _middle, 0.0)
	m.path.reach(700.0)
	if m.path.cum[-1] < 500.0: return null
	for x: float in [150.0, 300.0]:                    # both go the same way?
		if d + gap + x >= route.length: return null
		var r := route.at(d + gap + x)
		var t := m.path.at(x)
		if Vector2(t.x - r.x - o.x, t.z - r.z - o.y).length() > 45.0: return null
	for t in trams:
		if t.path.at(t.s).distance_to(m.path.at(TRAM_LONG)) < 90.0: return null
	m.s = TRAM_LONG
	m.top = 10.0
	m.lead = gap
	_join(m)
	return m


## Gives a tram its three parts and the line that runs on these rails.
func _join(m: Mover) -> void:
	m.line = TransitLines.along(_places(m.path, 20.0, 220.0), false, _rng.randf())
	m.seen = m.s + 25.0
	m.long = TRAM_LONG
	for part: String in ["_front", "_middle", "_back"]:
		var i := Vehicles.node(("tram" if TransitLines.low_floor(m.line) else "rail") + part)
		if part != "_middle": Vehicles.sign(i, str(m.line[0]) if m.line else "", str(m.line[1]) if m.line else Lang.t("Not in service"))
		if m.line.is_empty(): (i.material_override as ShaderMaterial).set_shader_parameter("seat", -9.0)      # nobody on board
		if part == "_front": Vehicles.beam(i, "tram" if TransitLines.low_floor(m.line) else "rail")
		m.parts.append(i)
		add_child(i)
	trams.append(m)


static func _places(path: Path, from: float, to: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	for x in range(int(from), int(minf(to, path.cum[-1])), 20):
		var p := path.at(x)
		out.append(Vector2(p.x, p.z))
	return out


## Looks for stops on the way ahead: the pole of a tram stop beside the rails, that of a bus stop on the right.
func _look_for_stop(m: Mover, bus: bool) -> void:
	var things := Things.shared()
	while things and m.halt == INF and m.seen < minf(m.s + 55.0, m.path.cum[-1] - 8.0):
		m.seen += 2.0
		var p := m.path.at(m.seen)
		var on := m.path.at(m.seen + 1.0) - m.path.at(m.seen - 1.0)
		var u := Vector2(on.x, on.z).normalized()
		for q in things.stops(Vector2(p.x, p.z), 8.0, 3 if bus else 4):
			var to := q - Vector2(p.x, p.z)
			var side := to.dot(Vector2(-u.y, u.x))
			if absf(to.dot(u)) <= 1.0 and side < 5.5 and side > (0.0 if bus else -5.5): m.halt = m.seen + 1.0


## Metres from the rider to its tail, along its way. INF once the ways part.
func _tail(m: Mover) -> float:
	var t := m.path.at(m.s - TRAM_LONG)
	var on := (m.path.at(m.s - TRAM_LONG + 4.0) - t).normalized()
	var to := t - _here
	return to.dot(on) if absf(to.cross(on).y) < 60.0 else INF


func _drive(m: Mover, dt: float, wide: float, long: float, far: float) -> void:
	m.path.reach(m.s + 60.0)
	if m.lead >= 0.0:
		var is_at := _tail(m)
		if is_at == INF or not m.path.open and m.path.cum[-1] - m.s < 70.0: m.lead = -1.0
		else:
			m.speed = clampf(m.speed + clampf(_speed + (m.lead - is_at) * 0.25 - m.speed, -3.0 * dt, 2.0 * dt), 0.0, 22.0)
			m.top = maxf(m.speed, 8.0)
	# stop before the way of the rider, unless already across it
	var room := INF
	if not _way.is_empty():
		var stop := 5.0 + m.speed * m.speed / 3.0
		for x in range(1, int(stop / 1.5) + 2):
			if _off_way(m.path.at(m.s + x * 1.5)) < wide:
				room = maxf(x * 1.5 - 4.0, 0.0)
				break
		if room < INF and _off_way(m.path.at(m.s)) < wide: room = INF
	var end := m.path.cum[-1] - m.s
	if m.lead >= 0.0: room = INF
	if not m.path.open: room = minf(room, end)
	var stops := m.line.size() > 0 and m.lead < 0.0
	if stops: _look_for_stop(m, long != TRAM_LONG)
	if m.halt < INF:
		if not stops or m.stood > 9.0:
			m.seen = m.halt + 40.0
			m.halt = INF
			m.stood = 0.0
		else:
			room = minf(room, maxf(m.halt - m.s - 0.4, 0.0))
			if m.speed < 0.3 and m.halt - m.s < 1.5: m.stood += dt
	var goal := minf(m.top, sqrt(3.0 * room)) if room < INF else m.top
	# slower round corners
	var bend := absf(angle_difference(m.path.pose(m.s, 2.0).basis.get_euler().y, m.path.pose(m.s + 9.0, 2.0).basis.get_euler().y))
	goal = minf(goal, lerpf(m.top, 3.0, clampf(bend / 1.2, 0.0, 1.0)))
	m.brake = move_toward(m.brake, 1.0 if goal < m.speed - 0.05 or m.speed < 0.3 else 0.0, dt * 5.0)
	if m.lead < 0.0: m.speed = move_toward(m.speed, goal, dt * (1.0 if goal > m.speed else 2.6))
	m.held = m.held + dt if m.speed < 0.3 and m.stood == 0.0 else 0.0
	m.s += m.speed * dt
	var p := m.path.at(m.s)
	var near := Vector2(p.x - _here.x, p.z - _here.z).length()
	m.gone = near > far or m.held > 12.0 and near > 60.0 or m.held > 30.0 or not m.path.open and end < 1.0
	if long == TRAM_LONG:
		for i in 3:
			var c := m.s - (i + 0.5) * Vehicles.TRAM
			var a := m.path.at(c - Vehicles.TRAM * 0.36)
			var b := m.path.at(c + Vehicles.TRAM * 0.36)
			var z := (b - a).normalized()
			var x := Vector3.UP.cross(z).normalized()
			m.parts[i].transform = Transform3D(Basis(x, z.cross(x), z), (a + b) / 2.0)
			Vehicles.drive(m.parts[i], m.s / 0.32, 1.0, m.brake)
			if not _way.is_empty() and Vector2(_way[mini(3, _way.size() - 1)].x - m.parts[i].position.x, _way[mini(3, _way.size() - 1)].z - m.parts[i].position.z).length() < 1.3: m.gone = true
	elif m.parts[0] is Cyclist:
		var c: Cyclist = m.parts[0]
		c.transform = m.path.pose(m.s, 1.2)
		var aside := Vector2.ZERO                       # gives the rider room
		if near < 40.0:
			var close := 1.35
			for q in _way:
				var off := Vector2(p.x - q.x, p.z - q.z)
				if off.length() < close and absf(p.y - q.y) < 2.5:
					close = off.length()
					aside = (off / close if close > 0.05 else Vector2(1, 0)) * (1.35 - close)
		m.dodge = m.dodge.move_toward(aside, dt * 2.2)
		c.position += Vector3(m.dodge.x, 0, m.dodge.y)
		if near < 90.0: c.pose(fmod(m.s / 5.2, 1.0) * TAU, fmod(m.s / 0.34, TAU))
	else:
		m.parts[0].transform = m.path.pose(m.s - long / 2.0 + 1.7, long * 0.38, 1.0).rotated_local(Vector3.RIGHT, m.brake * minf(m.speed, 4.0) * 0.004)
		Vehicles.drive(m.parts[0], m.s / (0.33 if m.line.is_empty() else 0.48), 1.0, m.brake)
	if sound == null: return
	if not m.heard and near < 32.0 and not m.parts[0] is Cyclist:
		m.heard = true
		sound.play("tram" if long == TRAM_LONG else "car", 0.5)
	if long == TRAM_LONG and m.held > 0.0 and not m.rung and near < 60.0:
		m.rung = true
		sound.play("tram_bell", 0.4)


func _good_rail(s: int, _n: int, turn: float) -> float:
	return 2.0 - turn if net.kind[net.sway[s]] in RAILS and turn < 0.9 else 0.0


## Who comes towards the rider stays on the same street, so that they meet.
func _on_way(s: int) -> float:
	return 1.5 if _off_way((net.node(net.sa[s]) + net.node(net.sb[s])) / 2.0) < 7.0 else 0.0


func _good_road(s: int, n: int, turn: float) -> float:
	var way := net.sway[s]
	if net.kind[way] < 2 or net.kind[way] > 8 or net.width[way] < 42 or turn > 1.9: return 0.0
	if net.has_flag(s, Streets.ONEWAY) and net.sa[s] != n: return 0.0
	return 3.0 - turn + net.rank(way) / 60.0 + _on_way(s)


func _good_ride(s: int, n: int, turn: float) -> float:
	var way := net.sway[s]
	if net.sride[s] != 1 or net.kind[way] == 13 or net.kind[way] == 14 or turn > 1.9: return 0.0
	if net.has_flag(s, Streets.ONEWAY) and net.sa[s] != n and net.kind[way] < 14: return 0.0
	return 3.0 - turn + (0.5 if net.kind[way] == 16 else 0.0) + _on_way(s)


func _middle(_s: int, _forth: bool) -> Array: return [0.0, 0.0]


func _right_lane(s: int, _forth: bool) -> Array:
	return [0.0 if net.has_flag(s, Streets.ONEWAY) else net.width[net.sway[s]] / 40.0, 0.0]


func _right_edge(s: int, _forth: bool) -> Array:
	return [maxf(net.width[net.sway[s]] / 20.0 - (1.0 if net.kind[net.sway[s]] < 14 else 0.55), 0.4), 0.0]


## The nearest piece of the network that is `good`, or -1.
func _pick(p: Vector2, good: Callable) -> int:
	var best := -1
	var near := 40.0
	for s in net.inside(Rect2(p, Vector2.ZERO).grow(near)):
		if net.has_flag(s, Streets.TUNNEL) or not good.call(s): continue
		var d := p.distance_to(Geometry2D.get_closest_point_to_segment(p, net.flat(net.sa[s]), net.flat(net.sb[s])))
		if d < near:
			near = d
			best = s
	return best


func _new_tram() -> bool:
	var s := _pick(Vector2(_here.x, _here.z) + Vector2.from_angle(_rng.randf() * TAU) * _rng.randf_range(330.0, 390.0), func(x: int) -> bool: return net.kind[net.sway[x]] in RAILS)
	if s < 0: return false
	var from := net.sa[s]
	var a := net.flat(net.sa[s])
	var b := net.flat(net.sb[s])
	var dir := (b - a).normalized()
	var twin := 0.0                    # the other track lies on the left
	for x in net.inside(Rect2((a + b) / 2.0, Vector2.ZERO).grow(8.0)):
		if x == s or not net.kind[net.sway[x]] in RAILS: continue
		var q := Geometry2D.get_closest_point_to_segment((a + b) / 2.0, net.flat(net.sa[x]), net.flat(net.sb[x])) - (a + b) / 2.0
		if absf(q.dot(dir)) < 1.0 and q.length() > 2.0 and q.length() < 7.5: twin = q.dot(Vector2(-dir.y, dir.x))
	if twin > 0.0 or twin == 0.0 and dir.dot(Vector2(_here.x, _here.z) - a) < 0.0:
		from = net.sb[s]
		dir = -dir
	if dir.dot(Vector2(_here.x, _here.z) - a) < 0.0: return false          # leaves without having been seen
	var m := Mover.new()
	m.path = Path.new(net, s, from, _good_rail, _middle, 0.0)
	m.path.reach(TRAM_LONG + 200.0)
	if m.path.cum[-1] < 150.0: return false
	m.s = TRAM_LONG
	m.top = _rng.randf_range(9.0, 11.5)
	m.speed = m.top
	for t in trams:
		if t.path.at(t.s).distance_to(m.path.at(m.s)) < 120.0: return false
	if _off_way(m.path.at(m.s)) < 20.0: return false
	_join(m)
	_wait.tram = _rng.randf_range(14.0, 45.0) * (2.0 if night else 1.0)
	return true


## Something that comes towards the rider on the other side of the street.
func _oncoming(far: float, good: Callable, beside: Callable, cut: float) -> Mover:
	var s := _pick(_far_ahead if far > 200.0 else _ahead, func(x: int) -> bool: return float(good.call(x, net.sa[x], 0.0)) > 0.0 or float(good.call(x, net.sb[x], 0.0)) > 0.0)
	if s < 0: return null
	var a := net.flat(net.sa[s])
	var b := net.flat(net.sb[s])
	var dir := Vector2(_here.x, _here.z) - (a + b) / 2.0
	if dir.length() < far * 0.6: return null
	var from := net.sa[s] if (b - a).dot(dir) > 0.0 else net.sb[s]
	if float(good.call(s, from, 0.0)) <= 0.0: return null
	var m := Mover.new()
	m.path = Path.new(net, s, from, good, beside, cut)
	m.path.reach(100.0)
	if m.path.cum[-1] < 60.0 or _off_way(m.path.at(0.0)) < 3.0: return null
	return m


func _new_car() -> bool:
	var m := _oncoming(290.0, _good_road, _right_lane, 5.0)
	if m == null: return false
	m.top = 11.0 if net.kind[net.sway[m.path.seg]] < 5 else 7.5
	m.speed = m.top
	m.s = 1.0
	var line := TransitLines.along(_places(m.path, 0.0, 120.0), true, _rng.randf()) if _rng.randf() < BUSES else []
	if line:
		m.line = line
		m.long = 12.0
		m.wide = 2.2
		m.s = 6.0
		m.top = minf(m.top, 9.5)
		m.parts.append(Vehicles.node("bus"))
		Vehicles.beam(m.parts[0], "bus")
		Vehicles.sign(m.parts[0], line[0], line[1])
	else:
		var car := Vehicles.pick(_rng.randi_range(0, 99999), true)
		m.parts.append(Vehicles.node(car[0], car[1]))
		Vehicles.beam(m.parts[0], car[0])
	add_child(m.parts[0])
	cars.append(m)
	return true


## Another cyclist, a woman or a man, not seen yet.
func _cyclist(woman: bool) -> Cyclist:
	Cyclist.folder = "light/"
	var c := Cyclist.new("touring" if woman else "steel", "woman" if woman else "man", {
		"hair": {"colors": ["6b4423"]}, "helmet": {"model": "urban" if woman else "vented", "colors": ["f2efe6", "2f3a55", "2f3a55"]},
		"jersey": {"model": "loose" if woman else "short", "colors": ["4f8f7a" if woman else "c8553d", "2f3a55", "ffffff"], "pattern": "plain"},
		"bibs": {"model": "loose" if woman else "shorts", "colors": ["2f3a55", "2f3a55", "ffffff"]}, "gloves": {"model": "none"}})
	Cyclist.folder = ""
	c.show_on_computer("", "")
	add_child(c)
	c.hide()
	return c


## What would make the picture stop for a moment when it first turns up is made while the ride is being prepared: two cyclists, a bus and
## the light of its signs. Some frames long they are drawn below the road.
func _make_ready() -> void:
	if not _spare.is_empty() or not bikes.is_empty(): return
	_ready_things = [_cyclist(false), _cyclist(true), Vehicles.node("bus")]
	_spare.assign(_ready_things.slice(0, 2))
	Vehicles.beam(_ready_things[2], "bus")
	Vehicles.sign(_ready_things[2], "51", Lang.t("Not in service"))
	add_child(_ready_things[2])
	for what: String in Vehicles.CARS.keys() + ["tram_front", "tram_middle", "tram_back", "rail_front", "rail_middle", "rail_back"]:
		Vehicles.mesh(what)
		if ResourceLoader.exists("res://models/vehicles/%s_far.res" % what): Vehicles.mesh(what + "_far")
	_ready_frames = 4


func _show_ready() -> void:
	_ready_frames -= 1
	var camera := get_viewport().get_camera_3d()
	for i in _ready_things.size():
		var n: Node3D = _ready_things[i]
		n.visible = _ready_frames > 0 and camera != null
		if n.visible: n.global_position = camera.global_position - camera.global_basis.z * 12.0 + Vector3(i * 2.0 - 2.0, -7.0, 0)
	if _ready_frames <= 0:
		_ready_things[2].queue_free()
		_ready_things.clear()


func _new_bike() -> bool:
	var m := _oncoming(165.0, _good_ride, _right_edge, 2.0)
	if m == null: return false
	if _spare.is_empty(): _spare.append(_cyclist(bikes.is_empty()))
	m.top = _rng.randf_range(4.6, 7.5)
	m.speed = m.top
	m.s = 1.0
	m.parts.append(_spare.pop_back())
	m.parts[0].show()
	bikes.append(m)
	return true


# --- ships

const LANE := 42.0                      # to the right of the middle
const APART := 1050.0

## Where the middle of the river is `s` metres from its southern end, and which way it flows.
func river_at(s: float) -> Array:
	var i := clampi(_reach.bsearch(s), 1, _reach.size() - 1)
	return [stream[i - 1].lerp(stream[i], clampf((s - _reach[i - 1]) / (_reach[i] - _reach[i - 1]), 0.0, 1.0)), (stream[i] - stream[i - 1]).normalized()]


func _update_ships() -> void:
	if stream.size() < 2: return
	var near := INF
	var at := 0.0
	for i in stream.size():
		var d := Vector2(stream[i].x - _here.x, stream[i].z - _here.z).length()
		if d < near:
			near = d
			at = _reach[i]
	river = 1.0 - smoothstep(170.0, 330.0, near)
	var long := _reach[-1]
	var seen := {}
	if near < 1700.0:
		for k in int(long / APART):
			var down := k % 2 == 0
			var s := fposmod((k + 0.35 * sin(k * 12.9)) * APART + _clock * (4.9 if down else -3.1), long)
			if absf(s - at) > 1900.0 or s < 100.0 or s > long - 100.0: continue
			var a: Vector3 = river_at(s - 30.0)[0]
			var b: Vector3 = river_at(s + 30.0)[0]
			var dir := (b - a).normalized() * (1.0 if down else -1.0)
			var p := (a + b) / 2.0 + Vector3(-dir.z, 0, dir.x) * LANE
			var far := Vector2(p.x - _here.x, p.z - _here.z).length()
			if far > 1700.0: continue
			seen[k] = true
			if not ships.has(k):
				ships[k] = Vehicles.ship(Vehicles.FLEET[k % Vehicles.FLEET.size()], 4.0)
				add_child(ships[k])
			if not loaded.has(Vector2i((Vector2(p.x, p.z) / ChunkBuilder.SIZE).floor())): p.y -= 1.2      # there the river of Horizon shows, a little lower
			ships[k].transform = Transform3D(Basis(Vector3.UP.cross(dir), Vector3.UP, dir), p)
	for k: int in ships.keys():
		if not seen.has(k):
			(ships[k] as Node3D).queue_free()
			ships.erase(k)
