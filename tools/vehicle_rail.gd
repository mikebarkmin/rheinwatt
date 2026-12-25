extends RefCounted
## Trams, light rail and buses. One shell with a sloping front, and patches for windows, doors, lamps and signs.
## A tram has three parts of Vehicles.TRAM metres: front, middle, back. The words on the signs are added in the game, see Vehicles.sign.

const Kit := preload("res://tools/vehicle_kit.gd")
const Cars := preload("res://tools/vehicle_cars.gd")
const S := Vehicles.Stuff

const WHITE := Color("f2f3f1")
const PALE := Color("c9ced4")
const GREY := Color("8a919c")
const DARK := Color("2f343d")
const BLACK := Color("1d2027")
const EDGE := Color("171b24")
const PANE := Color("2f4d69")
const RED := Color("cf2a2c")
const DEEP := Color("a81f26")
const LAMP := Color("e9eff6")
const STEEL := Color("6e7682")

## half: half the length, wide: half the width, low and top: lower edge and where the roof begins, crown: how much higher its middle is,
## rake: how far the front leans back: [height, metres], nose: length of the round corners in front.
const LOW := {half = 4.62, wide = 1.20, low = 0.24, top = 2.92, crown = 0.20, nose = 1.05, rake = [Vector2(0.24, 0.10), Vector2(0.7, 0.0), Vector2(1.15, 0.05), Vector2(2.0, 0.34), Vector2(2.92, 0.82)], glass = [1.18, 2.42], lower = WHITE, upper = WHITE, skirt = PALE}
const HIGH := {half = 4.62, wide = 1.32, low = 0.62, top = 3.18, crown = 0.24, nose = 0.75, rake = [Vector2(0.62, 0.10), Vector2(1.0, 0.0), Vector2(1.55, 0.02), Vector2(2.5, 0.20), Vector2(3.18, 0.38)], glass = [1.72, 2.72], lower = RED, upper = WHITE, skirt = DARK}
const BUS := {half = 6.0, wide = 1.27, low = 0.33, top = 2.78, crown = 0.18, nose = 0.62, rake = [Vector2(0.33, 0.06), Vector2(0.75, 0.0), Vector2(1.2, 0.02), Vector2(2.2, 0.12), Vector2(2.78, 0.26)], glass = [1.22, 2.38], lower = WHITE, upper = WHITE, skirt = PALE}


class Shell:
	var d: Dictionary
	var ends := Vector2.ONE            # 1: a nose in front and at the back, 0: cut off straight
	var h := 0.0

	func _init(spec: Dictionary, front: bool, back: bool) -> void:
		d = spec
		h = d.half
		ends = Vector2(1.0 if front else 0.0, 1.0 if back else 0.0)

	func spot(a: float, y: float) -> Vector3:
		if a < 0.0: return spot(-a, y) * Vector3(-1, 1, 1)
		if a > 3.0: return spot(6.0 - a, y) * Vector3(-1, 1, 1)
		var w: float = d.wide * Kit.along([Vector2(0, 0.955), Vector2(0.12, 0.99), Vector2(0.3, 1.0), Vector2(0.62, 1.0), Vector2(0.86, 0.975), Vector2(1, 0.90)], (y - d.low) / (d.top - d.low))
		var lean := Kit.along(d.rake, y)
		var nf: float = d.nose if ends.x > 0.0 else 0.07
		var nr: float = d.nose if ends.y > 0.0 else 0.07
		var f: float = h - lean * ends.x
		var r: float = -h + lean * ends.y
		if a < 1.0: return Vector3(w * pow(sin(a * PI / 2.0), 0.60 if ends.x > 0.0 else 0.3), y, f - nf + nf * pow(maxf(cos(a * PI / 2.0), 0.0), 0.95))
		if a > 2.0: return Vector3(w * pow(maxf(sin((3.0 - a) * PI / 2.0), 0.0), 0.60 if ends.y > 0.0 else 0.3), y, r + nr - nr * pow(maxf(cos((3.0 - a) * PI / 2.0), 0.0), 0.95))
		return Vector3(w, y, lerpf(f - nf, r + nr, a - 1.0))

	## The parameter of a place on the side.
	func a_of(z: float, y: float) -> float:
		var f := spot(1.0, y).z
		var r := spot(2.0, y).z
		return 1.0 + (f - z) / (f - r)


