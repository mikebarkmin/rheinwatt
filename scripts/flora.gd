class_name Flora extends RefCounted
## The kinds of trees: their models, what the seasons do to them (shaders/tree.gdshader) and which kind grows where.
## A model is one mesh: wood and leaves. UV.x tells which part a corner belongs to (see Part), UV.y a number of its own from 0 to 1.

enum {LIME, PLANE, CHESTNUT, BEECH, BIRCH, POPLAR, WILLOW, SPRUCE, PINE, BALL, FRUIT, POLLARD}
enum Part {LEAF, WOOD, TWIG, BLOSSOM, FORK, SPRAY}      # forks and twigs show only without leaves
const COUNT := 12
const NEAR := 135.0                # up to here the full models, measured from the middle of a chunk

## high and broad: height and radius of the model in metres. crown: [height, radius] from below; clusters and their size; core: how much of
## the crown is closed; stem: where the first branch leaves, thick: radius at the foot. leaf, bark: colours; fall: two colours in autumn;
## late: how many trees are still green then; rough: how much the leaves break up the edge of the shade.
const KINDS := [
	{high = 10.0, broad = 3.6, crown = [[2.5, 0.8], [3.3, 2.3], [5.0, 2.9], [7.3, 2.5], [9.0, 1.4], [9.8, 0.4]], clusters = 13, size = 1.15, core = 0.86, stem = 2.3, thick = 0.27,
		leaf = "5cb548", bark = "7a6257", bark2 = "6a544c", fall = ["e9b62c", "d9962a"], late = 0.22, rough = 1.5},
	{high = 13.0, broad = 5.3, crown = [[4.0, 1.4], [5.2, 3.4], [7.4, 4.3], [10.0, 3.8], [12.0, 2.2], [12.8, 0.6]], clusters = 14, size = 1.55, core = 0.66, stem = 3.2, thick = 0.40,
		leaf = "76b54c", bark = "a9a488", bark2 = "d9d3b4", fall = ["c99a3a", "a9702e"], late = 0.35, rough = 1.7},
	{high = 11.0, broad = 4.7, crown = [[2.3, 1.6], [3.0, 3.4], [4.8, 3.9], [7.6, 3.3], [9.8, 1.9], [10.8, 0.5]], clusters = 15, size = 1.35, core = 0.92, stem = 2.2, thick = 0.38,
		leaf = "3d9b48", bark = "6d5a52", bark2 = "5c4a45", fall = ["c8762a", "9c5426"], late = 0.12, rough = 1.9},
	{high = 15.0, broad = 4.2, crown = [[5.0, 1.0], [6.4, 2.7], [9.3, 3.4], [12.2, 2.8], [14.0, 1.6], [14.8, 0.4]], clusters = 13, size = 1.4, core = 0.84, stem = 4.6, thick = 0.34,
		leaf = "419f4b", bark = "8b8780", bark2 = "767169", fall = ["cf7a26", "b1541f"], late = 0.2, rough = 1.5},
	{high = 11.0, broad = 2.5, crown = [[3.0, 0.6], [4.4, 1.5], [6.6, 1.9], [8.8, 1.3], [10.3, 0.6], [10.9, 0.15]], clusters = 13, size = 0.82, core = 0.45, stem = 2.4, thick = 0.15,
		leaf = "8ac957", bark = "eeece4", bark2 = "3e3b40", fall = ["f2c838", "e3b02e"], late = 0.1, rough = 1.9},
	{high = 16.0, broad = 2.0, crown = [[1.6, 0.6], [4.0, 1.2], [8.0, 1.35], [12.0, 1.05], [14.8, 0.55], [15.8, 0.15]], clusters = 14, size = 0.9, core = 0.95, stem = 1.4, thick = 0.26,
		leaf = "4fa350", bark = "7f776c", bark2 = "69625a", fall = ["e6bf34", "cf9d2c"], late = 0.25, rough = 1.6},
	{high = 9.0, broad = 4.1, crown = [[3.6, 1.2], [4.6, 2.6], [6.2, 3.0], [7.6, 2.4], [8.6, 1.2], [8.9, 0.3]], clusters = 11, size = 1.25, core = 0.8, stem = 2.2, thick = 0.42,
		leaf = "a3c767", bark = "7d705f", bark2 = "675b4d", fall = ["dcc650", "c4ab48"], late = 0.45, rough = 1.7},
	{high = 8.4, broad = 2.2, crown = [], clusters = 0, size = 0.0, core = 0.0, stem = 1.2, thick = 0.22,
		leaf = "1f8a66", bark = "71564b", bark2 = "604840", fall = ["1f8a66", "1f8a66"], late = 1.0, rough = 0.7},
	{high = 12.0, broad = 3.1, crown = [[7.6, 1.0], [8.4, 2.3], [9.8, 2.4], [11.2, 1.5], [11.9, 0.4]], clusters = 9, size = 1.1, core = 0.0, stem = 6.6, thick = 0.24,
		leaf = "3c8a63", bark = "b9764f", bark2 = "8d5a45", fall = ["3c8a63", "3c8a63"], late = 1.0, rough = 1.6},
	{high = 5.0, broad = 1.6, crown = [[2.0, 0.5], [2.5, 1.2], [3.5, 1.55], [4.4, 1.2], [4.95, 0.3]], clusters = 0, size = 0.7, core = 1.0, stem = 1.9, thick = 0.10,
		leaf = "55ae45", bark = "82695c", bark2 = "705a50", fall = ["ecc02e", "d8812a"], late = 0.2, rough = 1.8},
	{high = 5.0, broad = 2.6, crown = [[1.6, 0.9], [2.2, 1.7], [3.2, 2.1], [4.2, 1.5], [4.9, 0.4]], clusters = 10, size = 0.85, core = 0.7, stem = 1.1, thick = 0.16,
		leaf = "63b74d", bark = "6d5650", bark2 = "5b4743", fall = ["d9602a", "b43a28"], late = 0.12, rough = 1.8},
	{high = 5.6, broad = 2.1, crown = [[2.5, 0.8], [3.1, 1.5], [4.2, 1.8], [5.0, 1.2], [5.5, 0.3]], clusters = 8, size = 0.8, core = 0.8, stem = 2.3, thick = 0.36,
		leaf = "8cbf5a", bark = "7a6a58", bark2 = "665848", fall = ["d9c04a", "bf9f3e"], late = 0.35, rough = 1.7},
]

