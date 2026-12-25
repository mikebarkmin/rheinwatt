extends RefCounted
## Ships of the Rhine: motor barges with several loads, a push convoy, an excursion boat, a hotel ship, the ferry of Kaiserswerth, and small boats.
## y = 0 is the water line, port is +x.

const Kit := preload("res://tools/vehicle_kit.gd")
const Cars := preload("res://tools/vehicle_cars.gd")
const S := Vehicles.Stuff

const WHITE := Color("f2f3f0")
const CREAM := Color("e4e2d8")
const NAVY := Color("2a4a78")
const NIGHT := Color("2b3340")
const RUST := Color("9a4a3a")
const GREEN := Color("2f6a58")
const GREY := Color("8c949c")
const PALE := Color("bcc3c8")
const STEEL := Color("6f7883")
const DARK := Color("20252e")
const PANE := Color("2f4d69")
const RAIL := Color("dfe3e6")
const YELLOW := Color("e8b52c")
const BOXES := ["b8473a", "3b6ea8", "4b8c5a", "d8863a", "8e96a3", "2f4f7d", "a33f48", "e0e0dc", "5f7f93", "7d4a3c", "3f8c93", "3b6ea8"]


## Outline of a hull seen from above at a height: t runs 0 at the stern to 1 at the bow.
class Hull:
	var long := 95.0
	var wide := 11.0
	var free := 1.3                    # deck above the water
	var bow := 11.0                    # length of the round part
	var stern := 5.0
	var sheer := 1.1                   # how much higher the bow is
	var lean := 3.0                    # how far the stem leans forward
	var full := 0.42                   # 0.5: round, less: blunt

	func deck(z: float) -> float:
		return free + sheer * pow(smoothstep(long / 2.0 - bow * 1.25, long / 2.0, z), 1.3)

	## v: 0 water line, 1 deck
	func half(z: float, v: float) -> float:
		var front := long / 2.0 - lean * (1.0 - v) - z
		var back := long / 2.0 - 0.7 * (1.0 - v) + z
		var w := 1.0
		if front < bow: w = minf(w, pow(maxf(1.0 - pow(1.0 - clampf(front / bow, 0.0, 1.0), 2.0), 0.0), lerpf(full + 0.3, full, v)))
		if back < stern: w = minf(w, lerpf(0.72, 1.0, pow(maxf(1.0 - pow(1.0 - clampf(back / stern, 0.0, 1.0), 2.0), 0.0), 0.5)))
		return wide / 2.0 * w

	func ends(v: float) -> Vector2: return Vector2(-long / 2.0 + 0.7 * (1.0 - v), long / 2.0 - lean * (1.0 - v))


static func hull(k: Kit, h: Hull, tone: Color, stripe: Color, deck: Color, fine: bool, rim := Color.TRANSPARENT) -> void:
	var share := [0.0, 0.35, 0.7, 1.0] if fine else [0.0, 1.0]      # along the stern
	var ts := []
	for x: float in share: ts.append(x * h.stern / h.long)
	for x: float in ([0.0, 0.2, 0.4, 0.58, 0.74, 0.87, 0.95, 1.0] if fine else [0.0, 0.4, 0.75, 1.0]): ts.append(1.0 - (1.0 - x) * h.bow / h.long)
	var row := func(v: float, y: Callable) -> PackedVector3Array:
		var out := PackedVector3Array()
		var e := h.ends(maxf(v, 0.0))
		for s: float in [1.0, -1.0]:
			for i in ts.size():
				var t: float = ts[i] if s > 0.0 else ts[ts.size() - 1 - i]
				var z := lerpf(e.x, e.y, t)
				out.append(Vector3(s * h.half(z, maxf(v, 0.0)), y.call(z), z))
		return out
	var up := func(v: float) -> Callable: return func(z: float) -> float: return h.deck(z) * v
	var in_ := func(p: Vector3) -> Vector3: return Vector3(0, 0.6, clampf(p.z, -h.long / 2.0 + 5.0, h.long / 2.0 - h.bow))
	var under: PackedVector3Array = row.call(0.0, func(_z: float) -> float: return -0.7)
	k.grid([under, row.call(0.0, func(_z: float) -> float: return 0.0), row.call(0.24, up.call(0.24))], in_, stripe, S.FIXED, true)
	k.grid([row.call(0.24, up.call(0.24)), row.call(0.62, up.call(0.62)), row.call(1.0, up.call(1.0))] if fine else [row.call(0.24, up.call(0.24)), row.call(1.0, up.call(1.0))], in_, tone, S.FIXED, true)
	var edge: PackedVector3Array = row.call(1.0, up.call(1.0))
	var n := ts.size()
	var port := edge.slice(0, n)
	var right := edge.slice(n)
	right.reverse()
	k.grid([port, right], Vector3(0, -50, 0), deck)
	if rim.a > 0.0:                      # the rubbing strake, a light line under the deck
		var low := PackedVector3Array()
		var top := PackedVector3Array()
		for p in edge:
			var o := Vector3(signf(p.x) * 0.05, 0, 0.05 if p.z > h.long / 2.0 - h.bow else 0.0)
			low.append(p + o + Vector3(0, -minf(0.24, h.free * 0.16), 0))
			top.append(p + o + Vector3(0, 0.02, 0))
		k.grid([low, top], in_, rim, S.FIXED, true, false, 0.03)


