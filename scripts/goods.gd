class_name Goods extends RefCounted
## What people put out on the pavement: café tables, parasols, stalls, bicycles, scooters. Models for Furniture, in several looks each.
## As there: the foot at the origin, fronts face +Z, painted with vertex colours.

const LOOKS := {"cafe_table": 8, "cafe_parasol": 8, "bar_table": 4, "planter": 8, "menu_board": 4, "market_stall": 8, "kiosk_front": 4, "flower_stand": 4, "fruit_stand": 4, "bicycle": 8, "scooter": 8, "bike_rack": 8}
## Where people sit: x, height of the seat, z and the way they look (0: to the front).
const SEATS := {
	"bench": [[-0.48, 0.47, 0.02, 0.0], [0.42, 0.47, 0.02, 0.0]],
	"shelter": [[-0.25, 0.50, -0.40, 0.0], [0.72, 0.50, -0.40, 0.0]],
	"tram_shelter": [[-1.8, 0.50, -0.40, 0.0], [-0.9, 0.50, -0.40, 0.0], [1.0, 0.50, -0.40, 0.0]],
	"picnic_table": [[-0.45, 0.48, -0.74, 0.0], [0.45, 0.48, -0.74, 0.0], [-0.4, 0.48, 0.74, PI], [0.5, 0.48, 0.74, PI]],
	"cafe_table": [[-0.56, 0.46, 0.0, PI / 2.0], [0.56, 0.46, 0.0, -PI / 2.0]],
	"cafe_parasol": [[-0.72, 0.46, 0.0, PI / 2.0], [0.72, 0.46, 0.0, -PI / 2.0], [0.0, 0.46, -0.72, 0.0], [0.0, 0.46, 0.72, PI]],
}
## And where they stand.
const STANDS := {
	"bar_table": [[-0.62, 0.0, 0.05, PI / 2.0], [0.6, 0.0, -0.1, -PI / 2.0], [0.05, 0.0, -0.64, 0.0]],
	"bus_pole": [[-0.75, 0.0, 0.1, 0.4], [-1.5, 0.0, 0.0, -0.3]],
	"tram_pole": [[-0.8, 0.0, 0.0, 0.3], [-1.6, 0.0, 0.1, -0.5], [-2.3, 0.0, -0.1, 0.2]],
	"shelter": [[-0.9, 0.0, 0.15, 0.3], [1.35, 0.0, 0.1, -0.4]],
	"tram_shelter": [[-2.1, 0.0, 0.25, 0.4], [0.1, 0.0, 0.2, -0.2], [2.2, 0.0, 0.2, 0.1]],
	"market_stall": [[-0.5, 0.0, 1.5, PI], [0.55, 0.0, 1.55, PI + 0.2]],
	"kiosk_front": [[0.2, 0.0, 0.95, PI - 0.3]],
	"fruit_stand": [[0.3, 0.0, 0.9, PI]],
	"flower_stand": [[-0.3, 0.0, 0.9, PI + 0.2]],
}
const CLOTH := [["d9483b", "f7efe0"], ["f4ead2", "e3d3ae"], ["2f6f57", "f2ecd9"], ["2b4678", "e9eef5"], ["ee9a3a", "fbf0d8"], ["8f2f3c", "f1dfc6"], ["3d8f97", "f5f1e4"], ["f2c33d", "fdf6df"]]
const FRAMES := ["2f3550", "c8453a", "3f8f86", "e9e4d6", "4f79b8", "d99a36", "6a9b55", "8a5fa8"]
const SCOOTERS := ["39c0a0", "f07f3c", "7a5fc0", "f2d13b", "e9e4d6", "d8577f"]
const LEAF := Color("4f9f46")
const BLOOM := ["ff6f91", "ffd23c", "f4f1ff", "b58bea", "ff5a4a", "ff9f45"]


static func build(what: String, k: Furniture.Kit, look: int) -> void:
	match what:
		"cafe_table": _cafe_table(k, look)
		"cafe_parasol": _cafe_parasol(k, look)
		"bar_table": _bar_table(k, look)
		"planter": _planter(k, look)
		"menu_board": _menu_board(k, look)
		"market_stall": _stall(k, look)
		"kiosk_front": _kiosk(k, look)
		"flower_stand": _flowers(k, look)
		"fruit_stand": _fruit(k, look)
		"bicycle": bicycle(k, Transform3D(Basis(Vector3.BACK, 0.09), Vector3.ZERO), look)
		"scooter": _scooter(k, look)


