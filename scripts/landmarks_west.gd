class_name LandmarksWest extends RefCounted
## Sights on the left bank of the Rhine: Oberkassel, Niederkassel, Lörick and Heerdt. Landmarks shows them like its own.
## Same rules as there: origin at the site's lat/lon, x east, z south, y metres above `base`, ground plans with outside right of the walk.
##
## Sources, looked at in December 2026
##   mesh   Landeshauptstadt Düsseldorf, Vermessungs- und Katasteramt, photo-textured 3D mesh 2025 (dl-de/zero-2-0): plans and heights by slices
##   photo  public photos (Wikimedia Commons), only looked at: stone, windows, ornaments
##
##   auferstehung      mesh and photos. Number of tile rows and of small windows guessed.
##   eko_haus          mesh: roofs, plan, terrace; bell tower and gate after photos. Wooden parts of the temple hall guessed, no photo of it.
##   brueckenschloss   mesh and photos. Sides away from the river plainer than they are.
##   philippus         mesh and a photo.     maria_hilfe   mesh with its photo textures.
##   heerdt_water_tower   mesh and photos.
##   boehler_tower, boehler_bunker, boehler_chimney   plans and heights from the survey, looks from photos; height of the storeys estimated.
##   boehler_boilers   ground plan from the survey, its parts from the aerial photo and photos; heights of the parts estimated. xmas_boehler: the star of light on the green.
##   myriameterstein   photos, size estimated; seven metres north of its place, on the level ground beside the path.
##   heiligenhaus      plan from the survey, everything else after photos; steps down to the door left out.
##   weisser_turm, friedhof_heerdt, moschee   mesh with its photo textures, the door of the chapel after a photo; aerials and ladder of the tower guessed.
##   durchdringung, anker, handweiser, goldstapel, schutzsegel, amboss, radschlaeger, figuren   photos; places from the map, size estimated
##                     beside doors, bollards and people; which way the sail, the boys and the four figures look is a guess.
##   prinzenpark       places and size of the two basins from the aerial photo, flags and ball of water after descriptions, their size estimated.

const SITES := {
	auferstehung = {at = [51.23382, 6.7499], base = 33.98, far = true, reach = 29.0, tall = 45.8, clear = [[-11.3, -1.4, 1.5], [4.6, 7.0, 3.0], [6.3, 7.2, 3.0]]},
	eko_haus = {at = [51.23955, 6.7453], base = 37.0, far = false, reach = 62.0, tall = 14.6},
	brueckenschloss = {at = [51.23202, 6.76201], base = 38.4, far = true, reach = 14.0, tall = 30.2, plot = false, clear = [[0.6, 5.6, 2.5], [2.1, 0.4, 3.5], [3.0, -1.0, 3.0]]},
	philippus = {at = [51.24075, 6.72855], base = 34.3, far = true, reach = 38.0, tall = 41.2},
	maria_hilfe = {at = [51.24538, 6.72303], base = 34.95, far = false, reach = 27.0, tall = 20.4},
	heerdt_water_tower = {at = [51.225654, 6.708989], base = 36.1, far = true, reach = 8.0, tall = 28.6},
	boehler_tower = {at = [51.245242, 6.713172], base = 34.15, far = true, reach = 7.5, tall = 37.6},
	boehler_bunker = {at = [51.245561, 6.714142], base = 34.15, far = true, reach = 33.0, tall = 27.0},
	boehler_chimney = {at = [51.244514, 6.714568], base = 34.2, far = true, reach = 3.4, tall = 81.6},
	boehler_boilers = {at = [51.244471, 6.714858], base = 34.1, far = true, reach = 41.0, tall = 31.2},
	xmas_boehler = {bare = true, season = "christmas", at = [51.244951, 6.715281], base = 34.1, far = false, reach = 3.6, tall = 6.6, clear = [[0.0, 0.0, 3.0]]},
	myriameterstein = {bare = true, at = [51.252372, 6.751535], base = 34.46, far = false, reach = 0.7, tall = 1.25, clear = [[0.0, 0.0, 1.6]]},
	heiligenhaus = {at = [51.227195, 6.752707], base = 34.85, far = false, reach = 5.2, tall = 4.55, clear = [[0.0, 0.0, 4.2]]},
	prinzenpark = {bare = true, at = [51.237321, 6.733247], base = 34.7, far = false, reach = 79.0, tall = 7.4, clear = [[0.0, 0.0, 9.0], [-72.9, 11.6, 5.6]]},
	weisser_turm = {at = [51.229260, 6.716819], base = 35.5, far = true, reach = 4.2, tall = 37.6},
	friedhof_heerdt = {at = [51.235667, 6.719235], base = 36.47, far = false, reach = 18.6, tall = 11.0, clear = [[-11.3, 4.4, 3.0]]},
	moschee = {at = [51.242460, 6.722270], base = 33.9, far = false, reach = 18.5, tall = 20.6},
	durchdringung = {bare = true, at = [51.231096, 6.762807], base = 37.72, far = false, reach = 2.6, tall = 3.0, clear = [[0.0, 0.0, 2.5]]},
	anker = {bare = true, at = [51.230091, 6.725826], far = false, reach = 2.2, tall = 1.75},
	handweiser = {bare = true, at = [51.229090, 6.699801], far = false, reach = 1.1, tall = 2.7},
	goldstapel = {bare = true, at = [51.245359, 6.736389], far = false, reach = 2.0, tall = 5.0},
	schutzsegel = {bare = true, at = [51.247067, 6.727529], far = false, reach = 1.6, tall = 7.4},
	amboss = {bare = true, at = [51.239930, 6.732495], far = false, reach = 0.7, tall = 1.8},
	radschlaeger = {bare = true, at = [51.237291, 6.732006], base = 34.62, far = false, reach = 1.3, tall = 2.6, clear = [[0.0, 0.0, 1.6]]},
	radschlaeger_2 = {bare = true, at = [51.245171, 6.739636], base = 33.5, far = false, reach = 1.3, tall = 2.6, clear = [[0.0, 0.0, 1.6]]},
	figuren = {bare = true, at = [51.237544, 6.733367], far = false, reach = 2.4, tall = 2.3},
}

const PLAN := {
	auferstehung = {nave = [-28.8, -1.7, -24.9, -5.8, -20.8, -1.9, -5.3, -18.1, 11.6, -4.8, -5.5, 13.2, -11.6, 14.3], wing = [-5.4, 13.0, 12.5, -1.3, 19.0, 5.0, -0.2, 25.1, -4.4, 21.0, -0.9, 17.4]},
	eko_haus = {hall = [-26.0, -30.5, -7.2, -30.5, -7.2, 3.6, -26.0, 3.6], house = [-1.2, -15.7, 28.7, -15.7, 32.4, 0.6, 32.3, 6.9, 20.2, 6.9, 20.2, -5.4, -1.2, -5.4],
		bell = [-33.8, 13.0, -25.6, 13.0, -25.6, 22.5, -33.8, 22.5], school = [21.0, 21.4, 39.4, 21.4, 39.4, 54.0, 21.0, 54.0], gate = [6.4, 41.3, 11.4, 41.3, 11.4, 46.8, 6.4, 46.8]},
	philippus = {tent = [1.8, 1.3, 22.3, 0.6, 32.8, 18.4, 12.5, 19.1], tower = [12.7, -15.2, 14.9, -19.5, 19.1, -17.4, 16.9, -13.1]},
	maria_hilfe = {church = [-22.5, -12.4, -15.6, -11.6, 15.2, -6.7, 21.8, -0.4, 22.9, 4.0, 21.4, 10.4, 12.8, 15.9, -18.2, 14.1, -25.4, 13.6]},
	boehler_tower = {tower = [5.7, -0.35, 0.3, 5.65, -5.7, 0.35, -0.3, -5.65], porch = [5.0, 0.4, 6.8, 2.0, 2.7, 6.7, 0.9, 5.1]},
	boehler_bunker = {wing = [-32.1, -22.1, -23.0, -31.8, 1.3, -11.0, -8.8, -0.6], porch = [1.3, -11.0, 5.0, -7.9, 8.7, 0.8, 10.6, 4.1, 5.3, 10.1, 1.4, 6.6, -4.0, 5.0, -8.8, -0.6],
		cone = [6.8, 0.0, 4.8, 4.8, 0.0, 6.8, -4.8, 4.8, -6.8, 0.0, -4.8, -4.8, 0.0, -6.8, 4.8, -4.8]},
	boehler_boilers = {house = [14.8, -35.11, 33.37, -18.39, -14.8, 35.11, -33.37, 18.39, -7.68, -10.15, -9.91, -12.15, -4.83, -17.8, -2.6, -15.79]},
	boehler_chimney = {shaft = [3.1, 0.0, 0.0, 3.1, -3.1, 0.0, 0.0, -3.1]},
	heiligenhaus = {house = [-2.0, 0.9, -1.3, -2.1, 1.5, -1.5, 2.4, -0.5, 2.2, 1.0, 0.9, 1.6]},
	weisser_turm = {tower = [3.0, 0.0, 1.99, 2.39, -0.45, 3.4, -2.89, 2.39, -3.9, 0.0, -2.89, -2.49, -0.45, -3.5, 1.99, -2.49]},
	friedhof_heerdt = {hall = [-16.1, -9.7, -5.4, -12.4, 0.5, 11.3, -10.3, 13.9]},
	moschee = {house = [-2.5, -4.7, 14.2, 4.4, 7.5, 16.7, -9.2, 7.6], back = [9.3, 1.8, 11.6, -2.4, 16.5, 0.3, 14.2, 4.4]},
	heerdt_water_tower = {tower = [-0.7, -7.1, 5.5, -4.6, 1.5, 7.1, -5.0, 4.6]},
}

const SLATE := Color("565d73")
const PANE := Color("4b5f7d")
const FRAME := Color("f4efe4")
const NONE := Color(0, 0, 0, 0)


static func plans(id: String) -> Array:
	return (PLAN[id] as Dictionary).values().map(func(a: Array) -> PackedVector2Array: return Landmarks._points(a)) if PLAN.has(id) else []


# ---------------------------------------------------------------- small helpers

## A flat piece that looks towards `out`, whichever way its corners run.
static func _face(k: Landmarks.Kit, a: Vector3, b: Vector3, c: Vector3, e: Vector3, out: Vector3, col: Color, ink := true) -> void:
	if (b - a).cross(c - a).dot(out) + (c - a).cross(e - a).dot(out) < 0.0: k.quad(a, e, c, b, col, ink)
	else: k.quad(a, b, c, e, col, ink)


static func _v(p: Vector2, y: float) -> Vector3:
	return Vector3(p.x, y, p.y)


## A window with a frame, a transom and `n` panes side by side. p = middle of its lower edge.
static func _win(k: Landmarks.Kit, p: Vector3, out: Vector2, w: float, h: float, n := 2, frame := FRAME, arch := false, pane := PANE) -> void:
	if not k.fine: return
	k.sign_(p, out, w, h, frame, arch, 0.08, false)
	k.sign_(p + Vector3.UP * 0.12, out, w - 0.24, h - 0.24, pane, arch, 0.13, false)
	for i in range(1, n):
		var o := (float(i) / n - 0.5) * w
		k.sign_(p + Vector3(out.y, 0, -out.x) * o, out, 0.1, h - (w * 0.25 if arch else 0.0), frame, false, 0.17, false)
	if h > 1.7: k.sign_(p + Vector3.UP * h * 0.64, out, w, 0.1, frame, false, 0.17, false)


## Roof along d, the same on both sides: prof = [[metres from the ridge line, height], ...] from the eaves up.
static func _saddle(k: Landmarks.Kit, c: Vector2, d: Vector2, along: float, prof: Array, col: Color) -> void:
	var q := Vector2(-d.y, d.x)
	for e: float in [-1.0, 1.0]:
		for i in range(1, prof.size()):
			var a: Vector2 = c + q * e * float(prof[i - 1][0])
			var b: Vector2 = c + q * e * float(prof[i][0])
			_face(k, _v(a - d * along, prof[i - 1][1]), _v(a + d * along, prof[i - 1][1]), _v(b + d * along, prof[i][1]), _v(b - d * along, prof[i][1]), _v(q * e, 0.6), col)


# ---------------------------------------------------------------- Oberkassel

