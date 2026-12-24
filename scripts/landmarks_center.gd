class_name LandmarksCenter extends RefCounted
## Sights of the right bank: what stands around the famous streets and squares of the city centre. One landmark holds the small
## things of a whole quarter, so that it costs one draw call. Landmarks.SITES names them, Landmarks.meshes() calls the functions here.
##
## Sources: OSM positions and outlines, survey (heights, walls of the bridges), looks from photos on Wikimedia Commons, December 2026.
##
##   koe               bridge walls and fountains from the survey, water from OSM. Arches, lamps and the number of balusters after photos,
##                     their sizes and the places of the lamps along the water estimated.

const STONE := Color("cfc8b8")
const LIGHT := Color("e2dccd")
const IRON := Color("2f3a3a")
const BRONZE := Color("5d7f72")
const DARK_BRONZE := Color("4a4a42")


# ---------------------------------------------------------------- tools

## City metres of a site.
static func _home(id: String) -> Vector2:
	return Landmarks.to_city(Landmarks.SITES[id].at[0], Landmarks.SITES[id].at[1])


## Height of the land, city metres.
static func _land(p: Vector2, otherwise: float) -> float:
	var city: Variant = Streets.terrain()
	return city.height(p) if city else otherwise


## A stone balustrade from a to b, whose foot stands at ya and yb. It is `down` metres deep in the ground.
static func _balustrade(k: Landmarks.Kit, a: Vector2, b: Vector2, ya: float, yb: float, down := 0.2, posts := 4.0) -> void:
	var u := (b - a).normalized()
	var long := a.distance_to(b)
	var at := func(d: float, y: float) -> Vector3:
		var p := a + u * d
		return Vector3(p.x, lerpf(ya, yb, d / long) + y, p.y)
	k.bar(at.call(0.0, 0.11 - down / 2.0), at.call(long, 0.11 - down / 2.0), 0.42, 0.22 + down, STONE)
	k.bar(at.call(0.0, 0.93), at.call(long, 0.93), 0.40, 0.16, LIGHT)
	var n := maxi(1, roundi(long / posts))
	for i in n + 1:
		k.bar(at.call(long * i / n, -down), at.call(long * i / n, 1.08), 0.5, 0.5, LIGHT)
	if not k.fine: return
	var each := roundi(long / 0.42)
	for i in each:
		var d := (i + 0.5) * long / each
		k.bar(at.call(d, 0.2), at.call(d, 0.56), 0.10, 0.10, LIGHT, false, 0.19, 0.19)
		k.bar(at.call(d, 0.56), at.call(d, 0.88), 0.19, 0.19, LIGHT, false, 0.10, 0.10)


## The lantern of the Königsallee: a stone column with two lanterns hanging from an iron arm along d.
static func _koe_lamp(k: Landmarks.Kit, p: Vector2, y: float, d: Vector2) -> void:
	k.box(p, d, 0.26, 0.26, y - 0.3, y + 0.55, STONE)
	k.turned(p, [[0.17, y + 0.5], [0.13, y + 3.5, LIGHT], [0.22, y + 3.6, LIGHT], [0.2, y + 3.8, LIGHT], [0.03, y + 4.15, IRON]], 6)
	var x := Vector3(d.x, 0, d.y)
	var top := Vector3(p.x, y + 3.7, p.y)
	k.bar(top - x * 0.75, top + x * 0.75, 0.06, 0.06, IRON, false)
	for e: float in [-1.0, 1.0]:
		var q := p + d * e * 0.7
		k.turned(q, [[0.02, y + 2.93], [0.12, y + 3.0, IRON], [0.18, y + 3.42, Furniture.BULB], [0.23, y + 3.44, IRON], [0.04, y + 3.68, IRON]], 6)


## A person or saint as a statue of a few blocks, 1.8 m tall at size 1, looking along d.
static func _figure(k: Landmarks.Kit, p: Vector3, d: Vector2, size: float, col: Color, arm := 0.0) -> void:
	var f := Vector3(d.x, 0, d.y)
	var x := Vector3(-d.y, 0, d.x)
	for e: float in [-1.0, 1.0]:
		k.bar(p + x * e * 0.11 * size, p + x * e * 0.09 * size + Vector3.UP * 0.86 * size, 0.17 * size, 0.2 * size, col, true)
		var hand := p + (x * e * 0.32 + Vector3.UP * 0.82 + f * 0.1) * size
		if arm != 0.0 and e == signf(arm): hand = p + (x * e * 0.42 + Vector3.UP * (1.0 + absf(arm)) + f * 0.35) * size
		k.bar(p + (x * e * 0.22 + Vector3.UP * 1.42) * size, hand, 0.11 * size, 0.11 * size, col, false)
	k.bar(p + Vector3.UP * 0.82 * size, p + Vector3.UP * 1.48 * size, 0.34 * size, 0.22 * size, col, true, 0.46 * size, 0.24 * size)
	k.turned(Vector2(p.x, p.z), [[0.05 * size, p.y + 1.45 * size], [0.11 * size, p.y + 1.56 * size, col], [0.12 * size, p.y + 1.7 * size, col], [0.02, p.y + 1.82 * size, col]], 6)