const KOE := Rect2(1860, 1330, 300, 940)      # Königsallee: its chestnuts, city metres
const RHINE := 430.0               # metres from the middle of the river: its meadows
static var _rhine := PackedVector2Array()


# --- which kind

## Call before the workers start.
static func prepare() -> void:
	if not _rhine.is_empty() or not FileAccess.file_exists("res://city/map/rhine.json"):
		return
	var line: Array = JSON.parse_string(FileAccess.get_file_as_string("res://city/map/rhine.json"))
	for p: Array in line:
		_rhine.append(Vector2(p[0], p[1]))


## Whether a place lies in the meadows by the Rhine.
static func by_the_rhine(p: Vector2, far := RHINE) -> bool:
	for i in range(1, _rhine.size()):
		if Geometry2D.get_closest_point_to_segment(p, _rhine[i - 1], _rhine[i]).distance_squared_to(p) < far * far:
			return true
	return false


## The kind for a tree of the city's list: sort as in tools/build_trees.py. Neighbours are mostly alike, as along a street.
static func of_city(sort: int, tall: float, wide: float, p: Vector2, wet: bool) -> int:
	var cell := absi(hash(Vector2i((p / 170.0).floor())))
	var own := absi(hash(Vector2i(p * 4.0))) % 100
	var luck := cell % 100 if own < 82 else own
	match sort:
		1: return PLANE
		2: return PINE if luck < 40 and tall > 7.0 else SPRUCE
		3:
			if wet: return POPLAR if tall > 17.0 and wide < tall * 0.45 else POLLARD if tall < 6.5 else WILLOW
			return BIRCH if own < 60 else BEECH if tall > 11.0 else LIME
		4: return POPLAR
		5: return FRUIT if tall < 7.0 else LIME
		6: return CHESTNUT if luck < 45 or KOE.has_point(p) else BEECH
		7: return FRUIT
		9: return BALL                # clipped, set by hand
	if tall < 6.5 and wide < 4.6:
		return BALL if luck < 65 else FRUIT if own < 50 else LIME
	if wet and own < 45:
		return WILLOW if tall < 15.0 else POPLAR
	return LIME if luck < 62 else BEECH if tall > 12.0 else CHESTNUT if luck > 92 else LIME


## A tree in a garden or a yard.
static func of_garden(luck: float) -> int:
	return FRUIT if luck < 0.34 else LIME if luck < 0.52 else BIRCH if luck < 0.66 else SPRUCE if luck < 0.78 else BALL if luck < 0.88 else CHESTNUT if luck < 0.94 else PINE