## The church at Arnulfstraße: dark clinker, green glazed tiles, gables with scrolls and an eight-sided tower.
static func _auferstehung(k: Landmarks.Kit) -> void:
	var brick := Color("64494a")
	var dark := brick.darkened(0.12)
	var green := Color("5b9b72")
	var pale := Color("d9ccb2")
	var gold := Color("e8b83c")
	var s := {wall = brick}
	var d := Vector2(0.69, -0.724)
	var q := Vector2(0.724, 0.69)
	var at := func(a: float, o: float) -> Vector2: return d * a + q * o
	# nave
	var mid: Vector2 = at.call(-4.7, -5.5)
	k.prism(Landmarks._rect(mid, d, 13.5, 10.7), -1.6, 11.8, s, NONE)
	k.prism(Landmarks._rect(mid, d, 13.7, 10.9), -1.6, 0.9, {wall = brick.darkened(0.25)}, NONE)
	var prof := [[11.2, 11.6], [9.0, 13.3], [7.2, 16.0], [5.6, 20.0], [4.3, 25.0], [3.6, 27.9], [2.0, 29.0], [0.0, 29.3]]
	_saddle(k, mid, d, 13.4, prof, green)
	for e: float in [-1.0, 1.0]:
		var o := q * e
		if k.fine:
			for i in 26:                       # rows of tiles
				var t := i / 26.0 * 5.0
				var j := int(t)
				var a: float = lerpf(prof[j][0], prof[j + 1][0], t - j)
				var y: float = lerpf(prof[j][1], prof[j + 1][1], t - j)
				k.bar(_v(mid - d * 13.3 + o * a, y + 0.05), _v(mid + d * 13.3 + o * a, y + 0.05), 0.09, 0.09, green.darkened(0.16), false)
			for i in 8:                        # little dormers in two rows
				var y: float = [18.0, 24.0][i >> 2]
				var a: float = [6.45, 4.6][i >> 2]
				var p: Vector2 = mid + d * (-6.4 + (i % 4) * 4.4) + o * a
				k.box(p - o * 0.3, o, 0.75, 0.5, y - 0.3, y + 1.0, pale)
				k.sign_(_v(p + o * 0.45, y - 0.1), o, 0.7, 1.0, PANE, true, 0.04, false)
		for i in 4 if e > 0.0 else 5:              # three tall lights under a waved lintel
			var p: Vector2 = mid + d * (-7.6 + i * 4.3) + o * 10.7
			if k.fine: k.box(p, o, 0.12, 1.6, 10.9, 11.5, pale, false)
			for j in 3: _win(k, _v(p + d * (j - 1) * 0.95, 7.4), o, 0.85, 3.5, 1, pale)
			if e < 0.0: _win(k, _v(p, 2.2), o, 1.6, 2.6, 2, pale)
	# both gables
	var half := [[11.0, -1.0], [11.0, 11.6], [10.3, 12.0], [10.2, 13.2], [9.5, 14.2], [8.5, 14.0], [7.7, 14.6], [7.2, 16.0], [7.2, 17.6], [6.5, 18.2], [6.4, 21.2], [6.2, 22.3], [5.3, 22.9], [4.6, 23.8], [4.1, 25.2], [4.05, 27.6], [3.3, 28.6], [2.0, 29.4], [0.0, 29.8]]
	for e: float in [-1.0, 1.0]:
		var o := d * e
		var p: Vector2 = mid + o * 13.95
		var r := PackedVector2Array()
		for h: Array in half: r.append(Vector2(h[0], h[1]))
		for i in range(half.size() - 2, -1, -1): r.append(Vector2(-half[i][0], half[i][1]))
		Landmarks._board(k, _v(p, 0.0), o, r, 0.6, brick)
		if not k.fine: continue
		var x := Vector2(o.y, -o.x)
		var up := func(g: float, y: float, out := 0.0) -> Vector3: return _v(p + x * g + o * out, y)
		for m: float in [-1.0, 1.0]:
			for i in range(2, half.size()):    # pale coping, thick at the scrolls
				var thick := 0.62 if i in [3, 4, 5, 6, 9, 10, 11, 12] else 0.3
				k.bar(up.call(m * float(half[i - 1][0]), half[i - 1][1], -0.25), up.call(m * float(half[i][0]), half[i][1], -0.25), 0.85, thick, pale if thick > 0.4 else dark, false)
			k.disc(up.call(m * 9.3, 12.9), o, 1.15, pale, 0.14)
			k.disc(up.call(m * 9.3, 12.9), o, 0.75, pale.darkened(0.18), 0.2)
			k.disc(up.call(m * 9.3, 12.9), o, 0.4, pale, 0.26)
			k.disc(up.call(m * 6.0, 22.0), o, 0.6, pale, 0.14)
		for i in 3:                            # three ladders of round discs
			var g := (i - 1) * 3.45
			k.sign_(up.call(g, 12.4), o, 1.75, 9.0, pale, false, 0.07, false)
			for j in 5:
				k.disc(up.call(g, 13.5 + j * 1.72), o, 0.72, dark.darkened(0.12), 0.13)
				k.disc(up.call(g, 13.5 + j * 1.72), o, 0.56, Color("4a4658"), 0.17)
		_win(k, up.call(0.0, 24.0), o, 0.8, 1.9, 1, pale)
		k.box(p + o * 0.05, x, 11.0, 0.14, 11.5, 11.85, pale, false)
		k.box(p + o * 0.05, x, 5.2, 0.12, 21.7, 21.95, pale, false)
		if e < 0.0:                            # the front at the forecourt with its two portals
			for g: float in [-3.6, 3.6]:
				k.sign_(up.call(g, 0.0), o, 3.4, 5.0, pale, false, 0.12, false)
				k.sign_(up.call(g, 4.2), o, 4.6, 1.5, pale, true, 0.2, false)
				k.sign_(up.call(g, 0.2), o, 1.9, 3.4, Color("5b3a30"), false, 0.26)
				k.sign_(up.call(g, 6.5), o, 1.5, 2.0, pale, true, 0.12, false)
				k.sign_(up.call(g, 6.7), o, 0.9, 1.4, PANE, true, 0.2, false)
			_win(k, up.call(0.0, 4.0), o, 1.0, 1.8, 1, pale)
			for g: float in [-8.6, 8.6]: _win(k, up.call(g, 7.2), o, 1.6, 1.8, 2, pale)
		else:
			for g: float in [-8.0, 8.0]: _win(k, up.call(g, 5.0), o, 1.2, 3.4, 1, pale)
	k.prism(Landmarks._rect(mid + d * 15.4, d, 1.6, 8.0), -1.6, 7.6, s, NONE)      # low rooms behind the choir
	_face(k, _v(mid + d * 17.3 - q * 8.4, 7.4), _v(mid + d * 17.3 + q * 8.4, 7.4), _v(mid + d * 13.9 + q * 7.4, 10.4), _v(mid + d * 13.9 - q * 7.4, 10.4), _v(d, 1.0), green)
	# stair house at the corner of the south aisle
	var stair: Vector2 = at.call(-16.2, 3.6)
	k.prism(Landmarks._rect(stair, d, 2.6, 2.7), -1.0, 12.4, s, NONE)
	k.peak(Landmarks._rect(stair, d, 2.95, 3.05), 12.3, _v(stair - q * 0.6, 16.0), green)
	for i in 3: _win(k, _v(stair + q * 2.7 + d * (i - 1) * 1.1, 9.8), q, 0.9, 1.7, 1, pale)
	for i in 3: _win(k, _v(stair - d * 2.6 + q * (i - 1) * 1.1, 9.8), -d, 0.9, 1.7, 1, pale)
	# the way over to the vicarage
	var link: Vector2 = at.call(-15.2, -19.0)
	k.prism(Landmarks._rect(link, d, 3.0, 3.2), -2.4, 11.6, s, NONE)
	k.peak(Landmarks._rect(link, d, 3.3, 3.5), 11.5, _v(link, 14.6), green)
	for i in 3: _win(k, _v(link - d * 3.0 + q * (i - 1) * 1.9, 5.6), -d, 1.2, 2.4, 2, pale)
	# low wing along the street with its arched gate
	var wing: Vector2 = at.call(-4.4, 15.4)
	k.gable(wing, d, 13.8, 1.75, -1.0, 4.5, 6.3, s, green, 1.0, 1.0, 0.35)
	for a: float in [-15.3, 6.4]:
		var c: Vector2 = at.call(a, 11.6)
		k.gable(c, q, 5.4, 3.1, -1.0, 4.5, 7.7, s, green, 3.0, 0.0 if a < 0.0 else 1.0, 0.35)
	for i in 9 if k.fine else 0:
		var p: Vector2 = at.call(-17.0 + i * 2.95, 17.15)
		if i in [4, 7]:
			k.sign_(_v(p, 0.0), q, 2.5, 3.6, pale, true, 0.1, false)
			k.sign_(_v(p, 0.0), q, 1.8, 3.2, Color("3c3440"), true, 0.17, false)
		else:
			for g: float in [-0.6, 0.6]: _win(k, _v(p + d * g, 2.3), q, 0.9, 1.4, 1, pale)
	# tower
	var t := Vector2(8.2, -3.25)
	var turn := deg_to_rad(21.5)
	k.turned(t, [[5.15, -1.0], [5.15, 1.0, brick.darkened(0.25)], [5.05, 1.05, pale], [5.05, 32.6, brick]], 8, Callable(), turn)
	for y: float in [7.0, 12.6, 22.1, 28.8] if k.fine else []: k.turned(t, [[5.05, y - 0.15], [5.2, y - 0.1, pale], [5.2, y + 0.2, pale], [5.05, y + 0.25, pale]], 8, Callable(), turn)
	k.turned(t, [[5.05, 32.4], [5.75, 33.2, pale], [5.75, 33.7, brick], [3.8, 33.75, SLATE]], 8, Callable(), turn)
	k.turned(t, [[3.85, 33.4], [3.85, 38.0, brick], [4.2, 38.15, pale], [4.2, 38.5, pale], [3.6, 39.2, Color("8f9096")], [3.35, 40.2, Color("8f9096")], [3.0, 41.8, Color("8f9096")], [2.1, 43.2, Color("8f9096")], [0.3, 43.9, Color("8f9096")]], 8, Callable(), turn)
	for i in 8 if k.fine else 0:
		var o := Vector2.from_angle(turn + PI / 8 + i * PI / 4)
		var x := Vector2(o.y, -o.x)
		var wall := cos(PI / 8)
		var p := t + o * 5.05 * wall
		k.sign_(_v(t + o * 3.85 * wall, 34.2), o, 2.0, 3.4, pale, false, 0.08, false)
		k.sign_(_v(t + o * 3.85 * wall, 34.4), o, 1.5, 3.0, Color("5c5a5e"), false, 0.14, false)
		for y: float in [35.0, 35.7, 36.4]: k.sign_(_v(t + o * 3.85 * wall, y), o, 1.5, 0.14, pale.darkened(0.3), false, 0.2, false)
		k.bar(_v(t + (o * wall + x * sin(PI / 8)) * 5.65, 34.7), _v(t + (o * wall - x * sin(PI / 8)) * 5.65, 34.7), 0.07, 0.07, SLATE, false)       # railing
		for j in 6: k.bar(_v(t + (o * wall + x * sin(PI / 8) * (j / 3.0 - 1.0)) * 5.65, 33.7), _v(t + (o * wall + x * sin(PI / 8) * (j / 3.0 - 1.0)) * 5.65, 34.7), 0.05, 0.05, SLATE, false)
		if i % 2 == 0:                       # the clocks are gold studs and hands on the bare brick
			var c := _v(p + o * 0.12, 31.0)
			for j in 12: k.disc(c + (_v(x, 0) * cos(j * PI / 6) + Vector3.UP * sin(j * PI / 6)) * 1.35, o, 0.13, gold, 0.02)
			k.bar(c, c + _v(x, 0) * 0.65 + Vector3.UP * 0.35, 0.16, 0.08, gold, false)
			k.bar(c, c - _v(x, 0) * 0.45 + Vector3.UP * 1.0, 0.12, 0.08, gold, false)
			_win(k, _v(p, 24.6), o, 0.8, 1.7, 1, pale)
		else:
			_win(k, _v(p, 30.2), o, 0.7, 1.5, 1, pale)
			_win(k, _v(p, 15.8), o, 0.8, 1.8, 1, pale)
		_win(k, _v(p, 8.0), o, 1.1, 3.0, 1, pale)
		if i % 2 == 0: _win(k, _v(p, 2.6), o, 1.1, 2.8, 1, pale)
	k.cross_(Vector3(t.x, 43.8, t.y), 2.0, q)


## The sandstone house at the bridge head, called the little castle: arcade, balustrade, slate gable and corner tower.
## Built in metres from 51.2318, 6.7618 and moved, so that the numbers are those of the survey's slices.
static func _brueckenschloss(k: Landmarks.Kit) -> void:
	var o := Landmarks.to_city(51.2318, 6.7618) - Landmarks.to_city(SITES.brueckenschloss.at[0], SITES.brueckenschloss.at[1])
	var stone := Color("cdb790")
	var pale := Color("e6d2a8")
	var slate := Color("4b5063")
	var s := {wall = stone}
	var S := Vector2(0, 1)
	var E := Vector2(1, 0)
	var south := func(x: float, y: float) -> Vector3: return Vector3(o.x + x, y, o.y - 19.6)
	# the block
	k.prism(PackedVector2Array([o + Vector2(5.1, -19.6), o + Vector2(5.1, -24.8), o + Vector2(12.9, -24.8), o + Vector2(12.9, -29.8), o + Vector2(23.3, -29.8), o + Vector2(23.3, -19.6)]), -2.6, 15.4, s, slate)
	k.prism(Landmarks._rect(o + Vector2(11.4, -19.1), E, 3.4, 0.6), 7.4, 15.4, s, slate)            # the shallow bay
	for x: float in [8.6, 10.5, 12.4, 14.2] if k.fine else []: k.bar(_v(o + Vector2(x, -19.7), 6.5), _v(o + Vector2(x, -18.6), 7.3), 0.4, 0.5, pale, false)
	# roof storey: slate mansard with the curved gable
	k.skin(Landmarks._rect(o + Vector2(12.0, -22.2), E, 6.9, 2.9), 15.4, Landmarks._rect(o + Vector2(12.0, -22.6), E, 6.8, 1.0), 22.3, slate)
	k.flat(Landmarks._rect(o + Vector2(12.0, -22.6), E, 6.8, 1.0), 22.3, slate)
	k.skin(Landmarks._rect(o + Vector2(18.1, -25.6), S, 4.4, 5.3), 15.4, Landmarks._rect(o + Vector2(18.1, -25.8), S, 2.0, 2.6), 22.3, slate)
	k.flat(Landmarks._rect(o + Vector2(18.1, -25.8), S, 2.0, 2.6), 22.3, slate)
	var g := PackedVector2Array()
	var half := [[3.45, 15.3], [3.45, 17.0], [3.0, 18.6], [2.3, 19.4], [1.75, 20.4], [1.55, 21.6], [1.0, 22.5], [0.0, 22.9]]
	for h: Array in half: g.append(Vector2(h[0], h[1]))
	for i in range(half.size() - 2, -1, -1): g.append(Vector2(-half[i][0], half[i][1]))
	Landmarks._board(k, _v(o + Vector2(11.4, -18.4), 0.0), S, g, 3.2, slate)
	for i in 4: _win(k, _v(o + Vector2(9.9 + i * 0.75 + (0.5 if i > 1 else 0.0), -18.4), 16.6), S, 0.55, 1.6, 1)
	_win(k, _v(o + Vector2(11.4, -18.4), 20.0), S, 0.8, 1.5, 1)
	k.box(o + Vector2(16.7, -18.9), E, 1.7, 0.6, 15.0, 15.6, pale, false)
	for x: float in [6.6, 16.0, 17.6]:             # three-cornered dormers
		var p: Vector2 = o + Vector2(x, -20.0)
		k.tri(_v(p + Vector2(-0.8, 0), 17.8), _v(p + Vector2(0.8, 0), 17.8), _v(p, 19.6), FRAME, false)
		if k.fine: k.tri(_v(p + Vector2(-0.5, 0.06), 17.95), _v(p + Vector2(0.5, 0.06), 17.95), _v(p + Vector2(0, 0.06), 19.1), PANE, false)
		for e: float in [-1.0, 1.0]: _face(k, _v(p + Vector2(e * 0.9, 0.2), 17.7), _v(p + Vector2(0, 0.2), 19.8), _v(p + Vector2(0, -1.8), 19.8), _v(p + Vector2(e * 0.9, -1.8), 17.7), Vector3(e, 0.8, 0), slate, false)
	# windows of the front
	for y: float in [8.1, 11.7]:
		_win(k, south.call(7.0, y), S, 1.0, 2.3, 1)
		for x: float in [10.0, 11.3, 13.4]: _win(k, _v(o + Vector2(x, -18.5), y), S, 1.15, 2.3, 1)
		for x: float in [16.1, 17.2]: _win(k, south.call(x, y), S, 0.95, 2.3, 1)
	for x: float in [7.0, 9.4, 12.0, 14.6, 17.0]: _win(k, south.call(x, 4.7), S, 1.1, 2.1, 2)
	_win(k, south.call(6.7, 0.6), S, 2.0, 2.2, 3)
	# arcade with the balustrade on it
	var p0 := o + Vector2(9.0, -16.7)
	var p1 := o + Vector2(19.0, -16.7)
	k.prism(PackedVector2Array([p0, o + Vector2(9.0, -19.6), o + Vector2(19.0, -19.6), p1]), 3.5, 4.0, {wall = pale}, pale)
	k.prism(PackedVector2Array([p0 + Vector2(0.4, -0.7), o + Vector2(9.4, -19.6), o + Vector2(18.6, -19.6), p1 + Vector2(-0.4, -0.7)]), -1.0, 3.5, {wall = Color("4d4038")}, NONE)
	var ways := [[p0, p1, 3], [p1, o + Vector2(19.0, -19.5), 1], [o + Vector2(9.0, -19.5), p0, 1]]
	for w: Array in ways:
		var a: Vector2 = w[0]
		var b: Vector2 = w[1]
		var n: int = w[2]
		var x := (b - a).normalized()
		var out := Vector2(-x.y, x.x)
		var each := a.distance_to(b) / n
		for i in n:                                 # round arches: a board with the opening cut out of it
			var m := a + x * (i + 0.5) * each
			var r := PackedVector2Array([Vector2(-each / 2, 3.6), Vector2(-each / 2, -1.0), Vector2(-each / 2 + 0.38, -1.0)])
			var wide := each / 2 - 0.38
			for j in 9: r.append(Vector2(-cos(j * PI / 8) * wide, 3.1 - wide * 0.82 + sin(j * PI / 8) * wide * 0.82))
			r.append_array([Vector2(each / 2 - 0.38, -1.0), Vector2(each / 2, -1.0), Vector2(each / 2, 3.6)])
			Landmarks._board(k, _v(m, 0.0), out, r, 0.45, stone)
		k.bar(_v(a, 5.0), _v(b, 5.0), 0.34, 0.16, pale, false)
		for i in int(a.distance_to(b) / 0.42) if k.fine else 0:
			var m := a + x * (i + 0.5) * 0.42
			k.box(m, x, 0.09, 0.09, 4.0, 4.95, pale, false)
		for m: Vector2 in [a, b]: k.box(m, x, 0.22, 0.22, 3.9, 5.15, pale, false)
	# river side
	for y: float in [4.7, 8.1, 11.7]:
		for z: float in [-24.8, -27.6]: _win(k, _v(o + Vector2(23.3, z), y), E, 1.1, 2.2, 2)
	k.box(o + Vector2(23.8, -21.6), S, 1.7, 1.0, 2.8, 7.0, Color("cfd3d2"))                      # glazed oriel
	for z: float in [-22.6, -21.6, -20.6]: _win(k, _v(o + Vector2(24.8, z), 3.6), E, 0.85, 3.0, 1)
	k.sign_(_v(o + Vector2(23.3, -27.0), -0.6), E, 2.2, 3.1, Color("4d4038"), true)
	# corner tower
	var t := o + Vector2(20.95, -21.75)
	k.prism(Landmarks._rect(t, E, 2.8, 2.85), -2.0, 19.6, s, NONE)
	if k.fine:
		Landmarks._stones(k, Landmarks._rect(t, E, 2.8, 2.85), 0.2, 19.0, stone, 0.5, 11)
		k.box(t, E, 2.95, 3.0, 18.2, 18.6, pale, false)
		for i in 7:
			for f: Array in [[S, E], [E, S]]: k.box(t + (f[0] as Vector2) * 2.9 + (f[1] as Vector2) * (i - 3) * 0.85, E, 0.13, 0.13, 18.9, 19.6, pale, false)
	for f: Vector2 in [S, E]:
		var p := t + f * 2.83
		k.sign_(_v(p, -0.4), f, 3.2, 3.9, pale, true, 0.08, false)
		k.sign_(_v(p, -0.3), f, 2.5, 3.4, Color("3a3d45"), true, 0.15, false)
		if f == S: _win(k, _v(p, 4.4), f, 2.0, 2.5, 3)
		for y: float in [8.1, 11.7]: _win(k, _v(p, y), f, 1.4, 2.4, 2)
		for i in 3: _win(k, _v(p + Vector2(f.y, f.x) * (i - 1) * 0.75, 15.4), f, 0.6, 1.6, 1, pale)
	k.prism(Landmarks._rect(t, E, 3.05, 3.1), 19.6, 22.6, {wall = slate}, NONE)
	for i in 4:
		var f := E.rotated(i * PI / 2)
		for j in 3: _win(k, _v(t + f * 3.05 + Vector2(-f.y, f.x) * (j - 1) * 1.15, 20.7), f, 0.85, 1.0, 1)
	k.skin(Landmarks._rect(t, E, 3.7, 3.75), 22.5, Landmarks._rect(t, E, 2.2, 2.2), 24.6, slate.lightened(0.05))
	k.peak(Landmarks._rect(t, E, 2.2, 2.2), 24.6, _v(t, 28.2), slate.lightened(0.05))
	k.flat_down(Landmarks._rect(t, E, 3.7, 3.75), 22.5, slate)
	k.turned(t, [[0.05, 28.0], [0.3, 28.4, Color("8a7a4a")], [0.3, 28.7, Color("8a7a4a")], [0.05, 29.0, Color("8a7a4a")]], 8)
	k.bar(_v(t, 28.9), _v(t, 30.1), 0.06, 0.06, slate, false)
	if k.fine:                                      # the cock on top
		Landmarks._board(k, _v(t + Vector2(0, 0.03), 29.4), S, PackedVector2Array([Vector2(-0.6, 0.15), Vector2(-0.2, 0.0), Vector2(0.25, 0.1), Vector2(0.55, 0.62), Vector2(0.25, 0.5), Vector2(-0.2, 0.3), Vector2(-0.65, 0.75)]), 0.06, Color("8a7a4a"))


