class_name ShoreModels extends RefCounted
## Simple models for Shore: front towards +z, y = 0 at the ground or the water line. White parts take the colour of each one.

const DARK := Color("2b3444")
const GLASS := Color("35506c")
const TYRE := Color("26282e")
const PALE := Color("f4f5f2")
const STEEL := Color("9aa1ad")
const WOOD := Color("b08050")


static func make(what: String, k: Furniture.Kit) -> void:
	match what:
		"car": _car(k)
		"trim": _car_trim(k)
		"trailer": _trailer(k)
		"container": _container(k)
		"sailboat": _sailboat(k)
		"motorboat": _motorboat(k)
		"barge": _barge(k)
		"ship": _ship(k)
		"ferry": _ferry(k)
		"caravan": _caravan(k)
		"tent": _tent(k)
		"bush": _bush(k)
		"fruit": _fruit(k)
		"goal": _goal(k)
		"net": _net(k)
		"plane": _plane(k)
		"crane": _crane(k)
		"ferrysign": _sign(k)
		"scraper": _scraper(k)
		"pylon": _pylon(k)
		"halt": _halt(k)
		"wake": _wake(k)
		"tram_front": _tram(k, 1.0)
		"tram_middle": _tram(k, 0.0)
		"tram_back": _tram(k, -1.0)


## Where wires hang: across and up, in heights of the pylon.
const ARMS: Array[Vector2] = [Vector2(-0.23, 0.6), Vector2(-0.12, 0.6), Vector2(0.12, 0.6), Vector2(0.23, 0.6), Vector2(-0.15, 0.78), Vector2(0.15, 0.78), Vector2(0, 1.0)]


## A lattice pylon, 30 m tall: Shore scales it.
static func _pylon(k: Furniture.Kit) -> void:
	var steel := Color("8f9aa3")
	var wide := func(y: float) -> float: return lerpf(2.6, 0.75, minf(y / 19.0, 1.0)) if y < 19.0 else lerpf(0.75, 0.12, (y - 19.0) / 11.0)
	var levels := [-0.5, 5.0, 9.5, 13.0, 16.0, 19.0, 22.0, 24.6, 27.0, 30.0]
	for i in levels.size() - 1:
		var y0: float = levels[i]
		var y1: float = levels[i + 1]
		var a: float = wide.call(maxf(y0, 0.0))
		var b: float = wide.call(y1)
		for c: Vector2 in [Vector2(1, 1), Vector2(1, -1), Vector2(-1, -1), Vector2(-1, 1)]:
			var d := Vector2(c.y, -c.x)
			k.beam(Vector3(c.x * a, y0, c.y * a), Vector3(c.x * b, y1, c.y * b), 0.2, 0.2, steel)
			if i < 8:
				k.beam(Vector3(c.x * a, y0, c.y * a), Vector3(d.x * b, y1, d.y * b), 0.1, 0.1, steel)
				if i % 2 == 0:
					k.beam(Vector3(d.x * a, y0, d.y * a), Vector3(c.x * b, y1, c.y * b), 0.1, 0.1, steel)
	for arm: Vector2 in [Vector2(6.9, 19.2), Vector2(4.5, 24.6)]:
		for s: float in [-1.0, 1.0]:
			var tip := Vector3(arm.x * s, arm.y, 0)
			for z: float in [-0.6, 0.6]:
				k.beam(Vector3(0.5 * s, arm.y, z), tip, 0.16, 0.16, steel)
				k.beam(Vector3(0.4 * s, arm.y + 1.7, z), tip, 0.12, 0.12, steel)
			for t: float in [0.35, 0.65]:
				k.beam(Vector3(0.5 * s, arm.y, 0).lerp(tip, t), Vector3(0.4 * s, arm.y + 1.7, 0).lerp(tip, t), 0.1, 0.1, steel)
	for a in ARMS:
		if a.x != 0.0:
			k.beam(Vector3(a.x * 30.0, a.y * 30.0 + 1.2, 0), Vector3(a.x * 30.0, a.y * 30.0, 0), 0.16, 0.16, Color("7d4a35"))


## On a platform: name board, bench, bin.
static func _halt(k: Furniture.Kit) -> void:
	for z: float in [-1.3, 1.3]:
		_box(k, 0, 0, z, 0.1, 2.7, 0.1, STEEL)
	_box(k, 0, 2.0, 0, 0.08, 0.75, 3.0, Color("1c3f94"))
	for s: float in [-1.0, 1.0]:
		_box(k, 0.045 * s, 2.28, 0, 0.01, 0.2, 2.1, PALE)
	_box(k, 0, 0.42, 6.0, 0.5, 0.07, 2.4, Color("7d8794"))
	_box(k, 0, 0.49, 6.0, 0.06, 0.45, 2.4, Color("7d8794"))
	for z: float in [5.1, 6.9]:
		_box(k, 0, 0, z, 0.4, 0.42, 0.08, STEEL)
	_box(k, 0, 0, 8.2, 0.4, 0.95, 0.4, Color("4e5666"))


