class_name Gardens extends RefCounted
## The strips between pavement and house, what stands in gardens, on playgrounds and on the meadows by the Rhine. Invented, but always the
## same at the same place, and never on a way: every spot is tested against all of them. build() runs on a worker, show() on the main thread.

const SIZE := ChunkBuilder.SIZE
## What can stand there: [half its length and width, how far off it is drawn, colours]
const THINGS := {
	"swing": [Vector2(2.2, 1.2), 210.0, ["ffffff"]], "slide": [Vector2(1.0, 2.6), 210.0, ["ffffff"]], "net_tower": [Vector2(2.6, 2.6), 260.0, ["ffffff"]],
	"climber": [Vector2(1.8, 0.9), 210.0, ["ffffff"]], "seesaw": [Vector2(1.8, 0.4), 160.0, ["ffffff"]], "rocker": [Vector2(0.4, 0.6), 130.0, ["ffffff"]],
	"sandbox": [Vector2(1.5, 1.5), 170.0, ["ffffff"]], "balance": [Vector2(2.5, 0.8), 160.0, ["ffffff"]], "hoop": [Vector2(1.0, 1.0), 210.0, ["ffffff"]],
	"table_tennis": [Vector2(0.9, 1.5), 170.0, ["ffffff"]],
	"shed": [Vector2(1.4, 1.3), 220.0, ["ffffff", "e6eeff", "dff0e2", "ffe6da"]], "greenhouse": [Vector2(1.0, 1.4), 200.0, ["ffffff"]], "trampoline": [Vector2(1.6, 1.6), 200.0, ["ffffff"]],
	"dryer": [Vector2(1.3, 1.3), 150.0, ["ffffff"]], "terrace": [Vector2(1.7, 1.6), 180.0, ["ffffff", "fff3d8", "e2f0ff"]], "beans": [Vector2(1.9, 0.6), 160.0, ["ffffff"]],
	"compost": [Vector2(1.1, 0.7), 140.0, ["ffffff"]], "sheep": [Vector2(0.4, 0.8), 330.0, ["ffffff", "f4eee2", "fffaf0"]],
	"flowers": [Vector2(0.35, 0.35), 95.0, ["f06a7a", "ffd24a", "f4f1ff", "c58af0", "ff9a4a"]], "roses": [Vector2(0.4, 0.4), 110.0, ["e8485e", "ff9db4", "fff2d8", "f0683c"]],
	"lavender": [Vector2(0.35, 0.35), 95.0, ["9a83e0"]], "ball": [Vector2(0.45, 0.45), 130.0, ["ffffff", "e6ffd8", "d8f0e0"]]}
const PLAY := ["swing", "slide", "sandbox", "net_tower", "rocker", "climber", "seesaw", "balance", "rocker"]
const HEDGES := ["4c9a48", "5da644", "3f8a4c", "6bab45", "7f9a3f"]
const STONES := ["cbbba4", "b9745c", "e8e2d6", "a9a7a2", "d9c9a8"]
const PLANKS := ["f3f1ea", "a87f55", "8f9a86", "c69a6a"]
const CALM := 7                    # living streets in Streets.kind
const CLEAR := 0.4                 # metres kept free beside every way

static var _meshes := {}
static var _stone: ShaderMaterial
static var _leafy: ShaderMaterial
static var _thing: ShaderMaterial
static var _bloom: ShaderMaterial

var net: Streets
var base: Vector2
var box: Rect2
var height: Callable               # (x, z) in the chunk -> metres
var kind: Callable                 # (x, z) in the chunk -> OsmLand.Kind
var walls: Array                   # [box, ring] of the houses
var paint: Image                   # the second picture of OsmLand.paint()
var taken: Array[PackedVector2Array] = []      # fences, walls and hedges that are there already
var stone := Shore.Solid.new()
var leafy := Shore.Solid.new()
var items := {}
var spots := PackedVector2Array()  # of everything put down, for tests