## Windows in a wall that looks towards ±x.
static func windows(k: Kit, x: float, y: float, z0: float, z1: float, wide: float, high: float, gap: float, code := S.CABIN) -> void:
	var many := maxi(1, int((absf(z1 - z0) + gap) / (wide + gap)))
	var step := (z1 - z0) / many
	k.above = 30.0
	for i in many:
		var z := z0 + (i + 0.5) * step
		for s: float in [-1.0, 1.0]:
			k.face([Vector3(s * x, y, z - wide / 2.0), Vector3(s * x, y, z + wide / 2.0), Vector3(s * x, y + high, z + wide / 2.0), Vector3(s * x, y + high, z - wide / 2.0)], Vector3(s, 0, 0), PANE, code, false)
	k.above = 4.0


## The same in a wall that looks towards ±z.
static func front(k: Kit, z: float, y: float, wide: float, high: float, many: int, code := S.CABIN) -> void:
	k.above = 30.0
	var step := wide / many
	for i in many:
		var x := -wide / 2.0 + (i + 0.5) * step
		k.face([Vector3(x - step * 0.42, y, z), Vector3(x + step * 0.42, y, z), Vector3(x + step * 0.42, y + high, z), Vector3(x - step * 0.42, y + high, z)], Vector3(0, 0, signf(z - k.middle)), PANE, code, false)
	k.above = 4.0


static func railing(k: Kit, a: Vector3, b: Vector3, high: float, fine: bool) -> void:
	k.bar(a + Vector3(0, high, 0), b + Vector3(0, high, 0), 0.06, RAIL)
	if not fine: return
	k.bar(a + Vector3(0, high * 0.5, 0), b + Vector3(0, high * 0.5, 0), 0.035, RAIL)
	var many := maxi(1, int(a.distance_to(b) / 2.4))
	for i in many + 1: k.bar(a.lerp(b, float(i) / many), a.lerp(b, float(i) / many) + Vector3(0, high, 0), 0.05, RAIL)


## The wheelhouse: windows all round that lean outwards, a flat roof, radar and horns on it.
static func bridge(k: Kit, z: float, y: float, wide: float, long: float, roof: Color, fine: bool) -> void:
	k.box(Vector3(0, y + 0.5, z), Vector3(wide, 1.0, long), WHITE)
	var low := Vector2(wide / 2.0, long / 2.0)
	var top := low + Vector2(0.14, 0.26)
	var ring := func(e: Vector2, h: float) -> PackedVector3Array: return PackedVector3Array([Vector3(e.x, h, z + e.y), Vector3(-e.x, h, z + e.y), Vector3(-e.x, h, z - e.y), Vector3(e.x, h, z - e.y)])
	var a: PackedVector3Array = ring.call(low, y + 1.0)
	var b: PackedVector3Array = ring.call(top, y + 2.15)
	for i in 4:
		var j := (i + 1) % 4
		k.face([a[i], a[j], b[j], b[i]], (a[i] + a[j]) / 2.0 - Vector3(0, y + 1.0, z), PANE, S.PANE)
		k.bar(a[i], b[i], 0.12, WHITE)
		if fine:
			for x: float in ([0.25, 0.5, 0.75] if i % 2 == 0 else [0.33, 0.67]): k.bar(a[i].lerp(a[j], x), b[i].lerp(b[j], x), 0.07, WHITE)
	k.box(Vector3(0, y + 2.25, z), Vector3(top.x * 2.0 + 0.5, 0.2, top.y * 2.0 + 0.6), roof)
	k.bar(Vector3(0, y + 2.3, z - 0.4), Vector3(0, y + 3.3, z - 0.4), 0.12, WHITE)
	k.box(Vector3(0, y + 3.3, z - 0.4), Vector3(2.2, 0.16, 0.2), WHITE)
	if fine:
		k.box(Vector3(0.9, y + 2.5, z + 0.7), Vector3(0.3, 0.26, 0.4), YELLOW)
		k.bar(Vector3(-1.2, y + 2.3, z - 0.9), Vector3(-1.2, y + 4.2, z - 0.9), 0.04, DARK)
	k.middle = 0.0


static func mast(k: Kit, z: float, y: float, high: float, fine: bool) -> void:
	k.bar(Vector3(0, y, z), Vector3(0, y + high, z), 0.16, WHITE)
	k.bar(Vector3(-0.8, y + high * 0.72, z), Vector3(0.8, y + high * 0.72, z), 0.09, WHITE)
	k.box(Vector3(0, y + high, z + 0.14), Vector3(0.34, 0.36, 0.26), Color("fff4d8"), S.MASTHEAD)
	if fine: k.bar(Vector3(0, y + high * 0.98, z), Vector3(0, y + 0.2, z - high * 0.55), 0.03, STEEL)


## Red to port, green to starboard, white at the stern.
static func lights(k: Kit, x: float, y: float, z: float, back: Vector3) -> void:
	for s: float in [-1.0, 1.0]:
		k.box(Vector3(s * x, y, z), Vector3(0.10, 0.75, 1.1), DARK)
		k.box(Vector3(s * (x + 0.14), y, z), Vector3(0.24, 0.42, 0.42), Color("e0352b") if s > 0.0 else Color("1fae62"), S.PORT if s > 0.0 else S.STARBOARD)
	k.box(back, Vector3(0.26, 0.3, 0.26), Color("fff4d8"), S.MASTHEAD)


