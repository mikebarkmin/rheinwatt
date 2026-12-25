extends RefCounted
## Builds the meshes of cars, trams, buses and ships for tools/make_vehicles.gd: smooth skins, and thin patches laid on them for windows, lamps
## and joints. Fronts look towards +z, x is to the left of the driver, y = 0 at the road, the rails or the water line.
## What a corner carries: COLOR its tone, UV.x what it is made of (see Stuff in scripts/vehicles.gd), UV.y how many millimetres a patch lies above the skin, UV2 the hub of a wheel that turns
## (height, z), CUSTOM0 a normal without gaps at hard edges for the ink line.

const P := Vehicles.Stuff.PAINT
const F := Vehicles.Stuff.FIXED

var _verts := PackedVector3Array()
var _norms := PackedVector3Array()
var _tones := PackedColorArray()
var _codes := PackedVector2Array()
var _hubs := PackedVector2Array()
var _solid := PackedByteArray()        # 1: takes part in the ink line
var _idx := PackedInt32Array()
var above := 4.0                       # mm that a face which is not solid lies above the rest
var middle := 0.0                      # see vehicle_ships.gd
var coat := Color.TRANSPARENT          # paint for a car that is only cargo
var signs := []                        # where the game writes something: [place, wide, high]
var lift := 0.0                        # added to the height of all patches: coarse shapes need more
var hub := Vector2.ZERO                # of what is built now, zero: does not turn
var move := Transform3D()              # applied to all that is built now


## rows[j][i]; `inside`: a point behind the surface. One smooth skin; round: the last column joins the first. tone and code: one for all, or a callable (i, j) of the quad.
func grid(rows: Array, inside: Variant, tone: Variant, code: Variant = F, round := false, solid := true, off := 0.004) -> void:
	var m := rows.size()
	var n: int = (rows[0] as PackedVector3Array).size()
	var spot := {}                      # corners at the same place share a normal
	var of := PackedInt32Array()
	var sums := PackedVector3Array()
	for j in m:
		for i in n:
			var p: Vector3 = move * (rows[j][i] as Vector3)
			var key := Vector3i((p * 2000.0).round())
			if not spot.has(key):
				spot[key] = sums.size()
				sums.append(Vector3.ZERO)
			of.append(spot[key])
	var tris := []
	var out := 0.0
	var mid: Vector3 = move * (inside as Vector3) if inside is Vector3 else Vector3.ZERO
	for j in m - 1:
		for i in (n if round else n - 1):
			var a := j * n + i
			var b := j * n + (i + 1) % n
			var c := a + n
			var d := b + n
			var pa: Vector3 = move * (rows[j][i] as Vector3)
			var pb: Vector3 = move * (rows[j][(i + 1) % n] as Vector3)
			var pc: Vector3 = move * (rows[j + 1][i] as Vector3)
			var pd: Vector3 = move * (rows[j + 1][(i + 1) % n] as Vector3)
			var cut := [[a, b, d], [a, d, c]] if pa.distance_squared_to(pd) <= pb.distance_squared_to(pc) else [[a, b, c], [b, d, c]]
			for t: Array in cut:
				var q := []
				for k: int in t: q.append(move * (rows[k / n][k % n] as Vector3))
				var nrm := ((q[1] - q[0]) as Vector3).cross(q[2] - q[0])
				if nrm.length_squared() < 1e-13: continue
				for k: int in t: sums[of[k]] += nrm
				var from: Vector3 = (inside.call((q[0] + q[1] + q[2]) / 3.0) if inside is Callable else mid)
				out += nrm.dot((q[0] + q[1] + q[2]) / 3.0 - from)
				tris.append([t, i, j])
	var sign := 1.0 if out >= 0.0 else -1.0
	var made := {}
	for x: Array in tris:
		var c: Color = tone.call(x[1], x[2]) if tone is Callable else tone
		var what: int = code.call(x[1], x[2]) if code is Callable else code
		if c.a == 0.0: continue           # a hole
		var t: Array = x[0]
		for k: int in (t if sign < 0.0 else [t[0], t[2], t[1]]):      # Godot's front faces are clockwise
			var key := [k, c, what]
			if not made.has(key):
				made[key] = _verts.size()
				_verts.append(move * (rows[k / n][k % n] as Vector3))
				_norms.append((sums[of[k]] * sign).normalized())
				_tones.append(c * coat if what == 0 and coat.a > 0.0 else c)
				_codes.append(Vector2(F if what == 0 and coat.a > 0.0 else what, 0.0 if solid else off * 1000.0))
				_hubs.append(hub)
				_solid.append(1 if solid else 0)
			_idx.append(made[key])