## The side of a shell by metres: x is the way back from the middle.
class Side:
	var on: Shell
	var flip := 1.0
	func _init(shell: Shell, right := false) -> void:
		on = shell
		flip = -1.0 if right else 1.0
	func spot(x: float, y: float) -> Vector3: return on.spot(on.a_of(-x, y), y) * Vector3(flip, 1, 1)


static func body(k: Kit, s: Shell, fine: bool) -> void:
	var d := s.d
	var front := [0.0, 0.25, 0.45, 0.62, 0.78, 0.9, 1.0] if fine else [0.0, 0.4, 0.75, 1.0]
	if s.ends.x == 0.0: front = [0.0, 0.5, 1.0]
	var back := [2.1, 2.22, 2.38, 2.55, 2.75, 3.0] if fine else [2.25, 2.6, 3.0]
	if s.ends.y == 0.0: back = [2.5, 3.0]
	var ring := Cars._round(front + ([1.5] if fine else []) + [2.0] + back)
	var row := func(y: float) -> PackedVector3Array:
		var out := PackedVector3Array()
		for a: float in ring: out.append(s.spot(a, y))
		return out
	var core := func(p: Vector3) -> Vector3: return Vector3(0, 1.8, clampf(p.z, -s.h + 1.3, s.h - 1.3))
	var line: float = d.glass[0] - 0.10
	var rows := [row.call(d.low)]
	for v: float in ([0.12, 0.3] if fine else [0.2]): rows.append(row.call(lerpf(d.low, d.top, v)))
	rows.append(row.call(line))
	k.grid(rows, core, d.lower, S.FIXED, true)
	rows = [row.call(line)]
	for v: float in ([0.70, 0.86, 1.0] if fine else [0.8, 1.0]): rows.append(row.call(lerpf(line, d.top, (v - 0.4) / 0.6) if v < 1.0 else d.top))
	for x: float in ([0.93, 0.72, 0.0] if fine else [0.75, 0.0]):
		var lid := PackedVector3Array()
		for a: float in ring:
			var p := s.spot(a, d.top)
			var e := pow(absf(p.z) / s.h, 6.0) if (p.z > 0.0 and s.ends.x > 0.0) or (p.z < 0.0 and s.ends.y > 0.0) else 0.0
			lid.append(Vector3(p.x * x, p.y + d.crown * (1.0 - pow(x, 2.6)) * (1.0 - e), p.z))
		rows.append(lid)
	k.grid(rows, core, d.upper, S.FIXED, true)
	var floor_ := PackedVector3Array()
	for p: Vector3 in row.call(d.low): floor_.append(Vector3(0, p.y, p.z))
	k.grid([row.call(d.low), floor_], Vector3(0, 9, 0), BLACK, S.FIXED, true)
	if fine:                             # the skirt, a shade darker
		k.patch(s, [Vector2(1.0 if s.ends.x > 0.0 else 0.9, d.low + 0.005), Vector2(2.0 if s.ends.y > 0.0 else 2.1, d.low + 0.005), Vector2(2.0 if s.ends.y > 0.0 else 2.1, d.low + 0.20), Vector2(1.0 if s.ends.x > 0.0 else 0.9, d.low + 0.20)], d.skirt, S.FIXED, Vector2.ZERO, 6, 1, 0.006)


## A window or a door on both sides, from z0 back to z1.
static func pane(k: Kit, s: Shell, z0: float, z1: float, y0: float, y1: float, tone: Color, code: int, fine: bool, off := 0.010, round := 0.10) -> void:
	var size := Vector2(absf(z0 - z1), y1 - y0)
	k.patch(Side.new(s), [Vector2(-z0, y0), Vector2(-z1, y0), Vector2(-z1, y1), Vector2(-z0, y1)], tone, code, Vector2(round / size.x, round / size.y) if fine and round > 0.0 else Vector2.ZERO, 1, 3 if fine else 1, off)