## The flag at the stern: Dutch, German or Belgian.
static func flag(k: Kit, at: Vector3, of: Array, upright := false) -> void:
	k.bar(at, at + Vector3(0, 2.6, -0.9), 0.07, WHITE)
	for i in 3:
		var tone := Color(str(of[i]))
		var a := at + Vector3(0, 2.45 - (0.0 if upright else i * 0.36), -0.90 - (i * 0.55 if upright else 0.0))
		var size := Vector2(0.55, 1.08) if upright else Vector2(1.65, 0.36)
		for s: float in [-1.0, 1.0]:
			k.face([a + Vector3(s * 0.01, 0, 0), a + Vector3(s * 0.01 + 0.10, -0.08, -size.x), a + Vector3(s * 0.01 + 0.10, -0.08 - size.y, -size.x), a + Vector3(s * 0.01, -size.y, 0)], Vector3(s, 0, 0), tone)


const DUTCH := ["c2302e", "f4f4f2", "2b4f93"]
const GERMAN := ["22242a", "cf2f2c", "f0bf2e"]
const BELGIAN := ["22242a", "f0c02e", "cf2f2c"]


## What stands at the stern of every motor barge: cabins, wheelhouse, chimneys, a dinghy, the skipper's car.
static func quarters(k: Kit, h: Hull, tone: Color, land: Array, fine: bool) -> void:
	var z := -h.long / 2.0
	var y := h.free
	k.box(Vector3(0, y + 1.05, z + 9.5), Vector3(h.wide - 1.9, 2.1, 13.0), WHITE)
	k.box(Vector3(0, y + 2.15, z + 9.5), Vector3(h.wide - 1.3, 0.14, 13.6), tone)
	windows(k, h.wide / 2.0 - 0.95 + 0.02, y + 0.95, z + 4.0, z + 15.0, 1.1, 0.75, 0.9)
	k.middle = z + 9.5
	front(k, z + 3.0 - 0.02, y + 0.95, 6.4, 0.75, 4)
	k.box(Vector3(0, y + 2.9, z + 13.0), Vector3(4.6, 1.5, 4.4), WHITE)
	bridge(k, z + 13.2, y + 3.5, 4.8, 3.9, tone, fine)
	mast(k, z + 10.2, y + 2.2, 5.2, fine)
	lights(k, 2.9, y + 5.0, z + 13.6, Vector3(0, y + 2.6, z + 2.9))
	for s: float in [-1.0, 1.0]:
		k.box(Vector3(s * 3.2, y + 2.8, z + 5.2), Vector3(0.7, 1.3, 1.0), tone)
		if fine: k.bar(Vector3(s * 3.2, y + 3.3, z + 5.2), Vector3(s * 3.2, y + 4.0, z + 5.0), 0.24, DARK)
		railing(k, Vector3(s * (h.wide / 2.0 - 0.35), y, z + 3.0), Vector3(s * (h.wide / 2.0 - 0.35), y, z + 17.0), 1.0, fine)
	k.move = Transform3D(Basis(Vector3.UP, PI / 2.0), Vector3(0.3, y + 2.24, z + 7.4))
	Cars.car(k, "hatch", false)
	k.move = Transform3D()
	k.lift = 0.0
	flag(k, Vector3(0, y, z + 0.8), land, land == BELGIAN)


## Raised foredeck with winches, anchors and a short mast.
static func forecastle(k: Kit, h: Hull, tone: Color, fine: bool) -> void:
	var z := h.long / 2.0 - h.bow
	var y := h.free
	k.box(Vector3(0, y + 0.55, z + 1.0), Vector3(h.wide * 0.72, 1.1, 1.6), tone)
	k.box(Vector3(0, h.deck(z + 5.5) + 0.35, z + 5.5), Vector3(2.8, 0.8, 1.4), tone)
	if fine:
		k.lathe(Transform3D(Basis(Vector3.BACK, PI / 2.0), Vector3(1.5, h.deck(z + 5.5) + 0.9, z + 5.5)), [Vector2(0.45, 0), Vector2(0.45, 3.0)], 8, STEEL)
		for s: float in [-1.0, 1.0]:
			k.box(Vector3(s * (h.half(z + 8.0, 0.7) + 0.05), 1.35, z + 8.0), Vector3(0.18, 0.9, 1.0), DARK)      # anchors
			for dz: float in [2.5, 7.0]: k.bar(Vector3(s * 2.6, h.deck(z + dz), z + dz), Vector3(s * 2.6, h.deck(z + dz) + 0.55, z + dz), 0.32, DARK)
	mast(k, z + 3.0, h.deck(z + 3.0), 5.0, fine)
	railing(k, Vector3(h.half(z + 6.0, 1.0) - 0.3, h.deck(z + 6.0), z + 6.0), Vector3(0.6, h.deck(z + 10.0), z + h.bow - 0.8), 1.0, false)
	railing(k, Vector3(-h.half(z + 6.0, 1.0) + 0.3, h.deck(z + 6.0), z + 6.0), Vector3(-0.6, h.deck(z + 10.0), z + h.bow - 0.8), 1.0, false)