## A tree in a wood.
static func of_wood(luck: float) -> int:
	return BEECH if luck < 0.62 else LIME if luck < 0.76 else BIRCH if luck < 0.88 else SPRUCE if luck < 0.95 else PINE


## The colour that turns the leaves of a kind into the colour c.
static func tint(kind: int, c: Color) -> Color:
	var leaf := Color(str(KINDS[kind].leaf)).srgb_to_linear()
	var to := c.srgb_to_linear()
	return Color(to.r / leaf.r, to.g / leaf.g, to.b / leaf.b)


## Appends a tree to the buffer of its kind: height and width of the crown in metres.
static func put(bufs: Array, kind: int, p: Vector3, tall: float, wide: float, rng: RandomNumberGenerator, tone := Color.WHITE) -> void:
	var facts: Dictionary = KINDS[kind]
	var y: float = tall / facts.high
	var x := clampf(wide / 2.0 / float(facts.broad), y * 0.5, y * 1.6)      # still the same kind of tree
	var turn := rng.randf() * TAU
	var c := cos(turn) * x
	var n := sin(turn) * x
	var light := rng.randf_range(0.90, 1.09)
	bufs[kind].append_array([c, 0.0, n, p.x, 0.0, y, 0.0, p.y, -n, 0.0, c, p.z, tone.r * light, tone.g * light, tone.b * light, rng.randf()])


# --- looks

static func material(kind: int) -> ShaderMaterial:
	var facts: Dictionary = KINDS[kind]
	var m := ShaderMaterial.new()
	m.shader = preload("res://shaders/tree.gdshader")
	var ink := ShaderMaterial.new()
	ink.shader = preload("res://shaders/tree_ink.gdshader")
	for x: String in ["leaf", "bark", "bark2"]:
		m.set_shader_parameter(x, Color(str(facts[x])))
	m.set_shader_parameter("fall_a", Color(str(facts.fall[0])))
	m.set_shader_parameter("fall_b", Color(str(facts.fall[1])))
	m.set_shader_parameter("late", facts.late)
	m.set_shader_parameter("rough", facts.rough)
	m.set_shader_parameter("skin", 1 if kind == PLANE else 2 if kind == BIRCH else 3 if kind == PINE else 0)
	m.set_shader_parameter("petals", 1.0 if kind == FRUIT else 0.0)
	for x: ShaderMaterial in [m, ink]:
		x.set_shader_parameter("evergreen", kind in [SPRUCE, PINE])
		x.set_shader_parameter("early", 0.78 if kind in [PLANE, BEECH] else 0.92 if kind in [LIME, CHESTNUT] else 1.0)
	m.next_pass = ink
	return m


