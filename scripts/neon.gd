class_name Neon
## Neon tubes on the frame and in the wheels, chosen in the wardrobe. The future bike has lines of its own, which only get the glow.
const TUBE := preload("res://shaders/neon.gdshader")
const HALO := preload("res://shaders/neon_halo.gdshader")
const THICK := 0.0022
const WIDE := 0.030                # of the glow
const SIDE := 0.0165               # of a ring, from the middle of the wheel
const DEEP := 0.052                # of a ring below the tread


## [frame, wheels]: which of them shine
static func lit(bike: String, wear: Dictionary) -> Array[bool]:
	var model: String = wear.neon.model if wear else "own"
	if model == "own": model = "both" if BikeKit.BIKES[bike].has("lights") else "none"
	return [model in ["frame", "both"], model in ["wheels", "both"]]


static func on_frame(bike: String, to: Node3D, wear: Dictionary) -> void:
	if not lit(bike, wear)[0]: return
	for half: Array in BikeKit.BIKES[bike].neon:
		for s: int in [1, -1] if half[0].x > 0.0 else [1]:
			_put(to, half.map(func(p: Vector3) -> Vector3: return p * Vector3(s, 1, 1)), false, RiderKit.colour(wear, "neon", 0), bike)


static func on_wheel(bike: String, to: Node3D, wear: Dictionary) -> void:
	if not lit(bike, wear)[1]: return
	var r: float = BikeKit.BIKES[bike].wheel - DEEP
	for s: int in [1, -1]:
		var ring := []
		for i in 48: ring.append(Vector3(s * SIDE, cos(i * TAU / 48) * r, sin(i * TAU / 48) * r))
		_put(to, ring, true, RiderKit.colour(wear, "neon", 1), bike)


static func _put(to: Node3D, path: Array, closed: bool, tint: Color, bike: String) -> void:
	for part: Array in [[TUBE, THICK, 6], [HALO, WIDE, 10]]:
		if part[0] == TUBE and BikeKit.BIKES[bike].has("lights"): continue
		var i := MeshInstance3D.new()
		i.name = "neon"
		i.mesh = _tube(path, closed, part[1], part[2])
		var m := ShaderMaterial.new()
		m.shader = part[0]
		m.set_shader_parameter("tint", tint)
		i.material_override = m
		i.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if part[0] == HALO:
			i.set_meta("glow", true)
			i.extra_cull_margin = 0.2
		to.add_child(i, true)


## A round tube along the points, with round ends unless it is closed.
static func _tube(path: Array, closed: bool, r: float, sides: int) -> ArrayMesh:
	var rings := []            # [middle, radius, along, how much the normal looks along]
	var n := path.size()
	for i in n:
		var a: Vector3 = path[posmod(i - 1, n)] if closed else path[maxi(i - 1, 0)]
		var b: Vector3 = path[posmod(i + 1, n)] if closed else path[mini(i + 1, n - 1)]
		var way := (b - a).normalized()
		if not closed and i == 0:
			for k: float in [1.0, 0.75, 0.4]: rings.append([path[i] - way * r * k, r * sqrt(1.0 - k * k), way, -k])
		rings.append([path[i], r, way, 0.0])
		if not closed and i == n - 1:
			for k: float in [0.4, 0.75, 1.0]: rings.append([path[i] + way * r * k, r * sqrt(1.0 - k * k), way, k])
	if closed: rings.append(rings[0])
	var points := PackedVector3Array()
	var normals := PackedVector3Array()
	var index := PackedInt32Array()
	for q: Array in rings:
		var u: Vector3 = q[2].cross(Vector3.RIGHT).normalized()
		var v: Vector3 = q[2].cross(u)
		for k in sides:
			var out: Vector3 = u * cos(k * TAU / sides) + v * sin(k * TAU / sides)
			points.append(q[0] + out * q[1])
			normals.append((out * sqrt(1.0 - q[3] * q[3]) + q[2] * q[3]).normalized())
	for i in rings.size() - 1:
		for k in sides:
			var a := i * sides + k
			var b := i * sides + (k + 1) % sides
			index.append_array([a, a + sides, b, b, a + sides, b + sides])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_INDEX] = index
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh
