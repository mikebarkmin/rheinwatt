class_name LandmarksOuter extends RefCounted
## Sights around the city: Meerbusch, Kaiserswerth, Ratingen, Neuss, Gerresheim and Krefeld. Landmarks shows them like its own.
## Same rules as there: origin at the site's lat/lon, x east, z south, y metres above `base`, ground plans with outside right of the walk.
##
## Sources, looked at in December 2026
##   survey   Land NRW, building model LoD2 and terrain (dl-de/zero-2-0): plans, ridges, eaves
##   photo    public photos (Wikimedia Commons), only looked at: stone, windows, ornaments
##
##   stephanus        plan and nave roof from the survey, tower and spire after photos (tip estimated). Aisles lower than in the survey, as on photos.
##   nikolaus         plan and ridge from the survey, tower after photos: its height estimated from its width.
##   lank_water_tower place and height from the survey, legs and tank after photos; number of legs estimated.

const SITES := {
	stephanus = {at = [51.30176, 6.68107], base = 33.97, far = true, reach = 29.0, tall = 41.2},
	nikolaus = {at = [51.26931, 6.6198], base = 40.61, far = true, reach = 25.0, tall = 31.8},
	lank_water_tower = {at = [51.304039, 6.682191], base = 33.6, far = true, reach = 4.2, tall = 32.6},
}

const PLAN := {
	stephanus = {church = [-3.2, -21.6, -0.6, -22.2, -0.1, -27.6, 6.4, -27.0, 5.9, -21.6, 13.7, -19.9, 9.9, 17.6, 9.0, 22.6, 3.7, 23.2, 0.1, 26.1, -4.6, 25.7, -7.6, 22.1, -12.6, 20.4, -12.5, 15.4, -8.8, -22.1]},
	nikolaus = {church = [-10.4, 11.2, -21.9, 10.2, -22.0, 5.2, -23.0, 2.6, -23.0, -2.2, -19.4, -5.0, -19.3, -10.3, 17.3, -11.4, 19.6, -9.0, 20.2, -3.4, 23.4, -3.5, 23.5, 2.2, 18.3, 4.2, 20.0, 7.9, 18.0, 10.5]},
	lank_water_tower = {tower = [-2.5, 0.2, -1.8, -1.4, -0.1, -2.1, 1.5, -1.3, 2.1, 0.4, 1.4, 2.0, -0.4, 2.6, -1.9, 1.9]},
}

const SLATE := Color("4c5160")
const PANE := Color("3d4a63")
const DARK := Color("33343d")
const NONE := Color(0, 0, 0, 0)


static func plans(id: String) -> Array:
	return (PLAN[id] as Dictionary).values().map(func(a: Array) -> PackedVector2Array: return Landmarks._points(a)) if PLAN.has(id) else []


# ---------------------------------------------------------------- small helpers

static func _v(p: Vector2, y: float) -> Vector3: return Vector3(p.x, y, p.y)


## A flat piece that looks towards `out`, whichever way its corners run.
static func _face(k: Landmarks.Kit, a: Vector3, b: Vector3, c: Vector3, e: Vector3, out: Vector3, col: Color, ink := true) -> void:
	LandmarksWest._face(k, a, b, c, e, out, col, ink)


## A blind panel on a wall under a row of `n` little round arches. p = middle of its lower edge.
static func _panel(k: Landmarks.Kit, p: Vector3, out: Vector2, w: float, h: float, n: int, col: Color) -> void:
	if not k.fine: return
	var x := Vector3(out.y, 0, -out.x)
	var one := w / n
	k.sign_(p, out, w, h - one * 0.6, col, false, 0.04, false)
	for i in n: k.sign_(p + x * ((i + 0.5) * one - w / 2.0) + Vector3.UP * (h - one * 1.2), out, one * 0.84, one * 1.1, col, true, 0.045, false)