## Flat polygon seen from `out`.
func face(p: Array, out: Vector3, tone: Color, code := F, solid := true) -> void:
	var o := _verts.size()
	var nrm := ((p[1] - p[0]) as Vector3).cross(p[2] - p[0])
	if nrm.dot(out) < 0.0: nrm = -nrm
	nrm = (move.basis * nrm).normalized()
	for v: Vector3 in p:
		_verts.append(move * v)
		_norms.append(nrm)
		_tones.append(tone)
		_codes.append(Vector2(code, 0.0 if solid else above))
		_hubs.append(hub)
		_solid.append(1 if solid else 0)
	for i in range(1, p.size() - 1):
		var n2 := (_verts[o + i] - _verts[o]).cross(_verts[o + i + 1] - _verts[o])
		_idx.append_array([o, o + i, o + i + 1] if n2.dot(nrm) < 0.0 else [o, o + i + 1, o + i])


func box(at: Vector3, size: Vector3, tone: Color, code := F, turn := Basis(), solid := true) -> void:
	for axis in 3:
		for s: float in [-0.5, 0.5]:
			var n := Vector3.ZERO
			n[axis] = s
			var u := Vector3.ZERO
			u[(axis + 1) % 3] = 0.5
			var v := Vector3.ZERO
			v[(axis + 2) % 3] = 0.5
			face([at + turn * ((n - u - v) * size), at + turn * ((n + u - v) * size), at + turn * ((n + u + v) * size), at + turn * ((n - u + v) * size)], turn * n, tone, code, solid)


## A box with round edges: a squeezed ball.
func pebble(at: Vector3, size: Vector3, tone: Color, code := F, around := 10, up := 5, square := 0.55, turn := Basis()) -> void:
	var rows := []
	for j in up + 1:
		var a := lerpf(-PI / 2.0, PI / 2.0, float(j) / up)
		var r := signf(cos(a)) * pow(absf(cos(a)), square)
		var row := PackedVector3Array()
		for i in around:
			var b := (i + 0.5) * TAU / around
			row.append(at + turn * (Vector3(signf(cos(b)) * pow(absf(cos(b)), square) * r, signf(sin(a)) * pow(absf(sin(a)), square), signf(sin(b)) * pow(absf(sin(b)), square) * r) * size / 2.0))
		rows.append(row)
	grid(rows, at, tone, code, true)


func bar(a: Vector3, b: Vector3, wide: float, tone: Color, code := F, tall := -1.0, solid := true) -> void:
	var y := (b - a).normalized()
	var x := (Vector3.RIGHT if absf(y.x) < 0.9 else Vector3.BACK)
	var z := x.cross(y).normalized()
	box((a + b) / 2.0, Vector3(wide, (b - a).length(), wide if tall < 0.0 else tall), tone, code, Basis(y.cross(z), y, z), solid)


## Turned shape: profile of (radius, along) round the axis of t (its y).
func lathe(t: Transform3D, line: Array, sides: int, tone: Variant, code := F, solid := true, crisp := false, behind: Variant = null) -> void:
	var rows := []
	for p: Vector2 in line:
		var row := PackedVector3Array()
		for i in sides:
			var a := i * TAU / sides
			row.append(t * Vector3(sin(a) * p.x, p.y, cos(a) * p.x))
		rows.append(row)
	var low := INF
	var top := -INF
	for p: Vector2 in line:
		low = minf(low, p.y)
		top = maxf(top, p.y)
	var axis: Variant = behind if behind != null else func(p: Vector3) -> Vector3:
		var q := t.affine_inverse() * (move.affine_inverse() * p)
		return move * (t * Vector3(0, clampf(q.y, low + (top - low) * 0.3, top - (top - low) * 0.3), 0))
	if crisp:
		for j in rows.size() - 1:
			grid([rows[j], rows[j + 1]], axis, (tone as Array)[mini(j, tone.size() - 1)] if tone is Array else tone, code, true, solid)
	else:
		grid(rows, axis, tone, code, true, solid)