## The open hold: walls, and what lies in it. z0, z1: its ends.
static func hold(k: Kit, load: String, h: Hull, z0: float, z1: float, fine: bool) -> void:
	var y := h.free
	var w := h.wide / 2.0 - 0.85
	var rim := 1.15
	var mid := (z0 + z1) / 2.0
	var long := z1 - z0
	for s: float in [-1.0, 1.0]:
		k.box(Vector3(s * w, y + rim / 2.0, mid), Vector3(0.22, rim, long), PALE)
		if fine:
			for i in int(long / 3.0): k.box(Vector3(s * (w + 0.16), y + rim / 2.0, z0 + 1.5 + i * 3.0), Vector3(0.14, rim, 0.14), GREY)
		k.box(Vector3(0, y + rim / 2.0, mid + s * long / 2.0), Vector3(w * 2.0 + 0.2, rim, 0.22), PALE)
	match load:
		"container":
			k.box(Vector3(0, y + 0.1, mid), Vector3(w * 2.0, 0.2, long), DARK)
			var rows := int((long - 0.6) / 6.25)
			var n := 0
			for i in rows:
				var z := z0 + 0.3 + 3.05 + i * 6.25
				for j in 4:
					var high := 2 + (1 if (i * 7 + j * 3 + i / 3) % 5 < 2 else 0)
					if i in [4, 5] and j > 1: high = 1
					for l in high:
						n += 1
						var tone := Color(str(BOXES[(n * 5 + i * 3 + j) % BOXES.size()]))
						var at := Vector3((j - 1.5) * 2.32, y - 0.9 + l * 2.6 + 1.3, z)
						if l == high - 1 or j in [0, 3] or i in [0, rows - 1]: k.box(at, Vector3(2.26, 2.54, 6.08), tone)
						if fine and j in [0, 3] and l > 0:      # ribs
							var s := -1.0 if j == 0 else 1.0
							for r in 5: k.box(at + Vector3(s * 1.14, 0, -2.4 + r * 1.2), Vector3(0.06, 2.3, 0.5), tone.darkened(0.12), S.FIXED, Basis(), false)
		"coal", "gravel":
			var tone := Color("343944") if load == "coal" else Color("cdb587")
			var cols := 9 if fine else 5
			var steps := int(long / (2.2 if fine else 5.0))
			var rows := []
			for j in steps + 1:
				var row := PackedVector3Array()
				for i in cols:
					var x := lerpf(-1.0, 1.0, float(i) / (cols - 1))
					var t := float(j) / steps
					var hill := 0.72 + 0.28 * cos((t * long / 13.0 + 0.5) * TAU)
					var end := smoothstep(0.0, 4.0 / long, t) * smoothstep(0.0, 4.0 / long, 1.0 - t)
					row.append(Vector3(x * (w - 0.1), y + 0.35 + 2.1 * hill * end * (1.0 - absf(x)) + 0.16 * sin(i * 2.3 + j * 1.7) * (1.0 - absf(x)), z0 + 0.15 + t * (long - 0.3)))
				rows.append(row)
			k.grid(rows, Vector3(0, -80, mid), tone)
		"hatch":
			var many := int(long / 6.4)
			for i in many:
				var z := z0 + (i + 0.5) * long / many
				var up := 0.0 if i % 2 else 0.14
				var q := [Vector3(-w - 0.2, 0, 0), Vector3(-w * 0.55, 0.42, 0), Vector3(w * 0.55, 0.42, 0), Vector3(w + 0.2, 0, 0)]
				var tone := Color("b4bdb9") if i % 2 else Color("c6cecb")
				var half := Vector3(0, 0, long / many / 2.0 - 0.05)
				for e in 3: k.face([q[e] + Vector3(0, y + rim + up, z) - half, q[e + 1] + Vector3(0, y + rim + up, z) - half, q[e + 1] + Vector3(0, y + rim + up, z) + half, q[e] + Vector3(0, y + rim + up, z) + half], Vector3.UP, tone)
				for s: float in [-1.0, 1.0]: k.face([q[0] + Vector3(0, y + rim + up, z) + half * s, q[1] + Vector3(0, y + rim + up, z) + half * s, q[2] + Vector3(0, y + rim + up, z) + half * s, q[3] + Vector3(0, y + rim + up, z) + half * s], Vector3(0, 0, s), tone.darkened(0.15))