static func door(k: Kit, s: Shell, z: float, wide: float, tone: Color, fine: bool) -> void:
	var y0: float = s.d.low + (0.06 if s.d.low < 0.5 else 0.10)
	var y1: float = s.d.glass[1] + 0.06
	pane(k, s, z + wide / 2.0 + 0.04, z - wide / 2.0 - 0.04, y0 - 0.03, y1 + 0.04, EDGE, S.FIXED, fine, 0.014, 0.04)
	for e: float in [-1.0, 1.0]:
		var m := z + e * wide / 4.0
		var half := wide / 4.0 - 0.012
		pane(k, s, m + half, m - half, y0, y1, tone, S.FIXED, fine, 0.020, 0.03)
		pane(k, s, m + half - 0.07, m - half + 0.07, y0 + (0.22 if s.d.low < 0.5 else 0.75), y1 - 0.10, PANE, S.PANE, fine, 0.026, 0.08)


## Windscreen, sign, lamps: at the end `e`, 1 in front, -1 at the back. mark: where the sign is, [height below, above, half as a share].
static func face(k: Kit, s: Shell, e: float, leads: bool, chin: Color, fine: bool) -> void:
	var d := s.d
	var m := 0.0 if e > 0.0 else 3.0
	var g0: float = d.glass[0] - 0.06
	var g1: float = d.glass[1] + 0.02
	var sign_: Array = [g1 + 0.05, g1 + 0.33]
	var q := func(x: float, y0: float, y1: float) -> Array: return [Vector2(m - x, y0), Vector2(m + x, y0), Vector2(m + x, y1), Vector2(m - x, y1)]
	var n := 8 if fine else 3
	k.patch(s, q.call(0.86, g0 - 0.05, sign_[1] + 0.03), EDGE, S.FIXED, Vector2(0.05, 0.08) if fine else Vector2.ZERO, n, 4 if fine else 2, 0.008, false)
	k.patch(s, q.call(0.80, g0, g1), PANE, S.PANE, Vector2(0.05, 0.08) if fine else Vector2.ZERO, n, 4 if fine else 2, 0.022, false)
	k.patch(s, q.call(0.62, sign_[0], sign_[1]), Color("14161b"), S.FIXED, Vector2.ZERO, n, 1, 0.024, false)
	k.words(s, Vector2(m - (0.30 if d.nose > 1.0 else 0.36), sign_[0]), Vector2(m + (0.30 if d.nose > 1.0 else 0.36), sign_[1]))
	k.patch(s, q.call(0.98, d.low + 0.02, d.low + (0.42 if d.low < 0.5 else 0.36)), chin, S.FIXED, Vector2(0.03, 0.2) if fine else Vector2.ZERO, n, 2, 0.008, false)
	var y: float = d.low + (0.52 if d.low < 0.5 else 0.50)
	for x: float in [-1.0, 1.0]:
		var a := m + x * 0.52
		var b := m + x * 0.78
		var tone := LAMP if leads else Color("c2182b")
		if fine: k.patch(s, [Vector2(minf(a, b) - 0.03, y - 0.03), Vector2(maxf(a, b) + 0.03, y - 0.03), Vector2(maxf(a, b) + 0.03, y + 0.19), Vector2(minf(a, b) - 0.03, y + 0.19)], EDGE, S.FIXED, Vector2(0.15, 0.3), 2, 1, 0.012, false)
		k.patch(s, [Vector2(minf(a, b), y), Vector2(maxf(a, b), y), Vector2(maxf(a, b), y + 0.16), Vector2(minf(a, b), y + 0.16)], tone, S.HEAD if leads else S.TAIL, Vector2(0.2, 0.35) if fine else Vector2.ZERO, 2, 1, 0.018, false)
		if fine and not leads: k.patch(s, [Vector2(lerpf(a, b, 0.5) - 0.05, y + 0.03), Vector2(lerpf(a, b, 0.5) + 0.05, y + 0.03), Vector2(lerpf(a, b, 0.5) + 0.05, y + 0.13), Vector2(lerpf(a, b, 0.5) - 0.05, y + 0.13)], Color("f0505a"), S.BRAKE, Vector2.ZERO, 1, 1, 0.022, false)
	if fine:                             # one wiper
		k.line(s, [Vector2(m - 0.25, g0 + 0.03), Vector2(m + 0.18, g0 + 0.62)], 0.03, BLACK, 0.030, false)


