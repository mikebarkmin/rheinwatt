extends RefCounted
## Cars, vans and buses. One recipe with many measurements: a body with wheel arches, a cabin on top, and patches for all that is not painted.
## fine: with joints, handles, spokes; otherwise for far away, with the same outline.

const Kit := preload("res://tools/vehicle_kit.gd")
const S := Vehicles.Stuff

const BLACK := Color("22252c")
const RUBBER := Color("2a2d34")
const TRIM := Color("3a3f49")
const GLASS := Color("2b4560")
const EDGE := Color("171b24")
const LAMP := Color("e6edf5")
const RED := Color("c2182b")
const AMBER := Color("ee8a1f")
const ALLOY := Color("b9bfc9")
const CHROME := Color("cdd3db")
const PLATE := Color("f4f5f0")
const WHITE := Color.WHITE
const JOINT := Color(0.42, 0.42, 0.46)      # of the paint

## long, wide, front and rear axle, radius of the wheels, hood: height of the upper edge along the car, cabin: [front below, front above, rear above, rear below, base, roof, half width below, above, crown]
const CARS := {
	"hatch": {long = 4.06, wide = 1.76, axles = Vector2(1.20, -1.36), r = 0.315, hood = [Vector2(-2.03, 0.90), Vector2(-1.75, 0.985), Vector2(-0.6, 0.965), Vector2(0.75, 0.925), Vector2(1.25, 0.86), Vector2(1.7, 0.77), Vector2(2.03, 0.665)],
		cabin = [1.10, 0.28, -1.50, -1.92, 0.90, 1.41, 0.80, 0.585, 0.065], posts = [1.02, 1.445, 1.475, 1.86], tail = 0.0, rims = 5},
	"estate": {long = 4.68, wide = 1.83, axles = Vector2(1.43, -1.38), r = 0.33, hood = [Vector2(-2.34, 0.93), Vector2(-2.1, 1.0), Vector2(-0.6, 0.98), Vector2(0.85, 0.94), Vector2(1.4, 0.87), Vector2(1.95, 0.78), Vector2(2.34, 0.67)],
		cabin = [1.22, 0.36, -1.88, -2.20, 0.92, 1.40, 0.83, 0.605, 0.06], posts = [1.02, 1.375, 1.40, 1.665, 1.69, 1.93], tail = 0.0, rims = 10, rails = true},
	"saloon": {long = 4.72, wide = 1.83, axles = Vector2(1.43, -1.42), r = 0.335, hood = [Vector2(-2.36, 0.92), Vector2(-2.15, 1.0), Vector2(-1.5, 1.01), Vector2(-0.6, 0.98), Vector2(0.85, 0.93), Vector2(1.4, 0.87), Vector2(1.95, 0.775), Vector2(2.36, 0.66)],
		cabin = [1.22, 0.32, -0.98, -1.78, 0.92, 1.375, 0.82, 0.585, 0.06], posts = [1.02, 1.475, 1.505, 1.95], tail = 0.0, rims = 5, chrome = true},
	"suv": {long = 4.38, wide = 1.84, axles = Vector2(1.30, -1.36), r = 0.36, sill = 0.27, hood = [Vector2(-2.19, 1.0), Vector2(-1.95, 1.10), Vector2(-0.6, 1.08), Vector2(0.75, 1.045), Vector2(1.25, 1.0), Vector2(1.8, 0.92), Vector2(2.19, 0.80)],
		cabin = [1.10, 0.30, -1.62, -2.04, 1.01, 1.555, 0.84, 0.64, 0.06], posts = [1.02, 1.43, 1.46, 1.90], tail = 0.0, clad = 0.09, rims = 5, rails = true},
	"mini": {long = 3.52, wide = 1.60, axles = Vector2(1.12, -1.18), r = 0.285, hood = [Vector2(-1.76, 0.88), Vector2(-1.5, 0.93), Vector2(-0.5, 0.92), Vector2(0.7, 0.89), Vector2(1.1, 0.84), Vector2(1.5, 0.76), Vector2(1.76, 0.67)],
		cabin = [1.02, 0.40, -1.36, -1.68, 0.87, 1.375, 0.735, 0.585, 0.05], posts = [1.02, 1.50, 1.53, 1.91], tail = 0.0, rims = 0, plain = true, doors = 2},
	"ecar": {long = 4.28, wide = 1.82, axles = Vector2(1.38, -1.40), r = 0.35, hood = [Vector2(-2.14, 0.97), Vector2(-1.9, 1.04), Vector2(-0.6, 1.0), Vector2(0.9, 0.96), Vector2(1.4, 0.90), Vector2(1.85, 0.82), Vector2(2.14, 0.71)],
		cabin = [1.38, 0.36, -1.52, -2.04, 0.94, 1.475, 0.83, 0.60, 0.07], posts = [1.02, 1.455, 1.485, 1.90], tail = 0.0, rims = 4, closed = true, roof = true},
	"van": {long = 4.96, wide = 1.92, axles = Vector2(1.56, -1.48), r = 0.335, sill = 0.24, hood = [Vector2(-2.48, 1.12), Vector2(-2.3, 1.16), Vector2(0.9, 1.14), Vector2(1.45, 1.10), Vector2(1.95, 1.01), Vector2(2.48, 0.84)],
		cabin = [1.86, 0.98, -2.30, -2.39, 1.09, 1.87, 0.91, 0.76, 0.06], posts = [1.02, 1.27], tail = 0.0, rims = 0, plain = true, box = true, clad = 0.05},
	"bus_van": {long = 4.96, wide = 1.92, axles = Vector2(1.56, -1.48), r = 0.345, sill = 0.24, hood = [Vector2(-2.48, 1.12), Vector2(-2.3, 1.16), Vector2(0.9, 1.14), Vector2(1.45, 1.10), Vector2(1.95, 1.01), Vector2(2.48, 0.84)],
		cabin = [1.86, 0.98, -2.30, -2.39, 1.09, 1.87, 0.91, 0.76, 0.06], posts = [1.02, 1.27, 1.30, 1.62, 1.65, 1.95], tail = 0.0, rims = 5, box = true},
	"delivery": {long = 5.70, wide = 2.00, axles = Vector2(1.95, -1.62), r = 0.345, sill = 0.26, hood = [Vector2(-2.85, 1.22), Vector2(-2.7, 1.24), Vector2(1.3, 1.24), Vector2(1.8, 1.20), Vector2(2.3, 1.10), Vector2(2.85, 0.90)],
		cabin = [2.24, 1.42, -2.70, -2.76, 1.18, 2.50, 0.955, 0.86, 0.05], posts = [1.02, 1.17], tail = 0.0, rims = 0, plain = true, box = true, clad = 0.12},
}


