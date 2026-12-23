extends SceneTree
## Pictures of the buildings alone, without a ride:
##   godot --path . -s tools/houses_shot.gd -- OUT_DIR types                     a made-up street with every use
##   godot --path . -s tools/houses_shot.gd -- OUT_DIR load                      120 chunks of 100 surveyed houses: speed
##   godot --path . -s tools/houses_shot.gd -- OUT_DIR map OVERPASS.json LAT,LON,HEADING[,EYE] ...
##        (OVERPASS.json,SURVEY.json takes the houses from a file of surveyed ones, with roofs as outlines)
##   godot --path . -s tools/houses_shot.gd -- OUT_DIR city [DIR] [OVERPASS.json] LAT,LON,HEADING[,EYE] ...   the measured city
## HEADING in degrees, 0 is north, 90 east. EYE is the camera's height, 1.5 m if left out.
const LAT0 := 51.24
const LON0 := 6.75
const R := 6371000.0
const SIZE := 96.0
var mat := ShaderMaterial.new()
var out := ""
var cam := Camera3D.new()


func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	var a := OS.get_cmdline_user_args()
	out = a[0]
	mat.shader = load("res://shaders/facade.gdshader")
	_light()
	root.add_child(cam)
	cam.fov = 68
	cam.far = 1500
	match a[1]:
		"types": await _types()
		"load": await _load()
		"map": await _map(a[2], a.slice(3))
		"city": await _city(a.slice(2))
	quit()


## The same sun, sky and haze as in World.
func _light() -> void:
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-44, 52, 0)
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 80
	root.add_child(sun)
	var e := Environment.new()
	e.background_mode = Environment.BG_SKY
	e.sky = Sky.new()
	var sm := ShaderMaterial.new()
	sm.shader = load("res://shaders/sky.gdshader")
	e.sky.sky_material = sm
	e.ambient_light_source = Environment.AMBIENT_SOURCE_DISABLED
	e.fog_enabled = true
	e.fog_mode = Environment.FOG_MODE_DEPTH
	e.fog_depth_begin = 160
	e.fog_depth_end = 470
	e.fog_depth_curve = 1.4
	e.fog_light_color = Color(0.50, 0.82, 0.95)
	e.fog_sky_affect = 0.0
	var we := WorldEnvironment.new()
	we.environment = e
	root.add_child(we)


func _plate(from: Vector2, to: Vector2, y: float, c: Color) -> void:
	var m := MeshInstance3D.new()
	var p := PlaneMesh.new()
	p.size = Vector2(to.x - from.x, to.y - from.y)
	m.mesh = p
	var s := ShaderMaterial.new()
	s.shader = load("res://shaders/cel.gdshader")
	s.set_shader_parameter("col", c)
	m.material_override = s
	m.position = Vector3((from.x + to.x) / 2, y, (from.y + to.y) / 2)
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(m)


func _strip(line: Array, wide: float, y: float, c: Color) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_normal(Vector3.UP)
	var o: Vector2 = (line[1] - line[0]).orthogonal().normalized() * wide / 2.0
	var p := [line[0] - o, line[1] - o, line[1] + o, line[0] + o]
	for i in [0, 2, 1, 0, 3, 2]:
		st.add_vertex(Vector3(p[i].x, y, p[i].y))
	var m := MeshInstance3D.new()
	m.mesh = st.commit()
	var s := ShaderMaterial.new()
	s.shader = load("res://shaders/cel.gdshader").duplicate()
	s.shader.code = s.shader.code.replace("specular_disabled;", "specular_disabled, cull_disabled;")
	s.set_shader_parameter("col", c)
	m.material_override = s
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(m)


func _show(made: Dictionary, at: Vector3) -> int:
	if made.arrays.is_empty():
		return 0
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, made.arrays)
	var m := MeshInstance3D.new()
	m.mesh = mesh
	m.material_override = mat
	m.position = at
	root.add_child(m)
	for s in made.signs:
		var l := Label3D.new()
		l.text = s[0]
		l.font_size = 64
		l.pixel_size = s[4] / 64.0
		l.outline_size = 14
		l.modulate = [Color.WHITE, Color("d8ffe4"), Color("ffe9c4"), Color("ffe3b0"), Color("fff2c0"), Color.WHITE, Color("dfe9ff"), Color("dff3ff"), Color("f4ecff")][s[3]]
		l.outline_modulate = [Color("1b1830"), Color("0f6b3c"), Color("5a2417"), Color("6b4216"), Color("5b1f2c"), Color("1b1830"), Color("1c3568"), Color("1f4f66"), Color("3d2a5c")][s[3]]
		l.position = at + s[1]
		l.rotation.y = s[2]
		root.add_child(l)
	return made.arrays[Mesh.ARRAY_INDEX].size() / 3


