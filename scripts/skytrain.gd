class_name SkyTrain
## The hanging railway at Düsseldorf airport: steel beams on posts, and two trains that wait on the way.
## The course comes from the map (tools/build_skytrain.py); posts, heights and trains are estimated.

const FILE := "res://city/map/skytrain.json"
const BEAM := Color("c9ced8")
const UNDER := Color("8f95a5")
const POST := Color("b3b9c6")
const EVERY := 30.0               # metres between posts
const TRAINS := [Vector2(51.28655, 6.78295), Vector2(51.27855, 6.76930)]

static var _lines: Array[PackedVector3Array] = []
static var _loaded := false
static var _lock := Mutex.new()


static func lines() -> Array[PackedVector3Array]:
	_lock.lock()
	if not _loaded:
		_loaded = true
		var raw: Variant = JSON.parse_string(FileAccess.get_file_as_string(FILE)) if FileAccess.file_exists(FILE) else null
		if raw is Array:
			for l: Array in raw:
				var line := PackedVector3Array()
				for i in range(0, l.size() - 2, 3):
					line.append(Vector3(float(l[i]), float(l[i + 1]), float(l[i + 2])))
				_lines.append(line)
	_lock.unlock()
	return _lines


## Adds what stands in the box to the triangles of Trams.build; height gives the ground at x, z inside it.
static func add(solid: Array, net: Streets, box: Rect2, o: Vector3, height: Callable) -> void:
	for line in lines():
		var gone := EVERY / 2.0
		for i in range(1, line.size()):
			var p := line[i - 1]
			var q := line[i]
			var m := (p + q) / 2.0
			var long := p.distance_to(q)
			gone += long
			if not box.has_point(Vector2(m.x, m.z)) or long < 0.05:
				if gone >= EVERY: gone -= EVERY
				continue
			var t := (q - p) / long
			var n := Vector3(-t.z, 0, t.x).normalized()
			var u := p - o - t * 0.04
			var v := q - o + t * 0.04
			for side: float in [-1.0, 1.0]:      # a box open below: two walls and a lid with a rib along each side
				var e := n * 0.48 * side
				Trams.quad(solid, u + e, v + e, v + e + Vector3.UP * 1.25, u + e + Vector3.UP * 1.25, n * side, BEAM)
				Trams.beam(solid, u + e * 1.12 + Vector3.UP * 0.06, v + e * 1.12 + Vector3.UP * 0.06, 0.07, UNDER)
			Trams.quad(solid, u - n * 0.48 + Vector3.UP * 1.25, v - n * 0.48 + Vector3.UP * 1.25, v + n * 0.48 + Vector3.UP * 1.25, u + n * 0.48 + Vector3.UP * 1.25, Vector3.UP, BEAM)
			Trams.quad(solid, u - n * 0.48, v - n * 0.48, v + n * 0.48, u + n * 0.48, Vector3.DOWN, UNDER)
			if gone < EVERY:
				continue
			gone -= EVERY
			_post(solid, net, m, n, o, height)
	for place: Vector2 in TRAINS:
		_train(solid, Landmarks.to_city(place.x, place.y), box, o)


## A post beside the beam with an arm over it, on the side where nobody rides.
static func _post(solid: Array, net: Streets, m: Vector3, n: Vector3, o: Vector3, height: Callable) -> void:
	for x: float in [2.6, -2.6, 4.2, -4.2]:
		var foot := m + n * x
		if net.room(Vector2(foot.x, foot.z)) < 1.4:
			continue
		var f := foot - o
		f.y = float(height.call(f.x, f.z)) - 0.4
		var top := Vector3(f.x, m.y - o.y + 1.75, f.z)
		var over := m - o + Vector3.UP * 1.55
		if top.y - f.y < 3.0:
			return
		Trams.beam(solid, f, top, 0.30, POST)
		Trams.beam(solid, top + Vector3.DOWN * 0.2, over - n * signf(x) * 0.5, 0.24, POST)
		return


## Two cabins under the nearest beam.
static func _train(solid: Array, at: Vector2, box: Rect2, o: Vector3) -> void:
	if not box.has_point(at):
		return
	var best := 30.0
	var spot := Vector3.ZERO
	var t := Vector3.ZERO
	for line in lines():
		for i in range(1, line.size()):
			var a := line[i - 1]
			var b := line[i]
			var c := Geometry2D.get_closest_point_to_segment(at, Vector2(a.x, a.z), Vector2(b.x, b.z))
			if c.distance_to(at) < best:
				best = c.distance_to(at)
				spot = Vector3(c.x, (a.y + b.y) / 2.0, c.y) - o
				t = Vector3(b.x - a.x, 0, b.z - a.z).normalized()
	if t == Vector3.ZERO:
		return
	var n := Vector3(-t.z, 0, t.x)
	for k: float in [-4.8, 4.8]:
		var mid := spot + t * k + Vector3.DOWN * 0.35
		for w: float in [-3.0, 3.0]:
			Trams.beam(solid, mid + t * w, mid + t * w + Vector3.UP * 0.5, 0.22, Color("5b6072"))
		var rows := [[0.0, 0.5, Color("e9edf4")], [0.5, 1.6, Color("2f4a78")], [1.6, 2.0, Color("d8414a")], [2.0, 2.7, Color("e9edf4")]]
		for r: Array in rows:
			var y0: float = r[0]
			var y1: float = r[1]
			var tone: Color = r[2]
			for side: float in [-1.0, 1.0]:
				var e := n * 1.12 * side
				Trams.quad(solid, mid + e - t * 4.5 + Vector3.DOWN * y1, mid + e + t * 4.5 + Vector3.DOWN * y1, mid + e + t * 4.5 + Vector3.DOWN * y0, mid + e - t * 4.5 + Vector3.DOWN * y0, n * side, tone)
				var f := t * 4.5 * side
				Trams.quad(solid, mid + f - n * 1.12 + Vector3.DOWN * y1, mid + f + n * 1.12 + Vector3.DOWN * y1, mid + f + n * 1.12 + Vector3.DOWN * y0, mid + f - n * 1.12 + Vector3.DOWN * y0, t * side, tone)
		Trams.quad(solid, mid - n * 1.12 - t * 4.5, mid + n * 1.12 - t * 4.5, mid + n * 1.12 + t * 4.5, mid - n * 1.12 + t * 4.5, Vector3.UP, Color("cfd4de"))
		var low := Vector3.DOWN * 2.7
		Trams.quad(solid, mid - n * 1.12 - t * 4.5 + low, mid + n * 1.12 - t * 4.5 + low, mid + n * 1.12 + t * 4.5 + low, mid - n * 1.12 + t * 4.5 + low, Vector3.DOWN, Color("8f95a5"))