# ---------------------------------------------------------------- Königsallee

## The three bridges over the canal with their flat arches and balustrades, a kerb along the water, lanterns, the fountain of the
## Corneliusplatz and the lion at the southern end.
static func _koe(k: Landmarks.Kit) -> void:
	var o := _home("koe")
	var base: float = Landmarks.SITES.koe.base
	# [x at both ends, z of its northern and southern wall, height of the deck, water from x to x]
	for b: Array in [[1992.5, 2026.5, 1731.6, 1743.6, 35.97, 1996.2, 2022.0], [1989.0, 2023.0, 1874.6, 1898.9, 36.5, 1995.9, 2018.6], [1990.2, 2014.6, 2051.5, 2058.9, 36.72, 1991.8, 2012.9]]:
		var deck: float = b[4] - base
		for side in 2:
			var z: float = b[2 + side] - o.y
			var out := -1.0 if side == 0 else 1.0
			var n := 16
			var mid: float = (b[5] + b[6]) / 2.0 - o.x
			var half: float = (b[6] - b[5]) / 2.0
			var soffit := func(x: float) -> float:
				var t := clampf(absf(x - mid) / half, 0.0, 1.0)
				return lerpf(deck - 0.62, 0.12, 1.0 - sqrt(1.0 - t * t * 0.96)) if t < 1.0 else -0.6
			for i in n:
				var x0 := mid - half + 2.0 * half * i / n
				var x1 := mid - half + 2.0 * half * (i + 1) / n
				var p := [Vector3(x0, soffit.call(x0 + 0.01), z), Vector3(x1, soffit.call(x1 - 0.01), z), Vector3(x1, deck + 0.02, z), Vector3(x0, deck + 0.02, z)]
				var ring := [p[0] + Vector3.UP * 0.32, p[1] + Vector3.UP * 0.32]
				if side == 1: k.quad(p[0], p[1], p[2], p[3], STONE)
				else: k.quad(p[1], p[0], p[3], p[2], STONE)
				var f := Vector3(0, 0, out * 0.06)
				if side == 1: k.quad(p[0] + f, p[1] + f, ring[1] + f, ring[0] + f, LIGHT, false)
				else: k.quad(p[1] + f, p[0] + f, ring[0] + f, ring[1] + f, LIGHT, false)
				# below the arch, as deep as the wall
				var deep := Vector3(0, 0, -out * 1.2)
				if side == 1: k.quad(p[0] + deep, p[1] + deep, p[1], p[0], STONE.darkened(0.2), false)
				else: k.quad(p[0], p[1], p[1] + deep, p[0] + deep, STONE.darkened(0.2), false)
			for e in 2:                    # from the arch to the end of the balustrade
				var x0: float = [b[0] - o.x, mid + half][e]
				var x1: float = [mid - half, b[1] - o.x][e]
				k.box(Vector2((x0 + x1) / 2.0, z - out * 0.2), Vector2.RIGHT, (x1 - x0) / 2.0, 0.2, -0.8, deck + 0.02, STONE)
			_balustrade(k, Vector2(b[0] - o.x, z - out * 0.2), Vector2(b[1] - o.x, z - out * 0.2), deck, deck, 0.1, 5.5)
			for x: float in [b[0] - o.x, b[1] - o.x]:
				_koe_lamp(k, Vector2(x, z - out * 0.2), deck + 0.1, Vector2.RIGHT)
		if b[3] - b[2] < 9.0:              # the footbridge is wider than its path in the map
			k.box(Vector2((b[0] + b[1]) / 2.0 - o.x, (b[2] + b[3]) / 2.0 - o.y), Vector2.RIGHT, (b[1] - b[0]) / 2.0, (b[3] - b[2]) / 2.0 - 0.3, deck - 0.6, deck - 0.09, Color("b7b2ab"), false)
	# a kerb of stone where the grass ends at the water
	var west := [[1998.8, 1628.0], [1995.9, 1870.3], [1995.0, 1903.8], [1991.3, 2055.0], [1990.8, 2060.7], [1987.8, 2214.7]]
	var east := [[2023.3, 1627.8], [2021.1, 1730.2], [2018.4, 1871.3], [2014.1, 2051.3], [2012.9, 2061.7], [2010.7, 2217.5]]
	for line: Array in [west, east]:
		for i in line.size() - 1:
			var a := Vector2(line[i][0], line[i][1]) - o
			var b := Vector2(line[i + 1][0], line[i + 1][1]) - o
			k.bar(Vector3(a.x, 0.02, a.y), Vector3(b.x, 0.12, b.y), 0.45, 0.6, Color("b9b2a3"))
	# lanterns between the trees
	var net := Streets.shared()
	var trees := net.trees_in(Rect2(1965.0, 1600.0, 90.0, 640.0)) if net else []
	for e in 2:
		for i in 14:
			var z := 1650.0 + i * 40.0
			if [1737.6, 1886.5, 2055.0].any(func(x: float) -> bool: return absf(x - z) < 16.0): continue
			var best := Vector2.ZERO
			var room := -1.0
			for j in 17:
				var p := Vector2(lerpf([1990.5, 2027.4][e], [1983.8, 2018.8][e], (z - 1650.0) / 540.0), z - 8.0 + j)
				var free := 99.0
				for t: Array in trees: free = minf(free, p.distance_to(t[0]))
				if free > room:
					room = free
					best = p
			_koe_lamp(k, best - o, _land(best, 36.2) - base, Vector2.DOWN)
	_bowls(k, Vector2(2012.6, 1557.0) - o, _land(Vector2(2012.6, 1549.0), 36.6) - base)
	# the lion of the Bergisches Land above the southern end of the water
	var end := Vector2(1999.3, 2230.5) - o
	var y := 2.9
	_balustrade(k, end + Vector2(-13.5, -4.5), end + Vector2(-5.0, -6.5), y, y, 3.2)
	_balustrade(k, end + Vector2(-5.0, -6.5), end + Vector2(5.0, -6.5), y, y, 3.2)
	_balustrade(k, end + Vector2(5.0, -6.5), end + Vector2(13.0, -4.5), y, y, 3.2)
	_lion(k, end + Vector2(0, 4.5), y - 0.2)


