class_name Shore extends RefCounted
## Everything tools/build_ground.py adds to the land: water as level sheets with clean banks and quay walls, streams, jetties, boats,
## parked cars, fences, hedges and lines on sports grounds. ChunkBuilder calls flood() before it makes the ground and build() after;
## World calls show() on the main thread. Heights are above sea level, places relative to the chunk's corner unless named otherwise.

const N := ChunkBuilder.N
const Q := ChunkBuilder.Q
const SIZE := ChunkBuilder.SIZE
enum {RIVER, LAKE, HARBOUR, WORKS}
const CAR := 0                     # the first of the numbers in KINDS that need more than a place
const ROCK := 17
const SHIPS: PackedStringArray = ["sailboat", "motorboat", "barge", "ship", "ferry"]      # see Vehicles
## as in tools/build_ground.py: name -> [seen up to this far, floats, colours by variant]
const KINDS := {
	"car": [330.0, false, ["ffffff"]],      # see Vehicles
	"trailer": [420.0, false, ["eef0f3", "dfe3ea", "4f79b8", "c9483f", "f2f2ef", "5c9a63", "e9e4d6", "d98a3a", "b6bcc8", "eef0f3", "3f5f92", "dcdfe4"]],
	"container": [420.0, false, ["b8473a", "3b6ea8", "4b8c5a", "d8863a", "8e96a3", "2f4f7d", "c9b24a", "a33f48", "e6e6e2", "5f7f93", "7d4a3c", "3f8c93"]],
	"sailboat": [420.0, true, ["ffffff"]],
	"motorboat": [420.0, true, ["ffffff"]],
	"barge": [900.0, true, ["ffffff"]],
	"ship": [900.0, true, ["ffffff"]],
	"ferry": [900.0, true, ["ffffff"]],
	"caravan": [300.0, false, ["fbfaf5", "f3efe2", "ffffff", "eceff2"]],
	"tent": [250.0, false, ["d9743f", "4f8f63", "4a7fb5", "d8b545", "a9575f"]],
	"bush": [230.0, false, ["4f9f46", "3f8f4a", "62ad45", "7ab54c", "498f58"]],
	"fruit": [300.0, false, ["5aa944", "6db84a", "86c257", "4d9c4d"]],
	"goal": [230.0, false, ["ffffff"]],
	"net": [200.0, false, ["ffffff"]],
	"plane": [900.0, false, ["ffffff"]],
	"crane": [900.0, false, ["e3a93a", "4f80b5", "c9504a", "8f98a6"]],
	"ferrysign": [260.0, false, ["ffffff"]],
	"rock": [220.0, false, ["a8a49c", "b7b2a8", "97948f"]],
	"scraper": [420.0, false, ["ffffff"]],
	"pylon": [0.0, false, ["ffffff"]],
	"halt": [260.0, false, ["ffffff"]],
	"shrub": [150.0, false, ["3f8f45", "4a9b48", "57a84a", "358246", "4f9450"]],
	"bloom": [120.0, false, ["ffe838", "a48df0", "ff6fa8"]],
	"sunflower": [170.0, false, ["ffffff"]],
}
## Quay cranes seen on the aerial photo that the map does not have: x, z, turn, colour.
const CRANES := [[-488, 2109, -0.53, 1], [-425, 2134, -0.53, 1], [-204, 2187, -0.42, 3], [-481, 2413, 0.90, 0], [-701, 2473, -2.21, 2], [-536, 2513, 0.90, 1], [-3569, 4092, -1.37, 1]]
const BASINS := Rect2(-1218, 1979, 1740, 1246)      # the harbour of Düsseldorf, joined to the Rhine in the data
const STONE := Color("bdb5a7")
const EARTH := Color("8f7d5c")
const BANK := Color("a39d91")

static var _meshes := {}           # only used on the main thread
static var _solid: ShaderMaterial
static var _things: ShaderMaterial
static var _wet: ShaderMaterial
static var _bars: ShaderMaterial