static func barge(k: Kit, load: String, fine: bool) -> void:
	var h := Hull.new()
	h.free = {"container": 1.5, "coal": 1.0, "gravel": 0.95, "hatch": 1.3, "tanker": 1.2}[load]
	var tone: Color = {"container": NIGHT, "coal": GREEN, "gravel": Color("7a2f35"), "hatch": NAVY, "tanker": Color("35506e")}[load]
	var roof: Color = {"container": Color("c8443a"), "coal": Color("2f6a58"), "gravel": Color("7a2f35"), "hatch": Color("3e6a9c"), "tanker": Color("d8863a")}[load]
	hull(k, h, tone, RUST, GREY, fine, PALE)
	quarters(k, h, roof, {"container": DUTCH, "coal": GERMAN, "gravel": DUTCH, "hatch": BELGIAN, "tanker": GERMAN}[load], fine)
	forecastle(k, h, roof, fine)
	var z0 := -h.long / 2.0 + 18.5
	var z1 := h.long / 2.0 - h.bow - 0.6
	if load != "tanker":
		hold(k, load, h, z0, z1, fine)
		return
	var y := h.free
	k.box(Vector3(0, y + 0.45, (z0 + z1) / 2.0), Vector3(h.wide - 2.6, 0.9, z1 - z0), Color("a9604a"))
	for x: float in [-1.5, -0.6, 0.6, 1.5]: k.bar(Vector3(x, y + 1.35, z0 + 1.0), Vector3(x, y + 1.35, z1 - 1.0), 0.28, PALE if absf(x) > 1.0 else YELLOW)
	for i in 8:
		var z := lerpf(z0 + 4.0, z1 - 4.0, i / 7.0)
		for s: float in [-1.0, 1.0]:
			k.lathe(Transform3D(Basis(), Vector3(s * 3.0, y + 0.9, z)), [Vector2(0.55, 0), Vector2(0.55, 0.45), Vector2(0.3, 0.62), Vector2(0, 0.62)], 8 if fine else 5, PALE)
		if fine: k.box(Vector3(0, y + 1.1, z + 2.0), Vector3(4.0, 0.2, 0.3), STEEL)
	for x in range(-3, 4): k.bar(Vector3(-4.6, y + 1.7, x * 0.9), Vector3(4.6, y + 1.7, x * 0.9), 0.24, STEEL if x % 2 else PALE)      # where the hoses go
	k.bar(Vector3(2.2, y + 0.9, -4.5), Vector3(2.2, y + 4.2, -4.5), 0.35, YELLOW)
	k.bar(Vector3(2.2, y + 4.2, -4.5), Vector3(1.0, y + 4.0, -12.5), 0.28, YELLOW)
	for s: float in [-1.0, 1.0]: railing(k, Vector3(s * (h.wide / 2.0 - 0.25), y, z0), Vector3(s * (h.wide / 2.0 - 0.25), y, z1), 1.0, fine)
	k.lathe(Transform3D(Basis(Vector3.RIGHT, PI), Vector3(1.0, y + 7.2, -h.long / 2.0 + 10.2)), [Vector2(0.38, 0), Vector2(0, 0.8)], 8, Color("2f6fc0"))      # one blue cone: the load burns


## Two lighters behind each other and the boat that pushes them.
static func convoy(k: Kit, fine: bool) -> void:
	var b := Hull.new()
	b.long = 74.0
	b.free = 0.9
	b.sheer = 0.5
	b.bow = 5.0
	b.stern = 1.0
	b.lean = 3.2
	b.full = 0.16
	for i in 2:
		k.move = Transform3D(Basis(), Vector3(0, 0, 12.0 + 37.2 + (i - 0.5) * 74.4 - 12.0 - 25.0))
		hull(k, b, Color("3a3f48"), RUST, GREY, fine)
		hold(k, "coal" if i == 0 else "gravel", b, -34.0, 30.5, fine)
		if i == 1: k.box(Vector3(0, 6.0, 33.0), Vector3(0.34, 0.36, 0.3), Color("fff4d8"), S.MASTHEAD)
		if i == 1: k.bar(Vector3(0, 1.2, 33.0), Vector3(0, 6.0, 33.0), 0.12, WHITE)
	var h := Hull.new()
	h.long = 25.0
	h.wide = 11.0
	h.free = 1.7
	h.bow = 2.5
	h.stern = 3.0
	h.sheer = 0.0
	h.lean = 0.4
	h.full = 0.2
	k.move = Transform3D(Basis(), Vector3(0, 0, -75.0))
	hull(k, h, Color("c8443a"), DARK, GREY, fine, WHITE)
	k.box(Vector3(0, 3.0, -1.0), Vector3(9.0, 2.6, 17.0), WHITE)
	windows(k, 4.52, 2.9, -8.5, 6.5, 1.1, 0.8, 0.9)
	k.box(Vector3(0, 5.4, 0.5), Vector3(7.4, 2.3, 10.5), WHITE)
	windows(k, 3.72, 5.2, -4.0, 5.0, 1.1, 0.8, 0.9)
	k.box(Vector3(0, 4.32, -1.0), Vector3(9.6, 0.12, 17.6), Color("c8443a"))
	bridge(k, 2.0, 6.5, 5.6, 4.6, Color("c8443a"), fine)
	lights(k, 3.4, 7.6, 2.5, Vector3(0, 5.0, -9.8))
	for s: float in [-1.0, 1.0]:
		k.box(Vector3(s * 2.6, 6.0, -7.0), Vector3(1.3, 3.2, 1.6), Color("c8443a"))
		k.box(Vector3(s * 2.6, 7.2, -7.0), Vector3(1.34, 0.6, 1.64), DARK)
		k.box(Vector3(s * 2.8, 2.9, 11.9), Vector3(1.0, 3.4, 1.2), DARK)      # the two horns it pushes with
	flag(k, Vector3(0, 1.7, -12.0), DUTCH)
	k.move = Transform3D()