static func build(streets: Streets, at: Vector2, found: Dictionary, homes: Array, outlines: Array, stuffs: Image, standing: PackedVector2Array, ground: Callable, land: Callable, free: Callable) -> Dictionary:
	var start := Time.get_ticks_usec()
	var g := Gardens.new()
	g.net = streets
	g.base = at
	g.box = Rect2(at, Vector2.ONE * SIZE)
	g.height = ground
	g.kind = land
	g.walls = outlines
	g.paint = stuffs
	for p in standing:
		g.taken.append(PackedVector2Array([p, p + Vector2(0.01, 0.0)]))
	for list: String in ["fences", "hedges", "walls"]:
		for f: Array in found[list]:
			g.taken.append(PackedVector2Array([f[1], f[2]]))
	g._fronts(homes)
	g._backyards(homes, free)
	for a: Array in found.areas:
		if a.size() > 5 and a[5] is String:
			g._area(a, free)
	g._flock(found)
	return {stone = g.stone.arrays(), leafy = g.leafy.arrays(), items = g.items, spots = g.spots, usec = Time.get_ticks_usec() - start}


func _y(p: Vector2) -> float:
	var q := p - base
	return height.call(clampf(q.x, 0.0, SIZE), clampf(q.y, 0.0, SIZE))


func _land(p: Vector2) -> int:
	var q := (p - base).clamp(Vector2.ZERO, Vector2.ONE * (SIZE - 0.1))
	return kind.call(q.x, q.y)


func _green(p: Vector2) -> bool:
	return _land(p) in [OsmLand.Kind.GRASS, OsmLand.Kind.TOWN, OsmLand.Kind.OPEN]


## True on slabs: a paved front yard.
func _slabs(p: Vector2) -> bool:
	var q := ((p - base) * 2.0).clamp(Vector2.ZERO, Vector2.ONE * (OsmLand.PX - 1))
	return roundi(paint.get_pixelv(Vector2i(q)).r * 255.0) == OsmLand.Kind.HARD + 8 * OsmLand.Stuff.SLABS


## Metres from p to the edge of the nearest of these ways, footpaths too.
func _room(p: Vector2, ways: Array) -> float:
	var best := INF
	for s: int in ways:
		best = minf(best, p.distance_to(Geometry2D.get_closest_point_to_segment(p, net.flat(net.sa[s]), net.flat(net.sb[s]))) - net.width[net.sway[s]] / 20.0)
	return best


## Puts a thing down if it lies in this chunk.
func _stand(what: String, p: Vector2, turn: float, luck: int, size := 1.0, lift := 0.0) -> void:
	if not box.has_point(p):
		return
	var tones: Array = THINGS[what][2]
	var tone := Color(str(tones[luck % tones.size()]))
	var q := p - base
	var c := cos(turn) * size
	var n := sin(turn) * size
	items.get_or_add(what, PackedFloat32Array()).append_array([c, 0.0, n, q.x, 0.0, size, 0.0, _y(p) + lift, -n, 0.0, c, q.y, tone.r, tone.g, tone.b, 1.0])
	spots.append(p)


## True if a thing of this size can stand at p: nothing but lawn or `floor_is` below, no house, no way.
func _fits(what: String, p: Vector2, turn: float, room: float, floors: Array) -> bool:
	var half: Vector2 = THINGS[what][0]
	if net.room(p) < half.length() + room:
		return false
	var low := INF
	var top := -INF
	for k: Vector2 in [Vector2.ZERO, Vector2(1, 1), Vector2(-1, 1), Vector2(1, -1), Vector2(-1, -1)]:
		var q := p + (half * k).rotated(-turn)
		if _land(q) not in floors or Things.inside_house(q, walls) >= 0:
			return false
		var y := _y(q)
		low = minf(low, y)
		top = maxf(top, y)
	if top - low > 0.7:
		return false
	for t in taken:
		for i in range(1, t.size()):
			if Geometry2D.get_closest_point_to_segment(p, t[i - 1], t[i]).distance_to(p) < half.length():
				return false
	return true