## Lowers and raises the ground grid along the water, nowhere above "most", so that no street is buried. Returns what build() needs, {} where there is no water.
static func flood(lands: Array, key: Vector2i, hs: PackedFloat32Array, w: int, most: PackedFloat32Array) -> Dictionary:
	var waters := []
	for land: OsmLand in lands:        # squares overlap: one of them is enough
		waters = (land.cells.get(key, {}) as Dictionary).get("water", [])
		if not waters.is_empty():
			break
	if waters.is_empty():
		return {}
	var base := Vector2(key) * SIZE
	var edge := Q + 2.0
	var frame := PackedVector2Array([Vector2(-edge, -edge), Vector2(SIZE + edge, -edge), Vector2(SIZE + edge, SIZE + edge), Vector2(-edge, SIZE + edge)])
	var was := hs.duplicate()
	var sea := {bodies = [], level = [], cells = {}, wet = PackedByteArray(), quay = PackedByteArray()}
	var wet: PackedByteArray = sea.wet
	wet.resize(w * w)
	wet.fill(255)                      # the number of the water a grid point lies in, 255: land
	for x: Array in waters:
		if not (x[2] as Rect2).intersects(Rect2(base, Vector2.ONE * SIZE).grow(edge)):
			continue
		var outer := []
		var holes := []
		for i in (x[3] as Array).size():
			var ring := PackedVector2Array()
			for p: Vector2 in x[3][i]:
				ring.append(p - base)
			for part: PackedVector2Array in Geometry2D.intersect_polygons(ring, frame):
				(outer if i == 0 else holes).append(part)
		if outer.is_empty():
			continue
		var n: int = sea.bodies.size()
		sea.bodies.append([outer, holes, x[0]])
		var level := PackedFloat32Array()      # at every grid point
		level.resize(w * w)
		if x[1] is Array:
			var tile: Rect2 = x[4]
			for j in w:
				for i in w:
					var u := ((base + Vector2(i - 1, j - 1) * Q - tile.position) / tile.size).clamp(Vector2.ZERO, Vector2.ONE)
					level[j * w + i] = lerpf(lerpf(x[1][0], x[1][1], u.x), lerpf(x[1][2], x[1][3], u.x), u.y)
		elif x[1] == null:                     # a brook on a slope: the lowest ground around
			for j in w:
				for i in w:
					var low := INF
					for b in range(maxi(j - 1, 0), mini(j + 2, w)):
						for a in range(maxi(i - 1, 0), mini(i + 2, w)):
							low = minf(low, was[b * w + a])
					level[j * w + i] = low
		else:
			level.fill(x[1])
		sea.level.append(level)
		for ring: PackedVector2Array in outer + holes:
			for i in ring.size():
				var p := ring[i - 1]
				var q := ring[i]
				if absf(p.x - q.x) < 0.01 and (p.x < 0.01 - edge or p.x > SIZE + edge - 0.01) or absf(p.y - q.y) < 0.01 and (p.y < 0.01 - edge or p.y > SIZE + edge - 0.01):
					continue
				var steps := ceili(p.distance_to(q) / 0.8)
				for k in steps + 1:
					var c := Vector2i((p.lerp(q, k / float(maxi(steps, 1))) / Q).floor())
					if c.x >= -1 and c.y >= -1 and c.x <= N and c.y <= N:
						var at: Array = sea.cells.get_or_add(c, [])
						if not at.has(n):
							at.append(n)
		for j in w:                            # which grid points are under water
			var z := (j - 1) * Q + 0.001
			var cuts := PackedFloat32Array()
			for ring: PackedVector2Array in outer + holes:
				for i in ring.size():
					var p := ring[i - 1]
					var q := ring[i]
					if (p.y > z) != (q.y > z):
						cuts.append(p.x + (z - p.y) / (q.y - p.y) * (q.x - p.x))
			cuts.sort()
			for c in range(0, cuts.size() - 1, 2):
				for i in range(maxi(ceili(cuts[c] / Q) + 1, 0), mini(floori(cuts[c + 1] / Q) + 1, w - 1) + 1):
					wet[j * w + i] = n
	if sea.bodies.is_empty():
		return {}
	sea.wet = wet
	for j in w - 1:                            # the shore may slip past a corner between two steps
		for i in w - 1:
			var at := [wet[j * w + i], wet[j * w + i + 1], wet[j * w + w + i], wet[j * w + w + i + 1]]
			if at.min() != 255 and at.max() == 255 and not sea.cells.has(Vector2i(i - 1, j - 1)):
				sea.cells[Vector2i(i - 1, j - 1)] = [at.min()]
	# What the land around a grid point tells: [mean, highest], or nothing. The same for both chunks at a seam.
	var around := func(k: int) -> Vector2:
		var sum := 0.0
		var high := -INF
		var count := 0
		for b in range(maxi(k / w - 1, 0), mini(k / w + 2, w)):
			for a in range(maxi(k % w - 1, 0), mini(k % w + 2, w)):
				if wet[b * w + a] == 255:
					sum += was[b * w + a]
					high = maxf(high, was[b * w + a])
					count += 1
		return Vector2(sum / count, high) if count > 0 else Vector2(INF, INF)
	# land that ends high above the water ends in a wall, everything else runs out into it
	var is_quay := func(land: Vector2, level: float, look: int) -> bool:
		return land.y > level + (1.6 if look == HARBOUR else 2.6) and land.x - level > 0.7 * (land.y - level)      # flat to the edge, not a slope
	var quay := PackedByteArray()
	quay.resize(w * w)
	for k in w * w:
		if wet[k] == 255:
			continue
		var level: float = sea.level[wet[k]][k]
		var look: int = sea.bodies[wet[k]][2]
		var land: Vector2 = around.call(k)
		if land.x == INF:
			hs[k] = level - 1.0
		elif look == WORKS:
			hs[k] = land.x
			quay[k] = 1
		elif is_quay.call(land, level, look):
			hs[k] = land.y
			quay[k] = 1
		else:
			hs[k] = level + 0.12
	var done := {}
	for c: Vector2i in sea.cells:
		for n: int in sea.cells[c]:
			for corner in 4:
				var i := c.x + 1 + corner % 2
				var k := (c.y + 1 + corner / 2) * w + i
				if k >= w * w or i >= w or wet[k] != 255 or sea.bodies[n][2] == WORKS or done.has(k):
					continue
				done[k] = true
				var level: float = sea.level[n][k]
				var land: Vector2 = around.call(k)
				if is_quay.call(land, level, sea.bodies[n][2]):
					hs[k] = land.y
					quay[k] = 1
					continue
				var p := Vector2(k % w - 1, k / w - 1) * Q      # a bank is no steeper than one in one, and never below the water
				var far := 36.0
				for ring: PackedVector2Array in sea.bodies[n][0] + sea.bodies[n][1]:
					for e in ring.size():
						far = minf(far, p.distance_squared_to(Geometry2D.get_closest_point_to_segment(p, ring[e - 1], ring[e])))
				hs[k] = clampf(hs[k], level + 0.12, level + 0.3 + sqrt(far))
	for k in w * w:
		hs[k] = minf(hs[k], maxf(most[k], was[k]))
	sea.quay = quay
	return sea


## Cuts the ground along the water and builds what stands on it. `ground` is the chunk as ChunkBuilder has it so far.
static func build(ground: Dictionary, sea: Dictionary, found: Dictionary, base: Vector2, height: Callable, kind: Callable) -> Dictionary:
	var out := {water = [], solid = [], bars = [], items = {}}
	var s := Solid.new()
	var level_at := func(p: Vector2) -> float:
		if sea.is_empty():
			return -INF
		var i := clampi(int(p.x / Q), 0, N - 1)
		var j := clampi(int(p.y / Q), 0, N - 1)
		for d: Vector2i in [Vector2i.ZERO, Vector2i.RIGHT, Vector2i.DOWN, Vector2i.ONE]:
			var k := (j + 1 + d.y) * (N + 3) + i + 1 + d.x
			if sea.wet[k] != 255:
				return sea.level[sea.wet[k]][k]
		var at: Array = sea.cells.get(Vector2i(i, j), [])
		return sea.level[at[0]][(j + 1) * (N + 3) + i + 1] if not at.is_empty() else -INF
	if not sea.is_empty():
		out.water = _cut(ground, sea, base, s)
	for b: Array in found.brooks:
		_brook(out, s, b, base, height, kind)
	for l: Array in found.strokes:
		var p: Vector2 = l[1] - base
		var q: Vector2 = l[2] - base
		var side := (q - p).orthogonal().normalized() * float(l[0]) / 2.0
		var parts := ceili(p.distance_to(q) / Q)
		for k in parts:
			var a := p.lerp(q, k / float(parts))
			var b := p.lerp(q, (k + 1.0) / parts)
			var ya: float = height.call(a.x, a.y) + 0.05
			var yb: float = height.call(b.x, b.y) + 0.05
			s.quad(Vector3(a.x + side.x, ya, a.y + side.y), Vector3(b.x + side.x, yb, b.y + side.y), Vector3(b.x - side.x, yb, b.y - side.y), Vector3(a.x - side.x, ya, a.y - side.y), Vector3.UP, Color("f6f6f2"))
	for l: Array in found.slabs:
		s.wall(l[3] - base, l[4] - base, l[0], l[0], l[1], l[1], float(l[2]) / 2.0, Color("c3c2bd"))
	for l: Array in found.hedges:
		if hash((l[1] as Vector2).snappedf(0.1)) % 3 == 0:
			continue                   # not every neighbour has one
		var p: Vector2 = l[1] - base
		var q: Vector2 = l[2] - base
		var yp: float = height.call(p.x, p.y)
		var yq: float = height.call(q.x, q.y)
		s.wall(p, q, yp - 0.3, yq - 0.3, yp + float(l[0]), yq + float(l[0]), 0.28, Color("4c9a48").lerp(Color("6bab45"), fposmod(p.x * 0.37, 1.0)))
	for l: Array in found.piers:
		_pier(s, l, base, height, level_at)
	for ring: PackedVector2Array in found.decks:
		_deck(s, ring, base, height, level_at)
	for g: Array in found.stages:
		_stage(s, g, base)
	var thin := Solid.new()
	for l: Array in found.wires:
		_wires(thin, l, base)
	_undergrowth(out, base, height, kind)
	var bars := {v = PackedVector3Array(), c = PackedColorArray(), uv = PackedVector2Array()}
	for f: Array in found.fences:
		if LandmarksCenter.replaces(f[1]) and LandmarksCenter.replaces(f[2]):
			continue
		_fence(s, bars, f, base, height, kind)
	var names := KINDS.keys()
	for c: Array in CRANES:
		if Rect2(base, Vector2.ONE * SIZE).has_point(Vector2(c[0], c[1])):
			found.items.append([names.find("crane"), c[0], c[1], c[2], c[3]])
	for i: Array in found.items:
		var what: String = names[int(i[0])]
		var facts: Array = KINDS[what]
		var p := Vector2(i[1], i[2]) - base
		var y: float = height.call(p.x, p.y)
		if facts[1] or what in ["rock", "scraper"]:
			y = maxf(y, level_at.call(p)) if what == "rock" else level_at.call(p)
			if y < -100.0:
				continue
		_put(out.items.get_or_add(what, PackedFloat32Array()), what, Vector3(p.x, y, p.y), i[3], int(i[4]))
	if sea.has("rocks"):
		for r: Array in sea.rocks:
			_put(out.items.get_or_add("rock", PackedFloat32Array()), "rock", r[0], r[1], r[2])
	out.solid = s.arrays()
	out.thin = thin.arrays()
	if not bars.v.is_empty():
		var a := []
		a.resize(Mesh.ARRAY_MAX)
		a[Mesh.ARRAY_VERTEX] = bars.v
		a[Mesh.ARRAY_COLOR] = bars.c
		a[Mesh.ARRAY_TEX_UV] = bars.uv
		out.bars = a
	return out