static func _box(k: Furniture.Kit, x: float, y: float, z: float, w: float, h: float, l: float, c: Color, turn := 0.0) -> void:
	k.box(Transform3D(Basis(Vector3.UP, turn), Vector3(x, y + h / 2.0, z)), Vector3(w, h, l), c)


## A block that is narrower at the top: [half width, back, front] below and above.
static func _loft(k: Furniture.Kit, y0: float, y1: float, low: Vector3, high: Vector3, sides: Color, top: Color) -> void:
	var a: Array[Vector3] = [Vector3(-low.x, y0, low.y), Vector3(low.x, y0, low.y), Vector3(low.x, y0, low.z), Vector3(-low.x, y0, low.z)]
	var b: Array[Vector3] = [Vector3(-high.x, y1, high.y), Vector3(high.x, y1, high.y), Vector3(high.x, y1, high.z), Vector3(-high.x, y1, high.z)]
	for i in 4:
		var j := (i + 1) % 4
		var q: Array[Vector3] = [a[i], a[j], b[j], b[i]]
		k.face(q, ((a[i] + a[j]) / 2.0 - (a[0] + a[2]) / 2.0) * Vector3(1, 0, 1), sides)
	k.face(b, Vector3.UP, top)


## A ship's body: outline seen from above, wider at the deck than at the water.
static func _hull(k: Furniture.Kit, long: float, wide: float, free: float, bow: float, tone: Color, deck: Color, blunt := 0.0) -> void:
	var h := long / 2.0
	var w := wide / 2.0
	var line := [Vector2(-w * 0.86, -h), Vector2(w * 0.86, -h), Vector2(w, -h + bow * 0.5), Vector2(w, h - bow), Vector2(w * maxf(0.62, blunt), h - bow * 0.35), Vector2(w * blunt, h), Vector2(-w * blunt, h), Vector2(-w * maxf(0.62, blunt), h - bow * 0.35), Vector2(-w, h - bow), Vector2(-w, -h + bow * 0.5)]
	if blunt == 0.0:
		line.remove_at(6)
	var top: Array[Vector3] = []
	var low: Array[Vector3] = []
	for p: Vector2 in line:
		var rise := maxf(0.0, (p.y - h + bow) / bow) * free * 0.35
		top.append(Vector3(p.x, free + rise, p.y))
		low.append(Vector3(p.x * 0.86, -0.4, p.y - (0.0 if p.y < h - bow else bow * 0.18)))
	for i in top.size():
		var j := (i + 1) % top.size()
		var q: Array[Vector3] = [low[i], low[j], top[j], top[i]]
		k.face(q, Vector3(top[i].z - top[j].z, 0, top[j].x - top[i].x) * -1.0 if ((top[i] + top[j]) * Vector3(1, 0, 1)).dot(Vector3(top[i].z - top[j].z, 0, top[j].x - top[i].x)) < 0.0 else Vector3(top[i].z - top[j].z, 0, top[j].x - top[i].x), tone)
	k.face(top, Vector3.UP, deck)


static func _wheel(k: Furniture.Kit, x: float, z: float, r: float) -> void:
	for s: float in [-1.0, 1.0]:
		k.disc(Transform3D(Basis(Vector3.UP, PI / 2.0 * s), Vector3(x * s, r, z)), r, 8, TYRE)
		k.disc(Transform3D(Basis(Vector3.UP, PI / 2.0 * s), Vector3((x + 0.01) * s, r, z)), r * 0.55, 6, Color("aeb3bb"))


## The painted body. Glass, wheels and lights are a model of their own, for they do not take the colour of the car.
static func _car(k: Furniture.Kit) -> void:
	_loft(k, 0.28, 0.62, Vector3(0.84, -2.1, 2.1), Vector3(0.88, -2.16, 2.16), Color.WHITE, Color.WHITE)
	_loft(k, 0.62, 0.92, Vector3(0.88, -2.16, 2.16), Vector3(0.80, -2.08, 1.98), Color.WHITE, Color.WHITE)
	_loft(k, 0.92, 1.43, Vector3(0.78, -1.86, 1.02), Vector3(0.62, -1.42, 0.28), Color.WHITE, Color.WHITE)
	for s: float in [-1.0, 1.0]:
		_box(k, s * 0.90, 0.95, 0.72, 0.16, 0.11, 0.10, Color.WHITE)      # mirrors


