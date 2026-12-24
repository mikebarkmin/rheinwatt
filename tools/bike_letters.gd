extends SceneTree
## Writes the words on the bikes ("words" in BikeKit) into models/BIKE_body.res. Run it after tools/import_bike.gd:
##   godot --headless --path . -s tools/bike_letters.gd
## A word lies on a line (middle of a tube, metres, game axes) and is pressed onto the surface below it, seen from "out".

const GAP := 0.0006                 # above the surface
const GAP_TOP := 0.0014             # on the wide flat top tube, which the light copy simplifies more
const FINE := 0.003                 # longest edge, so that the letters follow the tube
const Kit := preload("res://scripts/bike_kit.gd")
## Our own block letters, as convex pieces [x, y, x, y ...]; a capital is 1 high.
const LETTERS := {
	"R": [[0, 0, 0.2, 0, 0.2, 1, 0, 1], [0.2, 0.8, 0.5, 0.8, 0.7, 0.88, 0.58, 1, 0.2, 1], [0.5, 0.52, 0.7, 0.44, 0.7, 0.88, 0.5, 0.8], [0.2, 0.32, 0.58, 0.32, 0.7, 0.44, 0.5, 0.52, 0.2, 0.52], [0.47, 0, 0.71, 0, 0.5, 0.32, 0.26, 0.32]],
	"H": [[0, 0, 0.2, 0, 0.2, 1, 0, 1], [0.48, 0, 0.68, 0, 0.68, 1, 0.48, 1], [0.2, 0.4, 0.48, 0.4, 0.48, 0.6, 0.2, 0.6]],
	"E": [[0, 0, 0.2, 0, 0.2, 1, 0, 1], [0.2, 0.8, 0.58, 0.8, 0.58, 1, 0.2, 1], [0.2, 0.4, 0.52, 0.4, 0.52, 0.6, 0.2, 0.6], [0.2, 0, 0.58, 0, 0.58, 0.2, 0.2, 0.2]],
	"I": [[0, 0, 0.2, 0, 0.2, 1, 0, 1]],
	"N": [[0, 0, 0.2, 0, 0.2, 1, 0, 1], [0.52, 0, 0.72, 0, 0.72, 1, 0.52, 1], [0.2, 0.66, 0.52, 0, 0.52, 0.34, 0.2, 1]],
	"W": [[0.2, 0, 0.4, 0, 0.2, 1, 0, 1], [0.2, 0, 0.4, 0, 0.6, 1, 0.4, 1], [0.6, 0, 0.8, 0, 0.6, 1, 0.4, 1], [0.6, 0, 0.8, 0, 1, 1, 0.8, 1]],
	"A": [[0, 0, 0.21, 0, 0.5, 1, 0.29, 1], [0.58, 0, 0.79, 0, 0.5, 1, 0.29, 1], [0.24, 0.2, 0.55, 0.2, 0.51, 0.38, 0.28, 0.38]],
	"T": [[0, 0.8, 0.64, 0.8, 0.64, 1, 0, 1], [0.22, 0, 0.42, 0, 0.42, 0.8, 0.22, 0.8]],
	"C": [[0, 0.12, 0.2, 0.2, 0.2, 0.8, 0, 0.88], [0.2, 0.8, 0.62, 0.8, 0.62, 1, 0.12, 1, 0, 0.88], [0.12, 0, 0.62, 0, 0.62, 0.2, 0.2, 0.2, 0, 0.12]],
	"O": [[0, 0.12, 0.2, 0.2, 0.2, 0.8, 0, 0.88], [0.5, 0.2, 0.7, 0.12, 0.7, 0.88, 0.5, 0.8], [0.2, 0.8, 0.5, 0.8, 0.7, 0.88, 0.58, 1, 0.12, 1, 0, 0.88], [0.12, 0, 0.58, 0, 0.7, 0.12, 0.5, 0.2, 0.2, 0.2, 0, 0.12]],
	"S": [[0, 0.8, 0.62, 0.8, 0.62, 1, 0.12, 1, 0, 0.88], [0, 0.4, 0.2, 0.4, 0.2, 0.8, 0, 0.8], [0.2, 0.4, 0.62, 0.4, 0.62, 0.5, 0.52, 0.6, 0.2, 0.6], [0.42, 0.2, 0.62, 0.2, 0.62, 0.4, 0.42, 0.4], [0, 0, 0.5, 0, 0.62, 0.12, 0.62, 0.2, 0, 0.2]],
}


func _init() -> void:
	for bike: String in Kit.BIKES:
		var words: Array = Kit.BIKES[bike].words
		var name := "res://models/%s_body.res" % bike
		var mesh: ArrayMesh = load(name)
		var tubes := {}
		var to := ArrayMesh.new()
		var old := words.map(func(w: Array) -> String: return w[1]) as Array
		for s in mesh.get_surface_count():
			var a := mesh.surface_get_arrays(s)
			tubes[mesh.surface_get_name(s)] = a
			if not mesh.surface_get_name(s) in old: _add(to, a, mesh.surface_get_name(s))
		var looks := {}
		for w: Array in words:
			if not looks.has(w[1]): looks[w[1]] = [PackedVector3Array(), PackedVector3Array()]
			var ways: Array = [Vector3.UP] if w[5] == "top" else [Vector3.RIGHT, Vector3.LEFT]
			for out: Vector3 in ways: _word(w, out, tubes[w[2]], looks[w[1]])
		for look: String in looks:
			var a := []
			a.resize(Mesh.ARRAY_MAX)
			a[Mesh.ARRAY_VERTEX] = looks[look][0]
			a[Mesh.ARRAY_NORMAL] = looks[look][1]
			var custom := PackedFloat32Array()
			for n: Vector3 in looks[look][1]: custom.append_array([n.x, n.y, n.z])
			a[Mesh.ARRAY_CUSTOM0] = custom
			a[Mesh.ARRAY_INDEX] = PackedInt32Array(range(looks[look][0].size()))
			_add(to, a, look)
		ResourceSaver.save(to, name, ResourceSaver.FLAG_COMPRESS)
	quit()


