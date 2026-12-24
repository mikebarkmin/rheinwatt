class_name Furniture extends RefCounted
## Street furniture: lamps, stops, signals, benches and boxes. One small mesh per kind, painted
## with vertex colours. The foot is at the origin, posts reach 0.4 m into the ground, fronts face +Z.

const KINDS: PackedStringArray = ["gas_lamp", "lamp", "lamp_tall", "bus_pole", "tram_pole", "shelter", "tram_shelter", "bench", "bin", "traffic_light", "ped_light", "bollard", "ad_column", "post_box", "bike_rack", "guidepost", "info_board", "hydrant", "cabinet", "recycling", "charging", "parcel_locker", "flagpole", "vending", "picnic_table", "phone",
	"gas_old", "gas_bent", "gas_row",
	"cafe_table", "cafe_parasol", "bar_table", "planter", "menu_board", "market_stall", "kiosk_front", "flower_stand", "fruit_stand", "bicycle", "scooter"]      # from Goods; tools/build_life.py says where

const DEEP := -0.4                    # how far posts reach into the ground
const MAST := Color("3d7059")         # the green of Düsseldorf's gas lamps
const STEEL := Color("8b94a6")
const PALE := Color("c3c9d6")
const DARK := Color("3b4254")
const BLACK := Color("23273a")
const WHITE := Color("f6f7f4")
const GLASS := Color("b9dcea")
const BULB := Color("fff0bd")
const DROP := Color("e6f4f4")          # clear glass under a gas lamp
const CREAM := Color("efe9d2")
const WOOD := Color("b9804f")
const RED := Color("d8433c")
const YELLOW := Color("ffcc1f")
const GREEN := Color("2f9a55")

static var _made := {}
static var _lock := Mutex.new()


## How many different ones there are of a kind.
static func looks(kind: int) -> int:
	return Goods.LOOKS.get(KINDS[kind], 1)


static func mesh(kind: int, look := 0) -> ArrayMesh:
	var key := kind + look * 1000
	_lock.lock()
	var got: ArrayMesh = _made.get(key)
	_lock.unlock()
	if got != null:
		return got
	var k := Kit.new()                # built outside the lock, so nobody waits; the first one done is kept
	if kind > 28: Goods.build(KINDS[kind], k, look)
	else:
		_build(KINDS[kind], k)
		if KINDS[kind] == "bike_rack": Goods.in_rack(k, look)
	_lock.lock()                      # meshes are made one at a time: Godot's windowless renderer crashes otherwise
	if not _made.has(key):
		_made[key] = k.mesh()
	got = _made[key]
	_lock.unlock()
	return got


static func _build(what: String, k: Kit) -> void:
	match what:
		"gas_lamp": _gas_lamp(k)
		"gas_old": _gas_old(k)
		"gas_bent": _gas_bent(k)
		"gas_row": _gas_row(k)
		"lamp": _lamp(k)
		"lamp_tall": _lamp_tall(k)
		"bus_pole": _bus_pole(k)
		"tram_pole": _tram_pole(k)
		"shelter": _shelter(k, 4.0, 1)
		"tram_shelter": _shelter(k, 6.4, 2)
		"bench": _bench(k)
		"bin": _bin(k)
		"traffic_light": _traffic_light(k)
		"ped_light": _ped_light(k)
		"bollard": _bollard(k)
		"ad_column": _ad_column(k)
		"post_box": _post_box(k)
		"bike_rack": _bike_rack(k)
		"guidepost": _guidepost(k)
		"info_board": _info_board(k)
		"hydrant": _hydrant(k)
		"cabinet": _cabinet(k)
		"recycling": _recycling(k)
		"charging": _charging(k)
		"parcel_locker": _parcel_locker(k)
		"flagpole": _flagpole(k)
		"vending": _vending(k)
		"picnic_table": _picnic_table(k)
		"phone": _phone(k)


# --- lamps

## The round hat of the top and the arm lamp, with its glass drop. `at` is the middle of the lower rim.
static func _hat(k: Kit, at: Vector3) -> void:
	var t := Transform3D(Basis(), at)
	k.lathe(t, [Vector2(0, 0), Vector2(0.27, 0), Vector2(0.27, 0.08), Vector2(0.13, 0.20), Vector2(0.135, 0.26), Vector2(0, 0.33)], 8, [CREAM, MAST, MAST, MAST, MAST])
	k.lathe(t, [Vector2(0, -0.27), Vector2(0.13, 0.0)], 8, [DROP])


## "Aufsatzleuchte": the hat rides on a fork on top of a straight mast.
static func _gas_lamp(k: Kit) -> void:
	k.lathe(Transform3D(), [Vector2(0.08, DEEP), Vector2(0.08, 1.0), Vector2(0.052, 1.08), Vector2(0.048, 3.58), Vector2(0.074, 3.80), Vector2(0, 3.82)], 6, [MAST])
	for x: float in [-1.0, 1.0]:
		k.tube([Vector3(x * 0.03, 3.78, 0), Vector3(x * 0.21, 3.98, 0), Vector3(x * 0.215, 4.26, 0)], [0.022], 3, MAST)
	_hat(k, Vector3(0, 4.24, 0))


## "Alt-Düsseldorf": six-sided glass lantern with a crown on a slender cast mast.
static func _gas_old(k: Kit) -> void:
	k.lathe(Transform3D(), [Vector2(0.15, DEEP), Vector2(0.09, 0.92), Vector2(0.115, 0.99), Vector2(0.065, 1.10), Vector2(0.085, 1.32), Vector2(0.052, 1.46), Vector2(0.042, 3.0), Vector2(0.085, 3.14)], 6, [MAST])
	var frame := MAST.darkened(0.25)
	k.lathe(Transform3D(), [Vector2(0, 3.12), Vector2(0.15, 3.12), Vector2(0.26, 3.64), Vector2(0.10, 3.80), Vector2(0.13, 3.90), Vector2(0, 4.06)], 6, [frame])
	for i in 6:                       # a pane in each side
		var q: Array[Vector3] = []
		for c: Vector3 in [Vector3(0.12, 0.10, 0), Vector3(0.88, 0.10, 0), Vector3(0.88, 0.92, 0), Vector3(0.12, 0.92, 0)]:
			var r := lerpf(0.15, 0.26, c.y)
			var a := Vector3(sin(i * TAU / 6.0), 0, cos(i * TAU / 6.0))
			var b := Vector3(sin((i + 1) * TAU / 6.0), 0, cos((i + 1) * TAU / 6.0))
			q.append(a.lerp(b, c.x) * (r + 0.008) + Vector3.UP * lerpf(3.12, 3.64, c.y))
		k.face(q, (q[0] + q[1]) * Vector3(1, 0, 1), BULB if i % 2 == 0 else BULB.lerp(GLASS, 0.6))