## Appends one coloured MultiMesh transform.
static func _put(buf: PackedFloat32Array, what: String, p: Vector3, turn: float, variant: int) -> void:
	if what == "car":
		Vehicles.park(buf, p, turn, absi(hash([roundi(p.x * 4.0), roundi(p.z * 4.0), variant])))
		return
	if what in SHIPS:
		Vehicles.moor(buf, what, p, turn, variant)
		return
	var tones: Array = KINDS[what][2]
	var size := Vector3.ONE
	match what:
		"bush": size = Vector3.ONE * (0.6 + variant % 10 * 0.07)
		"fruit": size = Vector3(1, 1, 1) * (0.8 + variant % 10 * 0.05)
		"rock": size = Vector3.ONE * variant / 14.0
		"net": size = Vector3(variant / 64.0, 1, 1)
		"goal": size = Vector3(variant / 73.0, minf(1.0, variant / 73.0 + 0.15), 1)
		"pylon": size = Vector3.ONE * variant / 30.0
		"shrub": size = Vector3(0.8 + variant % 5 * 0.12, 0.7 + variant % 7 * 0.11, 0.8 + variant % 3 * 0.15)
		"bloom", "sunflower": size = Vector3.ONE * (0.85 + absf(sin(p.x * 7.0 + p.z * 3.0)) * 0.35)
		"halt": p.y += variant / 100.0
		"scraper": size = Vector3(1, 1, variant)
	var c := cos(turn)
	var n := sin(turn)
	var tone := Color(str(tones[variant % tones.size()]))
	buf.append_array([c * size.x, 0.0, n * size.z, p.x, 0.0, size.y, 0.0, p.y, -n * size.x, 0.0, c * size.z, p.z, tone.r, tone.g, tone.b, 1.0])


# --- water

## The bare strip of stones and gravel along the Rhine, 5 to 14 m wide, and the narrow stone
## foot of the banks in the harbours, painted on the land beside the water. Quay walls have none.
static func strand(found: Dictionary, sea: Dictionary, base: Vector2) -> void:
	if sea.is_empty():
		return
	var near := Rect2(base, Vector2.ONE * SIZE).grow(16.0)
	var wide := func(p: Vector2) -> float: return 9.5 + 3.0 * sin(p.x * 0.021 + p.y * 0.013) + 1.6 * sin(p.x * 0.05 - p.y * 0.062)
	for w: Array in found.water:
		if w[0] not in [RIVER, HARBOUR] or not w[1] is Array or maxf(w[2].size.x, w[2].size.y) < 400.0:
			continue
		for ring: PackedVector2Array in w[3]:
			for i in ring.size():
				var a := ring[i - 1]
				var b := ring[i]
				if not near.intersects(Rect2(a, Vector2.ZERO).expand(b)) or a.distance_to(b) < 0.1:
					continue
				var t := (b - a).normalized()
				var n := t.orthogonal()
				var parts := ceili(a.distance_to(b) / 10.0)
				for k in parts:
					var p := a.lerp(b, k / float(parts))
					var q := a.lerp(b, (k + 1.0) / parts)
					var mid := (p + q) / 2.0
					if not near.has_point(mid):
						continue
					var g := Vector2i(((mid - base) / Q).round()).clamp(Vector2i.ZERO, Vector2i.ONE * N) + Vector2i.ONE
					if sea.quay[g.y * (N + 3) + g.x] == 1:
						continue
					var basin: bool = w[0] == HARBOUR or BASINS.has_point(mid)
					var x: float = wide.call(p) if not basin else 4.5
					var y: float = wide.call(q) if not basin else 4.5
					p -= t * 2.0
					q += t * 2.0
					found.lines.append([-7.0 - i - k * 0.001, 3.95, Color("ddd2ba") if not basin else Color("c9c1b0"), OsmLand.Kind.SAND, [PackedVector2Array([p - n * x, q - n * y, q + n * y, p + n * x])]])
					x *= 0.42
					y *= 0.42
					found.lines.append([-7.0 - i - k * 0.001, 3.96, Color("b9b2a4"), OsmLand.Kind.SAND, [PackedVector2Array([p - n * x, q - n * y, q + n * y, p + n * x])]])


