class_name GardenModels extends RefCounted
## What stands in gardens, on playgrounds and meadows. Middle at the ground, front towards +z, vertex colours. Metres.

const WOOD := Color("a87f55")
const PALE := Color("d2b183")
const STEEL := Color("9aa3ad")
const RED := Color("d6463c")
const BLUE := Color("3f7fc4")
const YELLOW := Color("f2c23a")
const GREEN := Color("4d9d57")
const ROPE := Color("3e6fa8")
const WHITE := Color("f3f2ec")


static func make(what: String) -> ArrayMesh:
	if what in ["flowers", "roses", "ball", "lavender"]:
		return _plants(what)
	var k := Furniture.Kit.new()
	match what:
		"swing": _swing(k)
		"slide": _slide(k)
		"net_tower": _net_tower(k)
		"climber": _climber(k)
		"seesaw": _seesaw(k)
		"rocker": _rocker(k)
		"sandbox": _sandbox(k)
		"balance": _balance(k)
		"hoop": _hoop(k)
		"table_tennis": _table_tennis(k)
		"shed": _shed(k)
		"greenhouse": _greenhouse(k)
		"trampoline": _trampoline(k)
		"dryer": _dryer(k)
		"terrace": _terrace(k)
		"beans": _beans(k)
		"compost": _compost(k)
		"sheep": _sheep(k)
	return k.mesh()


static func _at(x: float, y: float, z: float) -> Transform3D:
	return Transform3D(Basis(), Vector3(x, y, z))


static func _swing(k: Furniture.Kit) -> void:
	for x: float in [-1.9, 1.9]:
		for z: float in [-0.9, 0.9]:
			k.beam(Vector3(x * 1.08, 0, z), Vector3(x, 2.35, 0), 0.10, 0.10, PALE)
	k.beam(Vector3(-2.1, 2.35, 0), Vector3(2.1, 2.35, 0), 0.13, 0.13, PALE)
	for seat: Array in [[-0.85, 0.0, Color("39404d")], [0.85, 0.45, RED]]:
		for d: float in [-0.22, 0.22]:
			k.beam(Vector3(seat[0] + d, 2.3, 0), Vector3(seat[0] + d, 0.5 + absf(seat[1]) * 0.15, seat[1]), 0.02, 0.02, STEEL)
		k.box(_at(seat[0], 0.48 + absf(seat[1]) * 0.15, seat[1]), Vector3(0.5, 0.05, 0.2), seat[2])


static func _slide(k: Furniture.Kit) -> void:
	for x: float in [-0.6, 0.6]:
		for z: float in [-1.9, -0.7]:
			k.post(Vector3(x, 0, z), 0.11, 0.0, 2.9 if z < -1.0 else 2.9, PALE)
	k.box(_at(0, 1.55, -1.3), Vector3(1.3, 0.09, 1.3), WOOD)
	for x: float in [-0.6, 0.6]: k.box(_at(x, 1.95, -1.3), Vector3(0.05, 0.6, 1.1), BLUE)
	k.face([Vector3(-0.85, 2.8, -2.2), Vector3(-0.85, 2.8, -0.4), Vector3(0, 3.55, -0.4), Vector3(0, 3.55, -2.2)], Vector3(-1, 1, 0), RED)
	k.face([Vector3(0.85, 2.8, -2.2), Vector3(0.85, 2.8, -0.4), Vector3(0, 3.55, -0.4), Vector3(0, 3.55, -2.2)], Vector3(1, 1, 0), RED)
	k.face([Vector3(-0.85, 2.8, -2.2), Vector3(-0.85, 2.8, -0.4), Vector3(0, 3.5, -0.4), Vector3(0, 3.5, -2.2)], Vector3(1, -1, 0), RED.darkened(0.25))
	k.face([Vector3(0.85, 2.8, -2.2), Vector3(0.85, 2.8, -0.4), Vector3(0, 3.5, -0.4), Vector3(0, 3.5, -2.2)], Vector3(-1, -1, 0), RED.darkened(0.25))
	k.beam(Vector3(0, 1.55, -0.65), Vector3(0, 0.38, 1.35), 0.56, 0.05, YELLOW)
	k.beam(Vector3(0, 0.38, 1.35), Vector3(0, 0.30, 1.95), 0.56, 0.05, YELLOW)
	for x: float in [-0.3, 0.3]:
		k.beam(Vector3(x, 1.68, -0.65), Vector3(x, 0.50, 1.35), 0.05, 0.20, YELLOW.darkened(0.1))
		k.post(Vector3(x, 0, 1.3), 0.05, 0.0, 0.4, STEEL)
	for i in 5: k.beam(Vector3(-0.35, 0.3 + i * 0.28, -2.45 + i * 0.11), Vector3(0.35, 0.3 + i * 0.28, -2.45 + i * 0.11), 0.06, 0.06, WOOD)
	for x: float in [-0.38, 0.38]: k.beam(Vector3(x, 0, -2.56), Vector3(x, 1.6, -1.95), 0.07, 0.07, PALE)