# ---------------------------------------------------------------- Niederkassel

const TILE := Color("6a7079")
const WOOD := Color("54392f")
const PLASTER := Color("f3f0e8")


## A Japanese hip-and-gable roof: a skirt all round, a steep saddle on it, corners that turn up.
## skirt = [[half along, half across, height], ...] from the eaves to the foot of the gable, upper = [[half across, height], ...] from there to the ridge.
static func _irimoya(k: Landmarks.Kit, c: Vector2, d: Vector2, skirt: Array, upper: Array, lift: float) -> void:
	var q := Vector2(-d.y, d.x)
	for i in range(1, skirt.size()):
		var a: Array = skirt[i - 1]
		var b: Array = skirt[i]
		for f in 4:
			var o: Vector2 = [d, q, -d, -q][f]
			var x := Vector2(-o.y, o.x)
			var la: float = a[f % 2]
			var wa: float = a[1 - f % 2]
			var lb: float = b[f % 2]
			var wb: float = b[1 - f % 2]
			var ts := [-1.0, -0.72, 0.72, 1.0] if i == 1 else [-1.0, 1.0]
			for j in range(1, ts.size()):
				var t0: float = ts[j - 1]
				var t1: float = ts[j]
				var y0: float = a[2] + (lift if i == 1 and absf(t0) == 1.0 else 0.0)
				var y1: float = a[2] + (lift if i == 1 and absf(t1) == 1.0 else 0.0)
				_face(k, _v(c + o * la + x * wa * t0, y0), _v(c + o * la + x * wa * t1, y1), _v(c + o * lb + x * wb * t1, b[2]), _v(c + o * lb + x * wb * t0, b[2]), _v(o, 1.0), TILE)
			if k.fine:                         # rows of round tiles
				var n := int(wa * 2.0 / 0.9)
				for j in n + 1:
					var t := j * 2.0 / n - 1.0
					var up := lift * clampf((absf(t) - 0.72) / 0.28, 0.0, 1.0) if i == 1 else 0.0
					k.bar(_v(c + o * la + x * wa * t, a[2] + up + 0.03), _v(c + o * lb + x * wb * t, b[2] + 0.03), 0.13, 0.1, TILE.darkened(0.18), false)
	var top: Array = skirt[-1]
	var long: float = top[0] + 0.45
	_saddle(k, c, d, long, [[top[1], top[2]]] + upper, TILE)
	for e: float in [-1.0, 1.0]:
		var o := d * e
		for i in upper.size():                      # the gable: white with dark boards and a gold flower
			var y0: float = top[2] if i == 0 else upper[i - 1][1]
			var w0: float = top[1] if i == 0 else upper[i - 1][0]
			var m := c + o * (long - 0.55)
			_face(k, _v(m - q * w0, y0 - 0.12), _v(m + q * w0, y0 - 0.12), _v(m + q * float(upper[i][0]), upper[i][1] - 0.12), _v(m - q * float(upper[i][0]), upper[i][1] - 0.12), _v(o, 0.0), PLASTER)
			if k.fine:
				for f: float in [-1.0, 1.0]: k.bar(_v(c + o * long + q * f * w0, y0 - 0.1), _v(c + o * long + q * f * float(upper[i][0]), upper[i][1] - 0.1), 0.18, 0.42, WOOD, false)
		if k.fine:
			var peak: float = upper[-1][1]
			k.disc(_v(c + o * long, peak - 0.75), o, 0.22 + top[1] * 0.04, Color("e8b83c"), 0.1)
			k.box(c + o * (long - 0.5), o, 0.06, 0.12, top[2], peak - 0.4, WOOD, false)
			k.box(c + o * (long - 0.5), q, top[1] * 0.55, 0.06, lerpf(top[2], peak, 0.3), lerpf(top[2], peak, 0.3) + 0.2, WOOD, false)
			k.box(c + o * (long + 0.05), o, 0.18, 0.28, peak - 0.1, peak + 0.75, TILE.darkened(0.3), false)
	k.box(c, d, long, 0.17, upper[-1][1] - 0.1, upper[-1][1] + 0.35, TILE.darkened(0.3))
	k.flat_down(Landmarks._rect(c, d, skirt[0][0], skirt[0][1]), skirt[0][2], WOOD)
	if k.fine: k.box(c, d, float(skirt[0][0]) - 0.35, float(skirt[0][1]) - 0.35, float(skirt[0][2]) - 0.28, float(skirt[0][2]) - 0.02, WOOD.lightened(0.12), false)


## White walls between dark posts, a band of windows if `glass`.
static func _timbered(k: Landmarks.Kit, r: PackedVector2Array, y0: float, y1: float, step: float, glass := true) -> void:
	k.prism(r, y0, y1, {wall = PLASTER}, NONE)
	if not k.fine: return
	for i in r.size():
		var a := r[i]
		var b := r[(i + 1) % r.size()]
		var x := (b - a).normalized()
		var o := Vector2(x.y, -x.x)
		var n := maxi(1, roundi(a.distance_to(b) / step))
		for j in n + 1: k.box(a.lerp(b, float(j) / n), x, 0.1, 0.1, y0, y1, WOOD, false)
		k.box((a + b) / 2, x, a.distance_to(b) / 2, 0.08, y1 - 0.35, y1 - 0.15, WOOD, false)
		if glass:
			for j in n:
				var p := a.lerp(b, (j + 0.5) / n)
				var w := a.distance_to(b) / n - 0.4
				k.sign_(_v(p, y0 + (y1 - y0) * 0.38), o, w, (y1 - y0) * 0.42, Color("7f97a6"), false, 0.06, false)
				for m in 3: k.sign_(_v(p + x * w * (m - 1) * 0.33, y0 + (y1 - y0) * 0.38), o, 0.06, (y1 - y0) * 0.42, WOOD, false, 0.09, false)


static func _lantern(k: Landmarks.Kit, p: Vector2, y: float, h: float) -> void:
	var grey := Color("a9aaa4")
	k.turned(p, [[0.36 * h, y], [0.32 * h, y + 0.12 * h, grey], [0.12 * h, y + 0.18 * h, grey], [0.12 * h, y + 0.5 * h, grey], [0.28 * h, y + 0.58 * h, grey], [0.18 * h, y + 0.6 * h, grey], [0.18 * h, y + 0.76 * h, grey.darkened(0.3)], [0.4 * h, y + 0.78 * h, grey], [0.1 * h, y + 0.92 * h, grey], [0.12 * h, y + 0.96 * h, grey], [0.01, y + 1.05 * h, grey]], 6 if k.fine else 4)


## The house of Japanese culture: temple, bell tower, gate, tea pavilion, meeting house and kindergarten round the garden.
static func _eko_haus(k: Landmarks.Kit) -> void:
	var E := Vector2(1, 0)
	var S := Vector2(0, 1)
	var granite := Color("c9c8c2")
	# temple hall with the choir behind it and the porch over the steps
	var hall := Vector2(-16.55, -11.2)
	k.prism(Landmarks._rect(hall + Vector2(0, -0.6), E, 7.7, 9.6), -2.8, 1.0, {wall = granite}, granite)
	k.prism(Landmarks._rect(Vector2(-16.7, -25.0), E, 5.6, 4.6), -2.8, 1.0, {wall = granite}, granite)
	_timbered(k, Landmarks._rect(hall + Vector2(0, -0.9), E, 6.5, 7.9), 1.0, 6.3, 2.17)
	_timbered(k, Landmarks._rect(Vector2(-16.7, -24.6), E, 4.8, 4.0), 1.0, 6.3, 2.4, false)
	_irimoya(k, Vector2(-16.65, -23.4), S, [[6.6, 6.2, 6.35], [5.4, 4.6, 7.2]], [[2.2, 8.9], [0.0, 10.7]], 0.3)
	_irimoya(k, hall, E, [[9.25, 11.5, 6.4], [7.7, 9.9, 7.1], [5.9, 7.7, 8.3]], [[5.9, 9.6], [3.0, 12.0], [0.0, 14.1]], 0.5)
	var eave := 5.2
	for x: float in [-20.6, -12.5]:                  # porch posts
		k.box(Vector2(x, 2.2), E, 0.2, 0.2, -0.1, eave, WOOD)
		k.box(Vector2(x, 2.2), E, 0.4, 0.4, -0.2, 0.2, granite, false)
	for j in 2: _face(k, _v(Vector2(-21.3 + j * 9.3, 3.5), 4.75 + 0.02 * j), _v(Vector2(-12.0 - j * 9.3, 3.5), 4.75), _v(Vector2(-12.0 - j * 9.3, -1.5), 7.2), _v(Vector2(-21.3 + j * 9.3, -1.5), 7.2), Vector3(0, 1 - j * 2, 0.2), [TILE, WOOD][j])
	for i in 5: k.box(Vector2(-16.55, -1.0 + i * 0.42), E, 3.4, 0.24, -0.4, 0.85 - i * 0.2, granite, false)
	if k.fine:
		for i in 11: k.bar(_v(Vector2(-21.2 + i * 0.93, 3.5), 4.82), _v(Vector2(-21.2 + i * 0.93, -1.5), 7.25), 0.13, 0.1, TILE.darkened(0.18), false)
		for x: float in [-18.4, -14.7]: k.sign_(Vector3(x, 1.05, -4.18), S, 3.4, 3.4, Color("8a6a4c"), false, 0.1)
		k.box(Vector2(-16.55, 2.2), E, 4.3, 0.16, 4.5, 4.85, WOOD, false)
		for e: float in [-1.0, 1.0]:               # veranda with its rail
			k.box(hall + Vector2(e * 7.4, -0.6), S, 9.5, 0.05, 1.75, 1.85, WOOD, false)
			for j in 8: k.box(hall + Vector2(e * 7.4, -9.9 + j * 2.66), S, 0.07, 0.07, 1.0, 1.95, WOOD, false)
			for j in 2: _lantern(k, Vector2(-16.55 + e * 4.6, 6.0 + j * 5.0), 0.0, 1.9)
	# bell tower on a wall of rough stones
	var bell := Vector2(-29.2, 18.7)
	k.skin(Landmarks._rect(bell, E, 5.2, 5.2), -2.8, Landmarks._rect(bell, E, 4.3, 4.4), 0.05, Color("9a9da3"))
	k.flat(Landmarks._rect(bell, E, 4.3, 4.4), 0.05, Color("8fb865"))
	if k.fine: Landmarks._stones(k, Landmarks._rect(bell, E, 5.0, 5.0), -2.4, -0.4, Color("9a9da3"), 1.1, 21)
	k.skin(Landmarks._rect(bell, E, 3.45, 3.45), 0.0, Landmarks._rect(bell, E, 3.1, 3.1), 1.2, granite)
	k.flat(Landmarks._rect(bell, E, 3.1, 3.1), 1.2, granite)
	for i in 6: k.box(Vector2(bell.x, 15.5 - i * 0.32), E, 0.9, 0.2, -0.1, 1.05 - i * 0.18, granite, false)
	for e: float in [-1.0, 1.0]:
		for f: float in [-1.0, 1.0]: k.bar(_v(bell + Vector2(e, f) * 2.2, 1.2), _v(bell + Vector2(e, f) * 1.9, 5.4), 0.34, 0.34, Color("6f6a68"))
		if k.fine:
			k.bar(_v(Vector2(bell.x + e * 0.95, 13.7), 0.85), _v(Vector2(bell.x + e * 0.95, 15.7), 2.0), 0.1, 0.1, Color("70495a"), false)
			for y: float in [2.0, 2.9, 4.7]:
				k.box(bell + Vector2(e * 2.05, 0), S, 2.1, 0.08, y, y + 0.22, Color("6f6a68"), false)
				k.box(bell + Vector2(0, e * 2.05), E, 2.1, 0.08, y + (1.9 if y < 2.5 and e < 0.0 else 0.0), y + 0.22 + (1.9 if y < 2.5 and e < 0.0 else 0.0), Color("6f6a68"), false)
	k.turned(bell, [[0.55, 3.0], [0.55, 3.2, Color("3f5148")], [0.48, 4.3, Color("3f5148")], [0.1, 4.7, Color("3f5148")]], 12)
	_irimoya(k, bell, E, [[3.6, 3.75, 5.5], [2.6, 2.5, 6.4]], [[1.2, 7.2], [0.0, 8.35]], 0.35)
	# meeting house: one storey, white and dark brown, low grey roofs
	for h: Array in [[Vector2(12.0, -10.5), E, 13.2, 5.1, 4.4], [Vector2(24.4, -9.4), S, 6.2, 4.2, 5.0], [Vector2(26.3, 1.9), S, 4.9, 6.0, 4.6]]:
		var d: Vector2 = h[1]
		_timbered(k, Landmarks._rect(h[0], d, h[2], h[3]), -2.8, 2.2, 2.4)
		k.gable(h[0], d, float(h[2]) + 0.6, float(h[3]) + 0.6, 2.0, 2.3, h[4], {wall = Color("8d8278")}, TILE, 0.0, 0.0, 0.35)
		if k.fine: k.box(h[0], d, float(h[2]) + 0.9, 0.16, float(h[4]) - 0.05, float(h[4]) + 0.2, TILE.darkened(0.3), false)
	_timbered(k, Landmarks._rect(Vector2(18.0, -23.6), S, 5.6, 3.8), -2.8, 1.6, 2.6, false)
	k.gable(Vector2(18.0, -23.6), S, 5.9, 4.2, 1.5, 1.7, 3.0, {wall = PLASTER}, Color("8a5a48"))
	# kindergarten and library
	_timbered(k, Landmarks._rect(Vector2(30.3, 37.6), S, 15.6, 8.9), -3.0, 0.1, 3.1)
	k.skin(Landmarks._rect(Vector2(30.3, 37.6), S, 16.6, 9.8), 0.0, Landmarks._rect(Vector2(30.9, 37.6), S, 14.0, 4.6), 2.0, TILE)
	_timbered(k, Landmarks._rect(Vector2(30.9, 37.6), S, 13.6, 4.5), 1.6, 3.6, 2.7)
	k.gable(Vector2(30.9, 37.6), S, 14.2, 5.2, 3.5, 3.7, 6.1, {wall = Color("8d8278")}, TILE, 0.0, 0.0, 0.35)
	# the gate to the garden: dark posts, white side walls, a tiled roof along the wall
	var gate := Vector2(8.9, 44.0)
	for e: float in [-1.0, 1.0]:
		k.box(gate + Vector2(0, e * 1.65), E, 0.24, 0.24, -2.9, 0.5, Color("6d4a38"))
		k.box(gate + Vector2(-1.4, e * 1.65), E, 0.16, 0.16, -2.9, 0.4, Color("6d4a38"))
		k.box(gate + Vector2(0, e * 2.55), S, 0.7, 0.12, -2.9, -0.4, PLASTER)
		k.box(gate + Vector2(0, e * 2.55), S, 0.8, 0.3, -0.45, -0.25, TILE)
		if k.fine: k.box(gate + Vector2(-0.75, e * 1.45), E, 0.65, 0.06, -2.7, -0.2, Color("8a6146"))      # open doors
	k.box(gate, S, 2.1, 0.2, 0.0, 0.35, WOOD)
	k.box(gate, S, 2.4, 0.12, 0.5, 0.7, WOOD, false)
	_saddle(k, gate, S, 2.7, [[2.0, 0.55], [1.1, 1.15], [0.0, 2.3]], TILE)
	k.box(gate, S, 2.7, 0.16, 2.2, 2.65, TILE.darkened(0.3))
	k.flat_down(Landmarks._rect(gate, S, 2.7, 2.0), 0.55, WOOD)
	if k.fine:
		for e: float in [-1.0, 1.0]:
			for i in 9:
				var z := gate.y - 2.6 + i * 0.65
				k.bar(Vector3(gate.x + e * 2.0, 0.6, z), Vector3(gate.x + e * 1.1, 1.2, z), 0.13, 0.1, TILE.darkened(0.18), false)
				k.bar(Vector3(gate.x + e * 1.1, 1.2, z), Vector3(gate.x, 2.35, z), 0.13, 0.1, TILE.darkened(0.18), false)
	# a small resting place at the end of the path
	var rest := Vector2(-30.7, 44.0)
	for c: Vector2 in Landmarks._rect(rest, E, 1.2, 1.3): k.box(c, E, 0.09, 0.09, -3.0, -0.8, WOOD)
	k.peak(Landmarks._rect(rest, E, 1.9, 2.0), -0.85, _v(rest, 0.1), TILE)
	k.flat_down(Landmarks._rect(rest, E, 1.9, 2.0), -0.85, WOOD)
	_lantern(k, Vector2(-26.0, 41.0), -2.7, 1.7)