## White boat for a trip along the promenade.
static func excursion(k: Kit, fine: bool) -> void:
	var h := Hull.new()
	h.long = 62.0
	h.wide = 10.0
	h.free = 1.6
	h.bow = 15.0
	h.stern = 6.0
	h.sheer = 1.2
	h.lean = 3.4
	h.full = 0.56
	hull(k, h, WHITE, NAVY, Color("c4a878"), fine, NAVY)
	windows(k, 5.03, 0.55, -20.0, 12.0, 0.7, 0.5, 1.6)
	_saloon(k, -24.5, 15.5, 1.6, 8.8, 2.55, fine)
	k.box(Vector3(0, 4.22, -4.5), Vector3(9.4, 0.16, 42.0), CREAM)
	_saloon(k, -22.0, 1.0, 4.3, 7.8, 2.35, fine)
	k.box(Vector3(0, 6.72, -9.5), Vector3(8.6, 0.14, 26.0), CREAM)
	bridge(k, 10.5, 4.3, 4.6, 3.6, NAVY, fine)
	mast(k, 7.0, 4.3, 4.6, fine)
	lights(k, 2.8, 5.8, 11.0, Vector3(0, 4.6, -26.0))
	for s: float in [-1.0, 1.0]:
		railing(k, Vector3(s * 4.6, 4.3, 1.5), Vector3(s * 4.6, 4.3, 16.0), 1.0, fine)
		railing(k, Vector3(s * 4.2, 6.8, -22.3), Vector3(s * 4.2, 6.8, 3.2), 1.0, fine)
	railing(k, Vector3(-4.2, 6.8, -22.3), Vector3(4.2, 6.8, -22.3), 1.0, fine)
	railing(k, Vector3(-4.2, 6.8, 3.2), Vector3(4.2, 6.8, 3.2), 1.0, fine)
	for i in 8:                          # sun shades and tables on the open deck
		var at := Vector3(2.1 * (i % 2 * 2 - 1), 6.8, -20.0 + i * 2.9)
		k.bar(at, at + Vector3(0, 2.1, 0), 0.08, STEEL)
		k.lathe(Transform3D(Basis(), at + Vector3(0, 1.85, 0)), [Vector2(1.45, 0), Vector2(0, 0.55)], 8 if fine else 5, Color("d8423c") if i % 3 else WHITE)
		k.lathe(Transform3D(Basis(), at + Vector3(0, 1.84, 0)), [Vector2(0, 0.3), Vector2(1.45, 0)], 8 if fine else 5, Color("9c3230"), S.FIXED, false, false, at + Vector3(0, 9, 0))
		if fine:
			k.lathe(Transform3D(Basis(), at), [Vector2(0.55, 0.7), Vector2(0.55, 0.76), Vector2(0, 0.76)], 8, WHITE)
			for e in 3:
				var a := e * 2.1 + i * 1.3
				guest(k, at + Vector3(sin(a) * 1.0, 0, cos(a) * 1.0), i * 3 + e)
	if fine:
		for i in 7: guest(k, Vector3(4.1 * (i % 2 * 2 - 1), 4.9, 3.0 + i * 1.7), i * 5 + 1)
	flag(k, Vector3(0, 1.7, -30.0), GERMAN)


static func guest(k: Kit, at: Vector3, n: int) -> void:
	var tone := Color(str(["e8e6df", "d95f4c", "3f77b8", "f0c04a", "5f9d6d", "2f3a55", "c98fb0"][n % 7]))
	k.pebble(at + Vector3(0, 0.75, 0), Vector3(0.44, 0.72, 0.36), tone, S.FIXED, 5, 3, 0.8)
	k.pebble(at + Vector3(0, 1.26, 0), Vector3(0.25, 0.28, 0.25), Color("e0ac8a") if n % 3 else Color("8a5a3c"), S.FIXED, 5, 3, 0.9)


## One long room with glass all round.
static func _saloon(k: Kit, z0: float, z1: float, y: float, wide: float, high: float, fine: bool) -> void:
	var mid := (z0 + z1) / 2.0
	k.box(Vector3(0, y + high / 2.0, mid), Vector3(wide, high, z1 - z0), WHITE)
	windows(k, wide / 2.0 + 0.02, y + 0.75, z0 + 0.6, z1 - 0.6, 1.9 if fine else 5.6, high - 1.15, 0.18, S.PANE)
	k.middle = mid
	front(k, z0 - 0.02, y + 0.75, wide - 0.8, high - 1.15, 4 if fine else 1, S.PANE)
	front(k, z1 + 0.02, y + 0.75, wide - 0.8, high - 1.15, 4 if fine else 1, S.PANE)