## A mast with a pyramid of ropes.
static func _net_tower(k: Furniture.Kit) -> void:
	const N := 6
	k.post(Vector3.ZERO, 0.16, 0.0, 4.3, STEEL)
	for i in N:
		var a := i * TAU / N
		var b := (i + 1) * TAU / N
		var foot := Vector3(cos(a), 0, sin(a)) * 2.5
		var next := Vector3(cos(b), 0, sin(b)) * 2.5
		k.beam(foot, Vector3(0, 4.2, 0), 0.035, 0.035, RED)
		for y: float in [0.15, 0.32, 0.5, 0.68, 0.84]:
			var top := Vector3(0, 4.2, 0)
			k.beam(foot.lerp(top, y), next.lerp(top, y), 0.03, 0.03, ROPE)
			if y < 0.6: k.beam(foot.lerp(next, 0.5).lerp(top, y), foot.lerp(next, 0.5).lerp(top, y + 0.17), 0.025, 0.025, ROPE)


static func _climber(k: Furniture.Kit) -> void:
	for x: float in [-1.6, 0.0, 1.6]:
		for z: float in [-0.7, 0.7]:
			k.post(Vector3(x, 0, z), 0.10, 0.0, 2.2, [RED, YELLOW, BLUE][int(x / 1.6) + 1])
	for z: float in [-0.7, 0.7]:
		k.beam(Vector3(-1.6, 2.15, z), Vector3(1.6, 2.15, z), 0.07, 0.07, STEEL)
		for y: float in [0.5, 1.0, 1.5]: k.beam(Vector3(-1.6, y, z), Vector3(0, y, z), 0.05, 0.05, STEEL)
	for i in 9: k.beam(Vector3(-1.6 + i * 0.4, 2.15, -0.7), Vector3(-1.6 + i * 0.4, 2.15, 0.7), 0.045, 0.045, STEEL)
	k.box(_at(0.8, 0.95, 0.72), Vector3(1.5, 1.5, 0.05), GREEN)
	for g: Array in [[0.35, 0.5, RED], [1.0, 0.7, YELLOW], [0.6, 1.05, BLUE], [1.25, 1.25, RED], [0.4, 1.5, YELLOW]]:
		k.box(_at(g[0], g[1], 0.78), Vector3(0.12, 0.09, 0.08), g[2])


static func _seesaw(k: Furniture.Kit) -> void:
	k.box(_at(0, 0.25, 0), Vector3(0.3, 0.5, 0.35), BLUE)
	k.beam(Vector3(-1.7, 0.28, 0), Vector3(1.7, 0.80, 0), 0.12, 0.16, PALE)
	for s: float in [-1.0, 1.0]:
		var y := 0.54 + s * 0.26
		k.box(_at(s * 1.5, y + 0.09, 0), Vector3(0.4, 0.06, 0.26), RED)
		k.beam(Vector3(s * 1.15, y + 0.32, -0.2), Vector3(s * 1.15, y + 0.32, 0.2), 0.04, 0.04, STEEL)
		k.post(Vector3(s * 1.15, 0, 0), 0.04, y, y + 0.33, STEEL)