## "Ansatzleuchte": the hat hangs at the end of a bent mast.
static func _gas_bent(k: Kit) -> void:
	k.lathe(Transform3D(), [Vector2(0.08, DEEP), Vector2(0.08, 1.15), Vector2(0.052, 1.23), Vector2(0.042, 4.0)], 6, [MAST])
	k.tube([Vector3(0, 3.98, 0), Vector3(0, 4.36, 0.13), Vector3(0, 4.62, 0.42), Vector3(0, 4.70, 0.88)], [0.042, 0.038, 0.034, 0.032], 6, MAST)
	_hat(k, Vector3(0, 4.60, 1.05))


## "Reihenleuchte": a mast that leans over in one long curve and a flat, long head with its mantles in a row.
static func _gas_row(k: Kit) -> void:
	k.lathe(Transform3D(), [Vector2(0.08, DEEP), Vector2(0.08, 1.15), Vector2(0.055, 1.23), Vector2(0.045, 3.3)], 6, [MAST])
	k.tube([Vector3(0, 3.28, 0), Vector3(0, 3.95, 0.12), Vector3(0, 4.42, 0.42), Vector3(0, 4.68, 0.86)], [0.045, 0.042, 0.038, 0.036], 5, MAST)
	var t := Transform3D(Basis(Vector3.RIGHT, -0.22), Vector3(0, 4.68, 0.84))
	k.tube([t * Vector3(0, 0, 0), t * Vector3(0, 0.02, 0.26), t * Vector3(0, 0.03, 0.62), t * Vector3(0, 0.0, 0.80)], [Vector2(0.045, 0.045), Vector2(0.13, 0.075), Vector2(0.155, 0.085), Vector2(0.09, 0.045)], 7, MAST, true)
	k.lathe(t * Transform3D(Basis.from_scale(Vector3(1, 1, 1.9)), Vector3(0, -0.03, 0.50)), [Vector2(0, -0.13), Vector2(0.085, -0.10), Vector2(0.115, 0.0)], 7, [DROP])


## Residential street: a light drum under a flat disc on a plain mast.
static func _lamp(k: Kit) -> void:
	k.lathe(Transform3D(), [Vector2(0.075, DEEP), Vector2(0.075, 0.9), Vector2(0.05, 0.98), Vector2(0.04, 4.45), Vector2(0.10, 4.58)], 8, [STEEL])
	k.lathe(Transform3D(), [Vector2(0.09, 4.58), Vector2(0.14, 4.88)], 8, [BULB])
	k.lathe(Transform3D(), [Vector2(0, 4.87), Vector2(0.34, 4.90), Vector2(0.34, 4.94), Vector2(0, 5.02)], 8, [CREAM, STEEL, STEEL])


## Main road: 9 m mast with a flat head on a short arm.
static func _lamp_tall(k: Kit) -> void:
	k.lathe(Transform3D(), [Vector2(0.11, DEEP), Vector2(0.105, 1.3), Vector2(0.08, 1.38), Vector2(0.05, 8.9), Vector2(0, 8.93)], 8, [DARK])
	k.tube([Vector3(0, 8.78, 0), Vector3(0, 8.92, 0.75)], [0.035], 5, DARK)
	var t := Transform3D(Basis(Vector3.RIGHT, -0.12), Vector3(0, 8.95, 1.05))
	k.box(t, Vector3(0.32, 0.09, 0.78), DARK)
	k.face([t * Vector3(-0.12, -0.053, -0.25), t * Vector3(0.12, -0.053, -0.25), t * Vector3(0.12, -0.053, 0.33), t * Vector3(-0.12, -0.053, 0.33)], Vector3.DOWN, BULB)


# --- stops

## The round German stop sign: green H on yellow in a green ring, `out` = 1 seen from +Z, -1 from behind.
static func _h_sign(k: Kit, at: Vector3, r: float, out := 1.0) -> void:
	var t := Transform3D(Basis(Vector3.UP, 0.0 if out > 0.0 else PI), at)
	k.disc(t, r, 12, GREEN)
	k.disc(t.translated_local(Vector3(0, 0, 0.007)), r * 0.84, 12, YELLOW)
	var h := t.translated_local(Vector3(0, 0, 0.014))
	k.plate(h, Rect2(-r * 0.42, -r * 0.48, r * 0.20, r * 0.96), GREEN)
	k.plate(h, Rect2(r * 0.22, -r * 0.48, r * 0.20, r * 0.96), GREEN)
	k.plate(h, Rect2(-r * 0.22, -r * 0.10, r * 0.44, r * 0.20), GREEN)


static func _timetable(k: Kit, at: Vector3, w: float, h: float) -> void:
	k.box(Transform3D(Basis(), at), Vector3(w, h, 0.05), RED)
	var f := Transform3D(Basis(), at + Vector3(0, 0, 0.033))
	k.plate(f, Rect2(-w * 0.42, -h * 0.44, w * 0.84, h * 0.68), WHITE)
	for i in 3:
		k.plate(f.translated_local(Vector3(0, 0, 0.007)), Rect2(-w * 0.32, -h * 0.34 + i * h * 0.19, w * 0.64, h * 0.07), PALE)


static func _bus_pole(k: Kit) -> void:
	k.lathe(Transform3D(), [Vector2(0.035, DEEP), Vector2(0.035, 3.02), Vector2(0, 3.04)], 6, [STEEL])
	k.box(Transform3D(Basis(), Vector3(0.31, 2.64, 0)), Vector3(0.54, 0.70, 0.04), WHITE)
	for s: float in [1.0, -1.0]:
		var t := Transform3D(Basis(Vector3.UP, 0.0 if s > 0.0 else PI), Vector3(0.31, 2.64, s * 0.028))
		_h_sign(k, t * Vector3(-0.09 * s, 0.15, 0), 0.155, s)
		k.plate(t, Rect2(-0.23, -0.13, 0.46, 0.07), RED)
		k.plate(t, Rect2(-0.23, -0.26, 0.30, 0.06), STEEL)
	_timetable(k, Vector3(0, 1.45, 0.06), 0.34, 0.58)


