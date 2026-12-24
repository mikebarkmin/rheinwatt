extends SceneTree
## Turns the riders' sculpted parts (one binary STL per part, in mm) into the meshes in models/.
##   godot --headless --path . -s tools/import_rider.gd -- STL_DIR [NAME ...]      # only the models whose names contain one of these
## The source is art/riders/; its axes are x = left, y = back, z = up.

const Kit := preload("res://scripts/rider_kit.gd")
const Cad := preload("res://tools/cad_mesh.gd")
## How far a simplified surface may lie from the sculpted one, in mm.
const ERROR := {"jersey_white": 0.2, "jersey_blue": 0.2, "jersey_hem": 0.2, "shorts": 0.25, "legs": 0.15, "arms": 0.15, "neck": 0.3, "collar": 0.25,
	"head": 0.02, "ponytail_hair": 0.25, "short_hair": 0.25, "hand_bare": 0.2, "ponytail_tail": 0.3, "helmet": 0.2, "helmet_red": 0.2, "helmet_blue": 0.25, "helmet_liner": 0.5, "shoe": 0.2, "shoe_sole": 0.25}
## Parts that keep only the skin that shows below a garment: new part -> [from, first point on the arm or leg that shows].
const BELOW := {"wrists_long": ["arms", 4, 0.224]}

var dir := ""
var jobs := []       # [rider, part, file]
var done := []
var new := {}        # parts of art/riders/wardrobe.py: as smooth as the sculpted cloth


func _init() -> void:
	dir = OS.get_cmdline_user_args()[0]
	for slot: String in Kit.SLOTS.keys().filter(func(id: String) -> bool: return id not in ["hair", "eyes", "glasses"]):
		for m: String in Kit.WEAR[slot].keys().slice(1):
			for p: String in Kit.WEAR[slot][m].parts.merged(Kit.WEAR[slot][m].get("arms", {})):
				if not Kit.WEAR[slot].values()[0].parts.has(p): new[p] = true
	new.erase("arms")
	for m: String in Kit.WEAR.hair:
		for p: String in Kit.WEAR.hair[m].parts.merged(Kit.WEAR.hair[m].get("tail", {})):
			if not ERROR.has(p) and p != "hair_tie": new[p] = true
	var known := {}
	var files := Kit.files()
	var only := Array(OS.get_cmdline_user_args()).slice(1)
	for name: String in files.keys():
		if only and not only.any(func(o: String) -> bool: return name.contains(o)): files.erase(name)
	for name: String in files:
		var who: String = files[name][0]
		for p: String in files[name][1]:
			if known.has(who + p): continue
			known[who + p] = jobs.size()
			var source: String = BELOW[p][0] if BELOW.has(p) else p
			var own := dir.path_join(Kit.RIDERS[who].prefix + source + ".stl")      # else shared
			jobs.append([who, p, own if FileAccess.file_exists(own) else dir.path_join(source + ".stl")])
	done.resize(jobs.size())
	WorkerThreadPool.wait_for_group_task_completion(WorkerThreadPool.add_group_task(_prepare, jobs.size()))
	if null in done:
		quit(1)
		return
	for name: String in files:
		var who: String = files[name][0]
		var parts: Dictionary = files[name][1]
		var bends: bool = files[name][2]
		var arms := name.contains("_arms_")
		var jersey := name.contains("_jersey_")
		var bones := Kit.rest(who)
		var total := 0
		var looks := {}         # parts that look the same share one surface
		for p: String in parts:
			var look: String = parts[p]
			if not looks.has(look): looks[look] = [PackedVector3Array(), PackedVector3Array(), PackedFloat32Array(), PackedInt32Array(), PackedInt32Array(), PackedFloat32Array(), PackedVector2Array()]
			var s: Array = looks[look]
			var d: Array = done[known[who + p]]
			var base: int = s[0].size()
			for k in 3: s[k].append_array(d[k])
			var from := bones[BELOW[p][1]] if BELOW.has(p) else Transform3D.IDENTITY
			for t in range(0, d[3].size(), 3):
				if BELOW.has(p):
					var v: Vector3 = d[0][d[3][t]]
					if (Vector3(-absf(v.x), v.y, v.z) - from.origin).dot(from.basis.y) < BELOW[p][2]: continue
				for c in 3: s[3].append(base + d[3][t + c])
			for v: Vector3 in d[0]:
				if jersey or arms: s[6].append(pattern_place(v))
				if bends:
					var w := weights(p, arms or jersey, v, bones)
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
			if look in ["cloth", "sleeve", "white", "red", "blue"] and (jersey or arms): a[Mesh.ARRAY_TEX_UV] = s[6]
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
		ResourceSaver.save(mesh, "res://models/%s.res" % name, ResourceSaver.FLAG_COMPRESS)
		print("%s: %d triangles in %d looks" % [name, total, looks.size()])
	quit()


func _prepare(k: int) -> void:
	done[k] = Cad.load_stl(jobs[k][2], Transform3D.IDENTITY, ERROR.get(jobs[k][1], 0.25 if new.has(jobs[k][1]) else 0.12))


## Where a point of a jersey lies for its pattern: metres to the right, and up the back along the same V as the team's stripe.
static func pattern_place(v: Vector3) -> Vector2:
	var up := (v - Vector3(0, 1.172, -0.080)).dot(Vector3(0, 415, -335).normalized())
	return Vector2(v.x, up - 0.034 * absf(v.x) / 0.42 + 0.034)


## Which bones carry a point: [first bone, second bone, share of the first, share of the second]. The trunk has the rest.
static func weights(part: String, is_arm: bool, v: Vector3, bones: Array[Transform3D]) -> Array:
	if part.begins_with("collar") or part == "neck": return [0, 0, 0.0, 0.0]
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