# ---------------------------------------------------------------- Lörick and Heerdt

## Philippuskirche in Lörick: a tent of copper sheet over brick corners, and a slim brick tower.
static func _philippus(k: Landmarks.Kit) -> void:
	var brick := Color("9a5a4a")
	var copper := Color("a9c4a6")
	var concrete := Color("d9d6cb")
	var a := Vector2(1.8, 1.3)
	var b := Vector2(22.3, 0.6)
	var c := Vector2(32.8, 18.4)
	var d := Vector2(12.5, 19.1)
	var high := 12.0
	var low := {a: 3.2, c: 4.4}
	for w: Array in [[a, b], [c, b], [c, d], [a, d]]:       # walls rise from the low corners to the ridge
		var p: Vector2 = w[0]
		var r: Vector2 = w[1]
		var y0: float = low[p]
		var x := (r - p).normalized()
		var o := Vector2(x.y, -x.x)
		if o.dot((p + r) / 2 - Vector2(17.3, 9.85)) < 0.0: o = -o
		var at := func(t: float, y: float, out := 0.0) -> Vector3: return _v(p.lerp(r, t) + o * out, y)
		_face(k, at.call(0.0, -0.4), at.call(1.0, -0.4), at.call(1.0, high), at.call(0.0, y0), _v(o, 0), brick)
		if k.fine:                               # glass under the slope, in concrete ribs
			for i in 7:
				var t0 := 0.24 + i * 0.07
				var t1 := t0 + 0.062
				_face(k, at.call(t0, 3.5, 0.08), at.call(t1, 3.5, 0.08), at.call(t1, lerpf(y0, high, t1) - 0.5, 0.08), at.call(t0, lerpf(y0, high, t0) - 0.5, 0.08), _v(o, 0), PANE, false)
			_face(k, at.call(0.0, y0 - 0.35, 0.12), at.call(1.0, high - 0.35, 0.12), at.call(1.0, high + 0.05, 0.12), at.call(0.0, y0 + 0.05, 0.12), _v(o, 0), concrete, false)
	var grow := func(p: Vector2) -> Vector2: return p + (p - Vector2(17.3, 9.85)).normalized() * 0.5
	for p: Vector2 in [a, c]:
		var m: Vector2 = grow.call(p)
		var u: Vector2 = grow.call(b)
		var v: Vector2 = grow.call(d)
		if (_v(u, high) - _v(m, low[p])).cross(_v(v, high) - _v(m, low[p])).y > 0.0: k.tri(_v(m, low[p]), _v(u, high), _v(v, high), copper)
		else: k.tri(_v(m, low[p]), _v(v, high), _v(u, high), copper)
		for i: int in (range(1, 9) if k.fine else []):              # seams of the sheets
			var t := i / 9.0
			k.bar(_v(m, low[p]).lerp(_v(u, high), t) + Vector3.UP * 0.05, _v(v, high).lerp(_v(u, high), t) + Vector3.UP * 0.05, 0.07, 0.07, copper.darkened(0.12), false)
	k.bar(_v(grow.call(b), high + 0.02), _v(grow.call(d), high + 0.02), 0.4, 0.2, concrete, false)
	# tower: brick corners, a slot of concrete slats in every side
	var t := Vector2(15.9, -16.3)
	var f := Vector2(2.2, -4.3).normalized()
	k.box(t, f, 1.95, 1.95, -0.4, 37.0, concrete)
	for e: Vector2 in Landmarks._rect(t, f, 1.5, 1.5): k.box(e, f, 0.9, 0.9, -0.4, 37.4, brick.darkened(0.12))
	for i in 4:
		var o := f.rotated(i * PI / 2)
		var x := Vector2(-o.y, o.x)
		for j in 7 if k.fine else 0:
			k.sign_(_v(t + o * 1.95, 5.6 + j * 4.7), o, 1.1, 2.0, Color("3a3d45"), false, 0.05, false)
			k.bar(_v(t + o * 2.0 - x * 0.55, 6.2 + j * 4.7), _v(t + o * 2.0 + x * 0.55, 7.2 + j * 4.7), 0.1, 0.3, concrete, false)
		var l := _v(t + o * 2.55 - x * 2.55, 37.2)
		var r := _v(t + o * 2.55 + x * 2.55, 37.2)
		var g := _v(t + o * 2.55, 38.3)
		if (r - l).cross(g - l).dot(_v(o, 0)) > 0.0: k.tri(l, r, g, concrete)
		else: k.tri(l, g, r, concrete)
		var top := _v(t, 38.6)
		k.tri(l, top, g, copper) if (top - l).cross(g - l).y > 0.0 else k.tri(l, g, top, copper)
		k.tri(r, top, g, copper) if (top - r).cross(g - r).y > 0.0 else k.tri(r, g, top, copper)
	k.bar(_v(t, 38.4), _v(t, 41.2), 0.13, 0.13, SLATE, false)
	k.bar(_v(t - f * 0.6, 40.3), _v(t + f * 0.6, 40.3), 0.13, 0.13, SLATE, false)


## St. Maria, Hilfe der Christen in Oberlörick: one broad brick hall, a higher choir and a great west window.
static func _maria_hilfe(k: Landmarks.Kit) -> void:
	var brick := Color("a5705c")
	var pale := Color("e6dcc8")
	var tile := Color("5e4a42")
	var s := {wall = brick}
	var d := Vector2(38.0, 4.1).normalized()
	var q := Vector2(-d.y, d.x)
	var c := Vector2(-5.5, 1.1)
	var front := c - d * 19.0
	k.prism(Landmarks._rect(c, d, 18.9, 12.6), -0.6, 10.9, s, NONE)
	_saddle(k, c, d, 19.2, [[13.0, 10.6], [0.0, 17.4]], tile)
	for e: float in [-1.0, 1.0]:                     # gable ends
		var m := c + d * e * 18.9
		var a := _v(m - q * 12.6, 10.8)
		var b := _v(m + q * 12.6, 10.8)
		if e < 0.0: k.tri(a, b, _v(m, 17.2), brick) if (b - a).cross(Vector3.UP).dot(_v(-d, 0)) > 0.0 else k.tri(b, a, _v(m, 17.2), brick)
		else: k.tri(b, a, _v(m, 17.2), brick) if (a - b).cross(Vector3.UP).dot(_v(d, 0)) > 0.0 else k.tri(a, b, _v(m, 17.2), brick)
	for e: float in [-1.0, 1.0]:
		var o := q * e
		for i in 7: if k.fine: k.box(c + d * (-14.0 + i * 5.0) + o * 12.62, d, 0.28, 0.12, -0.2, 10.5, pale, false)
		for i in 5:
			for j: float in [-0.8, 0.8]: _win(k, _v(c + d * (-8.6 + i * 5.0 + j) + o * 12.6, 9.0), o, 1.25, 1.6, 2, pale)
	# choir, rounded towards the east
	var r := PackedVector2Array([Vector2(12.8, -3.2), Vector2(21.8, -1.4), Vector2(22.7, 1.3), Vector2(23.0, 4.0), Vector2(22.7, 7.2), Vector2(21.5, 10.4), Vector2(12.6, 12.0)])
	k.prism(r, -0.6, 16.0, s, NONE)
	k.skin(r, 16.0, PackedVector2Array([Vector2(12.6, 4.2), Vector2(20.5, 4.4), Vector2(20.7, 4.5), Vector2(20.7, 4.6), Vector2(20.7, 4.7), Vector2(20.5, 4.8), Vector2(12.6, 4.9)]), 19.7, tile)
	k.flat(PackedVector2Array([Vector2(12.6, 4.2), Vector2(20.5, 4.4), Vector2(20.7, 4.6), Vector2(20.5, 4.8), Vector2(12.6, 4.9)]), 19.7, tile)
	for e: float in [-1.0, 1.0]:
		var p := (Vector2(17.3, -2.3) if e < 0.0 else Vector2(17.1, 11.2))
		for i in 9: _win(k, _v(p + d * ((i % 3) - 1) * 2.2, 5.0 + (i / 3) * 3.6), (q * e), 1.2, 2.6, 2, pale)
	k.cross_(_v(Vector2(20.4, 4.6), 19.6), 0.8, q)
	# west front: a round-headed window of five lights over the door
	k.sign_(_v(front, 0.0), -d, 10.6, 13.6, pale, true, 0.12, false)
	if k.fine:
		for i in 5:
			var h: float = [6.2, 7.3, 7.7, 7.3, 6.2][i]
			k.sign_(_v(front + q * (i - 2) * 1.85, 5.4), -d, 1.35, h - 0.4, Color("37435a"), true, 0.2, false)
			for j in 4: k.sign_(_v(front + q * (i - 2) * 1.85, 6.5 + j * 1.3), -d, 1.35, 0.09, pale, false, 0.24, false)
		k.box(front - d * 0.6, q, 2.6, 0.7, -0.3, 4.0, pale)
		k.sign_(_v(front - d * 1.3, 0.0), -d, 3.0, 3.1, Color("6b4a3a"), false, 0.06)
	k.sign_(_v(c - d * 15.6 + q * 12.6, 0.0), q, 3.4, 4.2, pale, false, 0.1, false)
	k.sign_(_v(c - d * 15.6 + q * 12.6, 0.0), q, 2.2, 3.3, Color("5b3a30"), false, 0.18)


## The old water tower among the sheds of Wiesenstraße, red and yellow brick.
static func _heerdt_water_tower(k: Landmarks.Kit) -> void:
	var red := Color("b25a40")
	var yellow := Color("d9a865")
	var d := Vector2(-0.277, 0.961)
	var q := Vector2(-d.y, d.x)
	var c := Vector2(0.2, 0.0)
	k.box(c, d, 5.4, 2.85, -0.6, 23.8, yellow)
	k.box(c, d, 5.6, 3.05, -0.6, 1.4, red.darkened(0.2))
	for e: Vector2 in Landmarks._rect(c, d, 5.2, 2.65):
		k.box(e, d, 0.75, 0.75, -0.6, 17.0, red)
		k.turned(e + (e - c).normalized() * 0.25, [[0.3, 15.6], [0.85, 17.2, red], [0.85, 23.6, red], [1.0, 23.7, red.darkened(0.2)], [1.0, 24.0, red.darkened(0.2)], [0.05, 25.3, SLATE]], 10 if k.fine else 5)
	for i in 4:
		var o := d.rotated(i * PI / 2)
		var x := Vector2(-o.y, o.x)
		var far := 5.4 if i % 2 == 0 else 2.85
		var wide := 2.4 if i % 2 == 0 else 5.0
		var p := c + o * far
		if k.fine:
			for y: float in [7.4, 16.6, 19.4, 22.9]: k.box(p, x, wide - 0.4, 0.16, y, y + 0.55, red, false)
			var n := 3 if i % 2 == 0 else 6
			for j in n: k.sign_(_v(p + x * (j - (n - 1) / 2.0) * (wide * 2 - 1.6) / n, 20.4), o, 1.0, 1.9, Color("6b4238"), true, 0.1, false)
		for g: float in ([0.0] if i % 2 == 0 else [-2.4, 2.4]):
			for y: float in [3.0, 9.0, 13.2]:
				k.sign_(_v(p + x * g, y - 0.3), o, 2.1, 3.6 if y < 13.0 else 3.2, red, true, 0.07, false)
				_win(k, _v(p + x * g, y), o, 1.35, 2.8 if y < 13.0 else 2.4, 3, Color("d8cdb8"), true)
	k.sign_(_v(c + d * 5.4, 0.0), d, 1.6, 2.6, Color("4a5a66"), false, 0.2)
	k.box(c, d, 5.6, 3.05, 23.6, 24.0, red.darkened(0.2))
	k.skin(Landmarks._rect(c, d, 5.5, 2.95), 24.0, Landmarks._rect(c, d, 2.7, 0.1), 28.5, SLATE)
	k.flat(Landmarks._rect(c, d, 2.7, 0.1), 28.5, SLATE)


## A round basin with a kerb of pale stone, in a ring of paving. r: radius of the water.
static func _basin(k: Landmarks.Kit, p: Vector2, r: float, paved: float) -> void:
	var stone := Color("d9d3c6")
	var n := 40 if k.fine else 16
	k.turned(p, [[paved, -0.4], [paved, 0.05, Color("c7b3a8")], [r + 0.55, 0.12, Color("c7b3a8")]], n)
	k.turned(p, [[r + 0.55, 0.1], [r + 0.55, 0.52, stone], [r, 0.52, stone], [r, 0.34, stone.darkened(0.2)], [r * 0.72, 0.341, Color("86cbdc")], [0.02, 0.342, Color("9fdbe6")]], n)


## The two fountains in the park between the offices: masts with flags of steel in the great one, a ball of fine jets like a dandelion in the other.
static func _prinzenpark(k: Landmarks.Kit) -> void:
	var foam := Color("eefaff")
	var steel := Color("8796a8")
	_basin(k, Vector2.ZERO, 8.0, 10.5)
	for i in 3:
		var a := Vector2.from_angle(0.6 + i * TAU / 3)
		var p := a * 1.5
		var top := 7.4 - i * 0.9
		k.turned(p, [[0.5, 0.3], [0.5, 0.5, steel.darkened(0.25)], [0.09, 0.55, steel.darkened(0.1)], [0.05, top, steel]], 8)
		var out := a.rotated(0.9)
		var last := _v(p, top - 0.15)
		for j in 4:                       # a sheet of metal, bent as if the wind blew
			var next := _v(p + out * 0.55 * (j + 1) + Vector2(-out.y, out.x) * sin(j * 1.5 + 0.6) * 0.16, top - 0.15 - 0.05 * j)
			for side: float in [1.0, -1.0]:
				_face(k, last, next, next - Vector3.UP * (1.25 - j * 0.12), last - Vector3.UP * (1.25 - maxi(j - 1, 0) * 0.12), Vector3(-out.y, 0, out.x) * side, steel.lightened(0.12 if j % 2 else 0.0), side > 0.0)
			last = next
	for i in 12:                          # low jets around, falling inwards
		var a := Vector2.from_angle(i * TAU / 12)
		var last := _v(a * 6.6, 0.3)
		for j in 5:
			var t := (j + 1) / 5.0
			var next := _v(a * (6.6 - 2.9 * t), 0.3 + 5.6 * t * (1.0 - t))
			k.bar(last, next, 0.09, 0.09, foam, false, 0.07, 0.07)
			last = next
		k.turned(a * 3.7, [[0.42, 0.34], [0.3, 0.4, foam], [0.02, 0.44, foam]], 6)
	var c := Vector2(-72.9, 11.6)
	_basin(k, c, 4.35, 6.2)
	k.turned(c, [[0.4, 0.3], [0.3, 0.55, steel], [0.07, 0.6, steel], [0.07, 2.0, steel], [0.22, 2.05, steel], [0.22, 2.35, steel], [0.02, 2.4, steel]], 8)
	var m := _v(c, 2.2)
	var many := 70 if k.fine else 24
	for i in many:
		var y := 1.0 - 2.0 * (i + 0.5) / many
		var d := Vector3(sqrt(1.0 - y * y) * cos(i * 2.39996), y, sqrt(1.0 - y * y) * sin(i * 2.39996))
		k.bar(m + d * 0.2, m + d * 1.35, 0.025, 0.025, foam, false, 0.02, 0.02)
		k.bar(m + d * 1.31, m + d * 1.41, 0.13, 0.13, Color.WHITE, false, 0.09, 0.09)
	k.turned(c, [[2.1, 0.345], [1.7, 0.39, foam], [0.4, 0.4, foam]], 14)