# --- front gardens

func _fronts(homes: Array) -> void:
	var about: Array[Rect2] = []
	for h: Dictionary in homes:
		about.append(ChunkBuilder._box_of(h.ring))
	for s in net.inside(box.grow(14.0)):
		var way := net.sway[s]
		if net.kind[way] < 2 or net.kind[way] > 7 or net.has_flag(s, Streets.BRIDGE | Streets.TUNNEL):
			continue
		for left: bool in [true, false]:
			var walk := net.walk_l[way] if left else net.walk_r[way]
			if walk > 0 or net.kind[way] == CALM:      # where children play the gardens begin at the roadway
				_front(s, left, net.width[way] / 20.0 + (walk + (net.park_l[way] if left else net.park_r[way])) / 10.0 + (0.3 if walk > 0 else 0.6), homes, about)


## One side of a piece of street. Every metre looks across the pavement for the house behind it.
func _front(s: int, left: bool, off: float, homes: Array, about: Array[Rect2]) -> void:
	const DEEP := 13.0
	var a := net.flat(net.sa[s])
	var b := net.flat(net.sb[s])
	var t := (b - a).normalized()
	var n := t.orthogonal() * (1.0 if left else -1.0)
	var count := int(a.distance_to(b))
	var strip := Rect2(a + n * off, Vector2.ZERO).expand(b + n * off).expand(a + n * (off + DEEP)).expand(b + n * (off + DEEP))
	if count < 3 or not strip.intersects(box):
		return
	var deep := PackedFloat32Array()
	deep.resize(count)
	deep.fill(INF)
	var who := PackedInt32Array()
	who.resize(count)
	who.fill(-1)
	for h in homes.size():
		if not about[h].intersects(strip, true):
			continue
		var ring: PackedVector2Array = homes[h].ring
		for i in ring.size():
			var p := ring[i - 1] - a
			var q := ring[i] - a
			var u0 := p.dot(t)
			var u1 := q.dot(t)
			if absf(u1 - u0) < 0.01:
				continue
			var v0 := p.dot(n)
			var v1 := q.dot(n)
			for k in range(maxi(0, ceili(minf(u0, u1) - 0.5)), mini(count - 1, floori(maxf(u0, u1) - 0.5)) + 1):
				var v := lerpf(v0, v1, (k + 0.5 - u0) / (u1 - u0))
				if v > off - 1.0 and v < deep[k]:
					deep[k] = v
					who[k] = h
	var last := -1                 # the garden goes on beside the house, half way to the next one
	for k in count + 1:
		if k < count and who[k] < 0:
			continue
		var next := k if k < count else -1
		if k - last > 1 and k - last < 20 and (last >= 0 or next >= 0):
			for i in range(last + 1, mini(k, count)):
				var by := last if next < 0 or last >= 0 and i - last <= next - i else next
				if homes[who[by]].use == Houses.Use.HOME and deep[by] - off < DEEP - 1.0:
					who[i] = who[by]
					deep[i] = maxf(deep[by], off + 2.0)
		last = k
	var ways := Array(net.inside(strip.grow(2.0)))
	ways.erase(s)
	var near: Array[PackedVector2Array] = []
	for f in taken:
		if f.size() > 1 and strip.grow(1.0).intersects(Rect2(f[0], Vector2.ZERO).expand(f[-1]).grow(0.1)):
			near.append(f)
	var from := 0
	for k in count + 1:
		var good := false
		if k < count and who[k] >= 0 and (k == from or who[k] == who[from]) and deep[k] - off > 1.7 and deep[k] - off < DEEP - 1.0:
			var p := a + t * (k + 0.5) + n * off
			good = box.has_point(p) and _plot(p, n, homes[who[k]], deep[k] - off) and _room(p, ways) > CLEAR and not ChunkBuilder.on_a_street(net, p)
			for f in near:
				for i in range(1, f.size()):
					good = good and Geometry2D.get_closest_point_to_segment(p, f[i - 1], f[i]).distance_to(p) > 0.9
		if good:
			continue
		if k - from >= 2:
			_garden(a, t, n, off, from, k, deep, homes[who[from]], ways)
		from = k + (1 if k < count and (who[k] < 0 or who[k] == who[from]) else 0)
		if from == k and k < count:        # the next house begins here: this metre is looked at again
			var p := a + t * (k + 0.5) + n * off
			if not (deep[k] - off > 1.7 and deep[k] - off < DEEP - 1.0 and box.has_point(p) and _plot(p, n, homes[who[k]], deep[k] - off) and _room(p, ways) > CLEAR and not ChunkBuilder.on_a_street(net, p)):
				from = k + 1