static func _chair(k: Furniture.Kit, t: Transform3D, seat: Color, frame: Color) -> void:
	k.box(t * Transform3D(Basis(), Vector3(0, 0.45, 0)), Vector3(0.40, 0.035, 0.38), seat)
	k.box(t * Transform3D(Basis(Vector3.RIGHT, -0.16), Vector3(0, 0.70, -0.21)), Vector3(0.38, 0.26, 0.03), seat)
	for x: float in [-0.17, 0.17]:
		k.beam(t * Vector3(x, 0.0, 0.17), t * Vector3(x, 0.44, 0.15), 0.028, 0.028, frame)
		k.beam(t * Vector3(x, 0.0, -0.20), t * Vector3(x, 0.80, -0.22), 0.028, 0.028, frame)


static func _cup(k: Furniture.Kit, at: Vector3, kind: int) -> void:
	var t := Transform3D(Basis(), at)
	if kind == 0: k.lathe(t, [Vector2(0.055, 0.0), Vector2(0.03, 0.012), Vector2(0.042, 0.075), Vector2(0, 0.07)], 6, [Color("f6f7f4"), Color("f6f7f4"), Color("5a3a28")])
	elif kind == 1: k.lathe(t, [Vector2(0.033, 0.0), Vector2(0.036, 0.10), Vector2(0.036, 0.135), Vector2(0, 0.14)], 6, [Color("7a3a1c"), Color("fff6e0"), Color("fff6e0")])      # Altbier
	else: k.lathe(t, [Vector2(0.03, 0.0), Vector2(0.045, 0.15), Vector2(0, 0.14)], 6, [Color("f2a93c"), Color("fbe6b8")])


static func _cafe_table(k: Furniture.Kit, look: int) -> void:
	var dark := Color("3b4254")
	k.lathe(Transform3D(), [Vector2(0.03, Furniture.DEEP), Vector2(0.03, 0.02), Vector2(0.21, 0.03), Vector2(0.03, 0.07), Vector2(0.03, 0.70)], 7, [dark])
	k.lathe(Transform3D(), [Vector2(0, 0.70), Vector2(0.32, 0.70), Vector2(0.32, 0.735), Vector2(0, 0.735)], 10, [dark, dark, Color("e9e2d2") if look % 2 == 0 else Color("b9804f")])
	for s: float in [-1.0, 1.0]:
		_chair(k, Transform3D(Basis(Vector3.UP, -s * PI / 2.0), Vector3(s * 0.56, 0, 0)), Color(CLOTH[look][0]).lerp(Color("c9a878"), 0.5 if look % 3 else 0.0), dark)
		_cup(k, Vector3(s * 0.15, 0.735, 0.06 * s), look % 3)