## Takes the ground out of the water, cuts it along the banks, adds the walls. Returns the arrays of the water itself.
static func _cut(g: Dictionary, sea: Dictionary, base: Vector2, s: Solid) -> Array:
	var w := N + 3
	var verts: PackedVector3Array = g.verts
	var norms: PackedVector3Array = g.norms
	var uvs: PackedVector2Array = g.uvs
	var idx := PackedInt32Array()
	var v := PackedVector3Array()
	var c := PackedColorArray()
	var uv := PackedVector2Array()
	var tri := PackedInt32Array()
	var made := {}
	sea.rocks = []
	for j in N:
		for i in N:
			var o := j * (N + 1) + i
			var corners := [o, o + 1, o + N + 2, o + N + 1]
			var ks := [(j + 1) * w + i + 1, (j + 1) * w + i + 2, (j + 2) * w + i + 2, (j + 2) * w + i + 1]
			var here: Array = sea.cells.get(Vector2i(i, j), [])
			var inside := 255
			for k: int in ks:
				inside = mini(inside, sea.wet[k])
			if here.is_empty() and inside == 255:
				idx.append_array([o, o + 1, o + N + 2, o, o + N + 2, o + N + 1])
				continue
			for n: int in here if not here.is_empty() else [inside]:
				var look: int = sea.bodies[n][2]
				var q := PackedInt32Array()
				var bare := false              # the land beside is too low to hide what reaches beyond the shore
				for m in 4 if not here.is_empty() else 0:
					bare = bare or verts[corners[m]].y < sea.level[n][ks[m]] + 0.05 and sea.wet[ks[m]] == 255
				if bare:
					_sheet(v, c, uv, tri, sea, n, Vector2(i, j) * Q, ks, base)
					continue
				for m in 4:
					var id := Vector2i(n, corners[m])
					if not made.has(id):
						made[id] = v.size()
						var at: Vector3 = verts[corners[m]]
						v.append(Vector3(at.x, sea.level[n][ks[m]], at.z))
						c.append(Color(float(sea.wet[ks[m]] == 255), float(look == WORKS), 0.0 if look == RIVER else 0.55 if look == HARBOUR else 1.0))
						uv.append(uvs[corners[m]])
					q.append(made[id])
				tri.append_array([q[0], q[1], q[2], q[0], q[2], q[3]])
			if here.is_empty():
				continue
			for t: Array in [[0, 1, 2], [0, 2, 3]]:
				var a: Vector3 = verts[corners[t[0]]]
				var b: Vector3 = verts[corners[t[1]]]
				var d: Vector3 = verts[corners[t[2]]]
				var whole := PackedVector2Array([Vector2(a.x, a.z), Vector2(b.x, b.z), Vector2(d.x, d.z)])
				var parts := [whole]
				var holes := []
				for n: int in here:
					for ring: PackedVector2Array in sea.bodies[n][0]:
						var left := []
						for part: PackedVector2Array in parts:
							left.append_array(Geometry2D.clip_polygons(part, ring))
						parts = left
					for ring: PackedVector2Array in sea.bodies[n][1]:
						holes.append_array(Geometry2D.intersect_polygons(whole, ring))
				parts.append_array(holes)
				# the triangle as a plane: height at any place
				var ab := b - a
				var ad := d - a
				var det := ab.x * ad.z - ab.z * ad.x
				var plane := func(p: Vector2) -> float:
					var x := p.x - a.x
					var z := p.y - a.z
					return a.y + (x * ad.z - z * ad.x) / det * ab.y + (ab.x * z - ab.z * x) / det * ad.y
				var body: int = here[0]
				var level: float = sea.level[body][ks[0]]
				var look: int = sea.bodies[body][2]
				var hard := false
				for m: int in t:
					hard = hard or sea.quay[ks[m]] == 1
				for part: PackedVector2Array in parts:
					var fan := Geometry2D.triangulate_polygon(part)
					if fan.is_empty():
						continue
					var first := verts.size()
					var mid := Vector2.ZERO
					for p in part:
						mid += p / part.size()
						verts.append(Vector3(p.x, plane.call(p), p.y))
						norms.append(norms[corners[t[0]]])
						uvs.append(base + p)
					for f in range(0, fan.size(), 3):
						var turned := (part[fan[f + 1]] - part[fan[f]]).cross(part[fan[f + 2]] - part[fan[f]]) < 0.0
						idx.append_array([first + fan[f], first + fan[f + (2 if turned else 1)], first + fan[f + (1 if turned else 2)]])
					var way := -1.0 if Geometry2D.is_polygon_clockwise(part) else 1.0
					for e in part.size():
						var p := part[e - 1]
						var r := part[e]
						var half := (p + r) / 2.0
						if p.distance_squared_to(r) < 0.0004 or absf((half - whole[0]).cross(whole[1] - whole[0])) < 0.12 or absf((half - whole[1]).cross(whole[2] - whole[1])) < 0.12 or absf((half - whole[2]).cross(whole[0] - whole[2])) < 0.17:
							continue           # an edge of the triangle, not of the water
						_bank(s, sea, p, r, plane.call(p), plane.call(r), level, (r - p).orthogonal().normalized() * way, look, hard)
	g.verts = verts
	g.norms = norms
	g.uvs = uvs
	if idx.is_empty():             # nothing but water: a mesh must have a triangle
		idx.append_array([0, 0, 0])
	g.idx = idx
	if v.is_empty():
		return []
	var n := PackedVector3Array()
	n.resize(v.size())
	n.fill(Vector3.UP)
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = v
	arrays[Mesh.ARRAY_NORMAL] = n
	arrays[Mesh.ARRAY_COLOR] = c
	arrays[Mesh.ARRAY_TEX_UV] = uv
	arrays[Mesh.ARRAY_INDEX] = tri
	return arrays


## The water of one square, cut along its shore.
static func _sheet(v: PackedVector3Array, c: PackedColorArray, uv: PackedVector2Array, tri: PackedInt32Array, sea: Dictionary, n: int, at: Vector2, ks: Array, base: Vector2) -> void:
	var look: int = sea.bodies[n][2]
	var parts := []
	for ring: PackedVector2Array in sea.bodies[n][0]:
		parts.append_array(Geometry2D.intersect_polygons(PackedVector2Array([at, at + Vector2(Q, 0), at + Vector2(Q, Q), at + Vector2(0, Q)]), ring))
	for ring: PackedVector2Array in sea.bodies[n][1]:
		var left := []
		for part: PackedVector2Array in parts:
			var cut := Geometry2D.clip_polygons(part, ring)
			left.append_array([part] if cut.size() > 1 and cut.any(func(x: PackedVector2Array) -> bool: return Geometry2D.is_polygon_clockwise(x)) else cut)      # an island inside one square stays covered
		parts = left
	for part: PackedVector2Array in parts:
		var fan := Geometry2D.triangulate_polygon(part)
		var first := v.size()
		for p in part if not fan.is_empty() else PackedVector2Array():
			var f := (p - at) / Q
			v.append(Vector3(p.x, lerpf(lerpf(sea.level[n][ks[0]], sea.level[n][ks[1]], f.x), lerpf(sea.level[n][ks[3]], sea.level[n][ks[2]], f.x), f.y), p.y))
			c.append(Color(1.0, float(look == WORKS), 0.0 if look == RIVER else 0.55 if look == HARBOUR else 1.0))
			uv.append(base + p)
		for f in range(0, fan.size(), 3):
			var turned := (part[fan[f + 1]] - part[fan[f]]).cross(part[fan[f + 2]] - part[fan[f]]) < 0.0
			tri.append_array([first + fan[f], first + fan[f + (2 if turned else 1)], first + fan[f + (1 if turned else 2)]])


