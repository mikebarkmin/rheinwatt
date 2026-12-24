extends SceneTree
## What a bike's CAD parts need for the choice of tape and bottles. Run it after tools/import_bike.gd:
##   godot --headless --path . -s tools/bike_extras.gd
## - Bar tape gets its place along and round the bar: UV = (metres from where the drops begin, angle of the winding's edge there, in turns),
##   UV2 = (cosine, sine) of the angle. RiderKit's patterns read that; one minus the other is the place across the strip.
## - Bottles and their cage are drawn here: models/bottle_*.res, in their own axes, standing on the origin.

const Kit := preload("res://scripts/bike_kit.gd")
const Cad := preload("res://tools/cad_mesh.gd")
const DROPS := {"road": Vector3(207.5, -627, 805), "cross": Vector3(208.56, -514.68, 834.92)}      # where the drops begin, CAD mm, by cockpit
const ROUND := 32

## Outlines of the turned parts, [radius, height] in mm; "flat": how much narrower it is from side to side.
const BOTTLES := {
	"sport": {
		"bottle": [[0, 0], [32, 0], [35, 4], [35, 70], [33.5, 75], [30.5, 81], [30, 88], [30.5, 95], [33.5, 101], [35, 106], [35, 130], [33.5, 138], [28, 146], [0, 146]],
		"lid": [[0, 145], [29, 145], [29.5, 147], [29.5, 157], [28, 159], [13, 169], [12, 174], [0, 174]],
		"cap": [[0, 172], [9, 172], [7.5, 180], [10.5, 184], [10.5, 189], [8, 193], [0, 193]],
	},
	"wide": {
		"bottle": [[0, 0], [33, 0], [36, 4], [36, 96], [35, 101], [32, 105], [32, 117], [35, 121], [36, 126], [36, 146], [34, 151], [0, 151]],
		"lid": [[0, 150], [34, 150], [34, 163], [31, 168], [19, 174], [16, 180], [0, 180]],
		"cap": [[0, 178], [12, 178], [12, 190], [9.5, 197], [4, 199], [0, 199]],
	},
	"steel": {
		"bottle": [[0, 0], [32, 0], [34, 3], [34, 138], [33, 145], [29, 153], [24, 159], [23, 163], [0, 163]],
		"lid": [[0, 162], [25, 162], [26, 164], [26, 184], [24, 187], [0, 187]],
	},
	"aero": {
		"flat": 0.66,
		"bottle": [[0, 0], [33, 0], [36.5, 5], [36.5, 118], [35, 134], [29, 148], [22, 156], [0, 156]],
		"lid": [[0, 155], [23, 155], [23.5, 157], [23, 166], [17, 173], [0, 173]],
		"cap": [[0, 171], [12, 171], [10, 179], [13, 183], [13, 188], [10, 192], [0, 192]],
	},
}
## The cage, as rods and a strip on the frame's side (+y); the right half is mirrored.
const WIRE := [[-8, 38.5, 2], [-10, 38.5, 60], [-34, 22, 70], [-39, -8, 84], [-20, -34, 104], [0, -39.5, 108]]
const FOOT := [[-8, 38.5, 4], [-8, 38.5, -4], [-8, -14, -4], [0, -14, -4]]


func _init() -> void:
	for bike: String in Kit.BIKES:
		var name := "res://models/%s_body.res" % bike
		_tape(bike, name)
	for id: String in BOTTLES: _bottle(id)
	quit()


# --- tape

func _points(file: String, name: String) -> PackedVector3Array:
	var text := FileAccess.get_file_as_string(file)
	var at := text.find(name + " =")
	text = text.substr(at, text.find("\n", at) - at)
	var out := PackedVector3Array()
	for m in RegEx.create_from_string("\\[(-?[\\d.]+), (-?[\\d.]+), (-?[\\d.]+)\\]").search_all(text): out.append(Vector3(float(m.strings[1]), float(m.strings[2]), float(m.strings[3])))
	return out


## A smooth line through the points, with a frame that does not twist: [[point, metres, side, up]]
func _line(p: PackedVector3Array) -> Array:
	var n := p.size()
	var t := PackedFloat32Array([0.0])
	for i in range(1, n): t.append(t[-1] + p[i].distance_to(p[i - 1]))
	var out := []
	var gone := 0.0
	var side := Vector3.ZERO
	for i in n - 1:
		var h := t[i + 1] - t[i]
		var a := (p[i + 1] - p[i - 1]) / (t[i + 1] - t[i - 1]) if i > 0 else (p[1] - p[0]) / h
		var b := (p[i + 2] - p[i]) / (t[i + 2] - t[i]) if i < n - 2 else (p[i + 1] - p[i]) / h
		for k in 40:
			var u := k / 40.0
			var c := p[i].cubic_interpolate(p[i + 1], p[i + 1] - a * h * 2.0, p[i] + b * h * 2.0, u)      # Hermite, written as Catmull-Rom
			if not out.is_empty(): gone += c.distance_to(out[-1][0])
			out.append([c, gone / 1000.0, Vector3.ZERO, Vector3.ZERO])
	for i in out.size():
		var along: Vector3 = (out[mini(i + 1, out.size() - 1)][0] - out[maxi(i - 1, 0)][0]).normalized()
		side = (Vector3.UP if side == Vector3.ZERO else side).slide(along).normalized()
		out[i][2] = side
		out[i][3] = along.cross(side)
	return out


