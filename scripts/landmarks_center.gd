class_name LandmarksCenter extends RefCounted
## Sights of the right bank: what stands around the famous streets and squares of the city centre. One landmark holds the small
## things of a whole quarter, so that it costs one draw call. Landmarks.SITES names them, Landmarks.meshes() calls the functions here.
##
## Sources: OSM positions and outlines, survey (heights, walls of the bridges), looks from photos on Wikimedia Commons, December 2026.
##
##   koe               bridge walls and fountains from the survey, water from OSM. Arches, lamps and the number of balusters after photos,
##                     their sizes and the places of the lamps along the water estimated.
##   carlsplatz        square from OSM; number, places and wares of the stalls estimated.
##   promenade         walls from the survey; benches, lamps, vault doors and sunshades estimated.
##   altstadt          fountain and monument from OSM; pub tables estimated.
##   marktplatz        lanterns and railing from OSM, their shape after photos.
##   k20, andreas      outlines and heights from the survey, fronts and towers simplified from memory.
##   ratinger_tor      two houses from the survey, columns estimated.
##   jaegerhof         outline and height from the survey, windows, roof and balcony estimated.
##   hafen             crane from OSM, its shape estimated; railing, bollards, lamps and tables along the quay estimated.
##   rheinterrasse     outline and heights from the survey, round hall after the aerial photo, fronts after photos; river side estimated.
##   aquazoo           outline from the survey, pyramids after the aerial photo, the rest after photos; heights estimated.
##   nordpark, nordpark_platz, rosse   pools, pergolas, hall and statues from OSM and survey, their looks after photos and the aerial photo; flowers,
##                     rocks, lanterns and pines estimated.
##   pillars_*         places and names from OSM ("Säulenheilige"), clothes and the way they look estimated.
##   hofgarten_art, ehrenhof_art, kaiser, industrie    places from OSM and survey, figures simplified, sizes estimated.
##   xmas_*, wheel     only with the Christmas lights; places and sizes estimated.

const STONE := Color("cfc8b8")
const LIGHT := Color("e2dccd")
const IRON := Color("2f3a3a")
const BRONZE := Color("5d7f72")
const DARK_BRONZE := Color("4a4a42")
const GREEN := Color("8cc7ae")
const FOAM := Color("eaf6fc")
const GRIT := Color("cfa283")                    # its stuff is in OsmLand.MADE
## The Nordpark: middle of the round flower garden, edge of the pool on the great square, the square itself and the pergolas around it.
const ROUNDEL := Vector2(-277.6, -1884.0)
const POOL := [-3.7, -1950.4, -3.8, -1952.2, -3.2, -1953.8, -2.0, -1955.2, -0.5, -1955.9, 23.6, -1960.7, 25.2, -1960.7, 26.4, -1960.2, 27.7, -1959.0, 28.3, -1958.0, 28.6, -1957.2,
	33.3, -1933.4, 33.2, -1931.8, 32.7, -1930.6, 31.5, -1929.1, 30.5, -1928.5, 29.5, -1928.2, 6.0, -1923.6, 4.4, -1923.7, 3.2, -1924.1, 1.8, -1925.3, 1.2, -1926.3, 0.9, -1927.1]
const SQUARE := [-33.9, -1992.7, -17.5, -1995.9, -17.0, -2009.5, 17.3, -2016.2, 23.8, -2004.1, 40.3, -2007.2, 63.2, -1891.5, 44.0, -1887.7, 41.0, -1872.0, 10.0, -1870.0, 8.4, -1880.5, -11.0, -1876.9, -19.5, -1919.8, -25.5, -1949.9]
const PERGOLAS := [[Vector2(-22.6, -1951.0), Vector2(-30.3, -1990.5), Vector2(-17.4, -1993.0)], [Vector2(-16.3, -1920.0), Vector2(-8.6, -1880.5), Vector2(7.2, -1883.5)],
	[Vector2(24.9, -2001.3), Vector2(38.0, -2003.8), Vector2(45.6, -1964.6)], [Vector2(44.0, -1890.7), Vector2(59.7, -1893.8), Vector2(51.7, -1933.2)]]
const GOLD := Color("e8b83c")
## The Marktplatz: its four lanterns, and the corners of the railing around Jan Wellem.
const LANTERNS := [Vector2(1522.8, 1569.1), Vector2(1524.4, 1579.4), Vector2(1535.0, 1567.4), Vector2(1536.5, 1577.5)]
const RAILING := [Vector2(1523.48, 1569.4), Vector2(1534.7, 1567.88), Vector2(1535.97, 1577.23), Vector2(1524.76, 1578.77)]


# ---------------------------------------------------------------- paving

## Middle of the upper promenade from the Mannesmannufer to the great stairs, with the metres to the river side and to the town
## side that carry its paving of waves. Everything in the old town that is paved is laid with small stones.
const WAVES := [[1262.0, 1984.0, 9.0, 7.0], [1292.0, 1909.0, 9.0, 7.0], [1338.0, 1797.0, 10.0, 8.0], [1371.0, 1712.0, 11.0, 10.0], [1397.0, 1650.0, 13.0, 12.0],
	[1407.0, 1609.0, 14.0, 13.0], [1421.0, 1559.0, 15.0, 13.0], [1430.0, 1518.0, 15.0, 13.0], [1440.0, 1482.0, 17.0, 8.0]]
const WAVE_BOX := Rect2(1240, 1475, 220, 515)
const OLD_TOWN := [1440.0, 1100.0, 1700.0, 1140.0, 1760.0, 1230.0, 1790.0, 1500.0, 1770.0, 1860.0, 1620.0, 1935.0, 1440.0, 1935.0, 1395.0, 1760.0, 1450.0, 1480.0]
const WAVE := 253.0 / 255.0               # alpha of the quay in the waves of the promenade, see shaders/cel.gdshader


static func _wave_ring() -> PackedVector2Array:
	var west := PackedVector2Array()
	var east := PackedVector2Array()
	for i in WAVES.size():
		var a := Vector2(WAVES[maxi(i - 1, 0)][0], WAVES[maxi(i - 1, 0)][1])
		var b := Vector2(WAVES[mini(i + 1, WAVES.size() - 1)][0], WAVES[mini(i + 1, WAVES.size() - 1)][1])
		var p := Vector2(WAVES[i][0], WAVES[i][1])
		var out := (b - a).normalized().orthogonal()
		if out.x > 0.0: out = -out
		west.append(p + out * float(WAVES[i][2]))
		east.append(p - out * float(WAVES[i][3]))
	east.reverse()
	return west + east


## Marks the paved places of the ground picture that have a pattern of their own.
static func pave(key: Vector2i, kinds: Image) -> void:
	var box := Rect2(Vector2(key) * OsmLand.SIZE, Vector2.ONE * OsmLand.SIZE)
	for part: Array in [[Landmarks._points(OLD_TOWN), OsmLand.Stuff.COBBLES], [_wave_ring(), OsmLand.Stuff.WAVES]]:
		var ring: PackedVector2Array = part[0]
		var frame := PackedVector2Array([box.position, Vector2(box.end.x, box.position.y), box.end, Vector2(box.position.x, box.end.y)])
		for piece: PackedVector2Array in Geometry2D.intersect_polygons(ring, frame):
			var mask := Image.create_empty(OsmLand.PX, OsmLand.PX, false, Image.FORMAT_R8)
			OsmLand._fill(null, mask, box.position, [piece], Color.WHITE, OsmLand.Kind.HARD)
			for y in OsmLand.PX:
				for x in OsmLand.PX:
					if mask.get_pixel(x, y).r == 0.0: continue
					var was := kinds.get_pixel(x, y)
					var code := roundi(was.r * 255.0)
					if code % 8 in [OsmLand.Kind.HARD, OsmLand.Kind.OPEN, OsmLand.Kind.TOWN] and code >> 3 != OsmLand.Stuff.BAY:
						kinds.set_pixel(x, y, Color((code % 8 + 8 * int(part[1])) / 255.0, was.g, 0))


## Whether a path lies on the paving of waves.
static func wavy(p: Vector2) -> bool:
	return WAVE_BOX.has_point(p) and Geometry2D.is_point_in_polygon(p, _wave_ring())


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
		var p: Vector3 = at.call(d, 0.2)
		for f: Array in [[0.07, 0.2, 0.14, 0.52], [0.14, 0.52, 0.06, 0.88]]:
			for j in 4:
				var o := Vector2.from_angle(j * PI / 2 + u.angle() + PI / 4)
				var q := Vector2.from_angle((j + 1) * PI / 2 + u.angle() + PI / 4)
				k.quad(p + Vector3(q.x * f[0], f[1] - 0.2, q.y * f[0]), p + Vector3(o.x * f[0], f[1] - 0.2, o.y * f[0]), p + Vector3(o.x * f[2], f[3] - 0.2, o.y * f[2]), p + Vector3(q.x * f[2], f[3] - 0.2, q.y * f[2]), LIGHT, false)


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


# ---------------------------------------------------------------- old town

## The elector Jan Wellem on a heavy horse, on his pedestal in front of the town hall. Stands in the ground plan of the Rathaus.
static func rider(k: Landmarks.Kit, p: Vector2) -> void:
	var f := Vector2(-0.10, -0.995)                 # he looks towards the Burgplatz
	k.box(p, f, 2.9, 1.9, -0.7, 0.35, Color("a9a394"))
	k.box(p, f, 2.3, 1.35, 0.35, 0.8, LIGHT)
	k.box(p, f, 2.0, 1.05, 0.8, 3.5, STONE)
	k.box(p, f, 2.3, 1.3, 3.5, 3.85, LIGHT)
	if not k.fine:
		k.box(p, f, 1.5, 0.45, 5.0, 6.2, BRONZE)
		k.box(p, f, 0.3, 0.3, 6.2, 8.0, BRONZE)
		return
	k.box(p, f, 2.1, 1.12, 3.86, 4.0, BRONZE, false)
	for e: float in [-1.0, 1.0]:                    # gilded garlands at the corners
		for g: float in [-1.7, 1.7]: k.sign_(Vector3(p.x + f.y * e * 1.05 + f.x * g, 1.2, p.y - f.x * e * 1.05 + f.y * g), Vector2(f.y * e, -f.x * e), 0.22, 1.9, GOLD, false, 0.05, false)
		for g: float in [-0.75, 0.75]: k.sign_(Vector3(p.x + f.x * e * 2.0 - f.y * g, 1.2, p.y + f.y * e * 2.0 + f.x * g), f * e, 0.22, 1.9, GOLD, false, 0.05, false)
	for e: float in [-1.0, 1.0]:                    # plates with his name
		k.sign_(Vector3(p.x + f.y * e * 1.05, 1.5, p.y - f.x * e * 1.05), Vector2(f.y * e, -f.x * e), 1.6, 1.0, Color("6d6250"), false, 0.05, false)
	horse(k, p, f, 3.85, 1.35, BRONZE)
	var at := func(ahead: float, aside: float, up: float) -> Vector3: return Vector3(p.x + f.x * ahead - f.y * aside, 3.85 + up, p.y + f.y * ahead + f.x * aside)
	for e: float in [-1.0, 1.0]:                    # legs astride, boots forward
		k.bar(at.call(-0.15, e * 0.25, 2.62), at.call(0.35, e * 0.62, 2.15), 0.30, 0.32, BRONZE)
		k.bar(at.call(0.35, e * 0.62, 2.2), at.call(0.2, e * 0.66, 1.35), 0.24, 0.26, BRONZE)
	k.bar(at.call(-0.2, 0.0, 2.45), at.call(-0.12, 0.0, 3.5), 0.55, 0.45, BRONZE, true, 0.8, 0.5)
	k.bar(at.call(0.0, 0.42, 3.35), at.call(0.55, 0.75, 3.0), 0.2, 0.2, BRONZE)               # the right hand with the staff
	k.bar(at.call(0.45, 0.62, 2.95), at.call(1.15, 1.05, 3.3), 0.09, 0.09, BRONZE, false)
	k.bar(at.call(0.0, -0.42, 3.35), at.call(0.5, -0.25, 2.8), 0.2, 0.2, BRONZE)
	var head: Vector3 = at.call(-0.08, 0.0, 3.5)
	k.turned(Vector2(head.x, head.z), [[0.12, head.y], [0.36, head.y + 0.12, BRONZE], [0.36, head.y + 0.42, BRONZE], [0.24, head.y + 0.66, BRONZE], [0.26, head.y + 0.68, BRONZE.lightened(0.2)], [0.27, head.y + 0.8, BRONZE.lightened(0.2)], [0.02, head.y + 0.95, BRONZE.lightened(0.2)]], 7)
	k.bar(at.call(-0.42, 0.0, 3.4), at.call(-1.0, 0.0, 2.3), 0.8, 0.12, BRONZE, false, 1.1, 0.12)      # the cloak


## The four red and golden lanterns of the Marktplatz and the railing with golden tips around the elector.
static func _marktplatz(k: Landmarks.Kit) -> void:
	var o := _home("marktplatz")
	var base: float = Landmarks.SITES.marktplatz.base
	var post := Color("3d4a4c")
	var red := Color("a8322f")
	for l: Vector2 in LANTERNS:
		var p := l - o
		var y := _land(l, 35.0) - base
		k.turned(p, [[0.28, y - 0.3], [0.28, y + 0.25, post], [0.17, y + 0.4, post], [0.15, y + 0.95, post], [0.2, y + 1.0, post], [0.09, y + 1.15, post], [0.06, y + 3.9, post], [0.14, y + 4.0, GOLD], [0.1, y + 4.15, red],
			[0.17, y + 4.2, red], [0.31, y + 4.85, Furniture.BULB], [0.36, y + 4.9, GOLD], [0.34, y + 5.05, red], [0.16, y + 5.3, red], [0.2, y + 5.36, GOLD], [0.1, y + 5.5, red], [0.02, y + 5.75, GOLD]], 8)
		for i in 4:
			var a := Vector2.from_angle(i * PI / 2 + 0.4)
			k.bar(Vector3(p.x + a.x * 0.18, y + 4.2, p.y + a.y * 0.18), Vector3(p.x + a.x * 0.32, y + 4.88, p.y + a.y * 0.32), 0.03, 0.03, red, false)
	for i in RAILING.size():
		var a: Vector2 = RAILING[i] - o
		var b: Vector2 = RAILING[(i + 1) % RAILING.size()] - o
		var ya := _land(a + o, 35.0) - base
		var yb := _land(b + o, 35.0) - base
		var d := (b - a).normalized()
		for h: float in [0.2, 1.15]: k.bar(Vector3(a.x, ya + h, a.y), Vector3(b.x, yb + h, b.y), 0.04, 0.06, post, false)
		var n := roundi(a.distance_to(b) / 0.2)
		for j in n:
			var p := a.lerp(b, float(j) / n)
			var y := lerpf(ya, yb, float(j) / n)
			if j % 10 == 0:
				k.box(p, d, 0.05, 0.05, y - 0.2, y + 1.4, post, false)
				k.turned(p, [[0.08, y + 1.38], [0.08, y + 1.46, GOLD], [0.01, y + 1.6, GOLD]], 4)
				continue
			k.quad(Vector3(p.x - d.x * 0.015, y, p.y - d.y * 0.015), Vector3(p.x + d.x * 0.015, y, p.y + d.y * 0.015), Vector3(p.x + d.x * 0.015, y + 1.25, p.y + d.y * 0.015), Vector3(p.x - d.x * 0.015, y + 1.25, p.y - d.y * 0.015), post, false)
			k.quad(Vector3(p.x + d.x * 0.015, y, p.y + d.y * 0.015), Vector3(p.x - d.x * 0.015, y, p.y - d.y * 0.015), Vector3(p.x - d.x * 0.015, y + 1.25, p.y - d.y * 0.015), Vector3(p.x + d.x * 0.015, y + 1.25, p.y + d.y * 0.015), post, false)
			k.bar(Vector3(p.x, y + 1.2, p.y), Vector3(p.x, y + 1.34, p.y), 0.05, 0.05, GOLD, false, 0.01, 0.01)