## coarse: with few triangles, for trees far away. The clusters stand in the same places, so that nobody sees the change.
static func mesh(kind: int, coarse := false) -> ArrayMesh:
	var k := Kit.new()
	k.rng.seed = 77 + kind * 13
	var facts: Dictionary = KINDS[kind]
	if kind == SPRUCE:
		_spruce(k, facts, coarse)
		return k.done()
	var crown: Array = facts.crown
	var stem: float = facts.stem
	var thick: float = facts.thick
	var top: float = crown[-1][0]
	var low: float = crown[0][0]
	var mid := Vector3(0, lerpf(low, top, 0.45), 0)
	var at := func(y: float) -> float:     # radius of the crown at a height
		for i in range(1, crown.size()):
			if y <= crown[i][0]:
				return lerpf(crown[i - 1][1], crown[i][1], clampf(inverse_lerp(crown[i - 1][0], crown[i][0], y), 0.0, 1.0))
		return crown[-1][1]
	# the stem runs on into the crown and gets thinner
	var bend := Vector3(k.rng.randf_range(-0.25, 0.25), 0, k.rng.randf_range(-0.25, 0.25)) * (thick / 0.3)
	var line := func(y: float) -> Vector3: return bend * sin(y / top * PI * 1.3) + Vector3.UP * y
	var girth := func(y: float) -> float: return thick * lerpf(1.0, 0.24, clampf(y / (top * 0.86), 0.0, 1.0)) * (1.25 if kind == POLLARD and y > stem - 0.6 and y < stem + 0.3 else 1.0)
	var end: float = stem + 0.25 if kind == POLLARD else top * 0.86
	var rings := [[-0.8, thick * 1.5], [0.0, thick * 1.35], [0.5, girth.call(0.5)], [stem, girth.call(stem)], [end, girth.call(end) * 0.7], [end + 0.5, 0.01]] if not coarse else [[-0.5, thick * 1.3], [stem, girth.call(stem)], [end + 0.4, 0.01]]
	k.tube(rings.map(func(r: Array) -> Vector3: return line.call(r[0])), rings.map(func(r: Array) -> float: return r[1]), 5 if coarse else 8, Part.WOOD)
	var spots := []                        # [middle of a cluster, its size]
	var n: int = facts.clusters
	for i in n:
		var t := (i + 0.5) / n
		var y := lerpf(low, top, lerpf(0.10, 0.90, t)) + k.rng.randf_range(-0.2, 0.2)
		var size: float = facts.size * k.rng.randf_range(0.86, 1.14) * (0.82 if t > 0.8 else 1.0)
		var out: float = maxf(at.call(y) - size * 0.35, 0.15) * k.rng.randf_range(0.9, 1.05)
		var a := i * 2.39996 + k.rng.randf_range(-0.25, 0.25)
		spots.append([Vector3(cos(a) * out, y, sin(a) * out), size])
	if n == 0:                             # a clipped ball: only its branches need places
		for i in 7:
			var a := i * 2.39996
			spots.append([Vector3(cos(a) * 0.9, 2.7 + i * 0.25, sin(a) * 0.9), 0.55])
	for i in spots.size():                 # a branch to every cluster, forks and twigs in it: what one sees in winter
		var c: Vector3 = spots[i][0]
		var size: float = spots[i][1]
		var from := clampf(c.y - Vector2(c.x, c.z).length() * (0.9 if kind != POPLAR else 2.4), stem * 0.95, end) if kind != POLLARD else stem
		var foot: Vector3 = line.call(from)
		var r: float = girth.call(from) * 0.5
		var knee := foot.lerp(c, 0.5) + Vector3(0, (-0.12 if kind != WILLOW else 0.35) * foot.distance_to(c), 0) * 0.6
		if coarse:
			k.tube([foot, c], [r, r * 0.35], 3, Part.WOOD)
		else:
			k.tube([foot, knee, c], [r, r * 0.7, r * 0.42], 5, Part.WOOD)
		var away := (c - mid).normalized()
		for f in 2 if coarse else 3:
			var dir := (away + Vector3(k.rng.randf_range(-1, 1), k.rng.randf_range(-0.35, 0.9), k.rng.randf_range(-1, 1)) * 0.85).normalized()
			if kind == WILLOW: dir = (dir * Vector3(1, 0.2, 1)).normalized()
			var tip := c + dir * size * k.rng.randf_range(0.75, 1.0)
			if not coarse:
				k.tube([c.lerp(foot, 0.12 * f), tip], [r * 0.34, r * 0.12], 3, Part.FORK)
			for w in 3 if coarse else 7:
				var side := (dir + Vector3(k.rng.randf_range(-1, 1), k.rng.randf_range(-0.4, 0.8), k.rng.randf_range(-1, 1)) * 0.9).normalized()
				var long := size * k.rng.randf_range(0.5, 1.0)
				if kind in [WILLOW, BIRCH]:       # hanging
					side = (side * 0.35 + Vector3.DOWN).normalized()
					long *= 2.6 if kind == WILLOW else 1.2
				elif kind == POLLARD:
					side = (side * 0.4 + Vector3.UP).normalized()
				k.twig(c.lerp(tip, 0.45 + 0.55 * k.rng.randf()), side * long, 0.06 if coarse else 0.028)
	var S := 5 if coarse else 8
	var R := 3 if coarse else 5
	if facts.core > 0.0:                   # the middle of the crown, closed as far as the kind is
		var shape := []
		for x: Array in crown: shape.append([x[0], x[1] * facts.core])
		k.turned(shape, 6 if coarse else 12, mid, 0.10 if n > 0 else 0.05)
	for i in n:
		var c: Vector3 = spots[i][0]
		var size: float = spots[i][1]
		var r := Vector3(size, size * 0.8, size)
		if kind == POPLAR: r = Vector3(size * 0.75, size * 1.7, size * 0.75)
		if kind == PINE: r = Vector3(size * 1.25, size * 0.55, size * 1.25)
		if kind == BIRCH: r = Vector3(size * 0.95, size * 1.15, size * 0.95)
		k.blob(c, r, S, R, mid, 0.14)
		if kind == WILLOW or kind == BIRCH and i % 2 == 0:      # curtains of long twigs
			for w in 3 if kind == WILLOW else 1:
				var a := atan2(c.z, c.x) + (w - 1) * 0.42
				var out := Vector2(c.x, c.z).length() + size * 0.55
				var deep := (c.y - 1.5) * k.rng.randf_range(0.42, 0.55) if kind == WILLOW else size * 1.1
				k.blob(Vector3(cos(a) * out, c.y - deep * 0.85, sin(a) * out), Vector3(size * 0.42, deep, size * 0.42), 4 if coarse else 6, R, mid, 0.10)
	if not coarse:                         # single leaves that stand out over the edge of the crown
		var from: Array = spots if n > 0 else range(9).map(func(i: int) -> Array: return [mid + Vector3(cos(i * 2.4) * 0.85, (i - 4) * 0.2, sin(i * 2.4) * 0.85), 0.62])
		for x: Array in from:
			for i in 7:
				var dir := ((x[0] - mid as Vector3).normalized() + Vector3(k.rng.randf_range(-1, 1), k.rng.randf_range(-0.7, 1), k.rng.randf_range(-1, 1))).normalized()
				k.spray((x[0] as Vector3) + dir * float(x[1]) * Vector3(1, 0.8, 1) * 0.93, dir, float(x[1]) * 0.30)
	if kind == CHESTNUT:                   # its candles, only in spring
		for i in n * (1 if coarse else 3):
			var c: Vector3 = spots[i % n][0]
			var size: float = spots[i % n][1]
			var dir := ((c - mid).normalized() + Vector3(k.rng.randf_range(-0.6, 0.6), 0.55, k.rng.randf_range(-0.6, 0.6))).normalized()
			k.candle(c + dir * Vector3(size, size * 0.8, size) * 0.95, 0.42)
	return k.done()