func _shoot(name: String, from: Vector3, to: Vector3) -> void:
	cam.position = from
	cam.look_at(to)
	cam.current = true
	for i in 6:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/%s.png" % [out, name])
	var n := Engine.get_frames_drawn()
	var t := Time.get_ticks_usec()
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	await create_timer(1.5).timeout
	print("%s: %.0f fps, %d triangles in the picture, %d calls" % [name, (Engine.get_frames_drawn() - n) * 1e6 / (Time.get_ticks_usec() - t),
		RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME), RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)])


# --- a street with everything

## [use, width, depth, height, storeys, roof] for one side of the street
static func _row(k: int) -> Array:
	return [
		[[1, 11, 13, 19, 4, "gabled"], [1, 9, 13, 18, 4, "gabled"], [1, 13, 13, 19.5, 4, "mansard"], [1, 12, 13, 17, 5, "gabled"], [1, 14, 12, 15, 5, "flat"], [-1, 8],
			[3, 26, 18, 5.5, 1, "flat"], [-1, 8], [2, 34, 15, 25, 7, "flat"], [-1, 9], [5, 14, 30, 19, 1, "gabled"], [-1, 9], [9, 38, 16, 18, 5, "flat"]],
		[[0, 7, 10, 9, 2, "gabled"], [0, 7, 10, 9, 2, "gabled"], [0, 7, 10, 9.2, 2, "gabled"], [7, 3.2, 6, 2.7, 1, "flat"], [-1, 5], [0, 11, 9, 8.5, 2, "hipped"], [-1, 3], [7, 9, 6, 2.6, 1, "flat"], [-1, 4], [4, 30, 22, 8, 1, "flat"], [-1, 7],
			[6, 32, 14, 12, 3, "flat"], [-1, 8], [8, 18, 14, 21, 6, "flat"], [-1, 8], [10, 30, 14, 13, 2, "gabled"], [-1, 8], [11, 28, 18, 12, 2, "flat"]]][k]


## Turns a box into a measured house: gables included, roof triangles and wall outlines.
static func measured(id: int, use: int, x: float, z: float, w: float, d: float, tall: float, pitched: bool) -> Dictionary:
	var e := tall * 0.72 if pitched else tall
	var y := 38.0
	var ring := PackedVector2Array([Vector2(x, z), Vector2(x + w, z), Vector2(x + w, z + d), Vector2(x, z + d)])
	var g := func(i: int, h: float) -> Vector3: return Vector3(ring[i].x, y + h, ring[i].y)
	var m0 := Vector3(x, y + tall, z + d / 2)
	var m1 := Vector3(x + w, y + tall, z + d / 2)
	var walls: Array[PackedVector3Array] = [
		PackedVector3Array([g.call(1, 0), g.call(0, 0), g.call(0, e), g.call(1, e)]), PackedVector3Array([g.call(3, 0), g.call(2, 0), g.call(2, e), g.call(3, e)]),
		PackedVector3Array([g.call(2, 0), g.call(1, 0), g.call(1, e), m1, g.call(2, e)] if pitched else [g.call(2, 0), g.call(1, 0), g.call(1, e), g.call(2, e)]),
		PackedVector3Array([g.call(0, 0), g.call(3, 0), g.call(3, e), m0, g.call(0, e)] if pitched else [g.call(0, 0), g.call(3, 0), g.call(3, e), g.call(0, e)])]
	var roof := PackedVector3Array()
	var tris := [[g.call(0, e), m1, g.call(1, e)], [g.call(0, e), m0, m1], [g.call(2, e), m0, g.call(3, e)], [g.call(2, e), m1, m0]] if pitched else [[g.call(0, e), g.call(2, e), g.call(1, e)], [g.call(0, e), g.call(3, e), g.call(2, e)]]
	for t in tris: roof.append_array(PackedVector3Array(t))
	return {id = id, use = use, ring = ring, base = y, tall = tall, roof = roof, walls = walls}