static func _car_trim(k: Furniture.Kit) -> void:
	_box(k, 0, 0.18, 0, 1.6, 0.14, 4.0, TYRE)
	for z: float in [-1.32, 1.32]:
		_wheel(k, 0.885, z, 0.32)
	# a pane on the cabin: along its side or end from u0 to u1, up from v0 to v1
	var low := [Vector3(-0.78, 0.92, -1.86), Vector3(0.78, 0.92, -1.86), Vector3(0.78, 0.92, 1.02), Vector3(-0.78, 0.92, 1.02)]
	var high := [Vector3(-0.62, 1.43, -1.42), Vector3(0.62, 1.43, -1.42), Vector3(0.62, 1.43, 0.28), Vector3(-0.62, 1.43, 0.28)]
	var pane := func(side: int, u0: float, u1: float, v0: float, v1: float, lean: float, off: float, c: Color) -> void:
		var i := side
		var j := (side + 1) % 4
		var out: Vector3 = ((low[i] + low[j]) / 2.0 - Vector3(0, 0.92, -0.42)).normalized() * off
		var q: Array[Vector3] = []
		for p: Vector2 in [Vector2(u0, v0), Vector2(u1, v0), Vector2(u1 + lean, v1), Vector2(u0 + lean, v1)]:
			q.append((low[i] as Vector3).lerp(low[j], p.x).lerp((high[i] as Vector3).lerp(high[j], p.x), p.y) + out + Vector3.UP * 0.004)
		k.face(q, out, c)
	var shine := Color("8fb4d6")
	for side: int in [0, 2]:           # rear window and windscreen
		pane.call(side, 0.07, 0.93, 0.10, 0.90, 0.0, 0.012, GLASS)
		pane.call(side, 0.24, 0.34, 0.10, 0.90, 0.12, 0.022, shine)
	for side: int in [1, 3]:
		for w: Array in [[0.12, 0.47], [0.52, 0.90]]:
			pane.call(side, w[0], w[1], 0.10, 0.88, 0.0, 0.012, GLASS)
		pane.call(side, 0.60, 0.66, 0.10, 0.88, 0.06, 0.022, shine)
	for s: float in [-1.0, 1.0]:
		_box(k, s * 0.62, 0.62, 2.12, 0.34, 0.14, 0.09, Color("fffbe0"))
		_box(k, s * 0.66, 0.64, -2.13, 0.26, 0.18, 0.09, Color("d8262a"))
	for z: float in [-1.0, 1.0]:       # bumpers and number plates
		_box(k, 0, 0.30, z * 2.12, 1.66, 0.16, 0.10, Color("3a3f4a"))
		_box(k, 0, 0.44, z * 2.14, 0.50, 0.12, 0.08, PALE)


static func _trailer(k: Furniture.Kit) -> void:
	_box(k, 0, 1.15, 0, 2.5, 2.8, 13.2, Color.WHITE)
	_box(k, 0, 0.95, 0, 2.3, 0.2, 13.0, DARK)
	for z: float in [-5.0, -3.7, -2.4]:
		_wheel(k, 1.2, z, 0.5)
	for x: float in [-0.7, 0.7]:
		_box(k, x, 0, 4.2, 0.14, 1.0, 0.14, STEEL)


static func _container(k: Furniture.Kit) -> void:
	_box(k, 0, 0, 0, 2.44, 2.6, 12.2, Color.WHITE)
	for s: float in [-1.0, 1.0]:
		for i in 10:                   # ribs
			_box(k, s * 1.23, 0.2, -5.4 + i * 1.2, 0.05, 2.2, 0.35, Color(0.84, 0.84, 0.84))


static func _sailboat(k: Furniture.Kit) -> void:
	_hull(k, 8.0, 2.6, 0.85, 3.4, PALE, Color("cdb48c"))
	_box(k, 0, -0.1, 0, 2.62, 0.28, 3.0, Color("2f5f9a"))
	_loft(k, 0.85, 1.35, Vector3(0.8, -1.2, 1.9), Vector3(0.62, -1.0, 1.2), GLASS, PALE)
	k.lathe(Transform3D(), [Vector2(0.07, 0.8), Vector2(0.05, 10.6), Vector2(0, 10.7)] as Array[Vector2], 5, [Color("dfe3e8")] as Array[Color])
	k.beam(Vector3(0, 1.9, 0), Vector3(0, 1.85, -3.4), 0.1, 0.1, Color("dfe3e8"))
	k.beam(Vector3(0, 2.02, -0.2), Vector3(0, 1.98, -3.2), 0.24, 0.24, Color("3f68a5"))      # the sail, furled
	for l: Array in [[Vector3(0, 10.5, 0), Vector3(0, 1.0, 3.9)], [Vector3(0, 10.5, 0), Vector3(0, 0.9, -3.9)]]:
		k.beam(l[0], l[1], 0.025, 0.025, STEEL)