class Body:
	var d: Dictionary
	var half := 0.0
	var wide := 0.0
	var sill := 0.2
	var zf := 0.0                       # where the round corners begin
	var zr := 0.0
	var arch := 0.0

	func _init(spec: Dictionary) -> void:
		d = spec
		half = d.long / 2.0
		wide = d.wide / 2.0
		sill = d.get("sill", 0.21)
		arch = d.r + d.get("gap", 0.05)
		zf = d.axles.x + arch + 0.03
		zr = d.axles.y - arch - 0.03

	func q_of(a: float, y: float) -> float: return clampf((y - sill) / (top(a) - sill), -0.05, 1.05)

	func z_mid(a: float) -> float:
		if a <= 1.0: return zf + (half - zf) * pow(maxf(cos(a * PI / 2.0), 0.0), 0.9)
		if a >= 2.0: return zr - (half + zr) * pow(maxf(cos((3.0 - a) * PI / 2.0), 0.0), 0.9)
		return lerpf(zf, zr, a - 1.0)

	func a_of(z: float) -> float: return 1.0 + (zf - z) / (zf - zr)

	## The upper edge.
	func top(a: float) -> float: return Kit.along(d.hood, z_mid(absf(a) if a < 3.0 else 6.0 - a))

	func low(a: float) -> float:
		var z := z_mid(a)
		var out := sill
		for c: float in [d.axles.x, d.axles.y]:
			if absf(z - c) < arch: out = maxf(out, d.r + sqrt(arch * arch - (z - c) * (z - c)))
		return out

	func spot(a: float, y: float) -> Vector3:
		if a < 0.0: return spot(-a, y) * Vector3(-1, 1, 1)
		if a > 3.0: return spot(6.0 - a, y) * Vector3(-1, 1, 1)
		var q := q_of(a, y)
		var w := wide * Kit.along([Vector2(0, 0.915), Vector2(0.10, 0.96), Vector2(0.32, 0.995), Vector2(0.62, 1.0), Vector2(0.72, 0.988), Vector2(0.88, 0.95), Vector2(1, 0.895)] if not d.has("box") else [Vector2(0, 0.95), Vector2(0.15, 0.985), Vector2(0.5, 1.0), Vector2(0.8, 0.99), Vector2(1, 0.965)], q)
		var z := z_mid(a)
		w *= 1.0 - 0.035 * pow(absf(z) / half, 3.0)
		if a >= 1.0 and a <= 2.0: return Vector3(w, y, z)
		if a < 1.0:
			var f := half + Kit.along([Vector2(0, -0.13), Vector2(0.18, -0.02), Vector2(0.42, 0.0), Vector2(0.68, -0.02), Vector2(0.9, -0.09), Vector2(1, -0.17)], q)
			return Vector3(w * pow(maxf(sin(a * PI / 2.0), 0.0), 0.74), y, zf + (f - zf) * pow(maxf(cos(a * PI / 2.0), 0.0), 0.9))
		var b := half + Kit.along([Vector2(0, -0.12), Vector2(0.2, 0.0), Vector2(0.5, 0.0), Vector2(0.75, -0.02), Vector2(1, -0.07)], q)
		return Vector3(w * pow(maxf(sin((3.0 - a) * PI / 2.0), 0.0), 0.62), y, zr - (b + zr) * pow(maxf(cos((3.0 - a) * PI / 2.0), 0.0), 0.9))


## The same with heights as a share between sill and upper edge.
class Share:
	var on: Body
	func _init(body: Body) -> void: on = body
	func spot(a: float, v: float) -> Vector3: return on.spot(a, lerpf(on.sill, on.top(a), v))


