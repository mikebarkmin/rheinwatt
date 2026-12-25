class_name Horizon extends Node3D
## What can be seen beyond the detailed land: the ground of the whole city as one coarse mesh, its houses and its
## trees, a square of 512 m at a time. Up to CLEAR metres away houses have their measured roofs and gables, small ones
## included, further out only the larger ones as blocks. Windows are drawn by shaders/far.gdshader. Colours are chosen
## as in Houses, so that a house does not change when one comes near. Everything is made on worker threads.

const BUILDING_DISTANCE := 400.0  # inside the detailed chunks even with the overview camera behind the rider
const TILE := 512.0
const REACH := 2300.0              # metres to the middle of a square
const CLEAR := 1350.0
const GRID := 64.0
const CORNER := Vector2(-13312, -14336)     # see tools/build_overview.py
const SPAN := Vector2(29696, 21504)
const JOBS := 2
const TREES := "res://city/map/far_trees.bin"
enum Panes {NONE, SMALL, TALL, BAND, GLASS, CHURCH}

var city: Variant
var _blocks := {}                  # Vector2i -> node; null -> the ground
var _full := {}                    # Vector2i -> whether it was made with roofs
var _jobs := {}                    # key -> [task, holder, full]
var _ground_mat := ShaderMaterial.new()
var _block_mat := ShaderMaterial.new()
var _tree_mat := ShaderMaterial.new()
var _tree := _make_tree()
var _woods := {}                   # Vector2i -> [first tree, count]
var _spots := PackedByteArray()


func _init(measured: Variant) -> void:
	city = measured
	for m: ShaderMaterial in [_ground_mat, _block_mat, _tree_mat]:
		m.shader = preload("res://shaders/far.gdshader")
	_block_mat.set_shader_parameter("near", BUILDING_DISTANCE)
	_ground_mat.set_shader_parameter("ground", true)
	_tree_mat.set_shader_parameter("trees", true)
	var f := FileAccess.open(TREES, FileAccess.READ)
	if f:
		for i in f.get_32():
			var k := f.get_buffer(16).to_int32_array()
			_woods[Vector2i(k[0], k[1])] = [k[2], k[3]]
		_spots = f.get_buffer(f.get_length() - f.get_position())


## From how many metres on its houses show.
func set_near(metres: float) -> void:
	_block_mat.set_shader_parameter("near", metres)


func stop() -> void:
	for k in _jobs:
		WorkerThreadPool.wait_for_task_completion(_jobs[k][0])
	_jobs.clear()


func is_idle() -> bool:
	return _jobs.is_empty()


## Call every frame with the rider's place in city metres.
func update(p: Vector2) -> void:
	for key in _jobs:
		if WorkerThreadPool.is_task_completed(_jobs[key][0]):
			var job: Array = _jobs[key]
			_jobs.erase(key)
			WorkerThreadPool.wait_for_task_completion(job[0])
			_show(key, job[1], job[2])
			return                 # one a frame, to avoid stutter
	if _jobs.size() >= JOBS:
		return
	if not _blocks.has(null) and not _jobs.has(null):
		var out := [null, null]
		_jobs[null] = [WorkerThreadPool.add_task(func(): _make_ground(out)), out, true]
		return
	var best: Variant = null
	var least := REACH
	var mid := Vector2i((p / TILE).floor())
	for x in range(mid.x - 5, mid.x + 6):
		for y in range(mid.y - 5, mid.y + 6):
			var k := Vector2i(x, y)
			var far := p.distance_to((Vector2(k) + Vector2(0.5, 0.5)) * TILE)
			if far < least and not _jobs.has(k) and (not _blocks.has(k) or far < CLEAR and not _full[k]):
				least = far
				best = k
	if best != null:
		var out := [null, null]
		var full := least < CLEAR + 150.0
		_jobs[best] = [WorkerThreadPool.add_task(func(): _make_square(best, full, out)), out, full]
	for k in _blocks.keys():
		if k != null and p.distance_to((Vector2(k) + Vector2(0.5, 0.5)) * TILE) > REACH + 400.0:
			_blocks[k].queue_free()
			_blocks.erase(k)
			_full.erase(k)
			return