func mesh(ink := true) -> ArrayMesh:
	var sums := {}
	for t in range(0, _idx.size(), 3):
		if not _solid[_idx[t]]: continue
		var n := (_verts[_idx[t + 2]] - _verts[_idx[t]]).cross(_verts[_idx[t + 1]] - _verts[_idx[t]]).normalized()
		for k in 3:
			var key := Vector3i((_verts[_idx[t + k]] * 1000.0).round())
			var old: Array = sums.get(key, [])
			if not old.any(func(o: Vector3) -> bool: return o.dot(n) > 0.985): old.append(n)
			sums[key] = old
	var weld := PackedFloat32Array()
	for i in _verts.size():
		var n := _norms[i]
		if _solid[i]:
			var s := Vector3.ZERO
			for x: Vector3 in sums.get(Vector3i((_verts[i] * 1000.0).round()), []): s += x
			if s.length() > 0.2: n = s.normalized()
		weld.append_array([n.x, n.y, n.z])
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = _verts
	a[Mesh.ARRAY_NORMAL] = _norms
	a[Mesh.ARRAY_COLOR] = _tones
	a[Mesh.ARRAY_TEX_UV] = _codes
	a[Mesh.ARRAY_TEX_UV2] = _hubs
	if ink: a[Mesh.ARRAY_CUSTOM0] = weld
	a[Mesh.ARRAY_INDEX] = _idx
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a, [], {}, Mesh.ARRAY_CUSTOM_RGB_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT if ink else 0)
	if not signs.is_empty(): m.set_meta("signs", signs)
	var lamp := Vector3.ZERO
	var many := 0
	for i in _verts.size():
		if int(_codes[i].x) == Vehicles.Stuff.HEAD and _verts[i].x > 0.3:
			lamp += _verts[i]
			many += 1
	if many > 0: m.set_meta("lamp", lamp / many)      # the left one, for its halo
	return m


# --- patches on a shell

## A shell answers `spot(a, y) -> Vector3`: a = 0 front middle, 1 where its left side begins, 2 where that ends, 3 rear middle; below 0 and beyond 3 the other side.
static func on(shell: Object, a: float, y: float, off: float) -> Vector3:
	var p: Vector3 = shell.spot(a, y)
	if off == 0.0: return p
	var da: Vector3 = shell.spot(a + 0.004, y) - shell.spot(a - 0.004, y)
	var dy: Vector3 = shell.spot(a, y + 0.004) - shell.spot(a, y - 0.004)
	var n := da.cross(dy).normalized()
	if n.dot(p - Vector3(0, p.y - 0.15, p.z * (0.8 if absf(p.x) < 0.95 else 0.97))) < 0.0: n = -n
	return p + n * off


## A patch between four corners (a, y): lower first, lower last, upper last, upper first. round: how much of its length and height the corners take.
func patch(shell: Object, q: Array, tone: Color, code := F, round := Vector2.ZERO, cols := 1, tall := 1, off := 0.004, twice := true) -> void:
	if cols > 1: cols = maxi(cols, ceili(absf((q[1] as Vector2).x - (q[0] as Vector2).x) / 0.16))      # no chord dips below the skin
	var s := [0.0]
	if round.x > 0.0:
		s = [0.0, round.x * 0.13, round.x * 0.5, round.x]
	for i in range(1, cols): s.append(lerpf(round.x, 1.0 - round.x, float(i) / cols))
	if round.x > 0.0: s.append_array([1.0 - round.x, 1.0 - round.x * 0.5, 1.0 - round.x * 0.13])
	s.append(1.0)
	off += lift
	for side in (2 if twice else 1):
		var rows := []
		for j in tall + 1:
			var row := PackedVector3Array()
			for x: float in s:
				var e := minf(x, 1.0 - x)
				var pull := 0.0 if round.x <= 0.0 or e >= round.x else round.y * (1.0 - sqrt(maxf(0.0, 1.0 - pow(1.0 - e / round.x, 2.0))))
				var t := lerpf(pull, 1.0 - pull, float(j) / tall)
				var c: Vector2 = (q[0] as Vector2).lerp(q[1], x).lerp((q[3] as Vector2).lerp(q[2], x), t)
				var p := on(shell, c.x, c.y, off)
				row.append(p if side == 0 else p * Vector3(-1, 1, 1))
			rows.append(row)
		var deep := on(shell, ((q[0] as Vector2).x + (q[2] as Vector2).x) / 2.0, ((q[0] as Vector2).y + (q[2] as Vector2).y) / 2.0, -0.4)
		grid(rows, deep if side == 0 else deep * Vector3(-1, 1, 1), tone, code, false, false, off)