## Whether the place at p, with a house that far behind it, can be a front garden: lawn, or on many plots a paved yard with a planted edge.
func _plot(p: Vector2, n: Vector2, h: Dictionary, room: float) -> bool:
	if h.use != Houses.Use.HOME and h.use != Houses.Use.FLATS:
		return false
	if _green(p + n * 0.7):
		return _green(p + n * minf(2.0, room - 0.4))
	return room > 2.2 and room < 8.0 and absi(hash(h.id)) / 3 % 100 < 64 and _slabs(p + n * 0.7) and _slabs(p + n * minf(1.6, room - 0.4))


## The garden before one house, from metre k0 to k1 of its street.
func _garden(a: Vector2, t: Vector2, n: Vector2, off: float, k0: int, k1: int, deep: PackedFloat32Array, h: Dictionary, ways: Array) -> void:
	var luck := absi(hash(h.id))
	var ring: PackedVector2Array = h.ring
	var middle := Vector2.ZERO
	for p in ring:
		middle += p / ring.size()
	var door := (middle - a).dot(t) + (luck / 7 % 5 - 2) * 0.9      # where the path to the door is
	var style := luck % 100
	var flats: bool = h.use == Houses.Use.FLATS
	if flats:
		style = 0 if style < 40 else 40 if style < 58 else 80 if style < 85 else 99
	var has_path := door > k0 - 0.5 and door < k1 + 0.5 and k1 - k0 > 3 and Things.inside_house(a + t * door + n * (deep[clampi(int(door), 0, deep.size() - 1)] + 0.6), walls) >= 0
	var paved := not _green(a + t * ((k0 + k1) / 2.0) + n * (off + 0.7))
	if paved and style >= 88: style = 20
	var lawn := paved and luck / 41 % 100 < 70      # the whole yard is a garden and not only its edge
	var parts := [[float(k0), float(k1)]]
	if has_path:
		door = clampf(door, k0 + 0.7, k1 - 0.7)
		parts = [[float(k0), door - 0.65], [door + 0.65, float(k1)]]
		var to := deep[clampi(int(door), 0, deep.size() - 1)]
		var steps := maxi(1, ceili((to - off) / 2.0))
		for i in steps if lawn or not paved else 0:
			var p := a + t * door + n * lerpf(off - 0.32, to, i / float(steps))
			var q := a + t * door + n * lerpf(off - 0.32, to, (i + 1.0) / steps)
			var side := t * 0.55
			var yp := _y(p) + (0.08 if lawn else 0.05)
			var yq := _y(q) + (0.08 if lawn else 0.05)
			stone.quad(_v(p - side, yp), _v(p + side, yp), _v(q + side, yq), _v(q - side, yq), Vector3.UP, Color("c9c3b8") if luck % 3 else Color("bfa594"))
	for part: Array in parts:
		if part[1] - part[0] > 0.4:
			var p := a + t * float(part[0]) + n * off
			var q := a + t * float(part[1]) + n * off
			_edging(p, q, style, luck, n)
			var bits := ceili(p.distance_to(q) / 2.0) if paved else 0      # a bed on the paving
			for i in bits:
				var u := p.lerp(q, i / float(bits))
				var v := p.lerp(q, (i + 1.0) / bits)
				if lawn:
					_lawn(u, v, n, minf(deep[clampi(int((u - a).dot(t)), 0, deep.size() - 1)], deep[clampi(int((v - a).dot(t) - 0.01), 0, deep.size() - 1)]) - off)
					continue
				stone.quad(_v(u, _y(u) + 0.05), _v(v, _y(v) + 0.05), _v(v + n * 1.05, _y(v + n) + 0.05), _v(u + n * 1.05, _y(u + n) + 0.05), Vector3.UP, Color("6f9f4c") if luck % 2 else Color("8a6f55"))
	var gap := 0.9 + luck / 11 % 3 * 0.35
	if not flats and luck / 13 % 100 < 62:      # flowers along the inside
		var what: String = ["flowers", "roses", "lavender", "flowers", "ball"][luck / 17 % 5]
		for part: Array in parts:
			var x: float = part[0] + 0.5
			while x < float(part[1]) - 0.3:
				var p := a + t * x + n * (off + 0.62)
				if (paved or _green(p)) and _room(p, ways) > 0.6 and Things.inside_house(p, walls) < 0:
					_stand(what, p, x * 2.4, luck / 19 + int(x) * (luck % 2), 0.85 + fposmod(x * 0.37 + luck % 10 * 0.1, 0.35))
				x += gap
	if has_path and luck / 23 % 3 == 0:         # two clipped balls at the door
		for side: float in [-0.95, 0.95]:
			var p := a + t * (door + side) + n * (deep[clampi(int(door), 0, deep.size() - 1)] - 0.6)
			if Things.inside_house(p, walls) < 0 and _room(p, ways) > 0.6: _stand("ball", p, 0.0, luck)