class Cabin:
	var c: Array
	var tail := 0.0                    # length of the rear corners, 0: as usual
	func _init(spec: Dictionary) -> void:
		c = spec.cabin
		if spec.has("box"): tail = spec.long / 2.0 + spec.axles.y - spec.r - spec.get("gap", 0.05) - 0.03

	func spot(a: float, y: float) -> Vector3:
		if a < 0.0: return spot(-a, y) * Vector3(-1, 1, 1)
		if a > 3.0: return spot(6.0 - a, y) * Vector3(-1, 1, 1)
		var v: float = (y - c[4]) / (c[5] - c[4])
		var bow := 0.018 * 4.0 * v * (1.0 - v)
		var w: float = lerpf(c[6], c[7], v) + bow
		var f: float = lerpf(c[0], c[1], v) + bow
		var r: float = lerpf(c[3], c[2], v) - bow
		var cf := lerpf(0.42, 0.30, v)
		var cr := lerpf(0.26, 0.22, v) if tail == 0.0 else tail - 0.02
		if a < 1.0: return Vector3(w * pow(sin(a * PI / 2.0), 0.72), y, f - cf + cf * pow(maxf(cos(a * PI / 2.0), 0.0), 0.95))
		if a > 2.0: return Vector3(w * pow(maxf(sin((3.0 - a) * PI / 2.0), 0.0), 0.6), y, r + cr - cr * pow(maxf(cos((3.0 - a) * PI / 2.0), 0.0), 0.95))
		return Vector3(w, y, lerpf(f - cf, r + cr, a - 1.0))


## Once round: the left side from front to rear, and back along the right one.
static func _round(half: Array) -> Array:
	var out := half.duplicate()
	for i in range(half.size() - 2, 0, -1): out.append(6.0 - half[i] if half[i] > 1.5 else -half[i])
	return out


static func car(k: Kit, what: String, fine: bool) -> void:
	var d: Dictionary = CARS[what]
	k.lift = 0.0 if fine else 0.022
	var b := Body.new(d)
	var h := Share.new(b)
	var c := Cabin.new(d)
	var at := [0.0, 0.3, 0.55, 0.74, 0.9, 1.0] if fine else [0.0, 0.55, 0.85]
	for n in 2:
		var z: float = d.axles.x if n == 0 else d.axles.y
		var steps := [1.0005, 0.9995, 0.96, 0.82, 0.57, 0.20, -0.20, -0.57, -0.82, -0.96, -0.9995, -1.0005] if fine else [1.001, 0.999, 0.72, 0.0, -0.72, -0.999, -1.001]
		for x: float in steps: at.append(b.a_of(z + x * b.arch))
		if n == 0 and fine: at.append_array([b.a_of(0.5), b.a_of(-0.4)])
	at.append_array([2.0, 2.12, 2.3, 2.5, 2.72, 3.0] if fine else [2.2, 2.5, 3.0])
	var ring := _round(at)
	var row := func(v: float) -> PackedVector3Array:
		var out := PackedVector3Array()
		for a: float in ring:
			var y0 := b.low(absf(a) if a < 3.0 else 6.0 - a)
			out.append(b.spot(a, lerpf(y0, b.top(a), v)))
		return out
	var lid := func(x: float) -> PackedVector3Array:
		var out := PackedVector3Array()
		for a: float in ring:
			var p := b.spot(a, b.top(a))
			out.append(Vector3(p.x * x, p.y + 0.055 * (1.0 - pow(x, 3.0)) * (1.0 - pow(absf(p.z) / b.half, 4.0)), p.z))
		return out
	var clad: float = d.get("clad", 0.0)
	var foot := func(rise: float) -> PackedVector3Array:
		var out := PackedVector3Array()
		for a: float in ring: out.append(b.spot(a, b.low(absf(a) if a < 3.0 else 6.0 - a) + rise))
		return out
	var under := func(x: float) -> PackedVector3Array:
		var out := PackedVector3Array()
		for p: Vector3 in row.call(0.0): out.append(Vector3(p.x * x, p.y, p.z if absf(p.z) < b.half - 0.3 else p.z * 0.97))
		return out
	var core := func(p: Vector3) -> Vector3: return Vector3(0, 0.55, clampf(p.z, -b.half + 0.8, b.half - 0.8))
	var low_rows := [foot.call(clad)] if clad > 0.0 else [row.call(0.0)]
	for v: float in ([0.22, 0.42, 0.58, 0.70] if fine else [0.42, 0.70]): low_rows.append(row.call(v))
	if clad > 0.0: k.grid([row.call(0.0), foot.call(clad)], core, TRIM, S.FIXED, true)
	k.grid(low_rows, core, WHITE, S.PAINT, true)
	var up_rows := [row.call(0.70)]
	for v: float in ([0.86, 1.0] if fine else [1.0]): up_rows.append(row.call(v))
	for x: float in ([0.94, 0.7, 0.0] if fine else [0.75, 0.0]): up_rows.append(lid.call(x))
	k.grid(up_rows, core, WHITE, S.PAINT, true)
	k.grid([row.call(0.0), under.call(0.8), under.call(0.0)], func(p: Vector3) -> Vector3: return p + Vector3.UP * 0.4, BLACK, S.FIXED, true)

	# the cabin
	var ca := [0.0, 0.3, 0.55, 0.75, 0.9, 1.0, 1.25, 1.5, 1.75, 2.0, 2.2, 2.45, 2.7, 3.0] if fine else [0.0, 0.5, 0.85, 1.0, 1.5, 2.0, 2.3, 3.0]
	var cring := _round(ca)
	var walls := []
	for v: float in ([-0.12, 0.35, 0.7, 1.0] if fine else [-0.12, 1.0]):
		var line := PackedVector3Array()
		for a: float in cring: line.append(c.spot(a, lerpf(d.cabin[4], d.cabin[5], v)))
		walls.append(line)
	var zm: float = (d.cabin[1] + d.cabin[2]) / 2.0
	var zh: float = (d.cabin[1] - d.cabin[2]) / 2.0
	for x: float in ([0.95, 0.72, 0.0] if fine else [0.8, 0.0]):
		var line := PackedVector3Array()
		for a: float in cring:
			var p := c.spot(a, d.cabin[5])
			line.append(Vector3(p.x * x, p.y + d.cabin[8] * (1.0 - pow(x, 3.0)) * (1.0 - pow(absf((p.z - zm) / zh), 4.0)), p.z))
		walls.append(line)
	var dark_from := (4 if fine else 2) if d.has("roof") else 99
	k.grid(walls, func(p: Vector3) -> Vector3: return Vector3(0, d.cabin[4], clampf(p.z, -1.0, 0.4)), func(_i: int, j: int) -> Color: return Color("3b4656") if j >= dark_from - 1 else WHITE,
		func(_i: int, j: int) -> int: return S.FIXED if j >= dark_from - 1 else S.PAINT, true)
	_glass(k, d, c, fine)
	_face(k, d, b, h, c, fine)
	_joints(k, d, b, h, c, fine)
	for n in 2:
		var z: float = d.axles.x if n == 0 else d.axles.y
		wheel(k, b.wide * 0.955, d.r, z, 0.21, d.rims, fine)