static func _cafe_parasol(k: Furniture.Kit, look: int) -> void:
	var dark := Color("4a4f5e")
	k.box(Transform3D(Basis(), Vector3(0, -0.16, 0)), Vector3(0.42, 0.48, 0.42), dark)
	k.lathe(Transform3D(), [Vector2(0.026, 0.05), Vector2(0.026, 2.50), Vector2(0.045, 2.54), Vector2(0, 2.62)], 6, [Color("d8c39a")])
	k.lathe(Transform3D(), [Vector2(0.03, 0.70), Vector2(0.42, 0.70), Vector2(0.42, 0.735), Vector2(0.03, 0.735)], 8, [dark, dark, Color("c08a55") if look % 2 == 0 else Color("e9e2d2")])
	var wood := Color("c89a63") if look % 2 == 0 else Color(CLOTH[look][0]).lerp(Color("55606c"), 0.4)
	for i in 4:
		var a := i * PI / 2.0
		_chair(k, Transform3D(Basis(Vector3.UP, a + PI), Vector3(sin(a), 0, cos(a)) * 0.74), wood, dark)
		if i != look % 4: _cup(k, Vector3(sin(a + 0.2), 0, cos(a + 0.2)) * 0.27 + Vector3.UP * 0.735, (look + i) % 3)
	var c := Color(CLOTH[look][0])
	var d := Color(CLOTH[look][1])
	const N := 8
	for i in N:                       # the canopy with its hem, seen from above and below
		var a := (i + 0.5) * TAU / N
		var b := (i + 1.5) * TAU / N
		var p := Vector3(sin(a) * 1.24, 2.14, cos(a) * 1.24)
		var q := Vector3(sin(b) * 1.24, 2.14, cos(b) * 1.24)
		var top := Vector3(0, 2.52, 0)
		var tone := c if i % 2 == 0 or look in [1, 3] else d
		var up := Vector3((p.x + q.x) / 2.0, 1.5, (p.z + q.z) / 2.0)
		k.face([top, p, q], up, tone)
		k.face([top + Vector3.DOWN * 0.10, p + Vector3.DOWN * 0.07, q + Vector3.DOWN * 0.07], -up, tone.darkened(0.25))
		var out := (p + q) * Vector3(1, 0, 1)
		var low := Vector3.DOWN * 0.13
		k.face([p, q, q + low, p + low], out, tone)
		k.face([p * Vector3(0.96, 1, 0.96), q * Vector3(0.96, 1, 0.96), q * Vector3(0.96, 1, 0.96) + low, p * Vector3(0.96, 1, 0.96) + low], -out, tone.darkened(0.25))


static func _bar_table(k: Furniture.Kit, look: int) -> void:
	var dark := Color("3b4254")
	k.lathe(Transform3D(), [Vector2(0.03, Furniture.DEEP), Vector2(0.03, 0.02), Vector2(0.27, 0.03), Vector2(0.035, 0.08), Vector2(0.035, 1.08)], 7, [dark])
	k.lathe(Transform3D(), [Vector2(0, 1.07), Vector2(0.36, 1.07), Vector2(0.36, 1.11), Vector2(0, 1.11)], 10, [dark, dark, Color("a9713f")])
	for i in 2 + look % 3: _cup(k, Vector3(sin(i * 2.1 + look), 0, cos(i * 2.1 + look)) * 0.22 + Vector3.UP * 1.11, 1)
	k.box(Transform3D(Basis(Vector3.UP, 0.4), Vector3(0.02, 1.145, 0.0)), Vector3(0.10, 0.07, 0.07), Color("f2ecd9"))


## A round head of leaves or flowers.
static func _tuft(k: Furniture.Kit, at: Vector3, r: float, c: Color) -> void:
	k.lathe(Transform3D(Basis(Vector3.UP, at.x * 9.0), at), [Vector2(0, -r * 0.7), Vector2(r * 0.85, -r * 0.25), Vector2(r, r * 0.25), Vector2(r * 0.6, r * 0.8), Vector2(0, r)], 6, [c.darkened(0.2), c, c, c.lightened(0.1)])


static func _planter(k: Furniture.Kit, look: int) -> void:
	var c: Color = [Color("5c6270"), Color("b0714a"), Color("d8d2c3"), Color("7a5a43")][look % 4]
	if look % 2 == 0:
		k.box(Transform3D(Basis(), Vector3(0, 0.05, 0)), Vector3(0.80, 0.90, 0.36), c)
		for i in 5:
			var p := Vector3(-0.32 + i * 0.16, 0.62 + 0.05 * sin(i * 2.4), 0.03 * cos(i * 3.0))
			_tuft(k, p, 0.17, LEAF.lerp(Color("7cc15a"), fmod(i * 0.37, 1.0)))
			if look < 6: _tuft(k, p + Vector3(0.05, 0.15, 0.08), 0.06, Color(Color(BLOOM[(look + i) % 6]), 247.0 / 255.0))      # the shader knows them by that
	else:                             # a round box tree in a pot
		k.lathe(Transform3D(), [Vector2(0.20, Furniture.DEEP), Vector2(0.20, 0.0), Vector2(0.27, 0.42), Vector2(0.30, 0.42), Vector2(0.30, 0.48), Vector2(0, 0.46)], 8, [c, c, c, c, Color("5b4433")])
		k.tube([Vector3(0, 0.44, 0), Vector3(0, 0.85, 0)], [0.03], 5, Color("8b5a44"))
		_tuft(k, Vector3(0, 1.08, 0), 0.27 + look * 0.012, LEAF)


static func _menu_board(k: Furniture.Kit, look: int) -> void:
	for s: float in [-1.0, 1.0]:
		var t := Transform3D(Basis(Vector3.UP, 0.0 if s > 0.0 else PI) * Basis(Vector3.RIGHT, -0.13), Vector3(0, 0.0, s * 0.15))
		k.box(t.translated_local(Vector3(0, 0.27, 0)), Vector3(0.52, 1.34, 0.03), Color("9a6238"))
		var f := t.translated_local(Vector3(0, 0, 0.018))
		k.plate(f, Rect2(-0.22, 0.10, 0.44, 0.78), Color("2b3038"))
		f = f.translated_local(Vector3(0, 0, 0.006))
		k.plate(f, Rect2(-0.14, 0.76, 0.28, 0.05), Color(BLOOM[look + 1]))
		for i in 5: k.plate(f, Rect2(-0.17, 0.64 - i * 0.09, 0.20 + 0.13 * absf(sin(i * 2.0 + look)), 0.022), Color("f1efe6"))
		if look % 2 == 0: k.disc(f.translated_local(Vector3(0.09, 0.20, 0)), 0.05, 8, Color("ffd23c"))


static func _crate(k: Furniture.Kit, t: Transform3D, goods: Color) -> void:
	k.box(t, Vector3(0.44, 0.16, 0.34), Color("c99a5f"))
	for i in 6:
		var p := t * Vector3(-0.14 + (i % 3) * 0.14, 0.09, -0.08 + (i / 3) * 0.16)
		k.lathe(Transform3D(Basis(), p), [Vector2(0.075, -0.02), Vector2(0.06, 0.05), Vector2(0, 0.075)], 5, [goods.darkened(0.12) if i % 2 else goods, goods])


static func _awning(k: Furniture.Kit, wide: float, back: float, front: float, high: float, low: float, look: int) -> void:
	const N := 6
	for i in N:
		var a := lerpf(-wide / 2.0, wide / 2.0, i / float(N))
		var b := lerpf(-wide / 2.0, wide / 2.0, (i + 1) / float(N))
		var tone := Color(CLOTH[look][i % 2])
		var q: Array[Vector3] = [Vector3(a, high, back), Vector3(b, high, back), Vector3(b, low, front), Vector3(a, low, front)]
		k.face(q, Vector3(0, 1, 0.2), tone)
		var under: Array[Vector3] = []
		for p in q: under.append(p + Vector3.DOWN * 0.07)
		k.face(under, Vector3(0, -1, -0.2), tone.darkened(0.25))
		var hem: Array[Vector3] = [Vector3(a, low, front), Vector3(b, low, front), Vector3(b, low - 0.16, front), Vector3((a + b) / 2.0, low - 0.21, front), Vector3(a, low - 0.16, front)]
		k.face(hem, Vector3.BACK, tone)
		var inner: Array[Vector3] = []
		for p in hem: inner.append(p + Vector3.FORWARD * 0.05)
		k.face(inner, Vector3.FORWARD, tone.darkened(0.25))


static func _stall(k: Furniture.Kit, look: int) -> void:
	var pole := Color("c3c9d6")
	for x: float in [-1.4, 1.4]:
		k.post(Vector3(x, 0, -0.95), 0.05, Furniture.DEEP, 2.62, pole)
		k.post(Vector3(x, 0, 0.60), 0.05, Furniture.DEEP, 2.36, pole)
	_awning(k, 3.0, -1.0, 1.15, 2.66, 2.28, look)
	k.box(Transform3D(Basis(), Vector3(0, 0.40, 0.35)), Vector3(2.7, 0.80, 0.80), Color(CLOTH[look][0]).darkened(0.15))
	k.box(Transform3D(Basis(), Vector3(0, 0.82, 0.35)), Vector3(2.8, 0.05, 0.92), Color("b9804f"))
	var kinds: Array = [["e8453a", "f2a93c", "8cc24a", "f4d43c", "7a4f9e"], ["6fae45", "f07f3c", "e9e4d6", "c8453a", "4f8f46"], ["f0d9a0", "d9a25a", "b9743c", "f0d9a0", "d9a25a"], ["f2d13b", "f4ead2", "e8b84a", "f2d13b", "f6f1dc"]]
	for i in 5:
		if look % 4 == 3 and look > 4: _tuft(k, Vector3(-1.1 + i * 0.55, 1.05, 0.35), 0.2, Color(BLOOM[i % 6]))
		else:
			var tilt := Transform3D(Basis(Vector3.RIGHT, 0.32), Vector3(-1.1 + i * 0.55, 1.02, 0.42))
			_crate(k, tilt, Color(str(kinds[look % 4][i])))
	k.box(Transform3D(Basis(), Vector3(0.95, 0.96, -0.02)), Vector3(0.26, 0.24, 0.22), Color("e6e9ee"))      # the scales
	k.plate(Transform3D(Basis(), Vector3(0, 2.02, -0.96)), Rect2(-0.7, -0.16, 1.4, 0.32), Color("f6f1dc"))
	k.plate(Transform3D(Basis(), Vector3(0, 2.02, -0.95)), Rect2(-0.5, -0.05, 1.0, 0.09), Color(CLOTH[look][0]))


## In front of a Büdchen: papers in a rack, a sign with ice lollies, crates of empties.
static func _kiosk(k: Furniture.Kit, look: int) -> void:
	var steel := Color("8b94a6")
	for x: float in [-0.62, 0.0]: k.beam(Vector3(x, 0, -0.18), Vector3(x, 1.25, -0.26), 0.03, 0.03, steel)
	for row in 3:
		var t := Transform3D(Basis(Vector3.RIGHT, -0.42), Vector3(-0.31, 0.36 + row * 0.36, -0.10 - row * 0.05))
		k.box(t, Vector3(0.64, 0.30, 0.03), steel)
		for i in 3:
			var f := t.translated_local(Vector3(-0.21 + i * 0.21, 0.01, 0.018))
			k.plate(f, Rect2(-0.095, -0.12, 0.19, 0.25), Color("f4f1e6"))
			f = f.translated_local(Vector3(0, 0, 0.005))
			k.plate(f, Rect2(-0.08, 0.06, 0.16, 0.05), Color(["d8433c", "2b4678", "23273a", "e88a3c"][(row + i + look) % 4] as String))
			k.plate(f, Rect2(-0.08, -0.09, 0.09, 0.11), Color("9aa6b8"))
	k.lathe(Transform3D(Basis(), Vector3(0.38, 0, 0.0)), [Vector2(0.16, Furniture.DEEP), Vector2(0.16, 0.04), Vector2(0.02, 0.07), Vector2(0.02, 1.0)], 7, [steel])
	k.box(Transform3D(Basis(), Vector3(0.38, 1.0, 0.0)), Vector3(0.46, 0.70, 0.03), Color("f6f7f4"))
	for s: float in [1.0, -1.0]:
		var f := Transform3D(Basis(Vector3.UP, 0.0 if s > 0.0 else PI), Vector3(0.38, 1.0, s * 0.02))
		k.plate(f, Rect2(-0.20, 0.20, 0.40, 0.11), Color(["3f78c9", "d8433c", "3d8f97", "8a5fa8"][look] as String))
		for i in 6:
			var c := Vector2(-0.14 + (i % 3) * 0.14, 0.03 - (i / 3) * 0.24)
			k.plate(f, Rect2(c.x - 0.008, c.y - 0.13, 0.016, 0.06), Color("d8b98a"))
			k.plate(f, Rect2(c.x - 0.035, c.y - 0.08, 0.07, 0.15), Color(BLOOM[(i + look) % 6]))
	for i in 2: k.box(Transform3D(Basis(Vector3.UP, 0.1 * i), Vector3(0.42, 0.13 + i * 0.26, -0.36)), Vector3(0.38, 0.25, 0.28), [Color("b9743c"), Color("3f8f5a")][(i + look) % 2] as Color)