## A pair of narrow round-arched openings with a column between them, on a sill.
static func _twin(k: Landmarks.Kit, p: Vector3, out: Vector2, w: float, h: float, stone: Color, dark := DARK) -> void:
	if not k.fine: return
	var x := Vector3(out.y, 0, -out.x)
	k.sign_(p - Vector3.UP * 0.2, out, w + 0.35, 0.2, Color("55575f"), false, 0.14, false)
	for e: float in [-1.0, 1.0]: k.sign_(p + x * e * w * 0.25, out, w * 0.46, h, dark, true, 0.08, false)
	k.sign_(p, out, w * 0.1, h - w * 0.25, stone, false, 0.12, false)


## A window with a pointed arch, a frame and `n` lights. p = middle of its lower edge.
static func _gothic(k: Landmarks.Kit, p: Vector3, out: Vector2, w: float, h: float, frame: Color, n := 2, pane := PANE, proud := 0.08) -> void:
	if not k.fine: return
	var f := Vector3(out.x, 0, out.y)
	var x := Vector3(out.y, 0, -out.x)
	for layer in 2:
		var half := w / 2.0 - layer * 0.14
		var low := layer * 0.14
		var high := h - layer * 0.2
		var o := p + f * (proud + layer * 0.05)
		var pts := [o - x * half + Vector3.UP * low, o + x * half + Vector3.UP * low]
		var spring := high - half * 1.75
		for i in 5:                            # right half of the arch, then the left one
			var t := i / 4.0
			pts.append(o + x * half * (1.0 - pow(t, 1.7)) + Vector3.UP * lerpf(spring, high, pow(t, 0.8)))
		for i in range(3, -1, -1):
			var t := i / 4.0
			pts.append(o - x * half * (1.0 - pow(t, 1.7)) + Vector3.UP * lerpf(spring, high, pow(t, 0.8)))
		for i in range(1, pts.size() - 1): k.tri(pts[0], pts[i], pts[i + 1], frame if layer == 0 else pane, false)
	for i in range(1, n): k.sign_(p + x * (float(i) / n - 0.5) * w, out, 0.1, h - w * 0.55, frame, false, proud + 0.1, false)
	if h > 3.0: k.sign_(p + Vector3.UP * (h - w * 0.95), out, w - 0.1, 0.12, frame, false, proud + 0.1, false)


## Lean-to: a side aisle along d with its outer wall at `far` and its roof against the nave at `near` (metres from the line through c along q).
static func _aisle(k: Landmarks.Kit, c: Vector2, d: Vector2, q: Vector2, along: float, near_: float, far_: float, eave: float, top: float, wall: Color, roof: Color) -> void:
	var o := q * signf(far_ - near_)
	k.box(c + q * (near_ + far_) / 2.0, d, along, absf(far_ - near_) / 2.0, -1.0, eave, wall)
	for e: float in [-1.0, 1.0]:                 # the slanted ends
		var p := c + d * along * e
		var a := _v(p + q * far_, eave)
		var b := _v(p + q * near_, eave)
		var t := _v(p + q * near_, top)
		if (b - a).cross(t - a).dot(_v(d * e, 0.0)) > 0.0: k.tri(a, b, t, wall)
		else: k.tri(a, t, b, wall)
	var over := along + 0.3
	_face(k, _v(c - d * over + q * far_ + o * 0.4, eave - 0.1), _v(c + d * over + q * far_ + o * 0.4, eave - 0.1), _v(c + d * over + q * near_, top), _v(c - d * over + q * near_, top), _v(o, 1.0), roof)


## Ball, cross and cock on a spire.
static func _cock(k: Landmarks.Kit, p: Vector2, y: float, h: float, d: Vector2) -> void:
	var gold := Color("d9ae3f")
	k.turned(p, [[0.05, y], [0.26, y + 0.3, gold], [0.26, y + 0.45, gold], [0.05, y + 0.75, gold]], 8)
	k.bar(_v(p, y + 0.6), _v(p, y + h), 0.1, 0.1, DARK, false)
	if not k.fine: return
	k.bar(_v(p - d * h * 0.22, y + h * 0.62), _v(p + d * h * 0.22, y + h * 0.62), 0.1, 0.1, DARK, false)
	Landmarks._board(k, _v(p, y + h - 0.65), Vector2(-d.y, d.x), PackedVector2Array([Vector2(-0.6, 0.15), Vector2(-0.2, 0.0), Vector2(0.25, 0.1), Vector2(0.55, 0.62), Vector2(0.25, 0.5), Vector2(-0.2, 0.3), Vector2(-0.65, 0.65)]), 0.06, gold)