## A chicken on a spring.
static func _rocker(k: Furniture.Kit) -> void:
	for i in 5: k.box(_at(0, 0.06 + i * 0.08, 0), Vector3(0.22, 0.035, 0.22), STEEL.darkened(0.2))
	for x: float in [-0.13, 0.13]:
		k.box(_at(x, 0.72, 0), Vector3(0.05, 0.5, 0.75), YELLOW)
		k.box(_at(x, 1.05, 0.32), Vector3(0.05, 0.3, 0.26), YELLOW)
		k.box(_at(x, 1.22, 0.30), Vector3(0.06, 0.10, 0.18), RED)
		k.box(_at(x, 1.03, 0.50), Vector3(0.06, 0.07, 0.12), Color("e8853a"))
	k.box(_at(0, 0.74, -0.08), Vector3(0.26, 0.05, 0.3), RED)
	k.beam(Vector3(-0.28, 0.95, 0.2), Vector3(0.28, 0.95, 0.2), 0.04, 0.04, STEEL)


static func _sandbox(k: Furniture.Kit) -> void:
	k.box(_at(0, 0.09, 0), Vector3(2.5, 0.18, 2.5), Color("ecd6a0"))
	for s: float in [-1.0, 1.0]:
		k.box(_at(s * 1.3, 0.16, 0), Vector3(0.24, 0.32, 2.84), WOOD)
		k.box(_at(0, 0.16, s * 1.3), Vector3(2.4, 0.32, 0.24), WOOD)
	k.lathe(_at(0.4, 0.18, 0.3), [Vector2(0.30, 0.0), Vector2(0.17, 0.22), Vector2(0.0, 0.24)], 9, [Color("dcc488")])
	k.lathe(_at(-0.5, 0.18, -0.2), [Vector2(0.10, 0.0), Vector2(0.14, 0.20), Vector2(0.0, 0.2)], 9, [RED])


## Trunks and stepping posts to balance on.
static func _balance(k: Furniture.Kit) -> void:
	k.beam(Vector3(-2.2, 0.35, -0.5), Vector3(0.2, 0.5, 0.1), 0.24, 0.22, WOOD)
	for p: Vector2 in [Vector2(-2.0, -0.45), Vector2(0.0, 0.05)]: k.post(Vector3(p.x, 0, p.y), 0.16, 0.0, 0.4, PALE)
	for i in 5: k.lathe(_at(0.75 + i * 0.42, 0, 0.35 * sin(i * 1.7)), [Vector2(0.15, 0.0), Vector2(0.15, 0.25 + i % 3 * 0.12), Vector2(0.0, 0.25 + i % 3 * 0.12)], 8, [WOOD, PALE])


static func _hoop(k: Furniture.Kit) -> void:
	k.post(Vector3(0, 0, -0.6), 0.14, 0.0, 3.2, Color("5a6370"))
	k.beam(Vector3(0, 3.15, -0.6), Vector3(0, 3.35, 0.35), 0.10, 0.10, Color("5a6370"))
	k.box(_at(0, 3.45, 0.42), Vector3(1.8, 1.05, 0.05), WHITE)
	for r: Array in [[Vector3(0, 3.62, 0.455), Vector3(0.62, 0.05, 0.02)], [Vector3(0, 3.18, 0.455), Vector3(0.62, 0.05, 0.02)], [Vector3(-0.29, 3.4, 0.455), Vector3(0.05, 0.45, 0.02)], [Vector3(0.29, 3.4, 0.455), Vector3(0.05, 0.45, 0.02)]]:
		k.box(Transform3D(Basis(), r[0] as Vector3), r[1], RED)
	for i in 10:
		var a := i * TAU / 10.0
		var b := (i + 1) * TAU / 10.0
		var o := Vector3(0, 3.05, 0.72)
		var p := o + Vector3(cos(a), 0, sin(a)) * 0.23
		k.beam(p, o + Vector3(cos(b), 0, sin(b)) * 0.23, 0.025, 0.025, Color("e8703a"))
		k.beam(p, o + Vector3(cos(a), 0, sin(a)) * 0.13 + Vector3.DOWN * 0.4, 0.012, 0.012, WHITE)