static func _flowers(k: Furniture.Kit, look: int) -> void:
	for row in 2:
		k.box(Transform3D(Basis(), Vector3(0, 0.14 + row * 0.26, 0.16 - row * 0.36)), Vector3(1.5, 0.05 + row * 0.02, 0.34), Color("a9713f"))
		for x: float in [-0.7, 0.7]: k.post(Vector3(x, 0, 0.16 - row * 0.36), 0.04, 0.0, 0.14 + row * 0.26, Color("7a5a43"))
		for i in 4:
			var p := Vector3(-0.54 + i * 0.36, 0.17 + row * 0.26, 0.16 - row * 0.36)
			k.lathe(Transform3D(Basis(), p), [Vector2(0.09, 0.0), Vector2(0.12, 0.24), Vector2(0, 0.22)], 7, [[Color("5c6270"), Color("b8c2c8"), Color("3f8f86")][(i + row) % 3] as Color, LEAF.darkened(0.2)])
			_tuft(k, p + Vector3.UP * 0.32, 0.15, LEAF)
			for j in 3: _tuft(k, p + Vector3(cos(j * 2.1) * 0.09, 0.44, sin(j * 2.1) * 0.09), 0.062, Color(BLOOM[(i + row * 2 + look) % 6]))


static func _fruit(k: Furniture.Kit, look: int) -> void:
	for x: float in [-0.7, 0.7]:
		k.beam(Vector3(x, 0, 0.30), Vector3(x, 0.45, 0.30), 0.04, 0.04, Color("7a5a43"))
		k.beam(Vector3(x, 0, -0.34), Vector3(x, 0.85, -0.34), 0.04, 0.04, Color("7a5a43"))
	for row in 2:
		for i in 3: _crate(k, Transform3D(Basis(Vector3.RIGHT, 0.45), Vector3(-0.47 + i * 0.47, 0.50 + row * 0.24, 0.18 - row * 0.36)), Color(["e8453a", "f2a93c", "8cc24a", "f4d43c", "7a4f9e", "f07f3c"][(i + row * 3 + look) % 6] as String))


## A parked bicycle along Z, front to +Z.
static func bicycle(k: Furniture.Kit, t: Transform3D, look: int) -> void:
	var c := Color(FRAMES[look % 8])
	var black := Color("23273a")
	var low := look % 3 == 1                  # a low top tube
	for z: float in [-0.52, 0.52]:
		var ring: Array[Vector3] = []
		for i in 13: ring.append(t * Vector3(0, 0.34 + sin(i * TAU / 12.0) * 0.32, z + cos(i * TAU / 12.0) * 0.32))
		k.tube(ring, [0.021 * t.basis.x.length()], 3, black)
		k.box(t * Transform3D(Basis(), Vector3(0, 0.34, z)), Vector3(0.09, 0.05, 0.05), Color("8b94a6"))
		if look % 2 == 0:                      # mudguard
			var arc: Array[Vector3] = []
			for i in 6: arc.append(t * Vector3(0, 0.34 + sin(0.5 + i * 0.42) * 0.37, z - cos(0.5 + i * 0.42) * 0.37))
			k.tube(arc, [Vector2(0.026, 0.006)], 4, c.darkened(0.2))
	var bb := Vector3(0, 0.30, -0.06)
	var seat := Vector3(0, 0.80, -0.22)
	var head := Vector3(0, 0.84 if not low else 0.80, 0.36)
	for x: Array in [[bb, seat, 0.017], [bb, head - Vector3(0, 0.1, -0.02), 0.019], [seat - Vector3(0, 0.12 if not low else 0.32, -0.03), head - Vector3(0, 0.03, 0), 0.016], [bb, Vector3(0, 0.34, -0.52), 0.011], [seat - Vector3(0, 0.1, 0), Vector3(0, 0.34, -0.52), 0.010], [head + Vector3(0, 0.08, -0.02), Vector3(0, 0.34, 0.52), 0.015]]:
		k.tube([t * (x[0] as Vector3), t * (x[1] as Vector3)], [x[2]], 4, c)
	k.tube([t * seat, t * (seat + Vector3(0, 0.12, -0.03))], [0.012], 4, Color("8b94a6"))
	k.box(t * Transform3D(Basis(), seat + Vector3(0, 0.14, -0.02)), Vector3(0.13, 0.05, 0.25), black)
	k.tube([t * (head + Vector3(-0.28, 0.17, -0.12)), t * (head + Vector3(-0.12, 0.15, 0.0)), t * (head + Vector3(0.12, 0.15, 0.0)), t * (head + Vector3(0.28, 0.17, -0.12))], [0.013], 4, black)
	k.tube([t * (head + Vector3(0, 0.05, -0.01)), t * (head + Vector3(0, 0.16, 0.0))], [0.013], 4, Color("8b94a6"))
	k.tube([t * (bb + Vector3(-0.09, 0.15, 0.03)), t * (bb + Vector3(0.09, -0.15, -0.03))], [0.012], 4, black)
	k.box(t * Transform3D(Basis(), head + Vector3(0, 0.0, 0.10)), Vector3(0.06, 0.06, 0.06), Color("f6f7f4"))
	if look in [1, 4, 6]: k.box(t * Transform3D(Basis(), head + Vector3(0, 0.05, 0.24)), Vector3(0.32, 0.22, 0.24), Color("b9804f"))
	if look in [0, 1, 3, 4, 7]:                # luggage rack
		k.box(t * Transform3D(Basis(), Vector3(0, 0.72, -0.55)), Vector3(0.12, 0.02, 0.36), black)
		k.tube([t * Vector3(0, 0.71, -0.60), t * Vector3(0, 0.34, -0.52)], [0.008], 3, black)
	if look == 3: k.box(t * Transform3D(Basis(), Vector3(0.12, 0.56, -0.56)), Vector3(0.12, 0.30, 0.34), Color("e88a3c"))
	k.beam(t * Vector3(0, 0.28, -0.12), t * Vector3(-0.10, 0.0 - 0.02, -0.14), 0.012, 0.012, Color("8b94a6"))