# ---------------------------------------------------------------- Meerbusch

## St. Stephanus in Lank: a Romanesque tower of pale stone in front of a dark brick basilica of 1844 with round windows.
static func _stephanus(k: Landmarks.Kit) -> void:
	var brick := Color("6f4c40")
	var stone := Color("cbbca0")
	var pale := Color("d6cfc0")
	var roof := Color("8fb3a8")
	var s := {wall = brick}
	var d := Vector2(-0.098, 0.9952)               # from the tower to the choir, southwards
	var e := Vector2(0.9952, 0.098)
	var at := func(a: float, o: float) -> Vector2: return d * a + e * o
	k.gable(at.call(0.2, 0.3), d, 21.3, 5.65, -1.0, 16.9, 20.2, s, roof, 3.0, 2.0, 0.5)
	var apse := PackedVector2Array([at.call(21.4, 5.6), at.call(22.8, 5.4), at.call(25.6, 2.6), at.call(25.6, -2.0), at.call(22.8, -5.0), at.call(21.4, -5.2)])
	k.prism(apse, -1.0, 16.9, s, NONE)
	k.peak(apse, 16.9, _v(at.call(19.5, 0.3), 19.6), roof)
	Landmarks._stones(k, apse, 0.4, 16.2, brick, 0.2, 4)
	Landmarks._stones(k, Landmarks._rect(at.call(-2.3, 0.38), d, 18.8, 11.3), 1.5, 8.0, brick, 0.2, 9)
	for i in 5 if k.fine else 0:
		var a := apse[i]
		var b := apse[i + 1]
		var o := Vector2((b - a).y, -(b - a).x).normalized()
		var m := (a + b) / 2.0
		k.bar(_v(a + o * 0.05, 16.5), _v(b + o * 0.05, 16.5), 0.3, 0.4, pale, false)
		if i in [1, 2, 3]:
			k.sign_(_v(m, 4.2), o, 2.5, 6.6, brick.lightened(0.09), true, 0.07, false)
			k.sign_(_v(m, 4.5), o, 1.7, 5.9, PANE, true, 0.13, false)
			k.disc(_v(m, 14.1), o, 0.8, PANE, 0.1)
	_aisle(k, at.call(-2.3, 0.0), d, e, 18.8, 5.95, 11.68, 8.8, 11.9, brick, roof)
	_aisle(k, at.call(-2.3, 0.0), d, e, 18.8, -5.35, -10.92, 8.8, 11.9, brick, roof)
	_aisle(k, at.call(19.0, 0.0), d, e, 2.6, 5.95, 11.2, 7.6, 10.2, brick, roof)
	_aisle(k, at.call(19.0, 0.0), d, e, 2.6, -5.35, -10.5, 7.6, 10.2, brick, SLATE)
	for f: float in [-1.0, 1.0] if k.fine else []:
		var o := e * f
		var wall := 11.68 if f > 0.0 else -10.92
		var high := 5.95 if f > 0.0 else -5.35
		for y: float in [8.15, 0.9]: k.box(at.call(-2.3, wall), d, 18.9, 0.12, y, y + 0.4, pale if y > 5.0 else brick.darkened(0.25), false)
		k.box(at.call(0.2, high), d, 21.3, 0.12, 16.3, 16.75, pale, false)
		for i in 6:
			var p: Vector2 = at.call(-18.0 + i * 6.3, wall)
			k.sign_(_v(p, 1.6), o, 3.0, 5.6, brick.lightened(0.09), true, 0.07, false)
			k.sign_(_v(p, 1.6), o, 2.3, 5.2, brick.darkened(0.2), true, 0.11, false)
			k.sign_(_v(p, 1.9), o, 1.8, 4.6, PANE, true, 0.15, false)
			for m: float in [-0.3, 0.3]: k.sign_(_v(p + d * m, 1.9), o, 0.09, 4.1, pale.darkened(0.2), false, 0.18, false)
		for i in 8:
			var p := _v(at.call(-17.0 + i * 4.9, high), 14.1)
			k.disc(p, o, 1.05, brick.lightened(0.09), 0.07)
			k.disc(p, o, 0.8, PANE, 0.12)
			for j in 6: k.disc(p + (_v(d, 0) * cos(j * PI / 3) + Vector3.UP * sin(j * PI / 3)) * 0.48, o, 0.2, Color("8297b4"), 0.15)
		# the end of the aisle beside the tower: a door under a half-round window
		var end: Vector2 = at.call(-21.1, (wall + high) / 2.0)
		k.sign_(_v(end, 0.0), -d, 3.4, 6.6, brick.lightened(0.09), true, 0.07, false)
		k.sign_(_v(end, 0.0), -d, 2.8, 6.3, brick.darkened(0.14), true, 0.1, false)
		k.sign_(_v(end, 4.7), -d, 2.3, 1.3, PANE, true, 0.15, false)
		k.sign_(_v(end, 4.4), -d, 2.6, 0.25, pale, false, 0.16, false)
		k.sign_(_v(end, 0.0), -d, 1.9, 3.3, pale, false, 0.14, false)
		k.sign_(_v(end, 0.0), -d, 1.5, 3.1, Color("3f5a4e"), false, 0.2, false)
	# the tower
	var t: Vector2 = at.call(-24.2, 0.48)
	k.prism(Landmarks._rect(t, d, 3.45, 3.45), -1.0, 5.1, {wall = stone}, NONE)
	k.prism(Landmarks._rect(t, d, 3.35, 3.35), 5.1, 13.4, {wall = stone}, NONE)
	k.prism(Landmarks._rect(t, d, 3.28, 3.28), 13.4, 22.0, {wall = stone}, NONE)
	if k.fine:
		var line := Color("8d8a86")
		for b: Array in [[5.1, 3.5], [9.5, 3.42], [13.4, 3.4], [17.9, 3.36]]: k.box(t, d, b[1], b[1], b[0] - 0.08, b[0] + 0.12, line, false)
		k.box(t, d, 3.5, 3.5, 21.4, 21.7, pale, false)
		k.box(t, d, 3.62, 3.62, 21.7, 22.0, pale, false)
		var deep := stone.darkened(0.09)
		for i in 4:
			var o := d.rotated(i * PI / 2)
			var x := Vector2(o.y, -o.x)
			var put := func(g: float, y: float, r: float) -> Vector3: return _v(t + o * r + x * g, y)
			for g: float in [-2.05, 0.0, 2.05]:
				k.sign_(put.call(g, 5.3, 3.35), o, 1.7, 3.9, deep, true, 0.04, false)
				_panel(k, put.call(g, 9.75, 3.35), o, 1.75, 3.3, 2, deep)
			for g: float in [-1.5, 1.5]:
				_panel(k, put.call(g, 13.6, 3.28), o, 2.5, 3.9, 4, deep)
				_panel(k, put.call(g, 18.1, 3.28), o, 2.5, 3.2, 4, deep)
				_twin(k, put.call(g * 0.95, 14.3, 3.28), o, 1.35, 2.3, stone)
				_twin(k, put.call(g * 0.95, 18.5, 3.28), o, 1.45, 2.3, stone)
			for y: float in [7.0, 10.9]: k.sign_(put.call(0.0, y, 3.35), o, 0.45, 1.3, DARK, true, 0.09, false)
			if i != 0:                           # black clocks with gold hands
				var c: Vector3 = put.call(0.0, 17.5, 3.34)
				k.disc(c, o, 1.0, Color("22242c"), 0.16)
				for j in 12: k.disc(c + (_v(x, 0) * cos(j * PI / 6) + Vector3.UP * sin(j * PI / 6)) * 0.8, o, 0.09, Color("e2b94a"), 0.2)
				var m := c + _v(o, 0) * 0.24
				k.bar(m, m + Vector3.UP * 0.7, 0.09, 0.05, Color("e2b94a"), false)
				k.bar(m, m + _v(x, 0) * 0.5, 0.12, 0.05, Color("e2b94a"), false)
		k.sign_(_v(t - d * 3.45, 0.0), -d, 1.5, 2.7, Color("4c372e"), false, 0.1)
	k.flat_down(Landmarks._rect(t, d, 3.95, 3.95), 22.0, SLATE)
	k.skin(Landmarks._rect(t, d, 3.95, 3.95), 22.0, Landmarks._rect(t, d, 2.55, 2.55), 23.9, SLATE)
	k.turned(t, [[2.85, 23.2], [2.3, 26.5, SLATE], [1.25, 32.5, SLATE], [0.12, 38.2, SLATE]], 8, Callable(), d.angle() + PI / 8)
	for i in 4 if k.fine else 0:                 # red dormers
		var o := d.rotated(i * PI / 2)
		var x := Vector2(o.y, -o.x)
		var p := t + o * 2.15
		k.box(p - o * 0.3, x, 0.42, 0.5, 26.0, 27.2, Color("a5444a"), false)
		k.tri(_v(p + o * 0.25 - x * 0.6, 27.1), _v(p + o * 0.25 + x * 0.6, 27.1), _v(p + o * 0.25, 28.4), Color("a5444a"), false)
		for f: float in [-1.0, 1.0]: _face(k, _v(p + o * 0.3 + x * f * 0.7, 27.0), _v(p + o * 0.3, 28.5), _v(p - o * 0.9, 28.5), _v(p - o * 0.6 + x * f * 0.7, 27.0), _v(x * f, 0.8), SLATE, false)
	_cock(k, t, 38.1, 3.1, e)