static func bogie(k: Kit, z: float, r: float, wide: float, fine: bool) -> void:
	for dz: float in [-0.95, 0.95]:
		k.hub = Vector2(r, z + dz)
		for s: float in [-1.0, 1.0]:
			var t := Transform3D(Basis(Vector3(0, 1, 0), Vector3(s, 0, 0), Vector3(0, 0, -s)), Vector3(s * 0.72, r, z + dz))
			k.lathe(t, [Vector2(r, -0.06), Vector2(r, 0.06), Vector2(r * 0.8, 0.07)], 14 if fine else 7, STEEL, S.FIXED, true, true)
			k.lathe(t, [Vector2(r * 0.8, 0.07), Vector2(0, 0.05)], 14 if fine else 7, DARK, S.FIXED, false, false, t * Vector3(0, -3, 0))
			if fine:
				for i in 4: k.face([t * Vector3(sin(i * PI / 2) * r * 0.2 - cos(i * PI / 2) * 0.03, 0.075, cos(i * PI / 2) * r * 0.2 + sin(i * PI / 2) * 0.03), t * Vector3(sin(i * PI / 2) * r * 0.75 - cos(i * PI / 2) * 0.03, 0.075, cos(i * PI / 2) * r * 0.75 + sin(i * PI / 2) * 0.03),
					t * Vector3(sin(i * PI / 2) * r * 0.75 + cos(i * PI / 2) * 0.03, 0.075, cos(i * PI / 2) * r * 0.75 - sin(i * PI / 2) * 0.03), t * Vector3(sin(i * PI / 2) * r * 0.2 + cos(i * PI / 2) * 0.03, 0.075, cos(i * PI / 2) * r * 0.2 - sin(i * PI / 2) * 0.03)], t.basis.y, STEEL, S.FIXED, false)
	k.hub = Vector2.ZERO
	for s: float in [-1.0, 1.0]:
		k.box(Vector3(s * wide, r + 0.08, z), Vector3(0.12, 0.20, 2.5), DARK)
		if fine:
			for dz: float in [-0.95, 0.95]: k.box(Vector3(s * (wide + 0.04), r + 0.02, z + dz), Vector3(0.12, 0.24, 0.26), STEEL)
	k.box(Vector3(0, r + 0.05, z), Vector3(1.2, 0.22, 1.0), BLACK)


## A one-armed pantograph up to the wire.
static func pantograph(k: Kit, z: float, roof: float, fine: bool) -> void:
	var tip := Vehicles.WIRE
	k.box(Vector3(0, roof + 0.10, z), Vector3(1.0, 0.10, 1.5), STEEL)
	var knee := Vector3(0, lerpf(roof, tip, 0.52), z - 1.05)
	for s: float in [-1.0, 1.0]:
		k.bar(Vector3(s * 0.22, roof + 0.15, z + 0.45), knee + Vector3(s * 0.05, 0, 0), 0.07, DARK)
		k.bar(knee + Vector3(s * 0.05, 0, 0), Vector3(s * 0.34, tip - 0.08, z + 0.35), 0.05, DARK)
		k.bar(Vector3(s * 0.55, tip - 0.03, z + 0.35), Vector3(s * 0.86, tip - 0.20, z + 0.35), 0.045, DARK)
	for dz: float in ([-0.17, 0.17] if fine else [0.0]): k.bar(Vector3(-0.56, tip - 0.03, z + 0.35 + dz), Vector3(0.56, tip - 0.03, z + 0.35 + dz), 0.05, BLACK)


