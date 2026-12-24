class_name Roadworks extends RefCounted
## The closed road where a street leaves the map: barriers right across, the round sign, a dug-up road and an excavator.
## The rider comes from +z and looks along -z; y = 0 is the road surface.

const RED := Color("d9202e")
const PALE := Color("f3f4f8")
const SILVER := Color("c9ccd8")
const YELLOW := Color("ffb81f")
const DARK := Color("33374a")
const EARTH := Color("9a7350")
const LONG := 2.0                  # one barrier
const OFF := 3.0                   # metres behind the point where the rider turns

static var _made := {}
static var _lock := Mutex.new()


## `half`: half the width of the road. `drop`: how far the land beyond lies below the road. Takes a tenth of a second and makes
## no mesh, so that it can run on a worker thread: the arrays of one surface.
static func arrays(half: float, drop: float) -> Array:
	var key := Vector2i(roundi(half * 5.0), roundi(drop * 5.0))
	_lock.lock()
	if not _made.has(key):
		_made[key] = Props.merge_arrays(_parts(half, drop))
	var out: Array = _made[key]
	_lock.unlock()
	return out


static func _box(size: Vector3) -> Array:
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var idx := PackedInt32Array()
	for axis in 3:
		for way: float in [-1.0, 1.0]:
			var out := Vector3.ZERO
			out[axis] = way
			var u := Vector3.ZERO
			u[(axis + 1) % 3] = 1.0
			var w := out.cross(u)
			var o := v.size()
			for c: Vector2 in [Vector2(-1, -1), Vector2(-1, 1), Vector2(1, 1), Vector2(1, -1)]:      # clockwise from outside
				v.append((out + u * c.x + w * c.y) * size / 2.0)
				n.append(out)
			idx.append_array([o, o + 1, o + 2, o, o + 2, o + 3])
	return _surface(v, n, idx)


## A round bar along y.
static func _bar(r: float, high: float, sides: int) -> Array:
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var idx := PackedInt32Array()
	for i in sides:
		var a := Vector3(cos(i * TAU / sides), 0, sin(i * TAU / sides))
		var b := Vector3(cos((i + 1) * TAU / sides), 0, sin((i + 1) * TAU / sides))
		var up := Vector3.UP * high / 2.0
		var o := v.size()
		v.append_array([a * r - up, a * r + up, b * r + up, b * r - up, up, a * r + up, b * r + up, -up, a * r - up, b * r - up])
		n.append_array([a, a, b, b, Vector3.UP, Vector3.UP, Vector3.UP, Vector3.DOWN, Vector3.DOWN, Vector3.DOWN])
		idx.append_array([o, o + 2, o + 1, o, o + 3, o + 2, o + 4, o + 5, o + 6, o + 7, o + 9, o + 8])
	return _surface(v, n, idx)


static func _surface(v: PackedVector3Array, n: PackedVector3Array, idx: PackedInt32Array) -> Array:
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = v
	a[Mesh.ARRAY_NORMAL] = n
	a[Mesh.ARRAY_INDEX] = idx
	return a


static func _parts(half: float, drop: float) -> Array:
	var parts := []
	var put := func(size: Vector3, at: Vector3, tone: Color, turn := Basis()) -> void:
		parts.append([_box(size), Transform3D(turn, at), tone])
	var many := maxi(1, ceili((half * 2.0 + 0.6) / (LONG + 0.08)))
	put.call(Vector3(half * 2.0, 0.6, OFF + 0.8), Vector3(0, -0.302, -(OFF + 0.8) / 2.0), Color("8a8c9c"))      # the last of the asphalt
	for i in many:
		var x := (i - (many - 1) / 2.0) * (LONG + 0.08)
		var turn := Basis(Vector3.UP, [0.05, -0.04, 0.02][i % 3])
		_barrier(parts, Transform3D(turn, Vector3(x, 0, -OFF)), many > 1 or half > 1.6)
	if half > 1.6:                 # the sign on its own post
		var x := -half * 0.45
		put.call(Vector3(0.07, 3.1, 0.07), Vector3(x, 1.55, -OFF - 0.45), SILVER)
		_disc(parts, Vector3(x, 2.75, -OFF - 0.40), 0.42)
		put.call(Vector3(0.7, 0.14, 0.4), Vector3(x, 0.07, -OFF - 0.45), DARK)
	else:
		_disc(parts, Vector3(0, 0.72, -OFF + 0.06), 0.33)
	# the hole, what came out of it, and the machine
	var y := -drop
	var wide := maxf(half, 1.6)
	parts.append([Shape.skin_arrays(Props._blob_rings(Vector3.ZERO, Vector3(wide * 1.05, 0.34, 3.6), 0.25, 0.9, 3)), Transform3D(Basis(), Vector3(0, y, -OFF - 5.2)), EARTH.lightened(0.12)])
	parts.append([Shape.skin_arrays(Props._blob_rings(Vector3.ZERO, Vector3(wide * 0.62, 0.12, 1.3), 0.2, 1.1, 5)), Transform3D(Basis(), Vector3(-wide * 0.15, y + 0.26, -OFF - 3.6)), EARTH.darkened(0.42)])
	parts.append([Shape.skin_arrays(Props._blob_rings(Vector3.ZERO, Vector3(1.5, 1.35, 1.4), 0.3, 1.2, 8)), Transform3D(Basis(), Vector3(-wide * 0.75, y, -OFF - 6.6)), EARTH])
	for k in 3:                    # pipes waiting to be laid
		parts.append([_bar(0.17, 2.4, 12), Transform3D(Basis(Vector3.BACK, PI / 2.0), Vector3(wide * 0.45, y + [0.42, 0.42, 0.71][k], -OFF - 2.0 - [0.0, 0.36, 0.18][k])), Color("e0703a")])
	_excavator(parts, Transform3D(Basis(Vector3.UP, 0.55).scaled(Vector3.ONE * (0.8 if half < 2.0 else 1.0)), Vector3(wide * 0.4, y + 0.25, -OFF - 7.2)))
	return parts