## Lamps, walls and railings of the map that a sight here replaces.
static func replaces(p: Vector2) -> bool:
	return Rect2(1520, 1565, 19, 17).has_point(p) or Rect2(-6, -1963, 42, 42).has_point(p)


## A walking horse that carries its head high, on something y metres up; size 1 is 1.75 m to the withers.
static func horse(k: Landmarks.Kit, p: Vector2, f: Vector2, y: float, size: float, col: Color) -> void:
	var at := func(ahead: float, aside: float, up: float) -> Vector3: return Vector3(p.x + (f.x * ahead - f.y * aside) * size, y + up * size, p.y + (f.y * ahead + f.x * aside) * size)
	k.bar(at.call(-0.95, 0.0, 1.32), at.call(-0.2, 0.0, 1.3), 0.5 * size, 0.52 * size, col, true, 0.6 * size, 0.68 * size)
	k.bar(at.call(-0.2, 0.0, 1.3), at.call(0.75, 0.0, 1.42), 0.6 * size, 0.68 * size, col, true, 0.46 * size, 0.6 * size)
	k.bar(at.call(0.55, 0.0, 1.5), at.call(1.1, 0.0, 2.25), 0.36 * size, 0.62 * size, col, true, 0.22 * size, 0.36 * size)
	k.bar(at.call(1.0, 0.0, 2.28), at.call(1.55, 0.0, 1.98), 0.24 * size, 0.32 * size, col, true, 0.16 * size, 0.18 * size)
	for e: float in [-1.0, 1.0]: k.bar(at.call(1.02, e * 0.08, 2.38), at.call(1.02, e * 0.1, 2.58), 0.06 * size, 0.08 * size, col, false)
	k.bar(at.call(0.42, 0.0, 1.95), at.call(0.95, 0.0, 2.42), 0.08 * size, 0.3 * size, col.darkened(0.2), false)      # mane
	for leg: Array in [[-0.85, 0.2, -0.95, 0.72, -1.0, 0.0], [-0.75, -0.2, -0.62, 0.72, -0.78, 0.0], [0.55, 0.18, 0.6, 0.7, 0.62, 0.0], [0.62, -0.18, 1.05, 0.98, 0.95, 0.45]]:
		k.bar(at.call(leg[0], leg[1], 1.2), at.call(leg[2], leg[1], leg[3]), 0.24 * size, 0.28 * size, col, true, 0.13 * size, 0.15 * size)
		k.bar(at.call(leg[2], leg[1], leg[3]), at.call(leg[4], leg[1], leg[5]), 0.12 * size, 0.13 * size, col, true, 0.15 * size, 0.17 * size)
	k.bar(at.call(-0.98, 0.0, 1.5), at.call(-1.32, 0.0, 1.2), 0.14 * size, 0.18 * size, col.darkened(0.2), false)
	k.bar(at.call(-1.32, 0.0, 1.2), at.call(-1.38, 0.0, 0.45), 0.18 * size, 0.2 * size, col.darkened(0.2), false, 0.06 * size, 0.06 * size)


## A sunshade over a table with two benches; d: the way the benches point.
static func _shade(k: Landmarks.Kit, p: Vector2, y: float, d: Vector2, col: Color, wide := 1.75) -> void:
	k.bar(Vector3(p.x, y, p.y), Vector3(p.x, y + 2.75, p.y), 0.07, 0.07, Color("e8e4d8"), false)
	k.turned(p, [[wide * 1.0, y + 2.2], [wide * 1.02, y + 2.32, col], [0.05, y + 2.95, col]], 6, Callable(), 0.4)
	k.turned(p, [[0.05, y + 2.8], [wide * 1.0, y + 2.2, col.darkened(0.3)]], 6, Callable(), 0.4)
	_table(k, p, y, d)


static func _table(k: Landmarks.Kit, p: Vector2, y: float, d: Vector2) -> void:
	var wood := Color("b98a55")
	var side := Vector2(-d.y, d.x)
	k.box(p, d, 0.95, 0.33, y + 0.70, y + 0.76, wood, false)
	k.box(p, d, 0.7, 0.05, y, y + 0.7, IRON, false)
	for e: float in [-1.0, 1.0]:
		k.box(p + side * e * 0.68, d, 0.95, 0.14, y + 0.40, y + 0.45, wood.lightened(0.1), false)
		k.box(p + side * e * 0.68, d, 0.7, 0.03, y, y + 0.4, IRON, false)
	for i in 2: k.box(p + d * (i * 0.8 - 0.35) + side * 0.12, d, 0.04, 0.04, y + 0.76, y + 0.94, Color("a5601c"), false)      # a glass of Alt


## Pub tables on the Burgplatz, the Marktplatz and in the Bolkerstrasse, the fountain with the boys who turn cartwheels and the
## monument of the town's foundation.
static func _altstadt(k: Landmarks.Kit) -> void:
	var o := _home("altstadt")
	var base: float = Landmarks.SITES.altstadt.base
	var y := func(p: Vector2) -> float: return _land(p, 34.5) - base
	var shades := [Color("c8322e"), Color("f2ead6"), Color("2f6b45"), Color("e2a22c")]
	# [from, to, how many, colour or -1 for bare tables]
	for row: Array in [[Vector2(1541, 1470), Vector2(1547, 1490), 5, 0], [Vector2(1562, 1549.8), Vector2(1614, 1542.6), 12, 0], [Vector2(1562, 1554.3), Vector2(1612, 1548.2), 11, 2],
			[Vector2(1564, 1460.8), Vector2(1630, 1449.0), 13, 3], [Vector2(1562, 1465.0), Vector2(1630, 1453.2), 12, 1],
			[Vector2(1541, 1412), Vector2(1560, 1406), 4, 0]]:
		for i in int(row[2]):
			var p: Vector2 = (row[0] as Vector2).lerp(row[1], (i + 0.5) / row[2])
			_shade(k, p - o, y.call(p), ((row[1] as Vector2) - row[0]).normalized(), shades[row[3]] if i % 3 != 2 else shades[1])
	for p: Vector2 in [Vector2(1504, 1409), Vector2(1509.5, 1416.5), Vector2(1515, 1405), Vector2(1519.5, 1417.5), Vector2(1524, 1408.5), Vector2(1529, 1416), Vector2(1517.5, 1428)]:
		_table(k, p - o, y.call(p), Vector2(0.94, -0.33))
	# the fountain with the cartwheeling boys
	var at := Vector2(1512.0, 1398.5)
	var h: float = y.call(at)
	k.turned(at - o, [[2.6, h - 0.5], [2.6, h + 0.45, STONE], [2.7, h + 0.55, LIGHT], [2.35, h + 0.55, LIGHT], [2.3, h + 0.35, STONE], [0.1, h + 0.36, Color("6fb7d2")]], 14)
	k.turned(at - o, [[0.75, h + 0.2], [0.55, h + 1.6, STONE], [0.95, h + 1.75, LIGHT], [0.95, h + 1.95, LIGHT], [0.05, h + 2.0, LIGHT]], 8)
	_wheeler(k, Vector3(at.x - o.x, h + 2.0, at.y - o.y), Vector2(0.8, 0.6), 0.85, BRONZE)
	_wheeler(k, Vector3(at.x - o.x - 1.4, h + 0.5, at.y - o.y + 0.9), Vector2(0.9, -0.4), 0.7, BRONZE)
	# monument of the town's foundation in 1288: knights, a merchant's ship and the papal throne in one tangled block
	var m := Vector2(1532.5, 1386.8)
	var g: float = y.call(m)
	var d := Vector2(0.95, 0.31)
	k.box(m - o, d, 3.6, 0.9, g - 0.4, g + 0.35, Color("8d8574"))
	k.box(m - o, d, 3.2, 0.28, g + 0.35, g + 2.1, DARK_BRONZE)
	for i in 8:
		var q := m - o + d * (i * 0.85 - 3.0) + Vector2(-d.y, d.x) * (0.45 if i % 2 else -0.45)
		_figure(k, Vector3(q.x, g + 0.35 + (i % 3) * 0.25, q.y), Vector2(-d.y, d.x) * (1.0 if i % 2 else -1.0), 1.0, DARK_BRONZE, 0.6 if i % 3 else -0.7)
	horse(k, m - o + d * 1.2, d, g + 1.3, 0.85, DARK_BRONZE)
	for i in 3: k.bar(Vector3(m.x - o.x - d.x * (1.0 + i), g + 2.0, m.y - o.y - d.y * (1.0 + i)), Vector3(m.x - o.x - d.x * (0.6 + i), g + 3.9, m.y - o.y - d.y * (0.6 + i)), 0.06, 0.06, DARK_BRONZE, false)


## A child turning a cartwheel along d: hands on the ground, legs in the air.
static func _wheeler(k: Landmarks.Kit, p: Vector3, d: Vector2, size: float, col: Color) -> void:
	var f := Vector3(d.x, 0, d.y) * size
	var up := Vector3.UP * size
	for e: float in [-1.0, 1.0]:
		k.bar(p + f * e * 0.42, p + f * e * 0.12 + up * 0.55, 0.09 * size, 0.09 * size, col, false)
		k.bar(p + f * e * 0.1 + up * 1.0, p + f * e * 0.75 + up * 1.45, 0.15 * size, 0.15 * size, col, true, 0.09 * size, 0.09 * size)
	k.bar(p + up * 0.5, p + up * 1.05, 0.32 * size, 0.2 * size, col)
	k.turned(Vector2(p.x, p.z), [[0.02, p.y + 0.18 * size], [0.13 * size, p.y + 0.28 * size, col], [0.12 * size, p.y + 0.42 * size, col], [0.05 * size, p.y + 0.5 * size, col]], 6)


## The market on the Carlsplatz: twelve roofs of steel and glass with striped cloth along their edges, over stalls full of fruit,
## flowers and bread. Outline of the roofs from the survey.
static func _carlsplatz(k: Landmarks.Kit) -> void:
	var o := _home("carlsplatz")
	var steel := Color("4a4f58")
	var fruit := [Color("e8442e"), Color("f59a23"), Color("f6d13a"), Color("6bb13c"), Color("8a3f86"), Color("d86a34"), Color("3f8f3a"), Color("f2efe2")]
	var flower := [Color("e2487f"), Color("f4c430"), Color("9b59b6"), Color("ffffff"), Color("e8442e"), Color("5a9e45")]
	var booth := [Color("7c2738"), Color("a8703c"), Color("5f7f99"), Color("d8d2c2"), Color("3f7f78"), Color("35373d")]
	var d := Vector2(1.0, 0.017).normalized()
	var s := Vector2(-d.y, d.x)
	for col in 2:
		for row in 6:
			var m := Vector2([1634.6, 1667.7][col] - row * [0.13, 0.22][col], [1815.9, 1816.5][col] + row * [9.78, 9.78][col]) - o
			var y := _land(m + o, 36.0) - 36.0
			var half := 12.4
			for side: float in [-1.0, 1.0]:
				for i in 6: k.box(m + d * (i * half * 0.4 - half) + s * side * 2.75, d, 0.09, 0.09, y - 0.3, y + 3.9, steel, false)
				k.bar(_up(m - d * half + s * side * 2.85, y + 3.9), _up(m + d * half + s * side * 2.85, y + 3.9), 0.12, 0.34, steel)
				for i in 25 if k.fine else 0:                   # the striped cloth
					var a := m + d * (i * 1.0 - half) + s * side * 3.0
					var b := a + d * (half * 2.0 / 25.0)
					var tone := Color("2f8a5a") if i % 2 else Color("f6f4ea")
					var drop := 0.62 if (row + col) % 3 else 0.0
					if drop == 0.0: continue
					k.quad(_up(a, y + 3.8 - drop), _up(b, y + 3.8 - drop), _up(b, y + 3.95), _up(a, y + 3.95), tone, false)
					k.quad(_up(b, y + 3.8 - drop), _up(a, y + 3.8 - drop), _up(a, y + 3.95), _up(b, y + 3.95), tone, false)
			# the glass rises from the south side to a skylight on the north
			var e := [m - d * (half + 0.3), m + d * (half + 0.3)]
			for i in 12:
				var a: Vector2 = (e[0] as Vector2).lerp(e[1], i / 12.0)
				var b: Vector2 = (e[0] as Vector2).lerp(e[1], (i + 1) / 12.0)
				var tone := Color("a9c4c8") if i % 2 else Color("9ab6bd")
				k.quad(_up(b + s * 3.2, y + 4.05), _up(a + s * 3.2, y + 4.05), _up(a - s * 2.2, y + 5.3), _up(b - s * 2.2, y + 5.3), tone, i % 3 == 0)
				k.quad(_up(a + s * 3.2, y + 3.98), _up(b + s * 3.2, y + 3.98), _up(b - s * 2.2, y + 5.22), _up(a - s * 2.2, y + 5.22), Color("7f8e94"), false)
			k.quad(_up(e[0] - s * 3.2, y + 4.05), _up(e[1] - s * 3.2, y + 4.05), _up(e[1] - s * 2.2, y + 5.3), _up(e[0] - s * 2.2, y + 5.3), steel, false)
			k.quad(_up(e[1] - s * 3.2, y + 4.05), _up(e[0] - s * 3.2, y + 4.05), _up(e[0] - s * 2.2, y + 5.3), _up(e[1] - s * 2.2, y + 5.3), steel, false)
			for i in 4:                                        # booths, open towards both alleys
				var c := m + d * (i * 6.1 - 9.15)
				var luck := row * 7 + col * 3 + i * 5
				var tint: Color = booth[luck % booth.size()]
				k.box(c, d, 2.6, 0.75, y - 0.2, y + 2.7, tint)
				k.box(c, d, 2.75, 1.0, y + 2.7, y + 2.9, tint.darkened(0.25), false)
				for side: float in [-1.0, 1.0]:
					var n := s * side
					k.sign_(_up(c + n * 0.75, y + 1.15), n, 4.4, 1.3, Furniture.BULB if luck % 4 == 0 else Color("5b4636"), false, 0.04, false)
					k.box(c + n * 1.45, d, 2.5, 0.45, y - 0.2, y + 0.75, [Color("2f6fb0"), Color("8a5a34"), Color("2f6fb0"), Color("4d5a48")][(luck + int(side)) % 4], false)
					var goods: Array = flower if (luck + int(side)) % 5 == 0 else fruit
					for j in 10:
						var a := c + d * (j * 0.5 - 2.5)
						for r in 2:
							var u0 := 1.0 + r * 0.47
							var y0 := y + 1.08 - r * 0.16
							var tone: Color = goods[(luck * 3 + j * 5 + r * 3) % goods.size()]
							var q := [_up(a + n * (u0 + 0.45), y0 - 0.14), _up(a + d * 0.46 + n * (u0 + 0.45), y0 - 0.14), _up(a + d * 0.46 + n * u0, y0), _up(a + n * u0, y0)]
							if side < 0.0: k.quad(q[1], q[0], q[3], q[2], tone, false)
							else: k.quad(q[0], q[1], q[2], q[3], tone, false)


static func _up(p: Vector2, y: float) -> Vector3: return Vector3(p.x, y, p.y)