static func _glass(k: Kit, d: Dictionary, c: Cabin, fine: bool) -> void:
	var y0: float = d.cabin[4]
	var y1: float = d.cabin[5]
	var y := func(v: float) -> float: return lerpf(y0, y1, v)
	var n := 6 if fine else 2
	var r := Vector2(0.10, 0.14) if fine else Vector2.ZERO
	# windscreen and rear window, each in a dark edge
	if fine: k.patch(c, [Vector2(-0.80, y.call(0.10)), Vector2(0.80, y.call(0.10)), Vector2(0.80, y.call(0.965)), Vector2(-0.80, y.call(0.965))], EDGE, S.FIXED, Vector2(0.05, 0.08), n, 2, 0.003, false)
	k.patch(c, [Vector2(-0.77, y.call(0.14)), Vector2(0.77, y.call(0.14)), Vector2(0.77, y.call(0.93)), Vector2(-0.77, y.call(0.93))], GLASS, S.GLASS, Vector2(0.05, 0.08) if fine else Vector2.ZERO, n, 2 if fine else 1, 0.006, false)
	if d.has("box") and d.rims == 0 and d.posts.size() == 2:      # a van without windows at the back: two doors
		if fine:
			k.line(c, [Vector2(3, y.call(-0.05)), Vector2(3, y.call(0.97))], 0.014, JOINT, 0.003, false, S.PAINT)
			for s: float in [-1.0, 1.0]: k.patch(c, [Vector2(3 + s * 0.08, y.call(0.45)), Vector2(3 + s * 0.42, y.call(0.45)), Vector2(3 + s * 0.42, y.call(0.88)), Vector2(3 + s * 0.08, y.call(0.88))], GLASS, S.GLASS, r, 2, 1, 0.005, false)
	else:
		if fine: k.patch(c, [Vector2(2.24, y.call(0.12)), Vector2(3.76, y.call(0.12)), Vector2(3.76, y.call(0.93)), Vector2(2.24, y.call(0.93))], EDGE, S.FIXED, Vector2(0.07, 0.14), n, 2, 0.003, false)
		k.patch(c, [Vector2(2.28, y.call(0.17)), Vector2(3.72, y.call(0.17)), Vector2(3.72, y.call(0.88)), Vector2(2.28, y.call(0.88))], GLASS, S.GLASS, Vector2(0.07, 0.14) if fine else Vector2.ZERO, n, 2 if fine else 1, 0.006, false)
	var posts: Array = d.posts
	var low: float = y.call(0.13 if d.cabin[5] - y0 < 0.7 else 0.10)
	var top: float = y.call(0.90 if d.cabin[5] - y0 < 1.0 else 0.62)
	if fine: k.patch(c, [Vector2(posts[0] - 0.012, low - 0.012), Vector2(posts[-1] + 0.012, low - 0.012), Vector2(posts[-1] + 0.012, top + 0.018), Vector2(posts[0] - 0.012, top + 0.018)], EDGE, S.FIXED, Vector2(0.05, 0.16), 5, 2, 0.003)
	if d.has("chrome") and fine: k.line(c, [Vector2(posts[0], low - 0.015), Vector2(1.5, low - 0.015), Vector2(posts[-1], low - 0.015)], 0.018, CHROME, 0.006)
	for i in range(0, posts.size(), 2):
		k.patch(c, [Vector2(posts[i], low), Vector2(posts[i + 1], low), Vector2(posts[i + 1], top), Vector2(posts[i], top)], GLASS, S.GLASS, r, 2 if fine else 1, 2 if fine else 1, 0.006)
	if fine:                             # wipers
		k.line(c, [Vector2(-0.42, y.call(0.16)), Vector2(0.12, y.call(0.20))], 0.02, BLACK, 0.012, false)
		k.line(c, [Vector2(0.10, y.call(0.16)), Vector2(0.60, y.call(0.20))], 0.02, BLACK, 0.012, false)
		if not d.has("box"): k.line(c, [Vector2(2.86, y.call(0.91)), Vector2(3.14, y.call(0.91))], 0.03, RED, 0.008, false, S.BRAKE)
	if d.has("rails"):
		for s: float in [-1.0, 1.0]:
			var a := Vector3(s * (d.cabin[7] - 0.06), y1 + 0.045, d.cabin[1] - 0.25)
			var e := Vector3(s * (d.cabin[7] - 0.06), y1 + 0.045, d.cabin[2] + 0.20)
			k.bar(a, e, 0.035, Color("8d939d") if d.has("clad") else BLACK, S.FIXED)