static func _scooter(k: Furniture.Kit, look: int) -> void:
	var c := Color(SCOOTERS[look % 6])
	var black := Color("23273a")
	var t := Transform3D(Basis(Vector3.BACK, 0.10), Vector3.ZERO)
	if look >= 6: t = Transform3D(Basis(Vector3.BACK, 1.38), Vector3(0.45, 0.06, 0))      # fallen over
	k.box(t * Transform3D(Basis(), Vector3(0, 0.14, -0.10)), Vector3(0.18, 0.06, 0.66), black)
	k.plate(t * Transform3D(Basis(Vector3.RIGHT, -PI / 2.0), Vector3(0, 0.172, -0.10)), Rect2(-0.07, -0.30, 0.14, 0.60), Color("4a4f5e"))
	k.tube([t * Vector3(0, 0.15, 0.20), t * Vector3(0, 0.24, 0.36), t * Vector3(0, 0.62, 0.40), t * Vector3(0, 1.12, 0.31)], [0.03, 0.03, 0.026, 0.022], 5, c)
	k.tube([t * Vector3(-0.23, 1.13, 0.28), t * Vector3(0.23, 1.13, 0.28)], [0.016], 5, black)
	k.box(t * Transform3D(Basis(), Vector3(0, 1.14, 0.31)), Vector3(0.09, 0.05, 0.08), black)
	k.box(t * Transform3D(Basis(), Vector3(0, 0.24, -0.42)), Vector3(0.10, 0.03, 0.22), c)
	for z: float in [0.44, -0.46]: k.lathe(t * Transform3D(Basis(Vector3.BACK, PI / 2.0), Vector3(0.025, 0.11, z)), [Vector2(0, 0), Vector2(0.11, 0), Vector2(0.11, 0.05), Vector2(0, 0.05)], 9, [Color("8b94a6"), black, Color("8b94a6")])
	k.beam(t * Vector3(0.0, 0.14, -0.05), t * Vector3(-0.13, 0.0, -0.05), 0.016, 0.016, Color("8b94a6"))


## The bicycles in a rack, by look: none to four.
static func in_rack(k: Furniture.Kit, look: int) -> void:
	for i: int in [[], [1], [0, 3], [2, 4], [1, 3, 4], [0, 1, 2, 5], [5], [0, 2, 3]][look]:
		var x: float = [-1.0, -0.78, -0.12, 0.12, 0.78, 1.0][i]
		bicycle(k, Transform3D(Basis(Vector3.UP, PI if (i + look) % 2 else 0.0) * Basis(Vector3.BACK, 0.05), Vector3(x, 0, 0.12 * sin(i * 2.7 + look))), (i * 3 + look) % 8)