## One step of the bank from p to q. `out` points to the water.
static func _bank(s: Solid, sea: Dictionary, p: Vector2, q: Vector2, yp: float, yq: float, level: float, out: Vector2, look: int, hard: bool) -> void:
	var side := Vector3(out.x, 0, out.y)
	var a := Vector3(p.x, yp, p.y)
	var b := Vector3(q.x, yq, q.y)
	var deep := level - 1.0
	var tone := Color("c3c2bd") if look == WORKS else STONE if hard else BANK if look == RIVER else EARTH
	s.quad(a, b, Vector3(b.x, deep, b.z), Vector3(a.x, deep, a.z), side, tone)
	if look == WORKS:
		return
	if minf(yp, yq) < level + 0.05:                # land below the water: a low dam holds it back
		var rim := level + 0.1
		var wide := side * 0.35
		var la := Vector3(p.x, rim, p.y)
		var lb := Vector3(q.x, rim, q.y)
		s.quad(la + side * 0.05, lb + side * 0.05, lb - wide, la - wide, Vector3.UP, tone.lightened(0.12))
		s.quad(la + side * 0.05, lb + side * 0.05, Vector3(q.x, deep, q.y) + side * 0.05, Vector3(p.x, deep, p.y) + side * 0.05, side, tone)
		s.quad(la - wide, lb - wide, Vector3(q.x, yq - 0.4, q.y) - wide * 1.6, Vector3(p.x, yp - 0.4, p.y) - wide * 1.6, -side, tone)
		return
	if hard:                       # courses of stone below a pale edge
		var y := maxf(yp, yq)
		var rows := mini(int((minf(yp, yq) - 1.33 - level - 0.35) / 0.62), 10)
		for r in rows:                      # big blocks, each row shifted against the next
			var low := 1.33 + (r + 1) * 0.62
			s.quad(Vector3(a.x, yp - low, a.z) + side * 0.02, Vector3(b.x, yq - low, b.z) + side * 0.02, Vector3(b.x, yq - low - 0.05, b.z) + side * 0.02, Vector3(a.x, yp - low - 0.05, a.z) + side * 0.02, side, tone.darkened(0.13))
		var long := p.distance_to(q)
		if long > 0.3:
			for r in rows:
				if hash(Vector3i(roundi(p.x * 4.0), roundi(p.y * 4.0), r)) % 100 > long * 55.0: continue
				var m := p.lerp(q, 0.5) + out * 0.02
				var w := (q - p) / long * 0.03
				var high := lerpf(yp, yq, 0.5) - 1.33 - r * 0.62
				s.quad(Vector3(m.x - w.x, high, m.y - w.y), Vector3(m.x + w.x, high, m.y + w.y), Vector3(m.x + w.x, high - 0.62, m.y + w.y), Vector3(m.x - w.x, high - 0.62, m.y - w.y), side, tone.darkened(0.13))
		s.quad(Vector3(a.x, yp - 1.25, a.z) + side * 0.02, Vector3(b.x, yq - 1.25, b.z) + side * 0.02, Vector3(b.x, yq - 1.33, b.z) + side * 0.02, Vector3(a.x, yp - 1.33, a.z) + side * 0.02, side, tone.darkened(0.22))
		if y - level > 0.7:
			var up := Vector3.UP * 0.12
			var edge := Color("d9d3c6")
			s.quad(a + side * 0.12 + up, b + side * 0.12 + up, b - side * 0.42 + up, a - side * 0.42 + up, Vector3.UP, edge)
			s.quad(a + side * 0.12 + up, b + side * 0.12 + up, b + side * 0.12 - up * 1.8, a + side * 0.12 - up * 1.8, side, edge.darkened(0.08))
			s.quad(a - side * 0.42 + up, b - side * 0.42 + up, b - side * 0.42 - up, a - side * 0.42 - up, -side, edge.darkened(0.12))
		if look != LAKE and y - level > 1.5 and hash(Vector2i((p + q) * 10.0)) % 6 == 0:      # a bollard
			var foot := (p + q) / 2.0 - out * 1.0
			s.post(foot, y, y + 0.5, 0.15, Color("3f4654"))
			s.post(foot, y + 0.42, y + 0.6, 0.24, Color("3f4654"))
		s.quad(Vector3(a.x, level + 0.35, a.z) + side * 0.03, Vector3(b.x, level + 0.35, b.z) + side * 0.03, Vector3(b.x, deep, b.z) + side * 0.03, Vector3(a.x, deep, a.z) + side * 0.03, side, tone.darkened(0.34))
	elif look == RIVER:            # loose blocks
		var luck := hash(Vector2i((p + q) * 10.0))
		var long := p.distance_to(q)
		for k in ceili(long * 0.55) if long > 0.8 or luck % 3 == 0 else 0:
			var m := p.lerp(q, fposmod(luck * 0.618 + k * 0.37, 1.0)) + out * (float(luck / 7 % 10) * 0.14 - 0.8)
			sea.rocks.append([Vector3(m.x, level - 0.05, m.y), luck % 6, 4 + (luck / 3 + k) % 7])