## Grass on slabs from u to v, `deep` metres towards the house.
func _lawn(u: Vector2, v: Vector2, n: Vector2, deep: float) -> void:
	var rows := maxi(1, ceili(deep / 2.0))
	for r in rows:
		var o := n * (deep * r / rows)
		var e := n * (deep * (r + 1) / rows)
		stone.quad(_v(u + o, _y(u + o) + 0.05), _v(v + o, _y(v + o) + 0.05), _v(v + e, _y(v + e) + 0.05), _v(u + e, _y(u + e) + 0.05), Vector3.UP, Color("7cc653"))


func _v(p: Vector2, y: float) -> Vector3:
	return Vector3(p.x - base.x, y, p.y - base.y)


## What closes a garden towards the pavement.
func _edging(p: Vector2, q: Vector2, style: int, luck: int, inwards: Vector2) -> void:
	spots.append_array([p, q])
	var long := p.distance_to(q)
	if style < 36:                 # a hedge
		var tall := 0.85 + luck / 3 % 5 * 0.12
		_leaves(p + inwards * 0.12, q + inwards * 0.12, 0.0, tall, 0.25, Color(str(HEDGES[luck / 5 % HEDGES.size()])))
	elif style < 58:               # a low wall
		var tall := 0.42 + luck / 3 % 4 * 0.09
		var tone := Color(str(STONES[luck / 5 % STONES.size()]))
		stone.wall(p - base, q - base, _y(p) - 0.3, _y(q) - 0.3, _y(p) + tall, _y(q) + tall, 0.12, tone)
		stone.wall(p - base, q - base, _y(p) + tall, _y(q) + tall, _y(p) + tall + 0.06, _y(q) + tall + 0.06, 0.16, tone.lightened(0.25))
		if luck / 29 % 2 == 0: _leaves(p + inwards * 0.42, q + inwards * 0.42, 0.0, tall + 0.4, 0.2, Color(str(HEDGES[luck / 31 % HEDGES.size()])))
	elif style < 74:               # pales
		var tone := Color(str(PLANKS[luck / 5 % PLANKS.size()]))
		var d := (q - p) / long
		for y: float in [0.28, 0.66]:
			stone.wall(p - base, q - base, _y(p) + y, _y(q) + y, _y(p) + y + 0.07, _y(q) + y + 0.07, 0.02, tone.darkened(0.08))
		var count := int(long / 0.17)
		for i in count + 1:
			var m := p + d * (i * long / maxi(count, 1))
			var y := _y(m)
			var tall := 0.88 + (0.06 if i % 2 else 0.0)
			var side := d * 0.045
			for s: float in [-1.0, 1.0]:
				var out := inwards * 0.035 * s
				stone.quad(_v(m - side + out, y + 0.08), _v(m + side + out, y + 0.08), _v(m + side + out, y + tall), _v(m - side + out, y + tall), Vector3(out.x, 0, out.y).normalized(), tone)
	elif style < 88:               # iron on a foot of stone, some grown over
		var iron := Color("3d4a4a")
		stone.wall(p - base, q - base, _y(p) - 0.3, _y(q) - 0.3, _y(p) + 0.22, _y(q) + 0.22, 0.10, Color(str(STONES[luck / 5 % STONES.size()])))
		for y: float in [0.32, 1.02]:
			stone.bar(_v(p, _y(p) + y), _v(q, _y(q) + y), 0.02, iron)
		var count := int(long / 0.24)
		for i in count + 1:
			var m := p.lerp(q, i / float(maxi(count, 1)))
			var y := _y(m)
			var side := (q - p) / long * 0.013
			for s: float in [-1.0, 1.0]:
				stone.quad(_v(m - side, y + 0.2), _v(m + side, y + 0.2), _v(m + side, y + 1.12), _v(m - side, y + 1.12), Vector3(inwards.x, 0, inwards.y) * s, iron)
		if luck / 29 % 5 < 3: _leaves(p, q, 0.15, 1.08, 0.10, Color("3c7a42"), 0.35)      # ivy


