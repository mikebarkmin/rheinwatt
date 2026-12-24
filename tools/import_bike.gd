extends SceneTree
## Turns a bike's CAD meshes (one binary STL per part, in mm) into the meshes in models/.
##   godot --headless --path . -s tools/import_bike.gd -- BIKE STL_DIR
## BIKE is an entry of BikeKit.BIKES, such as road. The CAD source is art/BIKE_bike/; its axes are x = left, y = back, z = up.

const Kit := preload("res://scripts/bike_kit.gd")
const Cad := preload("res://tools/cad_mesh.gd")
## How far a simplified surface may lie from the CAD surface, in mm.
const ERROR := {"tape_edge": 0.25, "chain": 0.25, "cassette": 0.35, "chainrings": 0.2, "tyre": 0.15, "rim": 0.15, "tyre_line": 0.15, "rim_line": 0.15,
	"hoods": 0.10, "levers": 0.08, "stem": 0.05, "computer": 0.05, "tape": 0.10, "frameset": 0.2, "stays": 0.2, "fork": 0.2,
	"tape_edge_orange": 0.25, "tape_orange": 0.10, "stay_paint": 0.2, "bags": 0.3, "lids": 0.3, "straps": 0.2, "guards": 0.1, "crown": 0.1, "lugs": 0.08, "panel": 0.05, "brakes": 0.1}

var bike := ""
var kit: Dictionary
var dir := ""
var parts: Array[String] = []
var done := []


func _init() -> void:
	bike = OS.get_cmdline_user_args()[0]
	dir = OS.get_cmdline_user_args()[1]
	kit = Kit.BIKES[bike]
	for g in kit.groups: parts.append_array(kit.groups[g].keys())
	done.resize(parts.size())
	WorkerThreadPool.wait_for_group_task_completion(WorkerThreadPool.add_group_task(_prepare, parts.size()))
	if null in done:
		quit(1)
		return
	var total := 0
	for g: String in kit.groups:
		var looks := {}         # parts that look the same share one surface
		for p: String in kit.groups[g]:
			var look: String = kit.groups[g][p]
			if not looks.has(look): looks[look] = [PackedVector3Array(), PackedVector3Array(), PackedFloat32Array(), PackedInt32Array()]
			var s: Array = looks[look]
			var d: Array = done[parts.find(p)]
			var base: int = s[0].size()
			s[0].append_array(d[0])
			s[1].append_array(d[1])
			s[2].append_array(d[2])
			for i: int in d[3]: s[3].append(base + i)
		var mesh := ArrayMesh.new()
		for look: String in looks:
			var s: Array = looks[look]
			var a := []
			a.resize(Mesh.ARRAY_MAX)
			a[Mesh.ARRAY_VERTEX] = s[0]
			a[Mesh.ARRAY_NORMAL] = s[1]
			a[Mesh.ARRAY_CUSTOM0] = s[2]
			a[Mesh.ARRAY_INDEX] = s[3]
			mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a, [], {}, Mesh.ARRAY_CUSTOM_RGB_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT)
			mesh.surface_set_name(mesh.get_surface_count() - 1, look)
			total += s[3].size() / 3
		ResourceSaver.save(mesh, "res://models/%s_%s.res" % [bike, g], ResourceSaver.FLAG_COMPRESS)
	print("%d triangles in all" % total)
	quit()


func _prepare(k: int) -> void:
	var name := parts[k]
	done[k] = Cad.load_stl(dir.path_join(name.trim_suffix("_front").trim_suffix("_rear") + ".stl"),
			kit.places.get(name, Transform3D.IDENTITY), ERROR.get(name, 0.12))
