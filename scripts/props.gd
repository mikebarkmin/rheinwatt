class_name Props extends RefCounted
## Meshes for trees, plants, houses and roadside things.


## Joins meshes into one surface, each in its own vertex colour.
static func merge(parts: Array) -> ArrayMesh:
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, merge_arrays(parts))
	return m


## The same without a mesh. The parts may be arrays as well; then this may run on a worker thread.
static func merge_arrays(parts: Array) -> Array:
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var cols := PackedColorArray()
	var idx := PackedInt32Array()
	for p in parts:          # [mesh, transform, colour]
		var a: Array = p[0] if p[0] is Array else p[0].surface_get_arrays(0)
		var t: Transform3D = p[1]
		var base := verts.size()
		for v in a[Mesh.ARRAY_VERTEX]: verts.append(t * v)
		for n in a[Mesh.ARRAY_NORMAL]:
			norms.append((t.basis * n).normalized())
			cols.append(p[2])
		for i in a[Mesh.ARRAY_INDEX]: idx.append(base + i)
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = norms
	arrays[Mesh.ARRAY_COLOR] = cols
	arrays[Mesh.ARRAY_INDEX] = idx
	return arrays


static func _blob(c: Vector3, r: Vector3, rough: float, freq: float, sd: int, S := 14, R := 9) -> ArrayMesh:
	return Shape.skin(_blob_rings(c, r, rough, freq, sd, S, R))


static func _blob_rings(c: Vector3, r: Vector3, rough: float, freq: float, sd: int, S := 14, R := 9) -> Array:
	var n := FastNoiseLite.new()
	n.seed = sd
	n.frequency = freq
	var rings := []
	for j in R + 1:
		var phi := -PI / 2 + PI * j / R
		var ring := PackedVector3Array()
		for i in S:
			var a := i * TAU / S
			var d := Vector3(cos(phi) * cos(a), sin(phi), cos(phi) * sin(a))
			ring.append(d * r * (1.0 + rough * n.get_noise_3dv(d * 2.0 + c)))
		rings.append(ring)
	return rings


## Broad crown: leaf clusters around a centre. Shading follows the whole crown,
## so it reads as one tree and not as a pile of balls.
static func oak(sd: int, coarse := false) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = sd * 31
	var mid := Vector3(0, 4.7, 0)
	var parts := [[_blob(mid, Vector3(1.9, 1.7, 1.9), 0.25, 0.9, sd, 8 if coarse else 14, 5 if coarse else 9), Transform3D(Basis(), mid), Color.WHITE]]
	for k in 9:
		var a := k * TAU / 9 * 2.0 + rng.randf() * 0.5
		var high := [-0.55, 0.15, 0.75][k % 3] + rng.randf_range(-0.12, 0.12) as float
		var out := sqrt(1.0 - high * high * 0.7)
		var c := mid + Vector3(cos(a) * out * 1.75, high * 1.6, sin(a) * out * 1.75)
		var r := rng.randf_range(0.85, 1.2)
		parts.append([_blob(c, Vector3(r, r * 0.86, r), 0.35, 1.0, sd + k, 6 if coarse else 11, 3 if coarse else 7), Transform3D(Basis(), c), Color.WHITE])
	var m := merge(parts)
	var a := m.surface_get_arrays(0)
	for i in a[Mesh.ARRAY_NORMAL].size():
		a[Mesh.ARRAY_NORMAL][i] = (a[Mesh.ARRAY_NORMAL][i] + (a[Mesh.ARRAY_VERTEX][i] - mid).normalized() * 0.9).normalized()
	var res := ArrayMesh.new()
	res.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	return res


## Spruce: overlapping skirts with drooping, jagged tips.
## coarse: for trees far away
static func conifer(coarse := false) -> ArrayMesh:
	var parts := []
	var S := 10 if coarse else 22
	for k in 5:
		var y := 1.5 + k * 1.25
		var r := 2.0 - k * 0.36
		var rings := []
		for s: Array in [[0.05, 0.25], [1.0, -0.25], [0.0005, 1.95]] if coarse else [[0.05, 0.25], [0.55, 0.12], [1.0, -0.25], [0.62, 0.55], [0.30, 1.15], [0.0005, 1.95]]:
			var ring := PackedVector3Array()
			for i in S:
				var a := i * TAU / S + k * 0.4
				var tip: float = 1.0 + (0.16 if i % 2 else -0.14) * (1.0 if s[0] > 0.9 else 0.35)
				ring.append(Vector3(cos(a) * r * s[0] * tip, s[1] * (1.0 - k * 0.06) - (0.14 if i % 2 and s[0] > 0.9 else 0.0), sin(a) * r * s[0] * tip))
			rings.append(ring)
		parts.append([Shape.skin(rings), Transform3D(Basis(), Vector3(0, y, 0)), Color.WHITE])
	return merge(parts)