static func _motorboat(k: Furniture.Kit) -> void:
	_hull(k, 8.0, 2.9, 1.0, 3.2, PALE, Color("d8d2c4"))
	_box(k, 0, -0.1, -1.0, 2.92, 0.3, 4.6, Color("28466f"))
	_loft(k, 1.0, 1.95, Vector3(1.05, -1.8, 1.7), Vector3(0.85, -1.6, 0.5), GLASS, PALE)
	_box(k, 0, 1.95, -0.7, 1.9, 0.1, 2.4, PALE)
	_box(k, 0, 1.0, -3.1, 1.8, 0.45, 0.6, Color("3f68a5"))


static func _barge(k: Furniture.Kit) -> void:
	_hull(k, 80.0, 9.5, 1.5, 9.0, Color("33424f"), Color("7d8288"), 0.55)
	_box(k, 0, -0.1, 0, 9.0, 0.5, 66.0, Color("8c3f36"))
	_box(k, 0, 1.5, 6.0, 7.8, 1.0, 56.0, Color("9aa29f"))
	for i in 9:                        # hatches
		_box(k, 0, 2.5, -19.5 + i * 6.3, 7.9, 0.16, 5.7, Color("b9beb9") if i % 2 else Color("a9b0ac"))
	_box(k, 0, 1.5, -30.5, 7.4, 2.4, 11.0, PALE)
	_box(k, 0, 3.9, -28.0, 5.4, 2.2, 4.6, PALE)
	_box(k, 0, 4.7, -28.0, 5.5, 0.95, 4.7, GLASS)
	_box(k, 0, 6.1, -28.0, 6.0, 0.18, 5.4, Color("3e6a9c"))
	for s: float in [-1.0, 1.0]:
		for i in 4:
			_box(k, s * 3.72, 2.3, -26.6 - i * 2.6, 0.06, 0.8, 1.1, GLASS)
	k.lathe(Transform3D(Basis(), Vector3(0, 0, -34.0)), [Vector2(0.08, 3.9), Vector2(0.06, 9.0), Vector2(0, 9.1)] as Array[Vector2], 5, [PALE] as Array[Color])
	_box(k, 0, 1.6, 36.2, 2.0, 0.7, 1.6, Color("3e6a9c"))


static func _ship(k: Furniture.Kit) -> void:
	_hull(k, 84.0, 11.0, 1.7, 9.0, PALE, Color("c9b48f"), 0.25)
	_box(k, 0, -0.1, -1.0, 10.2, 0.5, 70.0, Color("28466f"))
	for deck in 2:
		var y := 1.7 + deck * 2.8
		var long := 66.0 - deck * 10.0
		_box(k, 0, y, -3.0 - deck * 2.0, 10.0 - deck * 0.8, 2.6, long, PALE)
		_box(k, 0, y + 0.7, -3.0 - deck * 2.0, 10.1 - deck * 0.8, 1.4, long - 1.6, GLASS)
		for i in int(long / 4.0):          # posts between the windows
			_box(k, 0, y + 0.65, -3.0 - deck * 2.0 - long / 2.0 + 2.0 + i * 4.0, 10.2 - deck * 0.8, 1.5, 0.35, PALE)
		_box(k, 0, y + 2.6, -3.0 - deck * 2.0, 10.6 - deck * 0.8, 0.2, long + 1.0, Color("e7e3d8"))
	_box(k, 0, 7.3, 16.0, 5.0, 2.2, 5.0, PALE)
	_box(k, 0, 8.0, 16.0, 5.1, 1.0, 5.1, GLASS)
	for i in 8:                        # sun shades on the top deck
		_box(k, 2.2 * (i % 2 * 2 - 1), 9.0, -24.0 + i * 4.0, 2.6, 0.1, 2.6, Color("c8433f") if i % 3 else PALE)
		_box(k, 2.2 * (i % 2 * 2 - 1), 7.3, -24.0 + i * 4.0, 0.08, 1.8, 0.08, STEEL)
	k.lathe(Transform3D(Basis(), Vector3(0, 0, 40.0)), [Vector2(0.06, 1.7), Vector2(0.05, 6.4), Vector2(0, 6.5)] as Array[Vector2], 5, [PALE] as Array[Color])


