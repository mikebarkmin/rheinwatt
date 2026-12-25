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
##   suitbertus       plan and ridges from the survey, looks and height of the aisles after photos. North side of the choir plainer than it is.
##   zollhaus         plan and height from the survey, front measured on a photo; the back is plain.
##   peter_paul       plan, eaves and ridge from the survey, roofs after the aerial photo, towers and front after photos. Spire height estimated.
##   haus_zum_haus    plans, eaves and ridges from the survey, stone, helmets, shutters and timber after photos. The ends towards the yard are plain.
##   trinsenturm      plan and heights from the survey, looks after photos; the timbered side estimated.
##   obertor          plans, eaves and ridge from the survey, stone, niches and roofs after photos; the back of the museum estimated.
##   uerdingen_peter  plans, eaves and ridges from the survey, looks after photos; windows of the nave estimated.
##   lank_water_tower place and height from the survey, legs and tank after photos; number of legs estimated.

const SITES := {
	stephanus = {at = [51.30176, 6.68107], base = 33.97, far = true, reach = 29.0, tall = 41.2},
	nikolaus = {at = [51.26931, 6.6198], base = 40.61, far = true, reach = 25.0, tall = 31.8},
	peter_paul = {at = [51.2976, 6.85017], base = 61.52, far = true, reach = 36.0, tall = 53.0},
	haus_zum_haus = {at = [51.30379, 6.8465], base = 46.6, far = false, reach = 32.0, tall = 20.8},
	trinsenturm = {at = [51.29821, 6.84743], base = 54.94, far = false, reach = 8.0, tall = 16.0},
	obertor = {at = [51.19439, 6.69868], base = 36.3, far = false, reach = 59.0, tall = 32.3},
	uerdingen_peter = {at = [51.353574, 6.650287], base = 31.65, far = true, reach = 44.0, tall = 46.6},
	lank_water_tower = {at = [51.304039, 6.682191], base = 33.6, far = true, reach = 4.2, tall = 32.6},
	suitbertus = {at = [51.300514, 6.733078], base = 32.44, far = true, reach = 37.0, tall = 30.4},
	zollhaus = {at = [51.3016, 6.7336], base = 31.66, far = false, reach = 13.0, tall = 16.1},
}