static func _barrier(parts: Array, t: Transform3D, lamps_wide: bool) -> void:
	var put := func(size: Vector3, at: Vector3, tone: Color, turn := Basis()) -> void:
		parts.append([_box(size), t * Transform3D(turn, at), tone])
	for s: float in [-1.0, 1.0]:
		put.call(Vector3(0.06, 1.08, 0.06), Vector3(s * (LONG / 2.0 - 0.03), 0.6, 0), PALE)
		put.call(Vector3(0.22, 0.1, 0.75), Vector3(s * (LONG / 2.0 - 0.18), 0.05, 0), DARK)
	for k in 9:                    # the red and white boards
		put.call(Vector3(LONG / 9.0, 0.27, 0.05), Vector3((k - 4) * LONG / 9.0, 0.96, 0.0), RED if k % 2 == 0 else PALE)
		put.call(Vector3(LONG / 9.0, 0.11, 0.05), Vector3((k - 4) * LONG / 9.0, 0.22, 0.0), RED if k % 2 == 1 else PALE)
	for y: float in [1.12, 0.79, 0.31]:
		put.call(Vector3(LONG, 0.05, 0.06), Vector3(0, y, 0), PALE)
	for k in 11:
		put.call(Vector3(0.055, 0.46, 0.035), Vector3((k - 5) * LONG / 11.5, 0.55, 0), PALE)
	for x: float in [-0.72, 0.72] if lamps_wide else [-0.82, -0.41, 0.0, 0.41, 0.82]:
		put.call(Vector3(0.15, 0.14, 0.11), Vector3(x, 1.2, 0), RED.darkened(0.12))
		_disc(parts, t * Vector3(x, 1.36, 0.02), 0.115, Color("ff3b3b"), Color("a3121f"))


## A round plate that faces the rider.
static func _disc(parts: Array, at: Vector3, r: float, inner := PALE, rim := RED) -> void:
	for ring: Array in [[r, 0.05, rim, 0.0], [r * 0.72, 0.03, inner, 0.02]]:
		parts.append([_bar(ring[0], ring[1], 24), Transform3D(Basis(Vector3.RIGHT, PI / 2.0), at + Vector3(0, 0, ring[3])), ring[2]])


static func _excavator(parts: Array, t: Transform3D) -> void:
	var put := func(size: Vector3, at: Vector3, tone: Color, tilt := 0.0, round := 0.1) -> void:
		parts.append([Shape.skin_arrays(Shape.soft_rings(size, round)), t * Transform3D(Basis(Vector3.RIGHT, tilt), at), tone])
	for s: float in [-1.0, 1.0]:
		put.call(Vector3(0.42, 0.62, 2.6), Vector3(s * 0.78, 0.31, 0), DARK, 0.0, 0.4)
	put.call(Vector3(1.0, 0.3, 1.2), Vector3(0, 0.55, 0), DARK)
	put.call(Vector3(1.9, 0.75, 2.2), Vector3(0, 1.05, -0.25), YELLOW)
	put.call(Vector3(1.7, 0.6, 0.6), Vector3(0, 1.1, -1.35), DARK.lightened(0.15))
	put.call(Vector3(0.85, 1.25, 1.15), Vector3(-0.48, 1.95, 0.2), YELLOW)
	put.call(Vector3(0.9, 0.62, 0.95), Vector3(-0.48, 2.08, 0.26), Color("8fd0ee"))
	put.call(Vector3(0.28, 2.5, 0.34), Vector3(0.42, 2.25, 1.2), YELLOW, 0.75)          # boom, arm and bucket
	put.call(Vector3(0.22, 1.9, 0.26), Vector3(0.42, 2.35, 2.35), YELLOW.darkened(0.08), -0.35)
	put.call(Vector3(0.7, 0.55, 0.55), Vector3(0.42, 1.35, 2.75), DARK, 0.4, 0.25)
