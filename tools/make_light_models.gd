extends SceneTree
## Makes the lighter copies of models/*.res for the other riders: models/light/, with less detail the smaller they are on screen.
## Run again after tools/import_bike.gd or tools/import_rider.gd:  godot --headless --path . -s tools/make_light_models.gd
func _init() -> void:
	var before := 0
	var after := 0
	for f in DirAccess.get_files_at("res://models"):
		if f.get_extension() != "res": continue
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
			for k in im.get_surface_lod_count(0):
				var idx := im.get_surface_lod_indices(0, k)
				if im.get_surface_lod_size(0, k) < 0.003 and idx.size() < base.size():      # at most 3 mm off, about a pixel when they pass
					base = idx
				lods[im.get_surface_lod_size(0, k)] = idx
			for size: float in lods.keys():
				if lods[size].size() >= base.size(): lods.erase(size)
			a[Mesh.ARRAY_INDEX] = base
			to.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a, [], lods, from.surface_get_format(s) & ~Mesh.ARRAY_FLAG_USE_DYNAMIC_UPDATE)
			to.surface_set_name(s, from.surface_get_name(s))
			before += all.size() / 3
			after += base.size() / 3
		var bad := ResourceSaver.save(to, "res://models/light/" + f, ResourceSaver.FLAG_COMPRESS)
		if bad != OK: push_error("Could not save " + f)
		print("%s: %d surfaces" % [f, to.get_surface_count()])
	print("%d triangles -> %d" % [before, after])
	quit()
