extends SceneTree
## Turns the riders' sculpted parts (one binary STL per part, in mm) into the meshes in models/.
##   godot --headless --path . -s tools/import_rider.gd -- STL_DIR
## The source is art/riders/; its axes are x = left, y = back, z = up.

const Kit := preload("res://scripts/rider_kit.gd")
const Cad := preload("res://tools/cad_mesh.gd")
## How far a simplified surface may lie from the sculpted one, in mm.
const ERROR := {"jersey_white": 0.2, "jersey_blue": 0.2, "jersey_hem": 0.2, "shorts": 0.25, "legs": 0.15, "arms": 0.15, "neck": 0.3, "collar": 0.25,
	"head": 0.02, "hair": 0.25, "ponytail": 0.3, "helmet": 0.2, "helmet_red": 0.2, "helmet_blue": 0.25, "helmet_liner": 0.5, "shoe": 0.2, "shoe_sole": 0.25}
const ARMS := ["arms", "watch_strap", "watch_case", "watch_face", "jersey_white", "jersey_stripe", "jersey_blue", "jersey_hem", "jersey_seams", "sleeve_bands"]
const STILL := ["collar", "neck"]

var dir := ""
var jobs := []       # [rider, part, file]
var done := []


func _init() -> void:
	dir = OS.get_cmdline_user_args()[0]
	for who: String in Kit.RIDERS:
		for g: String in Kit.KIT:
			if g == "tail" and not Kit.RIDERS[who].tail: continue
			for p: String in Kit.KIT[g]:
				var own := dir.path_join(Kit.RIDERS[who].prefix + p + ".stl")      # else shared
				jobs.append([who, p, own if FileAccess.file_exists(own) else dir.path_join(p + ".stl")])
	done.resize(jobs.size())
	WorkerThreadPool.wait_for_group_task_completion(WorkerThreadPool.add_group_task(_prepare, jobs.size()))
	if null in done:
		quit(1)
		return
	for who: String in Kit.RIDERS:
		var total := 0
		var bones := Kit.rest(who)
		for g: String in Kit.KIT:
			if g == "tail" and not Kit.RIDERS[who].tail: continue
			var bends := g in ["body", "limbs"]
			var looks := {}         # parts that look the same share one surface
			for p: String in Kit.KIT[g]:
				var look: String = Kit.KIT[g][p]
				if not looks.has(look): looks[look] = [PackedVector3Array(), PackedVector3Array(), PackedFloat32Array(), PackedInt32Array(), PackedInt32Array(), PackedFloat32Array()]
				var s: Array = looks[look]
				var d: Array
				for k in jobs.size():
					if jobs[k][0] == who and jobs[k][1] == p: d = done[k]
				var base: int = s[0].size()
				for k in 3: s[k].append_array(d[k])
				for i: int in d[3]: s[3].append(base + i)
				if bends:
					for v: Vector3 in d[0]:
						var w := weights(p, v, bones)
						s[4].append_array([0, w[0], w[1], 0])
						s[5].append_array([1.0 - w[2] - w[3], w[2], w[3], 0.0])
			var mesh := ArrayMesh.new()
			for look: String in looks:
				var s: Array = looks[look]
				var a := []
				a.resize(Mesh.ARRAY_MAX)
				a[Mesh.ARRAY_VERTEX] = s[0]
				a[Mesh.ARRAY_NORMAL] = s[1]
				a[Mesh.ARRAY_INDEX] = s[3]
				var format := 0
				if bends:
					a[Mesh.ARRAY_BONES] = s[4]
					a[Mesh.ARRAY_WEIGHTS] = s[5]
				else:
					a[Mesh.ARRAY_CUSTOM0] = s[2]
					format = Mesh.ARRAY_CUSTOM_RGB_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT
				mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a, [], {}, format)
				mesh.surface_set_name(mesh.get_surface_count() - 1, look)
				total += s[3].size() / 3
			ResourceSaver.save(mesh, "res://models/%s_%s.res" % [who, g], ResourceSaver.FLAG_COMPRESS)
		print("%s: %d triangles" % [who, total])
	quit()


func _prepare(k: int) -> void:
	done[k] = Cad.load_stl(jobs[k][2], Transform3D.IDENTITY, ERROR.get(jobs[k][1], 0.12))


## Which bones carry a point: [first bone, second bone, share of the first, share of the second]. The trunk has the rest.
static func weights(part: String, v: Vector3, bones: Array[Transform3D]) -> Array:
	if part in STILL: return [0, 0, 0.0, 0.0]
	var is_arm := part in ARMS
	var i := (1 if v.x < 0 else 5) + (2 if is_arm else 0)
	var a := bones[i]
	var b := bones[i + 1]
	var t := (v - a.origin).dot(a.basis.y)
	var side := absf(v.x)
	var top: float
	if is_arm:
		top = 1.0
		if part.begins_with("jersey"):      # only the sleeve follows the arm, not the hip below it
			var off := (v - a.origin - a.basis.y * t).length()
			top = smoothstep(-0.03, 0.08, t) * smoothstep(0.10, 0.16, side) * (1.0 - smoothstep(0.10, 0.16, off))
	else: top = smoothstep(-0.06, 0.10, t) * maxf(smoothstep(0.0, 0.04, side), smoothstep(0.06, 0.16, t))
	var wide := 0.04 if is_arm else 0.055
	var low := smoothstep(-wide, wide, (v - b.origin).dot((a.basis.y + b.basis.y).normalized()))
	return [i, i + 1, top * (1.0 - low), top * low]