## Three storeys of cabins: they lie at the quay of the old town.
static func hotel(k: Kit, fine: bool) -> void:
	var h := Hull.new()
	h.long = 110.0
	h.wide = 11.4
	h.free = 1.5
	h.bow = 13.0
	h.stern = 6.0
	h.sheer = 0.9
	h.lean = 3.0
	h.full = 0.5
	hull(k, h, WHITE, NAVY, Color("c4a878"), fine, Color("c9a452"))
	windows(k, 5.73, 0.62, -44.0, 34.0, 1.2, 0.42, 1.5)
	var back := -51.0
	for i in 2:
		var y := 1.5 + i * 2.65
		var to := 40.0 - i * 3.0
		k.box(Vector3(0, y + 1.3, (back + to) / 2.0), Vector3(10.6, 2.6, to - back), WHITE)
		k.box(Vector3(0, y + 2.6, (back + to) / 2.0), Vector3(11.0, 0.14, to - back + 0.8), CREAM)
		windows(k, 5.32, y + 0.35, back + 1.0, to - 17.0, 2.1, 1.85, 1.2)       # glass from floor to ceiling
		windows(k, 5.32, y + 0.75, to - 16.0, to - 0.8, 1.9, 1.45, 0.2, S.PANE)      # restaurant and bar
		k.middle = 0.0
		front(k, to + 0.02, y + 0.75, 9.4, 1.45, 5, S.PANE)
		front(k, back - 0.02, y + 0.75, 9.4, 1.45, 4)
		if fine:
			for s: float in [-1.0, 1.0]: k.bar(Vector3(s * 5.42, y + 1.25, back + 1.0), Vector3(s * 5.42, y + 1.25, to - 17.0), 0.05, RAIL)
	var top := 6.85
	bridge(k, 30.0, top, 4.6, 3.6, NAVY, fine)
	mast(k, 26.0, top, 2.3, fine)
	lights(k, 2.8, top + 1.4, 30.6, Vector3(0, 5.0, -51.8))
	for s: float in [-1.0, 1.0]: railing(k, Vector3(s * 5.1, top, back + 0.6), Vector3(s * 5.1, top, 36.0), 1.0, fine)
	railing(k, Vector3(-5.1, top, back + 0.6), Vector3(5.1, top, back + 0.6), 1.0, fine)
	for z: float in [-32.0, 6.0]:        # awnings
		k.box(Vector3(0, top + 2.2, z), Vector3(7.6, 0.12, 11.0), Color("35608f"))
		for s: float in [-1.0, 1.0]:
			for e: float in [-5.2, 0.0, 5.2]: k.bar(Vector3(s * 3.6, top, z + e), Vector3(s * 3.6, top + 2.2, z + e), 0.08, RAIL)
	k.box(Vector3(0, top + 0.7, -12.0), Vector3(3.4, 1.4, 7.0), WHITE)
	if fine:
		for i in 14: k.box(Vector3(3.6 * (i % 2 * 2 - 1), top + 0.32, -24.0 + i * 1.9), Vector3(1.9, 0.16, 0.65), Color("e9e2d0") if i % 3 else Color("5f8fc0"))
		for i in 6: guest(k, Vector3(2.6 * (i % 2 * 2 - 1), top + 0.1, 2.0 + i * 1.6), i * 4 + 2)
	flag(k, Vector3(0, 1.6, -54.0), ["c2302e", "f4f4f2", "c2302e"])


## A flat deck for a few cars, ramps at both ends, the bridge on one side.
static func ferry(k: Kit, fine: bool) -> void:
	var blue := Color("28508a")
	var hull_ := PackedVector3Array()
	for p: Vector2 in [Vector2(4.7, -12.0), Vector2(4.7, 12.0), Vector2(3.4, 14.0), Vector2(-3.4, 14.0), Vector2(-4.7, 12.0), Vector2(-4.7, -12.0), Vector2(-3.4, -14.0), Vector2(3.4, -14.0)]: hull_.append(Vector3(p.x, 0, p.y))
	var at := func(y: float, grow: float) -> PackedVector3Array:
		var out := PackedVector3Array()
		for p in hull_: out.append(Vector3(p.x * grow, y, p.z * grow))
		return out
	k.grid([at.call(-0.6, 0.94), at.call(0.25, 0.96)], Vector3.ZERO, RUST, S.FIXED, true)
	k.grid([at.call(0.25, 0.96), at.call(1.1, 1.0)], Vector3.ZERO, blue, S.FIXED, true)
	k.face(at.call(1.1, 1.0), Vector3.UP, Color("7f858d"))
	if fine:
		for x: float in [-3.1, 0.0]:
			for i in 6: k.box(Vector3(x, 1.12, -10.0 + i * 4.0), Vector3(0.14, 0.03, 2.4), WHITE, S.FIXED, Basis(), false)
	for s: float in [-1.0, 1.0]:
		k.box(Vector3(0, 0.95, 16.4 * s), Vector3(6.2, 0.22, 5.2), Color("9aa1a9"), S.FIXED, Basis(Vector3.RIGHT, 0.09 * s))
		k.box(Vector3(s * 4.6, 1.65, 0), Vector3(0.14, 1.1, 24.0), WHITE)
		k.box(Vector3(s * 4.6, 2.24, 0), Vector3(0.24, 0.1, 24.0), blue)
		for e: float in [-1.0, 1.0]:
			k.box(Vector3(3.35 * s, 2.6, 13.4 * e), Vector3(0.28, 3.0, 0.28), YELLOW)
			k.bar(Vector3(3.35 * s, 4.0, 13.4 * e), Vector3(3.15 * s, 1.3, 18.2 * e), 0.09, DARK)
	k.box(Vector3(3.7, 2.4, 0), Vector3(1.5, 2.6, 9.0), WHITE)
	k.above = 30.0
	for z: float in [-3.4, -1.7, 1.7, 3.4]: k.face([Vector3(2.93, 2.5, z - 0.55), Vector3(2.93, 2.5, z + 0.55), Vector3(2.93, 3.3, z + 0.55), Vector3(2.93, 3.3, z - 0.55)], Vector3(-1, 0, 0), PANE, S.CABIN, false)
	k.above = 4.0
	k.move = Transform3D(Basis(), Vector3(3.1, 0, 0))
	bridge(k, 0.0, 3.7, 3.0, 3.4, blue, fine)
	mast(k, 0.0, 5.9, 3.0, fine)
	k.move = Transform3D()
	var cars := [["hatch", Vector3(-1.6, 1.12, 5.6), Color("c8433f")], ["estate", Vector3(-1.6, 1.12, -0.2), Color("c3c7cf")]]
	for c: Array in cars:
		k.move = Transform3D(Basis(), c[1])
		k.coat = c[2]
		Cars.car(k, c[0], fine)
	k.move = Transform3D()
	k.coat = Color.TRANSPARENT
	k.lift = 0.0