## Leaves in the shape of a wall, a little uneven along the top.
func _leaves(p: Vector2, q: Vector2, foot: float, tall: float, half: float, tone: Color, wild := 0.05) -> void:
	var parts := maxi(1, roundi(p.distance_to(q) / 1.1))
	var top := func(m: Vector2) -> float: return tall - wild * (absi(hash(Vector2i(m * 3.0))) % 100) * 0.01
	for i in parts:
		var a := p.lerp(q, i / float(parts))
		var b := p.lerp(q, (i + 1.0) / parts)
		leafy.wall(a - base, b - base, _y(a) + foot - (0.2 if foot == 0.0 else 0.0), _y(b) + foot - (0.2 if foot == 0.0 else 0.0), _y(a) + float(top.call(a)), _y(b) + float(top.call(b)), half, tone)


# --- behind the houses

func _backyards(homes: Array, free: Callable) -> void:
	for h: Dictionary in homes:
		if h.use != Houses.Use.HOME and h.use != Houses.Use.FLATS:
			continue
		var luck := absi(hash(h.id))
		if luck / 41 % 100 > (58 if h.use == Houses.Use.HOME else 25):
			continue
		var ring: PackedVector2Array = h.ring
		var middle := Vector2.ZERO
		var edge := Vector2.RIGHT
		for i in ring.size():
			middle += ring[i] / ring.size()
			if ring[i].distance_squared_to(ring[i - 1]) > edge.length_squared():
				edge = ring[i] - ring[i - 1]
		if not box.has_point(middle):
			continue
		var rng := RandomNumberGenerator.new()
		rng.seed = luck
		var reach := sqrt(maxf(ChunkBuilder.size_of(ring), -ChunkBuilder.size_of(ring))) * 0.5
		var list: Array = ["trampoline", "shed", "dryer", "terrace", "swing", "greenhouse", "sandbox", "terrace", "shed", "beans"] if h.use == Houses.Use.HOME else ["dryer", "sandbox", "dryer"]
		var more := 1 + int(rng.randf() < 0.35)
		for i in 7:
			var p := middle + Vector2.from_angle(rng.randf() * TAU) * (reach + rng.randf_range(3.0, 9.0))
			var what: String = list[rng.randi() % list.size()]
			var turn := -edge.angle() + (rng.randi() % 4) * PI / 2.0
			if box.has_point(p) and _green(p) and _apart(p, 3.6) and _fits(what, p, turn, 1.2, [OsmLand.Kind.GRASS, OsmLand.Kind.TOWN, OsmLand.Kind.OPEN]) and not free.call(p):
				_stand(what, p, turn, luck)
				more -= 1
				if more == 0: break