static func _plate(k: Kit, h: Object, mid: float, v: float, wide: float) -> void:
	var tall := 0.15
	var q := func(x0: float, x1: float, y0: float, y1: float) -> Array: return [Vector2(mid + x0 * wide, v + y0 * tall), Vector2(mid + x1 * wide, v + y0 * tall), Vector2(mid + x1 * wide, v + y1 * tall), Vector2(mid + x0 * wide, v + y1 * tall)]
	k.patch(h, q.call(-1.06, 1.06, -0.62, 0.62), EDGE, S.FIXED, Vector2.ZERO, 1, 1, 0.010, false)
	k.patch(h, q.call(-1.0, 1.0, -0.5, 0.5), PLATE, S.FIXED, Vector2.ZERO, 1, 1, 0.014, false)
	var s := -1.0
	k.patch(h, q.call(s, s * 0.88, -0.5, 0.5) if s < 0.0 else q.call(0.88, 1.0, -0.5, 0.5), Color("1f4fa8"), S.FIXED, Vector2.ZERO, 1, 1, 0.017, false)
	for x: float in [-0.68, -0.30, -0.10, 0.26, 0.46, 0.66]:      # signs that say nothing
		k.patch(h, q.call(x, x + 0.13, -0.28, 0.28), Color("30343c"), S.FIXED, Vector2.ZERO, 1, 1, 0.017, false)