func _show(key: Variant, got: Array, full: bool) -> void:
	var node := MeshInstance3D.new()
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if got[0].size() > 0:
		var mesh := ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, got[0])
		node.mesh = mesh
	node.material_override = _ground_mat if key == null else _block_mat
	if key == null:
		_ground_mat.set_shader_parameter("overview", ImageTexture.create_from_image(got[1]))
	elif got[1].size() > 0:
		var many := MultiMesh.new()
		many.transform_format = MultiMesh.TRANSFORM_3D
		many.use_colors = true
		many.mesh = _tree
		many.instance_count = got[1].size() / 16
		many.buffer = got[1]
		var trees := MultiMeshInstance3D.new()
		trees.multimesh = many
		trees.material_override = _tree_mat
		trees.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		node.add_child(trees)
	add_child(node)
	if _blocks.has(key):
		_blocks[key].queue_free()
	_blocks[key] = node
	_full[key] = full


func _make_ground(out: Array) -> void:
	var w := int(SPAN.x / GRID) + 1
	var h := int(SPAN.y / GRID) + 1
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var uv := PackedVector2Array()
	var idx := PackedInt32Array()
	v.resize(w * h)
	# column blocks of one tile keep the few loaded ground tiles in use
	for x0 in range(0, w, 16):
		for y in h:
			for x in range(x0, mini(x0 + 16, w)):
				var p := CORNER + Vector2(x, y) * GRID
				var q := p.clamp(city.box.position + Vector2.ONE, city.box.end - Vector2.ONE)
				v[y * w + x] = Vector3(p.x, city.height(q) - 1.2, p.y)
	for y in h:
		for x in w:
			n.append(Vector3.UP)
			uv.append(Vector2(x, y) * GRID / SPAN)
			if x < w - 1 and y < h - 1:
				var o := y * w + x
				idx.append_array([o, o + 1, o + w + 1, o, o + w + 1, o + w])
	out[1] = Image.new()
	out[1].load_png_from_buffer(FileAccess.get_file_as_bytes("res://city/map/overview.png"))
	out[1].generate_mipmaps()
	out[0] = _arrays(v, n, idx)
	out[0][Mesh.ARRAY_TEX_UV] = uv


## out = [arrays of the houses, buffer of the trees]
func _make_square(key: Vector2i, full: bool, out: Array) -> void:
	var s := Mason.new()
	var plots: Array = Streets.landmarks()[0]
	for h in city.houses(Rect2(Vector2(key) * TILE, Vector2.ONE * TILE)):
		if h.tall < (4.5 if full else 10.0) or City.is_pylon(h):
			continue
		var box := Rect2(h.ring[0], Vector2.ZERO)
		for p in h.ring:
			box = box.expand(p)
		if box.size.x * box.size.y < (36.0 if full else 130.0) or plots.any(func(l): return l[0].has_point(box.get_center()) and Geometry2D.is_point_in_polygon(box.get_center(), l[1])):
			continue
		if full:
			s.house(h)
		else:
			s.block(h)
	out[0] = [] if s.v.is_empty() else _arrays(s.v, s.n, s.i)
	if not s.v.is_empty():
		out[0][Mesh.ARRAY_COLOR] = s.c
		out[0][Mesh.ARRAY_TEX_UV] = s.uv
	out[1] = _plant(key, full)