## A piece of a stream: a strip of water between two low grassy shoulders.
static func _brook(out: Dictionary, s: Solid, b: Array, base: Vector2, height: Callable, kind: Callable) -> void:
	var dry: bool = b[5] < 0.0         # runs only after rain
	var half: float = maxf(absf(b[5]), 0.9) / 2.0
	var rows := []
	for e in 2:
		var p: Vector2 = b[1 + e] - base
		var over: int = kind.call(clampf(p.x, 0.0, SIZE - 0.1), clampf(p.y, 0.0, SIZE - 0.1))
		if over == OsmLand.Kind.WATER or over == OsmLand.Kind.HARD:
			return                     # it flows into something larger, or under a street
		var d: Vector2 = b[3 + e]
		var at := func(x: float) -> float: return height.call(p.x + d.x * x, p.y + d.y * x)
		var y := maxf(at.call(0.0), maxf(at.call(half), at.call(-half))) + 0.05
		var row := []
		for x: Array in [[-half - 1.1, -0.06, 0], [-half - 0.35, 0.2, 1], [-half, 0.0, 2], [half, 0.0, 2], [half + 0.35, 0.2, 1], [half + 1.1, -0.06, 0]]:
			var q := p + d * float(x[0])
			var g: float = height.call(q.x, q.y)
			row.append(Vector3(q.x, g + float(x[1]) if x[2] == 0 else maxf(g, y) + float(x[1]), q.y) if x[2] != 2 else Vector3(q.x, y, q.y))
		rows.append(row)
	for i in 5:
		var tone: Color = [Color("6db04c"), Color("6a5a3e"), Color("2f79b8") if not dry else Color("7f8648"), Color("6a5a3e"), Color("6db04c")][i]
		s.quad(rows[0][i], rows[0][i + 1], rows[1][i + 1], rows[1][i], Vector3.UP, tone)
	var flow: Vector3 = rows[1][2] - rows[0][2]     # a glint now and then
	if not dry and hash(Vector2i((b[1] as Vector2) * 3.0)) % 3 == 0:
		var x: Vector3 = (rows[0][3] - rows[0][2]) * 0.12
		var m: Vector3 = ((rows[0][2] as Vector3) + rows[0][3]) / 2.0 + Vector3.UP * 0.015
		s.quad(m - x, m + x, m + x + flow * 0.8, m - x + flow * 0.8, Vector3.UP, Color("9ed4f0"))


# --- jetties, fences

static func _pier(s: Solid, l: Array, base: Vector2, height: Callable, level_at: Callable) -> void:
	var p: Vector2 = l[1] - base
	var q: Vector2 = l[2] - base
	var parts := ceili(p.distance_to(q) / 4.0)
	var half: float = l[0] / 2.0
	var y := func(at: Vector2) -> float:
		var level: float = level_at.call(at)
		var land: float = height.call(at.x, at.y)
		return maxf(level + 0.5, land + 0.08 if land < level + 6.0 or level < -100.0 else -INF)
	for k in parts:
		var a := p.lerp(q, k / float(parts))
		var b := p.lerp(q, (k + 1.0) / parts)
		var ya: float = y.call(a)
		var yb: float = y.call(b)
		s.wall(a, b, ya - 0.45, yb - 0.45, ya, yb, half, Color("c2ab88"), Color("9c8a70"))
		if k % 2 == 1 and half > 0.5:
			var side := (b - a).orthogonal().normalized() * (half + 0.12)
			s.post(a + side, ya - 2.0, ya + 1.1, 0.13, Color("6e737d"))


static func _deck(s: Solid, ring: PackedVector2Array, base: Vector2, height: Callable, level_at: Callable) -> void:
	var top := -INF
	var local := PackedVector2Array()
	for p in ring:
		var q := p - base
		local.append(q)
		if Rect2(0, 0, SIZE, SIZE).has_point(q):
			top = maxf(top, level_at.call(q) + 0.55)
	if top < -100.0:
		return
	for i in Geometry2D.triangulate_polygon(local):
		s.corner(Vector3(local[i].x, top, local[i].y), Vector3.UP, Color("c2ab88"))
	s.face_up()
	var way := -1.0 if Geometry2D.is_polygon_clockwise(local) else 1.0
	for i in local.size():
		var a := local[i - 1]
		var b := local[i]
		var out := (b - a).orthogonal().normalized() * way
		s.quad(Vector3(a.x, top, a.y), Vector3(b.x, top, b.y), Vector3(b.x, top - 0.7, b.y), Vector3(a.x, top - 0.7, a.y), Vector3(out.x, 0, out.y), Color("8d8478"))
		var long := a.distance_to(b)
		if long < 3.0:
			continue
		s.bar(Vector3(a.x, top + 0.06, a.y), Vector3(b.x, top + 0.06, b.y), 0.1, Color("6b5d4c"))
		for k in maxi(1, roundi(long / 9.0)):      # mooring piles, so that it reads as a jetty
			var m := a.lerp(b, (k + 0.5) / maxi(1, roundi(long / 9.0))) + out * 0.22
			if Rect2(0, 0, SIZE, SIZE).has_point(m):
				s.post(m, top - 2.0, top + 1.5, 0.17, Color("5a5148"))


## A piece of a raised platform with a white line along its edges.
static func _stage(s: Solid, g: Array, base: Vector2) -> void:
	var ring := PackedVector2Array()
	var n := g.size() / 4
	for i in n:
		ring.append(Vector2(g[i * 4], g[i * 4 + 1]) - base)
	for i in Geometry2D.triangulate_polygon(ring):
		s.corner(Vector3(ring[i].x, g[i * 4 + 2], ring[i].y), Vector3.UP, Color("bdbcc0"))
	s.face_up()
	var way := -1.0 if Geometry2D.is_polygon_clockwise(ring) else 1.0
	for i in n:
		var j := (i + 1) % n
		if g[i * 4 + 3] == 0:
			continue
		var a := Vector3(ring[i].x, g[i * 4 + 2], ring[i].y)
		var b := Vector3(ring[j].x, g[j * 4 + 2], ring[j].y)
		var side := (ring[j] - ring[i]).orthogonal().normalized() * way
		var out := Vector3(side.x, 0, side.y)
		s.quad(a, b, b + Vector3.DOWN * 1.5, a + Vector3.DOWN * 1.5, out, Color("9b9aa0"))
		var up := Vector3.UP * 0.012
		s.quad(a + up, b + up, b + up - out * 0.12, a + up - out * 0.12, Vector3.UP, Color("dedde0"))
		if ring[i].distance_to(ring[j]) > 5.0:
			s.quad(a + up - out * 0.75, b + up - out * 0.75, b + up - out * 0.9, a + up - out * 0.9, Vector3.UP, Color("f8f8f4"))


## The wires between two pylons, places as in ShoreModels._pylon.
static func _wires(s: Solid, w: Array, base: Vector2) -> void:
	var l: Array = w[0]
	var from := Vector2(l[0], l[1]) - base
	var to := Vector2(l[5], l[6]) - base
	var sag := from.distance_to(to) * 0.028
	var x0 := Vector2(cos(l[3]), -sin(l[3])) * float(l[4])
	var x1 := Vector2(cos(l[8]), -sin(l[8])) * float(l[9])
	if x0.dot(x1) < 0.0:
		x1 = -x1
	for a: Vector2 in ShoreModels.ARMS:
		var p := from + x0 * a.x
		var q := to + x1 * a.x
		var last := Vector3.ZERO
		for k in 3:
			var t := lerpf(w[1], w[2], k / 2.0)
			var m := p.lerp(q, t)
			var at := Vector3(m.x, lerpf(float(l[2]) + float(l[4]) * a.y, float(l[7]) + float(l[9]) * a.y, t) - sag * 4.0 * t * (1.0 - t), m.y)
			if k > 0:
				var side := Vector3(-(to - from).y, 0, (to - from).x).normalized() * 0.045
				s.quad(last - side, last + side, at + side, at - side, Vector3.DOWN, Color("4b5160"))
				s.quad(last - Vector3.UP * 0.045, last + Vector3.UP * 0.045, at + Vector3.UP * 0.045, at - Vector3.UP * 0.045, side.normalized(), Color("4b5160"))
				s.quad(last - Vector3.UP * 0.045, last + Vector3.UP * 0.045, at + Vector3.UP * 0.045, at - Vector3.UP * 0.045, -side.normalized(), Color("4b5160"))
			last = at