static func trunk(coarse := false) -> ArrayMesh:
	if coarse:
		return merge([[Shape.loft([Vector3(0, -1.2, 0), Vector3(0, 0.4, 0), Vector3(0.03, 3.9, 0.03)], [0.5, 0.29, 0.15], Vector3.RIGHT, 5, 1, 0.0), Transform3D(), Color.WHITE]])
	var parts := [[Shape.loft([Vector3(0, -1.2, 0), Vector3(0, 0.0, 0), Vector3(0.04, 0.5, 0.02), Vector3(-0.05, 1.8, 0.0), Vector3(0.03, 3.9, 0.03)], [0.55, 0.42, 0.27, 0.21, 0.15], Vector3.RIGHT, 9, 3, 0.0), Transform3D(), Color.WHITE]]
	for b in [[1.9, 0.6, 1.2], [2.3, 2.7, 1.1], [2.1, 4.6, 1.0]]:
		var d := Vector3(cos(b[1]), 0, sin(b[1]))
		parts.append([Shape.loft([Vector3(0, b[0], 0), d * 0.45 + Vector3.UP * (b[0] + 0.45), d * b[2] + Vector3.UP * (b[0] + 1.5)], [0.12, 0.09, 0.06], Vector3.UP, 6, 2, 0.0), Transform3D(), Color.WHITE])
	return merge(parts)


static func rock() -> ArrayMesh:
	return merge([
		[_blob(Vector3.ZERO, Vector3(0.95, 0.62, 0.75), 0.9, 0.8, 4, 12, 7), Transform3D(Basis(), Vector3(0, 0.18, 0)), Color.WHITE],
		[_blob(Vector3.ONE, Vector3(0.50, 0.36, 0.45), 0.9, 0.9, 9, 10, 6), Transform3D(Basis(), Vector3(0.85, 0.08, 0.35)), Color.WHITE]])


## A tuft of curved, pointed blades, darker at the root.
static func grass() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	for k in 9:
		var a := k * TAU / 9 + rng.randf() * 0.4
		var o := Vector3(cos(a), 0, sin(a))
		var side := Vector3(-o.z, 0, o.x)
		var tall := rng.randf_range(0.16, 0.38)
		var bend := rng.randf_range(0.05, 0.20)
		var p := []
		for t in [0.0, 0.55, 1.0]:
			var c: Vector3 = o * (0.04 + bend * t * t) + Vector3.UP * tall * t
			var w: float = 0.017 * (1.0 - t * t)
			p.append([c - side * w, c + side * w, Color("3f9a38").lerp(Color("9be04a"), t)])
		for j in 2:
			for q in [[j, 0], [j + 1, 0], [j, 1], [j, 1], [j + 1, 0], [j + 1, 1], [j, 0], [j, 1], [j + 1, 0], [j, 1], [j + 1, 1], [j + 1, 0]]:   # both faces
				st.set_normal(Vector3.UP)
				st.set_color(p[q[0]][2])
				st.add_vertex(p[q[0]][q[1]])
	return st.commit()


## Tall stalks: meadow grass, or corn with ears. White, so every plant can have its own colour.
static func stalks(ears: bool) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rng := RandomNumberGenerator.new()
	rng.seed = 11 if ears else 12
	st.set_normal(Vector3.UP)
	for k in 6:
		var a := k * TAU / 6 + rng.randf()
		var o := Vector3(cos(a), 0, sin(a))
		var w := Vector3(-o.z, 0, o.x) * (0.012 if ears else 0.016)
		var foot := o * rng.randf_range(0.03, 0.16)
		var tip := foot + o * rng.randf_range(0.04, 0.20) + Vector3.UP * rng.randf_range(0.55, 0.85)
		var dark := Color(0.62, 0.70, 0.55)
		for v: Array in [[foot - w, dark], [tip, Color.WHITE], [foot + w, dark], [foot + w, dark], [tip, Color.WHITE], [foot - w, dark]]:
			st.set_color(v[1])
			st.add_vertex(v[0])
		var side := w * (2.6 if ears else 1.5)
		var top := tip + o * 0.05 + Vector3.UP * (0.13 if ears else 0.10)
		var low := tip - Vector3.UP * 0.04
		st.set_color(Color(1.12, 1.05, 0.90) if ears else Color(1.15, 1.0, 0.85))
		for v: Vector3 in [low, tip - side, top, low, top, tip + side, low, top, tip - side, low, tip + side, top]:
			st.add_vertex(v)
	return st.commit()