## What makes the Rhine promenade: lanterns in a row, benches that look at the river, and below, in front of the vaults in the
## quay wall, the sunshades of the pubs.
static func _promenade(k: Landmarks.Kit) -> void:
	var o := _home("promenade")
	var base: float = Landmarks.SITES.promenade.base
	var shades := [Color("c8322e"), Color("f2ead6"), Color("2f6b45"), Color("e2a22c"), Color("2f5f9e")]
	var net := Streets.shared()
	var ways := func(p: Vector2, room: float) -> bool:      # nobody rides there
		for s in net.inside(Rect2(p, Vector2.ZERO).grow(8.0)) if net else PackedInt32Array():
			if net.sride[s] == 1 and Geometry2D.get_closest_point_to_segment(p, net.flat(net.sa[s]), net.flat(net.sb[s])).distance_to(p) < net.width[net.sway[s]] / 20.0 + room: return false
		return true
	var bank := Landmarks._bank()
	var n := 0
	for i in range(1, bank.size() - 1):
		var b: Array = bank[i]
		if b[2] == null or bank[i - 1][2] == null or bank[i + 1][2] == null or b[1] == null: continue
		var z: float = b[0]
		if z < 1484.0 or z > 2010.0 or absf(z - 1610.0) < 16.0: continue
		var wall := Vector2(b[2][0], z)
		var u := (Vector2(bank[i + 1][2][0], bank[i + 1][0]) - Vector2(bank[i - 1][2][0], bank[i - 1][0])).normalized()      # southwards
		var out := Vector2(-u.y, u.x) if u.y > 0.0 else Vector2(u.y, -u.x)
		if out.x > 0.0: out = -out
		var top: float = b[2][3] - base
		var foot: float = b[1][2] - base
		n += 1
		if n % 3 == 0:                              # a bench behind the parapet, its back to the town
			var p := wall - out * 2.2
			if ways.call(p, 1.0):
				k.box(p - o, u, 0.95, 0.24, top + 0.40, top + 0.47, Color("9a6b42"), false)
				k.box(p - out * 0.26 - o, u, 0.95, 0.03, top + 0.55, top + 0.92, Color("9a6b42"), false)
				for e: float in [-0.7, 0.7]: k.box(p + u * e - o, u, 0.05, 0.22, top, top + 0.4, IRON, false)
		if n % 5 == 2:                              # a lantern: a slim mast with a flat disc of light
			var p := wall - out * 3.6
			if ways.call(p, 0.6):
				k.turned(p - o, [[0.13, top - 0.2], [0.07, top + 4.6, Color("6d7780")]], 6)
				k.turned(p - o, [[0.10, top + 4.45], [0.42, top + 4.6, Color("6d7780")]], 8)
				k.turned(p - o, [[0.3, top + 4.58], [0.36, top + 4.75, Furniture.BULB], [0.5, top + 4.8, Color("6d7780")], [0.02, top + 4.95, Color("6d7780")]], 8)
		if z < 1652.0:                              # the vaults of the pubs
			for e: float in [-1.5, 1.5]:
				var p := wall + u * e - o
				k.sign_(_up(p, foot), out, 2.3, 2.45, Color("6f4a34"), true, 0.12, false)
				k.sign_(_up(p, foot + 0.05), out, 1.9, 2.2, Furniture.BULB if n % 2 else Color("ffd89a"), true, 0.18, false)
				k.sign_(_up(p, foot + 0.05), out, 0.12, 2.1, Color("4a3527"), false, 0.22, false)
			if n % 4 != 3:
				var tint: Color = shades[(n / 4) % shades.size()]
				for r in 2:
					var p := wall + out * (3.0 + r * 3.7)
					if ways.call(p, 1.9): _shade(k, p - o, foot, u, tint if (n + r) % 2 else shades[1], 1.9)


## Kunstsammlung K20: black polished stone without windows, a front that swings back from the square, skylights on the roof.
static func _k20(k: Landmarks.Kit) -> void:
	var black := {wall = Color("454a56"), glass = Color("23262f"), h = 2.6, up = 0.03, bay = 4.2, gap = 0.02, foot = 3.8, base = Color("23262f"), top = 0.5,
		mix = [Color("23262f"), Color("272b35"), Color("20232b"), Color("2f3542"), Color("23262f")]}
	var plain := {wall = Color("2a2d36")}
	var tall := {a = 15.0, b = 15.7, c = 20.2, d = 20.6}
	for part: String in tall:
		var r := Landmarks._ring("k20", part)
		k.prism(r, -0.6, tall[part], black if k.fine else plain, Color("5a5f6b"))
	for i in 7:                                       # skylights
		k.gable(Vector2(-33.0 + i * 7.0, 15.6), Vector2(0, 1), 8.0, 2.4, 20.2, 20.5, 22.4, {wall = Color("8fa9b5")}, Color("b9d3da"), 0.0, 0.0, 0.1)
	for i in 5: k.gable(Vector2(16.0 + i * 6.4, 5.0), Vector2(0, 1), 13.0, 2.2, 20.6, 20.8, 22.6, {wall = Color("8fa9b5")}, Color("b9d3da"), 0.0, 0.0, 0.1)
	if not k.fine: return
	# glass doors and a lit foyer below the curve
	var r := Landmarks._ring("k20", "d")
	for i in range(9, 13):
		var a := r[i]
		var b := r[i + 1]
		var d := (b - a).normalized()
		k.sign_(_up((a + b) / 2.0, 0.9), Vector2(d.y, -d.x), a.distance_to(b) * 0.94, 3.3, Furniture.BULB, false, 0.08, false)
		for e: float in [-0.25, 0.25]: k.sign_(_up((a + b) / 2.0 + (b - a) * e, 0.9), Vector2(d.y, -d.x), 0.12, 3.3, Color("23262f"), false, 0.14, false)


## The Jesuit church of St. Andreas: ochre walls with white pilasters, two towers beside the choir with copper helmets.
static func _andreas(k: Landmarks.Kit) -> void:
	var ochre := Color("ecc287")
	var white := Color("f7f1e2")
	var roof := Color("6a6f7c")
	var copper := Color("8fc0a4")
	var glass := Color("4f6a8a")
	var nave := Landmarks._ring("andreas", "a")
	var side := {wall = ochre, base = Color("cbbfa6"), foot = 1.2, glass = glass}
	k.prism(nave, -0.6, 16.4, side, Color.TRANSPARENT)
	k.prism(Landmarks._ring("andreas", "b"), -0.6, 13.6, side, roof)
	var d := Vector2(-0.085, -0.996)                    # from the front to the choir
	var x := Vector2(0.996, -0.085)
	var mid := Vector2(0.4, 0.4)
	for r: PackedVector2Array in [nave, Landmarks._ring("andreas", "b")]:
		var high := 16.4 if r == nave else 13.6
		for i in r.size():
			var a := r[i]
			var b := r[(i + 1) % r.size()]
			var u := (b - a).normalized()
			var n := Vector2(u.y, -u.x)
			var long := a.distance_to(b)
			var bays := maxi(1, roundi(long / 4.4))
			k.bar(_up(a + n * 0.12, high - 0.35), _up(b + n * 0.12, high - 0.35), 0.5, 0.7, white)
			if not k.fine or long < 5.0: continue
			for j in bays + 1: k.box(a + u * (long * j / bays) + n * 0.08, u, 0.34, 0.16, -0.5, high - 0.7, white, false)
			for j in bays:
				var p := a + u * long * (j + 0.5) / bays
				k.sign_(_up(p, 7.4), n, 2.0, 5.2, white, true, 0.06, false)
				k.sign_(_up(p, 7.7), n, 1.5, 4.6, glass, true, 0.12, false)
				k.sign_(_up(p, 2.6), n, 1.5, 2.2, white, false, 0.06, false)
				k.sign_(_up(p, 2.8), n, 1.1, 1.8, glass, false, 0.12, false)
	k.gable(mid, d, 14.6, 9.4, 16.2, 16.4, 23.4, {wall = ochre}, roof, 5.0, 6.0, 0.7)
	# the front: a tall gable between scrolls, the door, a niche with a saint
	var f := mid - d * 14.8
	if k.fine:
		k.sign_(_up(f, 0.0), -d, 2.6, 4.6, white, true, 0.35, false)
		k.sign_(_up(f, 0.0), -d, 1.8, 3.9, Color("6b4630"), true, 0.45, false)
		for e: float in [-5.4, 5.4]:
			k.sign_(_up(f + x * e, 0.0), -d, 1.9, 3.6, white, true, 0.35, false)
			k.sign_(_up(f + x * e, 0.0), -d, 1.3, 3.0, Color("6b4630"), true, 0.45, false)
	for t: Vector2 in [Vector2(-7.6, -17.9), Vector2(5.4, -19.2)]:
		var r := Landmarks._rect(t, d, 3.35, 3.0)
		k.prism(r, 10.0, 26.0, {wall = ochre, glass = glass, h = 8.0, up = 0.35, bay = 3.1, gap = 0.62, foot = 0.5, top = 0.9}, white)
		k.prism(Landmarks._rect(t, d, 3.6, 3.25), 25.4, 26.0, {wall = white}, white)
		k.turned(t, [[2.9, 26.0], [2.9, 30.8, ochre], [3.25, 31.0, white], [3.1, 31.3, white], [2.9, 32.6, copper], [1.5, 34.4, copper], [1.05, 34.7, copper], [1.05, 36.4, white], [1.3, 36.6, copper], [0.9, 37.8, copper], [0.08, 39.2, copper]], 8, Callable(), PI / 8)
		for i in 4 if k.fine else 0:
			var n := Vector2.from_angle(i * PI / 2 + d.angle())
			k.sign_(_up(t + n * 2.68, 26.8), n, 1.4, 3.0, Color("3a4250"), true, 0.12, false)
		k.cross_(_up(t, 39.1), 3.4, x)


## The two gate houses of Ratingen Gate: small white temples with columns on either side of the street.
static func _ratinger_tor(k: Landmarks.Kit) -> void:
	var white := Color("f4f0e6")
	var warm := Color("e9dfc8")
	for h: Array in [[Vector2(-0.6, -13.2), Vector2(0.985, -0.175), 1.0], [Vector2(4.2, 12.2), Vector2(0.985, -0.175), -1.0]]:
		var p: Vector2 = h[0]
		var d: Vector2 = h[1]
		var n := Vector2(-d.y, d.x) * float(h[2])                       # towards the street
		k.box(p, d, 7.4, 5.3, -0.6, 0.55, Color("c9c1b0"))
		for i in 3: k.box(p + n * (5.4 + i * 0.32), d, 6.6 - i * 0.1, 0.2, -0.6, 0.42 - i * 0.16, Color("d6cfbf"), false)
		k.prism(Landmarks._rect(p - n * 0.9, d, 6.4, 3.6), 0.5, 6.1, {wall = warm}, white)
		for i in 6: k.turned(p + n * 4.3 + d * (i * 2.3 - 5.75), [[0.52, 0.55], [0.50, 0.8, white], [0.40, 1.0, white], [0.34, 5.3, white], [0.52, 5.55, white], [0.52, 5.75, white]], 9)
		for e: float in [-1.0, 1.0]:                                # columns along the sides
			for i in 3: k.turned(p + n * (1.6 - i * 2.6) + d * e * 6.9, [[0.5, 0.55], [0.40, 0.8, white], [0.34, 5.4, white], [0.5, 5.75, white]], 9)
		k.box(p, d, 7.5, 5.0, 5.75, 6.75, white)
		k.box(p, d, 7.8, 5.3, 6.75, 7.0, white)
		# a low pediment towards the street and one behind
		var top := 9.4
		var a := p - d * 7.8
		var b := p + d * 7.8
		for e: float in [1.0, -1.0]:
			var q := n * e * 5.3
			var l := [_up(a + q, 7.0), _up(b + q, 7.0), _up(p + q, top)]
			var out := e * float(h[2])
			if out > 0.0: k.tri(l[1], l[0], l[2], warm)
			else: k.tri(l[0], l[1], l[2], warm)
			for m: Array in [[a, p], [p, b]]:
				k.bar(_up((m[0] as Vector2) + q, 7.0 if m[0] == a else top), _up((m[1] as Vector2) + q, 7.0 if m[1] == b else top), 0.45, 0.3, white, false)
		for e: float in [-1.0, 1.0]:
			var c := p + d * e * 7.8
			var f := Vector2(-d.y, d.x) * 5.3
			if e < 0.0: k.quad(_up(c - f, 7.0), _up(p - f, top), _up(p + f, top), _up(c + f, 7.0), Color("9aa1ab"))
			else: k.quad(_up(c + f, 7.0), _up(p + f, top), _up(p - f, top), _up(c - f, 7.0), Color("9aa1ab"))
		if k.fine:
			k.sign_(_up(p + n * 2.7, 0.55), n, 1.6, 3.4, Color("5b4a3c"), false, 0.08, false)
			for e: float in [-3.6, 3.6]: k.sign_(_up(p + n * 2.7 + d * e, 1.8), n, 1.2, 2.4, Color("4f6a8a"), false, 0.08, false)


# ---------------------------------------------------------------- Rheinterrasse