## Foam along a moving ship: two lines from the bow and the churned water behind it.
static func _wake(k: Furniture.Kit) -> void:
	var foam := Color("dff1fa")
	for s: float in [-1.0, 1.0]:
		var side: Array[Vector3] = [Vector3(s * 3.0, 0.05, 41.5), Vector3(s * 6.4, 0.05, 30.0), Vector3(s * 13.0, 0.05, -14.0), Vector3(s * 6.0, 0.05, 31.0)]
		k.face(side, Vector3.UP, foam)
		var tail: Array[Vector3] = [Vector3(s * 1.0, 0.05, -39.0), Vector3(s * 3.8, 0.05, -40.0), Vector3(s * 8.5, 0.05, -118.0), Vector3(s * 5.2, 0.05, -84.0)]
		k.face(tail, Vector3.UP, foam)


## One of the three parts of a low-floor tram, TRAM long: the driver looks out at the end `cab` (1 front, -1 back, 0 none).
const TRAM := 9.6
const PANE := Color("35506d")         # lit after dark, see World.tram_mat

static func _tram(k: Furniture.Kit, cab: float) -> void:
	var h := TRAM / 2.0 - 0.18
	var red := Color("d3302f")
	var body := func(y0: float, y1: float, w0: float, w1: float, nose0: float, nose1: float, c: Color, grow := 0.0) -> void:
		var ring := func(y: float, w: float, nose: float) -> Array[Vector3]:
			var a := h + grow - (nose if cab < 0.0 else 0.0)
			var b := h + grow - (nose if cab > 0.0 else 0.0)
			var na := 0.62 if cab < 0.0 else 1.0
			var nb := 0.62 if cab > 0.0 else 1.0
			return [Vector3(-w * na, y, -a), Vector3(w * na, y, -a), Vector3(w, y, -a + (1.0 if cab < 0.0 else 0.01)), Vector3(w, y, b - (1.0 if cab > 0.0 else 0.01)),
				Vector3(w * nb, y, b), Vector3(-w * nb, y, b), Vector3(-w, y, b - (1.0 if cab > 0.0 else 0.01)), Vector3(-w, y, -a + (1.0 if cab < 0.0 else 0.01))]
		var low: Array[Vector3] = ring.call(y0, w0, nose0)
		var top: Array[Vector3] = ring.call(y1, w1, nose1)
		for i in 8:
			var j := (i + 1) % 8
			var q: Array[Vector3] = [low[i], low[j], top[j], top[i]]
			k.face(q, (low[i] + low[j]) * Vector3(1, 0, 1), c)
		k.face(top, Vector3.UP, c)
	body.call(0.22, 0.55, 1.14, 1.20, 0.10, 0.0, Color("4a505c"))
	body.call(0.55, 1.20, 1.20, 1.20, 0.0, 0.05, PALE)
	body.call(1.02, 1.20, 1.21, 1.21, 0.04, 0.05, red, 0.01)
	body.call(1.20, 2.55, 1.19, 1.14, 0.05, 0.75, PANE)
	body.call(2.55, 3.05, 1.15, 1.02, 0.72, 1.05, PALE)
	_box(k, 0, 3.05, 0, 1.5, 0.28, TRAM * 0.5, Color("aab0b8"))
	for s: float in [-1.0, 1.0]:
		for i in 5:                        # posts between the windows, and two doors
			_box(k, s * 1.165, 1.20, -3.2 + i * 1.6, 0.07, 1.36, 0.13, PALE)
		for z: float in ([-2.4, 0.8] if cab != 0.0 else [0.0]):
			_box(k, s * 1.17, 0.42, z, 0.08, 2.06, 1.24, red)
			_box(k, s * 1.185, 0.95, z, 0.08, 1.38, 0.98, PANE)
			_box(k, s * 1.19, 0.42, z, 0.09, 2.02, 0.05, DARK)
	if cab != 0.0:
		for s: float in [-1.0, 1.0]:
			_box(k, s * 0.56, 0.72, cab * (h - 0.02), 0.26, 0.15, 0.10, Furniture.BULB if cab > 0.0 else Color("d8262a"))
		_box(k, 0, 2.20, cab * (h - 0.48), 0.95, 0.24, 0.12, Color("ffcc1f"))
	else:                                  # the pantograph
		for s: float in [-1.0, 1.0]:
			k.beam(Vector3(s * 0.45, 3.3, -0.9), Vector3(s * 0.30, 4.3, 0.4), 0.06, 0.06, DARK)
			k.beam(Vector3(s * 0.30, 4.3, 0.4), Vector3(s * 0.45, 5.42, -0.4), 0.05, 0.05, DARK)
		_box(k, 0, 5.40, -0.4, 1.7, 0.07, 0.10, DARK)
	for e: float in [-1.0, 1.0]:           # bellows towards the next part
		if e != cab: _box(k, 0, 0.45, e * (h + 0.12), 2.1, 2.45, 0.42, DARK)