static func _tram_pole(k: Kit) -> void:
	k.lathe(Transform3D(), [Vector2(0.05, DEEP), Vector2(0.05, 3.42), Vector2(0, 3.45)], 6, [DARK])
	k.box(Transform3D(Basis(), Vector3(0.42, 2.92, 0)), Vector3(0.74, 0.86, 0.05), WHITE)
	for s: float in [1.0, -1.0]:
		var t := Transform3D(Basis(Vector3.UP, 0.0 if s > 0.0 else PI), Vector3(0.42, 2.92, s * 0.033))
		_h_sign(k, t * Vector3(-0.15 * s, 0.20, 0), 0.18, s)
		k.plate(t, Rect2(-0.33, -0.12, 0.66, 0.08), RED)
		for i in 3:                   # one field per line
			k.plate(t, Rect2(-0.33 + i * 0.23, -0.35, 0.19, 0.16), [Color("3f78c9"), Color("8c5fb0"), Color("45a0a8")][i])
	_timetable(k, Vector3(0, 1.45, 0.075), 0.62, 0.80)


## Glass and steel with a poster case at the left end; bays of about 1.3 m and `seats` benches.
static func _shelter(k: Kit, long: float, seats: int) -> void:
	var tram := seats > 1
	var hull := MAST.darkened(0.15) if tram else DARK
	var x1 := long / 2.0 - 0.12
	var back := -0.72
	var top := 2.38
	var bays := roundi(long / 1.35)
	if tram:                          # a shallow wing of a roof, higher at the front
		var y := top + 0.10
		k.prism([Vector2(-0.95, y), Vector2(-0.95, y + 0.07), Vector2(-0.2, y + 0.16), Vector2(0.85, y + 0.32), Vector2(0.95, y + 0.22), Vector2(-0.2, y + 0.04)], long, hull, PALE)
	else:
		k.box(Transform3D(Basis(), Vector3(0, top + 0.09, 0)), Vector3(long, 0.18, 1.7), PALE)
		k.box(Transform3D(Basis(), Vector3(0, top + 0.09, 0.86)), Vector3(long, 0.12, 0.03), hull)
	for i in bays + 1:
		k.post(Vector3(lerpf(-x1, x1, float(i) / bays), 0, back), 0.07, DEEP, top + 0.12, hull)
	for x: float in [-x1, x1]:
		k.post(Vector3(x, 0, 0.55), 0.07, DEEP, top + (0.24 if tram else 0.02), hull)
	for i in bays:                    # panes, a clear bright band across each
		var wide := 2.0 * x1 / bays
		var at := Vector3(-x1 + (i + 0.5) * wide, 1.24, back)
		k.box(Transform3D(Basis(), at), Vector3(wide - 0.09, 1.92, 0.03), GLASS)
		for s: float in [1.0, -1.0]:
			var f := Transform3D(Basis(Vector3.UP, 0.0 if s > 0.0 else PI), at + Vector3(0, 0, s * 0.023))
			k.face([f * Vector3(-0.30, -0.7, 0), f * Vector3(-0.12, -0.7, 0), f * Vector3(0.34, 0.8, 0), f * Vector3(0.16, 0.8, 0)], Vector3(0, 0, s), GLASS.lightened(0.45))
	k.box(Transform3D(Basis(), Vector3(0, top - 0.10, back)), Vector3(2.0 * x1, 0.08, 0.06), hull)
	k.box(Transform3D(Basis(), Vector3(0, 0.24, back)), Vector3(2.0 * x1, 0.06, 0.06), hull)
	k.box(Transform3D(Basis(), Vector3(x1, 1.24, back + 0.62)), Vector3(0.03, 1.92, 1.16), GLASS)
	# poster case: closes the left end, a picture on both sides
	k.box(Transform3D(Basis(), Vector3(-x1, 1.05, -0.08)), Vector3(0.16, 2.1, 1.28), hull)
	for s: float in [1.0, -1.0]:
		_poster(k, Transform3D(Basis(Vector3.UP, s * PI / 2.0), Vector3(-x1 + s * 0.087, 1.22, -0.08)), 1.08, 1.6, 0 if s > 0.0 else 1)
	for i in seats:
		var x := 0.25 if seats == 1 else (i - 0.5) * long * 0.42
		for z: float in [-0.50, -0.30]:
			k.box(Transform3D(Basis(), Vector3(x, 0.47, z)), Vector3(1.7, 0.05, 0.17), WOOD)
		for s: float in [-0.65, 0.65]:
			k.post(Vector3(x + s, 0, -0.40), 0.06, DEEP, 0.45, hull)
	var info := Transform3D(Basis(), Vector3(x1 - 0.70, 1.55, back + 0.05))
	k.box(info, Vector3(0.62, 0.80, 0.04), RED)
	k.plate(info.translated_local(Vector3(0, 0, 0.028)), Rect2(-0.26, -0.35, 0.52, 0.55), WHITE)
	for i in 3:
		k.plate(info.translated_local(Vector3(0, 0, 0.035)), Rect2(-0.20, -0.28 + i * 0.15, 0.40, 0.05), PALE)


## An abstract picture; `t` faces its +Z.
static func _poster(k: Kit, t: Transform3D, w: float, h: float, which: int) -> void:
	var c: Array = [[Color("ffb648"), Color("f0605a"), Color("2f5fae")], [Color("58b7c4"), Color("fff0bd"), Color("7a4f9e")], [Color("f3a6b8"), Color("3f8f6b"), Color("ffd84f")]][which % 3]
	k.plate(t, Rect2(-w / 2, -h / 2, w, h), c[0])
	k.disc(t.translated_local(Vector3(w * 0.08, h * 0.12, 0.007)), w * 0.32, 10, c[1])
	k.plate(t.translated_local(Vector3(0, 0, 0.014)), Rect2(-w / 2, -h / 2, w, h * 0.22), c[2])


# --- signals

## One signal chamber: a dull lens under a visor. `t` faces its +Z.
static func _lens(k: Kit, t: Transform3D, r: float, c: Color, hood: int) -> void:
	k.disc(t, r, 10, c)
	for i in hood:
		var a := lerpf(-0.15, PI + 0.15, float(i) / hood)
		var b := lerpf(-0.15, PI + 0.15, float(i + 1) / hood)
		var p := Vector3(cos(a), sin(a), 0) * r * 1.1
		var q := Vector3(cos(b), sin(b), 0) * r * 1.1
		var out := Vector3(0, 0, r * 1.3)
		var mid := t.basis * (p + q)
		for s: float in [1.0, -1.0]:
			k.face([t * p, t * q, t * (q + out), t * (p + out)], mid * s, BLACK)