static func _table_tennis(k: Furniture.Kit) -> void:
	k.box(_at(0, 0.73, 0), Vector3(1.52, 0.07, 2.74), Color("4a7f86"))
	k.box(_at(0, 0.772, 0), Vector3(0.03, 0.005, 2.74), WHITE)
	for z: float in [-0.85, 0.85]: k.box(_at(0, 0.35, z), Vector3(1.0, 0.7, 0.18), Color("b9b7b0"))
	k.box(_at(0, 0.84, 0), Vector3(1.7, 0.16, 0.03), STEEL)


static func _shed(k: Furniture.Kit) -> void:
	var paint := Color("b08a5e")
	k.box(_at(0, 1.0, 0), Vector3(2.3, 2.0, 2.0), paint)
	k.prism([Vector2(-1.02, 2.0), Vector2(1.02, 2.0), Vector2(0.0, 2.62)], 2.3, paint, paint)
	for s: float in [-1.0, 1.0]:
		var t := Transform3D(Basis(Vector3.RIGHT, s * 0.545), Vector3(0, 2.32, s * 0.58))
		k.box(t, Vector3(2.6, 0.07, 1.42), Color("6d5550"))
	k.box(_at(-0.45, 0.93, 1.015), Vector3(0.8, 1.75, 0.05), Color("8a6444"))
	k.box(_at(0.6, 1.3, 1.015), Vector3(0.6, 0.55, 0.05), WHITE)
	k.box(_at(0.6, 1.3, 1.03), Vector3(0.48, 0.43, 0.05), Color("5d86ad"))
	for i in 5: k.box(_at(-1.0 + i * 0.5, 1.0, 1.005), Vector3(0.025, 1.96, 0.015), paint.darkened(0.18))


static func _greenhouse(k: Furniture.Kit) -> void:
	var glass := Color("cfe6e6")
	k.box(_at(0, 0.75, 0), Vector3(1.9, 1.5, 2.6), glass)
	k.prism([Vector2(-1.3, 1.5), Vector2(1.3, 1.5), Vector2(0.0, 2.1)], 1.9, glass.lightened(0.2), glass)
	for i in 4:
		var x := -0.95 + i * 0.6333
		for z: float in [-1.31, 1.31]:
			k.post(Vector3(x, 0, z), 0.05, 0.0, 1.5, GREEN.darkened(0.2))
			k.beam(Vector3(x, 1.52, z), Vector3(x, 2.13, 0), 0.05, 0.05, GREEN.darkened(0.2))
	for y: float in [0.05, 0.8, 1.5]:
		for z: float in [-1.31, 1.31]: k.beam(Vector3(-0.97, y, z), Vector3(0.97, y, z), 0.05, 0.05, GREEN.darkened(0.2))
		for x: float in [-0.96, 0.96]: k.beam(Vector3(x, y, -1.31), Vector3(x, y, 1.31), 0.05, 0.05, GREEN.darkened(0.2))


static func _trampoline(k: Furniture.Kit) -> void:
	const N := 12
	k.lathe(_at(0, 0.72, 0), [Vector2(1.5, 0.0), Vector2(1.5, 0.07), Vector2(1.2, 0.07), Vector2(1.2, 0.05), Vector2(0.0, 0.05)], N, [BLUE, BLUE, BLUE, Color("30343d")])
	for i in 6:
		var a := i * TAU / 6.0
		var p := Vector3(cos(a), 0, sin(a)) * 1.5
		k.post(p, 0.05, 0.0, 2.4, STEEL)
		var q := Vector3(cos(a + TAU / 6.0), 0, sin(a + TAU / 6.0)) * 1.5
		for y: float in [2.35, 1.6, 1.2]: k.beam(p + Vector3.UP * y, q + Vector3.UP * y, 0.03 if y > 2.0 else 0.012, 0.03 if y > 2.0 else 0.012, Color("4a4f5a"))