## The Kaiserswerth ferry: a flat deck for a few cars, ramps at both ends, the bridge on one side.
static func _ferry(k: Furniture.Kit) -> void:
	_box(k, 0, -0.5, 0, 9.4, 1.6, 27.0, Color("28466f"))
	_box(k, 0, 1.02, 0, 9.2, 0.1, 27.0, Color("8b8f97"))
	for s: float in [-1.0, 1.0]:
		k.box(Transform3D(Basis(Vector3.RIGHT, 0.09 * s), Vector3(0, 0.78, 16.2 * s)), Vector3(6.4, 0.25, 5.6), Color("a2a6ad"))
		_box(k, s * 4.55, 1.1, 0, 0.18, 1.0, 26.0, PALE)
		for e: float in [-1.0, 1.0]:
			k.beam(Vector3(3.4 * s, 1.0, 13.4 * e), Vector3(3.4 * s, 1.75, 18.4 * e), 0.14, 0.14, Color("d8302c"))
			_box(k, s * 3.4, 1.0, 13.4 * e, 0.2, 2.6, 0.2, Color("d8302c"))
	_box(k, 3.75, 1.1, 0, 1.5, 2.5, 9.0, PALE)
	_box(k, 3.2, 3.6, 0, 2.9, 2.3, 3.6, PALE)
	_box(k, 3.2, 4.4, 0, 3.0, 1.0, 3.7, GLASS)
	_box(k, 3.2, 5.9, 0, 3.4, 0.16, 4.2, Color("28466f"))
	k.lathe(Transform3D(Basis(), Vector3(3.2, 0, 0)), [Vector2(0.06, 6.0), Vector2(0.05, 9.0), Vector2(0, 9.1)] as Array[Vector2], 5, [PALE] as Array[Color])
	for z: float in [-5.5, 0.5]:       # two cars wait on deck
		var c := Color("c8433f") if z > 0.0 else Color("c3c7cf")
		_box(k, -1.6, 1.4, z, 1.75, 0.6, 4.2, c)
		_box(k, -1.6, 2.0, z - 0.25, 1.5, 0.5, 2.2, GLASS)
		_box(k, -1.6, 2.5, z - 0.3, 1.4, 0.05, 1.8, c)


static func _caravan(k: Furniture.Kit) -> void:
	_box(k, 0, 0.45, -0.3, 2.3, 2.1, 5.2, Color.WHITE)
	_loft(k, 0.6, 2.4, Vector3(1.15, 2.3, 2.75), Vector3(1.12, 2.3, 2.4), Color.WHITE, Color.WHITE)
	_box(k, 0, 0.95, -0.3, 2.33, 0.16, 5.2, Color("b58a5a"))
	_wheel(k, 1.16, -0.4, 0.34)
	for s: float in [-1.0, 1.0]:
		_box(k, s * 1.16, 1.4, 1.0, 0.04, 0.65, 1.1, GLASS)
	_box(k, 1.16, 0.6, -0.9, 0.05, 1.75, 0.65, Color("dcd8cc"))
	k.beam(Vector3(0, 0.5, 2.3), Vector3(0, 0.45, 3.7), 0.12, 0.1, STEEL)
	k.box(Transform3D(Basis(Vector3.BACK, -0.16), Vector3(2.35, 2.25, -0.4)), Vector3(2.4, 0.05, 3.4), Color("7f9f86"))      # an awning
	for z: float in [-2.0, 1.2]:
		k.beam(Vector3(3.45, 0, z), Vector3(3.45, 2.05, z), 0.05, 0.05, STEEL)


static func _tent(k: Furniture.Kit) -> void:
	k.prism([Vector2(-1.5, 0), Vector2(-0.9, 1.1), Vector2(0, 1.5), Vector2(0.9, 1.1), Vector2(1.5, 0)] as Array[Vector2], 3.8, Color.WHITE, DARK)


static func _leaves(k: Furniture.Kit, at: Vector3, r: Vector3) -> void:
	k.lathe(Transform3D(Basis.from_scale(r), at), [Vector2(0.0, -0.75), Vector2(0.75, -0.6), Vector2(1.0, 0.0), Vector2(0.72, 0.62), Vector2(0, 0.95)] as Array[Vector2], 7, [Color(0.72, 0.8, 0.8), Color(0.86, 0.9, 0.86), Color.WHITE, Color(1.12, 1.1, 1.0)] as Array[Color])