## St. Nikolaus in Osterath: a white Romanesque tower in the east, behind it a brick church of 1856 with pointed windows and buttresses.
static func _nikolaus(k: Landmarks.Kit) -> void:
	var brick := Color("92614e")
	var white := Color("f2ecda")
	var stone := Color("cdbb98")
	var s := {wall = brick}
	var d := Vector2(0.99964, -0.0269)             # eastwards, to the tower
	var q := Vector2(0.0269, 0.99964)
	var at := func(a: float, o: float) -> Vector2: return d * a + q * o
	var roof := SLATE
	k.gable(at.call(1.6, 0.1), d, 17.6, 5.0, -1.0, 13.2, 17.7, s, roof, 0.0, 0.0, 0.3)
	var choir := PackedVector2Array([at.call(-16.0, 5.1), at.call(-18.7, 5.1), at.call(-21.6, 2.2), at.call(-21.6, -1.9), at.call(-18.7, -4.9), at.call(-16.0, -4.9)])
	k.prism(choir, -1.0, 13.2, s, NONE)
	k.peak(choir, 13.2, _v(at.call(-16.2, 0.1), 17.7), roof)
	Landmarks._stones(k, choir, 0.4, 12.6, brick, 0.22, 4)
	Landmarks._stones(k, Landmarks._rect(at.call(4.0, 0.0), d, 14.1, 9.5), 1.6, 6.6, brick, 0.2, 9)
	for f: float in [-1.0, 1.0]:
		var o := q * f
		_aisle(k, at.call(4.0, 0.0), d, q, 14.1, 4.9 * f + 0.1, 9.55 * f, 7.0, 10.5, brick, roof)
		for i in 6:                              # buttresses with sloping heads
			var p: Vector2 = at.call(-5.8 + i * 4.52, 10.1 * f)
			k.box(p, q, 0.65, 0.5, -1.0, 5.4, brick)
			_face(k, _v(p + o * 0.7 - d * 0.5, 5.3), _v(p + o * 0.7 + d * 0.5, 5.3), _v(p - o * 0.6 + d * 0.5, 6.7), _v(p - o * 0.6 - d * 0.5, 6.7), _v(o, 1.0), stone)
		for i in 6 if k.fine else 0: _gothic(k, _v(at.call(-8.1 + i * 4.52, 9.55 * f), 2.0), o, 1.7, 4.2, stone)
		if k.fine:
			k.box(at.call(4.0, 9.55 * f), d, 14.1, 0.1, 1.2, 1.45, stone, false)
			for i in 5 if f < 0.0 else 0:        # little dormers in the roof on the north side
				var p: Vector2 = at.call(-4.0 + i * 4.52, 7.7 * f)
				k.box(p, q, 0.6, 0.4, 7.6, 9.3, white, false)
				k.sign_(_v(p + o * 0.6, 8.3), o, 0.6, 0.8, PANE, false, 0.04, false)
			for i in 3: k.box(at.call(-6.0 + i * 8.5, 2.6 * f), q, 0.5, 0.35, 14.5, 16.1, SLATE.darkened(0.15), false)
		# the front beside the tower: a pointed portal under a steep little gable, a turret at the corner
		var p: Vector2 = at.call(18.2, 7.3 * f)
		var g := PackedVector2Array([Vector2(-1.8, 0.0), Vector2(1.8, 0.0), Vector2(1.8, 3.2), Vector2(0.0, 6.4), Vector2(-1.8, 3.2)])
		Landmarks._board(k, _v(p + d * 0.35, -0.2), d, g, 0.6, brick.lightened(0.05))
		if k.fine:
			for m: float in [-1.0, 1.0]: k.bar(_v(p + d * 0.2 + q * m * 1.95, 2.95), _v(p + d * 0.2, 6.35), 0.75, 0.22, stone, false)
			_gothic(k, _v(p + d * 0.35, -0.2), d, 1.9, 3.9, stone, 2, Color("7c95b4"))
			k.sign_(_v(p + d * 0.35, -0.2), d, 1.55, 2.3, Color("3a2f33") if f > 0.0 else Color("6d3a2f"), false, 0.24, false)
			k.sign_(_v(p + d * 0.35, 4.4), d, 0.9, 0.45, stone, false, 0.08, false)
		var c: Vector2 = at.call(17.6, 9.0 * f)
		k.box(c, d, 0.75, 0.75, 6.0, 9.2, brick)
		k.gable(c, d, 0.75, 0.75, 9.2, 9.3, 10.1, {wall = stone.darkened(0.15)}, stone.darkened(0.2), 0.0, 0.0, 0.15)
		k.sign_(_v(c + d * 0.75, 7.6), d, 0.6, 1.3, DARK, true, 0.06, false)
	# the shoulders of the nave behind the tower
	k.box(at.call(18.9, 0.1), q, 5.4, 0.7, -1.0, 13.4, brick)
	for f: float in [-1.0, 1.0]: _face(k, _v(at.call(19.7, 5.6 * f), 13.3), _v(at.call(18.1, 5.6 * f), 13.3), _v(at.call(18.1, 2.5 * f), 15.6), _v(at.call(19.7, 2.5 * f), 15.6), _v(q * f, 1.0), stone.darkened(0.2))
	# tall windows and buttresses of the choir
	for i in choir.size() - 1:
		var a := choir[i]
		var b := choir[i + 1]
		var o := Vector2((b - a).y, -(b - a).x).normalized()
		if i > 0 and i < 4: _gothic(k, _v((a + b) / 2.0, 3.6), o, 1.7, 8.0, stone)
		if i > 0:
			var m := (a - (at.call(-16.2, 0.1) as Vector2)).normalized()
			k.box(a + m * 0.5, m, 0.75, 0.45, -1.0, 9.4, brick)
			_face(k, _v(a + m * 1.3 + m.orthogonal() * 0.45, 9.3), _v(a + m * 1.3 - m.orthogonal() * 0.45, 9.3), _v(a - m.orthogonal() * 0.45, 11.2), _v(a + m.orthogonal() * 0.45, 11.2), _v(m, 1.0), stone)
	# low rooms on both sides of the choir and the chimney
	for r: Array in [[-14.8, 7.6, 5.0, 2.7, 3.4, 5.2], [-14.7, -7.7, 4.6, 2.7, 4.2, 6.6]]:
		var c: Vector2 = at.call(r[0], r[1])
		k.prism(Landmarks._rect(c, d, r[2], r[3]), -1.0, r[4], s, NONE)
		k.gable(c, d, r[2], r[3], r[4] - 0.1, r[4], r[5], s, roof, 2.6, 2.6, 0.3)
		var o := q * signf(r[1])
		for i in 4 if k.fine else 0: _gothic(k, _v(c + d * (-3.3 + i * 2.2) + o * float(r[3]), 1.0), o, 0.8, 1.7, stone, 1)
	k.box(at.call(-12.6, 5.6), d, 0.55, 0.55, 4.0, 16.4, brick.darkened(0.12))
	# the white tower
	var t: Vector2 = at.call(20.6, -0.1)
	k.prism(Landmarks._rect(t, d, 3.0, 3.0), -1.0, 4.9, {wall = white}, NONE)
	k.prism(Landmarks._rect(t, d, 2.92, 2.92), 4.9, 21.5, {wall = white}, NONE)
	if k.fine:
		var line := Color("76808f")
		k.box(t, d, 3.1, 3.1, 4.8, 5.0, line, false)
		k.box(t, d, 3.02, 3.02, 10.7, 10.9, line, false)
		k.box(t, d, 3.02, 3.02, 21.0, 21.2, white, false)
		k.box(t, d, 3.15, 3.15, 21.2, 21.5, white, false)
		var deep := white.darkened(0.07)
		for i in 4:
			var o := d.rotated(i * PI / 2)
			var x := Vector2(o.y, -o.x)
			for g: float in [-1.3, 1.3]:
				var p := t + o * 2.92 + x * g
				_panel(k, _v(p, 5.2), o, 2.0, 5.0, 4, deep)
				_panel(k, _v(p, 11.1), o, 2.0, 6.2, 4, deep)
				_panel(k, _v(p, 17.6), o, 2.0, 3.2, 4, deep)
				_twin(k, _v(p, 18.0), o, 1.3, 2.1, white)
		var w := t + d * 3.0
		k.sign_(_v(w, 0.0), d, 2.6, 4.1, Color("55524f"), true, 0.06, false)
		k.sign_(_v(w, 0.0), d, 2.3, 3.9, Color("3b3a3d"), true, 0.1, false)
		k.sign_(_v(w, 0.0), d, 0.08, 3.6, Color("55524f"), false, 0.13, false)
		# the iron sundial: a slanting rod, a curved ladder of hours and a few numerals
		var f := t + d * 3.0
		var r := -q                                  # to the right, seen from the square
		var on := func(g: float, y: float) -> Vector3: return _v(f + r * g + d * 0.08, y)
		k.bar(on.call(-0.3, 16.2), on.call(1.2, 14.6), 0.05, 0.06, DARK, false)
		k.bar(on.call(-0.3, 16.0), on.call(1.2, 14.4), 0.05, 0.06, DARK, false)
		var last := Vector2(1.45, 16.4)
		for i in 9:
			var u := i / 8.0
			var n := Vector2(1.45 - u * u * 0.75, 16.4 - u * 2.4)
			if i > 0: k.bar(on.call(last.x, last.y), on.call(n.x, n.y), 0.05, 0.06, DARK, false)
			k.bar(on.call(n.x - 0.2, n.y + u * 0.15), on.call(n.x + 0.2, n.y - u * 0.15), 0.05, 0.05, DARK, false)
			last = n
		for m: Array in [[1.85, 15.5], [1.7, 14.8], [1.45, 14.1], [1.0, 13.4]]: k.sign_(on.call(m[0], m[1]), d, 0.16, 0.36, DARK, false, 0.03, false)
	k.flat_down(Landmarks._rect(t, d, 3.35, 3.35), 21.5, roof)
	var r0 := Landmarks._rect(t, d, 3.35, 3.35)
	var steps := [[3.35, 21.5], [2.35, 22.5], [1.5, 24.4], [0.75, 26.6], [0.12, 28.6]]
	for i in range(1, steps.size()):
		var r1 := Landmarks._rect(t, d, steps[i][0], steps[i][0])
		k.skin(r0, steps[i - 1][1], r1, steps[i][1], roof)
		r0 = r1
	_cock(k, t, 28.4, 3.3, q)
	k.cross_(_v(at.call(-16.2, 0.1), 17.6), 1.8, q)