static func bellows(k: Kit, s: Shell, e: float, fine: bool) -> void:
	var d := s.d
	for i in (3 if fine else 1):
		var w: float = d.wide * (0.90 if i % 2 == 0 else 0.84)
		k.box(Vector3(0, (d.low + d.top) / 2.0 + 0.02, e * (d.half + (0.03 + i * 0.075 if fine else 0.1))), Vector3(w * 2.0, d.top - d.low - 0.10, 0.075 if fine else 0.22), BLACK if i % 2 == 0 else DARK)


## part: 1 front, 0 middle, -1 back.
static func tram(k: Kit, high: bool, part: int, fine: bool) -> void:
	var d: Dictionary = HIGH if high else LOW
	k.lift = 0.0 if fine else 0.012
	var s := Shell.new(d, part > 0, part < 0)
	var b: float = d.half
	body(k, s, fine)
	var y0: float = d.glass[0]
	var y1: float = d.glass[1]
	# the dark band with the windows and the doors in it
	var z0 := b - (1.75 if part > 0 else 0.12)
	var z1 := -b + (1.75 if part < 0 else 0.12)
	if not high: pane(k, s, z0 + 0.2, z1 - 0.2, y0 - 0.06, y1 + 0.06, EDGE, S.FIXED, fine, 0.006, 0.12)
	var doors: Array = {1: [1.2, -2.6], 0: [2.3, -2.3], -1: [2.6, -1.2]}[part]
	var wide := 1.30
	for z: float in doors: door(k, s, z, wide, (WHITE if high else PALE) if fine or not high else WHITE, fine)
	var free := z0
	for z: float in doors + [z1 - wide / 2.0 - 0.14]:
		var to := z + wide / 2.0 + 0.14
		var many := maxi(1, roundi((free - to) / 1.35))
		if free - to > 0.35:
			for i in many:
				var a := lerpf(free, to, float(i) / many) - 0.045
				var c := lerpf(free, to, (i + 1.0) / many) + 0.045
				if high and fine: pane(k, s, a + 0.035, c - 0.035, y0 - 0.035, y1 + 0.035, EDGE, S.FIXED, fine, 0.006, 0.12)
				pane(k, s, a, c, y0, y1, PANE, S.PANE, fine, 0.011, 0.09)
		free = z - wide / 2.0 - 0.14
	var side := func(y: float, tall: float, tone: Color) -> void:
		k.patch(s, [Vector2(1.0 if part > 0 else 0.95, y), Vector2(2.0 if part < 0 else 2.05, y), Vector2(2.0 if part < 0 else 2.05, y + tall), Vector2(1.0 if part > 0 else 0.95, y + tall)], tone, S.FIXED, Vector2.ZERO, 6 if fine else 1, 1, 0.007)
	if not high: side.call(y0 - 0.22, 0.09, RED)
	else: side.call(y0 - 0.16, 0.05, WHITE)
	if part != 0:
		var e := float(part)
		if part > 0: pane(k, s, b - 0.98, b - 1.62, y0 - 0.05, y1, PANE, S.PANE, fine, 0.012, 0.10)      # beside the driver
		else: pane(k, s, -b + 1.62, -b + 0.98, y0 - 0.05, y1, PANE, S.PANE, fine, 0.012, 0.10)
		face(k, s, e, part > 0, RED if not high else DEEP, fine)
		k.bar(Vector3(0, d.low + 0.12, e * (b - 0.25)), Vector3(0, d.low + 0.12, e * (b + 0.18)), 0.16, DARK)
		for x: float in [-1.0, 1.0]:      # mirrors
			k.box(Vector3(x * (d.wide + 0.10), y1 - 0.30, e * (b - 0.95)), Vector3(0.10, 0.34, 0.14), BLACK)
			if fine: k.bar(Vector3(x * (d.wide - 0.06), y1 - 0.05, e * (b - 0.95)), Vector3(x * (d.wide + 0.10), y1 - 0.12, e * (b - 0.95)), 0.035, BLACK)
		if fine: pane(k, s, e * (b - 1.95) + 0.5, e * (b - 1.95) - 0.5, y1 + 0.10, y1 + 0.30, Color("14161b"), S.FIXED, fine, 0.010, 0.0)
		for right: bool in [false, true]: k.words(Side.new(s, right), Vector2(-e * (b - 1.95) - 0.5, y1 + 0.10), Vector2(-e * (b - 1.95) + 0.5, y1 + 0.30))
	for e: int in [1, -1]:
		if e != part: bellows(k, s, e, fine)
	# wheels: under the ends of the middle and the front, the way articulated trams have them
	var r := 0.34 if high else 0.30
	match part:
		1: bogie(k, 1.4, r, 0.98, fine)
		-1: bogie(k, -1.4, r, 0.98, fine)
		0:
			bogie(k, 3.35, r, 0.98, fine)
			bogie(k, -3.35, r, 0.98, fine)
	# on the roof
	var roof: float = d.top + d.crown
	if part == 0: pantograph(k, 1.6, roof, fine)
	var boxes: Array = {1: [[0.3, 2.6], [-3.0, 1.8]], 0: [[-2.0, 2.8]], -1: [[-0.3, 2.6], [3.0, 1.8]]}[part]
	for x: Array in boxes:
		if fine: k.pebble(Vector3(0, roof + 0.10, x[0]), Vector3(1.55, 0.36, x[1]), PALE if high else GREY, S.FIXED, 12, 4, 0.3)
		else: k.box(Vector3(0, roof + 0.08, x[0]), Vector3(1.45, 0.30, x[1]), PALE if high else GREY)