## Restaurant and halls of the great exhibition of 1926: a round hall of dark brick over a ring of tall stone windows between two towers
## with open loggias, low wings to both sides, and the white music pavilion on the terrace above the river.
static func _rheinterrasse(k: Landmarks.Kit) -> void:
	var brick := Color("80493e")
	var dark := Color("6b3b34")
	var stone := Color("d6c19a")
	var rough := Color("8f8d88")
	var roof := Color("9aa0a8")
	var pane := Color("5c7892")
	var frame := Color("ece8dc")
	var none := Color(0, 0, 0, 0)
	var ew := Vector2(1, 0)
	var ns := Vector2(0, 1)
	var block := func(x0: float, x1: float, z0: float, z1: float, y: float, col: Color) -> void:
		var c := Vector2(x0 + x1, z0 + z1) / 2.0
		k.prism(Landmarks._rect(c, ew, (x1 - x0) / 2.0, (z1 - z0) / 2.0), -1.5, y, {wall = brick, base = rough, foot = 2.4}, col)
		k.prism(Landmarks._rect(c, ew, (x1 - x0) / 2.0 + 0.2, (z1 - z0) / 2.0 + 0.2), y - 0.35, y + 0.05, {wall = stone}, none)
	block.call(-30.6, -3.2, -72.4, -29.4, 9.9, Color("c9ccd0"))       # the great hall in the north
	block.call(-26.8, -6.5, -29.4, -12.8, 7.2, Color("e2e4e4"))
	block.call(-6.5, 3.6, -72.2, -34.9, 6.4, Color("b5a893"))
	block.call(-6.5, 6.5, -34.9, -12.8, 7.6, roof)
	block.call(-25.0, 0.0, -12.8, 14.3, 8.4, roof)                    # behind the round hall
	block.call(-14.3, 6.7, 14.3, 36.0, 7.5, roof)                     # offices in the south
	block.call(-30.4, -14.3, 14.3, 22.3, 7.4, roof)
	# the bow towards the river, hollowed out
	var bow := PackedVector2Array([Vector2(-25, -12.8), Vector2(-25, 14.3), Vector2(-35.0, 14.3), Vector2(-34.9, 8.9), Vector2(-32.0, 5.0), Vector2(-31.2, 0.7), Vector2(-32.1, -3.5), Vector2(-35.1, -7.3), Vector2(-35.1, -12.8)])
	if Landmarks._area(bow) * Landmarks._area(Landmarks._rect(Vector2.ZERO, ew, 1, 1)) < 0.0: bow.reverse()
	k.prism(bow, -1.5, 7.9, {wall = stone, glass = pane, h = 5.0, up = 0.06, bay = 1.9, gap = 0.3, foot = 2.3, base = rough, top = 1.4}, roof)
	# the round hall
	var ring := func(rx: float, rz: float) -> PackedVector2Array:
		var r := Landmarks._circle(Vector2.ZERO, 1.0, 48 if k.fine else 16)
		for i in r.size(): r[i] = Vector2(r[i].x * rx, r[i].y * rz)
		return r
	k.prism(ring.call(12.0, 13.4), -1.5, 1.1, {wall = dark}, none)
	k.prism(ring.call(11.8, 13.2), 1.1, 5.9, {wall = stone if k.fine else stone.lerp(pane, 0.5)}, none)
	k.prism(ring.call(12.2, 13.6), 5.8, 6.3, {wall = stone}, stone)
	for i in 6 if k.fine else 1:
		var y := 6.3 + i * 0.62
		k.prism(ring.call(12.0, 13.4), y, y + 0.62 if k.fine else 10.1, {wall = brick if i % 2 else dark}, none)
	k.prism(ring.call(12.15, 13.55), 8.75, 8.95, {wall = stone}, none)
	k.prism(ring.call(12.2, 13.6), 9.9, 10.2, {wall = stone}, stone)
	k.skin(ring.call(11.4, 12.8), 10.2, ring.call(0.6, 0.6), 11.9, roof)
	k.turned(Vector2.ZERO, [[0.6, 11.8], [0.7, 12.0, roof], [0.25, 12.3, GREEN], [0.35, 12.8, GREEN], [0.02, 13.4, GREEN]], 8)
	for i in 19 if k.fine else 0:
		var a := (i - 9) * deg_to_rad(7.6)
		var p := Vector2(cos(a) * 11.8, sin(a) * 13.2)
		var out := Vector2(cos(a) / 11.8, sin(a) / 13.2).normalized()
		Landmarks._sash(k, _up(p, 1.35), out, 0.95, 4.3, Vector2i(3, 8), frame, pane)
		var b := a + deg_to_rad(3.8)
		var q := Vector2(cos(b) * 11.9, sin(b) * 13.3)
		k.box(q, Vector2(cos(b), sin(b)), 0.3, 0.13, 0.9, 5.9, stone.lightened(0.12), false)
	# its towers
	for z: float in [-15.2, 16.2]:
		var c := Vector2(8.4, z)
		k.box(c, ew, 2.55, 2.55, -1.5, 6.2, brick)
		k.box(c, ew, 2.65, 2.65, 6.0, 6.4, stone, false)
		for e: Vector2 in [Vector2(1, 1), Vector2(1, -1), Vector2(-1, 1), Vector2(-1, -1)]: k.box(c + e * 2.15, ew, 0.4, 0.4, 6.2, 9.8, brick)
		k.box(c, ew, 2.55, 2.55, 9.6, 11.0, brick)
		k.box(c, ew, 2.75, 2.75, 11.0, 11.2, stone, false)
		k.box(c, ew, 2.4, 2.4, 11.2, 12.3, dark)
		k.box(c, ew, 2.5, 2.5, 12.3, 12.5, stone, false)
		for j in 4 if k.fine else 0:
			var o := Vector2.from_angle(j * PI / 2)
			var x := Vector2(-o.y, o.x)
			for e: float in [-1.0, 1.0]: k.box(c + o * 2.45 + x * e * 1.65, ew, 0.16, 0.16, 6.4, 9.6, stone, false)
			k.box(c + o * 2.45, x, 1.8, 0.16, 9.35, 9.62, stone, false)
			if o.x < -0.5: continue
			k.sign_(_up(c + o * 2.55, 0.8), o, 2.9, 4.4, stone, false, 0.05, false)
			for t: float in [-0.85, 0.0, 0.85]: Landmarks._sash(k, _up(c + o * 2.6 + x * t, 1.3), o, 0.62, 3.4, Vector2i(2, 6), frame, pane)
	if k.fine:
		# offices: two rows, the upper one in a band of stone
		for i in 6:
			var z := 21.2 + i * 2.45
			for y: float in [1.7, 4.9]:
				if y > 4.0: k.sign_(_up(Vector2(6.7, z), y - 0.15), ew, 2.45, 1.9, stone, false, 0.04, false)
				Landmarks._sash(k, _up(Vector2(6.7, z), y), ew, 1.7, 1.5, Vector2i(3, 2), frame, pane)
		for i in 8:
			for y: float in [1.7, 4.9]: Landmarks._sash(k, _up(Vector2(-13.0 + i * 2.6, 36.0), y), ns, 1.7, 1.5, Vector2i(3, 2), frame, pane)
		# the wing in the north: a row of upper windows and a door with steps, then the great windows between stone piers
		for i in 5: Landmarks._sash(k, _up(Vector2(6.5, -33.4 + i * 2.3), 5.3), ew, 1.6, 1.3, Vector2i(3, 2), frame, pane)
		k.sign_(_up(Vector2(6.5, -19.6), 0.6), ew, 2.2, 3.6, stone, false, 0.08, false)
		k.sign_(_up(Vector2(6.5, -19.6), 0.8), ew, 1.5, 3.0, Color("b83a30"), false, 0.12, false)
		for i in 4: k.box(Vector2(7.2 + i * 0.35, -19.6), ew, 0.35 + 0.35, 2.0, -0.6, 0.65 - i * 0.2, rough.lightened(0.1), false)
		k.sign_(_up(Vector2(6.5, -27.5), 0.2), ew, 3.6, 3.0, Color("3f5f66"), false, 0.08)
		for i in 9:
			var z := -70.0 + i * 4.1
			Landmarks._sash(k, _up(Vector2(3.6, z), 1.3), ew, 3.1, 3.2, Vector2i(3, 6), frame, pane)
			k.box(Vector2(3.6, z + 2.05), ew, 0.14, 0.3, 0.6, 5.2, stone, false)
		# towards the river: tall glass doors in stone under the edge of the great hall
		for i in 9:
			Landmarks._sash(k, _up(Vector2(-30.6, -69.5 + i * 4.5), 1.2), -ew, 3.0, 4.6, Vector2i(3, 5), frame, pane)
		for i in 5: Landmarks._sash(k, _up(Vector2(-28.6 + i * 2.7, 22.3), 1.4), ns, 1.6, 2.2, Vector2i(3, 3), frame, pane)
	# hedges along the street, and forsythias left and right of the hall
	var o := _home("rheinterrasse")
	var under := _land(o, 36.0)
	for e: Array in [[17.0, -11.0, 34.0], [17.0, -66.0, -24.0]]:
		var n := int((e[2] - e[1]) / 5.0)
		for i in n:
			var z: float = e[1] + (i + 0.5) * (e[2] - e[1]) / n
			var y := _land(o + Vector2(e[0], z), under) - under
			k.box(Vector2(e[0], z), ns, (e[2] - e[1]) / n / 2.0 + 0.05, 0.4, y - 0.6, y + 0.85, Color("4f8f45"), false)
	for e: Array in [[14.0, -9.2, 1.7], [13.6, -6.8, 1.3], [14.0, 10.4, 1.7], [13.7, 8.0, 1.2]]:
		var y := _land(o + Vector2(e[0], e[1]), under) - under
		k.turned(Vector2(e[0], e[1]), [[e[2] * 0.7, y - 0.3], [e[2], y + e[2] * 0.7, Color("a9b83e")], [e[2] * 0.85, y + e[2] * 1.4, Color("bccb48")], [0.05, y + e[2] * 1.9, Color("d3d450")]], 7)
	# the music pavilion: open towards the terrace, glass towards the river, a roof in three steps
	var white := Color("f3f1ea")
	var m := Vector2(-51.6, 0.9)
	k.box(m, ew, 3.1, 3.5, -4.5, 0.1, white)
	k.box(m + Vector2(3.4, -2.2), ew, 0.4, 0.8, -1.0, -0.25, white, false)
	for r: Array in [[3.3, 3.7, 2.75, 3.15], [2.4, 2.8, 3.15, 3.4], [1.5, 1.8, 3.4, 3.65]]: k.box(m, ew, r[0], r[1], r[2], r[3], white)
	for e: float in [-1.0, 1.0]: k.box(m + Vector2(2.9, 3.2 * e), ew, 0.09, 0.09, 0.1, 2.8, white, false)
	for i in 6:
		k.box(m + Vector2(-2.9, -3.2 + i * 1.28), ew, 0.06, 0.06, 0.1, 2.8, white, false)
	for y: float in [0.6, 1.3, 2.0]:
		k.box(m + Vector2(-2.9, 0), ns, 3.2, 0.03, y, y + 0.05, white, false)
		for e: float in [-1.0, 1.0]: k.box(m + Vector2(0, 3.2 * e), ew, 2.9, 0.03, y, y + 0.05, white, false)


## The name around the hall: [letter, place, the way it looks, -height, colour, outline] as in Landmarks.WORDS.
static func round_name() -> Array:
	var out := []
	var word := "Rheinterrasse".to_upper()
	for i in word.length():
		var a := deg_to_rad(33.0 - i * 5.5)
		var n := Vector2(cos(a) / 12.0, sin(a) / 13.4).normalized()
		out.append([word[i], Vector3(cos(a) * 12.0 + n.x * 0.22, 8.35, sin(a) * 13.4 + n.y * 0.22), n, -0.85, Color("f6f2e6"), Color("8a7f6c")])
	return out


# ---------------------------------------------------------------- Hofgarten, harbour, Nordpark

## Schloss Jägerhof: the small pink palace at the end of the long avenue, two storeys below a mansard roof, a curved middle with a
## balcony and a gable.
static func _jaegerhof(k: Landmarks.Kit) -> void:
	var pink := Color("eeb9ae")
	var white := Color("fbf5ea")
	var slate := Color("667082")
	var glass := Color("55708f")
	var d := Vector2(0.451, 0.893)                       # along the front, to the south
	var x := Vector2(-0.893, 0.451)                      # out of the front, to the avenue
	k.prism(Landmarks._rect(Vector2.ZERO, d, 17.6, 7.0), -0.8, 11.4, {wall = pink, base = Color("d6cdbd"), foot = 1.6, glass = glass, h = 4.9, up = 0.42, bay = 3.3, gap = 0.6, top = 0.3}, Color.TRANSPARENT)
	var steps := [[17.95, 7.35, 11.2], [16.4, 5.8, 15.0], [12.6, 1.4, 17.6]]
	for i in 2: k.skin(Landmarks._rect(Vector2.ZERO, d, steps[i][0], steps[i][1]), steps[i][2], Landmarks._rect(Vector2.ZERO, d, steps[i + 1][0], steps[i + 1][1]), steps[i + 1][2], slate if i == 0 else slate.darkened(0.12))
	k.flat(Landmarks._rect(Vector2.ZERO, d, 12.6, 1.4), 17.6, slate)
	for e: float in [-1.0, 1.0]:                          # the curved middle of both fronts, with a roof of its own
		var bow := PackedVector2Array()
		for i in 9:
			var a := (i / 8.0 - 0.5) * 2.0
			bow.append((d * a * 5.4 * e + x * e * (6.4 + 2.7 * sqrt(1.0 - a * a * 0.92))))
		bow.append(d * 5.4 * e + x * e * 3.0)
		bow.append(d * -5.4 * e + x * e * 3.0)
		if Geometry2D.is_polygon_clockwise(bow): bow.reverse()
		k.prism(bow, -0.8, 12.2, {wall = pink, base = Color("d6cdbd"), foot = 1.6}, white)
		k.peak(bow, 12.2, _up(x * e * 3.4, 19.9), slate)
		for i in 5 if k.fine else 0:
			var a := (i - 2) * 0.4
			var n := (x * e + d * a * 0.55).normalized()
			var p := d * a * 5.4 + x * e * (6.42 + 2.7 * sqrt(1.0 - a * a * 0.92))
			for row: Array in [[1.3, 3.5], [6.3, 3.2]]:
				k.sign_(_up(p, row[0] - 0.2), n, 1.75, row[1] + 0.45, white, true, 0.1, false)
				k.sign_(_up(p, row[0]), n, 1.25, row[1], Color("6b4630") if i == 2 and row[0] < 2.0 else glass, true, 0.17, false)
		k.bar(_up(x * e * 9.2 - d * 2.9, 12.3), _up(x * e * 9.2 + d * 2.9, 12.3), 0.5, 0.35, white)
		var g := x * e * 9.25                              # the gable with the arms
		k.tri(_up(g + d * 3.1 * e, 12.4), _up(g - d * 3.1 * e, 12.4), _up(g, 14.6), white, false)
		k.tri(_up(g - d * 3.1 * e, 12.4), _up(g + d * 3.1 * e, 12.4), _up(g, 14.6), white, false)
		k.disc(_up(g, 13.2), x * e, 0.55, Color("d8b24a"), 0.12)
		if not k.fine: continue
		k.box(x * e * 9.7, d, 2.6, 0.85, 5.75, 5.95, white)                 # balcony
		for i in 9: k.bar(_up(x * e * 10.45 + d * (i * 0.64 - 2.56), 5.95), _up(x * e * 10.45 + d * (i * 0.64 - 2.56), 6.95), 0.06, 0.06, IRON, false)
		k.bar(_up(x * e * 10.45 - d * 2.6, 6.95), _up(x * e * 10.45 + d * 2.6, 6.95), 0.1, 0.08, IRON, false)
		for i in 3: k.box(x * e * (10.7 - i * 0.45), d, 2.6 - i * 0.3, 0.9, -0.8, 0.25 + i * 0.3, Color("d6cdbd"))
	if not k.fine: return
	for e: float in [-1.0, 1.0]:
		for i in 12:                                      # pilasters and dormers
			var t := -17.2 + i * 3.13
			if absf(t) < 5.6: continue
			k.box(d * t + x * e * 7.05, d, 0.24, 0.12, 0.8, 11.0, white, false)
		for t: float in [-13.4, -9.4, 9.4, 13.4]:
			k.gable(d * t + x * e * 6.0, x, 1.1, 0.8, 12.2, 14.1, 15.0, {wall = white}, slate, 0.0, 0.0, 0.15)
			k.sign_(_up(d * t + x * e * 7.1, 12.6), x * e, 1.0, 1.4, glass, true, 0.05, false)
		k.bar(_up(x * e * 7.15 - d * 17.8, 11.1), _up(x * e * 7.15 + d * 17.8, 11.1), 0.45, 0.4, white, false)
		k.bar(_up(x * e * 7.1 - d * 17.7, 5.9), _up(x * e * 7.1 + d * 17.7, 5.9), 0.2, 0.25, white, false)
		k.bar(_up(d * e * 17.75 - x * 7.2, 11.1), _up(d * e * 17.75 + x * 7.2, 11.1), 0.45, 0.4, white, false)
		k.box(d * e * 10.5, d, 0.9, 0.5, 16.0, 19.3, Color("b98a78"))        # chimneys


## The edge of the old customs quay: railing of cast iron, bollards for ships, lanterns, tables below the Gehry buildings and the
## crane that still stands over the way further west.
const QUAY := [[130.0, 2833.6], [167.0, 2810.6], [182.0, 2803.4], [250.0, 2764.4], [340.0, 2710.6], [400.0, 2676.6], [440.0, 2653.4], [500.0, 2618.6], [540.0, 2596.4], [575.0, 2579.0], [582.0, 2575.4], [603.0, 2564.6]]


static func _hafen(k: Landmarks.Kit) -> void:
	var o := _home("hafen")
	var base: float = Landmarks.SITES.hafen.base
	var top := 35.95 - base
	var gone := 0.0
	for i in QUAY.size() - 1:
		var a := Vector2(QUAY[i][0], QUAY[i][1])
		var b := Vector2(QUAY[i + 1][0], QUAY[i + 1][1])
		var u := (b - a).normalized()
		var inn := Vector2(-u.y, u.x)                      # to the town
		if inn.y < 0.0: inn = -inn
		var long := a.distance_to(b)
		var p := a - o + inn * 0.35
		k.bar(_up(a - o + inn * 0.15, top - 0.12), _up(b - o + inn * 0.15, top - 0.12), 0.75, 0.34, STONE)
		for h: float in [0.45, 0.98]: k.bar(_up(p, top + h), _up(p + u * long, top + h), 0.07, 0.07, IRON, false)
		var t := 1.0 - fmod(gone, 2.5)
		if t < 0.0: t += 2.5
		while t < long:
			var q := p + u * t
			k.bar(_up(q, top), _up(q, top + 1.05), 0.12, 0.12, IRON, false)
			t += 2.5
		t = 12.0 - fmod(gone, 24.0)
		if t < 0.0: t += 24.0
		while t < long:
			var q := a - o + u * t
			k.turned(q + inn * 1.0, [[0.24, top - 0.05], [0.2, top + 0.42, IRON], [0.32, top + 0.5, IRON], [0.3, top + 0.62, IRON], [0.02, top + 0.66, IRON]], 7)
			var l := q + inn * 0.75 + u * 12.0
			if t + 12.0 < long:
				k.turned(l, [[0.16, top], [0.12, top + 0.7, IRON], [0.07, top + 0.8, IRON], [0.06, top + 3.7, IRON]], 6)
				k.turned(l, [[0.14, top + 3.68], [0.24, top + 4.2, Furniture.BULB], [0.3, top + 4.24, IRON], [0.04, top + 4.5, IRON]], 6)
			t += 24.0
		if i > 6: _facing(k, a - o, b - o, -inn, top, 28.9 - base, [4.7, 5.4, 6.4][clampi(i - 7, 0, 2)], i)
		if i == 7: _plate(k, _up(a - o - inn * 0.4, top - 0.06), _up(a - o - inn * 4.7, 28.9 - base), _up(a - o + inn * 3.4, 28.9 - base), _up(a - o + inn * 3.4, top - 0.06), -u, Color("a59a86"))
		if i == QUAY.size() - 2:             # the end of the wall by the stairs
			_plate(k, _up(b - o - inn * 0.4, top - 0.06), _up(b - o - inn * 6.4, 28.9 - base), _up(b - o + inn * 3.4, 28.9 - base), _up(b - o + inn * 3.4, top - 0.06), u, Color("a59a86"))
		gone += long
	# tables below the white and the shining building
	var d := Vector2(0.876, -0.482)
	for row: Array in [[Vector2(506.0, 2630.0), 6], [Vector2(560.0, 2602.0), 0]]:
		for i: int in row[1]:
			var p: Vector2 = row[0] + d * i * 4.6
			_shade(k, p - o, _land(p, 36.0) - base, d, Color("e9e2d2") if i % 2 else Color("b8323a"))
	_crane(k, Vector2(183.7, 2806.8) - o, 35.75 - base, Vector2(0.88, -0.475))


