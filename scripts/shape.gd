class_name Shape extends RefCounted
## Builds smooth meshes from curves, so models need no 3D files.

## Skin over closed rings of points. UV: u around, v along; or uv_of(point) if given.
static func skin(rings: Array, uv_of := Callable()) -> ArrayMesh:
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, skin_arrays(rings, uv_of))
	return mesh


## The same without a mesh, for worker threads.
static func skin_arrays(rings: Array, uv_of := Callable()) -> Array:
	var n: int = rings[0].size()
	var m := rings.size()
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var uvs := PackedVector2Array()
	var idx := PackedInt32Array()
	var centres := PackedVector3Array()
	var volume := 0.0
	for r in rings:
		var c := Vector3.ZERO
		for p in r: c += p
		centres.append(c / n)
	for j in m:
		var a: PackedVector3Array = rings[maxi(j - 1, 0)]
		var b: PackedVector3Array = rings[mini(j + 1, m - 1)]
		var axis := (centres[mini(j + 1, m - 1)] - centres[maxi(j - 1, 0)]).normalized()
		for i in n + 1:
			var k := i % n
			var du: Vector3 = rings[j][(k + 1) % n] - rings[j][(k + n - 1) % n]
			var nrm := du.cross(b[k] - a[k])
			if du.length() < 1e-5 or nrm.length() < 1e-12:
				nrm = -axis if j < m / 2 else axis
				nrm = nrm if _turns_right(rings) else -nrm
			verts.append(rings[j][k])
			norms.append(nrm.normalized())
			uvs.append(uv_of.call(rings[j][k]) if uv_of.is_valid() else Vector2(float(i) / n, float(j) / (m - 1)))
	for j in m - 1:
		for i in n:
			var o := j * (n + 1) + i
			idx.append_array([o, o + n + 1, o + 1, o + 1, o + n + 1, o + n + 2])
	for t in range(0, idx.size(), 3):
		volume += verts[idx[t]].dot(verts[idx[t + 1]].cross(verts[idx[t + 2]]))
	if volume > 0.0:      # Godot's front faces are clockwise
		for t in range(0, idx.size(), 3):
			var s := idx[t]
			idx[t] = idx[t + 1]
			idx[t + 1] = s
	if not _turns_right(rings):
		for i in norms.size(): norms[i] = -norms[i]
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = norms
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_INDEX] = idx
	return arrays


## Does ring direction x along direction point outwards?
static func _turns_right(rings: Array) -> bool:
	var sum := 0.0
	var n: int = rings[0].size()
	for j in rings.size() - 1:
		for i in n:
			var a: Vector3 = rings[j][i]
			var du: Vector3 = rings[j][(i + 1) % n] - a
			var dv: Vector3 = rings[j + 1][i] - a
			sum += a.dot(du.cross(dv))
	return sum > 0.0


static func _spline(a: Array, t: float) -> Variant:
	var i := clampi(int(t), 0, a.size() - 2)
	var p0 = a[maxi(i - 1, 0)]
	var p3 = a[mini(i + 2, a.size() - 1)]
	return a[i].cubic_interpolate(a[i + 1], p0, p3, t - i)


## Rounded tube through points. radii: one float or Vector2 (across `side`, and the
## other way) per point. Points are Vector3. Ends are rounded by `cap` (0 = flat).
static func loft(points: Array, radii: Array, side := Vector3.RIGHT, sides := 14, steps := 5, cap := 0.8) -> ArrayMesh:
	var rs := []
	for r in radii: rs.append(r if r is Vector2 else Vector2(r, r))
	var spots := []     # [centre, radius, tangent]
	var total := (points.size() - 1) * steps
	for k in total + 1:
		var t := float(k) / steps
		var p: Vector3 = _spline(points, t)
		var tan := ((_spline(points, minf(t + 0.05, points.size() - 1)) as Vector3) - (_spline(points, maxf(t - 0.05, 0.0)) as Vector3)).normalized()
		var r: Vector2 = _spline(rs, t)
		spots.append([p, r.max(Vector2(0.0004, 0.0004)), tan])
	if cap > 0.0:
		var head := []
		for end in 2:
			var s: Array = spots[0] if end == 0 else spots[-1]
			var sgn := -1.0 if end == 0 else 1.0
			var list := []
			for a in [0.45, 0.85, 1.2, 1.5]:
				list.append([s[0] + s[2] * sgn * sin(a) * minf(s[1].x, s[1].y) * cap, s[1] * cos(a), s[2]])
			if end == 0:
				list.reverse()
				head = list
			else:
				spots.append_array(list)
		spots = head + spots
	else:
		spots.push_front([spots[0][0], Vector2.ONE * 0.0004, spots[0][2]])
		spots.append([spots[-1][0], Vector2.ONE * 0.0004, spots[-1][2]])
	var rings := []
	var x := side
	for s in spots:
		x = (x - s[2] * x.dot(s[2])).normalized()
		var y := x.cross(s[2])
		var ring := PackedVector3Array()
		for i in sides:
			var a := i * TAU / sides
			ring.append(s[0] + x * cos(a) * s[1].x + y * sin(a) * s[1].y)
		rings.append(ring)
	return skin(rings)


## Box with soft corners.
static func soft_box(size: Vector3, round := 0.25) -> ArrayMesh:
	return skin(soft_rings(size, round))


static func soft_rings(size: Vector3, round := 0.25) -> Array:
	var rings := []
	var h := size / 2.0
	for s in [[-1.0, 0.0], [-1.0, 1.0 - round], [-1.0 + round * 0.5, 1.0], [1.0 - round * 0.5, 1.0], [1.0, 1.0 - round], [1.0, 0.0]]:
		var ring := PackedVector3Array()
		for i in 24:
			var a := i * TAU / 24
			var c := Vector2(signf(cos(a)) * pow(absf(cos(a)), 0.35), signf(sin(a)) * pow(absf(sin(a)), 0.35))
			ring.append(Vector3(c.x * h.x * maxf(s[1], 0.001), s[0] * h.y, c.y * h.z * maxf(s[1], 0.001)))
		rings.append(ring)
	return rings