static func _traffic_light(k: Kit) -> void:
	k.lathe(Transform3D(), [Vector2(0.06, DEEP), Vector2(0.055, 3.55), Vector2(0, 3.58)], 6, [PALE])
	k.box(Transform3D(Basis(), Vector3(0, 2.98, 0.22)), Vector3(0.32, 0.96, 0.20), Color("2f4a44"))
	for y: float in [2.62, 3.34]:
		k.box(Transform3D(Basis(), Vector3(0, y, 0.09)), Vector3(0.07, 0.05, 0.12), DARK)
	for i in 3:
		_lens(k, Transform3D(Basis(), Vector3(0, 3.29 - i * 0.31, 0.327)), 0.115, [Color("a8443e"), Color("a98334"), Color("3c8a64")][i], 4)


## Düsseldorf's lights for people on foot have a yellow bar between the red and the green figure.
static func _ped_light(k: Kit) -> void:
	k.lathe(Transform3D(), [Vector2(0.05, DEEP), Vector2(0.05, 2.98), Vector2(0, 3.01)], 6, [PALE])
	k.box(Transform3D(Basis(), Vector3(0, 2.52, 0.16)), Vector3(0.27, 0.80, 0.17), Color("2f4a44"))
	for i in 3:
		var t := Transform3D(Basis(), Vector3(0, 2.78 - i * 0.26, 0.252))
		_lens(k, t, 0.10, BLACK, 3)
		var f := t.translated_local(Vector3(0, 0, 0.007))
		var c: Color = [Color("d1574e"), Color("d59a3c"), Color("4aa87c")][i]
		if i == 1:
			k.plate(f, Rect2(-0.062, -0.026, 0.124, 0.052), c)
		else:
			k.plate(f, Rect2(-0.014, 0.045, 0.028, 0.030), c)
			k.plate(f, Rect2(-0.024, -0.015, 0.048, 0.052), c)
			var step := 0.012 if i == 0 else 0.038
			k.face([f * Vector3(-step - 0.012, -0.075, 0), f * Vector3(step + 0.012, -0.075, 0), f * Vector3(0.02, -0.015, 0), f * Vector3(-0.02, -0.015, 0)], Vector3.BACK, c)
	k.box(Transform3D(Basis(), Vector3(0, 1.08, 0.085)), Vector3(0.11, 0.20, 0.09), YELLOW)
	k.plate(Transform3D(Basis(), Vector3(0, 1.08, 0.137)), Rect2(-0.03, -0.06, 0.06, 0.06), BLACK)


# --- small things

static func _bench(k: Kit) -> void:
	for x: float in [-0.68, 0.68]:
		k.post(Vector3(x, 0, 0.18), 0.05, DEEP, 0.42, DARK)
		k.beam(Vector3(x, DEEP, -0.17), Vector3(x, 0.42, -0.17), 0.05, 0.05, DARK)
		k.beam(Vector3(x, 0.38, -0.17), Vector3(x, 0.86, -0.30), 0.05, 0.04, DARK)
		k.box(Transform3D(Basis(), Vector3(x, 0.40, 0.0)), Vector3(0.05, 0.05, 0.40), DARK)
	for i in 3:
		k.box(Transform3D(Basis(), Vector3(0, 0.45, 0.17 - i * 0.155)), Vector3(1.8, 0.045, 0.135), WOOD)
	var lean := Basis(Vector3.RIGHT, -0.264)
	for i in 2:
		k.box(Transform3D(lean, Vector3(0, 0.62 + i * 0.17, -0.205 - i * 0.046)), Vector3(1.8, 0.135, 0.04), WOOD)


## The green bin that hangs on a short post at stops and in the streets.
static func _bin(k: Kit) -> void:
	var c := Color("3a9160")
	k.lathe(Transform3D(Basis(), Vector3(0, 0, -0.20)), [Vector2(0.032, DEEP), Vector2(0.032, 1.16), Vector2(0, 1.18)], 6, [STEEL])
	k.lathe(Transform3D(), [Vector2(0, 0.40), Vector2(0.15, 0.42), Vector2(0.19, 0.86), Vector2(0.215, 0.86), Vector2(0.215, 0.92), Vector2(0.17, 1.03), Vector2(0, 1.09)], 10, [c, c, c.darkened(0.2), c.darkened(0.2), c, c])
	k.face([Vector3(-0.09, 0.935, 0.206), Vector3(0.09, 0.935, 0.206), Vector3(0.08, 1.015, 0.180), Vector3(-0.08, 1.015, 0.180)], Vector3(0, 0.4, 1), BLACK)
	k.plate(Transform3D(Basis(Vector3.RIGHT, 0.09), Vector3(0, 0.66, 0.178)), Rect2(-0.05, -0.07, 0.10, 0.14), WHITE)


static func _bollard(k: Kit) -> void:
	k.lathe(Transform3D(), [Vector2(0.05, DEEP), Vector2(0.05, 0.70), Vector2(0.053, 0.70), Vector2(0.053, 0.79), Vector2(0.05, 0.79), Vector2(0.05, 0.86), Vector2(0.062, 0.88), Vector2(0.05, 0.94), Vector2(0, 0.97)], 8, [DARK, WHITE, WHITE, WHITE, DARK])