## The sloping wall of a quay in courses of stone, and a strip of slabs behind its edge. out: to the water; foot: metres it stands out below.
static func _facing(k: Landmarks.Kit, a: Vector2, b: Vector2, out: Vector2, top: float, low: float, foot: float, luck: int) -> void:
	var tone := Color("b4a994")
	var slab := Color("c3bcae")
	k.quad(_up(a - out * 3.4, top - 0.06), _up(b - out * 3.4, top - 0.06), _up(b + out * 0.4, top - 0.06), _up(a + out * 0.4, top - 0.06), slab, false)
	k.quad(_up(a + out * 0.4, top - 0.06), _up(b + out * 0.4, top - 0.06), _up(b - out * 3.4, top - 0.06), _up(a - out * 3.4, top - 0.06), slab, false)
	var rows := 9 if k.fine else 3
	var long := a.distance_to(b)
	for r in rows:
		var y0 := lerpf(top - 0.1, low, float(r) / rows)
		var y1 := lerpf(top - 0.1, low, float(r + 1) / rows)
		var d0 := lerpf(0.4, foot, float(r) / rows)
		var d1 := lerpf(0.4, foot, float(r + 1) / rows)
		var col := tone.darkened(0.03 * ((r * 7 + luck) % 4) + (0.22 if r >= rows - 2 and k.fine else 0.0))       # dark where the high water stands
		_plate(k, _up(a + out * d0, y0), _up(b + out * d0, y0), _up(b + out * d1, y1), _up(a + out * d1, y1), out, col)
		if not k.fine: continue
		var up := out * 0.03
		_plate(k, _up(a + out * d0 + up, y0), _up(b + out * d0 + up, y0), _up(b + out * (d0 + 0.05) + up, y0 - 0.08), _up(a + out * (d0 + 0.05) + up, y0 - 0.08), out, tone.darkened(0.32))
		var t := 1.1 + fmod(r * 1.7, 3.4)
		while t < long - 0.3:                  # a joint here and there
			var q := a.lerp(b, t / long)
			var w := (b - a) / long * 0.07
			_plate(k, _up(q + out * d0 + up, y0), _up(q + w + out * d0 + up, y0), _up(q + w + out * d1 + up, y1), _up(q + out * d1 + up, y1), out, tone.darkened(0.26))
			t += 3.4 + fmod(t * 0.7, 1.9)


static func _plate(k: Landmarks.Kit, a: Vector3, b: Vector3, c: Vector3, e: Vector3, out: Vector2, col: Color) -> void:
	if (b - a).cross(c - a).dot(_up(out, 0.5)) < 0.0: k.quad(a, e, c, b, col, false)
	else: k.quad(a, b, c, e, col, false)


## An old portal crane; people ride through between its legs. d: along the quay.
static func _crane(k: Landmarks.Kit, p: Vector2, y: float, d: Vector2) -> void:
	var steel := Color("3f6b74")
	var dark := Color("2c4a52")
	var x := Vector2(-d.y, d.x)
	for e: float in [-1.0, 1.0]:
		for f: float in [-1.0, 1.0]: k.bar(_up(p + x * e * 4.6 + d * f * 2.4, y - 0.3), _up(p + x * e * 3.0 + d * f * 1.8, y + 6.6), 0.5, 0.5, steel, true, 0.36, 0.36)
		k.bar(_up(p + x * e * 4.6 - d * 2.8, y + 0.3), _up(p + x * e * 4.6 + d * 2.8, y + 0.3), 0.5, 0.5, dark)
		k.bar(_up(p + x * e * 3.9 - d * 2.1, y + 3.4), _up(p + x * e * 3.9 + d * 2.1, y + 3.4), 0.2, 0.24, steel, false)
		k.bar(_up(p + d * e * 1.8 - x * 3.3, y + 6.0), _up(p + d * e * 1.8 + x * 3.3, y + 6.0), 0.36, 0.6, steel)
	k.box(p, x, 3.4, 2.3, y + 6.5, y + 6.9, dark)
	k.turned(p, [[1.5, y + 6.9], [1.5, y + 7.5, dark]], 10)
	var out := (d * 0.75 - x * 0.66).normalized()          # the jib points over the water, slewed a little
	var side := Vector2(-out.y, out.x)
	k.gable(p - out * 1.2, out, 2.9, 1.5, y + 7.5, y + 10.2, y + 11.1, {wall = steel, glass = Color("4f6a8a")}, dark, 0.0, 0.0, 0.2)
	k.sign_(_up(p + out * 1.7, y + 8.3), out, 2.2, 1.5, Color("86aebf"), false, 0.06, false)
	var tip := _up(p + out * 13.5, y + 19.0)
	for e: float in [-1.0, 1.0]:
		var low := _up(p + out * 1.9 + side * e * 0.95, y + 7.9)
		k.bar(low, tip, 0.26, 0.3, steel, true, 0.16, 0.16)
		k.bar(_up(p - out * 0.6 + side * e * 0.7, y + 10.8), _up(p - out * 1.0, y + 14.2), 0.2, 0.2, steel, false)
		for i in 6:
			var t := (i + 0.5) / 7.0
			var other := _up(p + out * 1.9 - side * e * 0.95, y + 7.9)
			k.bar(low.lerp(tip, t), other.lerp(tip, t + 0.1), 0.09, 0.09, steel, false)
	k.bar(_up(p - out * 1.0, y + 14.2), tip, 0.07, 0.07, IRON, false)
	k.bar(tip, tip - Vector3.UP * 9.0, 0.06, 0.06, IRON, false)
	k.bar(tip - Vector3.UP * 9.0, tip - Vector3.UP * 9.9, 0.34, 0.24, Color("d8a020"), false)


static func _stone(k: Landmarks.Kit, p: Vector2, y: float, r: float, h: float, turn: float, col := Color("8f918c")) -> void:
	k.turned(p, [[r, y - 0.4], [r * 1.05, y + h * 0.35, col], [r * 0.7, y + h * 0.85, col.lightened(0.05)], [0.02, y + h, col.lightened(0.1)]], 5, Callable(), turn)


## Lantern of stone as in the gardens of Kyoto.
static func _stone_lantern(k: Landmarks.Kit, p: Vector2, y: float, size: float) -> void:
	var grey := Color("a9aaa2")
	k.turned(p, [[0.42 * size, y - 0.2], [0.42 * size, y + 0.16 * size, grey], [0.17 * size, y + 0.26 * size, grey], [0.15 * size, y + 0.95 * size, grey], [0.4 * size, y + 1.08 * size, grey], [0.4 * size, y + 1.2 * size, grey]], 6)
	k.turned(p, [[0.25 * size, y + 1.2 * size], [0.25 * size, y + 1.55 * size, Furniture.BULB]], 6)
	k.turned(p, [[0.62 * size, y + 1.5 * size], [0.6 * size, y + 1.6 * size, grey], [0.2 * size, y + 1.86 * size, grey], [0.12 * size, y + 1.96 * size, grey], [0.02, y + 2.15 * size, grey]], 6)


## A pine whose crown is cut into clouds.
static func _cloud_pine(k: Landmarks.Kit, p: Vector2, y: float, size: float, turn: float, leaf := Color("3f8457")) -> void:
	var bark := Color("6b4a3a")
	var f := Vector2.from_angle(turn)
	var from := _up(p, y - 0.2)
	var knees := [_up(p + f * 0.35 * size, y + 1.0 * size), _up(p - f * 0.15 * size, y + 1.9 * size), _up(p + f * 0.3 * size, y + 2.8 * size)]
	for i in 3:
		k.bar(from, knees[i], (0.3 - i * 0.07) * size, (0.3 - i * 0.07) * size, bark, false)
		from = knees[i]
	for c: Array in [[0.95, 0.4, 1.35, 0.85], [-0.95, -0.3, 1.95, 0.8], [0.7, -0.75, 2.35, 0.65], [-0.35, 0.8, 1.6, 0.6], [0.3, 0.0, 2.95, 0.75]]:
		var q := p + (f * float(c[0]) + f.orthogonal() * float(c[1])) * size
		var r: float = c[3] * size
		var h: float = y + c[2] * size
		k.bar(_up(p + f * 0.1 * size, h - 0.35 * size), _up(q, h), 0.1 * size, 0.1 * size, bark, false)
		k.turned(q, [[0.02, h - 0.1 * size], [r, h + 0.05 * size, leaf.darkened(0.25)], [r * 0.85, h + 0.32 * size, leaf], [0.02, h + 0.5 * size, leaf.lightened(0.08)]], 7, Callable(), c[0])


## Nordpark: jets in the great basin, and lanterns, rocks and cut pines around the pond of the Japanese garden.
static func _nordpark(k: Landmarks.Kit) -> void:
	var o := _home("nordpark")
	var base: float = Landmarks.SITES.nordpark.base
	# the water garden: a still pool between rows of pillars of pale stone that carry a frame of beams, with a taller gate in the middle of each side
	var rock := Color("c9bda6")
	var beam := Color("8d8271")
	var u := Vector2(0.981, -0.194)
	var v := Vector2(0.194, 0.981)
	var mid := Vector2(-245.7, -1718.8)
	for side: Array in [[v, u, 20.4, 14.1], [-v, u, 20.4, 14.1], [u, v, 14.1, 20.4], [-u, v, 14.1, 20.4]]:
		var out: Vector2 = side[0]
		var way: Vector2 = side[1]
		var half: float = side[3]
		var line := mid + out * float(side[2])
		var top := _land(line, 33.2) - base + 2.55
		var n := roundi((half - 2.2) / 2.5)
		for e: float in [-1.0, 1.0]:
			for i in n + 1:
				var p: Vector2 = line + way * e * lerpf(2.2, half, float(i) / n)
				k.box(p - o, way, 0.42 if i == 0 else 0.3, 0.6, _land(p, 33.2) - base - 0.4, top + (0.45 if i == 0 else 0.0), rock.lightened(0.06 * (i % 2)))
			for t: float in [-0.35, 0.35]: k.bar(_up(line + way * e * 2.5 + out * t - o, top + 0.1), _up(line + way * e * (half + 0.4) + out * t - o, top + 0.1), 0.16, 0.2, beam, false)
			for i in 14 if half > 15.0 else 9:
				var p := line + way * e * (3.0 + i * 1.25) - o
				k.box(p, out, 0.85, 0.06, top + 0.2, top + 0.32, beam, false)
				if (i * 7 + int(half)) % 5 == 0: k.turned(p, [[0.3, top + 0.1], [0.9, top + 0.4, Color("5f9a4c")], [0.6, top + 0.75, Color("6dab55")], [0.02, top + 0.85, Color("6dab55")]], 6)
		for t: float in [-0.4, 0.4]: k.bar(_up(line - way * 2.9 + out * t - o, top + 0.57), _up(line + way * 2.9 + out * t - o, top + 0.57), 0.2, 0.24, beam)
		for i in 5: k.box(line + way * (i - 2) * 1.2 - o, out, 0.95, 0.07, top + 0.69, top + 0.82, beam, false)
	for i in 9:                                   # reeds in a corner of it
		var p := mid + u * (-2.5 + (i % 3) * 0.5) + v * (7.8 + (i / 3) * 0.5) - o
		k.bar(_up(p, 0.2), _up(p + Vector2.from_angle(i * 2.1) * 0.25, 1.9 + (i % 4) * 0.2), 0.18, 0.18, Color("9aa04e"), false, 0.03, 0.03)
	_roundel(k, ROUNDEL - o, _land(ROUNDEL, 34.2) - base, u)
	for l: Array in [[-384.5, -1816.5, 1.15], [-405.5, -1822.0, 1.0], [-383.5, -1843.5, 1.3], [-372.0, -1797.0, 1.0], [-411.5, -1799.0, 1.2]]:
		var p := Vector2(l[0], l[1])
		_stone_lantern(k, p - o, _land(p, 34.4) - base, l[2])
	var n := 0
	for r: Array in [[-404.0, -1833.0, 1.0, 1.3], [-405.2, -1830.8, 0.7, 0.8], [-381.6, -1839.2, 1.0, 1.6], [-383.6, -1840.2, 0.8, 0.9], [-379.8, -1838.4, 0.6, 0.7], [-376.4, -1822.4, 0.9, 1.2], [-377.6, -1820.6, 0.6, 0.6],
			[-403.6, -1801.5, 0.9, 1.1], [-402.2, -1799.9, 0.6, 0.7], [-399.4, -1846.5, 1.1, 1.8], [-401.2, -1848.3, 0.9, 1.2], [-398.0, -1848.9, 0.7, 0.9], [-373.8, -1812.6, 0.9, 1.1], [-390.0, -1797.4, 0.7, 0.8]]:
		var p := Vector2(r[0], r[1])
		n += 1
		_stone(k, p - o, _land(p, 34.2) - base, r[2], r[3], n * 1.1)
	for t: Array in [[-375.4, -1809.6, 1.25, 0.4], [-379.0, -1825.0, 1.1, 2.6], [-412.0, -1828.5, 1.3, 1.5], [-386.0, -1845.8, 1.2, 4.0], [-396.6, -1796.0, 1.0, 5.2], [-369.6, -1813.5, 0.8, 3.3]]:
		var p := Vector2(t[0], t[1])
		_cloud_pine(k, p - o, _land(p, 34.3) - base, t[2], t[3])
	_cloud_pine(k, Vector2(-404.0, -1808.0) - o, _land(Vector2(-404.0, -1808.0), 34.3) - base, 0.95, 0.9, Color("b8413a"))      # a red maple