## Three bowls one above the other on the Corneliusplatz, with children sitting at the foot of the column.
static func _bowls(k: Landmarks.Kit, p: Vector2, y: float) -> void:
	k.turned(p, [[5.0, y - 0.6], [5.0, y + 0.5, STONE], [5.15, y + 0.52, LIGHT], [5.15, y + 0.68, LIGHT], [4.7, y + 0.68, LIGHT], [4.7, y + 0.4, STONE], [0.1, y + 0.42, Color("6fb7d2")]], 20)
	k.turned(p, [[1.1, y + 0.3], [0.9, y + 1.1, BRONZE], [0.38, y + 1.3, BRONZE], [0.34, y + 2.4, BRONZE], [2.2, y + 2.95, BRONZE], [2.35, y + 3.05, BRONZE], [2.2, y + 3.06, BRONZE], [0.3, y + 3.0, Color("9fd4e6")], [0.24, y + 4.2, BRONZE], [1.05, y + 4.5, BRONZE], [1.12, y + 4.56, BRONZE], [0.2, y + 4.55, Color("9fd4e6")], [0.14, y + 5.1, BRONZE], [0.02, y + 5.5, BRONZE]], 16)
	for i in 4:
		var d := Vector2.from_angle(i * PI / 2 + 0.4)
		_figure(k, Vector3(p.x + d.x * 1.25, y + 0.7, p.y + d.y * 1.25), d, 0.75, BRONZE, 0.5)
	for i in 14 if k.fine else 0:          # thin threads of water over the rims
		var d := Vector2.from_angle(i * TAU / 14)
		k.bar(Vector3(p.x + d.x * 2.36, y + 3.04, p.y + d.y * 2.36), Vector3(p.x + d.x * 2.75, y + 0.45, p.y + d.y * 2.75), 0.07, 0.07, Color("d8f2fa"), false)


## A walking lion of bronze on a tall plinth, looking north along the water.
static func _lion(k: Landmarks.Kit, p: Vector2, y: float) -> void:
	k.box(p, Vector2.DOWN, 1.9, 1.0, y - 0.6, y + 1.7, STONE)
	k.box(p, Vector2.DOWN, 2.05, 1.12, y + 1.7, y + 1.95, LIGHT)
	var at := func(f: float, s: float, h: float) -> Vector3: return Vector3(p.x + s, y + 1.95 + h, p.y - f)
	k.bar(at.call(-1.1, 0.0, 1.15), at.call(0.6, 0.0, 1.25), 0.62, 0.68, DARK_BRONZE)
	k.bar(at.call(0.45, 0.0, 1.35), at.call(1.15, 0.0, 1.75), 0.9, 0.95, DARK_BRONZE, true, 0.75, 0.8)
	k.bar(at.call(1.1, 0.0, 1.8), at.call(1.6, 0.0, 1.72), 0.46, 0.46, DARK_BRONZE, true, 0.3, 0.3)
	for f: Array in [[-1.1, 0.24, -0.15], [-0.95, -0.24, 0.2], [0.65, 0.26, 0.35], [0.5, -0.26, -0.2]]:
		k.bar(at.call(f[0], f[1], 1.05), at.call(f[0] + f[2], f[1], 0.0), 0.26, 0.28, DARK_BRONZE)
	k.bar(at.call(-1.4, 0.0, 1.3), at.call(-1.9, 0.0, 0.7), 0.1, 0.1, DARK_BRONZE, false)
	k.bar(at.call(-1.9, 0.0, 0.7), at.call(-2.2, 0.0, 1.2), 0.1, 0.14, DARK_BRONZE, false)