func _plant(key: Vector2i, full: bool) -> PackedFloat32Array:
	var buf := PackedFloat32Array()
	var put := func(p: Vector2, wide: float, tall: float, luck: float, fir := false) -> void:
		var turn := luck * 40.0
		var c := Color("35a85a").lerp(Color("5cbf45"), fposmod(luck * 7.0, 1.0)) if not fir else Color("1f8a66")
		buf.append_array([cos(turn) * wide, 0, sin(turn) * wide, p.x, 0, tall, 0, city.height(p) - 0.3, -sin(turn) * wide, 0, cos(turn) * wide, p.y, c.r, c.g, c.b, 0.5 if fir else 1.0])      # firs stay green
	# the city's own list of trees, where there is one: [position, height, crown, kind]
	var streets: Variant = Streets.shared()
	var measured: Array = streets.trees_in(Rect2(Vector2(key) * TILE, Vector2.ONE * TILE)) if full and streets and streets.has_method("trees_in") else []
	var step := maxi(1, ceili(measured.size() / 450.0))
	for k in range(0, measured.size(), step):
		var t: Array = measured[k]
		put.call(t[0], clampf(t[2] / 6.0, 0.5, 2.6), clampf(t[1] / 7.5, 0.5, 3.6), fposmod(k * 0.618034, 1.0), t[3] == 2)
	# Keep a sparse sample in the distance. Use the same positions as the detailed land.
	if full and city is City:
		var box := Rect2(Vector2(key) * TILE, Vector2.ONE * TILE)
		var lo := Vector2i((box.position / ChunkBuilder.SIZE).floor())
		var hi := Vector2i((box.end / ChunkBuilder.SIZE).ceil())
		for x in range(lo.x, hi.x):
			for z in range(lo.y, hi.y):
				var data: PackedByteArray = city.gardens(Vector2i(x, z))
				for i in range(0, data.size(), 3):
					var p := Vector2(x, z) * ChunkBuilder.SIZE + Vector2(data[i], data[i + 1])
					if not box.has_point(p) or hash(p) % 4 != 0:
						continue
					var luck := float(hash(p) % 997) / 997.0
					var s := (1.3 if data[i + 2] in [2, 6] else 0.7 if data[i + 2] == 7 else 1.0) * (1.0 + luck * 0.55)
					put.call(p, s * (1.15 if data[i + 2] == 6 else 1.0), s, luck)
	if not _woods.has(key):
		return buf
	var from: int = _woods[key][0]
	var count := mini(_woods[key][1], 500) if full else mini(_woods[key][1] / 2, 200)
	for k in range(from, from + count):
		var x := _spots.decode_u16(k * 4)
		if x % 2 == 0 and not measured.is_empty():
			continue
		var luck := fposmod(k * 0.618034, 1.0)
		var s := lerpf(0.85, 1.25, luck) * (1.0 if full else 1.3)
		put.call((Vector2(key) + Vector2(x, _spots.decode_u16(k * 4 + 2)) / 65536.0) * TILE, s * (1.25 if x % 2 else 1.0), s * (2.3 if x % 2 else 1.0), luck)      # woods are tall, see ChunkBuilder
	return buf


## 31 triangles in the size of a broad tree in Flora.
static func _make_tree() -> ArrayMesh:
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var c := PackedColorArray()
	var idx := PackedInt32Array()
	for k in 3:
		var a := Vector2.from_angle(k * TAU / 3)
		for y: float in [0.0, 3.4]:
			v.append(Vector3(a.x * 0.3, y, a.y * 0.3))
			n.append(Vector3(a.x, 0, a.y))
			c.append(Color(0.9, 0.42, 0.55))
		var j := (k + 1) % 3
		idx.append_array([k * 2, j * 2, j * 2 + 1, k * 2, j * 2 + 1, k * 2 + 1])
	var o := v.size()
	for r: Array in [[1.7, 2.7], [3.0, 4.4], [2.3, 6.3]]:
		for k in 5:
			var a := Vector2.from_angle((k + r[1]) * TAU / 5)
			v.append(Vector3(a.x * r[0], r[1], a.y * r[0]))
			n.append((v[-1] - Vector3(0, 4.4, 0)).normalized())
			c.append(Color.WHITE)
	v.append(Vector3(0, 7.5, 0))
	n.append(Vector3.UP)
	c.append(Color.WHITE)
	for k in 5:
		var j := (k + 1) % 5
		for ring in 2:
			var b := o + ring * 5
			idx.append_array([b + k, b + j, b + j + 5, b + k, b + j + 5, b + k + 5])
		idx.append_array([o + 10 + k, o + 10 + j, o + 15])
	var a := _arrays(v, n, idx)
	a[Mesh.ARRAY_COLOR] = c
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	return m