## A line of the width `wide` along points (a, y).
func line(shell: Object, corners: Array, wide: float, tone: Color, off := 0.003, twice := true, code := F) -> void:
	var points := [corners[0]]
	for i in range(1, corners.size()):
		var n := maxi(1, ceili(maxf(absf(corners[i].x - corners[i - 1].x) / 0.16, absf(corners[i].y - corners[i - 1].y) / 0.09)))
		for j in n: points.append((corners[i - 1] as Vector2).lerp(corners[i], (j + 1.0) / n))
	for side in (2 if twice else 1):
		var low := PackedVector3Array()
		var top := PackedVector3Array()
		for i in points.size():
			var p := on(shell, points[i].x, points[i].y, off)
			var b := on(shell, points[mini(i + 1, points.size() - 1)].x, points[mini(i + 1, points.size() - 1)].y, off)
			var a := on(shell, points[maxi(i - 1, 0)].x, points[maxi(i - 1, 0)].y, off)
			var out := (on(shell, points[i].x, points[i].y, 0.05) - p).normalized()
			var w := (b - a).normalized().cross(out) * wide / 2.0
			var flip := Vector3(-1, 1, 1) if side else Vector3.ONE
			low.append((p - w) * flip)
			top.append((p + w) * flip)
		var deep := on(shell, points[0].x, points[0].y, -0.4)
		grid([low, top], deep * (Vector3(-1, 1, 1) if side else Vector3.ONE), tone, code, false, false, off)


## Room for words between two corners (a, y) of a shell, which look outwards there.
func words(shell: Object, low: Vector2, top: Vector2, off := 0.05) -> void:
	var a := (low.x + top.x) / 2.0
	var y := (low.y + top.y) / 2.0
	var p := on(shell, a, y, off)
	var n := (on(shell, a, y, 0.1) - on(shell, a, y, 0.0)).normalized()
	var x := Vector3.UP.cross(n).normalized()
	signs.append([Transform3D(Basis(x, n.cross(x), n), p), on(shell, low.x, y, 0.0).distance_to(on(shell, top.x, y, 0.0)), top.y - low.y])


## Points of a curve through (x, y) pairs, linear outside.
static func along(curve: Array, x: float) -> float:
	if x <= (curve[0] as Vector2).x: return (curve[0] as Vector2).y
	for i in range(1, curve.size()):
		var b: Vector2 = curve[i]
		if x <= b.x:
			var a: Vector2 = curve[i - 1]
			var t := (x - a.x) / maxf(b.x - a.x, 1e-6)
			var sa := _slope(curve, i - 1)
			var sb := _slope(curve, i)
			var h := b.x - a.x
			return (2 * t * t * t - 3 * t * t + 1) * a.y + (t * t * t - 2 * t * t + t) * h * sa + (3 * t * t - 2 * t * t * t) * b.y + (t * t * t - t * t) * h * sb
	return (curve[-1] as Vector2).y


## Gentle: never overshoots.
static func _slope(c: Array, i: int) -> float:
	if i == 0 or i == c.size() - 1: return ((c[mini(i + 1, c.size() - 1)] as Vector2).y - (c[maxi(i - 1, 0)] as Vector2).y) / ((c[mini(i + 1, c.size() - 1)] as Vector2).x - (c[maxi(i - 1, 0)] as Vector2).x)
	var l := ((c[i] as Vector2).y - (c[i - 1] as Vector2).y) / ((c[i] as Vector2).x - (c[i - 1] as Vector2).x)
	var r := ((c[i + 1] as Vector2).y - (c[i] as Vector2).y) / ((c[i + 1] as Vector2).x - (c[i] as Vector2).x)
	return 0.0 if l * r <= 0.0 else 2.0 * l * r / (l + r)