## Shrubs close the edge of a wood, towards meadows as well as along its paths.
static func _undergrowth(out: Dictionary, base: Vector2, height: Callable, kind: Callable) -> void:
	const STEP := 2.4
	var n := int(SIZE / STEP)
	var wood := PackedByteArray()
	wood.resize((n + 1) * (n + 1))
	var any := false
	for j in n + 1:
		for i in n + 1:
			var k: int = kind.call(minf(i * STEP, SIZE - 0.1), minf(j * STEP, SIZE - 0.1))
			wood[j * (n + 1) + i] = k
			any = any or k == OsmLand.Kind.WOOD
	if not any:
		return
	var buf: PackedFloat32Array = out.items.get_or_add("shrub", PackedFloat32Array())
	for j in range(1, n):
		for i in range(1, n):
			var o := j * (n + 1) + i
			if wood[o] != OsmLand.Kind.WOOD:
				continue
			var edge := false
			for d: int in [1, -1, n + 1, -n - 1]:
				edge = edge or wood[o + d] != OsmLand.Kind.WOOD and wood[o + d] != OsmLand.Kind.WATER
			var luck := absi(hash(Vector2i(base) + Vector2i(i * 7, j * 13)))
			if luck % 100 > (74 if edge else 5):
				continue
			var p := Vector2(i + (luck / 100 % 10) * 0.05 - 0.25, j + (luck / 1000 % 10) * 0.05 - 0.25) * STEP
			var free := true
			for d: Vector2 in [Vector2(2, 0), Vector2(-2, 0), Vector2(0, 2), Vector2(0, -2)]:
				var q := (p + d).clamp(Vector2.ZERO, Vector2.ONE * (SIZE - 0.1))
				free = free and kind.call(q.x, q.y) != OsmLand.Kind.HARD
			if free:
				_put(buf, "shrub", Vector3(p.x, float(height.call(p.x, p.y)) - 0.15, p.y), luck % 628 / 100.0, luck / 7 % 105)
	if buf.is_empty():
		out.items.erase("shrub")
	else:
		out.items.shrub = buf


## Fences one can look through: wooden posts with wires in the country, bars in town, high wire around sports grounds.
static func _fence(s: Solid, bars: Dictionary, f: Array, base: Vector2, height: Callable, kind: Callable) -> void:
	var p: Vector2 = f[1] - base
	var q: Vector2 = f[2] - base
	var long := p.distance_to(q)
	if long < 0.05:
		return
	var yp: float = height.call(p.x, p.y)
	var yq: float = height.call(q.x, q.y)
	var a := Vector3(p.x, yp, p.y)
	var b := Vector3(q.x, yq, q.y)
	var style: String = f[3]
	var tall: float = f[4]
	var land: int = kind.call(clampf(p.x, 0.0, SIZE - 0.1), clampf(p.y, 0.0, SIZE - 0.1))
	var wet: bool = land == OsmLand.Kind.WATER
	if style == "cage":
		tall = maxf(tall, 3.0)
	elif style in ["wood", "split_rail", "electric", "wire", "barbed_wire", "rural"]:
		var wood := Color("a08560")
		for k in 2:
			var m := a.lerp(b, k / 2.0)
			s.post(Vector2(m.x, m.z), m.y - 0.4, m.y + 1.15, 0.06, wood)
		for y: float in [0.45, 0.95]:
			s.bar(a + Vector3.UP * y, b + Vector3.UP * y, 0.05 if style in ["wood", "split_rail"] else 0.014, wood.lightened(0.1) if style in ["wood", "split_rail"] else Color("8d939c"))
		return
	if wet:
		return
	if style == "airport":         # mesh on grey posts with white arms like a Y, barbed wire along them
		var ahead := (b - a) / long
		var out := Vector3(-ahead.z, 0, ahead.x)
		var grey := Color("8b939b")
		var n := maxi(1, roundi(long / 3.0))
		for k in n:
			var m := a.lerp(b, k / float(n))
			s.post(Vector2(m.x, m.z), m.y - 0.3, m.y + 2.4, 0.045, grey)
			for t: float in [-1.0, 1.0]:
				s.bar(m + Vector3.UP * 2.35, m + Vector3.UP * 2.85 + out * 0.42 * t, 0.045, Color("eef0ee"))
		for y: float in [0.15, 0.6, 1.05, 1.5, 1.95, 2.35]:
			s.bar(a + Vector3.UP * y, b + Vector3.UP * y, 0.014, grey)
		for t: float in [-1.0, 1.0]:
			for part: float in [0.35, 0.65, 0.95]:
				s.bar(a + Vector3.UP * (2.35 + 0.5 * part) + out * 0.42 * t * part, b + Vector3.UP * (2.35 + 0.5 * part) + out * 0.42 * t * part, 0.009, grey.darkened(0.2))
		tall = 2.35
	var steel := Color("5f7f6d") if style in ["cage", "chain_link", "wire_mesh"] else Color("6a7280")
	var parts := maxi(1, roundi(long / 3.0)) if style != "airport" else 0
	for k in parts:
		var m := a.lerp(b, k / float(parts))
		s.post(Vector2(m.x, m.z), m.y - 0.3, m.y + tall + 0.04, 0.035, steel)
	for y: float in [0.12, tall] if style != "airport" else []:
		s.bar(a + Vector3.UP * y, b + Vector3.UP * y, 0.022, steel)
	var u: float = fposmod(f[1].x + f[1].y, 100.0)
	for c: Array in [[a, 0.1, 0.0], [b, 0.1, long], [b, tall, long], [a, 0.1, 0.0], [b, tall, long], [a, tall, 0.0]]:
		bars.v.append((c[0] as Vector3) + Vector3.UP * float(c[1]))
		bars.c.append(steel.lightened(0.12))
		bars.uv.append(Vector2(u + float(c[2]), 0.0))


# --- on the main thread