static func sailboat(k: Kit, fine: bool) -> void:
	var h := _boat(8.0, 2.6, 0.85, 4.6, 0.62)
	hull(k, h, WHITE, Color("2f5f9a"), Color("cdb48c"), fine, Color("2f5f9a"))
	k.pebble(Vector3(0, 1.05, 0.5), Vector3(1.5, 1.0, 3.4), WHITE, S.FIXED, 10, 4, 0.5)
	windows(k, 0.74, 1.05, -0.4, 1.4, 0.5, 0.2, 0.2)
	k.box(Vector3(0, 0.88, -2.4), Vector3(1.5, 0.12, 1.9), Color("8a6a48"))
	k.bar(Vector3(0, 0.8, 0.4), Vector3(0, 10.6, 0.2), 0.11, RAIL)
	k.bar(Vector3(0, 1.95, 0.3), Vector3(0, 1.9, -3.1), 0.1, RAIL)
	k.pebble(Vector3(0, 2.12, -1.4), Vector3(0.3, 0.34, 3.2), Color("3f68a5"), S.FIXED, 8, 4, 0.7)      # the sail, furled
	for l: Array in [[Vector3(0, 10.4, 0.2), Vector3(0, 1.1, 3.9)], [Vector3(0, 10.4, 0.2), Vector3(0, 0.95, -3.8)], [Vector3(0, 9.6, 0.2), Vector3(1.2, 0.9, 0.1)], [Vector3(0, 9.6, 0.2), Vector3(-1.2, 0.9, 0.1)]]: k.bar(l[0], l[1], 0.012, STEEL)
	k.bar(Vector3(-0.75, 6.6, 0.25), Vector3(0.75, 6.6, 0.25), 0.05, RAIL)


static func motorboat(k: Kit, fine: bool) -> void:
	var h := _boat(8.0, 2.9, 1.0, 5.0, 0.6)
	hull(k, h, WHITE, Color("28466f"), Color("d8d2c4"), fine, Color("28466f"))
	k.pebble(Vector3(0, 1.15, 1.6), Vector3(2.0, 0.8, 3.0), WHITE, S.FIXED, 10, 4, 0.5)
	k.box(Vector3(0, 1.35, -0.7), Vector3(2.1, 0.7, 2.6), WHITE)
	var a := [Vector3(1.02, 1.7, 0.9), Vector3(-1.02, 1.7, 0.9), Vector3(-1.02, 1.7, -1.9), Vector3(1.02, 1.7, -1.9)]
	var b := [Vector3(0.88, 2.35, 0.2), Vector3(-0.88, 2.35, 0.2), Vector3(-0.88, 2.35, -1.8), Vector3(0.88, 2.35, -1.8)]
	for i in 4:
		k.face([a[i], a[(i + 1) % 4], b[(i + 1) % 4], b[i]], (a[i] + a[(i + 1) % 4]) / 2.0 - Vector3(0, 1.7, -0.5), PANE, S.GLASS)
		k.bar(a[i], b[i], 0.08, WHITE)
	k.box(Vector3(0, 2.4, -0.85), Vector3(1.95, 0.12, 2.4), WHITE)
	k.box(Vector3(0, 1.15, -3.1), Vector3(1.9, 0.4, 0.6), Color("3f68a5"))
	k.box(Vector3(0, 0.7, -4.2), Vector3(0.5, 1.0, 0.5), DARK)
	if fine:
		for s: float in [-1.0, 1.0]:
			k.bar(Vector3(s * 1.25, 1.55, 0.9), Vector3(s * 0.2, 1.85, 3.6), 0.04, RAIL)
			for t: float in [0.0, 0.5, 1.0]: k.bar(Vector3(s * lerpf(1.25, 0.2, t), 1.0 + t * 0.3, lerpf(0.9, 3.6, t)), Vector3(s * lerpf(1.25, 0.2, t), 1.55 + t * 0.3, lerpf(0.9, 3.6, t)), 0.04, RAIL)


static func _boat(long: float, wide: float, free: float, bow: float, full: float) -> Hull:
	var h := Hull.new()
	h.long = long
	h.wide = wide
	h.free = free
	h.bow = bow
	h.stern = 1.2
	h.sheer = 0.35
	h.lean = 0.9
	h.full = full
	return h