## Small group of daisies on stems.
static func flower() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_normal(Vector3.UP)
	for f in [[0.0, 0.0, 0.26, "ffffff"], [0.16, 0.10, 0.20, "ffd9ec"], [-0.10, 0.17, 0.23, "fff3a8"]]:
		var c := Vector3(f[0], f[2], f[1])
		st.set_color(Color("3f9a38"))
		for v in [Vector3(f[0] - 0.008, 0, f[1]), c, Vector3(f[0] + 0.008, 0, f[1]), Vector3(f[0] + 0.008, 0, f[1]), c, Vector3(f[0] - 0.008, 0, f[1])]:
			st.add_vertex(v)
		for i in 6:
			var a := i * TAU / 6
			var d := Vector3(cos(a), 0.15, sin(a)) * 0.062
			var e := Vector3(-sin(a), 0, cos(a)) * 0.024
			st.set_color(Color(f[3]))
			for v in [c, c + d * 0.7 - e, c + d, c, c + d, c + d * 0.7 + e, c, c + d, c + d * 0.7 - e, c, c + d * 0.7 + e, c + d]:
				st.add_vertex(v)
			st.set_color(Color("ffb01f"))
			var m := c + Vector3.UP * 0.012
			var u := Vector3(cos(a), 0, sin(a)) * 0.020
			var w := Vector3(cos(a + TAU / 6), 0, sin(a + TAU / 6)) * 0.020
			for v in [m, m + u, m + w]: st.add_vertex(v)
	return st.commit()


## A clump of a flowering crop, waist high: rape, phacelia. White heads take the colour of the instance.
static func blossoms() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_normal(Vector3.UP)
	var rng := RandomNumberGenerator.new()
	rng.seed = 21
	for k in 7:
		var foot := Vector3(rng.randf_range(-0.35, 0.35), 0, rng.randf_range(-0.35, 0.35))
		var top := foot * 1.25 + Vector3.UP * rng.randf_range(0.55, 0.85)
		var side := Vector3.RIGHT.rotated(Vector3.UP, rng.randf() * TAU) * 0.02
		st.set_color(Color(0.42, 0.72, 0.4))
		for v: Vector3 in [foot - side, top, foot + side, foot + side, top, foot - side]:
			st.add_vertex(v)
		for layer: Array in [[0.0, 0.13, Color(0.86, 0.86, 0.86)], [0.09, 0.09, Color.WHITE]]:
			st.set_color(layer[2])
			for i in 5:
				var a := i * TAU / 5
				var o := top + Vector3.UP * float(layer[0])
				for v: Vector3 in [o + Vector3.UP * 0.08, o + Vector3(cos(a), 0, sin(a)) * float(layer[1]), o + Vector3(cos(a + TAU / 5), 0, sin(a + TAU / 5)) * float(layer[1])]:
					st.add_vertex(v)
	return st.commit()