## Litfaßsäule: concrete foot, posters all round, a brim and a dome.
static func _ad_column(k: Kit) -> void:
	const N := 18
	var stone := Color("a9aca8")
	k.lathe(Transform3D(), [Vector2(0.66, DEEP), Vector2(0.66, 0.34), Vector2(0.60, 0.38), Vector2(0.60, 2.92), Vector2(0.80, 2.98), Vector2(0.80, 3.08), Vector2(0.56, 3.16), Vector2(0.46, 3.42), Vector2(0, 3.56)], N, [stone, stone, Color("e4e6ea"), STEEL, STEEL, STEEL, PALE, PALE])
	# posters [first side, sides, bottom, top, picture]; they hug the column
	var at := func(side: float, y: float, off: float) -> Vector3:
		var i := floori(side)
		var a := Vector3(sin(i * TAU / N), 0, cos(i * TAU / N))
		var b := Vector3(sin((i + 1) * TAU / N), 0, cos((i + 1) * TAU / N))
		return a.lerp(b, side - i) * (0.60 + off) + Vector3.UP * y
	for p: Array in [[-2, 4, 0.55, 2.0, "ffb648", "f0605a"], [2, 3, 0.75, 1.85, "58b7c4", "fff0bd"], [5, 4, 0.5, 1.7, "f0605a", "ffd84f"], [9, 3, 0.6, 2.1, "7a4f9e", "f3a6b8"], [12, 4, 0.55, 1.75, "5fae6b", "fff0bd"],
			[-1, 3, 2.08, 2.82, "2f5fae", "9fd4ee"], [3, 3, 1.95, 2.80, "ffd84f", "3f8f6b"], [7, 3, 1.85, 2.8, "f3a6b8", "2f5fae"], [12, 3, 1.88, 2.75, "e88a3c", "fff0bd"]]:
		var from: int = p[0]
		var n: int = p[1]
		var y0: float = p[2]
		var y1: float = p[3]
		for i in range(from, from + n):
			k.face([at.call(i, y0, 0.01), at.call(i + 1, y0, 0.01), at.call(i + 1, y1, 0.01), at.call(i, y1, 0.01)], at.call(i + 0.5, 0.0, 0.0), Color(str(p[4])))
		for i in range(from + 1, from + n - 1):      # a bold shape in the middle
			k.face([at.call(i, lerpf(y0, y1, 0.35), 0.02), at.call(i + 1, lerpf(y0, y1, 0.35), 0.02), at.call(i + 1, lerpf(y0, y1, 0.85), 0.02), at.call(i, lerpf(y0, y1, 0.85), 0.02)], at.call(i + 0.5, 0.0, 0.0), Color(str(p[5])))


static func _post_box(k: Kit) -> void:
	var y := YELLOW
	k.post(Vector3(0, 0, -0.02), 0.16, DEEP, 0.58, STEEL)
	k.box(Transform3D(Basis(), Vector3(0, 0.96, 0)), Vector3(0.50, 0.80, 0.38), y)
	k.prism([Vector2(-0.21, 1.35), Vector2(-0.21, 1.40), Vector2(-0.10, 1.47), Vector2(0.10, 1.47), Vector2(0.23, 1.40), Vector2(0.23, 1.35)], 0.54, y.darkened(0.08), y.darkened(0.08))
	var f := Transform3D(Basis(), Vector3(0, 0, 0.198))
	k.plate(f, Rect2(-0.20, 1.22, 0.40, 0.06), BLACK)
	k.plate(f, Rect2(-0.16, 0.86, 0.32, 0.24), WHITE)
	k.plate(f.translated_local(Vector3(0, 0, 0.007)), Rect2(-0.12, 1.00, 0.24, 0.04), STEEL)
	k.plate(f.translated_local(Vector3(0, 0, 0.007)), Rect2(-0.12, 0.92, 0.16, 0.04), STEEL)
	k.plate(f, Rect2(-0.21, 0.75, 0.42, 0.02), y.darkened(0.35))


## Three hoops; bikes roll in along Z.
static func _bike_rack(k: Kit) -> void:
	for x: float in [-0.9, 0.0, 0.9]:
		k.tube([Vector3(x, DEEP, -0.40), Vector3(x, 0.68, -0.40), Vector3(x, 0.80, -0.28), Vector3(x, 0.80, 0.28), Vector3(x, 0.68, 0.40), Vector3(x, DEEP, 0.40)], [0.028], 5, STEEL)


## Signpost for cyclists: white blades with red writing (here only bars).
static func _guidepost(k: Kit) -> void:
	k.lathe(Transform3D(), [Vector2(0.035, DEEP), Vector2(0.035, 2.72), Vector2(0, 2.75)], 6, [STEEL])
	for i in 3:
		var s := 1.0 if i != 1 else -1.0
		var y := 2.56 - i * 0.25
		var line: Array[Vector2] = [Vector2(0.0, y - 0.10), Vector2(0.80, y - 0.10), Vector2(0.92, y), Vector2(0.80, y + 0.10), Vector2(0.0, y + 0.10)]
		for z: float in [1.0, -1.0]:
			var q: Array[Vector3] = []
			for p in line: q.append(Vector3(s * (p.x - 0.06), p.y, z * 0.045))
			k.face(q, Vector3(0, 0, z), WHITE)
			var f := Transform3D(Basis(Vector3.UP, 0.0 if z > 0.0 else PI), Vector3(s * 0.36, y, z * 0.052))
			k.plate(f, Rect2(-0.30, 0.015, 0.50, 0.04), RED)
			k.plate(f, Rect2(-0.30, -0.055, 0.34, 0.04), RED)
			var u := s * z                 # red tip
			k.face([f * Vector3(u * 0.36, -0.09, 0), f * Vector3(u * 0.47, 0, 0), f * Vector3(u * 0.36, 0.09, 0)], Vector3(0, 0, z), RED)
		for j in line.size():
			var a := line[j]
			var b := line[(j + 1) % line.size()]
			var o := Vector3(s * (b.y - a.y), a.x - b.x, 0)
			k.face([Vector3(s * (a.x - 0.06), a.y, -0.045), Vector3(s * (b.x - 0.06), b.y, -0.045), Vector3(s * (b.x - 0.06), b.y, 0.045), Vector3(s * (a.x - 0.06), a.y, 0.045)], o, WHITE)


## Town map between two posts.
static func _info_board(k: Kit) -> void:
	for x: float in [-0.68, 0.68]:
		k.post(Vector3(x, 0, 0), 0.08, DEEP, 2.12, DARK)
	k.box(Transform3D(Basis(), Vector3(0, 1.42, 0)), Vector3(1.30, 1.16, 0.07), DARK)
	k.box(Transform3D(Basis(), Vector3(0, 2.13, 0.03)), Vector3(1.56, 0.06, 0.26), DARK)
	var f := Transform3D(Basis(), Vector3(0, 1.42, 0.042))
	k.plate(f, Rect2(-0.60, -0.53, 1.20, 1.06), Color("dfe9c4"))
	f = f.translated_local(Vector3(0, 0, 0.007))
	k.plate(f, Rect2(-0.60, 0.40, 1.20, 0.13), RED)
	var bend: Array[Vector2] = [Vector2(-0.28, -0.53), Vector2(-0.38, -0.15), Vector2(-0.12, 0.10), Vector2(-0.22, 0.40)]
	for i in 3:                       # the river
		k.face([f * Vector3(bend[i].x, bend[i].y, 0), f * Vector3(bend[i].x + 0.17, bend[i].y, 0), f * Vector3(bend[i + 1].x + 0.17, bend[i + 1].y, 0), f * Vector3(bend[i + 1].x, bend[i + 1].y, 0)], Vector3.BACK, Color("5fa9dc"))
	k.plate(f, Rect2(0.22, -0.30, 0.28, 0.26), Color("8ecb72"))
	f = f.translated_local(Vector3(0, 0, 0.007))
	k.plate(f, Rect2(-0.60, -0.05, 1.20, 0.035), WHITE)
	k.plate(f, Rect2(0.12, -0.53, 0.035, 0.93), WHITE)
	k.disc(f.translated_local(Vector3(0.14, -0.03, 0.007)), 0.045, 8, RED)