## A rotary dryer with some washing on it.
static func _dryer(k: Furniture.Kit) -> void:
	k.post(Vector3.ZERO, 0.05, 0.0, 1.9, STEEL)
	for i in 4:
		var a := i * TAU / 4.0
		var p := Vector3(cos(a) * 1.3, 2.0, sin(a) * 1.3)
		var q := Vector3(cos(a + TAU / 4.0) * 1.3, 2.0, sin(a + TAU / 4.0) * 1.3)
		k.beam(Vector3(0, 1.5, 0), p, 0.03, 0.03, STEEL)
		k.beam(p, q, 0.012, 0.012, WHITE)
		if i > 2: continue
		var along := (q - p).normalized()
		for c in 2:
			var tone := [WHITE, Color("7fb1d8"), Color("e9a0a0"), Color("f0d98a"), WHITE, Color("8fc3a0")][i * 2 + c] as Color
			k.box(Transform3D(Basis(along, Vector3.UP, along.cross(Vector3.UP)), p.lerp(q, 0.3 + c * 0.4) + Vector3.DOWN * 0.38), Vector3(0.58, 0.72, 0.02), tone)


## A table with four chairs under a parasol.
static func _terrace(k: Furniture.Kit) -> void:
	k.box(_at(0, 0.04, 0), Vector3(3.2, 0.08, 3.0), Color("c9b9a2"))
	k.lathe(_at(0, 0.7, 0), [Vector2(0.55, 0.0), Vector2(0.55, 0.05), Vector2(0.0, 0.05)], 12, [WHITE])
	k.post(Vector3.ZERO, 0.05, 0.05, 2.3, WHITE)
	k.lathe(_at(0, 2.0, 0), [Vector2(1.35, 0.0), Vector2(0.0, 0.5)], 8, [Color("e2604a")])
	k.lathe(_at(0, 1.99, 0), [Vector2(0.0, 0.42), Vector2(1.33, 0.0)], 8, [Color("b34a3a")])
	for i in 4:
		var b := Basis(Vector3.UP, i * TAU / 4.0 + 0.4)
		k.box(Transform3D(b, b * Vector3(0, 0.45, 0.98)), Vector3(0.42, 0.05, 0.42), PALE)
		k.box(Transform3D(b, b * Vector3(0, 0.7, 1.18)), Vector3(0.42, 0.46, 0.05), PALE)
		for x: float in [-0.18, 0.18]:
			for z: float in [0.8, 1.16]: k.box(Transform3D(b, b * Vector3(x, 0.26, z)), Vector3(0.04, 0.4, 0.04), WOOD)


## Beans on their poles, two rows.
static func _beans(k: Furniture.Kit) -> void:
	for i in 5:
		var x := -1.6 + i * 0.8
		for z: float in [-0.35, 0.35]:
			k.beam(Vector3(x, 0, z), Vector3(x, 2.2, -z * 0.15), 0.035, 0.035, WOOD)
			for y in 4: k.box(Transform3D(Basis(Vector3.UP, x * 3.0 + y), Vector3(x, 0.35 + y * 0.42, z * (1.0 - y * 0.24))), Vector3(0.36 - y * 0.04, 0.34, 0.30), Color("4fa04a") if (y + i) % 2 else Color("63b34f"))
	k.beam(Vector3(-1.7, 2.1, 0), Vector3(1.7, 2.1, 0), 0.035, 0.035, WOOD)