## One and a half metres tall, its face towards +z.
static func sunflower() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_normal(Vector3(0, 0.6, 0.8))
	var quad := func(a: Vector3, b: Vector3, c: Vector3, d: Vector3, tone: Color) -> void:
		st.set_color(tone)
		for v: Vector3 in [a, b, c, a, c, d, a, c, b, a, d, c]:
			st.add_vertex(v)
	var green := Color("4f9a3c")
	quad.call(Vector3(-0.025, 0, 0), Vector3(-0.02, 1.5, 0), Vector3(0.02, 1.5, 0), Vector3(0.025, 0, 0), green)
	quad.call(Vector3(0, 0, -0.025), Vector3(0, 1.5, -0.02), Vector3(0, 1.5, 0.02), Vector3(0, 0, 0.025), green)
	for x: Array in [[0.5, 1.0], [0.8, 3.2], [1.05, 5.1], [0.7, 4.4]]:
		var d := Vector3(cos(x[1]), 0, sin(x[1]))
		var w := Vector3(-d.z, 0, d.x) * 0.1
		var o := Vector3.UP * float(x[0])
		quad.call(o, o + d * 0.2 + w + Vector3.UP * 0.1, o + d * 0.42, o + d * 0.2 - w + Vector3.UP * 0.1, green.lightened(0.1))
	var mid := Vector3(0, 1.52, 0.05)
	var up := Vector3(0, 0.88, -0.47)
	var disc := func(r: float, z: float, n: int, tone: Color, jag: float) -> void:
		st.set_color(tone)
		for i in n:
			var a := i * TAU / n
			var b := (i + 1) * TAU / n
			var c := mid + Vector3(0, 0.47, 0.88) * z
			var p := c + (Vector3.RIGHT * cos(a) + up * sin(a)) * r * (1.0 if i % 2 else jag)
			var q := c + (Vector3.RIGHT * cos(b) + up * sin(b)) * r * (jag if i % 2 else 1.0)
			for v: Vector3 in [c, p, q, c, q, p]:
				st.add_vertex(v)
	disc.call(0.2, 0.0, 16, Color("ffc928"), 0.72)
	disc.call(0.09, 0.02, 8, Color("6a4326"), 1.0)
	return st.commit()


## Roadside marker post with its black band and reflector.
static func post() -> ArrayMesh:
	var P := func(y0: float, y1: float, r: float) -> ArrayMesh:
		return Shape.loft([Vector3(0, y0, 0), Vector3(0, y1, 0)], [Vector2(0.062, 0.045) * r, Vector2(0.058, 0.042) * r], Vector3.RIGHT, 12, 1, 0.4)
	return merge([
		[P.call(-0.4, 1.15, 1.0), Transform3D(), Color("ffffff")],
		[P.call(0.86, 1.04, 1.06), Transform3D(), Color("23273a")],
		[Shape.soft_box(Vector3(0.045, 0.12, 0.112)), Transform3D(Basis(), Vector3(0, 0.95, 0)), Color("ffb01f")]])


## Street lamp.
static func lamp() -> ArrayMesh:
	return merge([
		[_box(0.10, 5.4, 0.10), Transform3D(Basis(), Vector3(0, 2.4, 0)), Color("5b6480")],
		[_box(0.08, 0.08, 1.0), Transform3D(Basis(), Vector3(0, 5.05, 0.45)), Color("5b6480")],
		[_box(0.24, 0.12, 0.60), Transform3D(Basis(), Vector3(0, 5.0, 0.95)), Color("ffeeb0")]])


## Arrays, not a mesh: reading a mesh back for merge() makes the graphics card wait, and a house has dozens of them.
static func _box(x: float, y: float, z: float) -> Array:
	return Roadworks._box(Vector3(x, y, z))


static var _houses := {}


static func house(pos: Vector3, turn: float, kind: int) -> MeshInstance3D:
	if not _houses.has(kind):
		_houses[kind] = _house_mesh(kind)
	var i := MeshInstance3D.new()
	i.mesh = _houses[kind][0]
	i.material_override = _houses[kind][1]
	i.position = pos
	i.rotation.y = turn
	return i