## The round flower garden: beds of summer flowers in three rings between its paths, clipped yews at the four entrances.
static func _roundel(k: Landmarks.Kit, p: Vector2, y: float, u: Vector2) -> void:
	var leaf := Color("4f9445")
	var tints := [Color("6a4fd0"), Color("f2c531"), Color("f6f3ec"), Color("e2483f"), Color("f08fb4")]
	var turn := u.angle()
	# [from, to, metres kept free beside the paths, colours of its rows]
	for bed: Array in [[1.2, 9.0, 0.0, [0, 0, 2, 0]], [12.2, 18.4, 1.6, [1, 0, 0, 3]], [21.6, 24.4, 1.8, [2, 4]]]:
		var rows: Array = bed[3]
		for quarter in 4:
			var parts := 8
			for i in parts:
				var pts := []
				for e: Array in [[bed[0], i], [bed[1], i], [bed[1], i + 1], [bed[0], i + 1]]:
					var r: float = e[0]
					var free: float = asin(minf(float(bed[2]) / r, 0.9))
					pts.append(p + Vector2.from_angle(turn + quarter * PI / 2 + lerpf(free, PI / 2 - free, float(e[1]) / parts)) * r)
				k.quad(_up(pts[0], y + 0.18), _up(pts[3], y + 0.18), _up(pts[2], y + 0.18), _up(pts[1], y + 0.18), leaf, false)
				k.quad(_up(pts[1], y - 0.3), _up(pts[1], y + 0.18), _up(pts[2], y + 0.18), _up(pts[2], y - 0.3), leaf.darkened(0.15), false)
				k.quad(_up(pts[3], y - 0.3), _up(pts[3], y + 0.18), _up(pts[0], y + 0.18), _up(pts[0], y - 0.3), leaf.darkened(0.15), false)
			for row in rows.size():
				var r := lerpf(bed[0], bed[1], (row + 0.5) / rows.size())
				var free: float = asin(minf((float(bed[2]) + 0.4) / r, 0.9))
				var n := maxi(3, roundi(r * (PI / 2 - 2.0 * free) / 1.25))
				for i in n:
					var a := lerpf(free, PI / 2 - free, (i + 0.5) / n) + quarter * PI / 2 + turn
					var size := 0.46 + 0.14 * ((i * 5 + row * 3) % 4) / 3.0
					var tint: Color = tints[rows[row]] if (i + row) % 5 else tints[(int(rows[row]) + 1) % 5]
					var at := p + Vector2.from_angle(a) * r
					for j in 5:
						var one := Vector2.from_angle(i * 1.3 + j * TAU / 5) * size
						var two := Vector2.from_angle(i * 1.3 + (j + 1) * TAU / 5) * size
						k.tri(_up(at + two, y + 0.15), _up(at + one, y + 0.15), _up(at, y + 0.62), tint.lightened(0.1 * (j % 2)), false)
	k.turned(p, [[1.25, y - 0.3], [1.25, y + 0.5, STONE], [0.95, y + 0.55, LIGHT], [0.9, y + 0.4, STONE], [0.03, y + 0.42, Color("6fb7d2")]], 12)
	for quarter in 4:
		var a := Vector2.from_angle(turn + quarter * PI / 2)
		for e: float in [-1.0, 1.0]:
			var q := p + a * 28.4 + a.orthogonal() * e * 3.4
			k.turned(q, [[0.7, y - 0.4], [0.95, y + 0.4, Color("2f6b3c")], [0.75, y + 2.0, Color("2f6b3c")], [0.05, y + 3.3, Color("387a45")]], 8)


## A pergola of brick pillars in two rows from a to b, with beams, slats and vines.
static func _pergola(k: Landmarks.Kit, a: Vector2, b: Vector2, o: Vector2, base: float) -> void:
	var brick := Color("b0503c")
	var wood := Color("c9bda2")
	var d := (b - a).normalized()
	var x := Vector2(-d.y, d.x)
	var long := a.distance_to(b)
	var n := roundi(long / 3.3)
	var top := _land((a + b) / 2.0, 34.6) - base + 2.7
	for e: float in [-1.0, 1.0]:
		for i in n + 1:
			var p := a + d * long * i / n + x * e * 2.45
			k.box(p - o, d, 0.32, 0.32, _land(p, 34.6) - base - 0.4, top, brick.darkened(0.06 * (i % 2)))
		k.bar(_up(a - d * 0.4 + x * e * 2.45 - o, top + 0.1), _up(b + d * 0.4 + x * e * 2.45 - o, top + 0.1), 0.2, 0.2, wood)
	for i in int(long / 1.1):
		var p := a + d * (0.55 + i * 1.1) - o
		k.box(p, x, 2.9, 0.06, top + 0.2, top + 0.36, wood, false)
		if (i * 11) % 7 < 1:
			var q := p + x * (1.6 if i % 2 else -1.8)
			k.turned(q, [[0.4, top + 0.1], [1.2, top + 0.45, Color("5a9648")], [0.8, top + 0.85, Color("69a852")], [0.02, top + 0.95, Color("69a852")]], 6)


## An arc of water from a to b that rises `up` metres above the straight line.
static func _arc(k: Landmarks.Kit, a: Vector3, b: Vector3, up: float, thick: float) -> void:
	var was := a
	for i in 5:
		var t := (i + 1) / 5.0
		var p := a.lerp(b, t) + Vector3.UP * up * 4.0 * t * (1.0 - t)
		k.bar(was, p, thick, thick, FOAM, false, thick * 1.12, thick * 1.12)
		was = p


## The great square of the Nordpark: a fountain of two dark basins in a square pool, brick pergolas at its corners and the exhibition
## hall of 1937 with its stone pillars at the far end.
static func _nordpark_platz(k: Landmarks.Kit) -> void:
	var o := _home("nordpark_platz")
	var base: float = Landmarks.SITES.nordpark_platz.base
	var y := _land(Vector2(-8, -1930), 34.5) - base
	# the pool and its rim
	var rim := Landmarks._points(POOL)
	for i in rim.size(): rim[i] -= o
	var turn := signf(Landmarks._area(rim)) * signf(Landmarks._area(Landmarks._rect(Vector2.ZERO, Vector2(1, 0), 1, 1)))
	if turn < 0.0: rim.reverse()
	var inner := Landmarks._inset(rim, Landmarks._same(rim.size(), 0.35))
	var edge := Landmarks._inset(rim, Landmarks._same(rim.size(), -0.9))
	k.skin(edge, y - 0.6, edge, y + 0.42, STONE)
	k.skin(edge, y + 0.42, inner, y + 0.42, LIGHT)
	k.skin(inner, y + 0.42, inner, y - 0.6, STONE.darkened(0.15), false)
	var dark := Color("5b5651")
	var wet := Color("8fc4d6")
	k.turned(Vector2.ZERO, [[5.9, y - 0.6], [5.9, y + 0.65, dark], [6.6, y + 0.7, dark.lightened(0.08)], [6.6, y + 0.98, dark.lightened(0.08)], [6.2, y + 1.0, dark.lightened(0.2)], [6.1, y + 0.9, dark], [3.5, y + 0.9, wet],
		[3.5, y + 1.3, dark], [3.9, y + 1.35, dark.lightened(0.08)], [3.9, y + 1.6, dark.lightened(0.08)], [3.6, y + 1.62, dark.lightened(0.2)], [3.5, y + 1.52, dark], [0.02, y + 1.52, wet]], 32)
	var spout := func(p: Vector2, y0: float, h: float, thick: float) -> void:
		k.turned(p, [[thick * 0.7, y0], [thick * 0.75, y0 + h * 0.7, FOAM], [thick * 1.3, y0 + h * 0.9, FOAM], [0.02, y0 + h, FOAM]], 5)
		for i in 4:                               # drops that fall back
			var a := Vector2.from_angle(i * TAU / 4 + p.angle() + h)
			k.bar(_up(p + a * thick * 1.2, y0 + h * 0.96), _up(p + a * thick * 2.6, y0 + h * (0.62 - 0.05 * i)), thick * 0.5, thick * 0.5, FOAM, false, 0.03, 0.03)
	k.outlined = false
	spout.call(Vector2.ZERO, y + 1.5, 7.4, 0.3)
	for i in 14:
		var a := i * TAU / 14
		spout.call(Vector2.from_angle(a) * 2.1, y + 1.5, 4.3 + 0.5 * (i % 2), 0.19)
	for i in 16:
		var a := Vector2.from_angle(i * TAU / 16 + 0.1)
		_arc(k, _up(a * 3.7, y + 1.6), _up(a * 5.8, y + 0.95), 2.0, 0.1)
	for i in 4:                                   # and four bundles that spring from the pool into the lower basin
		for j in 4:
			var a := Vector2.from_angle(i * PI / 2 - 0.195 + PI / 4 + (j - 1.5) * 0.07)
			_arc(k, _up(a * 11.5, y + 0.15), _up(a * 6.0, y + 0.95), 1.7, 0.09)
	k.outlined = true
	for l: Array in PERGOLAS:
		for i in l.size() - 1:
			_pergola(k, l[i], l[i + 1], o, base)
	# the exhibition hall
	var d := Vector2(0.981, -0.195)
	var south := Vector2(0.195, 0.981)
	var c := Vector2(-0.4, -2017.9) - o
	var g := _land(Vector2(1.0, -2010.0), 35.0) - base
	var wall := Color("c4b8a4")
	k.gable(c, d, 16.8, 5.5, g - 0.8, g + 6.1, g + 9.6, {wall = wall}, Color("6d5a50"), 5.5, 5.5, 0.7)
	var front := c + south * 5.5
	k.box(front + south * 0.7, d, 13.0, 1.1, g - 0.8, g + 0.35, STONE)
	k.box(front + south * 1.4, d, 13.0, 1.1, g - 0.8, g + 0.17, STONE.darkened(0.05), false)
	k.sign_(_up(front, g + 0.35), south, 23.6, 4.8, Color("a39783"), false, 0.04, false)
	for i in 10:
		var p := front + d * (i - 4.5) * 2.3
		Landmarks._sash(k, _up(p, g + 0.6), south, 1.35, 4.2, Vector2i(2, 5), Color("ece8dc"), Color("6f8ba8"))
	for i in 11: k.box(front + d * (i - 5) * 2.3 + south * 0.45, d, 0.24, 0.4, g + 0.3, g + 5.3, wall.lightened(0.1))
	k.box(front + south * 0.45, d, 12.0, 0.45, g + 5.2, g + 6.0, wall)
	for i in 10: Landmarks._sash(k, _up(c - south * 5.5 + d * (i - 4.5) * 2.9, g + 0.9), -south, 1.35, 4.0, Vector2i(2, 5), Color("ece8dc"), Color("6f8ba8"))


## Red grit under the great square and the water garden of the Nordpark; called before the water is painted.
static func grit(key: Vector2i, look: Image, kinds: Image) -> void:
	var box := Rect2(Vector2(key) * OsmLand.SIZE, Vector2.ONE * OsmLand.SIZE)
	if not box.intersects(Rect2(-275, -2020, 345, 340)): return
	for ring: Array in [SQUARE, [-264.0, -1736.0, -235.8, -1741.6, -227.2, -1701.4, -255.9, -1696.0]]:
		OsmLand._fill(look, kinds, box.position, [Landmarks._points(ring)], GRIT, OsmLand.Kind.HARD)


## Aquarium and museum of natural history: four wings of pale slabs that lean out over a ground floor in the shade, pyramids of glass with
## red ribs on top, and a small one over the entrance beside the stair tower.
static func _aquazoo(k: Landmarks.Kit) -> void:
	var slab := Color("cfcfc9")
	var joint := Color("b4b5b1")
	var shade := Color("4b525c")
	var red := Color("a8404a")
	var glass := Color("9db4d2")
	var roof := Color("a7a9a8")
	var none := Color(0, 0, 0, 0)
	var east := Vector2(0.981, -0.195)
	var north := Vector2(-0.195, -0.981)
	var ring := Landmarks._ring("aquazoo", "a")
	var body := Landmarks._fewer(ring, 1.3)
	var foot := Landmarks._inset(body, Landmarks._same(body.size(), 1.5))
	k.prism(foot, -3.0, 3.0, {wall = shade, glass = Color("7d93ad"), h = 3.0, up = 0.1, bay = 2.6, gap = 0.2, foot = 2.9, top = 0.3}, none)
	k.skin(foot, 2.8, body, 3.9, joint.darkened(0.12))
	k.prism(body, 3.9, 9.1, {wall = joint, glass = slab, h = 1.7, up = 0.05, bay = 2.2, gap = 0.05}, roof)
	k.skin(body, 9.1, Landmarks._inset(body, Landmarks._same(body.size(), 0.5)), 9.3, joint)
	var tent := func(c: Vector2, r: float, y0: float, y1: float) -> void:
		var low := Landmarks._circle(c, r, 8, 0.19)
		var high := Landmarks._circle(c, r * 0.12, 8, 0.19)
		k.skin(low, y0 - 0.1, high, y1, glass)
		k.flat(high, y1, red)
		if y0 > 9.0: k.prism(Landmarks._circle(c, r + 0.15, 8, 0.19), 8.9, y0, {wall = joint}, none)
		for i in 8 if k.fine else 0:
			var j := (i + 1) % 8
			var a := _up(low[i], y0)
			var b := _up(high[i], y1 + 0.05)
			k.bar(a, b, 0.22, 0.22, red, false)
			for t: float in [0.0, 0.33, 0.66]: k.bar(a.lerp(b, t), _up(low[j], y0).lerp(_up(high[j], y1 + 0.05), t), 0.12, 0.14, red if t == 0.0 else Color("dfe4ea"), false)
			k.bar(a.lerp(_up(low[j], y0), 0.5), b.lerp(_up(high[j], y1), 0.5), 0.08, 0.1, Color("dfe4ea"), false)
		k.bar(_up(c - east * r * 0.24, y1 + 0.2), _up(c + east * r * 0.24, y1 + 0.2), 0.5, 0.12, red.darkened(0.2), false)
		k.bar(_up(c - north * r * 0.24, y1 + 0.2), _up(c + north * r * 0.24, y1 + 0.2), 0.5, 0.12, red.darkened(0.2), false)
	tent.call(Vector2.ZERO, 12.0, 9.2, 15.0)
	tent.call(Vector2(8.5, -16.8), 7.6, 9.6, 12.4)
	tent.call(Vector2(-17.5, -5.7), 6.2, 9.6, 12.0)
	tent.call(Vector2(-6.0, 17.6), 7.0, 9.6, 12.4)
	tent.call(Vector2(19.5, 7.8), 6.6, 9.4, 11.8)
	# solar panels on their slanted frames
	for e: float in [-1.4, 1.4]: k.bar(_up(Vector2(16.0, 8.5) + north * e, 11.0), _up(Vector2(21.0, 7.5) + north * e, 13.4), 2.4, 0.12, Color("e2e8ee"))
	# bay windows with plants along the wings
	for i in body.size() if k.fine else 0:
		var p := body[i]
		var q := body[(i + 1) % body.size()]
		if p.distance_to(q) < 9.0: continue
		var way := (q - p).normalized()
		var out := Vector2(way.y, -way.x)
		var at := p + way * 1.7
		k.box(at + out * 0.3, way, 1.3, 0.7, 4.6, 8.4, shade)
		k.sign_(_up(at + out * 1.0, 5.4), out, 2.0, 2.4, Color("7d93ad"), false, 0.04, false)
		k.box(at + out * 0.45, way, 1.45, 0.85, 4.2, 5.0, joint)
		k.box(at + out * 0.45, way, 1.3, 0.75, 4.95, 5.35, Color("5f9a4c"), false)
		k.box(at + out * 0.4, way, 1.4, 0.8, 8.4, 8.8, Color("6dab55"), false)
	# stair tower, the glass front of the hall and the roof over the entrance
	var stair := Vector2(24.7, -7.2)
	k.prism(Landmarks._circle(stair, 2.7, 8, 0.19), -1.0, 11.2, {wall = joint, glass = slab, h = 1.7, up = 0.05, bay = 1.9, gap = 0.05}, roof)
	k.box(stair + east * 2.45, east, 0.12, 0.12, 0.0, 11.2, shade, false)
	var hall := Vector2(22.6, -13.4)
	k.box(hall, east, 0.6, 4.2, -0.5, 8.3, shade)
	for i in 5: Landmarks._sash(k, _up(hall + east * 0.6 + north * (i - 2) * 1.5, 4.0), east, 1.15, 3.6, Vector2i(1, 2), shade.lightened(0.15), Color("8fa9c8"), false, shade)
	k.sign_(_up(hall + east * 0.6, 0.0), east, 5.2, 2.7, Color("7d93ad"), false, 0.06, false)
	for i in 5: k.sign_(_up(hall + east * 0.6 + north * (i - 2) * 1.3, 0.0), east, 0.14, 2.8, red, false, 0.1, false)
	var porch := Vector2(28.6, -13.6)
	var over := Landmarks._circle(porch, 4.1, 8, 0.19)
	k.skin(over, 2.95, over, 3.2, red)
	k.peak(over, 3.2, _up(porch, 5.2), Color("b98f98"))
	k.flat_down(PackedVector2Array([over[7], over[1], over[3], over[5]]), 2.97, shade)
	for i in 8:
		k.bar(_up(over[i], 3.2), _up(porch, 5.25), 0.14, 0.14, red, false)
		if i % 2 == 0: k.box(over[i].lerp(porch, 0.12), east, 0.09, 0.09, -0.6, 3.0, shade, false)
	# a board for the name, and a banner with a fish
	k.sign_(_up(Vector2(24.1, -22.9), 5.3), east, 3.6, 3.4, Color("f4f5f2"), false, 0.15)
	var flag := Vector2(33.2, 3.5)
	k.sign_(_up(flag, 4.6), east, 7.2, 4.0, Color("2f78b8"), false, 0.12)
	if k.fine:
		var f := Vector3(east.x, 0, east.y) * 0.18
		var x := Vector3(north.x, 0, north.y)
		var o := _up(flag, 6.6) + f
		for i in 14:
			var a := i * TAU / 14
			var b := (i + 1) * TAU / 14
			k.tri(o, o + x * cos(a) * 1.7 + Vector3.UP * sin(a) * 1.05, o + x * cos(b) * 1.7 + Vector3.UP * sin(b) * 1.05, Color("ffcf3a"), false)
		k.tri(o - x * 1.4, o - x * 2.7 + Vector3.UP * 1.0, o - x * 2.7 - Vector3.UP * 1.0, Color("ff9a3c"), false)
		for t: float in [-0.3, 0.45]: k.quad(o + f * 0.1 + x * (t + 0.15) - Vector3.UP * 0.9, o + f * 0.1 + x * (t + 0.15) + Vector3.UP * 0.9, o + f * 0.1 + x * (t - 0.12) + Vector3.UP * 0.9, o + f * 0.1 + x * (t - 0.12) - Vector3.UP * 0.9, Color("f6f3ea"), false)
		k.disc(o + x * 1.1 + Vector3.UP * 0.3, east, 0.17, Color("23273a"), 0.05)
	# the steel air shaft in front of the south wing
	k.turned(Vector2(35.5, -4.0), [[1.0, -1.0], [1.0, 3.2, Color("8b949e")], [0.85, 3.25, shade], [0.85, 4.3, shade], [1.0, 4.35, Color("aab2ba")], [1.0, 4.7, Color("aab2ba")], [0.02, 4.8, Color("aab2ba")]], 14)