## Compost between boards and a barrel for the rain.
static func _compost(k: Furniture.Kit) -> void:
	k.box(_at(-0.4, 0.3, 0), Vector3(1.0, 0.6, 1.0), Color("6b4d38"))
	for y: float in [0.12, 0.38, 0.64]:
		for s: float in [-0.56, 0.56]:
			k.box(_at(-0.4, y, s), Vector3(1.24, 0.17, 0.05), WOOD)
			k.box(_at(-0.4 + s, y, 0), Vector3(0.05, 0.17, 1.12), WOOD)
	k.lathe(_at(0.75, 0, 0.1), [Vector2(0.27, 0.0), Vector2(0.33, 0.45), Vector2(0.29, 0.9), Vector2(0.0, 0.86)], 12, [Color("3f7f5f"), Color("3f7f5f"), Color("4a86a8")])


static func _sheep(k: Furniture.Kit) -> void:
	var wool := Color("f1ece0")
	var face_is := Color("4a4343")
	k.lathe(Transform3D(Basis(Vector3.RIGHT, PI / 2.0), Vector3(0, 0.62, -0.52)), [Vector2(0.0, 0.0), Vector2(0.23, 0.05), Vector2(0.33, 0.3), Vector2(0.34, 0.65), Vector2(0.24, 0.98), Vector2(0.0, 1.04)], 9, [wool])
	k.box(Transform3D(Basis(Vector3.RIGHT, 0.75), Vector3(0, 0.50, 0.66)), Vector3(0.17, 0.19, 0.34), face_is)      # it grazes
	k.lathe(_at(0, 0.58, 0.52), [Vector2(0.10, 0.0), Vector2(0.17, 0.10), Vector2(0.0, 0.2)], 7, [wool])
	for x: float in [-0.13, 0.13]: k.box(Transform3D(Basis(Vector3.BACK, x * 3.0), Vector3(x, 0.60, 0.60)), Vector3(0.13, 0.05, 0.07), face_is)
	for x: float in [-0.15, 0.15]:
		for z: float in [-0.3, 0.3]: k.post(Vector3(x, 0, z), 0.075, 0.0, 0.42, face_is)


## flowers: a clump one steps over; roses: a bush; lavender: low and violet; ball: a clipped box tree.
static func _plants(what: String) -> ArrayMesh:
	if what == "ball":
		return Props.merge([[Props._blob(Vector3.ZERO, Vector3.ONE * 0.42, 0.25, 1.5, 3, 9, 6), _at(0, 0.36, 0), Color("4b9447")]])
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(what)
	var k := Furniture.Kit.new()
	var wide := 0.32
	var tall: float = {"flowers": 0.26, "roses": 0.7, "lavender": 0.38}[what]
	for i in 9:                    # leaves
		var a := i * TAU / 9.0
		var foot := Vector3(cos(a), 0, sin(a)) * wide * 0.35
		var tip := Vector3(cos(a) * wide, tall * rng.randf_range(0.7, 1.0), sin(a) * wide)
		var side := Vector3(-sin(a), 0, cos(a)) * 0.10
		for s: float in [1.0, -1.0]: _leaf(k, [foot, foot.lerp(tip, 0.6) + side, tip, foot.lerp(tip, 0.6) - side], s > 0.0, Color("4f9d49") if what != "lavender" else Color("7d9c76"))
	for i in 9:
		var p := Vector3(rng.randf_range(-wide, wide), tall * rng.randf_range(0.85, 1.15), rng.randf_range(-wide, wide)) * 0.95
		if what == "lavender":
			k.beam(p * Vector3(0.7, 0.3, 0.7), p + Vector3.UP * 0.12, 0.05, 0.05, Color.WHITE)
		else:
			k.lathe(Transform3D(Basis(), p), [Vector2(0.02, 0.0), Vector2(0.085, 0.045), Vector2(0.0, 0.07)], 6, [Color.WHITE])
	return k.mesh()


## Lit from above on both sides.
static func _leaf(k: Furniture.Kit, p: Array[Vector3], front: bool, c: Color) -> void:
	var o := k.verts.size()
	for v in p: k._put(v, Vector3.UP, c)
	k.idx.append_array([o, o + 1, o + 2, o, o + 2, o + 3] if front else [o, o + 2, o + 1, o, o + 3, o + 2])