## The nearest place on the line: [index, distance in mm, angle]
func _near(line: Array, v: Vector3) -> Array:
	var best := 0
	var far := INF
	for i in line.size():
		var d: float = line[i][0].distance_squared_to(v)
		if d < far:
			far = d
			best = i
	var off: Vector3 = v - line[best][0]
	return [best, sqrt(far), atan2(off.dot(line[best][3]), off.dot(line[best][2]))]


func _tape(bike: String, name: String) -> void:
	var cockpit: String = Kit.BIKES[bike].cockpit
	var folder := "res://art/%s_bike/" % cockpit
	var line := _line(_points(folder + "tape.part.txt", "left_grip"))
	var from: float = line[_near(line, DROPS[cockpit])[0]][1]
	# where the edge of the winding lies: turns = metres / pitch + rest, by the first turns on the straight part and then point by point
	var edge := _points(folder + "tape_edge.part.txt", "left_edge")
	if FileAccess.file_exists(folder + "tape_edge_orange.part.txt"): edge.append_array(_points(folder + "tape_edge_orange.part.txt", "left_edge"))
	var knots := []                  # [metres, angle of the edge without jumps]
	var last := 0.0
	for v in edge:
		var q := _near(line, v)
		var angle: float = last + angle_difference(last, q[2])
		if not knots.is_empty() and line[q[0]][1] < knots[-1][0]: continue
		knots.append([line[q[0]][1], angle])
		last = angle
	var even := [knots[0]]
	for k: Array in knots: if absf(k[1] - even[-1][1]) >= TAU * 0.3: even.append(k)
	knots = even
	print("%s: %.0f mm of tape on each side, %.1f turns of %.1f mm" % [bike, line[-1][1] * 1000.0, absf(knots[-1][1] - knots[0][1]) / TAU, (knots[-1][0] - knots[0][0]) * 1000.0 / absf(knots[-1][1] - knots[0][1]) * TAU])
	var mesh: ArrayMesh = load(name)
	var to := ArrayMesh.new()
	var worst := Vector2(INF, 0.0)
	for s in mesh.get_surface_count():
		var look := mesh.surface_get_name(s)
		var a := mesh.surface_get_arrays(s)
		if look in ["tape", "orange_tape", "line", "line_orange"]:
			var uv := PackedVector2Array()
			var uv2 := PackedVector2Array()
			for v: Vector3 in a[Mesh.ARRAY_VERTEX]:
				var cad := Vector3(absf(v.x), v.z, v.y) * 1000.0      # the right side is the left one's mirror image
				var q := _near(line, cad)
				var next: Array = line[mini(q[0] + 1, line.size() - 1)]
				var step: Vector3 = next[0] - line[q[0]][0]
				var metres: float = line[q[0]][1] + ((cad - line[q[0]][0]).dot(step.normalized()) / 1000.0 if q[0] < line.size() - 1 else 0.0)
				if look == "tape" and q[0] > 5 and q[0] < line.size() - 6: worst = Vector2(minf(worst.x, q[1]), maxf(worst.y, q[1]))
				var k := 0
				while k < knots.size() - 2 and knots[k + 1][0] < metres: k += 1
				uv.append(Vector2(metres - from, lerpf(knots[k][1], knots[k + 1][1], (metres - knots[k][0]) / maxf(knots[k + 1][0] - knots[k][0], 0.0001)) / TAU))
				uv2.append(Vector2(cos(q[2]), sin(q[2])))
			a[Mesh.ARRAY_TEX_UV] = uv
			a[Mesh.ARRAY_TEX_UV2] = uv2
		to.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a, [], {}, Mesh.ARRAY_CUSTOM_RGB_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT)
		to.surface_set_name(s, look)
	print("%s: the surface lies %.1f to %.1f mm from the middle of the bar" % [bike, worst.x, worst.y])
	ResourceSaver.save(to, name, ResourceSaver.FLAG_COMPRESS)


# --- bottles