## Lamps, grille, number plates, bumpers. Heights are shares of the body.
static func _face(k: Kit, d: Dictionary, b: Body, h: Share, _c: Cabin, fine: bool) -> void:
	var plain: bool = d.has("plain")
	var closed: bool = d.has("closed")
	if plain:                            # bumpers without paint
		k.patch(h, [Vector2(-1.0, 0.0), Vector2(1.0, 0.0), Vector2(1.0, 0.34), Vector2(-1.0, 0.34)], TRIM, S.FIXED, Vector2.ZERO, 8 if fine else 4, 2, 0.012, false)
		k.patch(h, [Vector2(2.0, 0.0), Vector2(4.0, 0.0), Vector2(4.0, 0.34), Vector2(2.0, 0.34)], TRIM, S.FIXED, Vector2.ZERO, 8 if fine else 4, 2, 0.012, false)
	else:
		k.patch(h, [Vector2(-0.62, 0.05), Vector2(0.62, 0.05), Vector2(0.56, 0.25), Vector2(-0.56, 0.25)], BLACK, S.FIXED, Vector2(0.08, 0.3) if fine else Vector2.ZERO, 4 if fine else 2, 1, 0.005, false)
		k.patch(h, [Vector2(2.35, 0.02), Vector2(3.65, 0.02), Vector2(3.60, 0.20), Vector2(2.40, 0.20)], BLACK, S.FIXED, Vector2.ZERO, 4 if fine else 2, 1, 0.005, false)
	# headlamps
	var l := [Vector2(0.40, 0.66), Vector2(0.94, 0.70), Vector2(0.99, 0.86), Vector2(0.44, 0.84)] if not plain else [Vector2(0.42, 0.56), Vector2(0.86, 0.58), Vector2(0.88, 0.82), Vector2(0.44, 0.82)]
	if closed: l = [Vector2(0.44, 0.70), Vector2(0.96, 0.75), Vector2(1.02, 0.86), Vector2(0.46, 0.82)]
	var big := [l[0] + Vector2(-0.03, -0.03), l[1] + Vector2(0.03, -0.03), l[2] + Vector2(0.03, 0.03), l[3] + Vector2(-0.03, 0.03)]
	if fine: k.patch(h, big, EDGE, S.FIXED, Vector2(0.18, 0.3), 3, 1, 0.005)
	k.patch(h, l, LAMP, S.HEAD, Vector2(0.18, 0.35) if fine else Vector2.ZERO, 3 if fine else 2, 1, 0.009)
	if fine:
		var glow := func(x: float, y: float) -> Vector2: return (l[0] as Vector2).lerp(l[1], x).lerp((l[3] as Vector2).lerp(l[2], x), y)
		for x: float in [0.20, 0.52]:      # the lens
			k.patch(h, [glow.call(x, 0.28), glow.call(x + 0.22, 0.28), glow.call(x + 0.22, 0.78), glow.call(x, 0.78)], Color("8fa3bb"), S.HEAD, Vector2(0.4, 0.5), 1, 1, 0.012)
		if plain: k.patch(h, [glow.call(0.80, 0.08), glow.call(0.98, 0.08), glow.call(0.98, 0.92), glow.call(0.80, 0.92)], AMBER, S.FIXED, Vector2.ZERO, 1, 1, 0.012)
	# the grille
	if closed:
		k.patch(h, [Vector2(-0.44, 0.76), Vector2(0.44, 0.76), Vector2(0.44, 0.785), Vector2(-0.44, 0.785)], LAMP, S.HEAD, Vector2.ZERO, 4 if fine else 1, 1, 0.008, false)
	else:
		var g := [Vector2(-0.36, 0.46), Vector2(0.36, 0.46), Vector2(0.38, 0.76), Vector2(-0.38, 0.76)] if not plain else [Vector2(-0.38, 0.58), Vector2(0.38, 0.58), Vector2(0.38, 0.78), Vector2(-0.38, 0.78)]
		if fine and not plain: k.patch(h, [g[0] + Vector2(-0.02, -0.025), g[1] + Vector2(0.02, -0.025), g[2] + Vector2(0.02, 0.025), g[3] + Vector2(-0.02, 0.025)], CHROME, S.FIXED, Vector2(0.10, 0.3), 4, 1, 0.006, false)
		k.patch(h, g, BLACK, S.FIXED, Vector2(0.10, 0.3) if fine else Vector2.ZERO, 4 if fine else 1, 1, 0.009, false)
		if fine:
			for i in 2: k.line(h, [Vector2(-0.35, 0.56 + i * 0.09 if not plain else 0.645 + i * 0.07), Vector2(0, 0.56 + i * 0.09 if not plain else 0.645 + i * 0.07), Vector2(0.35, 0.56 + i * 0.09 if not plain else 0.645 + i * 0.07)], 0.014, Color("565c68"), 0.012, false)
	# rear lamps
	var t := [Vector2(2.06, 0.66), Vector2(2.50, 0.66), Vector2(2.54, 0.88), Vector2(2.02, 0.88)]
	if d.has("box"): t = [Vector2(2.10, 0.42), Vector2(2.34, 0.42), Vector2(2.34, 0.97), Vector2(2.10, 0.97)]
	elif plain: t = [Vector2(2.10, 0.52), Vector2(2.42, 0.52), Vector2(2.42, 0.90), Vector2(2.10, 0.90)]
	if fine: k.patch(h, [t[0] + Vector2(-0.025, -0.025), t[1] + Vector2(0.025, -0.025), t[2] + Vector2(0.025, 0.025), t[3] + Vector2(-0.025, 0.025)], EDGE, S.FIXED, Vector2(0.15, 0.25), 3, 1, 0.005)
	k.patch(h, t, RED, S.TAIL, Vector2(0.15, 0.3) if fine else Vector2.ZERO, 3 if fine else 2, 1, 0.009)
	if fine:
		var glow := func(x: float, y: float) -> Vector2: return (t[0] as Vector2).lerp(t[1], x).lerp((t[3] as Vector2).lerp(t[2], x), y)
		if d.has("box") or plain:
			k.patch(h, [glow.call(0.08, 0.66), glow.call(0.92, 0.66), glow.call(0.92, 0.82), glow.call(0.08, 0.82)], AMBER, S.FIXED, Vector2.ZERO, 1, 1, 0.012)
			k.patch(h, [glow.call(0.08, 0.10), glow.call(0.92, 0.10), glow.call(0.92, 0.26), glow.call(0.08, 0.26)], Color("e9e3e0"), S.FIXED, Vector2.ZERO, 1, 1, 0.012)
		else:
			k.patch(h, [glow.call(0.10, 0.55), glow.call(0.90, 0.55), glow.call(0.90, 0.78), glow.call(0.10, 0.78)], Color("f0505a"), S.BRAKE, Vector2.ZERO, 2, 1, 0.012)
			k.patch(h, [glow.call(0.55, 0.14), glow.call(0.88, 0.14), glow.call(0.88, 0.34), glow.call(0.55, 0.34)], Color("e9e3e0"), S.FIXED, Vector2.ZERO, 1, 1, 0.012)
	if closed: k.patch(h, [Vector2(2.52, 0.76), Vector2(3.48, 0.76), Vector2(3.48, 0.80), Vector2(2.52, 0.80)], RED, S.TAIL, Vector2.ZERO, 4 if fine else 1, 1, 0.008, false)
	if fine:
		_plate(k, h, 0.0, 0.36 if not plain else 0.22, 0.125 if not d.has("box") else 0.115)
		_plate(k, h, 3.0, 0.50 if not d.has("box") else 0.44, 0.125 / 1.35)
	elif true:
		k.patch(h, [Vector2(-0.12, 0.28), Vector2(0.12, 0.28), Vector2(0.12, 0.42), Vector2(-0.12, 0.42)], PLATE, S.FIXED, Vector2.ZERO, 1, 1, 0.013, false)
		k.patch(h, [Vector2(2.91, 0.42), Vector2(3.09, 0.42), Vector2(3.09, 0.56), Vector2(2.91, 0.56)], PLATE, S.FIXED, Vector2.ZERO, 1, 1, 0.013, false)
	if b.sill < 0.0: return