func _add(to: ArrayMesh, a: Array, look: String) -> void:
	to.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a, [], {}, Mesh.ARRAY_CUSTOM_RGB_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT)
	to.surface_set_name(to.get_surface_count() - 1, look)


func _word(w: Array, out: Vector3, tube: Array, into: Array) -> void:
	var line := PackedVector3Array(w[3])
	if out == Vector3.LEFT: for i in line.size(): line[i].x *= -1.0
	if out != Vector3.UP and out.cross(line[-1] - line[0]).y < 0.0: line.reverse()      # never upside down
	var flat := _letters(w[0], w[4])
	var long := 0.0
	for i in range(1, line.size()): long += line[i].distance_to(line[i - 1])
	# the triangles of the tube that look this way and are near the line
	var near := AABB(line[0], Vector3.ZERO)
	for p in line: near = near.expand(p)
	near = near.grow(0.03)
	var v: PackedVector3Array = tube[Mesh.ARRAY_VERTEX]
	var n: PackedVector3Array = tube[Mesh.ARRAY_NORMAL]
	var index: PackedInt32Array = tube[Mesh.ARRAY_INDEX]
	var faces := PackedInt32Array()
	for i in range(0, index.size(), 3):
		if near.intersects(AABB(v[index[i]], Vector3.ZERO).expand(v[index[i + 1]]).expand(v[index[i + 2]]).grow(0.0001)) and (n[index[i]] + n[index[i + 1]] + n[index[i + 2]]).dot(out) > 0.0: faces.append(i)
	var missed := 0
	for p in flat:
		var s := p.x + long / 2.0
		var k := 0
		while k < line.size() - 2 and s > line[k].distance_to(line[k + 1]):
			s -= line[k].distance_to(line[k + 1])
			k += 1
		var along := (line[k + 1] - line[k]).normalized()
		var from := line[k] + along * s + out.cross(along).normalized() * p.y + out * 0.05
		var best := INF
		var normal := out
		for i in faces:
			var a := v[index[i]]
			var b := v[index[i + 1]]
			var c := v[index[i + 2]]
			var hit: Variant = Geometry3D.ray_intersects_triangle(from, -out, a, b, c)
			if hit == null: continue
			var d: float = from.distance_to(hit)
			if d > best: continue
			best = d
			var u := Geometry3D.get_triangle_barycentric_coords(hit, a, b, c)
			normal = (n[index[i]] * u.x + n[index[i + 1]] * u.y + n[index[i + 2]] * u.z).normalized()
		if best == INF:
			missed += 1
			best = 0.05
		into[0].append(from - out * best + normal * (GAP_TOP if out == Vector3.UP else GAP))
		into[1].append(normal)
	print("%s, seen from %s: %d triangles, %d points beside the tube" % [w[0], out, flat.size() / 3, missed])


## The word as fine triangles, its middle at the origin, clockwise as Godot wants them.
func _letters(word: String, height: float) -> PackedVector2Array:
	var points := PackedVector2Array()
	var at := 0.0
	for c in word:
		var wide := 0.0
		for part: Array in LETTERS[c]:
			for k in range(2, part.size() / 2):
				for q: int in [0, k - 1, k]: points.append(Vector2(at + part[q * 2], part[q * 2 + 1]))
			for q in part.size() / 2: wide = maxf(wide, part[q * 2])
		at += wide + 0.14
	for i in points.size(): points[i] = (points[i] - Vector2(at - 0.14, 1.0) / 2.0) * height
	for i in range(0, points.size(), 3):
		if (points[i + 1] - points[i]).cross(points[i + 2] - points[i]) > 0.0:
			var p := points[i + 1]
			points[i + 1] = points[i + 2]
			points[i + 2] = p
	var more := true
	while more:                     # halves every long edge, on both of its sides
		more = false
		var next := PackedVector2Array()
		for i in range(0, points.size(), 3):
			var t := [points[i], points[i + 1], points[i + 2]]
			var cut := [0, 1, 2].filter(func(k: int) -> bool: return t[k].distance_to(t[(k + 1) % 3]) > FINE)
			var m := [0, 1, 2].map(func(k: int) -> Vector2: return (t[k] + t[(k + 1) % 3]) / 2.0)
			more = more or not cut.is_empty()
			match cut.size():
				0: next.append_array(t)
				1:
					var k: int = cut[0]
					next.append_array([t[k], m[k], t[(k + 2) % 3], m[k], t[(k + 1) % 3], t[(k + 2) % 3]])
				2:
					var k: int = [0, 1, 2].filter(func(j: int) -> bool: return not j in cut)[0]      # the short edge
					var o := (k + 2) % 3
					next.append_array([t[k], t[(k + 1) % 3], m[(k + 1) % 3], t[k], m[(k + 1) % 3], m[o], m[o], m[(k + 1) % 3], t[o]])
				3: next.append_array([t[0], m[0], m[2], m[0], t[1], m[1], m[2], m[1], t[2], m[0], m[1], m[2]])
		points = next
	return points