## The water tower of the old celluloid works in Lank: a round-bottomed tank on eight slender legs of steel.
static func _lank_water_tower(k: Landmarks.Kit) -> void:
	var steel := Color("a9aaa4")
	var tank := Color("c3c3bb")
	var c := Vector2(-0.2, 0.3)
	var foot := 3.7
	var head := 2.15
	var top := 23.6
	var ring := func(i: int, y: float) -> Vector3:
		return _v(c + Vector2.from_angle(i * PI / 4 + 0.2) * lerpf(foot, head, pow(clampf(y / top, 0.0, 1.0), 0.85)), y)
	var levels := [-0.6, 4.4, 9.0, 13.2, 17.0, 20.5, 23.6] if k.fine else [-0.6, 13.2, 23.6]
	for i in 8:
		for j in range(1, levels.size()):
			var y0: float = levels[j - 1]
			var y1: float = levels[j]
			k.bar(ring.call(i, y0), ring.call(i, y1), 0.26, 0.26, steel, not k.fine)
			k.bar(ring.call(i, y1), ring.call(i + 1, y1), 0.14, 0.16, steel, false)
			k.bar(ring.call(i, y0), ring.call(i + 1, y1), 0.1, 0.1, steel.darkened(0.08), false)
			k.bar(ring.call(i + 1, y0), ring.call(i, y1), 0.1, 0.1, steel.darkened(0.08), false)
		if k.fine: k.box(c + Vector2.from_angle(i * PI / 4 + 0.2) * foot, Vector2.RIGHT, 0.4, 0.4, -0.8, 0.25, Color("9c988c"), false)
	k.turned(c, [[0.5, 22.4], [0.9, 22.5, tank.darkened(0.2)], [1.9, 23.0, tank.darkened(0.15)], [2.6, 23.8, tank.darkened(0.1)], [3.05, 24.9, tank.darkened(0.05)], [3.2, 26.2, tank], [3.2, 28.6, tank]], 24)
	k.turned(c, [[3.2, 28.4], [3.75, 28.5, steel], [3.75, 28.7, steel], [3.1, 28.72, steel], [3.1, 29.3, tank], [0.6, 30.3, tank.lightened(0.1)], [0.5, 30.9, steel], [0.15, 31.5, steel], [0.2, 31.8, Color("c4a95e")], [0.05, 32.6, Color("c4a95e")]], 24)
	if not k.fine: return
	for y: float in [26.2, 27.4]: k.turned(c, [[3.15, y - 0.07], [3.28, y - 0.06, steel], [3.28, y + 0.07, steel], [3.15, y + 0.08, steel]], 24)
	for i in 24:                                 # railing round the tank
		var a := Vector2.from_angle(i * TAU / 24) * 3.7
		var b := Vector2.from_angle((i + 1) * TAU / 24) * 3.7
		k.bar(_v(c + a, 28.6), _v(c + a, 29.75), 0.06, 0.06, steel, false)
		for y: float in [29.2, 29.75]: k.bar(_v(c + a, y), _v(c + b, y), 0.06, 0.06, steel, false)
	# the pipe in the middle and the ladder
	k.turned(c, [[0.28, -0.5], [0.28, 22.7, steel.darkened(0.15)]], 10)
	var g := Vector2.from_angle(0.2 + PI / 8)
	var x := Vector2(-g.y, g.x)
	for m: float in [-0.25, 0.25]: k.bar(_v(c + g * 0.8 + x * m, 0.0), _v(c + g * 0.8 + x * m, 22.8), 0.05, 0.05, steel, false)
	for i in 36: k.bar(_v(c + g * 0.8 - x * 0.25, 0.4 + i * 0.62), _v(c + g * 0.8 + x * 0.25, 0.4 + i * 0.62), 0.04, 0.04, steel, false)