## Puts houses together.
class Mason:
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var c := PackedColorArray()
	var uv := PackedVector2Array()
	var i := PackedInt32Array()

	## The surveyed walls as [points, outwards, along, start, width, lowest, highest, eave, windowless].
	static func measure(h: Dictionary) -> Array:
		var walls := []
		for j in h.walls.size():
			var w: PackedVector3Array = h.walls[j]
			if w.size() < 3: continue
			var up := Vector3.ZERO
			for k in w.size(): up += (w[k] - w[0]).cross(w[(k + 1) % w.size()] - w[0])
			var out := Vector2(up.x, up.z)
			if out.length() < 0.1: continue
			out = out.normalized()
			var d := Vector2(-out.y, out.x)
			var u0 := INF
			var u1 := -INF
			var y0 := INF
			var y1 := -INF
			for p in w:
				var u := Vector2(p.x, p.z).dot(d)
				u0 = minf(u0, u)
				u1 = maxf(u1, u)
				y0 = minf(y0, p.y)
				y1 = maxf(y1, p.y)
			var low := y1
			for p in w:
				if p.y > y0 + 0.3: low = minf(low, p.y)
			walls.append([w, out, d, u0, u1 - u0, y0, y1, low, h.blind[j] == 1])
		return walls

	## Walls and roof as surveyed.
	func house(h: Dictionary) -> void:
		var walls := measure(h)
		var look := Horizon.dress(h, walls)
		for k in walls.size():
			var w: Array = walls[k]
			if w[4] * (w[6] - w[5]) < 3.0: continue
			var kind: int = Panes.NONE if w[4] < 2.2 or w[8] else look.panes
			wall(w[0], w[1], w[2], w[3], maxf(1.0, roundf(w[4] / look.bay)) / w[4], h.base, look.storey, Color(look.paint, kind / 15.0))
		var r: PackedVector3Array = h.roof
		for k in range(0, r.size() - 2, 3):
			var up := (r[k + 1] - r[k]).cross(r[k + 2] - r[k])
			if absf(up.y) < 0.5: continue        # slivers
			up = up.normalized() * signf(up.y)
			var tone: Color = look.tiles
			if up.y > 0.97 and tone.v < 0.7: tone = Houses.GRAVEL[h.id % 3]
			for j in 3:
				i.append(v.size())
				v.append(r[k + j])
				n.append(up)
				c.append(Color(tone, 0.0))
				uv.append(Vector2.ZERO)

	func wall(pts: PackedVector3Array, out: Vector2, d: Vector2, u0: float, per: float, base: float, storey: float, tone: Color) -> void:
		var o := v.size()
		var flat := PackedVector2Array()
		for p in pts:
			var y := p.y if p.y > base + 1.0 else p.y - 2.0
			var u := Vector2(p.x, p.z).dot(d) - u0
			flat.append(Vector2(u, y))
			v.append(Vector3(p.x, y, p.z))
			n.append(Vector3(out.x, 0, out.y))
			c.append(tone)
			uv.append(Vector2(u * per, (y - base) / storey))
		if pts.size() == 4:
			i.append_array([o, o + 1, o + 2, o, o + 2, o + 3])
		else:
			for k in Geometry2D.triangulate_polygon(flat): i.append(o + k)

	## The outline drawn up, with a flat top.
	func block(h: Dictionary) -> void:
		var ring: PackedVector2Array = h.ring
		if ring.size() > 8:            # corners nobody sees from this far
			var few := PackedVector2Array()
			for k in ring.size():
				if ring[k].distance_to(Geometry2D.get_closest_point_to_segment(ring[k], ring[k - 1], ring[(k + 1) % ring.size()])) > 1.2:
					few.append(ring[k])
			if few.size() > 3:
				ring = few
		var low := INF
		for p: Vector3 in h.roof: low = minf(low, p.y)
		var look := Horizon.dress(h, [], maxf(low - h.base, 3.0))
		var top: float = h.base + h.tall * (0.97 if h.tall > 19.0 else 0.85)
		var turn := 1.0 if Geometry2D.is_polygon_clockwise(ring) else -1.0
		for k in ring.size():
			var a := ring[k]
			var b := ring[(k + 1) % ring.size()]
			var out := (b - a).orthogonal().normalized() * turn
			var d := (b - a).normalized()
			var long := a.distance_to(b)
			wall(PackedVector3Array([Vector3(a.x, h.base, a.y), Vector3(b.x, h.base, b.y), Vector3(b.x, top, b.y), Vector3(a.x, top, a.y)]), -out, d, a.dot(d),
				maxf(1.0, roundf(long / look.bay)) / maxf(long, 0.1), h.base, look.storey, Color(look.paint, look.panes / 15.0))
		var o := v.size()
		var tone: Color = Houses.GRAVEL[h.id % 3] if h.tall > 19.0 else look.tiles
		for p in ring:
			v.append(Vector3(p.x, top, p.y))
			n.append(Vector3.UP)
			c.append(Color(tone, 0.0))
			uv.append(Vector2.ZERO)
		for k in Geometry2D.triangulate_polygon(ring):
			i.append(o + k)


## What Houses knows about single houses, if it does: id -> [look, paint, trim, traits, tiles].
static func _facts() -> Dictionary:
	var houses: GDScript = Houses
	return houses.call("facts") if houses.has_method("facts") else {}