static func _bush(k: Furniture.Kit) -> void:
	_leaves(k, Vector3(0, 0.7, 0), Vector3(1.0, 0.95, 0.95))
	_leaves(k, Vector3(0.7, 0.45, 0.4), Vector3(0.62, 0.6, 0.6))


static func _fruit(k: Furniture.Kit) -> void:
	k.lathe(Transform3D(), [Vector2(0.13, -0.3), Vector2(0.09, 1.9)] as Array[Vector2], 5, [Color("7a5a40")] as Array[Color])
	_leaves(k, Vector3(0, 2.7, 0), Vector3(1.5, 1.25, 1.45))
	_leaves(k, Vector3(0.8, 2.2, 0.5), Vector3(0.9, 0.75, 0.85))
	_leaves(k, Vector3(-0.6, 2.35, -0.7), Vector3(0.95, 0.8, 0.9))


static func _goal(k: Furniture.Kit) -> void:
	for s: float in [-1.0, 1.0]:
		k.beam(Vector3(3.66 * s, -0.2, 0), Vector3(3.66 * s, 2.44, 0), 0.12, 0.12, PALE)
		k.beam(Vector3(3.66 * s, 2.44, 0), Vector3(3.66 * s, 0.05, -1.9), 0.05, 0.05, STEEL)
	k.beam(Vector3(-3.72, 2.44, 0), Vector3(3.72, 2.44, 0), 0.12, 0.12, PALE)
	k.beam(Vector3(-3.66, 0.05, -1.9), Vector3(3.66, 0.05, -1.9), 0.05, 0.05, STEEL)
	for i in 9:                        # a few strings stand for the net
		var x := -2.93 + i * 0.7325
		k.beam(Vector3(x, 2.44, 0), Vector3(x, 0.05, -1.9), 0.02, 0.02, PALE)


static func _net(k: Furniture.Kit) -> void:
	for s: float in [-1.0, 1.0]:
		_box(k, s * 6.4, -0.1, 0, 0.1, 1.2, 0.1, Color("3c6b52"))
	_box(k, 0, 0.92, 0, 12.8, 0.09, 0.05, PALE)
	for y: float in [0.1, 0.3, 0.5, 0.7]:
		_box(k, 0, y, 0, 12.8, 0.03, 0.02, DARK)
	for i in 32:
		_box(k, -6.2 + i * 0.4, 0.05, 0, 0.02, 0.88, 0.02, DARK)


static func _plane(k: Furniture.Kit) -> void:
	var body: Array[Vector3] = [Vector3(0, 3.4, 18.6), Vector3(0, 3.5, 17.0), Vector3(0, 3.7, 14.0), Vector3(0, 3.7, -9.0), Vector3(0, 4.4, -18.0)]
	k.tube(body, [0.2, 1.3, 1.95, 1.95, 0.35], 10, PALE, true)
	_box(k, 0, 3.95, 2.5, 3.98, 0.4, 21.0, GLASS)
	_box(k, 0, 4.3, 16.0, 1.9, 0.6, 1.0, GLASS)
	for s: float in [-1.0, 1.0]:
		var wing: Array[Vector3] = [Vector3(1.6 * s, 2.7, 4.5), Vector3(1.6 * s, 2.7, -2.0), Vector3(17.0 * s, 3.8, -5.6), Vector3(17.0 * s, 3.8, -4.0)]
		k.face(wing, Vector3.UP, Color("cfd4db"))
		k.face(Array(wing.map(func(p: Vector3) -> Vector3: return p + Vector3.DOWN * 0.25), TYPE_VECTOR3, "", null), Vector3.DOWN, Color("a9b0ba"))
		var tail: Array[Vector3] = [Vector3(0.4 * s, 4.7, -14.2), Vector3(0.4 * s, 4.7, -17.2), Vector3(6.2 * s, 5.0, -18.6), Vector3(6.2 * s, 5.0, -17.2)]
		k.face(tail, Vector3.UP, Color("cfd4db"))
		k.face(Array(tail.map(func(p: Vector3) -> Vector3: return p + Vector3.DOWN * 0.25), TYPE_VECTOR3, "", null), Vector3.DOWN, Color("a9b0ba"))
		var pod: Array[Vector3] = [Vector3(5.8 * s, 1.75, 4.6), Vector3(5.8 * s, 1.75, 0.8)]
		k.tube(pod, [1.05, 0.7], 8, Color("3f68a5"), true)
		var fin: Array[Vector3] = [Vector3(0.12 * s, 5.0, -12.6), Vector3(0.12 * s, 5.0, -17.4), Vector3(0.06 * s, 11.6, -19.2), Vector3(0.06 * s, 11.6, -17.0)]
		k.face(fin, Vector3.RIGHT * s, Color("c8302e"))
		_box(k, 2.6 * s, 0, -1.0, 0.7, 1.1, 1.1, TYRE)
		_box(k, 2.6 * s, 1.0, -1.0, 0.25, 1.6, 0.25, STEEL)
	_box(k, 0, 0, 12.6, 0.5, 0.8, 0.8, TYRE)
	_box(k, 0, 0.7, 12.6, 0.2, 1.4, 0.2, STEEL)