static func show(node: Node3D, data: Dictionary) -> void:
	if not data.has("shore"):
		return
	if _solid == null:
		_solid = Cyclist.cel(Color.WHITE, 0, 0)
		_things = Cyclist.cel(Color.WHITE, 0, 1.4)
		for m: ShaderMaterial in [_solid, _things]:
			m.set_shader_parameter("vertex_colors", true)
			m.set_shader_parameter("kind", 5)
		_wet = ShaderMaterial.new()
		_wet.shader = preload("res://shaders/water.gdshader")
		_bars = ShaderMaterial.new()
		_bars.shader = preload("res://shaders/bars.gdshader")
	var shore: Dictionary = data.shore
	for x: Array in [[shore.water, _wet, 0.0], [shore.solid, _solid, 0.0], [shore.thin, _solid, 700.0], [shore.bars, _bars, 240.0]]:
		if (x[0] as Array).is_empty():
			continue
		var mesh := ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, x[0])
		var i := MeshInstance3D.new()
		i.mesh = mesh
		i.material_override = x[1]
		i.visibility_range_end = x[2]
		if x[1] != _solid or is_same(x[0], shore.thin):
			i.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		node.add_child(i)
	for what: String in shore.items:
		if what == "car":
			Vehicles.show(node, shore.items.car)
			continue
		if what in SHIPS:
			Vehicles.show(node, shore.items[what], 260.0 if KINDS[what][0] > 500.0 else 90.0, KINDS[what][0])
			continue
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = true
		mm.mesh = mesh_of(what)
		var buf: PackedFloat32Array = shore.items[what]
		mm.instance_count = buf.size() / 16
		mm.buffer = buf
		var i := MultiMeshInstance3D.new()
		i.multimesh = mm
		i.material_override = _things if what not in ["bloom", "sunflower"] else _solid      # ink would swallow thin leaves
		i.visibility_range_end = KINDS[what][0]
		if what in ["rock", "bush", "shrub", "bloom", "sunflower", "container", "trailer"]:
			i.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		node.add_child(i)


## A model with its middle at the ground or water line, its front towards +z. Call it on the main thread.
static func mesh_of(what: String) -> Mesh:
	if not _meshes.has(what):
		if what == "shrub":
			var parts := []
			for b: Array in [[Vector3(0, 0.75, 0), Vector3(0.85, 0.95, 0.8)], [Vector3(0.65, 0.5, 0.35), Vector3(0.65, 0.65, 0.6)], [Vector3(-0.6, 0.45, -0.3), Vector3(0.62, 0.6, 0.65)]]:
				parts.append([Props._blob(b[0], b[1], 0.7, 1.5, 3, 9, 6), Transform3D(Basis(), b[0] as Vector3), Color.WHITE])
			_meshes[what] = Props.merge(parts)
		elif what in ["bloom", "sunflower"]:
			_meshes[what] = Props.blossoms() if what == "bloom" else Props.sunflower()
		elif what == "rock":
			_meshes[what] = Props.merge([[Props._blob(Vector3.ZERO, Vector3(0.95, 0.62, 0.75), 0.9, 0.8, 4, 8, 5), Transform3D(Basis(), Vector3(0, 0.1, 0)), Color.WHITE]])
		else:
			var k := Furniture.Kit.new()
			ShoreModels.make(what, k)
			_meshes[what] = k.mesh()
	return _meshes[what]


## Collects flat triangles.
class Solid:
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var c := PackedColorArray()
	var _open := 0

	func corner(p: Vector3, up: Vector3, tone: Color) -> void:
		v.append(p)
		n.append(up)
		c.append(tone)

	## Turns the triangles added by corner() so that they are seen from above.
	func face_up() -> void:
		for i in range(_open, v.size(), 3):
			if (v[i + 1] - v[i]).cross(v[i + 2] - v[i]).y > 0.0:
				var swap := v[i + 1]
				v[i + 1] = v[i + 2]
				v[i + 2] = swap
		_open = v.size()

	func quad(a: Vector3, b: Vector3, d: Vector3, e: Vector3, up: Vector3, tone: Color) -> void:
		if (b - a).cross(d - a).dot(up) < 0.0:
			v.append_array([a, b, d, a, d, e])
		else:
			v.append_array([a, d, b, a, e, d])
		for i in 6:
			n.append(up)
			c.append(tone)
		_open = v.size()

	## A long block from p to q with its own heights at both ends.
	func wall(p: Vector2, q: Vector2, p0: float, q0: float, p1: float, q1: float, half: float, tone: Color, below := Color.TRANSPARENT) -> void:
		var side := (q - p).orthogonal().normalized() * half
		var sides := tone.darkened(0.1) if below.a == 0.0 else below
		var out := Vector3(side.x, 0, side.y)
		var a := Vector3(p.x, 0, p.y)
		var b := Vector3(q.x, 0, q.y)
		var ap := Vector3.UP * p0
		var at := Vector3.UP * p1
		var bp := Vector3.UP * q0
		var bt := Vector3.UP * q1
		quad(a + out + at, b + out + bt, b - out + bt, a - out + at, Vector3.UP, tone)
		var o := out.normalized()
		quad(a + out + at, b + out + bt, b + out + bp, a + out + ap, o, sides)
		quad(a - out + at, b - out + bt, b - out + bp, a - out + ap, -o, sides)
		var d := (b - a).normalized()
		quad(a + out + at, a - out + at, a - out + ap, a + out + ap, -d, sides)
		quad(b + out + bt, b - out + bt, b - out + bp, b + out + bp, d, sides)

	func post(at: Vector2, y0: float, y1: float, half: float, tone: Color) -> void:
		for d: Vector3 in [Vector3.RIGHT, Vector3.LEFT, Vector3.BACK, Vector3.FORWARD]:
			var m := Vector3(at.x, 0, at.y) + d * half
			var x := Vector3(d.z, 0, d.x) * half
			quad(m - x + Vector3.UP * y1, m + x + Vector3.UP * y1, m + x + Vector3.UP * y0, m - x + Vector3.UP * y0, d, tone)
		var o := Vector3(at.x, y1, at.y)
		quad(o + Vector3(-half, 0, -half), o + Vector3(half, 0, -half), o + Vector3(half, 0, half), o + Vector3(-half, 0, half), Vector3.UP, tone)

	func bar(a: Vector3, b: Vector3, half: float, tone: Color) -> void:
		var t := (b - a).normalized()
		var x := t.cross(Vector3.UP).normalized() * half
		var y := x.cross(t)
		for f: Vector3 in [x, -x]:
			quad(a + f + y, b + f + y, b + f - y, a + f - y, f.normalized(), tone)
		quad(a + x + y, b + x + y, b - x + y, a - x + y, Vector3.UP, tone)

	func arrays() -> Array:
		if v.is_empty():
			return []
		var a := []
		a.resize(Mesh.ARRAY_MAX)
		a[Mesh.ARRAY_VERTEX] = v
		a[Mesh.ARRAY_NORMAL] = n
		a[Mesh.ARRAY_COLOR] = c
		return a