## Cottage: stone base, timber gables, shutters, flower boxes, porch, chimney.
static func _house_mesh(kind: int) -> Array:
	var wall: Color = [Color("fff1d8"), Color("ffe0c4"), Color("eef3ff")][kind]
	var roof: Color = [Color("e5533d"), Color("4a76d8"), Color("b9503f")][kind]
	var shutter: Color = [Color("3f8f6b"), Color("e5533d"), Color("3f6fd8")][kind]
	var wood := Color("8b5a44")
	var white := Color("ffffff")
	var parts := []
	var put := func(m: Array, at: Vector3, c: Color, b := Basis()): parts.append([m, Transform3D(b, at), c])
	put.call(_box(7.2, 4.0, 9.2), Vector3(0, -1.5, 0), Color("a7adc4"))
	put.call(_box(7.0, 3.6, 9.0), Vector3(0, 2.3, 0), wall)
	var gable := PrismMesh.new()
	gable.size = Vector3(7.0, 3.1, 9.0)
	put.call(gable.get_mesh_arrays(), Vector3(0, 5.65, 0), wall)
	var slope := atan2(3.1, 3.5)
	for s in [-1, 1]:
		var tilt := Basis(Vector3.BACK, -s * slope)
		put.call(_box(5.5, 0.24, 10.4), Vector3(s * 2.08, 5.50, 0), roof, tilt)
		for k in 5:       # rows of tiles
			put.call(_box(0.10, 0.10, 10.44), Vector3(s * 2.08, 5.50, 0) + tilt * Vector3(s * (-2.0 + k * 1.05), 0.14, 0), roof.darkened(0.22), tilt)
		for z in [-5.14, 5.14]:
			put.call(_box(5.5, 0.34, 0.14), Vector3(s * 2.08, 5.47, z), white, tilt)
		for z in [-2.5, 2.5]:
			_window(put, Transform3D(Basis(Vector3.UP, s * PI / 2), Vector3(s * 3.5, 2.5, z)), shutter)
	for z in [-1, 1]:
		_window(put, Transform3D(Basis(Vector3.UP, 0.0 if z > 0 else PI), Vector3(0, 5.3, z * 4.5)), shutter, 0.75)
		put.call(_box(7.1, 0.20, 0.12), Vector3(0, 4.1, z * 4.52), wood)
	_window(put, Transform3D(Basis(), Vector3(-2.1, 2.5, 4.5)), shutter)
	put.call(_box(1.5, 2.6, 0.12), Vector3(1.2, 1.75, 4.5), white)
	put.call(_box(1.2, 2.4, 0.18), Vector3(1.2, 1.70, 4.52), wood)
	put.call(_box(0.5, 0.5, 0.22), Vector3(1.2, 2.35, 4.52), Color("ffe9a0"))
	put.call(_box(0.09, 0.09, 0.30), Vector3(1.62, 1.6, 4.55), Color("ffd02e"))
	for k in 3:
		put.call(_box(2.2, 0.5, 0.5), Vector3(1.2, 0.20 - k * 0.32, 4.85 + k * 0.45), Color("c5cadb"))
	put.call(_box(2.4, 0.14, 1.5), Vector3(1.2, 3.35, 5.1), roof, Basis(Vector3.RIGHT, 0.32))
	for x in [0.2, 2.2]:
		put.call(_box(0.12, 3.0, 0.12), Vector3(x, 1.6, 5.65), white)
	put.call(_box(0.9, 2.4, 0.9), Vector3(-1.9, 6.7, -2.2), Color("d9a08a"))
	put.call(_box(1.1, 0.25, 1.1), Vector3(-1.9, 7.95, -2.2), Color("a7adc4"))
	var mat := Cyclist.cel(Color.WHITE, 0, 0)
	mat.set_shader_parameter("vertex_colors", true)
	# outline only on the big shapes; it would swallow the small ones
	return [merge(parts), mat]


static func _window(put: Callable, t: Transform3D, shutter: Color, s := 1.0) -> void:
	for p in [
			[Vector3(1.5, 1.6, 0.10), Vector3.ZERO, Color("ffffff")], [Vector3(1.25, 1.35, 0.14), Vector3.ZERO, Color("4f86d0")],
			[Vector3(0.5, 0.35, 0.15), Vector3(-0.28, 0.36, 0), Color("a9d6ff")],
			[Vector3(0.09, 1.4, 0.18), Vector3.ZERO, Color("ffffff")], [Vector3(1.3, 0.09, 0.18), Vector3.ZERO, Color("ffffff")],
			[Vector3(0.55, 1.6, 0.12), Vector3(-1.08, 0, 0), shutter], [Vector3(0.55, 1.6, 0.12), Vector3(1.08, 0, 0), shutter],
			[Vector3(1.6, 0.28, 0.42), Vector3(0, -0.98, 0.16), Color("8b5a44")], [Vector3(1.5, 0.22, 0.36), Vector3(0, -0.76, 0.16), Color("49b84a")],
			[Vector3(0.24, 0.20, 0.24), Vector3(-0.45, -0.62, 0.2), Color("ff6f9c")], [Vector3(0.24, 0.20, 0.24), Vector3(0.05, -0.60, 0.2), Color("ffd02e")], [Vector3(0.24, 0.20, 0.24), Vector3(0.5, -0.62, 0.2), Color("ff6f9c")]]:
		var b := t.basis
		put.call(_box(p[0].x * s, p[0].y * s, p[0].z), t * (p[1] * Vector3(s, s, 1)), p[2], b)