func _bottle(id: String) -> void:
	var kind: Dictionary = BOTTLES[id]
	var flat: float = kind.get("flat", 1.0)
	var mesh := ArrayMesh.new()
	for part: String in ["bottle", "lid", "cap", "cage"]:
		var tris := PackedVector3Array()
		if kind.has(part): _turned(tris, kind[part], flat)
		if part == "cap" and not kind.has(part): _rod(tris, [[-15, 0, 184], [-15, 0, 198], [-8, 0, 206], [8, 0, 206], [15, 0, 198], [15, 0, 184]], 3.2)      # the loop of the steel one
		if part == "cage":
			for mirror: float in [-1.0, 1.0]:
				for rod: Array in [WIRE, FOOT]: _rod(tris, rod.map(func(p: Array) -> Array: return [p[0] * mirror * (lerpf(flat, 1.0, 0.25) if absf(p[0]) > 12.0 else 1.0), p[1], p[2]]), 2.75)
			_box(tris, Vector3(-10, 37, -9), Vector3(10, 42, 81))
		var file := "user://part.stl"
		_write(file, tris)
		var d: Array = Cad.load_stl(file, Transform3D.IDENTITY, 0.12)
		var a := []
		a.resize(Mesh.ARRAY_MAX)
		a[Mesh.ARRAY_VERTEX] = d[0]
		a[Mesh.ARRAY_NORMAL] = d[1]
		a[Mesh.ARRAY_CUSTOM0] = d[2]
		a[Mesh.ARRAY_INDEX] = d[3]
		var uv := PackedVector2Array()
		var uv2 := PackedVector2Array()
		for v: Vector3 in d[0]:
			uv.append(Vector2(v.y, 0.0))
			var round_it := Vector2(v.x / flat, v.z)
			uv2.append(round_it.normalized() if round_it.length() > 0.0001 else Vector2.RIGHT)
		a[Mesh.ARRAY_TEX_UV] = uv
		a[Mesh.ARRAY_TEX_UV2] = uv2
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a, [], {}, Mesh.ARRAY_CUSTOM_RGB_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT)
		mesh.surface_set_name(mesh.get_surface_count() - 1, part)
	DirAccess.remove_absolute("user://part.stl")
	print("bottle %s: %s mm" % [id, (mesh.get_aabb().size * 1000.0).round()])
	ResourceSaver.save(mesh, "res://models/bottle_%s.res" % id, ResourceSaver.FLAG_COMPRESS)


func _turned(tris: PackedVector3Array, outline: Array, flat: float) -> void:
	var at := func(p: Array, k: int) -> Vector3: return Vector3(p[0] * flat * cos(k % ROUND * TAU / ROUND), p[0] * sin(k % ROUND * TAU / ROUND), p[1])
	for i in outline.size() - 1:
		for k in ROUND:
			var a: Vector3 = at.call(outline[i], k)
			var b: Vector3 = at.call(outline[i], k + 1)
			var c: Vector3 = at.call(outline[i + 1], k)
			var d: Vector3 = at.call(outline[i + 1], k + 1)
			if a != b: tris.append_array([a, b, d])
			if c != d: tris.append_array([a, d, c])


## A bent rod through the points, with a rounded path and closed ends.
func _rod(tris: PackedVector3Array, points: Array, radius: float) -> void:
	var p := points.map(func(q: Array) -> Vector3: return Vector3(q[0], q[1], q[2]))
	var way: Array[Vector3] = [p[0]]
	for i in range(1, p.size() - 1):
		var r := minf(7.0, minf(p[i].distance_to(p[i - 1]), p[i].distance_to(p[i + 1])) * 0.45)
		var a: Vector3 = p[i] + (p[i - 1] - p[i]).normalized() * r
		var b: Vector3 = p[i] + (p[i + 1] - p[i]).normalized() * r
		for k in 5: way.append(a.lerp(p[i], k / 4.0).lerp(p[i].lerp(b, k / 4.0), k / 4.0))
	way.append(p[-1])
	var side := Vector3.ZERO
	var rings := []
	for i in way.size():
		var along := (way[mini(i + 1, way.size() - 1)] - way[maxi(i - 1, 0)]).normalized()
		side = (along.cross(Vector3(0.3, 0.5, 0.8)) if side == Vector3.ZERO else side).slide(along).normalized()
		var up := along.cross(side)
		rings.append(range(8).map(func(k: int) -> Vector3: return way[i] + (side * cos(k * TAU / 8) + up * sin(k * TAU / 8)) * radius))
	for i in rings.size() - 1:
		for k in 8: tris.append_array([rings[i][k], rings[i][(k + 1) % 8], rings[i + 1][(k + 1) % 8], rings[i][k], rings[i + 1][(k + 1) % 8], rings[i + 1][k]])
	for k in 8: tris.append_array([way[0], rings[0][(k + 1) % 8], rings[0][k], way[-1], rings[-1][k], rings[-1][(k + 1) % 8]])


func _box(tris: PackedVector3Array, a: Vector3, b: Vector3) -> void:
	var c := func(i: int) -> Vector3: return Vector3(b.x if i & 1 else a.x, b.y if i & 2 else a.y, b.z if i & 4 else a.z)
	for q: Array in [[0, 2, 3, 1], [4, 5, 7, 6], [0, 1, 5, 4], [2, 6, 7, 3], [0, 4, 6, 2], [1, 3, 7, 5]]:
		tris.append_array([c.call(q[0]), c.call(q[1]), c.call(q[2]), c.call(q[0]), c.call(q[2]), c.call(q[3])])


func _write(file: String, tris: PackedVector3Array) -> void:
	var f := FileAccess.open(file, FileAccess.WRITE)
	var head := PackedByteArray()
	head.resize(80)
	f.store_buffer(head)
	f.store_32(tris.size() / 3)
	for i in range(0, tris.size(), 3):
		for v: Vector3 in [Vector3.ZERO, tris[i], tris[i + 1], tris[i + 2]]:
			for x in 3: f.store_float(v[x])
		f.store_16(0)
	f.close()