# ---------------------------------------------------------------- the former steelworks of Böhler

## The water tower between the halls: red brick, white steps on its shoulders, an eight-sided top with four clocks.
static func _boehler_tower(k: Landmarks.Kit) -> void:
	var brick := Color("9b4f3e")
	var pale := Color("efebe1")
	var grey := Color("8f9298")
	var d := Vector2(-0.669, 0.743)       # along the front
	var o := Vector2(0.743, 0.669)        # towards the door
	k.box(Vector2.ZERO, d, 3.85, 3.85, -0.6, 27.2, brick)
	k.box(Vector2.ZERO, d, 4.0, 4.0, -0.6, 2.4, grey)
	for e: Vector2 in Landmarks._rect(Vector2.ZERO, d, 3.35, 3.35):      # broad edges that stand forward, white steps on top
		k.box(e, d, 0.72, 0.72, 2.0, 25.6, brick)
		k.box(e, d, 0.76, 0.76, 25.6, 28.4, pale)
		k.box(e * 0.93, d, 0.7, 0.7, 28.4, 29.4, pale)
		k.box(e * 0.85, d, 0.62, 0.62, 29.4, 30.3, pale)
	k.box(Vector2.ZERO, d, 3.9, 3.9, 27.0, 28.0, pale)
	var turn := d.angle() + PI / 8
	k.turned(Vector2.ZERO, [[3.95, 28.0], [3.95, 30.3, brick], [4.02, 30.3, pale], [4.02, 31.0, pale], [3.85, 31.0, pale], [3.85, 35.4, brick],
		[4.0, 35.4, pale], [4.0, 35.7, pale], [3.7, 35.7, pale], [3.7, 36.3, PANE], [4.2, 36.35, SLATE], [4.2, 36.6, SLATE], [0.05, 37.6, SLATE]], 8, Callable(), turn)
	for i in 4:
		var f := o.rotated(i * PI / 2)
		var x := Vector2(-f.y, f.x)
		k.clock(_v(f * 3.52, 33.2), f, 1.25)
		if not k.fine: continue
		for y: float in [13.2, 17.6, 22.0]:
			for n in 3: _win(k, _v(f * 3.85 + x * (n - 1) * 1.15, y), f, 0.85, 2.6 if y < 20.0 else 1.6, 2, pale)
			k.box(f * 3.9, x, 1.8, 0.12, y - 0.25, y, pale, false)
	var c := o * 4.9                       # the house before it, with a gable
	k.box(c, d, 3.1, 1.75, -0.6, 7.2, brick)
	k.box(c, d, 3.2, 1.85, -0.6, 1.9, grey)
	k.box(c, d, 3.3, 1.95, 7.2, 7.6, pale)
	var tip := _v(o * 6.95, 9.4)
	var back := _v(o * 3.6, 9.4)
	for e: float in [-1.0, 1.0]:
		var low := _v(o * 6.95 + d * e * 3.5, 7.55)
		var far := _v(o * 3.6 + d * e * 3.5, 7.55)
		_face(k, low, tip, back, far, _v(d * e, 1.0), Color("b5573c"))
	var l := _v(o * 6.8 + d * 3.3, 7.6)
	var r := _v(o * 6.8 - d * 3.3, 7.6)
	k.tri(l, r, tip - _v(o * 0.15, 0.1), pale)
	for n in 3: _win(k, _v(o * 6.65 + d * (n - 1) * 1.75, 4.1), o, 1.2, 2.3, 2, pale)
	k.sign_(_v(o * 6.75, 0.0), o, 1.2, 2.7, pale, false, 0.12)
	k.sign_(_v(o * 6.75, 0.15), o, 0.9, 2.3, PANE, false, 0.2, false)


## The air-raid shelter of the works from the war: a pointed cone of concrete with room for hundreds on winding ramps. A listed building.
static func _boehler_bunker(k: Landmarks.Kit) -> void:
	var stone := Color("e4e3df")
	var dark := Color("585d68")
	var steps := [[7.2, -0.5], [7.2, 0.5, stone.darkened(0.1)], [6.75, 1.5, stone], [6.65, 1.5, dark], [6.65, 2.0, dark], [6.7, 2.0, stone], [6.55, 2.8, stone]]
	var ring := [[6.45, 5.0], [6.3, 7.5], [6.1, 10.0], [5.8, 12.4], [5.4, 14.8], [4.9, 17.1], [4.35, 19.0], [3.75, 20.6]]
	for e: Array in ring:                  # poured in rings, whose joints show
		steps.append([e[0], e[1], stone])
		steps.append([e[0] - 0.05, e[1] + 0.09, stone.darkened(0.16)])
	steps.append_array([[3.75, 20.72, stone.darkened(0.2)], [2.35, 23.4, stone.lightened(0.2)], [1.05, 25.6, stone.lightened(0.2)], [0.02, 27.0, stone.lightened(0.2)]])
	k.turned(Vector2.ZERO, steps, 32 if k.fine else 8)
	var brick := Color("9b4f3e")           # the brick house behind, with high windows, and a low one around the foot
	var pale := Color("d8d2c4")
	var wing := Landmarks._points(PLAN.boehler_bunker.wing)
	var low := Landmarks._points(PLAN.boehler_bunker.porch)
	k.prism(wing, -0.6, 15.2, {wall = brick, glass = Color("53688a"), h = 12.2, foot = 1.8, top = 1.2, bay = 4.2, gap = 0.34, up = 0.04, base = brick.darkened(0.15)}, Color("b4b6b8"))
	k.prism(wing, 15.2, 15.9, {wall = pale}, Color("b4b6b8"))
	k.prism(low, -0.6, 3.3, {wall = brick, glass = PANE, h = 2.0, foot = 1.6, top = 0.3, bay = 1.5, gap = 0.16, up = 0.02, base = brick.darkened(0.1)}, Color("a9acae"))
	k.prism(low, 3.3, 3.7, {wall = pale}, Color("a9acae"))
	if not k.fine: return
	for y: float in [5.6, 9.2]:            # floors behind the high windows
		for e: Array in [[0, 1], [1, 2], [3, 0]]:
			var a := wing[e[0]]
			var b := wing[e[1]]
			var t := (b - a).normalized()
			k.box((a + b) / 2.0, t, a.distance_to(b) / 2.0, 0.07, y, y + 0.35, brick.darkened(0.1), false)
	for i in 4:                            # slots for air, one above the other
		var y: float = [6.0, 10.8, 15.6, 18.0][i]
		for a: float in [0.9, 3.6]:
			var f := Vector2.from_angle(a)
			k.sign_(_v(f * [6.33, 5.97, 5.17, 4.55][i], y), f, 0.45, 0.6, dark, false, 0.12)
	var f := Vector2(0.75, 0.66)
	k.sign_(_v(f * 9.55, 0.0), f, 1.6, 2.4, dark, false, 0.12)


## The chimney of the boiler house, the tallest thing for miles.
static func _boehler_chimney(k: Landmarks.Kit) -> void:
	var brick := Color("8e4a3b")
	var steps := [[3.3, -0.5], [3.3, 3.0, brick.darkened(0.15)], [3.05, 3.2, brick.darkened(0.15)]]
	for i in 12:                           # iron hoops
		var y := 3.2 + (i + 1) * 6.1
		var r := lerpf(3.05, 1.95, (y - 3.2) / 78.0)
		steps.append_array([[r, y, brick], [r + 0.07, y, Color("4d4a50")], [r + 0.07, y + 0.25, Color("4d4a50")], [r, y + 0.25, brick]])
	steps.append_array([[2.0, 79.4, brick], [2.35, 79.9, brick.darkened(0.2)], [2.35, 81.2, brick.darkened(0.2)], [2.1, 81.6, brick.darkened(0.3)], [1.5, 81.6, brick.darkened(0.3)], [1.4, 80.6, Color("2a2a30")], [0.02, 80.6, Color("2a2a30")]])
	k.turned(Vector2.ZERO, steps, 18)
	_chimney_words(k)


## Blue letters of light down the chimney of Areal Böhler, towards the green. Strokes in a box 1 wide and 1 high.
const GLYPHS := {
	"A": [[0, 0, 0.5, 1], [0.5, 1, 1, 0], [0.2, 0.34, 0.8, 0.34]], "E": [[0, 0, 0, 1], [0, 1, 0.9, 1], [0, 0.52, 0.75, 0.52], [0, 0, 0.9, 0]],
	"R": [[0, 0, 0, 1], [0, 1, 0.72, 1], [0.72, 1, 0.95, 0.84], [0.95, 0.84, 0.95, 0.66], [0.95, 0.66, 0.72, 0.5], [0.72, 0.5, 0, 0.5], [0.5, 0.5, 1, 0]],
	"L": [[0, 0, 0, 1], [0, 0, 0.9, 0]], "H": [[0, 0, 0, 1], [1, 0, 1, 1], [0, 0.5, 1, 0.5]],
	"B": [[0, 0, 0, 1], [0, 1, 0.7, 1], [0.7, 1, 0.9, 0.86], [0.9, 0.86, 0.9, 0.66], [0.9, 0.66, 0.7, 0.52], [0, 0.52, 0.7, 0.52], [0.7, 0.52, 0.98, 0.38], [0.98, 0.38, 0.98, 0.14], [0.98, 0.14, 0.7, 0], [0.7, 0, 0, 0]],
	"Ö": [[0.3, 0, 0, 0.25], [0, 0.25, 0, 0.75], [0, 0.75, 0.3, 1], [0.3, 1, 0.7, 1], [0.7, 1, 1, 0.75], [1, 0.75, 1, 0.25], [1, 0.25, 0.7, 0], [0.7, 0, 0.3, 0], [0.24, 1.24, 0.3, 1.24], [0.7, 1.24, 0.76, 1.24]]}
const BLUE := Color("2f6bff")            # shines blue after dark, see cel.gdshader
const LIT := Color("3f5a86")             # panes with light behind them after dark
static var _glow: ShaderMaterial
const GREEN_SIDE := Vector2(0.669, -0.743)


## [middle of each letter on the chimney, letter]
static func chimney_letters() -> Array:
	var out := []
	var word := "AREAL BÖHLER"
	for i in word.length():
		var y := 66.0 - i * 2.95
		if word[i] != " ": out.append([_v(GREEN_SIDE * (lerpf(3.05, 1.95, (y - 3.2) / 78.0) + 0.3), y), word[i]])
	return out


static func _chimney_words(k: Landmarks.Kit) -> void:
	var x := Vector3(GREEN_SIDE.y, 0, -GREEN_SIDE.x)
	var f := _v(GREEN_SIDE, 0.0)
	for l: Array in chimney_letters():
		var mid: Vector3 = l[0]
		if not k.fine: k.bar(mid - Vector3.UP * 0.9, mid + Vector3.UP * 0.9, 1.1, 0.12, BLUE, false)
		else:
			for e: Array in GLYPHS[l[1]]:
				var a := mid + x * ((float(e[0]) - 0.5) * 1.45) + Vector3.UP * ((float(e[1]) - 0.5) * 2.0)
				var b := mid + x * ((float(e[2]) - 0.5) * 1.45) + Vector3.UP * ((float(e[3]) - 0.5) * 2.0)
				var t := (b - a).normalized() * 0.2
				var n := t.cross(f)
				_face(k, a - t - n, b + t - n, b + t + n, a - t + n, f, BLUE, false)


## Light that hangs in the air after dark: blue around the letters on the chimney, warm on the piers of the boiler house.
static func glow(id: String) -> MeshInstance3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var x := Vector3(GREEN_SIDE.y, 0, -GREEN_SIDE.x)
	var spots := []                        # [middle, half width, half height, colour]
	if id == "boehler_chimney":
		for l: Array in chimney_letters(): spots.append([(l[0] as Vector3) + _v(GREEN_SIDE * 0.15, 0.0), 3.4, 3.6, Color(0.02, 0.13, 0.95)])
	else:
		for i in 6: spots.append([_v(GREEN_SIDE * 36.45 + Vector2(-GREEN_SIDE.y, GREEN_SIDE.x) * (i * 3.32 - 12.0), 3.4), 1.5, 5.2, Color(0.85, 0.42, 0.12)])
	for e: Array in spots:
		for c: Vector2 in [Vector2(-1, -1), Vector2(1, 1), Vector2(1, -1), Vector2(-1, -1), Vector2(-1, 1), Vector2(1, 1)]:
			st.set_uv(c)
			st.set_color(e[3])
			st.add_vertex((e[0] as Vector3) + x * c.x * float(e[1]) + Vector3.UP * c.y * float(e[2]))
	var m := MeshInstance3D.new()
	m.name = "glow"
	m.mesh = st.commit()
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if not _glow:
		_glow = ShaderMaterial.new()
		_glow.shader = Shader.new()
		_glow.shader.code = "shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, shadows_disabled, fog_disabled, cull_disabled;
global uniform float lamps;
global uniform float haze_air;
void fragment() {
	float a = max(1.0 - length(UV), 0.0);
	ALBEDO = COLOR.rgb;
	ALPHA = a * a * 0.6 * lamps * exp(VERTEX.z / haze_air);
}
"
	m.material_override = _glow
	return m


## The old boiler house of the steelworks beside the chimney: a gabled hall towards the green, a tower with a red roof, a long red-roofed wing.
static func _boehler_boilers(k: Landmarks.Kit) -> void:
	var brick := Color("8f5140")
	var ochre := Color("ab9a72")
	var block := Color("a9a694")           # walls of glass blocks
	var ledge := Color("a6a49e")
	var slate := Color("6d6c6b")
	var red := Color("c4603f")
	var f := GREEN_SIDE                    # towards the green
	var s := Vector2(-f.y, f.x)            # to the left when looking at the front
	var at := func(u: float, v: float) -> Vector2: return s * (v - 12.5) - f * (u - 36.0)
	var body := {wall = brick}
	# hall with the gable, flat wing beside it
	k.gable(at.call(9.0, 8.75), f, 9.0, 8.75, -0.6, 10.8, 16.2, body, slate, 0.0, 0.0, 0.45)
	k.prism(Landmarks._rect(at.call(9.0, 21.2), f, 9.0, 3.8), -0.6, 11.9, body, slate)
	k.box(at.call(8.9, 21.25), f, 9.3, 4.0, 10.7, 11.05, ledge)
	k.box(at.call(8.9, 21.25), f, 9.08, 3.85, 11.8, 12.0, ledge, false)
	# red-roofed wing: walls, a skirt of tiles, a band of windows, the roof
	var w: Vector2 = at.call(43.5, 18.0)
	k.prism(Landmarks._rect(w, f, 16.5, 7.0), -0.6, 13.2, body, NONE)
	k.skin(Landmarks._rect(w, f, 16.9, 7.5), 13.1, Landmarks._rect(w, f, 15.2, 4.0), 17.2, red)
	k.prism(Landmarks._rect(w, f, 15.2, 4.0), 17.0, 18.7, {wall = ochre, glass = PANE, h = 1.3, up = 0.12, bay = 1.7, gap = 0.3, foot = 0.2, top = 0.1}, NONE)
	k.skin(Landmarks._rect(w, f, 15.7, 4.5), 18.6, Landmarks._rect(w, f, 12.0, 0.05), 20.6, red)
	k.box(w, f, 16.6, 7.12, 6.3, 6.6, ledge, false)
	# hall along the chimney, with a skylight on its ridge
	k.gable(at.call(39.0, 5.5), f, 21.0, 5.5, -0.6, 10.6, 14.2, body, slate, 0.0, 0.0, 0.3)
	k.box(at.call(41.0, 5.5), f, 16.0, 0.9, 13.6, 14.6, Color("dfe6e8"))
	k.prism(Landmarks._rect(at.call(29.8, -1.5), f, 3.8, 1.5), -0.6, 6.0, body, slate)
	k.prism(Landmarks._rect(at.call(66.0, 12.5), f, 6.0, 12.5), -0.6, 6.4, body, slate)
	k.box(at.call(66.0, 12.5), f, 6.1, 12.6, 6.2, 6.6, ledge, false)
	# tower
	var c: Vector2 = at.call(22.6, 20.2)
	k.prism(Landmarks._rect(c, f, 4.7, 4.8), -0.6, 14.4, body, NONE)
	var eight := func(a: float, cut: float) -> PackedVector2Array:
		var r := PackedVector2Array()
		for q in 4:
			var d := f.rotated(q * PI / 2)
			var e := Vector2(-d.y, d.x)
			r.append_array([c + d * a - e * (a - cut), c + d * a + e * (a - cut)])
		return r
	k.skin(Landmarks._rect(c, f, 5.0, 5.1), 14.3, Landmarks._rect(c, f, 3.4, 3.4), 16.4, red)
	k.prism(eight.call(4.2, 1.5), 14.4, 24.6, {wall = ochre}, NONE)
	k.prism(eight.call(4.28, 1.5), 21.2, 21.5, {wall = ochre.darkened(0.3)}, NONE)
	k.skin(eight.call(4.2, 1.5), 24.3, eight.call(4.95, 1.75), 24.65, ochre.darkened(0.45), false)
	k.peak(eight.call(4.95, 1.75), 24.65, _v(c, 29.8), red)
	k.bar(_v(c, 29.6), _v(c, 31.2), 0.09, 0.09, Color("55595e"), false)
	k.turned(c, [[0.02, 30.3], [0.2, 30.5, Color("55595e")], [0.02, 30.7, Color("55595e")]], 8)
	if not k.fine: return
	for q in 8:                            # two small windows on every side under the roof
		var d := f.rotated(q * PI / 4)
		var e := Vector2(-d.y, d.x)
		var out := 4.2 if q % 2 == 0 else 4.88
		for n: float in ([-0.75, 0.75] if q % 2 == 0 else [0.0]):
			k.sign_(_v(c + d * out + e * n, 22.3), d, 1.0, 1.25, brick.darkened(0.35), false, 0.04, false)
			k.sign_(_v(c + d * out + e * n, 22.4), d, 0.8, 1.05, LIT, false, 0.07, false)
	k.sign_(_v(c + f * 4.2, 18.0), f, 1.7, 1.9, brick.darkened(0.45), false, 0.04, false)
	for n in 5: k.sign_(_v(c + f * 4.2, 18.15 + n * 0.36), f, 1.6, 0.14, Color("77746c"), false, 0.1, false)
	# bays: a high wall of glass blocks over a low window, between piers of brick
	var bays := func(u0: float, v0: float, u1: float, v1: float, d: Vector2, n: int, tall: float, high: float, lit: int) -> void:
		for i in n:
			var p: Vector2 = at.call(lerpf(u0, u1, (i + 0.5) / n), lerpf(v0, v1, (i + 0.5) / n))
			var wide := Vector2(u1 - u0, v1 - v0).length() / n
			var glow := (i * 5 + lit) % 3 == 0
			k.sign_(_v(p, 3.3), d, wide * 0.62, tall, PANE if glow else block, false, 0.05, false)
			for j in range(1, 4): k.sign_(_v(p + Vector2(d.y, -d.x) * wide * 0.155 * (j - 2), 3.3), d, 0.07, tall, ledge.darkened(0.25), false, 0.08, false)
			for j in range(1, 5): k.sign_(_v(p, 3.3 + tall * j / 5.0), d, wide * 0.62, 0.06, ledge.darkened(0.25), false, 0.08, false)
			k.sign_(_v(p, 0.8), d, wide * 0.62, 1.7, LIT if (i + lit) % 3 == 0 else PANE, false, 0.05, false)
			k.sign_(_v(p, 1.6), d, wide * 0.62, 0.08, FRAME, false, 0.08, false)
		for i in n + 1:
			var p: Vector2 = at.call(lerpf(u0, u1, float(i) / n), lerpf(v0, v1, float(i) / n))
			k.box(p, Vector2(-d.y, d.x), 0.42, 0.3, -0.5, high, brick.lightened(0.04), false)
	bays.call(0.0, 0.5, 0.0, 17.1, f, 5, 6.6, 10.4, 1)
	bays.call(0.0, 17.9, 0.0, 24.6, f, 2, 6.2, 10.4, 0)
	bays.call(0.5, 25.0, 17.5, 25.0, s, 5, 6.2, 10.4, 2)
	bays.call(0.5, 0.0, 17.6, 0.0, -s, 5, 6.6, 10.4, 0)
	bays.call(27.6, 25.0, 59.6, 25.0, s, 8, 2.8, 12.6, 1)
	bays.call(35.0, 0.0, 59.5, 0.0, -s, 7, 6.4, 10.2, 2)
	for i in 8:                            # upper row of the long wing
		var p: Vector2 = at.call(29.6 + i * 4.0, 25.0)
		k.sign_(_v(p, 7.2), s, 2.5, 4.6, PANE if i % 3 == 1 else block, false, 0.05, false)
		for j in range(1, 5): k.sign_(_v(p, 7.2 + 0.92 * j), s, 2.5, 0.06, ledge.darkened(0.25), false, 0.08, false)
	k.box(at.call(0.0, 8.75), s, 9.0, 0.3, 10.45, 10.85, ledge)
	k.sign_(_v(at.call(-0.45, 8.75), 12.0), f, 1.9, 1.7, ledge, true, 0.04, false)
	k.sign_(_v(at.call(-0.45, 8.75), 12.1), f, 1.6, 1.45, LIT, true, 0.07, false)
	for m: float in [-1.0, 1.0]:           # pale edge of the gable
		k.bar(_v(at.call(-0.5, 8.75 + 9.3 * m), 10.75), _v(at.call(-0.5, 8.75), 16.35), 0.16, 0.3, Color("d9d5ca"), false)


## The star of light that hangs in a tree on the green around Christmas.
static func _xmas_boehler(k: Landmarks.Kit) -> void:
	var mid := Vector3(0, 3.6, 0)
	var x := _v(Vector2(-GREEN_SIDE.y, GREEN_SIDE.x), 0.0)
	var bark := Color("5b4a3e")
	k.bar(Vector3(0, -0.5, 0), Vector3(0, 5.6, 0), 0.24, 0.24, bark, false, 0.1, 0.1)
	for i in 7:
		var a := i * 2.4
		k.bar(Vector3(0, 3.4 + i * 0.3, 0), Vector3(cos(a) * 1.5, 4.9 + i * 0.24, sin(a) * 1.5), 0.09, 0.09, bark, false, 0.03, 0.03)
	for i in 11:                           # long and short points in one plane, some to the front and back
		var a := i * TAU / 11 + 0.1
		var lean: float = [0.0, 0.28, -0.25][i % 3]
		var out := x * cos(a) + Vector3.UP * sin(a) + _v(GREEN_SIDE, 0.0) * lean
		var long: float = [2.7, 2.1, 2.4][i % 3]
		k.bar(mid + out.normalized() * 0.25, mid + out.normalized() * long, 0.85, 0.6, Furniture.BULB, false, 0.04, 0.04)
	for m: float in [-1.0, 1.0]: k.bar(mid, mid + _v(GREEN_SIDE, 0.0) * 1.1 * m, 0.8, 0.8, Furniture.BULB, false, 0.05, 0.05)


# ---------------------------------------------------------------- by the Rhine

## Myriameter stone 58: one of the stones that stood every ten kilometres from Basel to Rotterdam.
static func _myriameterstein(k: Landmarks.Kit) -> void:
	var stone := Color("a9a596")
	var moss := Color("8b9270")
	var d := Vector2.from_angle(0.75)
	k.skin(Landmarks._rect(Vector2.ZERO, d, 0.47, 0.47), -0.4, Landmarks._rect(Vector2.ZERO, d, 0.45, 0.45), 0.22, stone.darkened(0.12))
	k.skin(Landmarks._rect(Vector2.ZERO, d, 0.45, 0.45), 0.22, Landmarks._rect(Vector2.ZERO, d, 0.36, 0.36), 0.32, stone)
	k.skin(Landmarks._rect(Vector2.ZERO, d, 0.36, 0.36), 0.32, Landmarks._rect(Vector2.ZERO, d, 0.37, 0.37), 1.05, stone)
	k.peak(Landmarks._rect(Vector2.ZERO, d, 0.37, 0.37), 1.05, Vector3(0, 1.25, 0), moss)
	for i in 4:                            # lines of writing cut into every side
		var f := d.rotated(i * PI / 2)
		for n in 4:
			k.sign_(_v(f * 0.365, 0.88 - n * 0.13), f, [0.34, 0.5, 0.42, 0.56][(n + i) % 4], 0.028, stone.darkened(0.4), false, 0.012, false)


## The wayside chapel of Oberkassel: whitewashed brick, a steep slate roof, an arched door behind a railing on a low stone wall.
static func _heiligenhaus(k: Landmarks.Kit) -> void:
	var white := Color("f3f1ea")
	var dark := Color("33383a")
	var green := Color("2f4a3d")
	var rock := Color("a08c6c")
	var plan := Landmarks._points(PLAN.heiligenhaus.house)
	var door := (plan[0] + plan[1]) / 2.0
	var d := Vector2(plan[1].y - plan[0].y, plan[0].x - plan[1].x).normalized() * -1.0      # from the door to the altar
	var s := Vector2(-d.y, d.x)                                                             # to the right when looking at the door
	var at := func(u: float, w: float, y: float) -> Vector3: return _v(door + d * u + s * w, y)
	k.prism(plan, -0.5, 2.1, {wall = white}, NONE)
	k.prism(plan, -0.5, 0.18, {wall = Color("b9b7b0")}, NONE)
	var out := Vector3(-d.x, 0, -d.y)
	var gable: Array[Vector3] = [at.call(-0.01, -1.54, 2.1), at.call(-0.01, 1.54, 2.1), at.call(-0.01, 0.0, 3.72)]
	if (gable[1] - gable[0]).cross(gable[2] - gable[0]).dot(out) > 0.0: k.tri(gable[0], gable[1], gable[2], white)
	else: k.tri(gable[0], gable[2], gable[1], white)
	# roof: two slopes that end in hips over the altar
	var r0: Vector3 = at.call(-0.12, 0.0, 3.8)
	var r1: Vector3 = at.call(2.5, 0.0, 3.8)
	for m: float in [-1.0, 1.0]:
		var e: Array[Vector3] = [at.call(-0.12, 1.72 * m, 1.98), at.call(3.0, 1.72 * m, 1.98), at.call(4.2, 0.9 * m, 1.98), at.call(4.2, 0.0, 1.98)]
		var side := Vector3(s.x, 0.0, s.y) * m
		var up := side + Vector3.UP
		_face(k, e[0], e[1], r1, r0, up, SLATE)
		for i: int in [1, 2]:
			var n := (e[i + 1] - e[i]).cross(r1 - e[i])
			if n.y > 0.0: k.tri(e[i], e[i + 1], r1, SLATE)
			else: k.tri(e[i], r1, e[i + 1], SLATE)
		for i in 3: k.bar(e[i], e[i + 1], 0.07, 0.1, Color("8d9196"), false)
		k.bar(e[0], r0, 0.12, 0.09, Color("8d9196"), false)
		if k.fine:
			for t: float in [0.2, 0.4, 0.6, 0.8]:            # courses of slate
				k.bar(e[0].lerp(r0, t) + up * 0.012, e[1].lerp(r1, t) + up * 0.012, 0.03, 0.02, SLATE.darkened(0.22), false)
	k.box(door + d * 0.05, s, 0.26, 0.17, 3.72, 3.84, Color("9a9ea2"))
	var wood := Color("6b4a3c")
	k.box(door + d * 0.05, s, 0.035, 0.035, 3.84, 4.55, wood)
	k.box(door + d * 0.05, s, 0.2, 0.035, 4.24, 4.31, wood)
	if not k.fine: return
	var f := -d
	k.sign_(_v(door, 0.0), f, 0.98, 1.78, Color("dcd9cf"), true, 0.02, false)
	k.sign_(_v(door, 0.0), f, 0.84, 1.68, Color("2c2f33"), true, 0.03, false)
	for i in 5: k.sign_(_v(door + s * (i - 2) * 0.15, 0.0), f, 0.025, 1.15, green, false, 0.05, false)
	k.sign_(_v(door, 1.12), f, 0.8, 0.04, green, false, 0.05, false)
	k.sign_(_v(door - s * 0.98, 0.95), f, 0.56, 0.42, dark, false, 0.04, false)
	k.sign_(_v(door, 2.62), f, 0.24, 0.42, dark, true, 0.03, false)
	k.sign_(_v(door, 2.66), f, 0.035, 0.3, white, false, 0.04, false)
	k.sign_(_v(door, 2.8), f, 0.16, 0.035, white, false, 0.04, false)
	for i: int in [1, 5]:                                    # a slit window in each long side
		var a := plan[i]
		var b := plan[(i + 1) % 6]
		var n := Vector2((b - a).y, -(b - a).x).normalized()
		k.sign_(_v(a.lerp(b, 0.7 if i == 1 else 0.3), 0.85), n, 0.3, 0.85, dark, true, 0.03, false)
	for i in 34:                                             # bricks that show through the whitewash
		var j: int = [0, 1, 5][i % 3]
		var a := plan[j]
		var b := plan[(j + 1) % 6]
		var n := Vector2((b - a).y, -(b - a).x).normalized()
		var t := 0.08 + fmod(i * 0.618, 1.0) * 0.84
		if j == 0 and t > 0.12 and t < 0.68: continue
		k.sign_(_v(a.lerp(b, t), 0.3 + (i * 7 % 17) * 0.1), n, 0.2, 0.06, white.darkened(0.09), false, 0.012, false)
	# the railing, open in front of the door
	for run: Array in [[[-0.8, -0.6], [-0.95, -1.5], [-0.5, -2.2]], [[-0.8, 0.6], [-0.75, 1.6], [-0.1, 2.35], [1.4, 2.65], [3.2, 2.45]]]:
		for i in run.size() - 1:
			var a: Vector3 = at.call(run[i][0], run[i][1], 0.22)
			var b: Vector3 = at.call(run[i + 1][0], run[i + 1][1], 0.22)
			k.bar(a - Vector3.UP * 0.1, b - Vector3.UP * 0.1, 0.3, 0.8, rock.darkened(0.06 * (i % 2)))
			k.bar(a + Vector3.UP * 1.1, b + Vector3.UP * 1.1, 0.05, 0.05, green)
			k.bar(a + Vector3.UP * 0.42, b + Vector3.UP * 0.42, 0.03, 0.03, green, false)
			var bars := maxi(2, roundi(a.distance_to(b) / 0.16))
			for q in bars + 1:
				var p := a.lerp(b, float(q) / bars)
				var thick := 0.045 if q == 0 or q == bars else 0.02
				k.bar(p + Vector3.UP * 0.28, p + Vector3.UP * 1.1, thick, thick, green, false)

# ---------------------------------------------------------------- Heerdt

## The white round tower between the workshops, with aerials around its neck.
static func _weisser_turm(k: Landmarks.Kit) -> void:
	var white := Color("eef3f4")
	var c := Vector2(-0.45, -0.05)
	k.turned(c, [[3.5, -0.4], [3.5, 3.0, Color("c9cdd0")], [3.45, 3.02, white], [3.45, 12.0, white], [3.47, 12.0, white.darkened(0.12)], [3.47, 12.12, white.darkened(0.12)], [3.45, 12.12, white], [3.45, 21.0, white],
		[3.47, 21.0, white.darkened(0.12)], [3.47, 21.12, white.darkened(0.12)], [3.45, 21.12, white], [3.45, 36.9, white], [3.6, 36.95, Color("aab2b8")], [3.6, 37.2, Color("aab2b8")], [3.3, 37.2, Color("aab2b8")], [3.3, 36.9, Color("9aa0a4")], [0.02, 36.95, Color("9aa0a4")]], 28)
	k.box(c, Vector2.RIGHT, 0.4, 0.4, 36.9, 37.6, Color("8d949a"), false)
	if not k.fine: return
	for i in 9:
		var f := Vector2.from_angle(i * TAU / 9 + 0.2 * (i % 2))
		k.box(c + f * 3.72, Vector2(-f.y, f.x), 0.14, 0.07, 30.1 + 0.2 * (i % 3), 31.9, Color("5c656c"))
		k.box(c + f * 3.55, f, 0.18, 0.04, 30.9, 31.0, Color("5c656c"), false)
	var f := Vector2(-0.35, -0.94)          # a ladder in its cage
	for e: float in [-0.25, 0.25]: k.bar(_v(c + f * 3.6 + Vector2(-f.y, f.x) * e, 3.0), _v(c + f * 3.6 + Vector2(-f.y, f.x) * e, 37.6), 0.05, 0.05, Color("8d949a"), false)
	for i in 34: k.box(c + f * 3.6, Vector2(-f.y, f.x), 0.25, 0.02, 3.2 + i, 3.24 + i, Color("8d949a"), false)


## The chapel of Heerdt cemetery: a hall of pale brick under a long lopsided roof, one gable full of coloured glass.
static func _friedhof_heerdt(k: Landmarks.Kit) -> void:
	var brick := Color("d0b088")
	var roof := Color("5e544d")
	var o := Vector2(-16.1, -9.7)
	var s := Vector2(0.2387, 0.971)         # along the gables, from the high side to the low one
	var u := Vector2(0.971, -0.2387)        # from the glass to the door
	var at := func(a: float, w: float, y: float) -> Vector3: return _v(o + s * a + u * w, y)
	var top := func(a: float) -> float: return lerpf(7.3, 10.9, a / 5.3) if a < 5.3 else lerpf(10.9, 3.7, (a - 5.3) / 19.0)
	for e in 2:
		var w := 0.0 if e == 0 else 11.0
		var out := _v(u * (-1.0 if e == 0 else 1.0), 0.0)
		for p: Array in [[0.0, 5.3], [5.3, 24.3]]:
			_face(k, at.call(p[0], w, -0.4), at.call(p[1], w, -0.4), at.call(p[1], w, top.call(p[1])), at.call(p[0], w, top.call(p[0])), out, brick)
	_face(k, at.call(0.0, 0.0, -0.4), at.call(0.0, 11.0, -0.4), at.call(0.0, 11.0, 7.3), at.call(0.0, 0.0, 7.3), _v(-s, 0.0), brick)
	_face(k, at.call(24.3, 0.0, -0.4), at.call(24.3, 11.0, -0.4), at.call(24.3, 11.0, 3.7), at.call(24.3, 0.0, 3.7), _v(s, 0.0), brick)
	var line := [[-0.45, 7.1], [5.3, 11.0], [24.8, 3.6]]
	for i in 2:
		var a: Array = line[i]
		var b: Array = line[i + 1]
		_face(k, at.call(a[0], -0.25, a[1]), at.call(b[0], -0.25, b[1]), at.call(b[0], 11.25, b[1]), at.call(a[0], 11.25, a[1]), Vector3.UP, roof)
		_face(k, at.call(a[0], -0.25, a[1] - 0.22), at.call(b[0], -0.25, b[1] - 0.22), at.call(b[0], 11.25, b[1] - 0.22), at.call(a[0], 11.25, a[1] - 0.22), Vector3.DOWN, roof.darkened(0.2))
		for w: float in [-0.25, 11.25]:
			_face(k, at.call(a[0], w, a[1] - 0.22), at.call(b[0], w, b[1] - 0.22), at.call(b[0], w, b[1]), at.call(a[0], w, a[1]), _v(u * signf(w), 0.0), roof.darkened(0.25), false)
	_face(k, at.call(24.8, -0.25, 3.38), at.call(24.8, 11.25, 3.38), at.call(24.8, 11.25, 3.6), at.call(24.8, -0.25, 3.6), _v(s, 0.0), roof.darkened(0.25), false)
	if not k.fine: return
	# the great window: four fields of small panes
	var glass := [Color("f1f4f2"), Color("cfe0ec"), Color("7ba9d6"), Color("3f6fb4"), Color("2b3a5a"), Color("dfe8ea"), Color("5f8fcb")]
	for f in 4:
		for i in 5:
			for j in 18:
				var a := 2.9 + f * 2.75 + i * 0.49
				var y := 1.3 + j * 0.5
				if y + 0.5 > float(top.call(a)) - 0.5 or y + 0.5 > float(top.call(a + 0.49)) - 0.5: continue
				_face(k, at.call(a, -0.05, y), at.call(a + 0.45, -0.05, y), at.call(a + 0.45, -0.05, y + 0.46), at.call(a, -0.05, y + 0.46), _v(-u, 0.0), glass[absi(hash(Vector3i(f, i * 3 + 1, j * 7))) % glass.size()], false)
		var a0 := 2.85 + f * 2.75
		_face(k, at.call(a0, -0.03, 1.25), at.call(a0 + 2.5, -0.03, 1.25), at.call(a0 + 2.5, -0.03, float(top.call(a0 + 2.5)) - 0.55), at.call(a0, -0.03, float(top.call(a0)) - 0.55), _v(-u, 0.0), Color("39404e"), false)
	for i in 70:                           # single darker and lighter bricks
		var e := i % 2
		var a := 0.4 + fmod(i * 0.618, 1.0) * 23.4
		var y := 1.0 + fmod(i * 0.377, 1.0) * (float(top.call(a)) - 1.8)
		if e == 0 and a > 2.6 and a < 14.0: continue
		if e == 1 and a > 1.8 and a < 5.2 and y < 4.0: continue
		var out := u * (-1.0 if e == 0 else 1.0)
		k.sign_(at.call(a, 0.0 if e == 0 else 11.0, y), out, 0.42, 0.13, brick.darkened(0.12) if i % 3 else brick.lightened(0.18), false, 0.02, false)
	var door: Vector3 = at.call(3.5, 11.0, 0.7)
	k.sign_(door, u, 2.9, 2.85, Color("8a7f72"), false, 0.05)
	for e: float in [-0.65, 0.65]: k.sign_(door + _v(s * e, 0.05), u, 1.2, 2.55, Color("6d6f71"), false, 0.1, false)
	k.sign_(at.call(16.5, 0.0, 1.7), -u, 1.8, 2.0, Color("f0ede4"), false, 0.06)
	for i in 8: k.sign_(at.call(24.3, 1.5 + i * 1.15, 2.1), s, 0.8, 1.1, PANE, false, 0.06)
	for i in 3: k.sign_(at.call(16.5, 0.0, 1.9 + i * 0.62), -u, 1.5, 0.5, PANE, false, 0.1, false)


## The mosque on Hansaallee: a white town house with a bow of dark glass over three storeys, rounded at the top.
static func _moschee(k: Landmarks.Kit) -> void:
	var white := Color("eef1f2")
	var dark := Color("3f4e57")
	var frame := Color("dfe5e8")
	var slate := Color("666d79")
	var a0 := Vector2(-9.2, 7.6)
	var t := Vector2(0.878, 0.4785)
	var o := Vector2(-0.4785, 0.878)
	var at := func(a: float, d: float, y: float) -> Vector3: return _v(a0 + t * a + o * d, y)
	var house := Landmarks._points(PLAN.moschee.house)
	k.prism(house, -0.4, 14.2, {wall = white}, NONE)
	k.prism(Landmarks._points(PLAN.moschee.back), -0.4, 12.4, {wall = white, glass = PANE, h = 3.2, foot = 1.0, top = 0.6, bay = 2.4, gap = 0.55, up = 0.5}, slate)
	var mid := a0 + t * 9.5 - o * 7.0
	k.gable(mid, t, 9.5, 7.0, 14.1, 14.2, 20.5, {wall = white}, slate, 0.0, 0.0, 0.02)
	k.box(a0 + t * 9.5 + o * 0.1, t, 9.5, 0.22, 14.0, 14.3, slate.darkened(0.15))
	if not k.fine:
		k.box(a0 + t * 9.55 + o * 0.2, t, 3.4, 0.4, 3.4, 13.6, dark)
		return
	# ground floor: glass between dark posts
	_face(k, at.call(0.1, 0.06, 0.0), at.call(18.9, 0.06, 0.0), at.call(18.9, 0.06, 3.3), at.call(0.1, 0.06, 3.3), _v(o, 0.0), Color("8f979d"), false)
	for i in 8:
		if i == 4: continue
		k.sign_(at.call(1.35 + i * 2.33, 0.06, 0.35), o, 2.0, 2.5, PANE, false, 0.08)
	k.sign_(at.call(10.67, 0.06, 0.0), o, 1.9, 2.8, Color("d9dee0"), false, 0.08)
	for e: float in [-0.45, 0.45]: k.sign_(at.call(10.67 + e, 0.06, 0.05), o, 0.8, 2.6, dark, false, 0.12, false)
	for e: float in [2.5, 16.9]:           # tall strips of glass beside
		k.sign_(at.call(e, 0.0, 3.9), o, 1.7, 9.8, frame, false, 0.05, false)
		for i in 10: k.sign_(at.call(e, 0.0, 4.0 + i * 0.97), o, 1.5, 0.87, dark if i % 3 else Color("5c7078"), false, 0.08, false)
	var depth := func(a: float) -> float: return 0.06 + 0.95 * sqrt(maxf(0.0, 1.0 - pow((a - 9.55) / 3.6, 2.0)))
	var n := 8
	for i in n:
		var p := 5.95 + 7.2 * i / n
		var q := 5.95 + 7.2 * (i + 1) / n
		var dp: float = depth.call(p)
		var dq: float = depth.call(q)
		var out: Vector2 = (o * (q - p) - t * (dq - dp)).normalized()
		_face(k, at.call(p, dp, 3.35), at.call(q, dq, 3.35), at.call(q, 0.0, 3.35), at.call(p, 0.0, 3.35), Vector3.DOWN, frame.darkened(0.2))
		for f in 9:                        # panes between white bars, a broad band at every floor
			var y0 := 3.35 + f * 1.0
			var solid := f % 3 == 0
			_face(k, at.call(p, dp, y0), at.call(q, dq, y0), at.call(q, dq, y0 + 1.0), at.call(p, dp, y0 + 1.0), _v(out, 0.0), dark if not solid else dark.lightened(0.12), f % 9 == 0)
			k.bar(at.call(p, dp + 0.02, y0), at.call(q, dq + 0.02, y0), 0.08, 0.16 if solid else 0.07, frame, false)
		k.bar(at.call(p, dp + 0.02, 3.35), at.call(p, dp + 0.02, 12.35), 0.08, 0.08, frame, false)
		for j in 3:                        # the round top leans back to the wall
			var w0 := j * PI / 6
			var w1 := (j + 1) * PI / 6
			_face(k, at.call(p, dp * cos(w0), 12.35 + 1.55 * sin(w0)), at.call(q, dq * cos(w0), 12.35 + 1.55 * sin(w0)), at.call(q, dq * cos(w1), 12.35 + 1.55 * sin(w1)), at.call(p, dp * cos(w1), 12.35 + 1.55 * sin(w1)), _v(out, 0.6), [Color("8fb4c6"), Color("a9c9d6"), Color("c4dde4")][j])
			k.bar(at.call(p, dp * cos(w0) + 0.02, 12.35 + 1.55 * sin(w0)), at.call(p, dp * cos(w1) + 0.02, 12.35 + 1.55 * sin(w1)), 0.07, 0.07, frame, false)
		k.bar(at.call(p, dp + 0.03, 12.35), at.call(q, dq + 0.03, 12.35), 0.1, 0.16, frame, false)
	k.bar(at.call(13.15, 0.08, 3.35), at.call(13.15, 0.08, 12.35), 0.08, 0.08, frame, false)
	for i in 5:                            # windows in the roof
		for j in 2:
			if (i + j) % 2: continue
			var a := 2.2 + i * 3.7
			var d0 := -1.6 - j * 2.2
			var y := func(d: float) -> float: return 14.2 - d * 0.9 + 0.07
			_face(k, at.call(a, d0, y.call(d0)), at.call(a + 0.9, d0, y.call(d0)), at.call(a + 0.9, d0 - 1.0, y.call(d0 - 1.0)), at.call(a, d0 - 1.0, y.call(d0 - 1.0)), Vector3.UP, Color("a9c4d6"), false)


# ---------------------------------------------------------------- art in the open

## A body from rings that need not lie above each other: rings = [[middle, half its width along d, half its depth], ...] from below, closed at the top.
static func _loft(k: Landmarks.Kit, rings: Array, d: Vector2, sides: int, col: Color) -> void:
	var q := Vector2(-d.y, d.x)
	var at := func(r: Array, a: float) -> Vector3: return (r[0] as Vector3) + _v(d * cos(a) * float(r[1]) + q * sin(a) * float(r[2]), 0.0)
	for i in range(1, rings.size()):
		var lo: Array = rings[i - 1]
		var hi: Array = rings[i]
		for n in sides:
			var a := n * TAU / sides
			var b := (n + 1) * TAU / sides
			var ns := []
			for w: float in [b, a, a, b]:
				var up: Vector3 = at.call(hi, w) - at.call(lo, w)
				var round_: Vector3 = at.call(lo, w + 0.1) - at.call(lo, w - 0.1)
				ns.append(up.cross(round_).normalized())
			k.quad(at.call(lo, b), at.call(lo, a), at.call(hi, a), at.call(hi, b), col, true, ns)
	var top: Array = rings[-1]
	for n in sides: k.tri(at.call(top, (n + 1) * TAU / sides), at.call(top, n * TAU / sides), top[0], col)


## "Durchdringung" by the Rhine in Oberkassel: two leaning cylinders of steel, as if a third one had been pushed through each.
static func _durchdringung(k: Landmarks.Kit) -> void:
	var steel := Color("aeb6bd")
	var f := Vector2(0.799, 0.602)         # towards the old town on the other bank
	var x := Vector2(-f.y, f.x)
	var r := 0.6
	for e: float in [-1.0, 1.0]:
		var foot := _v(x * 1.75 * e, -0.4)
		var top := _v(x * (0.35 if e < 0.0 else 0.95) * e, 2.75)
		var up := (top - foot).normalized()
		var long := foot.distance_to(top)
		var out := _v((-f * 0.75 + x * 0.66).normalized(), 0.0)      # the side the cut is made from
		out = (out - up * out.dot(up)).normalized()
		var side := up.cross(out)
		var mid := long * (0.5 if e < 0.0 else 0.62)
		var skin := func(a: float, t: float) -> Vector3: return foot + up * t + (out * cos(a) + side * sin(a)) * r
		var n := 40 if k.fine else 12
		for i in n:
			var a := i * TAU / n
			var b := (i + 1) * TAU / n
			var na := out * cos(a) + side * sin(a)
			var nb := out * cos(b) + side * sin(b)
			var ha := sqrt(maxf(0.0, r * r - pow(r - r * cos(a), 2.0))) if cos(a) > 0.0 else 0.0
			var hb := sqrt(maxf(0.0, r * r - pow(r - r * cos(b), 2.0))) if cos(b) > 0.0 else 0.0
			for part: Array in [[0.0, 0.0, mid - ha, mid - hb], [mid + ha, mid + hb, long, long]]:
				var p: Array[Vector3] = [skin.call(b, part[1]), skin.call(a, part[0]), skin.call(a, part[2]), skin.call(b, part[3])]
				if (p[1] - p[0]).cross(p[2] - p[0]).dot(na) > 0.0: k.quad(p[0], p[1], p[2], p[3], steel, true, [nb, na, na, nb])
				else: k.quad(p[1], p[0], p[3], p[2], steel, true, [na, nb, nb, na])
			_face(k, foot + up * long, skin.call(a, long), skin.call(b, long), foot + up * long, up, steel.lightened(0.25))
		for i in 12:                         # the hollow of the cut
			var t0 := -r + i * r / 6.0
			var t1 := t0 + r / 6.0
			var d0 := r - sqrt(maxf(0.0, r * r - t0 * t0))
			var d1 := r - sqrt(maxf(0.0, r * r - t1 * t1))
			var w0 := out * d0 + side * sqrt(maxf(0.0, r * r - d0 * d0))
			var v0 := out * d0 - side * sqrt(maxf(0.0, r * r - d0 * d0))
			var w1 := out * d1 + side * sqrt(maxf(0.0, r * r - d1 * d1))
			var v1 := out * d1 - side * sqrt(maxf(0.0, r * r - d1 * d1))
			var m := foot + up * mid
			_face(k, m + up * t0 + v0, m + up * t0 + w0, m + up * t1 + w1, m + up * t1 + v1, out - up * (t0 + t1) * 0.7, steel.darkened(0.12 + 0.1 * (i / 12.0)))