static func _joints(k: Kit, d: Dictionary, b: Body, h: Share, c: Cabin, fine: bool) -> void:
	var x: float = d.cabin[6] + 0.10
	var zm: float = lerpf(d.cabin[0], d.cabin[1], 0.22) - 0.40
	var ym: float = d.cabin[4] + (0.09 if not d.has("box") else 0.24)
	for s: float in [-1.0, 1.0]:
		var size := Vector3(0.21, 0.135, 0.12) if not d.has("box") else Vector3(0.16, 0.30, 0.12)
		if not fine: k.box(Vector3(s * x, ym, zm), size * 0.85, WHITE if not d.has("plain") else TRIM, S.PAINT if not d.has("plain") else S.FIXED)
		else:
			k.pebble(Vector3(s * x, ym, zm), size, WHITE if not d.has("plain") else TRIM, S.PAINT if not d.has("plain") else S.FIXED, 8, 4, 0.6)
			k.bar(Vector3(s * (x - 0.13), ym - 0.05, zm + 0.02), Vector3(s * (x - 0.04), ym - 0.03, zm), 0.045, BLACK)
			k.face([Vector3(s * (x - 0.09), ym - 0.045, zm - 0.063), Vector3(s * (x + 0.09), ym - 0.045, zm - 0.063), Vector3(s * (x + 0.09), ym + 0.045, zm - 0.063), Vector3(s * (x - 0.09), ym + 0.045, zm - 0.063)], Vector3.FORWARD, Color("9fb6c9"), S.FIXED, false)
	if not fine: return
	# the joints of the doors, their handles
	var y0: float = b.sill + 0.07 + d.get("clad", 0.0)
	var upright := func(z: float, low := -1.0) -> void:
		var a := b.a_of(z)
		var points := []
		for i in 5: points.append(Vector2(a, lerpf(y0 if low < 0.0 else low, b.top(a) - 0.005, i / 4.0)))
		k.line(b, points, 0.013, JOINT, 0.006, true, S.PAINT)
	var za: float = d.axles.x - b.arch - (0.10 if not d.has("box") else 0.06)
	var zb: float = c.spot(d.posts[1] + 0.014, d.cabin[4]).z
	var zc: float = c.spot(d.posts[mini(3, d.posts.size() - 1)], d.cabin[4]).z
	upright.call(za)
	upright.call(zb)
	var bottom := func(z0: float, z1: float) -> void: k.line(b, [Vector2(b.a_of(z0), y0), Vector2(b.a_of((z0 + z1) / 2.0), y0), Vector2(b.a_of(z1), y0)], 0.013, JOINT, 0.006, true, S.PAINT)
	bottom.call(za, zb)
	var handle := func(z: float) -> void:
		var y: float = lerpf(b.sill, b.top(b.a_of(z)), 0.80)
		k.patch(b, [Vector2(b.a_of(z + 0.09), y), Vector2(b.a_of(z - 0.09), y), Vector2(b.a_of(z - 0.09), y + 0.032), Vector2(b.a_of(z + 0.09), y + 0.032)], BLACK if d.has("plain") else Color(0.62, 0.62, 0.66), S.FIXED if d.has("plain") else S.PAINT, Vector2(0.15, 0.4), 1, 1, 0.012)
	handle.call(zb + 0.17)
	if d.has("box"):
		var zd := zb - 1.02
		upright.call(zd)
		bottom.call(zb, zd)
		handle.call(zb - 0.16)
		k.line(c, [Vector2(d.posts[1] + 0.014, d.cabin[4] + 0.02), Vector2(d.posts[1] + 0.014, d.cabin[5] - 0.03)], 0.013, JOINT, 0.006, true, S.PAINT)
		k.line(b, [Vector2(b.a_of(zd), lerpf(b.sill, b.top(1.5), 0.92)), Vector2(b.a_of(zd - 1.0), lerpf(b.sill, b.top(1.5), 0.92))], 0.03, Color(0.5, 0.5, 0.54), 0.006, true, S.PAINT)      # the rail of the sliding door
		k.line(b, [Vector2(3.0, b.sill + 0.42), Vector2(3.0, b.top(3.0))], 0.014, JOINT, 0.004, false, S.PAINT)
	elif d.get("doors", 4) == 4:         # the rear door goes round the arch
		var arc := []
		var zr: float = d.axles.y
		arc.append(Vector2(b.a_of(zr + b.arch + 0.05), y0))
		for t: float in [0.15, 0.45, 0.8]:
			arc.append(Vector2(b.a_of(zr + cos(t) * (b.arch + 0.05)), d.r + sin(t) * (b.arch + 0.05)))
		arc.append(Vector2(b.a_of(zc + 0.02), b.top(b.a_of(zc)) - 0.005))
		k.line(b, arc, 0.013, JOINT, 0.006, true, S.PAINT)
		bottom.call(zb, zr + b.arch + 0.05)
		handle.call(zc + 0.20)
	# hood and tailgate
	var hood := []
	for i in 7: hood.append(Vector2(lerpf(-0.9, 0.9, i / 6.0), 0.93))
	k.line(h, hood, 0.012, JOINT, 0.004, false, S.PAINT)
	if not d.has("box"):
		k.line(h, [Vector2(2.52, 0.98), Vector2(2.56, 0.45), Vector2(3.0, 0.40), Vector2(3.44, 0.45), Vector2(3.48, 0.98)], 0.012, JOINT, 0.004, false, S.PAINT)
		k.pebble(Vector3(0, d.cabin[5] + d.cabin[8] * 0.75 + 0.02, d.cabin[2] + 0.18), Vector3(0.05, 0.09, 0.18), BLACK, S.FIXED, 6, 3, 0.7)      # the aerial


