extends RefCounted
## Reads one CAD part for tools/import_bike.gd and tools/import_rider.gd.

const CREASE := 0.75        # cosine: sharper edges stay hard


## From a binary STL in mm: [points, normals, outline normals, triangles], in the game's axes and metres.
## place: where the CAD assembly holds the part. error: how far the simplified surface may lie off, in mm.
static func load_stl(path: String, place: Transform3D, error: float) -> Variant:
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		printerr("no mesh " + path)
		return null
	f.seek(80)
	var n := f.get_32()
	var raw := f.get_buffer(n * 50)
	# weld
	var ids := {}
	var pos := PackedVector3Array()
	var idx := PackedInt32Array()
	for t in n:
		var tri := [0, 0, 0]
		for c in 3:
			var o := t * 50 + 12 + c * 12
			var v := Vector3(raw.decode_float(o), raw.decode_float(o + 4), raw.decode_float(o + 8))
			var key := Vector3i((v * 200.0).round())
			var id: int = ids.get(key, -1)
			if id < 0:
				id = pos.size()
				ids[key] = id
				pos.append(v)
			tri[c] = id
		if tri[0] != tri[1] and tri[1] != tri[2] and tri[0] != tri[2]:
			idx.append_array([tri[0], tri[2], tri[1]])     # Godot's front faces run clockwise
	# into the game's axes and metres; each stays centred on what it turns about
	for i in pos.size():
		var v := place * pos[i]
		pos[i] = Vector3(-v.x, v.z, v.y) / 1000.0
	# the CAD surface around every corner
	var around: Array[PackedVector3Array] = []
	around.resize(pos.size())
	for i in pos.size(): around[i] = PackedVector3Array()
	for t in range(0, idx.size(), 3):
		var a := pos[idx[t]]
		var b := pos[idx[t + 1]]
		var c := pos[idx[t + 2]]
		var nn := (c - a).cross(b - a).normalized()
		around[idx[t]].append(nn * (b - a).angle_to(c - a))
		around[idx[t + 1]].append(nn * (a - b).angle_to(c - b))
		around[idx[t + 2]].append(nn * (a - c).angle_to(b - c))
	# simplify
	var box := AABB(pos[0], Vector3.ZERO)
	for v in pos: box = box.expand(v)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for v in pos: st.add_vertex(v)
	for i in idx: st.add_index(i)
	var fewer := st.generate_lod(error / 1000.0 / box.get_longest_axis_size())
	if fewer.size() >= 12: idx = fewer
	# normals: smooth over soft edges for the light, over everything for the outline
	var out := [PackedVector3Array(), PackedVector3Array(), PackedFloat32Array(), PackedInt32Array()]
	var made := {}
	for t in range(0, idx.size(), 3):
		var a := pos[idx[t]]
		var face := (pos[idx[t + 2]] - a).cross(pos[idx[t + 1]] - a).normalized()
		for c in 3:
			var i := idx[t + c]
			var soft := Vector3.ZERO
			var all := Vector3.ZERO
			for q in around[i]:
				all += q
				if q.dot(face) > CREASE * q.length(): soft += q
			soft = soft.normalized() if soft.length() > 0.01 else face
			var key := [i, Vector3i((soft * 60.0).round())]
			if not made.has(key):
				made[key] = out[0].size()
				out[0].append(pos[i])
				out[1].append(soft)
				all = all.normalized() if all.length() > 0.01 else soft
				out[2].append_array([all.x, all.y, all.z])
			out[3].append(made[key])
	print("%s: %d -> %d triangles" % [path.get_file().get_basename(), n, idx.size() / 3])
	return out