static func _spruce(k: Kit, facts: Dictionary, coarse: bool) -> void:
	k.tube([Vector3(0, -0.6, 0), Vector3(0, 1.4, 0), Vector3(0, 7.2, 0)], [0.28, 0.2, 0.04], 5 if coarse else 7, Part.WOOD)
	var S := 9 if coarse else 18
	var mid := Vector3(0, 3.6, 0)
	for i in 6:
		var y := 1.15 + i * 1.05
		var r := 2.15 - i * 0.33
		var rows := []
		for s: Array in [[1.0, -0.30], [0.55, 0.45], [0.02, 1.75]] if coarse else [[0.5, 0.0], [1.0, -0.32], [0.60, 0.42], [0.28, 1.05], [0.02, 1.75]]:
			var ring := PackedVector3Array()
			for a in S:
				var turn := a * TAU / S + i * 0.5
				var tip: float = 1.0 + (0.15 if a % 2 else -0.15) * (1.0 if s[0] > 0.9 else 0.3)
				ring.append(Vector3(cos(turn) * r * s[0] * tip, y + s[1] * (1.0 - i * 0.05) - (0.12 if a % 2 and s[0] > 0.9 else 0.0), sin(turn) * r * s[0] * tip))
			rows.append(ring)
		k.sheet(rows, mid, 0.35)