## rims: 0 a plain cover, otherwise the number of spokes.
static func wheel(k: Kit, x: float, r: float, z: float, wide: float, rims: int, fine: bool, twice := true) -> void:
	k.hub = Vector2(r, z)
	for s: float in ([-1.0, 1.0] if twice else [1.0]):
		var t := Transform3D(Basis(Vector3(0, 1, 0), Vector3(s, 0, 0), Vector3(0, 0, -s)), Vector3(s * (x - wide / 2.0), r, z))      # its y looks outwards
		var h := wide / 2.0
		if not fine:
			k.lathe(t, [Vector2(r, -h), Vector2(r, h), Vector2(r * 0.62, h)], 8, RUBBER, S.FIXED, true, true)
			k.lathe(t, [Vector2(r * 0.62, h), Vector2(0, h)], 8, ALLOY, S.FIXED, false, false, t * Vector3(0, -3, 0))
			continue
		k.lathe(t, [Vector2(r * 0.97, -h), Vector2(r, h * 0.55), Vector2(r * 0.95, h), Vector2(r * 0.71, h * 0.94)], 18, RUBBER)
		var deep := h * 0.35
		if rims == 0:
			k.lathe(t, [Vector2(r * 0.71, h * 0.94), Vector2(r * 0.66, h * 0.8), Vector2(r * 0.45, h * 0.95), Vector2(r * 0.18, h * 0.98), Vector2(0, h * 0.9)], 14, ALLOY, S.FIXED, false, false, t * Vector3(0, -3, 0))
			for i in 6:                    # holes in the cover
				var a := i * TAU / 6.0
				var o := []
				for j in 5: o.append(t * Vector3(sin(a) * r * 0.55 + sin(j * TAU / 5.0) * r * 0.075, h * 0.93, cos(a) * r * 0.55 + cos(j * TAU / 5.0) * r * 0.075))
				k.face(o, t.basis.y, BLACK, S.FIXED, false)
			continue
		k.lathe(t, [Vector2(r * 0.71, h * 0.94), Vector2(r * 0.66, deep), Vector2(0, deep)], 18, [ALLOY.darkened(0.25), Color("30343d")], S.FIXED, false, true, t * Vector3(0, -3, 0))
		for i in rims:
			var a := i * TAU / rims
			var u := t.basis * Vector3(sin(a), 0, cos(a))
			var v := t.basis * Vector3(cos(a), 0, -sin(a))
			var o := t * Vector3(0, 0, 0)
			var n := t.basis.y
			var wr := r * (0.115 if rims < 8 else 0.055)
			k.face([o + v * wr * 0.8 + n * h * 0.86, o + u * r * 0.69 + v * wr * 1.25 + n * h * 0.94, o + u * r * 0.69 - v * wr * 1.25 + n * h * 0.94, o - v * wr * 0.8 + n * h * 0.86], n, ALLOY, S.FIXED, false)
		var cap := []
		for i in 8: cap.append(t * Vector3(sin(i * TAU / 8.0) * r * 0.17, h * 0.90, cos(i * TAU / 8.0) * r * 0.17))
		k.face(cap, t.basis.y, Color("6f7682"), S.FIXED, false)
	k.hub = Vector2.ZERO


## What only one of them has.
static func taxi_sign(k: Kit, d: Dictionary, fine: bool) -> void:
	var y: float = d.cabin[5] + d.cabin[8]
	var z: float = lerpf(d.cabin[1], d.cabin[2], 0.35)
	if fine: k.pebble(Vector3(0, y + 0.075, z), Vector3(0.46, 0.15, 0.17), Color("f6d21c"), S.SIGN, 8, 4, 0.4)
	else: k.box(Vector3(0, y + 0.075, z), Vector3(0.44, 0.14, 0.14), Color("f6d21c"), S.SIGN)
	if fine:
		for s: float in [-1.0, 1.0]:
			for i in 4: _letter(k, "TAXI"[i], Vector3((i - 1.5) * 0.095 * s, y + 0.075, z + s * 0.088), s, 0.085, EDGE)


const STROKES := {      # each letter as lines on a field 1 wide and 1 high
	"T": [[0, 1, 1, 1], [0.5, 1, 0.5, 0]], "A": [[0, 0, 0.5, 1], [0.5, 1, 1, 0], [0.2, 0.36, 0.8, 0.36]], "X": [[0, 0, 1, 1], [0, 1, 1, 0]], "I": [[0.5, 0, 0.5, 1]]}

static func _letter(k: Kit, what: String, at: Vector3, s: float, tall: float, tone: Color) -> void:
	for l: Array in STROKES[what]:
		var a := at + Vector3((float(l[0]) - 0.5) * tall * 0.7 * s, (float(l[1]) - 0.5) * tall, 0)
		var b := at + Vector3((float(l[2]) - 0.5) * tall * 0.7 * s, (float(l[3]) - 0.5) * tall, 0)
		var w := (b - a).normalized().cross(Vector3.BACK) * tall * 0.11
		k.face([a - w, a + w, b + w, b - w], Vector3(0, 0, s), tone, S.FIXED, false)


static func camper(k: Kit, d: Dictionary, fine: bool) -> void:
	var y: float = d.cabin[5] + d.cabin[8]
	k.pebble(Vector3(0, y + 0.03, -0.75), Vector3(1.34, 0.17, 2.6), Color("f3f1ea"), S.FIXED, 12 if fine else 6, 4 if fine else 2, 0.35)      # the roof that opens
	k.bar(Vector3(0.90, d.cabin[5] - 0.02, 0.55), Vector3(0.90, d.cabin[5] - 0.02, -2.0), 0.11, Color("d9dce1"))       # the awning, rolled up