static func _hydrant(k: Kit) -> void:
	var c := RED
	k.lathe(Transform3D(), [Vector2(0.13, DEEP), Vector2(0.13, 0.08), Vector2(0.085, 0.10), Vector2(0.085, 0.62), Vector2(0.115, 0.66), Vector2(0.115, 0.88), Vector2(0.06, 0.98), Vector2(0, 1.02)], 8, [STEEL, STEEL, c, c, c, c, STEEL])
	for s: float in [-1.0, 1.0]:
		k.lathe(Transform3D(Basis(Vector3.BACK, -s * PI / 2.0), Vector3(0, 0.77, 0)), [Vector2(0.05, 0.08), Vector2(0.05, 0.20), Vector2(0, 0.21)], 6, [PALE])


static func _cabinet(k: Kit) -> void:
	var c := Color("b5bdb9")
	k.box(Transform3D(Basis(), Vector3(0, -0.12, 0)), Vector3(1.18, 0.56, 0.32), STEEL)
	k.box(Transform3D(Basis(), Vector3(0, 0.72, 0)), Vector3(1.20, 1.12, 0.36), c)
	k.box(Transform3D(Basis(), Vector3(0, 1.31, 0)), Vector3(1.28, 0.07, 0.44), c.darkened(0.12))
	var f := Transform3D(Basis(), Vector3(0, 0, 0.188))
	k.plate(f, Rect2(-0.01, 0.20, 0.02, 1.02), DARK)
	k.plate(f, Rect2(0.06, 0.66, 0.04, 0.16), DARK)
	for s: float in [-0.30, 0.30]:
		for i in 3:
			k.plate(f, Rect2(s - 0.16, 1.04 + i * 0.05, 0.32, 0.02), c.darkened(0.35))
	k.plate(f, Rect2(-0.44, 0.60, 0.14, 0.18), Color("f0b63c"))        # a sticker


## Glass bank: three containers, for white, brown and green glass.
static func _recycling(k: Kit) -> void:
	for i in 3:
		var x := (i - 1) * 1.42
		var c := Color("4b8a68")
		var lid: Color = [Color("eef0ec"), Color("9a6238"), Color("2f8a4c")][i]
		k.box(Transform3D(Basis(), Vector3(x, 0.44, 0)), Vector3(1.26, 1.68, 1.16), c)
		k.prism([Vector2(-0.61, 1.26), Vector2(-0.61, 1.36), Vector2(-0.32, 1.66), Vector2(0.32, 1.66), Vector2(0.61, 1.36), Vector2(0.61, 1.26)], 1.32, lid, lid, x)
		var slope := Transform3D(Basis(Vector3.RIGHT, -0.802), Vector3(x, 1.51, 0.473))
		for s: float in [-0.30, 0.30]:
			k.disc(slope.translated_local(Vector3(s, 0, 0)), 0.13, 8, BLACK)
		k.plate(Transform3D(Basis(), Vector3(x, 0.78, 0.59)), Rect2(-0.32, -0.20, 0.64, 0.40), WHITE)
		k.plate(Transform3D(Basis(), Vector3(x, 0.78, 0.598)), Rect2(-0.24, -0.05, 0.48, 0.10), lid.darkened(0.1))


## Charging point for cars, with two sockets.
static func _charging(k: Kit) -> void:
	k.box(Transform3D(Basis(), Vector3(0, -0.15, 0)), Vector3(0.44, 0.50, 0.30), STEEL)
	k.box(Transform3D(Basis(), Vector3(0, 0.80, 0)), Vector3(0.40, 1.40, 0.26), WHITE)
	k.box(Transform3D(Basis(), Vector3(0, 1.53, 0)), Vector3(0.42, 0.09, 0.28), GREEN)
	var f := Transform3D(Basis(), Vector3(0, 0, 0.138))
	k.plate(f, Rect2(-0.14, 1.14, 0.28, 0.20), DARK)
	k.plate(f, Rect2(-0.20, 0.22, 0.40, 0.12), GREEN)
	for s: float in [-0.09, 0.09]:
		k.disc(f.translated_local(Vector3(s, 0.86, 0)), 0.072, 8, BLACK)
		k.disc(f.translated_local(Vector3(s, 0.86, 0.007)), 0.035, 6, STEEL)
	k.tube([Vector3(0.09, 0.86, 0.13), Vector3(0.10, 0.78, 0.24), Vector3(0.13, 0.42, 0.24), Vector3(0.19, 0.50, 0.12)], [0.016], 4, BLACK)


static func _parcel_locker(k: Kit) -> void:
	var w := 2.6
	k.box(Transform3D(Basis(), Vector3(0, -0.15, 0)), Vector3(w - 0.06, 0.50, 0.56), STEEL)
	k.box(Transform3D(Basis(), Vector3(0, 1.06, 0)), Vector3(w, 1.92, 0.62), YELLOW)
	k.box(Transform3D(Basis(), Vector3(0, 2.07, 0.08)), Vector3(w + 0.10, 0.10, 0.88), DARK)
	var f := Transform3D(Basis(), Vector3(0, 0, 0.318))
	var line := YELLOW.darkened(0.38)
	for i in 6:                       # columns of doors, the third is the terminal
		var x := -w / 2 + i * w / 5
		if i > 0 and i < 5: k.plate(f, Rect2(x - 0.012, 0.14, 0.024, 1.84), line)
		if i == 5: continue
		if i == 2:
			k.plate(f, Rect2(x + 0.05, 0.92, w / 5 - 0.10, 0.80), DARK)
			k.plate(f.translated_local(Vector3(0, 0, 0.007)), Rect2(x + 0.10, 1.32, w / 5 - 0.20, 0.30), GLASS)
			k.plate(f.translated_local(Vector3(0, 0, 0.007)), Rect2(x + 0.16, 1.06, w / 5 - 0.32, 0.14), PALE)
			continue
		var rows: Array = [[0.5, 0.8, 1.1, 1.3, 1.5, 1.75], [0.7, 1.0, 1.3, 1.6], [], [0.6, 0.9, 1.2, 1.4, 1.6, 1.8], [0.5, 1.0, 1.35, 1.7]][i]
		for y: float in rows:
			k.plate(f, Rect2(x + 0.02, y - 0.011, w / 5 - 0.04, 0.022), line)