## The anchor on its boulder at Rheinallee in Heerdt, inside a ring of green bollards.
static func _anker(k: Landmarks.Kit) -> void:
	var iron := Color("2f3338")
	var green := Color("22423a")
	var rock := Color("c9c2b4")
	var d := Vector2(0.98, -0.17)          # from the crown to the ring
	var q := Vector2(-d.y, d.x)
	var last := PackedVector2Array()
	for i in 5:                            # the boulder, a little crooked
		var ring := PackedVector2Array()
		for n in 9:
			ring.append((d * cos(n * TAU / 9) * 0.78 + q * sin(n * TAU / 9) * 0.52) * [1.0, 1.06, 0.98, 0.78, 0.42][i] * (1.0 + 0.13 * sin(n * 2.6 + i * 0.7)))
		var y: float = [-0.2, 0.25, 0.55, 0.82, 0.94][i]
		if i > 0: k.skin(last, [0.0, -0.2, 0.25, 0.55, 0.82][i], ring, y, rock.darkened([0.0, 0.16, 0.06, 0.0, 0.0][i]))
		last = ring
	k.flat(last, 0.94, rock.lightened(0.15))
	k.sign_(_v(q * 0.55 + d * 0.25, 0.42), q, 0.36, 0.24, Color("c8a648"), false, 0.02, false)
	var crown := _v(-d * 0.92, 0.55)
	var head := _v(d * 0.75, 1.32)
	k.bar(crown, head, 0.09, 0.09, iron, true, 0.07, 0.07)
	var cross_ := crown.lerp(head, 0.84)
	var tilt := Vector3(-0.28 * d.x, 1.0, -0.28 * d.y).normalized() * 0.72 + _v(q, 0.0) * 0.12
	k.bar(cross_ - tilt, cross_ + tilt, 0.06, 0.06, iron)
	for e: float in [-1.0, 1.0]:
		k.bar(cross_ + tilt * (e * 1.0), cross_ + tilt * (e * 1.09), 0.12, 0.12, iron)
		var elbow := crown + _v(q * 0.34 * e + d * 0.08, 0.0)
		var tip := crown + _v(q * 0.6 * e + d * 0.3, 0.02)
		k.bar(crown, elbow, 0.1, 0.1, iron)
		k.bar(elbow, tip, 0.09, 0.09, iron, true, 0.05, 0.05)
		k.bar(tip - _v(d * 0.02 + q * e * 0.16, 0.0), tip, 0.05, 0.26, iron, true, 0.05, 0.05)
	for i in 8:                            # the ring at the end of the shank
		var a := i * TAU / 8
		var b := (i + 1) * TAU / 8
		var o := head + _v(d * 0.13, 0.06)
		k.bar(o + _v(d * cos(a) * 0.13, sin(a) * 0.13), o + _v(d * cos(b) * 0.13, sin(b) * 0.13), 0.04, 0.04, iron, false)
	for i in 6:
		var p := Vector2.from_angle(0.4 + i * TAU / 6) * 2.05
		k.turned(p, [[0.1, -0.2], [0.1, 0.12, green], [0.055, 0.16, green], [0.055, 0.84, green], [0.085, 0.9, green], [0.085, 0.96, green], [0.01, 1.0, green]], 8)


## The kneeling figure with open arms before the church in the bunker, on a plinth of red brick.
static func _handweiser(k: Landmarks.Kit) -> void:
	var bronze := Color("3f4644")
	var brick := Color("a4503c")
	var out := Vector2(-0.2, 0.98)
	var x := Vector2(-out.y, out.x)
	k.box(Vector2.ZERO, x, 0.5, 0.5, -0.3, 1.3, brick)
	if k.fine:
		for i in 8:
			for f in 4:
				var o := x.rotated(f * PI / 2)
				k.sign_(_v(o * 0.5, 0.1 + i * 0.16), o, 1.0, 0.022, Color("d2b9a4"), false, 0.006, false)
				for n in 3: k.sign_(_v(o * 0.5 + Vector2(-o.y, o.x) * ((n - 1) * 0.34 + (0.17 if i % 2 else 0.0) - 0.08), 0.1 + i * 0.16), o, 0.02, 0.16, Color("d2b9a4"), false, 0.006, false)
	k.box(Vector2.ZERO, x, 0.4, 0.36, 1.3, 1.36, bronze.darkened(0.2))
	_loft(k, [[_v(out * 0.04, 1.36), 0.33, 0.32], [_v(out * 0.08, 1.52), 0.31, 0.33], [_v(out * 0.02, 1.72), 0.24, 0.24], [_v(-out * 0.02, 1.95), 0.24, 0.17], [_v(-out * 0.02, 2.22), 0.27, 0.15], [_v(-out * 0.01, 2.36), 0.12, 0.1], [_v(Vector2.ZERO, 2.42), 0.07, 0.08]], x, 12, bronze)
	for e: float in [-1.0, 1.0]:           # arms with wide sleeves that hang like a cloak
		var line := [[0.0, 2.33, 1.8], [0.2, 2.34, 1.8], [0.38, 2.33, 1.86], [0.56, 2.33, 1.97], [0.72, 2.35, 2.12], [0.86, 2.37, 2.24], [0.9, 2.37, 2.31], [1.03, 2.39, 2.34]]
		for i in range(1, line.size()):
			var a: Array = line[i - 1]
			var b: Array = line[i]
			var pa := x * e * float(a[0]) + out * (0.06 + 0.12 * float(a[0]))
			var pb := x * e * float(b[0]) + out * (0.06 + 0.12 * float(b[0]))
			var ta := 0.13 - 0.09 * float(a[0])
			var tb := 0.13 - 0.09 * float(b[0])
			var tone := bronze.lightened(0.05 * (i % 2))
			for f: float in [-1.0, 1.0]:
				_face(k, _v(pa + out * ta * f, a[2]), _v(pb + out * tb * f, b[2]), _v(pb + out * tb * f, b[1]), _v(pa + out * ta * f, a[1]), _v(out * f, 0.0), tone)
			_face(k, _v(pa - out * ta, a[1]), _v(pb - out * tb, b[1]), _v(pb + out * tb, b[1]), _v(pa + out * ta, a[1]), Vector3.UP, tone)
			_face(k, _v(pa - out * ta, a[2]), _v(pb - out * tb, b[2]), _v(pb + out * tb, b[2]), _v(pa + out * ta, a[2]), Vector3.DOWN, tone)
	_loft(k, [[_v(out * 0.01, 2.38), 0.07, 0.08], [_v(out * 0.03, 2.45), 0.1, 0.11], [_v(out * 0.02, 2.57), 0.115, 0.125], [_v(Vector2.ZERO, 2.66), 0.09, 0.1], [_v(Vector2.ZERO, 2.7), 0.03, 0.03]], x, 10, bronze)


## "First Appearance, Second Thoughts" at Seestern: a golden stack that seems to turn as it grows.
static func _goldstapel(k: Landmarks.Kit) -> void:
	var gold := Color("d9a04a")
	var d := Vector2(0.94, 0.34)
	var rings := []
	# height, left edge, right edge in fiftieths of a metre, read from a photo
	var seen := [[-10, -38, 40], [0, -38, 40], [8, -44, 46], [18, -50, 48], [27, -38, 44], [38, -56, 50], [56, -66, 52], [66, -58, 45], [76, -66, 50], [88, -56, 44], [97, -70, 28], [107, -46, 6], [115, -74, 10], [123, -90, 16],
			[131, -76, 17], [140, -86, 26], [152, -96, 34], [166, -102, 44], [182, -94, 56], [202, -78, 68], [222, -36, 68], [236, 4, 62], [244, 24, 46]]
	var fine_ := 4 if k.fine else 1
	for i in range(1, seen.size()):
		for j in fine_ + (1 if i == seen.size() - 1 else 0):
			var s: Array = [0.0, 0.0, 0.0]
			for n in 3: s[n] = cubic_interpolate(seen[i - 1][n], seen[i][n], seen[maxi(i - 2, 0)][n], seen[mini(i + 1, seen.size() - 1)][n], float(j) / fine_)
			var wide := (float(s[2]) - float(s[1])) / 100.0
			var sway := sin(float(s[0]) * 0.035) * 0.3
			rings.append([_v(d * (float(s[1]) + float(s[2])) / 100.0 + Vector2(-d.y, d.x) * sway, float(s[0]) / 48.8), wide, wide * (0.86 + 0.16 * cos(float(s[0]) * 0.11))])
	_loft(k, rings, d, 24 if k.fine else 8, gold)


## "Schutzsegel" in the green of Lörick: a sail of steel sheet on a mast, with small squares that tremble on rods before it.
static func _schutzsegel(k: Landmarks.Kit) -> void:
	var steel := Color("b9c0c4")
	var d := Vector2(0.94, -0.34)
	var q := Vector2(-d.y, d.x)
	k.turned(Vector2.ZERO, [[0.2, -0.2], [0.19, 0.0, steel], [0.08, 1.4, steel], [0.045, 1.42, steel], [0.045, 5.75, steel], [0.01, 5.8, steel]], 10)
	var at := func(u: float, v: float) -> Vector3:                                          # u from the pointed end to the open one, v from below
		var half := pow(sin(minf(u, 0.86) / 0.86 * PI / 2), 0.8) * (1.0 - 0.25 * maxf(0.0, u - 0.86) / 0.14)
		return _v(d * (-1.65 + 2.45 * u - 0.12 * absf(v)) - q * (0.1 + 0.55 * (1.0 - v * v) * sin(minf(u * 1.15, 1.0) * PI / 2)), 4.72 + v * 1.12 * half + 0.25 * (u - 0.5))
	for i in 9:
		for j in 8:
			var a: Vector3 = at.call(i / 9.0, j / 4.0 - 1.0)
			var b: Vector3 = at.call((i + 1) / 9.0, j / 4.0 - 1.0)
			var c: Vector3 = at.call((i + 1) / 9.0, (j + 1) / 4.0 - 1.0)
			var e: Vector3 = at.call(i / 9.0, (j + 1) / 4.0 - 1.0)
			_face(k, a, b, c, e, _v(q, 0.0), steel.darkened(0.05 * ((i + j) % 2)), false)
			_face(k, a - _v(q * 0.03, 0.0), b - _v(q * 0.03, 0.0), c - _v(q * 0.03, 0.0), e - _v(q * 0.03, 0.0), _v(-q, 0.0), steel.darkened(0.15))
	for s: Array in [[-0.78, 6.7, 0.24], [-0.6, 7.1, 0.3], [-0.68, 6.05, 0.22], [0.02, 6.95, 0.22], [0.12, 6.5, 0.3], [0.08, 5.9, 0.2], [-1.0, 4.95, 0.34], [-0.42, 5.05, 0.34], [-0.02, 5.0, 0.28], [0.2, 4.75, 0.28], [-0.02, 4.45, 0.24], [0.28, 4.3, 0.24]]:
		var o := _v(d * float(s[0]) + q * 0.28, 0.0)
		var r: float = s[2]
		k.bar(o + Vector3.UP * 4.1, o + Vector3.UP * (float(s[1]) - r), 0.018, 0.018, steel.darkened(0.2), false)
		var x := _v(d * r * 0.62, 0.0)
		for side: float in [1.0, -1.0]:
			var m := o + Vector3.UP * float(s[1]) + _v(q * 0.012 * side, 0.0)
			_face(k, m - Vector3.UP * r, m + x - Vector3.UP * r * 0.25, m + Vector3.UP * r, m - x + Vector3.UP * r * 0.25, _v(q * side, 0.0), steel.lightened(0.35), side > 0.0)


## The anvil of the old steel foundry in the park of Lörick, on a round stone.
static func _amboss(k: Landmarks.Kit) -> void:
	var stone := Color("b9a98c")
	var rust := Color("6f4a3f")
	var d := Vector2(0.8, 0.6)
	k.turned(Vector2.ZERO, [[0.42, -0.2], [0.42, 1.16, stone], [0.39, 1.17, stone.darkened(0.3)], [0.39, 1.2, stone.darkened(0.3)], [0.43, 1.2, stone.darkened(0.1)], [0.43, 1.38, stone.darkened(0.1)], [0.0, 1.39, stone.darkened(0.05)]], 20)
	var q := Vector2(-d.y, d.x)
	k.sign_(_v(q * 0.4, 0.5), q, 0.42, 0.5, Color("5a4238"), false, 0.04)
	k.box(Vector2.ZERO, d, 0.27, 0.17, 1.38, 1.47, rust)
	k.skin(Landmarks._rect(Vector2.ZERO, d, 0.23, 0.15), 1.47, Landmarks._rect(Vector2.ZERO, d, 0.17, 0.12), 1.58, rust)
	k.skin(Landmarks._rect(Vector2.ZERO, d, 0.17, 0.12), 1.58, Landmarks._rect(Vector2.ZERO, d, 0.27, 0.14), 1.68, rust)
	k.box(Vector2.ZERO, d, 0.27, 0.14, 1.68, 1.8, rust)
	for e: float in [-1.0, 1.0]: k.bar(_v(d * 0.27 * e, 1.73), _v(d * 0.66 * e, 1.775), 0.26, 0.14, rust.lightened(0.05), true, 0.03, 0.03)


## The boys of Düsseldorf who turn cartwheels, cut from red steel.
static func _radschlaeger(k: Landmarks.Kit, d := Vector2(0.9, 0.44)) -> void:
	var red := Color("8d3b35")
	var q := Vector2(-d.y, d.x)
	k.box(Vector2.ZERO, d, 0.62, 0.3, -0.5, 0.05, Color("d5d2ca"))
	var at := func(u: float, y: float) -> Vector3: return _v(d * u, y)
	for s: Array in [[0.0, 0.05, 0.02, 0.75, 0.2, 0.26], [0.02, 0.75, 0.06, 1.55, 0.3, 0.3], [0.06, 1.55, 0.0, 2.5, 0.28, 0.2], [0.12, 2.5, -0.24, 2.5, 0.2, 0.14],
			[0.08, 1.4, 1.12, 1.36, 0.3, 0.2], [1.08, 1.46, 1.12, 1.12, 0.2, 0.14], [0.02, 1.2, -0.62, 1.26, 0.28, 0.2], [-0.62, 1.26, -1.12, 1.36, 0.2, 0.1]]:
		k.bar(at.call(s[0], s[1]), at.call(s[2], s[3]), 0.24, s[4], red, true, 0.24, s[5])
	var head: Vector3 = at.call(-0.42, 0.86)
	for i in 10:                             # a round head, as flat as the rest
		var a := i * TAU / 10
		var b := (i + 1) * TAU / 10
		var pa := head + _v(d * cos(a), sin(a)) * 0.22 - head * 0.0
		var pb := head + _v(d * cos(b), sin(b)) * 0.22
		_face(k, pa - _v(q * 0.12, 0.0), pb - _v(q * 0.12, 0.0), pb + _v(q * 0.12, 0.0), pa + _v(q * 0.12, 0.0), pa - head, red)
		for e: float in [-1.0, 1.0]: _face(k, head + _v(q * 0.12 * e, 0.0), pa + _v(q * 0.12 * e, 0.0), pb + _v(q * 0.12 * e, 0.0), head + _v(q * 0.12 * e, 0.0), _v(q * e, 0.0), red)
	k.bar(head, at.call(-0.05, 1.15), 0.2, 0.2, red)
	for e: float in [-1.0, 1.0]:
		for i in 4: k.disc(at.call(0.1 - i * 0.1, 1.42 - i * 0.11), q * e, 0.055 - i * 0.008, Color("e9dcd4"), 0.165)


static func _radschlaeger_2(k: Landmarks.Kit) -> void:
	_radschlaeger(k, Vector2(0.3, 0.95))


## "Figuren vor Block" in the Prinzenpark: four thin people of bronze, and the block one of them seems to have stepped out of.
static func _figuren(k: Landmarks.Kit) -> void:
	var bronze := Color("35312f")
	for s: Array in [[-2.1, 0.2, 2.3], [-1.35, -1.3, 2.15], [0.0, 0.7, 2.3], [0.35, -0.9, 2.2]]:
		var p := Vector2(s[0], s[1])
		var h: float = s[2]
		var d := Vector2.from_angle(p.x * 1.7)
		k.turned(p, [[0.17, -0.1], [0.16, 0.06, bronze], [0.02, 0.08, bronze]], 9)
		_loft(k, [[_v(p, 0.04), 0.085, 0.08], [_v(p, h * 0.3), 0.075, 0.07], [_v(p, h * 0.5), 0.1, 0.085], [_v(p, h * 0.62), 0.08, 0.07], [_v(p, h * 0.8), 0.14, 0.085], [_v(p, h * 0.85), 0.05, 0.05], [_v(p, h * 0.88), 0.05, 0.05], [_v(p, h * 0.94), 0.08, 0.095], [_v(p, h), 0.03, 0.035]], d, 9, bronze)
	var c := Vector2(1.55, -0.7)
	k.box(c, Vector2.RIGHT, 0.5, 0.5, -0.2, 2.05, bronze)
	k.sign_(_v(c - Vector2(0.5, 0.0), 0.1), Vector2.LEFT, 0.42, 1.8, Color("141316"), true, 0.02, false)
	for i in 14:                             # rough skin
		var o := Vector2.RIGHT.rotated((i % 4) * PI / 2)
		if o.x < -0.5: continue
		k.sign_(_v(c + o * 0.5 + Vector2(-o.y, o.x) * (fmod(i * 0.37, 0.8) - 0.4), 0.2 + fmod(i * 0.43, 1.6)), o, 0.16, 0.22, bronze.lightened(0.07), false, 0.03)