func _apart(p: Vector2, metres: float) -> bool:
	for q in spots:
		if q.distance_squared_to(p) < metres * metres:
			return false
	return true


# --- playgrounds, courts, allotments

## A mapped area with a use of its own: [id, order, colour, kind, rings, use].
func _area(a: Array, free: Callable) -> void:
	var ring: PackedVector2Array = a[4][0]
	var around := ChunkBuilder._box_of(ring)
	if not around.intersects(box):
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(a[0])
	var size := absf(ChunkBuilder.size_of(ring))
	var long := Vector2.RIGHT
	for i in range(1, ring.size()):
		if ring[i].distance_squared_to(ring[i - 1]) > long.length_squared(): long = ring[i] - ring[i - 1]
	var floors: Array = [OsmLand.Kind.HARD, OsmLand.Kind.SAND, OsmLand.Kind.GRASS, OsmLand.Kind.TOWN, OsmLand.Kind.OPEN]
	match str(a[5]):
		"playground":
			var chosen := PackedVector2Array()
			var want := clampi(int(size / 80.0), 2, 14)
			for i in want * 7:         # the same choice in every chunk it touches
				var p := around.position + Vector2(rng.randf(), rng.randf()) * around.size
				var turn := rng.randf() * TAU
				var what: String = PLAY[chosen.size() % PLAY.size()]
				if not Geometry2D.is_point_in_polygon(p, ring) or _rim(p, ring) < 2.6 or net.room(p) < 3.6:
					continue
				if Array(chosen).any(func(q: Vector2) -> bool: return q.distance_to(p) < 5.6):
					continue
				chosen.append(p)
				if box.has_point(p) and _fits(what, p, turn, 0.8, floors) and not free.call(p): _stand(what, p, turn, 0)
				if chosen.size() >= want: break
		"hoop":
			var d := long.normalized()
			var half := Vector2.ZERO
			var middle := around.get_center()
			for p in ring:
				half = Vector2(maxf(half.x, absf((p - middle).dot(d))), maxf(half.y, absf((p - middle).cross(d))))
			if half.x < half.y:
				d = d.orthogonal()
				half = Vector2(half.y, half.x)
			for s: float in [-1.0, 1.0]:
				var p := middle + d * s * (half.x - 1.2)
				if box.has_point(p) and half.x > 4.0 and _fits("hoop", p, 0.0, 0.8, floors): _stand("hoop", p, atan2(-d.x * s, -d.y * s), 0)
		"table_tennis":
			var p := around.get_center()
			if box.has_point(p) and _fits("table_tennis", p, 0.0, 0.8, floors): _stand("table_tennis", p, atan2(long.x, long.y), 0)
		"allotments":
			var here := around.intersection(box)
			rng.seed = hash([a[0], Vector2i(base)])
			for i in int(here.get_area() / 420.0):
				var p := here.position + Vector2(rng.randf(), rng.randf()) * here.size
				var what: String = ["beans", "greenhouse", "compost", "terrace", "beans", "shed", "compost"][rng.randi() % 7]
				var turn := atan2(long.x, long.y) + rng.randi() % 2 * PI / 2.0
				if _apart(p, 5.0) and Geometry2D.is_point_in_polygon(p, ring) and _fits(what, p, turn, 1.0, [OsmLand.Kind.GRASS]) and not free.call(p): _stand(what, p, turn, rng.randi() % 9)


static func _rim(p: Vector2, ring: PackedVector2Array) -> float:
	var best := INF
	for i in ring.size():
		best = minf(best, Geometry2D.get_closest_point_to_segment(p, ring[i - 1], ring[i]).distance_to(p))
	return best