## A tall white pole with a hanging banner in the city's red and white.
static func _flagpole(k: Kit) -> void:
	k.lathe(Transform3D(), [Vector2(0.065, DEEP), Vector2(0.06, 0.5), Vector2(0.035, 7.9), Vector2(0.07, 7.94), Vector2(0, 8.05)], 6, [WHITE, WHITE, WHITE, YELLOW])
	k.beam(Vector3(0, 7.72, 0), Vector3(1.14, 7.72, 0), 0.03, 0.03, STEEL)
	var n := 5
	for i in n:
		var p: Array[Vector3] = []
		for j: int in [i, i + 1]:
			p.append(Vector3(0.09, 7.70 - j * 0.58, 0.10 * sin(j * 1.35)))
		for side: float in [1.0, -1.0]:
			var o := Vector3(0, 0, side)
			var mid := Vector3(0.52, 0, 0)
			k.face([p[0], p[0] + mid, p[1] + mid, p[1]], o, RED)
			k.face([p[0] + mid, p[0] + mid * 2.0, p[1] + mid * 2.0, p[1] + mid], o, WHITE)


## Machine on two posts, as they stand at street corners.
static func _vending(k: Kit) -> void:
	for x: float in [-0.28, 0.28]:
		k.post(Vector3(x, 0, 0), 0.07, DEEP, 0.72, STEEL)
	k.box(Transform3D(Basis(), Vector3(0, 1.18, 0)), Vector3(0.84, 0.96, 0.30), Color("4f79b8"))
	k.box(Transform3D(Basis(), Vector3(0, 1.69, 0.02)), Vector3(0.90, 0.06, 0.38), DARK)
	var f := Transform3D(Basis(), Vector3(0, 0, 0.158))
	k.plate(f, Rect2(-0.37, 1.16, 0.74, 0.44), WHITE)
	for i in 5:
		k.plate(f.translated_local(Vector3(0, 0, 0.007)), Rect2(-0.34 + i * 0.139, 1.24, 0.115, 0.28), [RED, YELLOW, GREEN, Color("8c5fb0"), Color("e88a3c")][i])
	k.plate(f, Rect2(-0.34, 0.76, 0.46, 0.16), BLACK)
	k.plate(f, Rect2(0.20, 0.80, 0.14, 0.26), PALE)
	k.plate(f, Rect2(-0.34, 1.02, 0.46, 0.05), PALE)


static func _picnic_table(k: Kit) -> void:
	for i in 3:
		k.box(Transform3D(Basis(), Vector3(0, 0.74, (i - 1) * 0.25)), Vector3(1.8, 0.05, 0.23), WOOD)
	for z: float in [-0.72, 0.72]:
		k.box(Transform3D(Basis(), Vector3(0, 0.45, z)), Vector3(1.8, 0.05, 0.28), WOOD)
	var dark := WOOD.darkened(0.25)
	for x: float in [-0.62, 0.62]:
		k.box(Transform3D(Basis(), Vector3(x, 0.39, 0)), Vector3(0.07, 0.09, 1.66), dark)
		k.box(Transform3D(Basis(), Vector3(x, 0.68, 0)), Vector3(0.07, 0.08, 0.70), dark)
		for s: float in [-1.0, 1.0]:      # splayed legs, straight on into the ground
			k.beam(Vector3(x * 0.99, 0.70, s * 0.24), Vector3(x * 0.99, DEEP + 0.028, s * 0.94), 0.06, 0.09, dark)


## Open telephone pillar with a small roof.
static func _phone(k: Kit) -> void:
	var tint := Color("c9477f")
	k.box(Transform3D(Basis(), Vector3(0, 0.90, -0.12)), Vector3(0.50, 2.60, 0.14), PALE)
	k.box(Transform3D(Basis(), Vector3(0, 2.17, 0.02)), Vector3(0.62, 0.14, 0.52), tint)
	for x: float in [-0.265, 0.265]:
		k.box(Transform3D(Basis(), Vector3(x, 1.52, 0.02)), Vector3(0.03, 1.16, 0.40), GLASS)
	k.box(Transform3D(Basis(), Vector3(0, 1.32, 0.01)), Vector3(0.34, 0.46, 0.14), DARK)
	var f := Transform3D(Basis(), Vector3(0, 0, 0.087))
	k.plate(f, Rect2(-0.01, 1.38, 0.15, 0.10), GLASS)
	k.plate(f, Rect2(-0.01, 1.16, 0.15, 0.17), PALE)
	k.box(Transform3D(Basis(), Vector3(-0.10, 1.33, 0.11)), Vector3(0.05, 0.24, 0.05), BLACK)
	k.box(Transform3D(Basis(), Vector3(0, 1.03, 0.05)), Vector3(0.44, 0.04, 0.24), STEEL)
	k.plate(Transform3D(Basis(), Vector3(0, 0, -0.042)), Rect2(-0.20, 1.64, 0.40, 0.36), WHITE)
	k.plate(Transform3D(Basis(), Vector3(0, 0, -0.035)), Rect2(-0.15, 1.72, 0.30, 0.08), tint)


