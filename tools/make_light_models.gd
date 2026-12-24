extends SceneTree
## Makes the lighter copies of models/*.res for the other riders: models/light/, with less detail the smaller they are on screen.
## Run again after tools/import_bike.gd or tools/import_rider.gd:  godot --headless --path . -s tools/make_light_models.gd
func _init() -> void:
	var only := OS.get_cmdline_user_args()      # names such as road_body, or none for all
	var before := 0
	var after := 0
	for f in DirAccess.get_files_at("res://models"):
		if f.get_extension() != "res" or not only.is_empty() and f.get_basename() not in only: continue
		var from: ArrayMesh = load("res://models/" + f)
		var to := ArrayMesh.new()
		for s in from.get_surface_count():
			var a := from.surface_get_arrays(s)
			var im := ImporterMesh.new()
			im.add_surface(Mesh.PRIMITIVE_TRIANGLES, a, [], {}, null, "", from.surface_get_format(s))
			im.generate_lods(60.0, 25.0, [])
			var all: PackedInt32Array = a[Mesh.ARRAY_INDEX]
			var lods := {}
			var base := all
			var most := 0.0003 if from.surface_get_name(s) in ["brown", "tan", "line_red", "line_orange", "line_mint", "glow", "glow_word"] else 0.003      # thin stripes would sink into what is below
			for k in im.get_surface_lod_count(0):
				var idx := im.get_surface_lod_indices(0, k)
				if im.get_surface_lod_size(0, k) < most and idx.size() < base.size():      # at most 3 mm off, about a pixel when they pass
					base = idx
				lods[im.get_surface_lod_size(0, k)] = idx
			for size: float in lods.keys():
				if lods[size].size() >= base.size(): lods.erase(size)
			a[Mesh.ARRAY_INDEX] = base
			_drop_unused(a, lods)
			to.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a, [], lods, from.surface_get_format(s) & ~Mesh.ARRAY_FLAG_USE_DYNAMIC_UPDATE)
			to.surface_set_name(s, from.surface_get_name(s))
			before += all.size() / 3
			after += base.size() / 3
		var bad := ResourceSaver.save(to, "res://models/light/" + f, ResourceSaver.FLAG_COMPRESS)
		if bad != OK: push_error("Could not save " + f)
		print("%s: %d surfaces" % [f, to.get_surface_count()])
	print("%d triangles -> %d" % [before, after])
	quit()


## Leaves out the points that no triangle uses any more.
func _drop_unused(a: Array, lods: Dictionary) -> void:
	var points: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var to := PackedInt32Array()
	to.resize(points.size())
	to.fill(-1)
	var kept := PackedInt32Array()
	for list: PackedInt32Array in [a[Mesh.ARRAY_INDEX]] + lods.values():
		for i in list:
			if to[i] < 0:
				to[i] = kept.size()
				kept.append(i)
	for kind in Mesh.ARRAY_INDEX:
		if a[kind] == null: continue
		var wide: int = a[kind].size() / points.size()
		var fewer: Variant = a[kind].slice(0, 0)
		for i in kept: fewer.append_array(a[kind].slice(i * wide, i * wide + wide))
		a[kind] = fewer
	a[Mesh.ARRAY_INDEX] = _renamed(a[Mesh.ARRAY_INDEX], to)
	for size: float in lods: lods[size] = _renamed(lods[size], to)


func _renamed(list: PackedInt32Array, to: PackedInt32Array) -> PackedInt32Array:
	for k in list.size(): list[k] = to[list[k]]
	return list