## A gantry crane that reaches over the quay.
static func _crane(k: Furniture.Kit) -> void:
	for x: float in [-6.0, 6.0]:
		for z: float in [-5.0, 5.0]:
			k.beam(Vector3(x, 0, z), Vector3(x * 0.55, 17.0, z * 0.6), 0.6, 0.6, Color.WHITE)
		_box(k, x, 0.3, 0, 0.9, 0.8, 12.0, Color.WHITE)
	_box(k, 0, 17.0, 0, 8.0, 1.0, 7.0, Color.WHITE)
	_box(k, 0, 18.0, -1.5, 4.2, 3.4, 6.5, Color.WHITE)
	_box(k, 1.7, 18.4, 2.2, 1.5, 2.0, 1.8, GLASS)
	for s: float in [-0.7, 0.7]:
		k.beam(Vector3(s, 19.5, 1.5), Vector3(s * 0.4, 33.0, 20.0), 0.35, 0.35, Color.WHITE)
	for i in 6:
		var t := (i + 0.5) / 6.0
		k.beam(Vector3(-0.7, 19.5, 1.5).lerp(Vector3(-0.28, 33.0, 20.0), t), Vector3(0.7, 19.5, 1.5).lerp(Vector3(0.28, 33.0, 20.0), t + 0.08), 0.16, 0.16, Color.WHITE)
	k.beam(Vector3(0, 21.4, -4.0), Vector3(0, 27.0, -1.0), 0.4, 0.4, Color.WHITE)
	k.beam(Vector3(0, 27.0, -1.0), Vector3(0, 33.0, 20.0), 0.1, 0.1, DARK)
	k.beam(Vector3(0, 33.0, 20.0), Vector3(0, 8.0, 20.0), 0.09, 0.09, DARK)
	_box(k, 0, 6.6, 20.0, 1.6, 1.5, 1.6, DARK)


## Board at a landing stage: a white ship on blue, times below, and the barrier.
static func _sign(k: Furniture.Kit) -> void:
	for x: float in [-1.0, 1.0]:
		_box(k, x, -0.3, 0, 0.1, 3.7, 0.1, STEEL)
	_box(k, 0, 1.9, 0, 2.3, 1.4, 0.08, Color("1f5fae"))
	_box(k, 0, 1.05, 0, 2.3, 0.7, 0.08, PALE)
	for s: float in [-1.0, 1.0]:
		var hull: Array[Vector3] = [Vector3(-0.8, 2.5, 0.05 * s), Vector3(0.8, 2.5, 0.05 * s), Vector3(0.6, 2.22, 0.05 * s), Vector3(-0.6, 2.22, 0.05 * s)]
		k.face(hull, Vector3.BACK * s, PALE)
		_box(k, 0, 2.55, 0.045 * s, 0.8, 0.3, 0.02, PALE)
		for i in 3:
			_box(k, 0, 1.18 + i * 0.17, 0.045 * s, 1.8, 0.05, 0.02, DARK)
	_box(k, 1.9, 0, 0.0, 0.3, 1.1, 0.3, Color("d8302c"))
	k.beam(Vector3(1.9, 1.0, 0), Vector3(2.4, 5.0, 0), 0.12, 0.12, PALE)       # the barrier stands open


## The bridge of a round basin, 1 m long: Shore stretches it to the radius.
static func _scraper(k: Furniture.Kit) -> void:
	_box(k, 0, 1.0, 0.5, 1.1, 0.18, 1.0, STEEL)
	for x: float in [-0.55, 0.55]:
		_box(k, x, 1.9, 0.5, 0.05, 0.05, 1.0, PALE)
		for i in 5:
			_box(k, x, 1.1, 0.1 + i * 0.2, 0.05, 0.85, 0.005, PALE)
	_box(k, 0, -1.0, 0.0, 1.6, 2.1, 0.08, Color("c3c2bd"))