## Collects painted triangles. Every shape turns its faces outwards by itself.
class Kit:
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var cols := PackedColorArray()
	var idx := PackedInt32Array()

	func mesh() -> ArrayMesh:
		var a := []
		a.resize(Mesh.ARRAY_MAX)
		a[Mesh.ARRAY_VERTEX] = verts
		a[Mesh.ARRAY_NORMAL] = norms
		a[Mesh.ARRAY_COLOR] = cols
		a[Mesh.ARRAY_INDEX] = idx
		var m := ArrayMesh.new()
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
		return m

	func _put(p: Vector3, n: Vector3, c: Color) -> int:
		verts.append(p)
		norms.append(n.normalized())
		cols.append(c)
		return verts.size() - 1

	## Godot's front faces are clockwise.
	func _tri(a: int, b: int, c: int) -> void:
		var n := (verts[c] - verts[a]).cross(verts[b] - verts[a])
		if n.length_squared() < 1e-14: return
		if n.dot(norms[a] + norms[b] + norms[c]) > 0.0: idx.append_array([a, b, c])
		else: idx.append_array([a, c, b])

	## Flat convex polygon seen from `out`.
	func face(p: Array[Vector3], out: Vector3, c: Color) -> void:
		var n := (p[2] - p[0]).cross(p[1] - p[0])
		if n.dot(out) < 0.0: n = -n
		var o := verts.size()
		for v in p: _put(v, n, c)
		for i in range(1, p.size() - 1): _tri(o, o + i, o + i + 1)

	func box(t: Transform3D, size: Vector3, c: Color) -> void:
		for axis in 3:
			for s: float in [-0.5, 0.5]:
				var n := Vector3.ZERO
				n[axis] = s
				var u := Vector3.ZERO
				u[(axis + 1) % 3] = 0.5
				var v := Vector3.ZERO
				v[(axis + 2) % 3] = 0.5
				face([t * ((n - u - v) * size), t * ((n + u - v) * size), t * ((n + u + v) * size), t * ((n - u + v) * size)], t.basis * n, c)

	## Square upright post.
	func post(at: Vector3, wide: float, y0: float, y1: float, c: Color) -> void:
		box(Transform3D(Basis(), Vector3(at.x, (y0 + y1) / 2.0, at.z)), Vector3(wide, y1 - y0, wide), c)

	## Straight bar between two points.
	func beam(a: Vector3, b: Vector3, wide: float, thick: float, c: Color) -> void:
		var y := (b - a).normalized()
		var x := Vector3.RIGHT if absf(y.x) < 0.9 else Vector3.BACK
		var z := x.cross(y).normalized()
		box(Transform3D(Basis(y.cross(z), y, z), (a + b) / 2.0), Vector3(wide, (b - a).length(), thick), c)

	## Flat rectangle facing the +Z of t.
	func plate(t: Transform3D, r: Rect2, c: Color) -> void:
		face([t * Vector3(r.position.x, r.position.y, 0), t * Vector3(r.end.x, r.position.y, 0), t * Vector3(r.end.x, r.end.y, 0), t * Vector3(r.position.x, r.end.y, 0)], t.basis.z, c)

	func disc(t: Transform3D, r: float, sides: int, c: Color) -> void:
		var p: Array[Vector3] = []
		for i in sides:
			var a := (i + 0.5) * TAU / sides
			p.append(t * Vector3(cos(a) * r, sin(a) * r, 0))
		face(p, t.basis.z, c)

	## Outline in (z, y), stretched along X; `under` paints the faces that look down.
	func prism(line: Array[Vector2], long: float, c: Color, under: Color, x := 0.0) -> void:
		var mid := Vector2.ZERO
		for p in line: mid += p / line.size()
		for j in line.size():
			var a := line[j]
			var b := line[(j + 1) % line.size()]
			var o := Vector3(0, a.x - b.x, b.y - a.y)
			if j == 0 and o.dot(Vector3(0, (a.y + b.y) / 2.0 - mid.y, (a.x + b.x) / 2.0 - mid.x)) < 0.0:
				line.reverse()
				prism(line, long, c, under, x)
				return
			var h := long / 2.0
			face([Vector3(x - h, a.y, a.x), Vector3(x + h, a.y, a.x), Vector3(x + h, b.y, b.x), Vector3(x - h, b.y, b.x)], o, under if o.normalized().y < -0.5 else c)
		var tris := Geometry2D.triangulate_polygon(PackedVector2Array(line))
		for s: float in [-1.0, 1.0]:
			for i in range(0, tris.size(), 3):
				var q: Array[Vector3] = []
				for d in 3: q.append(Vector3(x + s * long / 2.0, line[tris[i + d]].y, line[tris[i + d]].x))
				face(q, Vector3(s, 0, 0), c)

	## Turned shape around the Y of t: profile of (radius, height) from the bottom up. One colour per
	## step, the last one goes on. Round across, with a crisp edge at every step.
	func lathe(t: Transform3D, line: Array[Vector2], sides: int, paint: Array[Color]) -> void:
		var nb := t.basis.inverse().transposed()
		for j in line.size() - 1:
			var a := line[j]
			var b := line[j + 1]
			var c := paint[mini(j, paint.size() - 1)]
			var o := verts.size()
			for i in sides + 1:
				var d := Vector3(sin(i * TAU / sides), 0, cos(i * TAU / sides))
				var n := nb * (d * (b.y - a.y) + Vector3.UP * (a.x - b.x))
				_put(t * (d * a.x + Vector3.UP * a.y), n, c)
				_put(t * (d * b.x + Vector3.UP * b.y), n, c)
			for i in sides:
				var k := o + i * 2
				if a.x > 0.0: _tri(k, k + 2, k + 1)
				if b.x > 0.0: _tri(k + 1, k + 2, k + 3)

	## Bent pipe through points; radii: one for all or one per point, float or Vector2 (across, up).
	func tube(points: Array[Vector3], radii: Array, sides: int, c: Color, closed := false) -> void:
		var o := verts.size()
		var x := Vector3.ZERO
		for j in points.size():
			var along := (points[mini(j + 1, points.size() - 1)] - points[maxi(j - 1, 0)]).normalized()
			if j == 0: x = Vector3.RIGHT if absf(along.x) < 0.9 else Vector3.BACK
			x = (x - along * x.dot(along)).normalized()
			var y := along.cross(x)
			var v: Variant = radii[mini(j, radii.size() - 1)]
			var r: Vector2 = v if v is Vector2 else Vector2.ONE * float(v)
			for i in sides:
				var a := i * TAU / sides
				_put(points[j] + x * cos(a) * r.x + y * sin(a) * r.y, x * cos(a) * r.y + y * sin(a) * r.x, c)
		for j in points.size() - 1:
			for i in sides:
				var a := o + j * sides + i
				var b := o + j * sides + (i + 1) % sides
				_tri(a, b, a + sides)
				_tri(b, b + sides, a + sides)
		if closed:
			for end: int in [0, points.size() - 1]:
				var p: Array[Vector3] = []
				for i in sides: p.append(verts[o + end * sides + i])
				face(p, points[end] - points[1 if end == 0 else end - 1], c)