## Collects the triangles of one model.
class Kit:
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var uv := PackedVector2Array()
	var idx := PackedInt32Array()
	var rng := RandomNumberGenerator.new()

	func done() -> ArrayMesh:
		var a := []
		a.resize(Mesh.ARRAY_MAX)
		a[Mesh.ARRAY_VERTEX] = v
		a[Mesh.ARRAY_NORMAL] = n
		a[Mesh.ARRAY_TEX_UV] = uv
		a[Mesh.ARRAY_INDEX] = idx
		var m := ArrayMesh.new()
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
		return m

	## Wood from point to point.
	func tube(line: Array, radii: Array, sides: int, part: int) -> void:
		var o := v.size()
		var own := rng.randf()
		for i in line.size():
			var t := ((line[mini(i + 1, line.size() - 1)] as Vector3) - (line[maxi(i - 1, 0)] as Vector3)).normalized()
			var x := t.cross(Vector3.FORWARD if absf(t.z) < 0.8 else Vector3.RIGHT).normalized()
			var y := t.cross(x)
			for s in sides:
				var out := x * cos(s * TAU / sides) + y * sin(s * TAU / sides)
				v.append((line[i] as Vector3) + out * float(radii[i]))
				n.append(out)
				uv.append(Vector2(part, own))
		for i in line.size() - 1:
			for s in sides:
				var a := o + i * sides + s
				var b := o + i * sides + (s + 1) % sides
				idx.append_array([a, a + sides, b, b, a + sides, b + sides])

	## A thin twig, one triangle seen from both sides.
	func twig(from: Vector3, to: Vector3, wide: float) -> void:
		var o := v.size()
		var side := to.cross(Vector3(0.3, 1.0, 0.2)).normalized() * wide
		var up := side.cross(to).normalized()
		if up.y < 0.0: up = -up
		var own := rng.randf()
		for p: Vector3 in [from - side, from + side, from + to]:
			v.append(p)
			n.append(up)
			uv.append(Vector2(Part.TWIG, own))
		idx.append_array([o, o + 1, o + 2])

	## A cluster of leaves. It is lit like a part of the whole crown round mid, so that the tree does not look like a heap of balls.
	func blob(c: Vector3, r: Vector3, S: int, R: int, mid: Vector3, jag: float) -> void:
		var rows := []
		var shift := rng.randf() * TAU
		for j in R + 1:
			var phi := -PI / 2 + PI * j / R
			var ring := PackedVector3Array()
			for i in S:
				var a := (i + 0.5 * (j % 2)) * TAU / S + shift
				var rim := 1.0 + rng.randf_range(-jag, jag) * (1.0 if j > 0 and j < R else 0.0)
				ring.append(c + Vector3(cos(phi) * cos(a), sin(phi), cos(phi) * sin(a)) * r * rim)
			rows.append(ring)
		sheet(rows, mid, 0.9, c)

	## A closed body round the axis from [height, radius].
	func turned(shape: Array, S: int, mid: Vector3, jag: float) -> void:
		var rows := []
		for x: Array in [[shape[0][0] - 0.05, 0.01]] + shape + [[shape[-1][0] + 0.12, 0.01]]:
			var ring := PackedVector3Array()
			for i in S:
				var a := i * TAU / S
				var r := float(x[1]) * (1.0 + rng.randf_range(-jag, jag))
				ring.append(Vector3(cos(a) * r, float(x[0]) + rng.randf_range(-jag, jag), sin(a) * r))
			rows.append(ring)
		sheet(rows, mid, 0.5)

	## Leaves over closed rings from below to above. whole: how much the light follows the crown and not the surface.
	func sheet(rows: Array, mid: Vector3, whole: float, c := Vector3.INF) -> void:
		var o := v.size()
		var S: int = rows[0].size()
		var own := rng.randf()
		for j in rows.size():
			var under: PackedVector3Array = rows[maxi(j - 1, 0)]
			var over: PackedVector3Array = rows[mini(j + 1, rows.size() - 1)]
			for i in S:
				var p: Vector3 = rows[j][i]
				var out: Vector3
				if c.is_finite():
					out = (p - c).normalized()
				else:
					var around: Vector3 = rows[j][(i + 1) % S] - rows[j][(i + S - 1) % S]
					out = (over[i] - under[i]).cross(around)
					out = Vector3.UP if out.length() < 0.0001 else out.normalized()
				v.append(p)
				n.append((out + (p - mid).normalized() * whole).normalized())
				uv.append(Vector2(Part.LEAF, own))
		for j in rows.size() - 1:
			for i in S:
				var a := o + j * S + i
				var b := o + j * S + (i + 1) % S
				if not v[a].is_equal_approx(v[b]): idx.append_array([a, b, a + S])
				if not v[a + S].is_equal_approx(v[b + S]): idx.append_array([b, b + S, a + S])

	func spray(p: Vector3, out: Vector3, size: float) -> void:
		var o := v.size()
		var x := out.cross(Vector3.UP).normalized()
		if x.length() < 0.5: x = Vector3.RIGHT
		x = x.rotated(out, rng.randf() * TAU)
		var own := rng.randf()
		for q: Vector3 in [p - x * size * 0.55, p + out * size + x * size * 0.2, p + x * size * 0.6]:
			v.append(q)
			n.append(out)
			uv.append(Vector2(Part.SPRAY, own))
		idx.append_array([o, o + 1, o + 2])

	func candle(p: Vector3, tall: float) -> void:
		var o := v.size()
		for q: Vector3 in [Vector3(tall * 0.3, 0, 0), Vector3(-tall * 0.15, 0, tall * 0.26), Vector3(-tall * 0.15, 0, -tall * 0.26), Vector3(0, tall, 0)]:
			v.append(p + q)
			n.append((q + Vector3.UP * 0.2).normalized())
			uv.append(Vector2(Part.BLOSSOM, 0.5))
		idx.append_array([o, o + 1, o + 3, o + 1, o + 2, o + 3, o + 2, o, o + 3])