## The two horse tamers at the gate of the Nordpark: a naked man leads a heavy horse, both of pale stone on a block.
static func _rosse(k: Landmarks.Kit) -> void:
	var o := _home("rosse")
	var base: float = Landmarks.SITES.rosse.base
	var pale := Color("ded8ca")
	var f := Vector2(0.984, -0.176)
	for e: float in [-1.0, 1.0]:
		var p := Vector2(322.9, -1884.7) if e > 0.0 else Vector2(318.8, -1908.2)
		var y := _land(p, 36.0) - base
		k.box(p - o, f, 2.6, 1.15, y - 0.4, y + 1.7, STONE)
		k.box(p - o, f, 2.75, 1.3, y - 0.4, y + 0.25, STONE.darkened(0.08))
		horse(k, p - o - f.orthogonal() * e * 0.35, f, y + 1.7, 1.45, pale)
		_figure(k, _up(p - o + f * 0.7 + f.orthogonal() * e * 0.65, y + 1.7), f, 1.75, pale.lightened(0.08), 0.6 * e)


# ---------------------------------------------------------------- figures in the streets and parks

## Lifelike people who stand on advertising columns all over the town: [x, z, way they look, who]. The columns are street furniture.
const PILLARS := {
	"pillars_west": [[1549.6, 1433.8, 2.6, "pair"], [1454.3, 1806.9, 0.4, "bride"], [1454.4, 1298.9, 0.2, "stranger"]],
	"pillars_station": [[2927.8, 2155.4, 0.6, "photographer"], [2596.4, 1755.2, 1.8, "father"]],
	"pillars_marlis": [[725.4, 2578.3, 2.4, "marlis"]],
	"pillars_tourist": [[284.5, -2220.1, 1.0, "tourist"]],
	"pillars_reader": [[5185.6, 721.0, 1.4, "reader"]],
	"hofgarten_art": [[1721.9, 911.3, 1.2, "pair"]],
	"ehrenhof_art": [[1500.1, 692.8, 0.3, "business"]]}


static func _pillar_people(k: Landmarks.Kit, id: String) -> void:
	var o := _home(id)
	var base: float = Landmarks.SITES[id].base
	var net := Streets.shared()
	for l: Array in PILLARS[id]:
		var p := Vector2(l[0], l[1])
		var q := Things.beside(net, p, Vector2(0.5, 0.5)) if net != null else p
		if q.is_finite(): p = q                           # beside the way, not on it
		var y: float = _land(p, 36.0) - base
		_pillar(k, p - o, y, l[2])
		y += 3.42
		var d := Vector2.from_angle(l[2])
		var side := d.orthogonal()
		match str(l[3]):
			"pair":
				_person(k, _up(p - o - side * 0.24, y), d, 0.98, Color("3a4a6b"), Color("2c3240"), Color("4a3426"))
				_person(k, _up(p - o + side * 0.24, y), d, 0.92, Color("c65a4a"), Color("d9cdb8"), Color("8a5a2c"))
			"bride":
				k.turned(p - o, [[0.46, y], [0.4, y + 0.25, Color("fbf9f4")], [0.13, y + 1.0, Color("fbf9f4")]], 9)
				_person(k, _up(p - o, y), d, 0.95, Color("fbf9f4"), Color("fbf9f4"), Color("5a3a26"))
				k.bar(_up(p - o - d * 0.12, y + 1.62), _up(p - o - d * 0.36, y + 0.7), 0.34, 0.05, Color("ffffff"), false)
			"stranger":
				_person(k, _up(p - o, y), d, 0.96, Color("5b6b4a"), Color("3a3630"), Color("2a2320"))
				k.box(p - o + side * 0.42, d, 0.24, 0.09, y, y + 0.42, Color("8a5a36"))
			"photographer":
				_person(k, _up(p - o, y), d, 1.0, Color("b0a27c"), Color("44505e"), Color("3a2c22"))
				k.box(p - o + d * 0.3, d, 0.12, 0.1, y + 1.5, y + 1.64, Color("23262b"))
			"father":
				_person(k, _up(p - o - side * 0.2, y), d, 1.02, Color("6d86a8"), Color("3c4048"), Color("4a3426"))
				_person(k, _up(p - o + side * 0.26, y), d, 0.66, Color("e0b03c"), Color("3f5f8c"), Color("8a5a2c"))
			"tourist":
				_person(k, _up(p - o, y), d, 1.0, Color("e8c050"), Color("b8a878"), Color("7a5030"))
				k.box(p - o + side * 0.45, d, 0.34, 0.12, y, y + 0.62, Color("a83a34"))
			"reader":
				_person(k, _up(p - o, y), d, 0.95, Color("4f7f78"), Color("5a4a5c"), Color("8a4a2c"))
				k.bar(_up(p - o + d * 0.3 - side * 0.16, y + 1.12), _up(p - o + d * 0.3 + side * 0.16, y + 1.12), 0.22, 0.05, Color("f4efe2"), false)
			"marlis": _person(k, _up(p - o, y), d, 0.95, Color("a8486a"), Color("40384a"), Color("c8a050"))
			"business":
				_person(k, _up(p - o, y), d, 1.02, Color("3a3f4c"), Color("3a3f4c"), Color("3a2c22"))
				k.box(p - o + side * 0.42, d, 0.2, 0.06, y + 0.35, y + 0.68, Color("4a3426"))


## True where Things must not put a column of its own.
static func is_pillar(p: Vector2) -> bool:
	for id: String in PILLARS:
		for l: Array in PILLARS[id]:
			if Vector2(l[0], l[1]).distance_to(p) < 2.0: return true
	return false


## The column itself, like Furniture's but with a flat lid to stand on.
static func _pillar(k: Landmarks.Kit, p: Vector2, y: float, turn: float) -> void:
	var stone := Color("a9aca8")
	k.turned(p, [[0.66, y - 0.7], [0.66, y + 0.34, stone], [0.6, y + 0.38, stone], [0.6, y + 2.92, Color("e4e6ea")], [0.8, y + 2.98, Color("8b929c")], [0.8, y + 3.12, Color("8b929c")], [0.62, y + 3.2, Color("c9ced6")], [0.6, y + 3.42, Color("c9ced6")], [0.01, y + 3.43, Color("c9ced6")]], 14)
	var tints := ["ffb648", "58b7c4", "f0605a", "7a4f9e", "5fae6b", "ffd84f", "2f5fae"]
	for i in 7:
		var n := Vector2.from_angle(turn + i * TAU / 7)
		k.sign_(_up(p + n * 0.56, y + 0.55 + (i % 3) * 0.14), n, 0.48, 1.35, Color(str(tints[i])), false, 0.07, false)
		k.sign_(_up(p + n * 0.56, y + 1.0 + (i % 3) * 0.14), n, 0.26, 0.6, Color(str(tints[(i + 3) % 7])), false, 0.09, false)
		k.sign_(_up(p + n * 0.56, y + 2.2 + (i % 2) * 0.05), n, 0.44, 0.55, Color(str(tints[(i + 5) % 7])), false, 0.07, false)


## A person in clothes, about 1.8 m at size 1.
static func _person(k: Landmarks.Kit, p: Vector3, d: Vector2, size: float, top: Color, legs: Color, hair: Color) -> void:
	var f := Vector3(d.x, 0, d.y)
	var x := Vector3(-d.y, 0, d.x)
	var skin := Color("eebd98")
	for e: float in [-1.0, 1.0]:
		k.bar(p + x * e * 0.1 * size, p + (x * e * 0.09 + Vector3.UP * 0.86) * size, 0.15 * size, 0.19 * size, legs)
		k.bar(p + (x * e * 0.1 + f * 0.05 + Vector3.UP * 0.04) * size, p + (x * e * 0.1 + f * 0.2 + Vector3.UP * 0.04) * size, 0.12 * size, 0.09 * size, Color("2a2420"), false)
		k.bar(p + (x * e * 0.22 + Vector3.UP * 1.42) * size, p + (x * e * 0.29 + Vector3.UP * 0.92 + f * 0.05) * size, 0.11 * size, 0.12 * size, top, false)
		k.bar(p + (x * e * 0.29 + Vector3.UP * 0.92 + f * 0.05) * size, p + (x * e * 0.29 + Vector3.UP * 0.8 + f * 0.07) * size, 0.08 * size, 0.09 * size, skin, false)
	k.bar(p + Vector3.UP * 0.82 * size, p + Vector3.UP * 1.48 * size, 0.34 * size, 0.22 * size, top, true, 0.44 * size, 0.24 * size)
	var c := Vector2(p.x, p.z)
	k.turned(c, [[0.05 * size, p.y + 1.46 * size], [0.1 * size, p.y + 1.56 * size, skin], [0.115 * size, p.y + 1.68 * size, skin], [0.1 * size, p.y + 1.74 * size, hair], [0.02, p.y + 1.81 * size, hair]], 7)
	k.bar(p + (Vector3.UP * 1.56 - f * 0.05) * size, p + (Vector3.UP * 1.76 - f * 0.05) * size, 0.2 * size, 0.16 * size, hair, false)


## West bank of the old town: people on columns and the column of St. Mary.
static func _pillars_west(k: Landmarks.Kit) -> void:
	_pillar_people(k, "pillars_west")
	var p := Vector2(1479.4, 1953.4)
	var y: float = _land(p, 35.5) - float(Landmarks.SITES.pillars_west.base)
	var q := p - _home("pillars_west")
	var d := Vector2(0.966, 0.26)
	var sand := Color("d8c9a6")
	for i in 3: k.box(q, d, 2.3 - i * 0.45, 2.3 - i * 0.45, y - 0.3 + i * 0.3, y + 0.3 + i * 0.3, sand.darkened(0.1 - i * 0.04))
	k.box(q, d, 1.05, 1.05, y + 0.9, y + 3.4, sand)
	k.box(q, d, 1.2, 1.2, y + 3.4, y + 3.7, sand.lightened(0.08))
	for i in 4: _figure(k, _up(q + (d * (1.0 if i % 2 else -1.0) + d.orthogonal() * (1.0 if i / 2 else -1.0)) * 1.1, y + 0.9), Vector2.from_angle(i * PI / 2 + 0.6), 0.9, sand.lightened(0.1))
	k.turned(q, [[0.55, y + 3.7], [0.42, y + 4.1, sand], [0.36, y + 9.4, sand], [0.62, y + 10.0, sand.lightened(0.1)], [0.62, y + 10.25, sand]], 10)
	_robe(k, _up(q, y + 10.25), 2.3, Color("f3ecdc"))


## A saint in a long robe.
static func _robe(k: Landmarks.Kit, p: Vector3, size: float, col: Color) -> void:
	var c := Vector2(p.x, p.z)
	k.turned(c, [[0.24 * size, p.y], [0.17 * size, p.y + 0.45 * size, col], [0.2 * size, p.y + 0.74 * size, col], [0.06 * size, p.y + 0.84 * size, col], [0.085 * size, p.y + 0.93 * size, col], [0.01, p.y + 1.0 * size, col]], 8)


static func _pillars_station(k: Landmarks.Kit) -> void: _pillar_people(k, "pillars_station")


static func _pillars_marlis(k: Landmarks.Kit) -> void: _pillar_people(k, "pillars_marlis")
static func _pillars_tourist(k: Landmarks.Kit) -> void: _pillar_people(k, "pillars_tourist")
static func _pillars_reader(k: Landmarks.Kit) -> void: _pillar_people(k, "pillars_reader")


## Hofgarten: the belling stag, the fairy tale fountain with three marble children, a pair on a column.
static func _hofgarten_art(k: Landmarks.Kit) -> void:
	_pillar_people(k, "hofgarten_art")
	var o := _home("hofgarten_art")
	var base: float = Landmarks.SITES.hofgarten_art.base
	var p := Vector2(2076.4, 973.0)
	var y := _land(p, 38.4) - base
	var f := Vector2(-0.6, 0.8)
	k.turned(p - o, [[2.6, y - 0.6], [2.3, y + 0.35, Color("8f918c")], [1.5, y + 0.9, Color("9a9c96")], [0.02, y + 0.95, Color("9a9c96")]], 7, Callable(), 0.4)
	horse(k, p - o, f, y + 0.85, 1.05, DARK_BRONZE)
	for e: float in [-1.0, 1.0]:                          # antlers
		var from := _up(p - o + (f * 1.05 + f.orthogonal() * e * 0.1) * 1.05, y + 3.4)
		var out := from + Vector3(-f.x * 0.35 + f.y * e * 0.5, 0.65, -f.y * 0.35 - f.x * e * 0.5)
		var tip := out + Vector3(f.x * 0.15, 0.7, f.y * 0.15)
		k.bar(from, out, 0.09, 0.09, DARK_BRONZE, false)
		k.bar(out, tip, 0.07, 0.07, DARK_BRONZE, false)
		for t: float in [0.3, 0.75]:
			var q := out.lerp(tip, t)
			k.bar(q, q + Vector3(f.x * 0.35, 0.22, f.y * 0.35), 0.05, 0.05, DARK_BRONZE, false)
	p = Vector2(2031.7, 1265.7)
	y = _land(p, 37.0) - base
	k.turned(p - o, [[2.2, y - 0.5], [2.2, y + 0.5, LIGHT], [1.9, y + 0.5, LIGHT], [1.9, y + 0.34, LIGHT], [0.6, y + 0.36, Color("4f9fc4")]], 14)
	k.turned(p - o, [[0.75, y + 0.2], [0.62, y + 0.9, Color("f2ede2")], [0.02, y + 1.0, Color("f2ede2")]], 8)
	for i in 3:
		var a := Vector2.from_angle(i * TAU / 3 + 0.4)
		_figure(k, _up(p - o + a * 0.36, y + 0.9), -a, 0.72, Color("faf6ec"))


## Ehrenhof: jets in the round basin, the youth and the planets on their blocks, a man of business on a column.
static func _ehrenhof_art(k: Landmarks.Kit) -> void:
	_pillar_people(k, "ehrenhof_art")
	var o := _home("ehrenhof_art")
	var base: float = Landmarks.SITES.ehrenhof_art.base
	var foam := Color("eaf6fc")
	var y := 37.4 - base
	for i in 13:
		var p := Vector2(1568.1, 556.4) - o + (Vector2.from_angle(i * TAU / 12) * 5.6 if i < 12 else Vector2.ZERO)
		var h := 2.4 if i < 12 else 6.5
		k.turned(p, [[0.5, y - 0.1], [0.12, y + 0.3, foam], [0.09, y + h * 0.8, foam], [0.25, y + h, foam], [0.02, y + h + 0.2, foam]], 6)
	for s: Array in [[1589.0, 747.0, 2.2, 0.5, 3.2], [1584.6, 833.5, 1.7, 1.2, 0.0], [1555.0, 833.0, 1.7, 1.2, 3.14], [1619.4, 909.6, 2.4, 1.0, 1.5]]:
		var p := Vector2(s[0], s[1])
		var g := _land(p, 36.5) - base
		k.box(p - o, Vector2.RIGHT, 0.75, 0.75, g - 0.3, g + float(s[3]), STONE)
		_figure(k, _up(p - o, g + float(s[3])), Vector2.from_angle(s[4]), s[2], BRONZE if s[1] < 900.0 else Color("c9a24a"), 0.4)


## Kaiser Wilhelm on his horse and Bismarck, on their high blocks of granite.
static func _kaiser(k: Landmarks.Kit) -> void:
	var o := _home("kaiser")
	var base: float = Landmarks.SITES.kaiser.base
	var granite := Color("a79a94")
	var p := Vector2(2212.1, 1763.6)
	var y := _land(p, 37.2) - base
	var f := Vector2(-0.7, 0.714)
	k.box(p - o, f, 3.1, 2.1, y - 0.4, y + 0.6, granite.darkened(0.08))
	k.box(p - o, f, 2.5, 1.45, y + 0.6, y + 4.6, granite)
	k.box(p - o, f, 2.7, 1.65, y + 4.6, y + 4.95, granite.lightened(0.08))
	horse(k, p - o, f, y + 4.95, 1.45, BRONZE)
	var seat := _up(p - o - f * 0.15, y + 6.3)
	k.bar(seat + Vector3.UP * 0.7, seat + Vector3.UP * 1.95, 0.6, 0.42, BRONZE, true, 0.8, 0.46)
	k.turned(p - o - f * 0.15, [[0.1, y + 8.2], [0.2, y + 8.45, BRONZE], [0.2, y + 8.7, BRONZE], [0.04, y + 8.85, BRONZE], [0.02, y + 9.1, BRONZE]], 6)
	for e: float in [-1.0, 1.0]:
		var side := Vector3(-f.y, 0, f.x) * e
		k.bar(seat + side * 0.3 + Vector3.UP * 0.75, seat + side * 0.62 + Vector3(f.x * 0.45, 0.2, f.y * 0.45), 0.3, 0.3, BRONZE, false)
		k.bar(seat + side * 0.62 + Vector3(f.x * 0.45, 0.2, f.y * 0.45), seat + side * 0.66 + Vector3(f.x * 0.25, -0.6, f.y * 0.25), 0.22, 0.24, BRONZE, false)
		k.bar(seat + side * 0.42 + Vector3.UP * 1.8, seat + side * 0.4 + Vector3(f.x * 0.6, 1.15, f.y * 0.6), 0.2, 0.2, BRONZE, false)
	p = Vector2(2192.6, 1744.8)
	y = _land(p, 37.2) - base
	k.box(p - o, f, 1.5, 1.5, y - 0.4, y + 0.5, granite.darkened(0.08))
	k.box(p - o, f, 0.85, 0.85, y + 0.5, y + 3.2, granite)
	_figure(k, _up(p - o, y + 3.2), f, 1.65, BRONZE)


## The fountain of industry on the Fürstenplatz: water in the long basin and the bronze smith, miner and founder.
static func _industrie(k: Landmarks.Kit) -> void:
	var o := _home("industrie")
	var base: float = Landmarks.SITES.industrie.base
	var y := 38.6 - base
	k.quad(Vector3(9.4, y, -3.3), Vector3(-10.4, y, -3.5), Vector3(-10.6, y, 6.3), Vector3(9.3, y, 6.6), Color("4f9fc4"), false)
	for p: Array in [[-0.6, 5.6, 2.9, 0.0], [-11.8, -3.4, 2.6, 0.5], [10.7, -3.2, 2.6, -0.5]]:
		var q := Vector2(p[0], p[1])
		var top := 41.1 - base if p[1] > 0.0 else 40.0 - base
		k.box(q, Vector2.RIGHT, 0.9, 0.9, 37.2 - base, top, STONE)
		_figure(k, _up(q, top), Vector2(0, -1), p[2], DARK_BRONZE, 0.3 + float(p[3]))
	for i in 5: k.turned(Vector2(-8.0 + i * 3.8, 1.2), [[0.4, y - 0.05], [0.1, y + 0.3, Color("eaf6fc")], [0.08, y + 1.7, Color("eaf6fc")], [0.2, y + 2.1, Color("eaf6fc")], [0.02, y + 2.3, Color("eaf6fc")]], 6)


# ---------------------------------------------------------------- only while the Christmas lights are up

static func _hut(k: Landmarks.Kit, p: Vector2, y: float, n: Vector2, tint: Color) -> void:
	var d := Vector2(-n.y, n.x)
	var wood := Color("8a5a36")
	k.box(p, d, 1.7, 1.15, y - 0.2, y + 2.3, wood)
	k.gable(p, d, 1.7, 1.15, y + 2.2, y + 2.3, y + 3.3, {wall = wood.lightened(0.1)}, Color("6b4a3a"), 0.0, 0.0, 0.35)
	k.sign_(_up(p + n * 1.15, y + 1.0), n, 2.7, 1.15, Furniture.BULB, false, 0.06, false)
	k.box(p + n * 1.3, d, 1.5, 0.22, y + 0.86, y + 0.98, wood.lightened(0.25), false)
	for i in 5: k.box(p + n * 1.32 + d * (i * 0.55 - 1.1), d, 0.16, 0.12, y + 0.98, y + 1.22, [tint, Color("e8c33a"), Color("c8322e"), Color("f4efe2")][i % 4], false)
	var a := p + n * 1.55
	for i in 9: k.box(a + d * (i * 0.42 - 1.68), d, 0.05, 0.05, y + 2.2 - 0.08 * (i % 2), y + 2.31 - 0.08 * (i % 2), Furniture.BULB, false)


## The Christmas market around the rider on the Marktplatz, with a tall tree.
static func _xmas_market(k: Landmarks.Kit) -> void:
	var o := _home("xmas_market")
	var base: float = Landmarks.SITES.xmas_market.base
	var tints := [Color("2f6b45"), Color("c8322e"), Color("2f5f9e")]
	var mid := Vector2(1524.5, 1572.0)
	for i in 6:
		for row: Array in [[Vector2(1507.0, 1556.5 + i * 6.0), Vector2(1, 0)], [Vector2(1540.5 + i * 0.5, 1553.5 + i * 6.6), Vector2(1, 0)]]:
			var p: Vector2 = row[0]
			_hut(k, p - o, _land(p, 34.4) - base, row[1], tints[i % 3])
	for i in 4:
		for row: Array in [[Vector2(1512.5 + i * 6.0, 1552.0), Vector2(0, 1)], [Vector2(1514.0 + i * 6.0, 1588.0), Vector2(0, 1)]]:
			var p: Vector2 = row[0]
			_hut(k, p - o, _land(p, 34.4) - base, row[1], tints[(i + 1) % 3])
	for i in 9:                                         # standing tables
		var p := mid + Vector2.from_angle(i * 2.4) * (8.0 + i % 3 * 2.6)
		if p.distance_to(Vector2(1530.4, 1573.0)) < 7.5: continue
		var y := _land(p, 34.4) - base
		k.turned(p - o, [[0.3, y], [0.05, y + 0.06, IRON], [0.05, y + 1.05, IRON], [0.42, y + 1.06, Color("d8d2c4")], [0.42, y + 1.12, Color("f4efe2")], [0.02, y + 1.13, Color("f4efe2")]], 6)
	var t := Vector2(1516.0, 1566.0)
	var h := _land(t, 34.4) - base
	k.turned(t - o, [[0.3, h - 0.2], [0.25, h + 1.6, Color("6b4a3a")]], 6)
	for i in 6: k.turned(t - o, [[0.4, h + 1.5 + i * 1.7], [2.9 - i * 0.44, h + 1.3 + i * 1.7, Color("2a6a48")], [0.25, h + 3.7 + i * 1.7, Color("337a54")]], 9)
	for i in 60:
		var a := i * 2.399
		var up := i / 60.0
		var r := lerpf(2.75, 0.3, up) * 0.96
		var q := Vector3(t.x - o.x + cos(a) * r, h + 1.6 + up * 10.2, t.y - o.y + sin(a) * r)
		k.bar(q - Vector3.UP * 0.07, q + Vector3.UP * 0.07, 0.14, 0.14, Furniture.BULB if i % 3 else Color("e0402f"), false)
	k.bar(_up(t - o, h + 12.0), _up(t - o, h + 13.0), 0.5, 0.5, Furniture.BULB, false)


## The Königsallee at Christmas: two crossed arches of light with a star above the bridge of the Benrather Strasse, and the ice rink on
## the lawn of the Corneliusplatz.
static func _xmas_koe(k: Landmarks.Kit) -> void:
	var o := _home("xmas_koe")
	var base: float = Landmarks.SITES.xmas_koe.base
	var mid := Vector2(2006.3, 1886.9) - o
	var y := 36.3 - base
	for e: float in [-1.0, 1.0]:
		var last := []
		for i in 25:
			var t := i / 24.0 * 2.0 - 1.0
			var p := mid + Vector2(t * 15.5, t * e * 11.2)
			var up := y + 10.4 * sqrt(maxf(0.0, 1.0 - t * t * 0.985))
			var now := [_up(p + Vector2(0.35, 0) , up), _up(p - Vector2(0.35, 0), up), _up(p, up - 0.6)]
			if not last.is_empty():
				for j in 3: k.bar(last[j], now[j], 0.06, 0.06, Color("d9d4c4"), false)
				for j in 3: k.bar((last[j] as Vector3).lerp(now[(j + 1) % 3], 0.2), (last[j] as Vector3).lerp(now[(j + 1) % 3], 0.8), 0.13, 0.13, Furniture.BULB, false)
			last = now
	for i in 12:
		var a := i * TAU / 12
		var long := 1.9 if i % 2 == 0 else 1.0
		k.bar(_up(mid, y + 11.6), _up(mid, y + 11.6) + Vector3(cos(a) * long * 0.7, sin(a) * long, cos(a) * long * 0.7), 0.3, 0.3, Furniture.BULB, false, 0.05, 0.05)
	# the rink
	var c := Vector2(2013.5, 1534.5) - o
	var g := _land(c + o, 36.9) - base
	var ring := PackedVector2Array()
	for i in 28:
		var a := i * TAU / 28
		ring.append(c + Vector2(cos(a) * 9.5, sin(a) * 9.5 + (5.0 if sin(a) > 0.0 else -5.0)))
	k.prism(ring, g - 0.8, g + 0.16, {wall = Color("d8dde4")}, Color("dff1fb"))
	for i in ring.size():
		var a := ring[i]
		var b := ring[(i + 1) % ring.size()]
		if i == 21: continue                          # the way in
		k.bar(_up(a, g + 0.65), _up(b, g + 0.65), 0.12, 1.0, Color("f4f6fa") if i % 4 else Color("c8322e"))
		k.bar(_up(a, g + 0.2), _up(a, g + 4.2), 0.1, 0.1, IRON, false)
		if i % 2 == 0:
			for j in 6: k.bar(_up(a.lerp(b, j / 6.0), g + 4.0), _up(a.lerp(b, j / 6.0), g + 4.16), 0.16, 0.16, Furniture.BULB, false)
	for i in 7:                                       # people on the ice
		var a := i * 0.93
		var p := c + Vector2(cos(a) * (3.0 + i % 3 * 1.9), sin(a) * (4.5 + i % 3 * 2.3))
		_figure(k, _up(p, g + 0.17), Vector2.from_angle(a + 1.5), 0.95, [Color("2f5f9e"), Color("c8322e"), Color("2f6b45"), Color("e2a22c")][i % 4], 0.35 if i % 2 else -0.35)


## The big wheel on the Burgplatz: the legs; Wheel turns the rest.
static func _wheel(k: Landmarks.Kit) -> void:
	var white := Color("eef0f4")
	for e: float in [-1.0, 1.0]:
		for f: float in [-1.0, 1.0]: k.bar(Vector3(f * 9.5, -0.8, e * 5.2), Vector3(0, 24.0, e * 1.9), 0.8, 0.8, white)
		k.bar(Vector3(-5.6, 9.6, e * 3.8), Vector3(5.6, 9.6, e * 3.8), 0.4, 0.4, white)
	k.bar(Vector3(0, 24.0, -2.4), Vector3(0, 24.0, 2.4), 1.3, 1.3, Color("c8ccd4"))
	k.box(Vector2.ZERO, Vector2.RIGHT, 11.0, 4.6, -1.0, 0.5, Color("8f949e"))
	k.box(Vector2(0, 0), Vector2.RIGHT, 5.0, 3.0, 0.5, 1.1, Color("c9ccd2"))
	k.box(Vector2(-7.6, 3.2), Vector2.RIGHT, 1.4, 1.1, 0.5, 3.0, Color("c8322e"))
	k.sign_(Vector3(-7.6, 1.5, 4.3), Vector2(0, 1), 1.8, 0.9, Furniture.BULB, false, 0.05, false)


## What turns: hub in the middle of the mesh.
static func wheel_rim() -> ArrayMesh:
	var k := Landmarks.Kit.new()
	var white := Color("eef0f4")
	for e: float in [-1.0, 1.0]:
		for i in 28:
			var a := i * TAU / 28
			var b := (i + 1) * TAU / 28
			var p := Vector3(cos(a), sin(a), 0)
			var q := Vector3(cos(b), sin(b), 0)
			for r: float in [21.0, 18.6]: k.bar(p * r + Vector3(0, 0, e * 1.3), q * r + Vector3(0, 0, e * 1.3), 0.26, 0.26, white, false)
			k.bar(p * 21.0 + Vector3(0, 0, e * 1.3), q * 18.6 + Vector3(0, 0, e * 1.3), 0.12, 0.12, white, false)
			for t: float in [0.0, 0.5]: k.bar(p.lerp(q, t) * 21.25 + Vector3(0, 0, e * 1.45), p.lerp(q, t + 0.2) * 21.25 + Vector3(0, 0, e * 1.45), 0.3, 0.2, Furniture.BULB, false)
			if i % 2 == 0:
				k.bar(Vector3(0, 0, e * 1.3), p * 18.6 + Vector3(0, 0, e * 1.3), 0.16, 0.16, white, false)
				for j in 5: k.bar(p * (4.0 + j * 3.2) + Vector3(0, 0, e * 1.45), p * (4.5 + j * 3.2) + Vector3(0, 0, e * 1.45), 0.26, 0.2, Furniture.BULB, false)
	for i in 28:                                        # round cabins, which look the same from every side
		var a := (i + 0.5) * TAU / 28
		var c := Vector3(cos(a) * 22.3, sin(a) * 22.3, 0)
		k.turned(Vector2(c.x, c.z), [[0.1, c.y - 1.0], [0.75, c.y - 0.75, white], [1.0, c.y - 0.25, white], [1.0, c.y + 0.35, Color("4f7ea6") if i % 3 else Furniture.BULB], [0.7, c.y + 0.8, white], [0.1, c.y + 1.0, white]], 8)
	return k.mesh()