const PLAN := {
	stephanus = {church = [-3.2, -21.6, -0.6, -22.2, -0.1, -27.6, 6.4, -27.0, 5.9, -21.6, 13.7, -19.9, 9.9, 17.6, 9.0, 22.6, 3.7, 23.2, 0.1, 26.1, -4.6, 25.7, -7.6, 22.1, -12.6, 20.4, -12.5, 15.4, -8.8, -22.1]},
	nikolaus = {church = [-10.4, 11.2, -21.9, 10.2, -22.0, 5.2, -23.0, 2.6, -23.0, -2.2, -19.4, -5.0, -19.3, -10.3, 17.3, -11.4, 19.6, -9.0, 20.2, -3.4, 23.4, -3.5, 23.5, 2.2, 18.3, 4.2, 20.0, 7.9, 18.0, 10.5]},
	suitbertus = {church = [-9.3, -18.1, -9.6, -12.2, 2.9, -11.6, 14.5, -10.7, 18.4, -7.6, 18.3, -4.9, 21.8, 0.9, 21.8, 3.7, 19.7, 6.8, 17.6, 9.0, 17.6, 12.3, 13.2, 14.7, -11.9, 13.5, -11.7, 10.3, -36.4, 9.2, -36.9, 4.5, -36.4, -5.5, -35.1, -10.4, -23.1, -9.8, -22.7, -18.7]},
	zollhaus = {house = [-6.0, -9.6, -3.7, -9.3, -3.5, -10.6, -0.9, -12.9, 7.8, -11.8, 6.6, 0.7, -6.9, -1.1]},
	peter_paul = {church = [-19.6, 12.3, -19.8, 11.8, -29.1, 14.0, -31.8, 2.4, -25.0, 0.8, -25.1, 0.0, -24.8, -0.7, -24.3, -1.3, -23.5, -1.5, -23.0, -2.3, -22.0, -1.7, -16.8, -2.8, -17.0, -3.9, -15.9, -4.2, -15.6, -3.1, -11.5, -4.0, -11.7, -5.2, -10.9, -5.3, -11.1, -6.4, -11.7, -6.2, -11.9, -7.0, -11.3, -7.1, -11.8, -9.3, -12.4, -9.2, -12.6, -9.9, -12.0, -10.1, -12.1, -10.7, -11.3, -10.8, -8.6, -11.5, -8.9, -12.6, -7.8, -12.9, -3.2, -13.9, 3.5, -15.5, 9.3, -17.0, 14.5, -18.2, 17.5, -18.8, 18.1, -18.4, 18.9, -12.0, 20.2, -8.5, 22.6, -8.9, 23.8, -1.8, 24.7, -0.4, 19.5, 3.1, 19.8, 4.5, 18.8, 5.5, 16.0, 5.3, 17.2, 10.9, 17.7, 12.1, 13.7, 13.6, 10.4, 14.3, 4.8, 15.6, -0.8, 16.9, -5.7, 16.8, -7.0, 13.4, -8.0, 10.5, -13.1, 12.8, -19.2, 13.9, -20.2, 13.3]},
	haus_zum_haus = {
		gate = [-17.8, -14.9, -13.8, -17.8, -9.8, -13.3, -14.2, -9.4, -18.5, -13.7], wall_n = [0.2, -17.4, -10.0, -16.6, -11.7, -15.5, -12.1, -15.9, -10.1, -17.1, 0.2, -17.9, 4.0, -17.1, 3.9, -16.6],
		wall_w = [-19.0, -0.5, -19.5, -0.4, -17.8, -10.0, -16.1, -11.3, -15.8, -10.9, -17.3, -9.7],
		west = [-8.3, 15.0, -10.3, 15.3, -9.3, 21.9, -11.3, 22.1, -12.0, 24.4, -13.9, 25.9, -16.3, 26.2, -18.2, 25.3, -19.6, 23.4, -19.8, 21.0, -18.7, 18.9, -16.7, 17.7, -19.5, -0.4, -10.9, -1.6],
		south = [17.3, 10.3, 17.6, 16.0, 19.6, 15.8, 22.4, 17.5, 23.2, 20.6, 22.0, 23.1, 19.4, 24.3, 16.3, 23.4, 14.7, 20.2, 14.8, 19.0, -9.3, 21.9, -10.3, 15.3, -8.3, 15.0, -8.6, 13.4],
		between = [12.9, 7.1, 17.1, 6.6, 17.3, 10.3, 13.1, 10.7],
		east = [16.1, -11.6, 17.1, 6.6, 12.9, 7.1, 12.1, -8.8, 2.7, -10.5, 3.8, -16.4, 13.0, -14.9, 13.5, -16.5, 15.8, -18.0, 18.1, -17.2, 19.1, -15.3, 18.7, -13.2, 17.2, -11.8]},
	trinsenturm = {tower = [-1.1, -4.5, 3.4, -2.6, 0.7, 4.0, -3.8, 2.1], annex = [-1.1, -4.5, -0.3, -6.4, 3.0, -4.9, 2.2, -3.1]},
	obertor = {
		gate = [-15.0, -5.3, -11.8, -8.8, -10.7, -8.1, -8.4, -5.9, -6.0, -8.5, -7.1, -9.6, -4.2, -12.7, 3.4, -5.2, 5.1, -5.8, 7.2, -6.3, 9.3, -5.6, 10.7, -3.9, 11.2, -1.6, 10.4, 0.4, 8.8, 1.9, 6.9, 2.3, 3.7, 0.8, -0.2, 4.2, 0.8, 7.0, -0.0, 9.4, -1.9, 10.9, -4.6, 11.0, -6.6, 9.7, -7.6, 6.9, -6.3, 3.8],
		museum = [-24.6, 15.6, -10.5, -0.6, -8.9, 1.1, -22.9, 17.1, -19.2, 20.4, -11.9, 27.1, -14.6, 30.2, -13.1, 31.5, -18.5, 37.7, -21.5, 35.0, -26.8, 41.1, -29.8, 38.5, -35.0, 44.5, -44.4, 36.2, -40.5, 31.6, -46.4, 26.4, -42.3, 21.6, -40.7, 23.0, -27.5, 7.8, -22.4, 12.3, -25.0, 15.3]},
	uerdingen_peter = {
		church = [-20.0, -1.7, -19.7, -2.4, -17.2, -2.1, -17.4, -6.9, -15.6, -8.7, -13.0, -8.9, -11.1, -7.2, -11.1, -6.1, 0.9, -7.0, 0.7, -9.6, 3.1, -10.5, 6.3, -10.5, 8.0, -10.1, 8.1, -7.6, 20.6, -8.5, 21.9, 9.2, 9.3, 10.2, 9.6, 12.7, 7.0, 13.5, 4.0, 13.6, 2.3, 13.3, 2.2, 10.4, -10.3, 11.7, -12.2, 10.4, -15.3, 10.9, -16.3, 9.9, -16.4, 8.0, -20.0, 8.0],
		choir = [39.1, 2.0, 32.3, 2.5, 27.5, 5.8, 21.7, 6.2, 20.8, -5.5, 26.6, -5.9, 31.9, -3.4, 41.5, -4.1, 42.0, 1.7]},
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


# ---------------------------------------------------------------- Kaiserswerth

## A round window with four leaves.
static func _clover(k: Landmarks.Kit, p: Vector3, out: Vector2, r: float, frame: Color) -> void:
	if not k.fine: return
	var x := Vector3(out.y, 0, -out.x)
	for layer in 2:
		for i in 4: k.disc(p + (x * cos(i * PI / 2) + Vector3.UP * sin(i * PI / 2)) * r * 0.45, out, r * (0.58 - layer * 0.14), frame if layer == 0 else PANE, 0.07 + layer * 0.05)
	k.disc(p, out, r * 0.4, PANE, 0.13)


## A row of little round arches under the eaves, along a wall from a to b (outside on the right).
static func _frieze(k: Landmarks.Kit, a: Vector2, b: Vector2, y: float, one: float, col: Color) -> void:
	if not k.fine: return
	var d := (b - a).normalized()
	var o := Vector2(d.y, -d.x)
	var n := maxi(1, roundi(a.distance_to(b) / one))
	for i in n: k.sign_(_v(a.lerp(b, (i + 0.5) / n), y), o, one * 0.7, one * 0.8, col, true, 0.05, false)
	k.bar(_v(a + o * 0.1, y + one), _v(b + o * 0.1, y + one), 0.3, 0.25, col.lightened(0.35), false)


## St. Suitbertus: a basilica of tuff without a tower, a small turret over the crossing, choir with side chapels in the east.
static func _suitbertus(k: Landmarks.Kit) -> void:
	var tuff := Color("bdab8f")
	var pale := Color("d8cbb2")
	var deep := tuff.darkened(0.2)
	var s := {wall = tuff}
	var d := Vector2(0.999, 0.0445)                # eastwards
	var q := Vector2(-0.0445, 0.999)               # southwards
	var at := func(a: float, o: float) -> Vector2: return d * a + q * o
	var c := 1.1
	k.gable(at.call(-20.0, c), d, 16.6, 5.0, -1.0, 15.5, 21.8, s, SLATE, 0.0, 0.0, 0.25)
	k.gable(at.call(-4.2, c), q, 12.9, 7.4, -1.0, 14.7, 21.9, s, SLATE, 0.0, 0.0, 0.25)
	k.gable(at.call(8.5, c), d, 7.2, 5.4, -1.0, 13.4, 19.4, s, SLATE, 0.0, 2.0, 0.25)
	for f: float in [-1.0, 1.0]:
		var o := q * f
		_aisle(k, at.call(-24.0, c), d, q, 12.4, 5.0 * f, 9.8 * f, 6.4, 10.2, tuff, SLATE)
		_aisle(k, at.call(9.0, c), d, q, 5.6, 5.2 * f, 12.0 * f, 8.9, 11.8, tuff, SLATE)
		for i in 7: _gothic_round(k, _v(at.call(-34.4 + i * 3.55, c + 5.0 * f), 10.9), o, 1.25, 3.3, pale)
		if f > 0.0: _frieze(k, at.call(-11.6, c + 5.0), at.call(-36.6, c + 5.0), 14.5, 0.72, deep)
		else: _frieze(k, at.call(-36.6, c - 5.0), at.call(-11.6, c - 5.0), 14.5, 0.72, deep)
		for i in 5: _clover(k, _v(at.call(-33.0 + i * 3.6, c + 9.8 * f), 4.3), o, 0.95, pale)
		for m: float in [-1.7, 1.7]: _gothic_round(k, _v(at.call(9.0 + m * 1.5, c + 12.0 * f), 3.4), o, 2.1, 3.4, pale)
		k.sign_(_v(at.call(9.0, c + 12.0 * f), 0.0), o, 1.1, 2.2, Color("4c372e"), false, 0.08)
		# the ends of the transept
		var e: Vector2 = at.call(-4.2, c + 12.9 * f)
		for m: float in [-3.4, 0.0, 3.4]: _gothic_round(k, _v(e + d * m, 9.4), o, 1.6, 4.0, pale)
		k.sign_(_v(e, 16.4), o, 1.7, 2.6, deep, true, 0.32, false)
		if k.fine: k.box(e, d, 7.4, 0.12, 14.5, 14.8, pale, false)
		for m: float in [-1.0, 1.0] if f > 0.0 else [-1.0]:
			for i in 2: _gothic_round(k, _v(at.call(-4.2 + m * 7.4, c + (7.4 + i * 3.2) * f), 9.4), d * m, 1.3, 3.2, pale)
	# west front: three high windows, a niche in the gable, a pointed door a little to the left
	var w: Vector2 = at.call(-36.6, c)
	if k.fine:
		for m: float in [-2.9, 0.0, 2.9]: _gothic_round(k, _v(w + q * m, 9.3), -d, 1.25, 4.1, pale)
		k.box(w, q, 5.05, 0.14, 15.3, 15.6, pale, false)
		k.sign_(_v(w, 16.5), -d, 1.5, 2.9, pale, true, 0.3, false)
		k.sign_(_v(w, 16.6), -d, 1.05, 2.5, deep, true, 0.34, false)
		var p := w - q * 0.7
		Landmarks._board(k, _v(p - d * 0.3, 0.0), -d, PackedVector2Array([Vector2(-1.7, -0.5), Vector2(1.7, -0.5), Vector2(1.7, 3.6), Vector2(0.0, 5.4), Vector2(-1.7, 3.6)]), 0.5, pale)
		_gothic(k, _v(p - d * 0.3, 0.0), -d, 2.3, 4.5, pale.darkened(0.15), 1, deep)
		k.sign_(_v(p - d * 0.3, 0.0), -d, 1.7, 2.9, Color("6b3a2c"), false, 0.2, false)
		for m: float in [-7.4, 7.4]: k.sign_(_v(w + q * m + d * 0.2, 4.4), -d, 0.6, 1.7, PANE, true, 0.08, false)
		Landmarks._stones(k, Landmarks._rect(at.call(-20.0, c), d, 16.6, 5.0), 1.0, 14.0, tuff, 0.3, 3)
		Landmarks._stones(k, Landmarks._rect(at.call(-24.0, c), d, 12.4, 9.8), 0.4, 6.0, tuff, 0.45, 5)
		Landmarks._stones(k, Landmarks._rect(at.call(-4.2, c), q, 12.9, 7.4), 0.6, 14.0, tuff, 0.25, 8)
		Landmarks._stones(k, Landmarks._rect(at.call(9.0, c), d, 5.6, 12.0), 0.6, 8.4, tuff, 0.3, 6)
	# apse with seven sides and the small apses beside it
	var ring := PackedVector2Array()
	for i in 6: ring.append(at.call(15.4, c) + d.rotated(i * PI / 5 - PI / 2) * 5.4)
	ring.append(at.call(13.0, c + 5.4))
	ring.append(at.call(13.0, c - 5.4))
	k.prism(ring, -1.0, 13.4, s, NONE)
	k.peak(ring, 13.4, _v(at.call(13.6, c), 19.4), SLATE)
	Landmarks._stones(k, ring, 0.6, 12.6, tuff, 0.25, 2)
	for i in 5:
		var a := ring[i]
		var b := ring[i + 1]
		var o := (a + b) / 2.0 - (at.call(15.4, c) as Vector2)
		o = o.normalized()
		_gothic(k, _v((a + b) / 2.0, 4.8), o, 1.5, 6.4, pale)
		k.box(b + (b - (at.call(15.4, c) as Vector2)).normalized() * 0.3, o, 0.5, 0.4, -1.0, 11.5, tuff.darkened(0.08), false)
	for f: float in [-1.0, 1.0]:
		k.turned(at.call(14.4, c + 8.9 * f), [[2.5, -1.0], [2.5, 7.4, tuff], [2.75, 7.5, pale], [2.75, 7.8, pale], [0.05, 10.2, SLATE]], 14)
		_gothic_round(k, _v(at.call(16.85, c + 8.9 * f), 3.4), d, 1.0, 2.8, pale)
	# the porch with its arches on the north side
	k.gable(at.call(-16.4, -14.9), d, 6.7, 3.0, -1.0, 5.4, 8.6, s, SLATE, 3.0, 3.0, 0.3)
	for i in 5 if k.fine else 0:
		k.sign_(_v(at.call(-21.6 + i * 2.6, -17.9), 0.0), -q, 1.9, 4.2, pale, true, 0.06, false)
		k.sign_(_v(at.call(-21.6 + i * 2.6, -17.9), 0.0), -q, 1.4, 3.9, DARK, true, 0.1, false)
	# turret over the crossing, a gold star on the west gable
	var t: Vector2 = at.call(-4.2, c)
	k.turned(t, [[1.35, 20.0], [1.35, 25.2, SLATE], [1.6, 25.3, SLATE], [0.1, 29.0, SLATE]], 6)
	for i in 6: k.sign_(_v(t + Vector2.from_angle(PI / 6 + i * PI / 3) * 1.17, 23.0), Vector2.from_angle(PI / 6 + i * PI / 3), 0.6, 1.8, Color("7c3f38"), true, 0.04, false)
	k.cross_(_v(t, 28.9), 1.5, q)
	var g: Vector2 = at.call(-36.3, c)
	k.bar(_v(g, 21.6), _v(g, 25.0), 0.09, 0.09, DARK, false)
	for i in 4 if k.fine else 0:
		var u := _v(q, 0) * cos(i * PI / 4) + Vector3.UP * sin(i * PI / 4)
		k.bar(_v(g, 25.0) - u * 0.8, _v(g, 25.0) + u * 0.8, 0.2, 0.12, Color("e8b83c"), false)


## A round-arched window with a stone frame and lead lines.
static func _gothic_round(k: Landmarks.Kit, p: Vector3, out: Vector2, w: float, h: float, frame: Color) -> void:
	if not k.fine: return
	k.sign_(p - Vector3.UP * 0.12, out, w + 0.35, h + 0.3, frame, true, 0.05, false)
	k.sign_(p, out, w, h, PANE, true, 0.1, false)
	if w > 1.2: k.sign_(p, out, 0.08, h - w * 0.3, frame.darkened(0.3), false, 0.13, false)
	for i in 2: k.sign_(p + Vector3.UP * h * (i + 1) * 0.28, out, w, 0.07, frame.darkened(0.3), false, 0.13, false)


## The old customs house of 1635 by the ferry: dark brick, a big and a small gable with curved shoulders.
static func _zollhaus(k: Landmarks.Kit) -> void:
	var brick := Color("7b5c4a")
	var stone := Color("a8a093")
	var tile := Color("c8593f")
	var x := Vector2(0.991, 0.132)                 # along the front, to the east
	var o := Vector2(-0.132, 0.991)                # to the square
	var f := Vector2(-6.9, -1.1)
	var at := func(a: float, y: float, out := 0.0) -> Vector3: return _v(f + x * a + o * out, y)
	var s := {wall = brick}
	var big := f + x * 9.1
	var small := f + x * 2.35
	k.prism(Landmarks._rect(big - o * 6.2, x, 4.5, 6.2), -1.0, 10.0, s, NONE)
	k.prism(Landmarks._rect(small - o * 4.6, x, 2.35, 4.6), -1.0, 10.0, s, NONE)
	k.gable(big - o * 6.3, o, 6.1, 4.5, 9.9, 10.0, 15.2, s, tile, 3.0, 0.0, 0.15)
	k.gable(small - o * 4.8, o, 4.6, 2.35, 9.9, 10.0, 12.9, s, tile, 1.5, 0.0, 0.1)
	var gable := func(mid: Vector2, stages: Array, cap: Array) -> void:      # stages: [half width below, half width above, y0, y1], cap: [radius, y0, y1]
		var half := PackedVector2Array()
		for g: Array in stages:
			half.append(Vector2(g[0], g[2]))
			for i in range(1, 6):                    # a quarter of an ellipse, bulging outwards
				var a := i * PI / 10.0
				half.append(Vector2(lerpf(g[1], g[0], cos(a)), lerpf(g[2], g[3], sin(a))))
		for i in 7:
			var a := i * PI / 12.0
			half.append(Vector2(cap[0] * cos(a), lerpf(cap[1], cap[2], sin(a))))
		var r := half.duplicate()
		for i in range(half.size() - 2, -1, -1): r.append(Vector2(-half[i].x, half[i].y))
		Landmarks._board(k, _v(mid + o * 0.05, 0.0), o, r, 0.55, brick)
		if not k.fine: return
		for g: Array in stages + [[cap[0] + 0.15, 0.0, cap[1], 0.0]]: k.box(mid, x, float(g[0]) + 0.12, 0.22, float(g[2]) - 0.12, float(g[2]) + 0.12, stone.darkened(0.25), false)
	gable.call(big, [[4.5, 3.25, 10.0, 12.3], [3.2, 1.65, 12.3, 14.7]], [1.3, 14.7, 16.0])
	gable.call(small, [[2.35, 1.4, 10.0, 12.3]], [1.15, 12.3, 13.7])
	if not k.fine: return
	Landmarks._stones(k, Landmarks._rect(f + x * 6.8 - o * 4.0, x, 6.8, 4.0), 0.3, 9.5, brick, 0.7, 5)
	k.box(f + x * 6.8, x, 6.85, 0.12, 6.5, 6.7, stone.darkened(0.25), false)
	var win := func(a: float, y: float, w: float, h: float, n: int) -> void:
		k.sign_(at.call(a, y - 0.2), o, w + 0.5, h + 0.4, stone, false, 0.1, false)
		LandmarksWest._win(k, at.call(a, y, 0.06), o, w, h, n)
	for a: float in [2.55, 6.2, 8.85, 11.6]:
		win.call(a, 7.2, 1.15, 1.9, 2)
		win.call(a, 4.5, 1.45, 1.15, 3)
		for m: float in [-1.0, 1.0]: k.sign_(at.call(a + m * 1.05, 9.0), o, 0.1, 0.7, DARK, false, 0.12, false)      # iron anchors
	for m: float in [-0.52, 0.52]: win.call(2.55 + m, 1.8, 0.75, 1.7, 1)
	for a: float in [9.1, 11.6]: win.call(a, 1.8, 0.95, 1.6, 2)
	win.call(9.1, 10.4, 1.05, 1.35, 2)
	for a: float in [7.1, 11.1]:
		for y: float in [10.4, 11.25]: win.call(a, y, 0.5, 0.6, 1)
	win.call(9.1, 13.0, 0.55, 1.1, 1)
	win.call(2.35, 10.4, 0.85, 1.25, 1)
	# the door over its steps, the hatch of the cellar, two lamps, the figure at the corner
	k.sign_(at.call(6.2, 0.9), o, 1.7, 2.4, stone, false, 0.1, false)
	k.sign_(at.call(6.2, 0.9), o, 1.15, 2.0, Color("3f2f2a"), false, 0.16, false)
	for i in 5: k.box(f + x * 6.2 + o * (0.25 + i * 0.28), x, 0.8, 0.14, -0.6, 0.85 - i * 0.18, stone.darkened(0.1), false)
	k.sign_(at.call(11.6, 0.0), o, 1.3, 1.0, Color("5b3329"), false, 0.08, false)
	k.bar(at.call(4.75, 0.2, 0.15), at.call(4.75, 10.0, 0.15), 0.12, 0.12, Color("8b9096"), false)
	k.box(f + x * 13.3 + o * 0.2, x, 0.2, 0.15, 5.0, 5.2, stone, false)
	k.box(f + x * 13.3 + o * 0.2, x, 0.16, 0.13, 5.2, 6.3, stone.darkened(0.15), false)
	for i in 4: _win_side(k, f - o * (1.6 + i * 2.0), -x)


static func _win_side(k: Landmarks.Kit, p: Vector2, out: Vector2) -> void:
	for y: float in [1.8, 4.6, 7.3]: LandmarksWest._win(k, _v(p, y), out, 0.95, 1.5, 2)


# ---------------------------------------------------------------- Ratingen

## St. Peter und Paul: a Romanesque tower with a baroque helmet, two smaller towers beside the crossing, a wide Gothic hall of quarry stone.
static func _peter_paul(k: Landmarks.Kit) -> void:
	var rock := Color("b79f78")
	var pale := Color("d9bf8b")
	var deep := rock.darkened(0.18)
	var s := {wall = rock}
	var d := Vector2(0.975, -0.222)                # eastwards, from the tower to the choir
	var q := Vector2(0.222, 0.975)                 # southwards
	var c := 1.0
	var at := func(a: float, o: float) -> Vector2: return d * a + q * o
	k.gable(at.call(-3.0, c), d, 18.9, 7.45, -1.0, 14.4, 22.7, s, SLATE, 0.0, 0.0, 0.35)
	k.gable(at.call(0.5, c), q, 14.0, 7.0, -1.0, 12.8, 22.6, s, SLATE, 5.0, 5.0, 0.35)
	k.gable(at.call(10.9, c), q, 14.0, 3.4, -1.0, 11.4, 17.4, s, SLATE, 2.6, 2.6, 0.3)
	k.gable(at.call(15.6, -10.4), d, 5.6, 3.3, -1.0, 6.4, 10.0, s, SLATE, 2.6, 2.6, 0.3)
	var ring := PackedVector2Array([at.call(14.0, -7.0), at.call(20.0, -6.4), at.call(23.6, -2.2), at.call(23.4, 4.2), at.call(19.6, 8.3), at.call(14.0, 8.6)])
	k.prism(ring, -1.0, 14.4, s, NONE)
	k.peak(ring, 14.4, _v(at.call(15.8, c), 22.7), SLATE)
	for i in 4:
		var a := ring[i + (0 if i < 3 else 0)]
		var b := ring[i + 1]
		var o := Vector2((b - a).y, -(b - a).x).normalized()
		if o.dot((a + b) / 2.0 - (at.call(15.0, c) as Vector2)) < 0.0: o = -o
		_gothic(k, _v((a + b) / 2.0, 4.2), o, 2.0, 8.6, pale)
		k.box(b + (b - (at.call(15.0, c) as Vector2)).normalized() * 0.4, o, 0.55, 0.45, -1.0, 11.8, pale.darkened(0.06), false)
	# the long sides: tall windows between buttresses
	for f: float in [-1.0, 1.0]:
		var o := q * f
		for a: float in [-19.2, -14.4]: _gothic(k, _v(at.call(a, c + 7.45 * f), 4.0), o, 2.0, 8.6, pale, 3)
		for a: float in [-16.8, -12.0]: _buttress(k, at.call(a, c + 7.45 * f), o, 11.6, pale)
		_gothic(k, _v(at.call(0.5, c + 14.0 * f), 3.4), o, 3.6, 8.2, pale, 4)
		for a: float in [-4.6, 5.6]: _gothic(k, _v(at.call(a, c + 14.0 * f), 3.6), o, 1.5, 6.6, pale)
		for a: float in [-6.4, -2.4, 3.4, 7.4]: _buttress(k, at.call(a, c + 14.0 * f), o, 10.0, pale)
		if f > 0.0: _gothic(k, _v(at.call(10.9, c + 14.0), 3.6), o, 2.4, 6.8, pale, 3)
		_buttress(k, at.call(14.0, c + 14.0 * f), o, 9.0, pale)
		if k.fine:
			k.box(at.call(-3.0, c + 7.45 * f), d, 18.9, 0.16, 13.9, 14.3, pale, false)
			k.box(at.call(0.5, c + 14.0 * f), d, 7.0, 0.16, 12.3, 12.7, pale, false)
			for m: float in [-1.0, 1.0]: k.box(at.call(0.5 + 7.0 * m, c + 10.7 * f), q, 3.3, 0.16, 12.3, 12.7, pale, false)
	if k.fine:
		Landmarks._stones(k, Landmarks._rect(at.call(-3.0, c), d, 18.9, 7.45), 0.8, 13.4, rock, 0.3, 7)
		Landmarks._stones(k, Landmarks._rect(at.call(0.5, c), q, 14.0, 7.0), 0.8, 11.8, rock, 0.3, 11)
		Landmarks._stones(k, Landmarks._rect(at.call(10.9, c), q, 14.0, 3.4), 0.8, 10.6, rock, 0.3, 5)
	# the way in: a porch under a steep gable, a round stair turret beside it
	var porch: Vector2 = at.call(-9.0, c + 10.4)
	k.gable(porch, q, 3.0, 2.5, -1.0, 4.4, 8.2, s, SLATE, 0.0, 0.0, 0.2)
	_gothic(k, _v(porch + q * 3.0, 0.0), q, 3.0, 5.0, pale, 1, deep)
	k.sign_(_v(porch + q * 3.0, 0.0), q, 1.8, 3.0, Color("4c372e"), false, 0.2, false)
	k.turned(at.call(-7.3, c + 8.6), [[1.15, -1.0], [1.15, 14.6, rock], [1.4, 14.7, pale], [1.4, 15.0, pale], [0.05, 18.6, SLATE]], 12)
	# the two towers of the old choir
	for f: float in [-1.0, 1.0]:
		var t: Vector2 = at.call(-6.6, c + 5.2 * f)
		k.prism(Landmarks._rect(t, d, 2.6, 2.6), 13.0, 25.2, s, NONE)
		k.peak(Landmarks._rect(t, d, 2.95, 2.95), 25.2, _v(t, 33.4), SLATE)
		k.flat_down(Landmarks._rect(t, d, 2.95, 2.95), 25.2, SLATE)
		k.bar(_v(t, 33.2), _v(t, 34.6), 0.1, 0.1, DARK, false)
		for i in 4 if k.fine else 0:
			var o := d.rotated(i * PI / 2)
			for m: float in [-1.1, 1.1]: _twin(k, _v(t + o * 2.6 + Vector2(o.y, -o.x) * m, 22.2), o, 1.3, 2.0, pale)
			_frieze(k, t + o * 2.6 - Vector2(o.y, -o.x) * 2.6, t + o * 2.6 + Vector2(o.y, -o.x) * 2.6, 24.3, 0.65, deep)
			k.box(t + o * 2.6, Vector2(o.y, -o.x), 2.6, 0.12, 21.5, 21.75, pale, false)
	# the great tower: three blind storeys, bells above, and a helmet that swells before it runs out into the point
	var t: Vector2 = at.call(-26.7, 1.25)
	k.prism(Landmarks._rect(t, d, 4.8, 5.95), -1.0, 28.4, {wall = rock.lightened(0.06)}, NONE)
	if k.fine:
		Landmarks._stones(k, Landmarks._rect(t, d, 4.8, 5.95), 0.6, 21.0, rock.lightened(0.06), 0.3, 21)
		for i in 4:
			var o := d.rotated(i * PI / 2)
			var x := Vector2(o.y, -o.x)
			var wide := 5.95 if i % 2 == 0 else 4.8
			var far := 4.8 if i % 2 == 0 else 5.95
			var w: Vector2 = t + o * far
			for y: float in [6.6, 14.2, 21.4]: k.box(w, x, wide, 0.14, y, y + 0.3, pale, false)
			for y: float in [0.8, 7.2, 14.8]:
				for m in 3: _panel(k, _v(w + x * (m - 1) * wide * 0.64, y), o, wide * 0.58, 5.6 if y < 1.0 else 6.4, 3, rock.lightened(0.16))
			for m in 3: if m != 1 or i == 0: _twin(k, _v(w + x * (m - 1) * wide * 0.6, 23.6), o, 1.7, 3.1, pale)
			if i != 0:                             # white numerals and hands in the middle opening
				var h := _v(w, 25.2)
				k.disc(h, o, 1.35, DARK, 0.1)
				for j in 12: k.disc(h + (_v(x, 0) * cos(j * PI / 6) + Vector3.UP * sin(j * PI / 6)) * 1.12, o, 0.13, Color("f1ece0"), 0.15)
				var m := h + _v(o, 0) * 0.2
				k.bar(m, m + Vector3.UP * 0.95, 0.11, 0.05, Color("f1ece0"), false)
				k.bar(m, m + _v(x, 0) * 0.6, 0.14, 0.05, Color("f1ece0"), false)
			_frieze(k, w - x * wide, w + x * wide, 27.4, 0.75, deep)
			k.sign_(_v(w, 17.6), o, 0.4, 1.4, DARK, true, 0.1, false)
		k.sign_(_v(t - d * 4.8, 0.0), -d, 2.0, 3.6, Color("4c372e"), true, 0.12)
	var edge := Landmarks._rect(t, d, 5.35, 6.5)
	k.flat_down(edge, 28.4, SLATE)
	k.skin(edge, 28.4, Landmarks._rect(t, d, 3.3, 3.6), 31.4, SLATE)
	k.turned(t, [[4.3, 30.6], [3.5, 33.6, SLATE], [2.9, 35.8, SLATE], [3.15, 36.8, SLATE], [3.0, 37.8, SLATE], [2.1, 40.0, SLATE], [1.35, 44.0, SLATE], [0.12, 50.0, SLATE]], 8, Callable(), d.angle() + PI / 8)
	for m: Vector2 in [Vector2(-1, -1), Vector2(-1, 1), Vector2(1, 1), Vector2(1, -1)]:
		k.turned(t + d * m.x * 4.6 + q * m.y * 5.7, [[0.45, 28.6], [0.45, 30.0, SLATE], [0.55, 30.1, SLATE], [0.03, 32.2, SLATE]], 6)
	for i in 4 if k.fine else 0:                   # red shutters
		var o := d.rotated(i * PI / 2)
		k.box(t + o * 3.05, Vector2(o.y, -o.x), 0.35, 0.35, 34.2, 35.3, Color("a5444a"), false)
	_cock(k, t, 50.0, 3.0, q)


## Haus zum Haus: a castle in its moat, four wings round a yard, three round towers and a gatehouse with a bridge.
static func _haus_zum_haus(k: Landmarks.Kit) -> void:
	var rock := Color("978a79")
	var pale := Color("c2ab84")
	var red := Color("c43c36")
	var s := {wall = rock}
	var tile := Color("565560")
	# the gatehouse: its gable looks north-west, over the bridge
	var d := Vector2(-0.67, -0.742).normalized()
	var x := Vector2(d.y, -d.x)
	var g := Vector2(-14.1, -13.55)
	k.gable(g, d, 3.3, 3.0, -2.0, 10.3, 12.9, s, tile, 0.0, 0.0, 0.3)
	var front := g + d * 3.3
	k.sign_(_v(front, 0.0), d, 3.4, 4.7, pale, true, 0.08, false)
	k.sign_(_v(front, 0.0), d, 2.5, 4.2, Color("26262c"), true, 0.14, false)
	k.sign_(_v(front, 6.1), d, 1.3, 1.6, pale, false, 0.08, false)
	k.sign_(_v(front, 6.25), d, 0.95, 1.3, PANE, false, 0.13, false)
	k.sign_(_v(front, 10.4), d, 1.3, 0.75, Color("26262c"), true, 0.1, false)
	k.sign_(_v(g - d * 3.3, 0.0), -d, 2.5, 4.2, Color("26262c"), true, 0.14, false)
	k.sign_(_v(g + x * 3.0, 6.1), x, 1.1, 1.6, PANE, false, 0.1, false)
	k.box(g + d * 6.9, d, 3.6, 1.7, -0.45, -0.05, Color("8f8a82"))
	for m: float in [-1.0, 1.0]: k.box(g + d * 6.9 + x * m * 1.75, d, 3.6, 0.22, -2.0, 0.85, rock)
	# the house in the west, with red shutters towards the water
	var w := Vector2(0.153, 0.988)
	var wx := Vector2(0.988, -0.153)
	var h := Vector2(-13.55, 8.0)
	k.gable(h, w, 9.0, 4.3, -2.0, 11.4, 15.8, s, tile, 1.2, 0.0, 0.45)
	for f: float in [-1.0, 1.0]:
		var o := wx * f
		for i in 5:
			var p := h + w * (i * 3.3 - 6.8) + o * 4.3
			for y: float in [4.2, 8.4]:
				k.sign_(_v(p, y), o, 1.3, 1.7, pale, false, 0.05, false)
				k.sign_(_v(p, y + 0.12), o, 1.0, 1.45, PANE, false, 0.1, false)
				if y > 5.0 or i % 2 == 0: for m: float in [-0.95, 0.95]: k.sign_(_v(p + w * m, y), o, 0.55, 1.7, red, false, 0.09, false)
	k.box(h - w * 4.0 + wx * 1.0, w, 0.45, 0.45, 13.5, 17.0, Color("8a5a4a"), false)
	# the south wing: stone outside, timber framing above the yard
	var e := Vector2(0.993, -0.12)
	var so := Vector2(0.12, 0.993)
	var c := Vector2(3.6, 16.2)
	k.gable(c, e, 13.4, 3.9, -2.0, 6.7, 10.4, s, tile, 0.0, 0.0, 0.4)
	if k.fine: LandmarksWest._timbered(k, Landmarks._rect(c - so * 3.9, e, 11.0, 0.12), 3.6, 6.5, 2.2)
	for i in 6: k.sign_(_v(c + e * (i * 3.6 - 9.0) + so * 3.9, 3.2), so, 0.9, 1.3, PANE, false, 0.08, false)
	# the low east wing and the small house on the north side
	k.gable(Vector2(14.7, -0.6), Vector2(0.055, 0.998), 9.4, 2.1, -2.0, 5.2, 6.6, s, tile, 0.0, 0.0, 0.25)
	k.gable(Vector2(8.0, -13.0), Vector2(0.985, 0.17), 5.4, 2.9, -2.0, 7.2, 10.2, s, tile, 0.0, 0.0, 0.3)
	for i in 3: k.sign_(_v(Vector2(8.0, -13.0) + Vector2(0.985, 0.17) * (i * 2.9 - 3.0) - Vector2(-0.17, 0.985) * 2.9, 4.4), Vector2(0.17, -0.985), 1.0, 1.4, PANE, false, 0.08, false)
	# walls between them
	for a: Array in [[Vector2(-11.8, -15.8), Vector2(3.8, -17.0), 5.6], [Vector2(-16.4, -11.0), Vector2(-18.6, -1.0), 4.6]]:
		var run: Vector2 = a[1] - a[0]
		k.box((a[0] + a[1]) / 2.0, run.normalized(), run.length() / 2.0, 0.3, -2.0, a[2], rock.darkened(0.06))
		k.box((a[0] + a[1]) / 2.0, run.normalized(), run.length() / 2.0, 0.42, a[2], a[2] + 0.18, tile, false)
	# the towers: [where, radius, eave, roof]
	for t: Array in [[Vector2(-15.45, 21.8), 4.45, 14.6, "helmet"], [Vector2(18.95, 20.0), 4.25, 12.0, "cone"], [Vector2(16.1, -14.9), 3.1, 11.0, "cone"]]:
		var at: Vector2 = t[0]
		var r: float = t[1]
		var y: float = t[2]
		k.turned(at, [[r + 0.25, -2.0], [r, 2.0, rock], [r, y, rock], [r + 0.35, y, tile]], 20)
		if t[3] == "helmet": k.turned(at, [[r + 0.35, y], [r - 0.6, y + 1.6, SLATE], [r - 1.5, y + 3.2, SLATE], [r - 1.3, y + 3.3, SLATE], [0.1, y + 5.3, SLATE]], 8)
		else: k.turned(at, [[r + 0.35, y], [r * 0.55, y + 2.6, SLATE], [0.08, y + (5.6 if r > 4.0 else 4.2), SLATE]], 14)
		k.bar(_v(at, y + (5.2 if t[3] == "helmet" else 3.9)), _v(at, y + (6.2 if t[3] == "helmet" else 6.2 if r > 4.0 else 4.9)), 0.07, 0.07, DARK, false)
		for i in 5:
			var o := Vector2.from_angle(i * TAU / 5.0 + 0.5)
			for z: float in [3.2 + i % 2 * 0.8, y - 4.2]:
				k.sign_(_v(at + o * (r - 0.06), z), o, 1.15, 1.7, pale, false, 0.05, false)
				k.sign_(_v(at + o * (r - 0.06), z + 0.12), o, 0.85, 1.45, PANE, false, 0.1, false)
	if k.fine:
		Landmarks._stones(k, Landmarks._rect(g, d, 3.3, 3.0), 0.4, 9.8, rock, 0.35, 31)
		Landmarks._stones(k, Landmarks._rect(h, w, 9.0, 4.3), 0.4, 11.0, rock, 0.3, 32)
		Landmarks._stones(k, Landmarks._rect(c, e, 13.4, 3.9), 0.4, 3.4, rock, 0.3, 33)


## The Trinsenturm in the town wall of Ratingen: square, quarry stone, a roof with a sweep and a timbered side towards the alley.
static func _trinsenturm(k: Landmarks.Kit) -> void:
	var rock := Color("8f8478")
	var tile := Color("4f4d57")
	var d := Vector2(-0.38, 0.925)                 # along the wall
	var o := Vector2(0.925, 0.38)                  # towards the town
	var c := Vector2(-0.2, -0.25)
	k.prism(Landmarks._rect(c, d, 3.55, 2.45), -1.0, 11.6, {wall = rock}, NONE)
	if k.fine:
		Landmarks._stones(k, Landmarks._rect(c, d, 3.55, 2.45), 0.4, 11.0, rock, 0.4, 41)
		k.box(c, d, 3.65, 2.55, 11.25, 11.6, Color("7a3a34"), false)
		LandmarksWest._timbered(k, Landmarks._rect(c + o * 2.75, d, 2.7, 0.55), 4.4, 9.8, 1.8)
	var eave := Landmarks._rect(c, d, 4.15, 3.05)
	k.flat_down(eave, 11.6, tile)
	k.skin(eave, 11.6, Landmarks._rect(c, d, 3.1, 1.95), 12.9, tile)
	k.gable(c, d, 3.1, 1.95, 12.9, 12.9, 15.6, {wall = tile}, tile, 1.9, 1.9, 0.0)
	k.box(c - d * 1.0, d, 0.35, 0.3, 14.6, 16.0, Color("6a625c"), false)
	for f: float in [-1.0, 1.0]:
		for y: float in [5.2, 8.8]: k.sign_(_v(c + d * 3.55 * f, y), d * f, 0.28, 1.1, DARK, false, 0.08, false)
		k.sign_(_v(c + d * 1.7 * f - o * 2.45, 7.2), -o, 0.28, 1.1, DARK, false, 0.08, false)
	k.sign_(_v(c + o * 2.45 + d * 2.0, 0.0), o, 1.1, 2.1, Color("4c372e"), false, 0.1)
	# the town wall goes on to both sides
	for f: float in [-1.0, 1.0]: k.box(c + d * f * 5.4 + o * 0.6, d, 1.9, 0.4, -1.0, 3.0 if f > 0.0 else 4.2, rock.darkened(0.05))


## St. Peter in Uerdingen: a brick tower with four little onion turrets round its spire, a wide roof, a lantern over the choir.
static func _uerdingen_peter(k: Landmarks.Kit) -> void:
	var brick := Color("94594a")
	var pale := Color("cdbfa9")
	var tile := Color("5d5149")
	var s := {wall = brick}
	var e := Vector2(0.9975, -0.0706)
	var n := Vector2(-0.0706, -0.9975)
	# the tower
	var t := Vector2(-15.05, 2.95)
	k.box(t, e, 5.15, 5.15, -1.5, 9.0, brick)
	k.box(t, e, 4.95, 4.95, 9.0, 25.2, brick)
	for y: float in [9.0, 16.6]: k.box(t, e, 5.25, 5.25, y - 0.2, y + 0.12, pale.darkened(0.2), false)
	k.box(t, e, 5.2, 5.2, 24.7, 25.2, brick.darkened(0.15), false)
	for q: Vector2 in [e, n, -e, -n]:
		var x := q.orthogonal()
		for m: float in [-1.0, 1.0]:
			k.box(t + q * 4.85 + x * m * 4.45, q, 0.45, 0.65, -1.5, 15.8, brick, k.fine)
			_panel(k, _v(t + q * 4.95 + x * m * 2.1, 9.8), q, 3.2, 6.0, 1, brick.darkened(0.12))
			_panel(k, _v(t + q * 4.95 + x * m * 2.1, 17.3), q, 3.2, 4.2, 1, brick.darkened(0.12))
		for v: float in [-2.9, 2.9]: _twin(k, _v(t + q * 4.95 + x * v, 21.7), q, 1.5, 2.1, brick.lightened(0.15))
		k.clock(_v(t + q * 5.0, 23.0), q, 1.05)
	# its door towards the pedestrian street, with steps
	k.sign_(_v(t - e * 5.15, 0.5), -e, 3.6, 5.3, brick.darkened(0.2), true, 0.1, false)
	k.sign_(_v(t - e * 5.15, 0.5), -e, 2.9, 4.8, pale, true, 0.16, false)
	k.sign_(_v(t - e * 5.15, 0.5), -e, 2.3, 4.4, Color("3b2f2a"), true, 0.22, false)
	k.sign_(_v(t - e * 5.15, 0.5), -e, 1.9, 2.7, Color("6a4030"), false, 0.28, false)
	for i in 3: k.box(t - e * (5.6 + i * 0.4), e, 0.75, 3.2 - i * 0.1 + 0.4, -1.5, 0.5 - i * 0.17, Color("8f8a82"), false)
	# the spire: from four sides to eight, turrets in the corners
	var low := Landmarks._rect(t, e, 5.45, 5.45)
	k.flat_down(low, 25.2, SLATE)
	k.skin(low, 25.2, Landmarks._rect(t, e, 3.5, 3.5), 28.0, SLATE)
	k.turned(t, [[4.1, 27.2], [2.6, 32.0, SLATE], [0.08, 44.5, SLATE]], 8, Callable(), e.angle() + PI / 8.0)
	for m: Vector2 in [Vector2(1, 1), Vector2(1, -1), Vector2(-1, 1), Vector2(-1, -1)]:
		var c := t + e * m.x * 4.0 + n * m.y * 4.0
		k.turned(c, [[1.05, 25.2], [1.05, 28.0, SLATE], [1.25, 28.2, SLATE], [1.15, 28.9, SLATE], [0.6, 29.6, SLATE], [0.12, 30.2, SLATE], [0.05, 31.6, DARK]], 8, Callable(), e.angle() + PI / 8.0)
		k.sign_(_v(c + e * m.x * 0.95, 26.3), e * m.x, 0.45, 1.1, pale, false, 0.08, false)
	_cock(k, t, 44.3, 2.3, e)
	# nave with its wide roof
	var a := Vector2(5.55, 1.45)
	k.gable(a, e, 15.55, 8.95, -1.5, 10.1, 19.0, s, tile, 0.0, 8.8, 0.5)
	for f: float in [-1.0, 1.0]:
		var o := n * f
		for i in 7:
			var p := a + e * (i * 4.2 - 13.3) + o * 8.95
			if i != 3: _gothic(k, _v(p, 3.2), o, 1.8, 5.6, pale, 3)
			_buttress(k, p + e * 2.1, o, 8.2, brick)
		k.box(a + o * 9.05, e, 15.4, 0.15, 9.5, 10.0, pale.darkened(0.25), false)
	# side doors
	for w: Array in [[Vector2(4.4, -8.9), n], [Vector2(5.9, 12.1), -n]]:
		k.gable(w[0], w[1], 1.5, 3.4, -1.5, 5.2, 7.4, s, SLATE, 0.0, 0.0, 0.25)
		k.sign_(_v((w[0] as Vector2) + (w[1] as Vector2) * 1.5, 0.0), w[1], 2.2, 3.7, pale, true, 0.08, false)
		k.sign_(_v((w[0] as Vector2) + (w[1] as Vector2) * 1.5, 0.0), w[1], 1.7, 3.3, Color("5a3628"), true, 0.14, false)
	# choir and its lantern
	var ring := PackedVector2Array([Vector2(20.0, -5.45), Vector2(26.6, -5.9), Vector2(31.9, -3.4), Vector2(32.3, 2.5), Vector2(27.5, 5.8), Vector2(20.8, 6.2)])
	k.prism(ring, -1.5, 10.0, s, NONE)
	var lid := PackedVector2Array([Vector2(20.0, -6.0), Vector2(26.75, -6.45), Vector2(32.4, -3.7), Vector2(32.85, 2.75), Vector2(27.7, 6.35), Vector2(20.8, 6.75)])
	k.peak(lid, 10.0, Vector3(24.0, 17.1, 0.2), tile)
	for i in [0, 1, 2, 3, 4]:
		var o := (ring[i + 1] - ring[i]).normalized()
		_gothic(k, _v((ring[i] + ring[i + 1]) / 2.0, 2.8), Vector2(o.y, -o.x), 1.8, 5.8, pale, 3)
	var l := Vector2(26.4, 0.05)
	k.turned(l, [[1.4, 14.0], [1.4, 17.6, SLATE], [1.6, 17.8, SLATE], [0.9, 18.3, SLATE], [0.75, 20.0, Color("efece2")], [1.15, 20.2, SLATE], [1.05, 20.9, SLATE], [0.4, 21.8, SLATE], [0.1, 22.4, SLATE], [0.05, 23.6, DARK]], 8)
	k.box(Vector2(36.6, -0.9), e, 5.0, 2.9, -1.5, 5.1, brick)
	k.flat(Landmarks._rect(Vector2(36.6, -0.9), e, 5.15, 3.05), 5.15, SLATE)
	# the baptistery, six-sided beside the tower, and the stair on the other side
	k.turned(Vector2(-14.3, -5.4), [[3.25, -1.5], [3.25, 8.7, brick], [3.6, 8.7, SLATE], [0.1, 11.9, SLATE]], 8, Callable(), PI / 8.0)
	for i in range(3, 8):
		var o := Vector2.from_angle(i * PI / 4.0)
		if o.y < 0.3: _gothic(k, _v(Vector2(-14.3, -5.4) + o * 3.0, 3.4), o, 1.3, 3.9, pale, 3)
	k.turned(Vector2(-13.8, 9.1), [[1.6, -1.5], [1.6, 9.0, brick], [1.8, 9.0, SLATE], [0.1, 10.6, SLATE]], 8)


## A wall across the line `u` with an arched opening in it: two sides and what lies above the arch. at.call(u, v) gives the place.
static func _pierced(k: Landmarks.Kit, at: Callable, u: float, v0: float, v1: float, o0: float, o1: float, spring: float, rise: float, y0: float, y1: float, out: Vector2, col: Color, pointed := false) -> void:
	for e: Array in [[v0, o0], [o1, v1]]:
		if absf(e[1] - e[0]) > 0.02: _face(k, _v(at.call(u, e[0]), y0), _v(at.call(u, e[1]), y0), _v(at.call(u, e[1]), y1), _v(at.call(u, e[0]), y1), _v(out, 0.0), col, false)
	var arch := _arch(o0, o1, spring, rise, pointed)
	for i in arch.size() - 1:
		var a := arch[i]
		var b := arch[i + 1]
		_face(k, _v(at.call(u, a.x), a.y), _v(at.call(u, b.x), b.y), _v(at.call(u, b.x), y1), _v(at.call(u, a.x), y1), _v(out, 0.0), col, false)


## Points of an arch from o0 to o1: x = place across, y = height.
static func _arch(o0: float, o1: float, spring: float, rise: float, pointed := false) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in 11:
		var t := i / 5.0 - 1.0
		pts.append(Vector2(lerpf(o0, o1, i / 10.0), spring + rise * ((1.0 - pow(absf(t), 1.6)) if pointed else sqrt(maxf(0.0, 1.0 - t * t)))))
	return pts


## The vault between two pierced walls.
static func _vault(k: Landmarks.Kit, at: Callable, u0: float, u1: float, o0: float, o1: float, spring: float, rise: float, col: Color, pointed := false) -> void:
	var arch := _arch(o0, o1, spring, rise, pointed)
	for i in arch.size() - 1:
		var a := arch[i]
		var b := arch[i + 1]
		var q := [_v(at.call(u0, a.x), a.y), _v(at.call(u0, b.x), b.y), _v(at.call(u1, b.x), b.y), _v(at.call(u1, a.x), a.y)]
		if ((q[2] as Vector3) - q[0]).cross((q[1] as Vector3) - q[0]).y < 0.0: k.quad(q[0], q[1], q[2], q[3], col, false)
		else: k.quad(q[3], q[2], q[1], q[0], col, false)


## The Obertor in Neuss: a gatehouse one rides through, two round towers towards the field, a stair tower towards the town,
## and over the tram street a bridge to the Clemens Sels Museum in red tiles and concrete.
static func _obertor(k: Landmarks.Kit) -> void:
	var tuff := Color("b39c78")
	var dark := Color("4a4340")
	var brick := Color("a8674a")
	var pale := Color("d9cfbb")
	var f := Vector2(0.6919, 0.722)                # out to the field
	var p := Vector2(0.722, -0.6919)               # to the north-east
	var at := func(u: float, v: float) -> Vector2: return f * u + p * v
	var ring := func(a: Array) -> PackedVector2Array:
		var r := PackedVector2Array()
		for i in range(0, a.size(), 2): r.append(at.call(a[i], a[i + 1]))
		if Geometry2D.is_polygon_clockwise(r) != Geometry2D.is_polygon_clockwise(Landmarks._rect(Vector2.ZERO, Vector2.RIGHT, 1.0, 1.0)): r.reverse()
		return r
	var s := {wall = tuff}
	# the body on both sides of the passage, and over it
	var sw: PackedVector2Array = ring.call([-12.0, -7.1, -1.6, -7.1, 2.9, -3.0, 2.9, -1.95, -10.0, -1.95, -10.0, -2.1, -12.0, -2.1])
	var ne: PackedVector2Array = ring.call([-12.0, 1.5, -10.0, 1.5, -10.0, 1.25, 2.9, 1.25, 2.9, 2.1, -1.4, 5.95, -12.0, 5.95])
	for r: PackedVector2Array in [sw, ne]: k.prism(r, -2.0, 20.3, s, NONE)
	_pierced(k, at, 2.9, -1.95, 1.25, -1.95, 1.25, 2.6, 2.4, -0.2, 20.3, f, tuff, true)
	_pierced(k, at, -10.0, -2.1, 1.5, -1.95, 1.25, 2.6, 2.4, -0.2, 16.6, -f, tuff.darkened(0.08))
	_vault(k, at, -10.0, 2.9, -1.95, 1.25, 2.6, 2.3, tuff.darkened(0.2))
	_pierced(k, at, -12.0, -2.1, 1.5, -2.1, 1.5, 14.0, 1.7, 14.0, 20.3, -f, tuff)
	_vault(k, at, -12.0, -10.0, -2.1, 1.5, 14.0, 1.7, tuff.darkened(0.2))
	# a lower arch before the passage, a window in the tall niche, a smaller niche beside it
	_pierced(k, at, -11.2, -2.1, 1.5, -2.1, 1.5, 5.2, 1.3, 5.2, 7.4, -f, brick.darkened(0.1))
	_vault(k, at, -11.2, -10.0, -2.1, 1.5, 5.2, 1.3, brick.darkened(0.25))
	_face(k, _v(at.call(-11.2, -2.1), 7.4), _v(at.call(-11.2, 1.5), 7.4), _v(at.call(-10.0, 1.5), 7.9), _v(at.call(-10.0, -2.1), 7.9), _v(-f, 0.6), SLATE, false)
	k.sign_(_v(at.call(-10.0, -0.3), 9.6), -f, 2.0, 2.6, pale, true, 0.06, false)
	k.sign_(_v(at.call(-10.0, -0.3), 9.75), -f, 1.65, 2.3, PANE, true, 0.12, false)
	k.sign_(_v(at.call(-12.0, 3.7), 7.6), -f, 1.7, 7.2, tuff.darkened(0.45), true, 0.05, false)
	k.sign_(_v(at.call(-12.0, 3.7), 9.8), -f, 0.7, 1.5, PANE, false, 0.1, false)
	# windows and slits under the eaves
	var row := func(u0: float, v0: float, u1: float, v1: float, out: Vector2, n: int) -> void:
		for i in n:
			var t := (i + 0.5) / n
			var q: Vector2 = at.call(lerpf(u0, u1, t), lerpf(v0, v1, t))
			k.sign_(_v(q, 18.0), out, 1.1, 1.35, pale, false, 0.05, false)
			k.sign_(_v(q, 18.15), out, 0.8, 1.05, PANE, false, 0.1, false)
	row.call(-12.0, -6.6, -12.0, 5.5, -f, 4)
	row.call(-11.5, -7.1, -2.4, -7.1, -p, 4)
	row.call(-11.5, 5.95, -2.4, 5.95, p, 4)
	for v: float in [-7.1, 5.95]:
		var o := p * signf(v)
		k.box(at.call(-6.8, v) as Vector2, f, 5.2, 0.12, 17.1, 17.4, pale.darkened(0.15), false)
		for u: float in [-9.4, -5.6]:
			k.sign_(_v(at.call(u, v), 13.6), o, 1.1, 1.5, pale, false, 0.05, false)
			k.sign_(_v(at.call(u, v), 13.75), o, 0.8, 1.2, PANE, false, 0.1, false)
	if k.fine:
		Landmarks._stones(k, sw, 0.3, 16.5, tuff, 0.22, 51)
		Landmarks._stones(k, ne, 0.3, 16.5, tuff, 0.22, 52)
	# towards the field: a jutting bay on corbels, a saint in a niche
	k.box(at.call(3.0, -0.45) as Vector2, p, 2.0, 0.55, 16.4, 20.2, tuff.darkened(0.04))
	for i in 5: k.box(at.call(3.15, -2.1 + i * 0.83) as Vector2, p, 0.14, 0.35, 15.6, 16.4, dark, false)
	for v: float in [-1.35, 0.45]: k.sign_(_v(at.call(3.55, v), 17.8), f, 0.75, 1.2, PANE, false, 0.08, false)
	k.sign_(_v(at.call(2.9, -0.35), 6.4), f, 0.9, 1.7, pale, true, 0.06, false)
	k.sign_(_v(at.call(2.9, -0.35), 6.5), f, 0.35, 1.2, Color("8d8578"), true, 0.12, false)
	k.sign_(_v(at.call(2.9, -0.35), 10.8), f, 1.0, 1.5, PANE, false, 0.08, false)
	# the great roof
	var eave := [[-12.35, -7.5, -6.5], [-1.6, -7.5, -1.5], [3.35, -3.1, -1.5], [3.35, 2.2, -1.5], [-1.4, 6.35, -1.5], [-12.35, 6.35, -6.5]]
	var low := PackedVector3Array()
	var mid := PackedVector3Array()
	var top := PackedVector3Array()
	for e: Array in eave:
		var a: Vector2 = at.call(e[0], e[1])
		var b: Vector2 = at.call(e[2], -0.6)
		low.append(_v(a, 20.2))
		mid.append(_v(a.lerp(b, 0.2), 21.7))
		top.append(_v(b, 30.9))
	for i in 6:
		var j := (i + 1) % 6
		var o3 := (low[i] + low[j]) / 2.0 - _v(at.call(-4.0, -0.6), 20.2)
		var o := Vector2(o3.x, o3.z).normalized()
		_face(k, low[i], low[j], mid[j], mid[i], _v(o, 0.5), SLATE)
		_face(k, mid[i], mid[j], top[j], top[i], _v(o, 0.5), SLATE)
	k.flat_down(ring.call([-12.35, -7.5, -1.6, -7.5, 3.35, -3.1, 3.35, 2.2, -1.4, 6.35, -12.35, 6.35]) as PackedVector2Array, 20.2, SLATE)
	for u: float in [-6.5, -1.5]:
		k.bar(_v(at.call(u, -0.6), 30.7), _v(at.call(u, -0.6), 32.3), 0.09, 0.09, DARK, false)
		k.turned(at.call(u, -0.6) as Vector2, [[0.05, 31.3], [0.24, 31.5, Color("5f8f7a")], [0.05, 31.75, Color("5f8f7a")]], 8)
	# the stair tower in brick
	var stair: PackedVector2Array = ring.call([-14.2, -7.14, -12.0, -7.14, -12.0, -2.2, -14.2, -2.2])
	k.prism(stair, -2.0, 15.6, {wall = brick}, NONE)
	var cap: PackedVector2Array = ring.call([-14.6, -7.5, -11.9, -7.5, -11.9, -1.85, -14.6, -1.85])
	k.flat_down(cap, 15.6, SLATE)
	k.peak(cap, 15.6, _v(at.call(-12.1, -4.7), 18.1), SLATE)
	k.sign_(_v(at.call(-14.2, -4.7), 12.2), -f, 1.5, 2.2, pale, false, 0.05, false)
	k.sign_(_v(at.call(-14.2, -4.7), 12.35), -f, 1.15, 1.9, PANE, false, 0.1, false)
	for w: Array in [[-6.1, 10.2], [-3.3, 9.6], [-6.2, 5.6], [-3.2, 5.2], [-6.1, 2.6]]:
		k.sign_(_v(at.call(-14.2, w[0]), w[1]), -f, 0.75, 1.15, pale, false, 0.05, false)
		k.sign_(_v(at.call(-14.2, w[0]), w[1] + 0.18), -f, 0.4, 0.8, PANE, false, 0.1, false)
	k.sign_(_v(at.call(-14.2, -3.4), 0.1), -f, 1.5, 2.6, pale, false, 0.05, false)
	k.sign_(_v(at.call(-14.2, -3.4), 0.1), -f, 1.05, 2.2, Color("f2efe6"), false, 0.1, false)
	Landmarks._stones(k, stair, 0.3, 15.0, brick, 0.35, 53)
	# the two towers: rows of dark basalt in light mortar
	for t: Array in [[at.call(2.5, -7.25), 4.25], [at.call(3.45, 6.4), 4.3]]:
		var c: Vector2 = t[0]
		var r: float = t[1]
		k.turned(c, [[r + 0.15, -2.0], [r, 1.0, tuff], [r, 17.0, tuff], [r + 0.3, 17.6, tuff.darkened(0.1)], [r + 0.3, 18.6, tuff], [r - 0.15, 18.6, tuff]], 24)
		for i in 14:
			var o := Vector2.from_angle(i * TAU / 14.0)
			k.box(c + o * (r + 0.08), Vector2(-o.y, o.x), 0.58, 0.22, 18.5, 19.5, tuff, false)
		k.turned(c, [[r - 0.45, 18.3], [r - 1.4, 20.2, SLATE], [0.1, 27.0, SLATE]], 16)
		k.bar(_v(c, 26.8), _v(c, 28.3), 0.08, 0.08, DARK, false)
		k.turned(c, [[0.05, 27.2], [0.2, 27.4, Color("5f8f7a")], [0.05, 27.6, Color("5f8f7a")]], 8)
		if not k.fine: continue
		for y in 24:
			for i in 24:
				if (i * 7 + y * 5) % 11 == 0: continue
				var o := Vector2.from_angle((i + 0.5 + (y % 2) * 0.5) * TAU / 24.0)
				k.sign_(_v(c + o * (r - 0.02), 0.4 + y * 0.62), o, 0.72 + (i * 3 + y) % 4 * 0.08, 0.34, dark.lightened(((i * 5 + y * 3) % 5) * 0.03), false, 0.04, false)
		for i in 18: k.sign_(_v(c + Vector2.from_angle(i * TAU / 18.0) * (r + 0.02), 16.2), Vector2.from_angle(i * TAU / 18.0), 0.85, 1.0, tuff.darkened(0.35), true, 0.05, false)
		for i in 3:
			var o := f.rotated((i - 1) * 0.85)
			for y: float in [5.4, 11.6]:
				k.sign_(_v(c + o * (r - 0.02), y), o, 1.05, 1.6, pale, false, 0.1, false)
				k.sign_(_v(c + o * (r - 0.02), y + 0.15), o, 0.75, 1.3, PANE, false, 0.15, false)
	# the bridge over the tram street
	var m := Vector2(0.657, -0.754)                # from the museum towards the gate
	var n := Vector2(0.754, 0.657)
	var mu := func(a: float, b: float) -> Vector2: return m * a + n * b
	var white := Color("d6d3c9")
	k.box(mu.call(-17.6, -7.55) as Vector2, m, 11.0, 1.1, 9.7, 11.3, white)
	k.box(mu.call(-17.6, -7.55) as Vector2, m, 11.0, 0.95, 11.3, 12.2, PANE, false)
	for i in 9: k.box(mu.call(-27.4 + i * 2.45, -7.55) as Vector2, m, 0.95, 1.25, 12.1, 12.75, white, k.fine)
	for a: float in [-24.5, -17.6, -10.7]: k.box(mu.call(a, -7.55) as Vector2, m, 0.3, 1.05, 9.1, 9.7, white, false)
	# the museum: red tiles, and bands of concrete with the windows under them
	var red := Color("a34a3c")
	for b: Array in [[-48.6, -28.2, -15.6, 6.8, 12.0], [-40.5, -28.25, -1.0, 8.8, 13.7], [-37.4, -28.6, -9.0, -1.0, 14.4], [-40.6, -32.4, 6.8, 10.8, 12.3], [-56.6, -48.6, -9.7, 2.8, 3.4], [-50.4, -44.1, -17.6, -9.8, 4.5], [-28.2, -24.0, -15.6, -8.85, 7.8]]:
		var mid2: Vector2 = mu.call((b[0] + b[1]) / 2.0, (b[2] + b[3]) / 2.0)
		var la := (float(b[1]) - float(b[0])) / 2.0
		var lb := (float(b[3]) - float(b[2])) / 2.0
		var y: float = b[4]
		k.box(mid2, m, la, lb, -2.0, y, red)
		k.box(mid2, m, la - 0.25, lb - 0.25, y, y + 0.75, PANE, false)
		k.box(mid2, m, la + 0.12, lb + 0.12, y + 0.7, y + 1.4, white)
		if not k.fine: continue
		for side: Array in [[m, la, lb], [n, lb, la]]:
			var o: Vector2 = side[0]
			var x := Vector2(-o.y, o.x)
			var many := maxi(2, int(float(side[2]) * 2.0 / 2.6))
			for e: float in [-1.0, 1.0]:
				for i in many + 1: k.box(mid2 + o * e * float(side[1]) + x * (float(i) / many * 2.0 - 1.0) * (float(side[2]) - 0.15), x, 0.14, 0.3, y - 0.35, y + 0.75, white, false)
	# glass between concrete pillars on the ground floor, where the entrance is
	for w: Array in [[mu.call(-28.2, 3.9), m, 4.6], [mu.call(-34.5, 8.8), n, 1.9], [mu.call(-36.5, 10.8), n, 3.9]]:
		var o: Vector2 = w[1]
		var x := Vector2(-o.y, o.x)
		var half: float = w[2]
		k.sign_(_v(w[0], 0.0), o, half * 2.0, 3.5, PANE, false, 0.06, false)
		k.box((w[0] as Vector2) + o * 0.2, x, half, 0.25, 3.5, 3.95, white, false)
		for i in int(half) + 1: k.box((w[0] as Vector2) + o * 0.2 + x * (float(i) / int(half) * 2.0 - 1.0) * (half - 0.15), x, 0.17, 0.28, -1.0, 3.5, white, false)


## A pillar against a wall, with a step and a slanted top.
static func _buttress(k: Landmarks.Kit, p: Vector2, out: Vector2, h: float, col: Color) -> void:
	k.box(p + out * 0.6, out, 0.7, 0.5, -1.0, h * 0.6, col, k.fine)
	k.box(p + out * 0.35, out, 0.45, 0.5, h * 0.6, h, col, k.fine)
	if k.fine: k.box(p + out * 0.62, out, 0.78, 0.6, h * 0.6, h * 0.6 + 0.22, SLATE, false)