func _types() -> void:
	_plate(Vector2(-60, -150), Vector2(300, 150), 0.0, Color("8fca6a"))
	_plate(Vector2(-60, -9.0), Vector2(300, 9.0), 0.02, Color("b9bac6"))
	_plate(Vector2(-60, -4.5), Vector2(300, 4.5), 0.05, Color("7c829c"))
	var houses := []
	var pois := []
	for side in 2:
		var x := 0.0
		for r in _row(side):
			if r[0] >= 0:
				var id: int = 1000 + houses.size() * 7 + side
				if houses.size() % 3 == 1:       # every third one as if surveyed
					houses.append(measured(id, r[0], x, -9.0 - r[2] if side == 0 else 9.0, r[1], r[2], r[3], r[5] != "flat"))
				else:
					var z: float = -9.0 - r[2] if side == 0 else 9.0
					houses.append({id = id, use = r[0], ring = PackedVector2Array([Vector2(x, z), Vector2(x + r[1], z), Vector2(x + r[1], z + r[2]), Vector2(x, z + r[2])]), tall = r[3], levels = float(r[4]), shape = r[5]})
			x += r[1]
	pois = [[Vector2(16, -11), "Adler Apotheke", "pharmacy"], [Vector2(38, -11), "Bäckerei Hinkel", "bakery"], [Vector2(50, -12), "Café Muggel", "cafe"], [Vector2(80, -12), "Supermarkt", "supermarket"], [Vector2(160, 12), "Hotel am Rhein", "hotel"]]
	var t := Time.get_ticks_usec()
	var made := Houses.build(houses, [[1, Vector2(26, 7), Vector2(40, 7), 1.5, 0.45, Color("3f9d4c")]], pois, Transform3D(Basis(), Vector3(0, 0, 0)), func(_x, _z): return 0.0, [[Vector2(-60, 0), Vector2(300, 0)]])
	print("%d houses in %.2f ms" % [houses.size(), (Time.get_ticks_usec() - t) / 1000.0])
	print(_show(made, Vector3.ZERO), " triangles, signs: ", made.signs)
	for v in [["flats", Vector3(2, 1.5, 3.5), Vector3(24, 6, -9)], ["flats2", Vector3(30, 1.5, 4), Vector3(48, 6, -9)], ["shop", Vector3(66, 1.5, 6), Vector3(82, 3, -9)], ["office", Vector3(96, 1.5, 7), Vector3(122, 9, -9)], ["church", Vector3(128, 1.5, 7), Vector3(150, 8, -9)], ["hospital", Vector3(160, 1.5, 7), Vector3(185, 7, -9)],
			["homes", Vector3(0, 1.5, -5), Vector3(18, 3.5, 9)], ["homes2", Vector3(24, 1.5, -6), Vector3(42, 3, 9)], ["works", Vector3(50, 1.5, -6), Vector3(68, 3, 9)], ["school", Vector3(86, 1.5, -6), Vector3(110, 5, 9)], ["hotel", Vector3(120, 1.5, -6), Vector3(140, 8, 9)], ["station", Vector3(150, 1.5, -6), Vector3(172, 5, 9)], ["culture", Vector3(188, 1.5, -6), Vector3(212, 5, 9)],
			["along", Vector3(-20, 3.0, 1.5), Vector3(60, 5, 0)], ["above", Vector3(-25, 32, 22), Vector3(70, 0, -4)]]:
		await _shoot(v[0], v[1], v[2])


## Far more than the city has: how fast is it at the limit?
func _load() -> void:
	_plate(Vector2(-600, -600), Vector2(600, 600), 0.0, Color("b9bac6"))
	var spent := []
	var tris := 0
	var chunks := 0
	for x in range(-6, 6):
		for y in range(-5, 5):
			var list := []
			var streets := []
			for row in 5:
				var z := row * 19.2
				streets.append([Vector2(-20, z), Vector2(116, z)])
				for k in 10:
					for side in 2:
						var tall := 14.0 + (k * 7 + row * 3) % 5
						list.append(measured((x + 50) * 100000 + (y + 50) * 1000 + row * 20 + k * 2 + side, [1, 1, 0, 3, 1, 2, 1, 1, 8, 4][(k + row) % 10], k * 9.6, z + (4.0 if side else 10.0), 9.6, 5.8, tall, k % 3 > 0))
			var t := Time.get_ticks_usec()
			var made := Houses.build(list, [], [], Transform3D(), func(_x, _z): return 0.0, streets)
			spent.append((Time.get_ticks_usec() - t) / 1000.0)
			tris += _show(made, Vector3(x * SIZE, 0, y * SIZE))
			chunks += 1
	spent.sort()
	print("%d chunks of 100 houses, %d triangles, %d a chunk, built in %.1f ms (middle), %.1f ms (worst)" % [chunks, tris, tris / chunks, spent[chunks / 2], spent[-1]])
	await _shoot("load_street", Vector3(0, 1.5, 0), Vector3(20, 3, 0))
	await _shoot("load_above", Vector3(-40, 60, 0), Vector3(200, 0, 60))


# --- real footprints

static func place(lat: float, lon: float) -> Vector2:
	return Vector2(deg_to_rad(lon - LON0) * R * cos(deg_to_rad(LAT0)), -deg_to_rad(lat - LAT0) * R)


static func _colour(text: String) -> Color:
	var c := Color.from_string(text.strip_edges(), Color("d9d0bd"))
	c.s = minf(c.s, 0.5)
	return c.lerp(Color.WHITE, 0.18)


func _map(files: String, views: Array) -> void:
	var osm := _read_map(files.get_slice(",", 0))
	var houses: Array = osm[0]
	if files.contains(","):
		houses = _survey(files.get_slice(",", 1))
	print(houses.size(), " houses")
	var get_houses := func(box: Rect2) -> Array: return houses.filter(func(h): return box.has_point(h.ring[0]))
	await _views(views, get_houses, osm[1], osm[2], func(_p): return 0.0)


## [houses, pieces of street, names] from an answer of the Overpass server.
static func _read_map(file: String) -> Array:
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(file))
	var houses := []
	var streets := []
	var pois := []
	for e: Dictionary in data.elements:
		var tags: Dictionary = e.get("tags", {})
		if e.type == "node":
			var kind: String = tags.get("shop", tags.get("amenity", tags.get("tourism", tags.get("healthcare", ""))))
			if tags.has("name") and kind != "":
				pois.append([place(e.lat, e.lon), tags.name, kind])
			continue
		if e.type != "way" or not e.has("geometry"):
			continue
		var line := PackedVector2Array()
		for g in e.geometry:
			line.append(place(g.lat, g.lon))
		if tags.get("highway", "") in ["primary", "secondary", "tertiary", "residential", "living_street", "unclassified", "pedestrian"]:
			for i in range(1, line.size()):
				streets.append([line[i - 1], line[i]])
		elif tags.get("building", "no") != "no" and line.size() > 3:
			line.resize(line.size() - 1)
			var area := 0.0
			for i in line.size(): area += (line[i] - line[0]).cross(line[(i + 1) % line.size()] - line[0]) / 2.0
			var use := Houses.use_of(tags, absf(area))
			var levels := str(tags.get("building:levels", "")).to_float()
			if levels < 1.0: levels = {Houses.Use.HOME: 2, Houses.Use.FLATS: 4, Houses.Use.OFFICE: 5, Houses.Use.GARAGE: 1, Houses.Use.SHOP: 1, Houses.Use.WORKS: 2}.get(use, 3)
			var shape: String = tags.get("roof:shape", "")
			var tall := levels * 3.3 + (3.0 if shape != "flat" and use in [0, 1] else 0.3) if use != Houses.Use.GARAGE else 2.7
			if str(tags.get("height", "")).to_float() > 2.0: tall = str(tags.height).to_float()
			var h := {id = int(e.id), use = use, ring = line, tall = tall, levels = levels, shape = shape}
			if tags.has("building:colour"): h.wall = _colour(tags["building:colour"])
			if tags.has("roof:colour"): h.roof = _colour(tags["roof:colour"])
			houses.append(h)
	return [houses, streets, pois]


static func _survey(file: String) -> Array:
	var out := []
	var v3 := func(p: Array) -> Vector3: return Vector3(p[0], p[1], p[2])
	for h: Dictionary in JSON.parse_string(FileAccess.get_file_as_string(file)):
		h.ring = PackedVector2Array(h.ring.map(func(p): return Vector2(p[0], p[1])))
		h.id = int(h.id)
		h.use = int(h.use)
		var walls: Array[PackedVector3Array] = []
		for w in h.walls: walls.append(PackedVector3Array(w.map(v3)))
		h.walls = walls
		var roof := PackedVector3Array()
		for r in h.roof:
			var p := PackedVector3Array(r.map(v3))
			var idx := Geometry2D.triangulate_polygon(PackedVector2Array(r.map(func(q): return Vector2(q[0], q[2]))))
			for i in range(0, idx.size(), 3):
				var turned := (p[idx[i + 1]] - p[idx[i]]).cross(p[idx[i + 2]] - p[idx[i]]).y < 0.0
				roof.append_array([p[idx[i]], p[idx[i + (2 if turned else 1)]], p[idx[i + (1 if turned else 2)]]])
		h.roof = roof
		out.append(h)
	return out


## The ground around a place, streets left out.
func _land(here: Vector2, y0: float, ground: Callable) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for y in range(-64, 65):
		for x in range(-64, 65):
			var p := Vector2(x, y) * 8.0
			st.set_normal(Vector3.UP)
			st.add_vertex(Vector3(p.x, ground.call(here + p) - y0 - 0.05, p.y))
	for y in 128:
		for x in 128:
			var i := y * 129 + x
			for k in [0, 1, 130, 0, 130, 129]: st.add_index(i + k)
	var m := MeshInstance3D.new()
	m.mesh = st.commit()
	var s := ShaderMaterial.new()
	s.shader = load("res://shaders/cel.gdshader")
	s.set_shader_parameter("col", Color("b4b6bd"))
	m.material_override = s
	root.add_child(m)


func _city(args: Array) -> void:
	var city: Variant
	if ResourceLoader.exists("res://scripts/city.gd"):
		var script: GDScript = load("res://scripts/city.gd")
		city = script.open(args.pop_front()) if args[0].contains("/") and not args[0].ends_with(".json") else script.open()
	if city == null:
		print("no city data here")
		return
	var osm := [[], [], []]
	if args[0].ends_with(".json"):
		osm = _read_map(args.pop_front())
	await _views(args, func(box): return city.houses(box), osm[1], osm[2], func(p): return city.height(p))


func _views(views: Array, houses: Callable, streets: Array, pois: Array, ground: Callable) -> void:
	for v: String in views:
		for c in root.get_children():
			if c is MeshInstance3D or c is Label3D: c.queue_free()
		await process_frame
		var a := v.split_floats(",")
		var here := place(a[0], a[1])
		var eye := a[3] if a.size() > 3 else 1.5
		var turn := deg_to_rad(a[2])
		var look := Vector2(sin(turn), -cos(turn))
		var y0: float = ground.call(here)
		var flat: bool = ground.call(here + Vector2(50, 0)) == y0 and y0 == 0.0
		if flat: _plate(Vector2(-600, -600), Vector2(600, 600), -0.05, Color("a5cf86"))
		else: _land(here, y0, ground)
		for s in streets if flat else []:
			if here.distance_to(s[0]) < 480.0:
				_strip([s[0] - here, s[1] - here], 11.0, -0.02, Color("b9bac6"))
				_strip([s[0] - here, s[1] - here], 6.0, 0.02, Color("7c829c"))
		var middle := Vector2i((here / SIZE).floor())
		var count := 0
		var tris := 0
		var most := 0
		var chunks := 0
		var spent := 0.0
		var worst := 0.0
		var signs := 0
		for x in range(-5, 6):
			for y in range(-5, 6):
				var o := Vector2(middle + Vector2i(x, y)) * SIZE
				if (o + Vector2.ONE * SIZE / 2.0).distance_to(here) > 520.0:
					continue
				var box := Rect2(o, Vector2.ONE * SIZE)
				var list: Array = houses.call(box)
				var ways := streets.filter(func(s): return box.grow(40.0).has_point(s[0]) or box.grow(40.0).has_point(s[1]) or box.intersects(Rect2(s[0], Vector2.ZERO).expand(s[1])))
				var names := pois.filter(func(p): return box.has_point(p[0]))
				var t := Time.get_ticks_usec()
				var made := Houses.build(list, [], names, Transform3D(Basis(), Vector3(-o.x, -y0, -o.y)), func(lx, lz): return ground.call(o + Vector2(lx, lz)) - y0, ways)
				var ms := (Time.get_ticks_usec() - t) / 1000.0
				spent += ms
				worst = maxf(worst, ms)
				count += list.size()
				signs += made.signs.size()
				chunks += 1
				var n := _show(made, Vector3(o.x - here.x, 0, o.y - here.y))
				tris += n
				most = maxi(most, n)
		print("%s: %d chunks, %d houses, %d signs, %d triangles (most in one chunk %d), built in %.1f ms a chunk, worst %.1f ms" % [v, chunks, count, signs, tris, most, spent / chunks, worst])
		var from := Vector3(0, eye, 0)
		await _shoot("view_%s" % v.replace(",", "_"), from, from + Vector3(look.x, 0.06 if eye < 5.0 else -0.35, look.y) * 10.0)