## A cover on the roof: round corners, sides that lean in, a soft upper edge.
static func hood(k: Kit, at: Vector3, size: Vector3, tone: Color, fine: bool) -> void:
	var rows := []
	for step: Array in ([[0.0, 0.0], [0.70, 0.05], [0.92, 0.10], [1.0, 0.20]] if fine else [[0.0, 0.0], [0.8, 0.06], [1.0, 0.18]]):
		var row := PackedVector3Array()
		for corner in 4:
			for i in (4 if fine else 2):
				var t := (corner + i / (3.0 if fine else 1.0)) * PI / 2.0
				var r := 0.24 - float(step[1]) * 0.6
				var mid := Vector2(size.x / 2.0 - float(step[1]) - r, size.z / 2.0 - float(step[1]) * 1.6 - r) * Vector2(1.0 if corner in [0, 3] else -1.0, 1.0 if corner < 2 else -1.0)
				row.append(at + Vector3(mid.x + cos(t) * r, size.y * float(step[0]), mid.y + sin(t) * r))
		rows.append(row)
	k.grid(rows, at, tone, S.FIXED, true)
	var top := []
	for i in rows[-1].size(): top.append(rows[-1][i])
	k.face(top, Vector3.UP, tone, S.FIXED)


static func bus(k: Kit, fine: bool) -> void:
	k.lift = 0.0 if fine else 0.012
	var d := BUS
	var s := Shell.new(d, true, true)
	var b: float = d.half
	body(k, s, fine)
	var y0: float = d.glass[0]
	var y1: float = d.glass[1]
	pane(k, s, b - 0.75, -b + 0.55, y0 - 0.05, y1 + 0.05, EDGE, S.FIXED, fine, 0.006, 0.10)
	var free := b - 1.95
	# doors on the right (-x) only: the band of windows runs through on the other side
	for i in 6:
		var a := free - i * 1.55
		pane(k, s, a, a - 1.47, y0, y1, PANE, S.PANE, fine, 0.011, 0.09)
	pane(k, s, b - 0.80, b - 1.87, y0 - 0.1, y1, PANE, S.PANE, fine, 0.012, 0.09)
	k.patch(s, [Vector2(1.0, y0 - 0.24), Vector2(2.0, y0 - 0.24), Vector2(2.0, y0 - 0.14), Vector2(1.0, y0 - 0.14)], RED, S.FIXED, Vector2.ZERO, 6 if fine else 1, 1, 0.007)
	var right := Side.new(s, true)
	if fine: pane(k, s, b - 2.6, b - 3.9, y1 + 0.08, y1 + 0.28, Color("14161b"), S.FIXED, fine, 0.010, 0.0)
	for o: Object in [Side.new(s), right]: k.words(o, Vector2(2.6 - b, y1 + 0.08), Vector2(3.9 - b, y1 + 0.28))
	for z: float in [b - 1.32, -0.55]:
		var low := 0.38
		var q := func(z0: float, z1: float, ya: float, yb: float) -> Array: return [Vector2(-z0, ya), Vector2(-z1, ya), Vector2(-z1, yb), Vector2(-z0, yb)]
		k.patch(right, q.call(z + 0.64, z - 0.64, low, y1 + 0.03), EDGE, S.FIXED, Vector2.ZERO, 1, 3, 0.016, false)
		for e: float in [-0.31, 0.31]:
			k.patch(right, q.call(z + e + 0.29, z + e - 0.29, low + 0.04, y1), PALE, S.FIXED, Vector2.ZERO, 1, 3, 0.021, false)
			k.patch(right, q.call(z + e + 0.23, z + e - 0.23, low + 0.16, y1 - 0.08), PANE, S.PANE, Vector2(0.15, 0.04) if fine else Vector2.ZERO, 1, 3, 0.027, false)
	face(k, s, 1.0, true, DARK, fine)
	face(k, s, -1.0, false, DARK, fine)
	for x: float in [-1.0, 1.0]:
		k.box(Vector3(x * (d.wide + 0.16), y1 - 0.18, b - 0.05), Vector3(0.20, 0.42, 0.14), BLACK)
		if fine: k.bar(Vector3(x * (d.wide - 0.10), y1 + 0.12, b - 0.45), Vector3(x * (d.wide + 0.16), y1 + 0.02, b - 0.05), 0.05, BLACK)
	for z: float in [3.25, -2.65]:        # dark arches with the wheels in them
		var arc := []
		for i in (9 if fine else 5):
			var t := i * PI / (8.0 if fine else 4.0)
			arc.append(Vector2(cos(t), sin(t)))
		for side: float in [-1.0, 1.0]:
			var p := []
			p.append(Vector3(side * (d.wide + 0.004), d.low, z + 0.62))
			for c: Vector2 in arc: p.append(Vector3(side * (d.wide + 0.012), 0.52 + c.y * 0.60, z + c.x * 0.62))
			p.append(Vector3(side * (d.wide + 0.004), d.low, z - 0.62))
			k.face(p, Vector3(side, 0, 0), BLACK, S.FIXED, false)
		Cars.wheel(k, d.wide + 0.028, 0.48, z, 0.30, 0, fine)
	var roof: float = d.top + d.crown
	hood(k, Vector3(0, roof - 0.12, 1.1), Vector3(1.72, 0.36, 2.7), WHITE, fine)         # air conditioning
	hood(k, Vector3(0, roof - 0.12, -3.7), Vector3(1.86, 0.42, 3.0), WHITE, fine)        # batteries
	if fine:
		for x: float in [-0.38, 0.38]:
			k.lathe(Transform3D(Basis(), Vector3(x, roof + 0.235, 1.1)), [Vector2(0.27, 0.0), Vector2(0.27, 0.025), Vector2(0.21, 0.03), Vector2(0.0, 0.03)], 12, BLACK, S.FIXED, false)
		for i in 5: k.box(Vector3(0, roof + 0.305, -4.6 + i * 0.45), Vector3(1.2, 0.02, 0.12), PALE, S.FIXED, Basis(), false)
		for z: float in [3.6, -1.35]: k.box(Vector3(0, roof + 0.02, z), Vector3(0.74, 0.09, 0.74), PALE)      # hatches
	k.lift = 0.0