## Paint, roof, storeys and windows of a house, decided the way Houses._dress does. `walls` from Mason.measure, or none
## and the height of the eaves.
static func dress(h: Dictionary, walls: Array, eave := 0.0) -> Dictionary:
	var id: int = h.id
	var known: Array = Houses.looks(id)
	var like: int = known[2]
	var fact: Array = _facts().get(id, _facts().get(like, []))          # somebody has looked at this one
	if known[0] in [Houses.Look.TANK, Houses.Look.HALL] or known[0] == 0 and fact.is_empty() and h.get("industry", "") != "":
		var finish := Houses.industrial(h, known[0])
		if not fact.is_empty() and finish.look != Houses.Look.TANK: finish.paint = fact[1]
		finish.merge({panes = Panes.NONE, bay = 4.0, storey = 4.0})
		return finish
	var area := 0.0
	var tight := 0
	var ring: PackedVector2Array = h.ring
	for k in ring.size():
		var p := ring[k]
		var q := ring[(k + 1) % ring.size()]
		area += (p - ring[0]).cross(q - ring[0]) / 2.0
		if p.distance_squared_to(q) > 9.0:       # no wall in the survey: the neighbour stands there
			var m := (p + q) / 2.0
			if not walls.any(func(w): return absf((Vector2(w[0][0].x, w[0][0].z) - m).dot(w[1])) < 0.3 and m.dot(w[2]) > w[3] - 0.3 and m.dot(w[2]) < w[3] + w[4] + 0.3):
				tight += 1
	area = absf(area)
	if walls.is_empty(): tight = 0
	for w: Array in walls:
		if w[4] > 2.0: eave = maxf(eave, w[7] - h.base)
	if eave == 0.0: eave = maxf(h.tall, 2.5)
	var look := Houses.style(h.use, h.get("code", 0), eave, h.tall, area, tight, known)
	var taken := look
	if like != id and look == Houses.Look.BOX:
		taken = Houses.looks(like)[0]
		if taken in [0, Houses.Look.BOX]: taken = Houses.Look.POSTWAR
	var brick: bool = Houses.pick(like, 3, 100) < int(Houses.BRICK_SHARE.get(taken, 0))
	var paints: Array = Houses.BRICKS if brick else Houses.PAINT.get(taken, Houses.PAINT[Houses.Look.WORKS])
	var paint: Color = paints[Houses.pick(like, 4, paints.size())]
	if Houses.pick(like, 5, 2): paint = paint.lightened(0.05)
	var steep := false
	var r: PackedVector3Array = h.roof
	for k in range(0, r.size() - 2, 3):
		var up := (r[k + 1] - r[k]).cross(r[k + 2] - r[k]).normalized()
		if absf(up.y) < 0.95:
			steep = true
			break
	var covers: Array = Houses.GRAVEL if not steep else Houses.SLATE if look == Houses.Look.GRAND or look == Houses.Look.CHURCH else Houses.PAINT[Houses.Look.WORKS] if look == Houses.Look.WORKS else Houses.TILE
	var tiles: Color = covers[Houses.pick(like, 6, covers.size())]
	if not fact.is_empty():
		if known[0] == 0: look = fact[0]
		paint = fact[1]
		if steep and fact[4].a > 0.0: tiles = fact[4]
	var normal: float = Houses.STOREY.get(look, 5.0)
	var panes: int = Panes.SMALL
	var bay := 3.0
	match look:
		Houses.Look.GRAND:
			panes = Panes.TALL
			bay = 2.5
		Houses.Look.DECKS, Houses.Look.RIBBON, Houses.Look.SCHOOL, Houses.Look.HOSPITAL:
			panes = Panes.BAND
			bay = 3.6
		Houses.Look.CURTAIN: panes = Panes.GLASS
		Houses.Look.CHURCH:
			panes = Panes.CHURCH
			bay = 5.0
		Houses.Look.WORKS, Houses.Look.GARAGE, Houses.Look.BOX, Houses.Look.HUT, Houses.Look.PAVILION, Houses.Look.GLASS_WALL: panes = Panes.NONE
	var floors: int = fact[5] if fact.size() > 5 and like == id else known[1]
	var counted := floors > 0 and look != Houses.Look.CHURCH and eave / floors > 2.2 and eave / floors < 4.8
	return {look = look, paint = paint, tiles = tiles, panes = panes, bay = bay,
		storey = eave / floors if counted else 12.6 if look == Houses.Look.CHURCH else clampf(eave / maxf(roundf(eave / normal), 1.0), 2.2, 12.6)}


static func _arrays(v: PackedVector3Array, n: PackedVector3Array, idx: PackedInt32Array) -> Array:
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = v
	a[Mesh.ARRAY_NORMAL] = n
	a[Mesh.ARRAY_INDEX] = idx
	return a