# --- the meadows by the Rhine

## Here and there a flock of sheep behind a net on thin posts.
func _flock(found: Dictionary) -> void:
	var middle := box.get_center()
	if absi(hash(Vector2i(base))) % 7 != 0 or not Flora.by_the_rhine(middle, 620.0) or not found.areas.any(func(a: Array) -> bool: return a.size() > 5 and a[5] is String and a[5] == "meadow" and Geometry2D.is_point_in_polygon(middle, a[4][0])):
		return
	var half := Vector2(21, 15)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(base)
	var turn := rng.randf() * PI
	var ways := Array(net.inside(Rect2(middle, Vector2.ZERO).grow(36.0)))
	var corners := PackedVector2Array()
	for k: Vector2 in [Vector2(1, 1), Vector2(-1, 1), Vector2(-1, -1), Vector2(1, -1)]:
		corners.append(middle + (half * k).rotated(turn))
	for i in 4:
		for part in 8:
			var p := corners[i - 1].lerp(corners[i], part / 8.0)
			if _room(p, ways) < 3.0 or not _green(p) or absf(_y(p) - _y(middle)) > 2.5:
				return
	for i in 4:
		var n := roundi(corners[i - 1].distance_to(corners[i]) / 3.0)
		for k in n:
			var p := corners[i - 1].lerp(corners[i], k / float(n))
			var q := corners[i - 1].lerp(corners[i], (k + 1.0) / n)
			stone.post(p - base, _y(p) - 0.2, _y(p) + 1.05, 0.025, Color("f2f2ee"))
			for y: float in [0.12, 0.36, 0.6, 0.9]:
				stone.bar(_v(p, _y(p) + y), _v(q, _y(q) + y), 0.012, Color("ef8a3a") if y != 0.9 else Color("f2f2ee"))
	for i in 24:
		var p := middle + (half * Vector2(rng.randf_range(-0.85, 0.85), rng.randf_range(-0.85, 0.85))).rotated(turn)
		if _apart(p, 1.5): _stand("sheep", p, rng.randf() * TAU, rng.randi() % 3, rng.randf_range(0.85, 1.1) if i % 5 else 0.6)


# --- on the main thread

static func show(node: Node3D, data: Dictionary) -> void:
	if _stone == null:
		_stone = Cyclist.cel(Color.WHITE, 0, 0)
		_leafy = Cyclist.cel(Color.WHITE, 0, 0)
		_thing = Cyclist.cel(Color.WHITE, 0, 1.4)
		_bloom = Cyclist.cel(Color.WHITE, 0, 0)
		for m: ShaderMaterial in [_stone, _leafy, _thing, _bloom]:
			m.set_shader_parameter("vertex_colors", true)
			m.set_shader_parameter("kind", 5 if m != _bloom else 4)
		_leafy.set_shader_parameter("leafy", 1.1)
		_leafy.set_shader_parameter("sunny", 0.7)
	for x: Array in [[data.stone, _stone, 190.0], [data.leafy, _leafy, 260.0]]:
		if (x[0] as Array).is_empty():
			continue
		var mesh := ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, x[0])
		var i := MeshInstance3D.new()
		i.mesh = mesh
		i.material_override = x[1]
		i.visibility_range_end = x[2]
		node.add_child(i)
	for what: String in data.items:
		if not _meshes.has(what):
			_meshes[what] = GardenModels.make(what)
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = true
		mm.mesh = _meshes[what]
		var buf: PackedFloat32Array = data.items[what]
		mm.instance_count = buf.size() / 16
		mm.buffer = buf
		var i := MultiMeshInstance3D.new()
		i.multimesh = mm
		var plant: bool = what in ["flowers", "roses", "lavender"]
		i.material_override = _bloom if plant else _thing
		i.visibility_range_end = THINGS[what][1]
		if plant: i.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		node.add_child(i)
