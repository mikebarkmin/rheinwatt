class_name World extends Node3D
## Streams the land and the road around the rider, so routes can be any length.

const VIEW := 5               # terrain chunks in each direction
const ROAD_CHUNK := 40.0
const ROAD_AHEAD := 640.0
const ROAD_BEHIND := 260.0
const RECENTRE := 1500.0
const BLUE := Color("2456c9")
const YELLOW := Color("ffd23c")
const INK := Color("171329")

var route: Route
var builder: ChunkBuilder
var chunks := {}              # Vector2i -> Node3D
var jobs := {}                # Vector2i -> [task id, result holder]
var roads := {}               # int -> Node3D
var worn := {}                # pieces of road to build again
var _span := Vector2(0.0, INF)
var paved := false            # all pieces are there
var _road_v := PackedVector3Array()
var _road_n := PackedVector3Array()
var _road_c := PackedColorArray()
var _road_uv := PackedVector2Array()
var backdrop := Node3D.new()
var mountains: Array[Node3D] = []

var real := false             # surroundings from OpenStreetMap instead of imagination
var source := OsmSource.new()
var lands: Array[OsmLand] = []
var stale := {}               # chunks to build again because the map has arrived
var horizon: Horizon
var air := Environment.new()
var focus: Variant = null     # fly mode: the point (city metres, height) around which the land is loaded instead of the rider
var town: CityMap             # the offline city map, while riding inside it
var marks := {}               # landmark -> node
var _mark_job := []           # [task, id] while its mesh is being made
var credit := Label.new()
var facade_mat := ShaderMaterial.new()
var lamp: Mesh

var ground_mat: ShaderMaterial
var road_mat: ShaderMaterial
var trunk_mat := Cyclist.cel(Color("8b5a44"), 0, 2.0)
var rock_mat := Cyclist.cel(Color("a7adc4"), 0, 2.0)
var tuft_mat := Cyclist.cel(Color.WHITE, 0, 0)
var flower_mat := Cyclist.cel(Color.WHITE, 0, 0)
var verge_mat := Cyclist.cel(Color.WHITE, 0, 0)
var meadow: Mesh
var corn: Mesh
var _verge := []                # pieces of the strip beside the road being made
var crown_mats: Array[ShaderMaterial] = []
var crowns: Array[Mesh] = []
var trunk: Mesh
var far_crowns: Array[Mesh] = []   # the same with few triangles
var far_trunk: Mesh
var rock: Mesh
var tuft: Mesh
var flower: Mesh
var post: Mesh
var _paints := {}
var _sites := {}
var plate_mat := Cyclist.cel(Color("f4f6ff"))
var post_mat := Cyclist.cel(Color.WHITE, 0, 1.4)
var bars_mat := ShaderMaterial.new()
var works_mat := Cyclist.cel(Color.WHITE, 0, 1.4)
var wire_mat := ShaderMaterial.new()
var deck_mat := Cyclist.cel(Color.WHITE, 0, 0)


func _init() -> void:
	ground_mat = Cyclist.cel(Color("6cc644"), 0, 0)
	ground_mat.set_shader_parameter("patches", true)
	ground_mat.set_shader_parameter("cut", 0.42)
	ground_mat.set_shader_parameter("shade", Vector3(0.42, 0.60, 0.72))
	road_mat = Cyclist.cel(Color.WHITE, 0, 0)
	road_mat.set_shader_parameter("vertex_colors", true)
	road_mat.set_shader_parameter("asphalt", true)
	for k in 3:
		crowns.append([Props.oak(1), Props.oak(2), Props.conifer()][k])
		far_crowns.append([Props.oak(1, true), Props.oak(2, true), Props.conifer(true)][k])
		var m := Cyclist.cel([Color("35a85a"), Color("5cbf45"), Color("1f8a66")][k], 0, 2.2)
		m.set_shader_parameter("shade", Vector3(0.42, 0.58, 0.78))
		m.set_shader_parameter("cut", 0.12)
		m.set_shader_parameter("leafy", [1.5, 1.5, 0.7][k])
		m.set_shader_parameter("sunny", 1.0)
		# leaves right in front of the camera dissolve, so the rider stays in view
		_dissolve(m)
		m.set_shader_parameter("vertex_colors", true)     # tint of each tree
		crown_mats.append(m)
	_dissolve(trunk_mat)
	trunk = Props.trunk()
	far_trunk = Props.trunk(true)
	rock = Props.rock()
	rock_mat.set_shader_parameter("leafy", 0.5)
	rock_mat.set_shader_parameter("sunny", 0.5)
	tuft = Props.grass()
	tuft_mat.set_shader_parameter("vertex_colors", true)
	flower = Props.flower()
	flower_mat.set_shader_parameter("vertex_colors", true)
	_wild.frequency = 0.02
	meadow = Props.stalks(false)
	corn = Props.stalks(true)
	verge_mat.set_shader_parameter("vertex_colors", true)
	verge_mat.set_shader_parameter("verge", true)
	verge_mat.set_shader_parameter("cut", 0.42)      # as the ground
	verge_mat.set_shader_parameter("shade", Vector3(0.42, 0.60, 0.72))
	post = Props.post()
	post_mat.set_shader_parameter("vertex_colors", true)
	lamp = Props.lamp()
	bars_mat.shader = preload("res://shaders/bars.gdshader")
	wire_mat.shader = preload("res://shaders/wire.gdshader")
	deck_mat.set_shader_parameter("vertex_colors", true)
	works_mat.set_shader_parameter("vertex_colors", true)
	facade_mat.shader = preload("res://shaders/facade.gdshader")


func _ready() -> void:
	add_child(backdrop)
	_build_backdrop()
	add_child(source)
	source.land_ready.connect(_add_land)
	var over := CanvasLayer.new()   # the licence asks for this line wherever the map is shown
	credit.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM, Control.PRESET_MODE_MINSIZE, 4)
	credit.grow_horizontal = Control.GROW_DIRECTION_BOTH
	credit.grow_vertical = Control.GROW_DIRECTION_BEGIN
	credit.add_theme_font_size_override("font_size", 12)
	credit.add_theme_constant_override("outline_size", 5)
	credit.add_theme_color_override("font_outline_color", Color("171329"))
	credit.visible = false
	over.layer = 2
	over.add_child(credit)
	add_child(over)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-44, 52, 0)
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 80
	add_child(sun)
	var e := air
	e.background_mode = Environment.BG_SKY
	e.sky = Sky.new()
	var sm := ShaderMaterial.new()
	sm.shader = preload("res://shaders/sky.gdshader")
	e.sky.sky_material = sm
	e.ambient_light_source = Environment.AMBIENT_SOURCE_DISABLED
	e.fog_enabled = true      # hides the edge of the loaded land
	e.fog_mode = Environment.FOG_MODE_DEPTH
	e.fog_depth_begin = 160
	e.fog_depth_end = 470
	e.fog_depth_curve = 1.4
	e.fog_light_color = Color(0.50, 0.82, 0.95)
	e.fog_sky_affect = 0.0
	var we := WorldEnvironment.new()
	we.environment = e
	add_child(we)


func load_route(r: Route) -> void:
	_clear()
	if town:
		town.stop()
		town = null
	if horizon:
		horizon.stop()
		horizon.queue_free()
		horizon = null
	route = r
	route.origin = route.pts[0]
	lands = []
	stale.clear()
	builder = ChunkBuilder.new(route, real)
	credit.visible = real
	for m in mountains:       # no peaks behind a lowland town
		m.visible = not real or route.max_ele > 500.0
	if real and route.in_city:
		town = CityMap.new()
		if Streets.terrain():
			horizon = Horizon.new(Streets.terrain())
			horizon.position = Vector3(-route.origin.x, 0, -route.origin.y)
			add_child(horizon)
		source.stop()
		source.status = OsmSource.ATTRIBUTION + ("  ·  Buildings, terrain and trees: Geobasis NRW, Landeshauptstadt Düsseldorf" if Streets.terrain() else "")
	elif real:
		source.start(route)
	else:
		source.stop()
	# with a horizon the haze is thin and goes on; without one the fog must hide the edge of the land
	facade_mat.set_shader_parameter("far_limit", Horizon.BUILDING_DISTANCE if horizon else 0.0)
	air.fog_mode = Environment.FOG_MODE_EXPONENTIAL if horizon else Environment.FOG_MODE_DEPTH
	air.fog_density = 1.0 / 1700.0 if horizon else 1.0


## Switches between imaginary and mapped surroundings.
func set_real(on: bool) -> void:
	if on != real:
		real = on
		if route != null:
			load_route(route)


func _add_land(land: OsmLand) -> void:
	if land.route != route:
		return
	lands = lands + ([land] as Array[OsmLand])   # a new list: workers may be reading the old one
	builder = ChunkBuilder.new(route, real, lands)
	for set: Dictionary in [chunks, jobs]:
		for k in set:
			if land.cells.has(k):
				stale[k] = true
	for k in roads:
		roads[k].queue_free()
	roads.clear()


## The mapped stretch at distance d, or null.
func _land_at(d: float) -> Variant:
	var i := int(d / Route.STEP)
	if town:
		return route.track if i <= route.track.last else null
	for l in lands:
		if i >= l.first and i <= l.last:
			return l
	return null


func _clear() -> void:
	for k in jobs:
		WorkerThreadPool.wait_for_task_completion(jobs[k][0])
	jobs.clear()
	stale.clear()
	worn.clear()
	if not _mark_job.is_empty():
		WorkerThreadPool.wait_for_task_completion(_mark_job[0])
		_mark_job = []
	for id in marks:
		marks[id].queue_free()
	marks.clear()
	for set: Dictionary in [chunks, roads]:
		for k in set:
			set[k].queue_free()
		set.clear()


func _exit_tree() -> void:
	_clear()
	if town:
		town.stop()
	if horizon:
		horizon.stop()


## Call every frame with the rider's distance and the camera position.
func update(d: float, cam: Vector3) -> void:
	var here := route.at(d)
	if focus != null:
		here = focus - Vector3(route.origin.x, 0, route.origin.y)
	if Vector2(here.x, here.z).length() > RECENTRE:
		_recentre(route.origin + Vector2(here.x, here.z))
		here = route.at(d) if focus == null else focus - Vector3(route.origin.x, 0, route.origin.y)
	backdrop.position = Vector3(here.x, here.y - 25.0, here.z)
	if town:
		if town.update(route.origin + Vector2(here.x, here.z)):
			builder = ChunkBuilder.new(route, true, town.all())
		credit.text = source.status
	elif real:
		source.update(d, get_process_delta_time() if is_inside_tree() else 0.0)
		credit.text = source.status
	_update_land(route.origin + Vector2(here.x, here.z))
	if town:
		_update_marks(route.origin + Vector2(here.x, here.z))
	if horizon:
		horizon.update(route.origin + Vector2(here.x, here.z))
	_update_road(d)


## Moves the zero point next to the rider; everything keeps its place on screen.
func _recentre(to: Vector2) -> void:
	var shift := route.origin - to
	route.origin = to
	if horizon:
		horizon.position += Vector3(shift.x, 0, shift.y)
	for set: Dictionary in [chunks, roads, marks]:
		for k in set:
			set[k].position += Vector3(shift.x, 0, shift.y)


## Landmarks: the tall ones from far away, the others when close.
func _update_marks(p: Vector2) -> void:
	if not _mark_job.is_empty():
		if not WorkerThreadPool.is_task_completed(_mark_job[0]):
			return
		WorkerThreadPool.wait_for_task_completion(_mark_job[0])
		var id: String = _mark_job[1]
		_mark_job = []
		var s := Landmarks.site(id)
		var at := Streets.project(s.lat, s.lon)
		var node := Landmarks.make(id)
		var city: Variant = Streets.terrain()
		var y: float = s.base if s.base is float else city.height(at) if city else 0.0
		node.position = Vector3(at.x - route.origin.x, y, at.y - route.origin.y)
		add_child(node)
		marks[id] = node
	for id: String in Landmarks.ids():
		var s: Dictionary = _sites[id] if _sites.has(id) else _site(id)
		var far: float = s.at.distance_to(p) - s.reach
		var reach := 6000.0 if s.far else 620.0
		if marks.has(id):
			if far > reach + 200.0:
				marks[id].queue_free()
				marks.erase(id)
		elif far < reach:
			_mark_job = [WorkerThreadPool.add_task(func(): Landmarks.meshes(id)), id]
			return


func _site(id: String) -> Dictionary:
	var s := Landmarks.site(id)
	_sites[id] = {at = Streets.project(s.lat, s.lon), far = s.far, reach = s.reach}
	return _sites[id]


func _update_land(p: Vector2) -> void:
	var mid := Vector2i((p / ChunkBuilder.SIZE).floor())
	for k in jobs.keys():
		if WorkerThreadPool.is_task_completed(jobs[k][0]):
			WorkerThreadPool.wait_for_task_completion(jobs[k][0])
			var data: Dictionary = jobs[k][1][0]
			var outdated: bool = jobs[k][2] != builder and stale.has(k)
			jobs.erase(k)
			if chunks.has(k):
				chunks[k].queue_free()
			chunks[k] = _make_chunk(k, data)
			if not outdated:
				stale.erase(k)
			break             # at most one per frame, to avoid stutter
	for k: Vector2i in chunks.keys():
		if maxi(absi(k.x - mid.x), absi(k.y - mid.y)) > VIEW + 1:
			chunks[k].queue_free()
			chunks.erase(k)
			break             # freeing a whole row at once is a visible hitch
	for ring in VIEW + 1:     # nearest first
		for x in range(-ring, ring + 1):
			for y in range(-ring, ring + 1):
				if maxi(absi(x), absi(y)) != ring or jobs.size() >= 8:
					continue
				var k := mid + Vector2i(x, y)
				if jobs.has(k) or chunks.has(k) and not stale.has(k):
					continue
				if town and not town.ready(Rect2(Vector2(k) * ChunkBuilder.SIZE, Vector2.ONE * ChunkBuilder.SIZE)):
					continue
				var holder := [null]
				var b := builder
				jobs[k] = [WorkerThreadPool.add_task(func(): holder[0] = b.build(k)), holder, b]


## Blocks until the land around distance d is there (before showing a new route).
func finish_loading(d: float) -> void:
	update(d, Vector3.ZERO)
	while not paved or not jobs.is_empty() or town and (not town.is_idle() or not _mark_job.is_empty() or horizon and not horizon.is_idle()):
		OS.delay_msec(1)
		update(d, Vector3.ZERO)
	for k: int in roads:
		if roads[k].has_meta("verge"):
			_grow(roads[k])


func _make_chunk(key: Vector2i, data: Dictionary) -> Node3D:
	var node := Node3D.new()
	var o := Vector2(key) * ChunkBuilder.SIZE - route.origin
	node.position = Vector3(o.x, 0, o.y)
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = data.verts
	arrays[Mesh.ARRAY_NORMAL] = data.norms
	arrays[Mesh.ARRAY_TEX_UV] = data.uvs
	arrays[Mesh.ARRAY_INDEX] = data.idx
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var mat := ground_mat
	if data.has("ground"):
		node.set_meta("ground", data.ground)
		node.set_meta("heights", data.verts)
		node.set_meta("rings", data.get("rings", []))
		mat = ground_mat.duplicate()
		mat.set_shader_parameter("painted", true)
		mat.set_shader_parameter("ground", ImageTexture.create_from_image(data.ground))
		_scatter(node, lamp, post_mat, data.lamps)
		for t in data.stops:       # the yellow and green H of German stops
			var f := Node3D.new()
			f.position = t[0]
			f.rotation.y = t[2]
			node.add_child(f)
			if data.has("things"):
				_plate(f, t[1])
				continue
			_board(f, [["H", 0.62, YELLOW, Color("1c7a45")], [t[1], 0.34, Color("f4f6ff"), INK]], -0.4, 2.0)
		for t in data.signs:
			var f := Node3D.new()
			f.position = t[1]
			f.rotation.y = t[2]
			node.add_child(f)
			_shop_sign(f, t[0], t[3], t[4])
		for size: String in ["tall", "small"] if data.has("things") else []:
			if not data.things[size].is_empty():
				var t := ArrayMesh.new()
				t.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, data.things[size])
				_mesh(node, t, post_mat).visibility_range_end = 340.0 if size == "tall" else 170.0
		for pair in [["solid", deck_mat], ["wires", wire_mat]] if data.has("trams") else []:
			if not data.trams[pair[0]].is_empty():
				var t := ArrayMesh.new()
				t.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, data.trams[pair[0]])
				var i := _mesh(node, t, pair[1])
				i.visibility_range_end = 380.0
				if pair[0] == "wires":
					i.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		for pair in [["road", road_mat], ["edge", verge_mat]] if data.has("paving") else []:
			if not data.paving[pair[0]].is_empty():
				var t := ArrayMesh.new()
				t.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, data.paving[pair[0]])
				_mesh(node, t, pair[1]).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if data.has("decks") and not data.decks.v.is_empty():
			var a := []
			a.resize(Mesh.ARRAY_MAX)
			a[Mesh.ARRAY_VERTEX] = data.decks.v
			a[Mesh.ARRAY_NORMAL] = data.decks.n
			a[Mesh.ARRAY_COLOR] = data.decks.c
			var d := ArrayMesh.new()
			d.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
			_mesh(node, d, deck_mat)
			if not data.decks.bars.v.is_empty():
				var g := []
				g.resize(Mesh.ARRAY_MAX)
				g[Mesh.ARRAY_VERTEX] = data.decks.bars.v
				g[Mesh.ARRAY_COLOR] = data.decks.bars.c
				g[Mesh.ARRAY_TEX_UV] = data.decks.bars.uv
				var railing := ArrayMesh.new()
				railing.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, g)
				_mesh(node, railing, bars_mat).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if not data.buildings.is_empty():
			var b := ArrayMesh.new()
			b.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, data.buildings)
			_mesh(node, b, facade_mat)
	_mesh(node, mesh, mat).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	Shore.show(node, data)
	for k in 3:
		if data.trees[k].is_empty():
			continue
		for pair in [[_scatter(node, crowns[k], crown_mats[k], data.trees[k], true), _scatter(node, far_crowns[k], crown_mats[k], data.trees[k], true)],
				[_scatter(node, trunk, trunk_mat, data.trees[k], true), _scatter(node, far_trunk, trunk_mat, data.trees[k], true)]]:
			pair[0].visibility_range_end = 135.0       # measured from the middle of the chunk
			pair[1].visibility_range_begin = 135.0
	_scatter(node, rock, rock_mat, data.rocks)
	for pair in [[tuft, tuft_mat, data.tufts], [flower, flower_mat, data.flowers]]:
		var m := _scatter(node, pair[0], pair[1], pair[2])
		if m:
			m.visibility_range_end = 170
			m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for h in data.houses:
		node.add_child(Props.house(h[0], h[1], h[2]))
	add_child(node)
	return node


## Lets a material dissolve right in front of the camera.
static func _dissolve(m: ShaderMaterial) -> void:
	var leaves := Shader.new()
	leaves.code = m.shader.code.replace("	vec3 c = col.rgb;\n", "	vec3 c = col.rgb;\n	if (length(VERTEX) < clear + fract(52.9829189 * fract(dot(floor(FRAGCOORD.xy), vec2(0.06711056, 0.00583715)))) * 1.5) discard;\n").replace("varying vec3 local;", "uniform float clear = 0.0;\nvarying vec3 local;")
	m.shader = leaves
	var line := ShaderMaterial.new()
	var ink := Shader.new()
	ink.code = Cyclist.INK.code.replace("void fragment() {", "uniform float clear = 0.0;\nvoid fragment() { if (length(VERTEX) < clear + 1.5) discard;")
	line.shader = ink
	line.set_shader_parameter("px", 2.2)
	m.next_pass = line


## No leaves closer to the camera than this.
func clear_leaves(metres: float) -> void:
	trunk_mat.set_shader_parameter("clear", minf(metres, 2.4))
	trunk_mat.next_pass.set_shader_parameter("clear", minf(metres, 2.4))
	for m in crown_mats:
		m.set_shader_parameter("clear", metres)
		m.next_pass.set_shader_parameter("clear", metres)


func _mesh(parent: Node3D, mesh: Mesh, mat: Material) -> MeshInstance3D:
	var i := MeshInstance3D.new()
	i.mesh = mesh
	i.material_override = mat
	parent.add_child(i)
	return i


func _scatter(parent: Node3D, mesh: Mesh, mat: Material, buf: PackedFloat32Array, tinted := false) -> MultiMeshInstance3D:
	if buf.is_empty():
		return null
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = tinted
	mm.mesh = mesh
	mm.instance_count = buf.size() / (16 if tinted else 12)
	mm.buffer = buf
	var i := MultiMeshInstance3D.new()
	i.multimesh = mm
	i.material_override = mat
	parent.add_child(i)
	return i


# --- road

func _update_road(d: float) -> void:
	var previous := _span
	_span = route.road_span(d) if route is Roam else Vector2(0.0, INF)
	var first := floori(maxf(_span.x, d - ROAD_BEHIND) / ROAD_CHUNK)
	var last := ceili(minf(_span.y, minf(d + ROAD_AHEAD, route.length)) / ROAD_CHUNK) - 1
	var reversing := previous.x != _span.x
	if previous != _span:
		for k in roads:
			if reversing or (k + 1) * ROAD_CHUNK >= minf(previous.y, _span.y):
				worn[k] = true
	paved = false
	for k in roads.keys():
		if k < first or k > last:
			roads[k].queue_free()
			roads.erase(k)
			worn.erase(k)
	for k in range(first, last + 1):      # one piece a frame, nearest first; the old one stays until then
		if not roads.has(k) or worn.has(k):
			if roads.has(k):
				roads[k].queue_free()
			worn.erase(k)
			roads[k] = _make_road(k)
			if not reversing or k >= first + 3:
				return
	paved = true
	for k in range(first, last + 1):      # roadsides whose land has arrived meanwhile, one a frame
		if roads[k].has_meta("verge") and _grow(roads[k]):
			return


var _wild := FastNoiseLite.new()      # where the meadows grow high
var _guard := []                   # [distance, metres to the right, with a post] while a piece of road is made
var _guards := []                  # meshes: bump, post

func _posts(node: Node3D) -> void:
	if _guard.is_empty():
		return
	if _guards.is_empty():
		var bump := SphereMesh.new()
		bump.radius = 0.5
		bump.height = 1.0
		bump.radial_segments = 10
		bump.rings = 4
		var pole := CylinderMesh.new()
		pole.top_radius = 0.045
		pole.bottom_radius = 0.055
		pole.height = 0.9
		pole.radial_segments = 8
		_guards = [bump, pole]
	var bumps := PackedFloat32Array()
	var poles := PackedFloat32Array()
	for g: Array in _guard:
		var p := route.at(g[0], g[1])
		var t := (route.at(g[0] + 1.0, g[1]) - p).normalized()
		var n := Vector3(-t.z, 0, t.x)
		bumps.append_array([n.x * 0.24, 0.0, t.x * 1.1, p.x, 0.0, 0.30, 0.0, p.y, n.z * 0.24, 0.0, t.z * 1.1, p.z])
		if g[2]:
			p += t * 1.2
			poles.append_array([1.0, 0.0, 0.0, p.x, 0.0, 1.0, 0.0, p.y + 0.45, 0.0, 0.0, 1.0, p.z])
	_scatter(node, _guards[0], _paint(Color("f3f3ee")), bumps)
	_scatter(node, _guards[1], _paint(Color("f08a3c")), poles)


## Free roam: the way ahead has changed from distance d on.
func repave(d: float) -> void:
	for k in roads.keys():
		if (k + 1) * ROAD_CHUNK > d - 20.0:
			worn[k] = true


## The lane normal flips at a reversal. Use the normal on the drawn
## side of the turn up to its end, keeping the pavement full width.
func _road_right(d: float) -> Vector3:
	var sample := clampf(d, _span.x + 6.0 if _span.x > 0.0 else 0.0, _span.y - 6.0)
	if sample == d:
		return route.at(d, 1.0)
	return route.at(d) + (route.at(sample, 1.0) - route.at(sample))


var _paths := {}

## The look of the bridge when this is a path beside its road, else {}.
func _bridge_path(seg: int) -> Dictionary:
	if not _paths.has(seg):
		var by := Streets.shared().path_beside(seg)
		_paths[seg] = Streets.shared().look(by) if by >= 0 else {}
	return _paths[seg]


func _make_road(k: int) -> Node3D:
	var node := Node3D.new()
	add_child(node)
	var start := maxf(k * ROAD_CHUNK, _span.x)
	var stop := minf((k + 1) * ROAD_CHUNK, minf(_span.y, route.length))
	if stop - start <= 0.01:
		return node
	for list in [_road_v, _road_n, _road_c, _road_uv]:
		list.clear()
	var d := start
	var st := [route.at(start), _road_right(start)]
	var side := _side_streets(start, stop) if town else []
	_guard.clear()
	_verge = []
	var was_open := true           # (a bicycle is painted where a side street begins)
	var close := _close(side, start)      # those within reach of the next metres
	var close_to := start + 8.0
	var opens := _openings(close, start + 0.05)      # side streets to the right and left
	while d < stop - 0.01:
		var turn: float = (st[-1] - st[-2]).dot(route.at(d + 4.0, 1.0) - route.at(d + 4.0)) if d + 4.0 < stop else 1.0
		var e := minf(d + (1.0 if turn < 0.985 or fmod(d, 2.0) > 0.5 else 2.0), stop)      # shorter pieces in tight bends
		var open := opens
		if e > close_to:
			close = _close(side, d)
			close_to = d + 8.0
		if not side.is_empty():        # the kerb ends where the side street begins, not somewhere before
			opens = _openings(close, e - 0.05)
			if opens != open and e - d > 0.3:
				e = d + 0.25
				opens = _openings(close, e - 0.05)
			if opens != open:
				_kerb_ends(st, d, open if open != [false, false] else opens)
				open = opens
		st = [st[-2], st[-1], route.at(e), _road_right(e)]    # centre and one metre to the right, here and further on
		var g := Route.grade_color(route.grade_at(d))
		var land: Variant = _land_at(d)
		var i: int = int(d / Route.STEP) - land.first if land else 0
		var made: int = land.surface[i] if land else 0
		var surface: Color = Paving.tone(route.track.net, route.track.net.sway[land.seg[maxi(i, 1)]]) if town and land.seg[maxi(i, 1)] >= 0 else ROADWAY[made]
		var up: bool = land != null and land.bridge[i] == 1
		var one_way: bool = land != null and land.single[i] == 1
		var h0 := route.half_at(d)
		var h1 := route.half_at(e)
		var paved: Dictionary = _bridge_path(land.seg[i]) if town and up else {}
		_band(st, -h0, h0, -h1, h1, 0.0, 0.0, surface if paved.is_empty() else (paved.pave as Color).darkened(0.04))
		if not paved.is_empty() and paved.lines:             # the cycle path on a bridge lies between two white lines
			for x: float in [-1.0, 1.0]:
				_band(st, x * h0 - 0.06, x * h0 + 0.06, x * h1 - 0.06, x * h1 + 0.06, 0.012, 0.012, WHITE)
		var marks: Array = route.track.marks(i) if town else []
		var kerb := 0.20 if h0 > 1.6 else 0.10
		if up:
			open = [false, false]
		for m in 2:                    # right, left
			var s: float = [1.0, -1.0][m]
			if absf(route.grade_at(d)) >= 0.03 and paved.is_empty():
				_band(st, s * h0, s * (h0 - kerb), s * h1, s * (h1 - kerb), 0.012, 0.012, g)      # shows the gradient; none where it is flat
			if made == 0 and (not town and not one_way or land.posts[i] == 1):
				_band(st, s * (h0 - 0.32), s * (h0 - 0.42), s * (h1 - 0.32), s * (h1 - 0.42), 0.012, 0.012, WHITE)
			var fall := 0.6 if town else 1.6
			var p0 := 0.0
			var p1 := 0.0
			var w0 := 0.0
			var w1 := 0.0
			if town:
				var t := route.track
				p0 = t.at(t.park_l if m else t.park_r, d)
				p1 = t.at(t.park_l if m else t.park_r, e)
				w0 = t.at(t.walk_l if m else t.walk_r, d)
				w1 = t.at(t.walk_l if m else t.walk_r, e)
			if open[m]:                # a side street: no kerb, _mouths leads down to it
				continue
			if p0 + p1 > 0.6:
				# to the left of a one-way street people park on the bare earth under the trees
				_band(st, s * h0, s * (h0 + p0), s * h1, s * (h1 + p1), 0.0, 0.0, Color("a18c74") if m == 1 and one_way and marks[0] > 0 else Color("a19fae"))
				if marks[0] + marks[1] > 0 and marks[2 + m] <= 0.0:
					_band(st, s * (h0 - 0.22), s * (h0 - 0.34), s * (h1 - 0.22), s * (h1 - 0.34), 0.012, 0.012, WHITE)
			var x0 := h0 + p0
			var x1 := h1 + p1
			var y := 0.0
			if w0 + w1 > 0.6:          # kerb stone and pavement
				y = 0.11
				_band(st, s * x0, s * (x0 + 0.02), s * x1, s * (x1 + 0.02), 0.0, y, Color("7d7c8a"))
				_band(st, s * (x0 + 0.02), s * (x0 + 0.17), s * (x1 + 0.02), s * (x1 + 0.17), y, y, Color("a9a8b4"))
				_band(st, s * (x0 + 0.17), s * (x0 + w0), s * (x1 + 0.17), s * (x1 + w1), y, y, Color("bfbfca"))
				x0 += w0
				x1 += w1
			if not up:                 # embankment, so the road never seems to float
				var grass: bool = not town or marks[5] in [15, 16, 17, 18] or land.posts[i] == 1 or marks[0] > 0 and one_way and w0 + w1 < 0.6      # a green median
				var soft: bool = town and Streets.shared().kinds[marks[5]] in ["path", "track"]      # in woods and fields it runs out gently
				var out := 3.4 if soft else 1.6
				var far := out
				if town:               # a track beside the road is not to be covered
					var free := route.track.free_l if m else route.track.free_r
					out = minf(out, maxf(minf(free[i], free[mini(i + 1, free.size() - 1)]) - p0 - w0, 0.15))
					far = _room_beside(close, st[2] + (st[3] - st[2]) * s * x1, out)
					out = _room_beside(close, st[0] + (st[1] - st[0]) * s * x0, out)
				if town:               # takes the colours of the land beside it, once that is there
					_verge.append([st[0], st[1] - st[0], st[2], st[3] - st[2], s, x0, x1, out, y, fall, soft, grass, far])
				else:
					_band(st, s * x0, s * (x0 + out), s * x1, s * (x1 + out), y, -fall, Color("8fae5a"))
				if town:               # a low wall where the ground beside lies deeper
					_band(st, s * (x0 + out), s * (x0 + out + 0.05), s * (x1 + far), s * (x1 + far + 0.05), -fall, -fall - 2.0, Color("a5a29a"))
		if made == 0:
			if town:
				_mark(st, marks, h0, h1, d, open)
				if marks[2] > 0.0 and (open[0] and not was_open or fmod(d, 72.0) < 0.9):
					_bike_mark(d + 1.0, route.line_at(d + 1.0))
				was_open = open[0]
			elif not one_way and fmod(d, 8.0) < 3.9:
				_strip(st, -0.07, 0.07, 0.012, 0.012, WHITE)
		d = e
	_posts(node)
	if town:
		_mouths(side, start, stop)
		_rails(start, stop)
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = _road_v
	a[Mesh.ARRAY_NORMAL] = _road_n
	a[Mesh.ARRAY_COLOR] = _road_c
	a[Mesh.ARRAY_TEX_UV] = _road_uv
	var surface := ArrayMesh.new()
	surface.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	_mesh(node, surface, road_mat)
	if not _verge.is_empty():
		node.set_meta("verge", [_verge, route.origin, k, start, stop])
		_grow(node)
	var posts := PackedFloat32Array()
	for i in range(ceili(start / 40.0), ceili(stop / 40.0)):
		var land: Variant = _land_at(i * 40.0)
		if real and (land == null or land.posts[i * 10 - land.first] == 0):
			continue
		for s in [-1, 1]:
			var x: float = s * (route.half_at(i * 40.0) + 0.75)
			var p := route.at(i * 40.0, x)
			var q := route.at(i * 40.0 + 2.0, x) - p
			var turn := atan2(-q.x, -q.z)
			posts.append_array([cos(turn), 0.0, sin(turn), p.x, 0.0, 1.0, 0.0, p.y - 0.25, -sin(turn), 0.0, cos(turn), p.z])
	_scatter(node, post, post_mat, posts)
	if _verge.is_empty():
		_signs(node, start, stop)       # otherwise with the roadside, when it is known what stands there
	if k == 0 and not route is Roam:
		_gate(node, 12.0, "START")
	if stop >= route.length - 0.1 and start < route.length and not route is Roam:
		_gate(node, route.length - 6.0, "FINISH")
	return node


## The closed road at the edge of the map, in front of the rider or, after the turn, behind.
func _close_road(node: Node3D, start: float, stop: float) -> void:
	for d: float in [_span.x, _span.y]:
		if d <= 0.0 or d == INF or absf(d - start) > 0.02 and absf(d - stop) > 0.02:
			continue
		var closed: Array = (route as Roam).closed_at(d)
		if closed.is_empty():
			continue
		var out: Vector2 = closed[0]
		var at := Streets.shared().node(closed[1])
		var land := _land_height(Vector2(at.x, at.z) + out * 9.0)
		var works := _mesh(node, Roadworks.mesh(route.half_at(d), clampf(route.at(d).y - land, 0.0, 2.5)), works_mat)
		works.position = route.at(d) - node.position       # the drawn road ends a little before the last point
		works.rotation.y = atan2(-out.x, -out.y)
		works.name = "Roadworks"


func _signs(node: Node3D, start: float, stop: float) -> void:
	_piece = floori((start + 0.1) / ROAD_CHUNK)
	_boards[_piece] = []
	for k: int in _boards.keys():
		if not roads.has(k) and k != _piece:
			_boards.erase(k)
	if route is Roam:
		_close_road(node, start, stop)
	_name_signs(node, start, stop)
	for km in range(ceili(maxf(start, 1.0) / 1000.0), int((stop - 0.1) / 1000.0) + 1):
		var spot := _spot([km * 1000.0], 1.5, 0.4)
		if not is_nan(spot.x):
			_sign(node, spot.x, "%d km" % km, spot.y + 0.75 if town else spot.y)


var _piece := 0

func _note_board(d: float, x: float, wide: float) -> void:
	var p := route.at(d, x + wide / 2.0)
	_boards.get_or_add(_piece, []).append(Vector2(p.x, p.z) + route.origin)


## Where a sign of this width can stand and be seen: [distance, metres right of the middle of its left edge], or NAN.
## Tries the distances in turn on the right, then on the left.
func _spot(distances: Array, wide: float, more := 0.0) -> Vector2:
	if not town:
		return Vector2(distances[0], route.verge_at(distances[0]) + more)
	for left: bool in [false, true]:
		for d: float in distances:
			var x := route.verge_at(d, left) + more
			if left:
				x = -x - wide
			if d >= 0.0 and d < route.length and _is_free(d, x, wide):
				return Vector2(d, x)
	return Vector2(NAN, 0.0)


var _boards := {}                  # piece of road -> places of its signs in the city

## Whether a sign of another piece of road, or one put up just before, stands close by.
func _crowded(p: Vector2) -> bool:
	for k: int in _boards:
		for b: Vector2 in _boards[k]:
			if b.distance_to(p) < 7.0:
				return true
	return false


func _is_free(d: float, x: float, wide: float) -> bool:
	var i := clampi(int(d / Route.STEP), 0, route.track.last)
	if route.track.bridge[i]:
		return false
	var middle := route.at(d, x + wide / 2.0)
	if _crowded(Vector2(middle.x, middle.z) + route.origin):
		return false
	var flat := func(at: float, lane: float) -> Vector2:
		var p := route.at(at, lane)
		return Vector2(p.x, p.z) + route.origin
	var a: Vector2 = flat.call(d, x - 0.2)
	var b: Vector2 = flat.call(d, x + wide + 0.2)
	var lines := [PackedVector2Array([a, b])]          # where it stands, and what the rider looks along
	for back: float in [25.0, 12.0]:
		lines.append(PackedVector2Array([flat.call(maxf(d - back, 0.0), route.line_at(d)), (a + b) / 2.0]))
	var mid := Vector2i((a / ChunkBuilder.SIZE).floor())
	var box := Rect2(a, Vector2.ZERO).expand(b).expand(lines[1][0]).grow(0.5)
	for cx in range(mid.x - 1, mid.x + 2):
		for cy in range(mid.y - 1, mid.y + 2):
			var chunk: Node3D = chunks.get(Vector2i(cx, cy))
			if chunk == null or not chunk.has_meta("rings"):
				continue
			for ring: PackedVector2Array in chunk.get_meta("rings"):
				var around := Rect2(ring[0], Vector2.ZERO)
				for p in ring:
					around = around.expand(p)
				if not around.intersects(box):
					continue
				if Geometry2D.is_point_in_polygon(a, ring) or lines.any(func(l: PackedVector2Array) -> bool: return not Geometry2D.intersect_polyline_with_polygon(l, ring).is_empty()):
					return false
	var net := route.track.net
	for s in net.inside(Rect2(a, Vector2.ZERO).expand(b).grow(8.0)):      # not on another street or a track either
		var kind := net.kind[net.sway[s]]
		if kind in [14, 16, 17, 18] or net.has_flag(s, Streets.TUNNEL | Streets.BRIDGE):
			continue
		var near := Geometry2D.get_closest_points_between_segments(a, b, net.flat(net.sa[s]), net.flat(net.sb[s]))
		if near[0].distance_to(near[1]) < (1.5 if kind > 19 else net.width[net.sway[s]] / 20.0 + 0.6):
			return false
	return true


## Colour of the land at a place in the city, or null while that land is not there. Its alpha tells what it is.
func _land_colour(p: Vector2) -> Variant:
	var chunk: Node3D = chunks.get(Vector2i((p / ChunkBuilder.SIZE).floor()))
	if chunk == null or not chunk.has_meta("ground"):
		return null
	var q := p.posmod(ChunkBuilder.SIZE) * (OsmLand.PX / ChunkBuilder.SIZE)
	var c: Color = (chunk.get_meta("ground") as Image).get_pixel(mini(int(q.x), OsmLand.PX - 1), mini(int(q.y), OsmLand.PX - 1))
	return Color(c.r / c.a, c.g / c.a, c.b / c.a, c.a) if c.a > 0.5 else Color("6cc644")


func _land_height(p: Vector2) -> float:
	var chunk: Node3D = chunks.get(Vector2i((p / ChunkBuilder.SIZE).floor()))
	if chunk == null:
		return -INF
	var v: PackedVector3Array = chunk.get_meta("heights")
	var q := p.posmod(ChunkBuilder.SIZE) / ChunkBuilder.Q
	var i := mini(int(q.x), ChunkBuilder.N - 1)
	var j := mini(int(q.y), ChunkBuilder.N - 1)
	var o := j * (ChunkBuilder.N + 1) + i
	return lerpf(lerpf(v[o].y, v[o + 1].y, q.x - i), lerpf(v[o + ChunkBuilder.N + 1].y, v[o + ChunkBuilder.N + 2].y, q.x - i), q.y - j)


## The strip between a piece of road and the land, and what grows along it. False while the land is missing.
func _grow(node: Node3D) -> bool:
	var pieces: Array = node.get_meta("verge")[0]
	var origin: Vector2 = node.get_meta("verge")[1]
	var looks := []
	for p: Array in pieces:
		var near: Vector3 = p[0] + p[1] * p[4] * (p[5] + p[7])
		var far: Vector3 = p[2] + p[3] * p[4] * (p[6] + p[12])
		var c0: Variant = _land_colour(origin + Vector2(near.x, near.z))
		var c1: Variant = _land_colour(origin + Vector2(far.x, far.z))
		if c0 == null or c1 == null:
			return false
		looks.append([c0, c1])
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var c := PackedColorArray()
	var uv := PackedVector2Array()
	var blades := PackedFloat32Array()
	var stems := PackedFloat32Array()
	var ears := PackedFloat32Array()
	var blooms := PackedFloat32Array()
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([node.get_meta("verge")[2], pieces.size()])
	for i in pieces.size():
		var p: Array = pieces[i]
		var s: float = p[4]
		var out: float = p[7]
		var cols := []
		for look: Color in looks[i]:
			var worn_grass := look.lerp(Color("86a84a"), 0.6) if p[10] and look.g > look.b * 1.25 else look
			cols.append([worn_grass, look])
		var row := []
		for e in 2:                      # here and further on: at the road, and out on the land
			for x: Array in [[p[5 + e], p[8], cols[e][0]], [p[5 + e] + (p[12] if e else out), -p[9], cols[e][1]]]:
				row.append([(p[e * 2] + p[e * 2 + 1] * s * x[0]) + Vector3.UP * x[1], x[2]])
		var order := [0, 3, 1, 0, 2, 3] if s > 0.0 else [0, 1, 3, 0, 3, 2]
		for q: int in order:
			v.append(row[q][0])
			n.append(Vector3.UP)
			c.append(row[q][1])
			uv.append(origin + Vector2(row[q][0].x, row[q][0].z))
		var ground: Color = looks[i][0]
		var field := ground.a > 0.955 and ground.a < 0.985
		var green := ground.a > 0.955 and ground.g > ground.b * 1.25 and ground.g > ground.r * 0.95
		if not field and not green:
			continue
		var long := (p[2] as Vector3).distance_to(p[0])
		var put := func(buf: PackedFloat32Array, x: float, size: float, tint: Variant) -> void:
			var t := rng.randf()
			var spot: Vector3 = (p[0] as Vector3).lerp(p[2], t) + (p[1] as Vector3).lerp(p[3], t) * s * (lerpf(p[5], p[6], t) + x)
			var city := origin + Vector2(spot.x, spot.z)
			var low := _land_height(city)
			if x < out:
				spot.y = maxf(spot.y + lerpf(p[8], -p[9], x / out), low)
			else:
				var here: Variant = _land_colour(city)
				if here == null or not (here as Color).is_equal_approx(ground):     # another path, a ditch, a yard
					return
				spot.y = low
			var turn := rng.randf() * TAU
			buf.append_array([cos(turn) * size, 0.0, sin(turn) * size, spot.x, 0.0, size, 0.0, spot.y, -sin(turn) * size, 0.0, cos(turn) * size, spot.z])
			if tint is Color:
				var light := rng.randf_range(0.85, 1.12)
				buf.append_array([tint.r * light, tint.g * light, tint.b * light, 1.0])
		for k in roundi(long * (3.0 if p[10] else 1.2)):
			put.call(blades, 0.08 + pow(rng.randf(), 1.6) * (out - 0.1), rng.randf_range(0.55, 1.15), null)
		if not p[10]:
			continue                       # tidy along a street, wild along a path
		var wild := _wild.get_noise_2dv(origin + Vector2(p[0].x, p[0].z))
		if field:
			if ground.g > ground.r * 0.86:       # not on ploughed land
				var tone := ground.lerp(Color.WHITE, 0.12)
				for k in roundi(long * 11.0):
					put.call(ears, out + 0.2 + pow(rng.randf(), 1.5) * 7.0, rng.randf_range(0.9, 1.15), tone)
			for k in roundi(long * (0.5 + maxf(wild, 0.0) * 3.0)):
				put.call(blooms, rng.randf_range(0.9, out + 0.6), rng.randf_range(1.0, 1.5), Color("ff4a3a") if rng.randf() < 0.6 else Color("5b7cff"))
		else:
			for k in roundi(long * clampf(1.5 + wild * 14.0, 0.0, 7.0)):
				put.call(stems, rng.randf_range(0.8, out + 5.0), rng.randf_range(0.6, 1.1), Color("a9c65a").lerp(Color("d8cf86"), rng.randf()))
			for k in roundi(long * clampf(wild * 5.0, 0.0, 2.0)):
				put.call(blooms, rng.randf_range(0.7, out + 5.0), rng.randf_range(0.8, 1.3), [Color.WHITE, Color("ffe14d"), Color("c79bff")][rng.randi() % 3])
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = v
	a[Mesh.ARRAY_NORMAL] = n
	a[Mesh.ARRAY_COLOR] = c
	a[Mesh.ARRAY_TEX_UV] = uv
	var strip := ArrayMesh.new()
	strip.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	_mesh(node, strip, verge_mat).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for pair: Array in [[tuft, tuft_mat, blades, false, 90.0], [meadow, tuft_mat, stems, true, 130.0], [corn, tuft_mat, ears, true, 130.0], [flower, flower_mat, blooms, true, 90.0]]:
		var m := _scatter(node, pair[0], pair[1], pair[2], pair[3])
		if m:
			m.visibility_range_end = pair[4]
			m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var about: Array = node.get_meta("verge")
	node.remove_meta("verge")
	_signs(node, about[3], about[4])
	return true


## Streets beside or across the ridden road between two distances, without the one ridden on:
## [from, along, half width, height at both ends, colour, way, distance to the outer edge of its pavement right, left].
func _side_streets(start: float, stop: float) -> Array:
	var net := route.track.net
	var box := Rect2()
	var parts := []                    # boxes around each quarter of the piece
	var last := Vector2.ZERO
	for i in 5:
		var d := lerpf(start, stop, i / 4.0)
		var p := route.at(d)
		var q := Vector2(p.x, p.z) + route.origin
		box = Rect2(q, Vector2.ZERO) if i == 0 else box.expand(q)
		if i > 0:
			parts.append(Rect2(last, Vector2.ZERO).expand(q).grow(_reach_at(d - (stop - start) / 4.0) + 8.0))
		last = q
	var heights := {}
	var height := func(node: int) -> float:
		if not heights.has(node):
			heights[node] = Paving.height_at(net, node)
		return heights[node]
	var own := {}
	for i in range(maxi(int(start / Route.STEP) - 2, 0), mini(int(stop / Route.STEP) + 3, route.track.last + 1)):
		own[route.track.seg[i]] = true
	var out := []
	box = box.grow(16.0)
	for s in net.inside(box):
		var w := net.sway[s]
		if own.has(s) or not Paving.shows(net, s):
			continue
		var a := net.flat(net.sa[s])
		var b := net.flat(net.sb[s])
		var about := Rect2(a, Vector2.ZERO).expand(b).grow(net.reach(w) + 1.0)
		if not parts.any(func(x: Rect2) -> bool: return x.intersects(about)):
			continue
		var lift := 0.0 if net.kind[w] < 14 else Paving.PATH
		out.append([a, b - a, maxf(net.width[w] / 20.0, 0.75), height.call(net.sa[s]) + lift, height.call(net.sb[s]) + lift, Paving.tone(net, w), w,
			net.width[w] / 20.0 + (net.park_r[w] + net.walk_r[w]) / 10.0, net.width[w] / 20.0 + (net.park_l[w] + net.walk_l[w]) / 10.0, about])
	return out


func _reach_at(d: float) -> float:
	var t := route.track
	var most := 0.0
	for x: float in [d, d + 4.0, d + 8.0]:
		most = maxf(most, route.half_at(x) + maxf(t.at(t.park_r, x) + t.at(t.walk_r, x), t.at(t.park_l, x) + t.at(t.walk_l, x)))
	return most


## The side streets that may touch the ridden road or its verge in the 8 m after d.
func _close(side: Array, d: float) -> Array:
	if side.is_empty():
		return side
	var p := route.at(d + 4.0)
	var box := Rect2(Vector2(p.x, p.z) + route.origin, Vector2.ZERO).grow(_reach_at(d) + 9.0)
	return side.filter(func(s: Array) -> bool: return box.intersects(s[9]))


## Room for the verge beside the ridden road before the paving of another street begins.
func _room_beside(side: Array, edge: Vector3, most: float) -> float:
	var p := Vector2(edge.x, edge.z) + route.origin
	for s: Array in side:
		if not (s[9] as Rect2).grow(most).has_point(p):
			continue
		var ab: Vector2 = s[1]
		var t := clampf((p - s[0]).dot(ab) / maxf(ab.length_squared(), 0.01), 0.0, 1.0)
		if absf(lerpf(s[3], s[4], t) - edge.y) > 1.5:
			continue
		var off: Vector2 = p - s[0] - ab * t
		most = minf(most, maxf(off.length() - (s[7] if ab.cross(off) > 0.0 else s[8]) as float, 0.12))
	return most


## The ridden road around the distances of a piece: [middle, to the right, half width, parking and pavement right, left, the pavement alone right, left].
func _line_of_road(start: float, stop: float) -> Array:
	var line := []
	var t := route.track
	var d := start
	while true:
		var e := minf(d, stop)
		var p := route.at(e)
		line.append([p, _road_right(e) - p, route.half_at(e), t.at(t.park_r, e) + t.at(t.walk_r, e), t.at(t.park_l, e) + t.at(t.walk_l, e), t.at(t.walk_r, e), t.at(t.walk_l, e)])
		if d >= stop:
			break
		d += 2.0
	return line


## Where a place lies on that line: [part, 0..1 in it, metres to the right], or [] when it is beside neither piece.
func _on_line(line: Array, p: Vector2, near := 40.0) -> Array:
	var best := []
	p -= route.origin
	var k := -1
	while k < line.size() - 2:
		k += 1
		var u: Vector3 = line[k][0]
		var off := p - Vector2(u.x, u.z)
		var skip := int((off.length() - near) / 2.0) - 1        # the points of the line are at most 2 m apart
		if skip > 0:
			k += skip - 1
			continue
		var t: Vector3 = line[k + 1][0] - u
		var along := Vector2(t.x, t.z)
		var f := off.dot(along) / maxf(along.length_squared(), 0.0001)
		if f < 0.0 or f >= 1.0:
			continue
		var x := along.normalized().cross(off)
		if absf(x) < near:
			near = absf(x)
			best = [k, f, x]
	return best


var _slopes := []                  # [outline, plane] of those of the piece being made

## Side streets meet the ridden road, which lies a little higher: a short slope as wide as the street, and one for each of its pavements.
func _mouths(side: Array, start: float, stop: float) -> void:
	_slopes.clear()
	if side.is_empty():
		return
	var line := _line_of_road(start, stop)
	for s: Array in side:
		var ab: Vector2 = s[1]
		var long := ab.length()
		if long < 0.3:
			continue
		var t := ab / long
		var steps := ceili(long / 0.5) + 2
		var was := []
		if not _touches(line, s):
			continue
		for i in steps + 1:
			var u := minf(i * 0.5 - 0.5, long + 0.5)
			var at := _on_line(line, s[0] + t * u)
			var inside: bool = not at.is_empty() and absf(at[2]) <= line[at[0]][2]
			if not was.is_empty() and not at.is_empty() and was[1] != inside:
				var out := at if not inside else was[2] as Array
				if absf(out[2]) < line[out[0]][2] + 1.5:
					_mouth(s, line, out, t * (1.0 if was[1] else -1.0), u, long)
			was = [u, inside, at] if not at.is_empty() else []


## Whether a side street comes to the edge of the ridden road at all.
func _touches(line: Array, s: Array) -> bool:
	var a: Vector2 = s[0] - route.origin
	var t: Vector2 = (s[1] as Vector2).normalized()
	var b: Vector2 = a + (s[1] as Vector2) + t * 0.5
	a -= t * 0.5
	for k in line.size() - 1:
		var u: Vector3 = line[k][0]
		var w: Vector3 = line[k + 1][0]
		var c := Geometry2D.get_closest_points_between_segments(a, b, Vector2(u.x, u.z), Vector2(w.x, w.z))
		if c[0].distance_to(c[1]) < maxf(line[k][2], line[k + 1][2]) + 1.6:
			return true
	return false


func _mouth(s: Array, line: Array, at: Array, dir: Vector2, u: float, long: float) -> void:
	var here: Array = line[at[0]]
	var next: Array = line[at[0] + 1]
	var ground := (here[0] as Vector3).lerp(next[0], at[1])
	var side := 1.0 if at[2] > 0.0 else -1.0
	var out := Vector2(here[1].x, here[1].z).normalized() * side
	if absf(ground.y - lerpf(s[3], s[4], clampf(u / long, 0.0, 1.0))) > 1.2:
		return                             # it runs over or under this road
	var lean := dir.dot(out)
	var road: bool = route.track.net.kind[s[6]] < 14
	if lean < (0.2 if road else 0.45):
		return
	var half: float = lerpf(here[2], next[2], at[1])
	var beside: float = here[3] if side > 0.0 else here[4]
	var walk: float = here[5] if side > 0.0 else here[6]
	var n := Vector2(-dir.y, dir.x)
	var from := Vector2(ground.x, ground.z) + route.origin          # the middle of the ridden road there
	# metres along the side street from its start to a line parallel to the road, x to the right of its own middle
	var reach := func(x: float, far: float) -> Vector2:
		var p: Vector2 = s[0] + n * x
		var k := (out * far + from - p).dot(out) / lean
		return p + dir * k
	var height := func(p: Vector2) -> float:
		return lerpf(s[3], s[4], clampf((p - s[0]).dot(s[1]) / (long * long), 0.0, 1.0))
	var tone: Color = s[5]
	var slope := func(x0: float, x1: float, far: float, y: float, lift: float, c: Color) -> void:
		var more := maxf(1.6, far * 0.5)
		var a: Vector2 = reach.call(x0, far)
		var b: Vector2 = reach.call(x1, far)
		var e: Vector2 = a + dir * more
		var f: Vector2 = b + dir * more
		var p := [_flat(a, ground.y + y), _flat(b, ground.y + y), _flat(e, height.call(e) + lift + 0.006), _flat(f, height.call(f) + lift + 0.006)]
		_patch(p[0], p[1], p[2], p[3], c)
		_slopes.append([PackedVector2Array([a, b, f, e]), Plane(p[0], p[1], p[2]), Rect2(a, Vector2.ZERO).expand(b).expand(e).expand(f)])
		for k in 2:                        # the flanks
			_patch(p[k], p[k] + Vector3.DOWN * 0.45, p[k + 2], p[k + 2] + Vector3.DOWN * 0.1, c)
	# the roadway: level across the strip where the kerb is open, then down
	var h: float = s[2]
	var a: Vector2 = reach.call(-h, half - 0.05)
	var b: Vector2 = reach.call(h, half - 0.05)
	var e: Vector2 = reach.call(-h, half + beside)
	var f: Vector2 = reach.call(h, half + beside)
	if beside > 0.05:
		_slopes.append([PackedVector2Array([a, b, f, e]), Plane(Vector3.UP, ground.y - 0.004), Rect2(a, Vector2.ZERO).expand(b).expand(e).expand(f)])
		_patch(_flat(a, ground.y - 0.004), _flat(b, ground.y - 0.004), _flat(e, ground.y - 0.004), _flat(f, ground.y - 0.004), tone)
	slope.call(-h, h, half + beside - 0.05, -0.005, 0.0, tone)
	if not road or walk < 0.6:
		return
	var turned := dir.dot(s[1]) < 0.0
	var net := route.track.net
	for k: float in [1.0, -1.0]:
		var right := (k > 0.0) != turned
		var wide: float = (net.walk_r[s[6]] if right else net.walk_l[s[6]]) / 10.0
		if wide > 0.6:
			var outer: float = s[7] if right else s[8]
			slope.call(minf(k * (outer - wide), k * outer), maxf(k * (outer - wide), k * outer), half + beside - 0.05, 0.108, Paving.KERB, Paving.PAVEMENT)


func _flat(p: Vector2, y: float) -> Vector3:
	return Vector3(p.x - route.origin.x, y, p.y - route.origin.y)


## Four corners, a and b near, e and f far; seen from both sides.
func _patch(a: Vector3, b: Vector3, e: Vector3, f: Vector3, c: Color) -> void:
	var o := route.origin.posmod(4096.0)
	var up := (b - a).cross(e - a).normalized()
	if up.y < 0.0:
		up = -up
	for p: Vector3 in [a, f, b, a, e, f] if absf(up.y) > 0.5 and (b.x - a.x) * (f.z - a.z) - (b.z - a.z) * (f.x - a.x) < 0.0 else [a, b, f, a, f, e] if absf(up.y) > 0.5 else [a, b, f, a, f, e, a, f, b, a, e, f]:
		_road_v.append(p)
		_road_n.append(Vector3.UP)     # lit like the road, or the flanks would show as dark lines
		_road_c.append(c)
		_road_uv.append(o + Vector2(p.x, p.z))


## The cut end of a kerb and its pavement where a side street begins or ends.
func _kerb_ends(st: Array, d: float, which: Array) -> void:
	var t := route.track
	for m in 2:
		if not which[m]:
			continue
		var s: float = [1.0, -1.0][m]
		var walk := t.at(t.walk_l if m else t.walk_r, d)
		if walk < 0.3:
			continue
		var from := route.half_at(d) + t.at(t.park_l if m else t.park_r, d)
		var a: Vector3 = st[-2] + (st[-1] - st[-2]) * s * from + Vector3.UP * 0.11
		var b: Vector3 = st[-2] + (st[-1] - st[-2]) * s * (from + walk) + Vector3.UP * 0.11
		_patch(a, b, a + Vector3.DOWN * 0.45, b + Vector3.DOWN * 0.45, Paving.FACE)


## Whether side streets leave the road at distance d to the right and to the left.
func _openings(side: Array, d: float) -> Array:
	if side.is_empty():
		return [false, false]
	var t := route.track
	var mid := route.at(d)
	var right := _road_right(d) - mid
	return [_is_open(side, mid, right, route.half_at(d), t.at(t.park_r, d) + t.at(t.walk_r, d)), _is_open(side, mid, -right, route.half_at(d), t.at(t.park_l, d) + t.at(t.walk_l, d))]


## Whether a side street leaves the road here. `out` points across the edge.
func _is_open(side: Array, mid: Vector3, out: Vector3, half: float, beside: float) -> bool:
	var net := route.track.net
	var n := Vector2(out.x, out.z)
	var m := Vector2(mid.x, mid.z) + route.origin
	var p := m + n * (half + 0.2)
	var q := m + n * (half + maxf(beside, 0.4))
	for s: Array in side:
		if not (s[9] as Rect2).has_point(p) and not (s[9] as Rect2).has_point(q):
			continue
		var ab: Vector2 = s[1]
		var l := ab.length()
		if l < 0.5 or absf(ab.dot(n)) < (0.2 if net.kind[s[6]] < 14 else 0.45) * l or absf(minf(s[3], s[4]) - mid.y) > 2.5:
			continue
		for x: Vector2 in [p, q]:
			var t: float = (x - s[0]).dot(ab) / (l * l)
			if t > -0.02 and t < 1.02 and absf(ab.cross(x - s[0])) / l < s[2]:
				return true
	return false


## Tram tracks in or across the ridden road, its pavements and the edge of its verge: these lie higher than the land and would hide them.
func _rails(start: float, stop: float) -> void:
	var net := route.track.net
	var tracks := []
	var line := _line_of_road(start, stop)
	var box := Rect2(Vector2(line[0][0].x, line[0][0].z) + route.origin, Vector2.ZERO)
	for x: Array in line:
		box = box.expand(Vector2(x[0].x, x[0].z) + route.origin)
	for s in net.inside(box.grow(12.0)):
		if net.kind[net.sway[s]] > 19 and not net.has_flag(s, Streets.TUNNEL):
			tracks.append(s)
	# height of the rails at a place, NAN away from the road
	var top := func(p: Vector3) -> float:
		var spot := Vector2(p.x, p.z)
		for slope: Array in _slopes:
			if (slope[2] as Rect2).has_point(spot) and Geometry2D.is_point_in_polygon(spot, slope[0]):
				var hit: Variant = (slope[1] as Plane).intersects_ray(Vector3(p.x - route.origin.x, p.y + 50.0, p.z - route.origin.y), Vector3.DOWN)
				if hit != null and absf(hit.y - p.y) < 1.5:
					return hit.y + 0.018
		var at := _on_line(line, Vector2(p.x, p.z), 14.0)
		if at.is_empty():
			return NAN
		var here: Array = line[at[0]]
		var next: Array = line[at[0] + 1]
		var y := lerpf(here[0].y, next[0].y, at[1])
		if absf(p.y - y) > 1.5:
			return NAN
		var x := absf(at[2])
		var half: float = lerpf(here[2], next[2], at[1])
		var beside: float = here[3] if at[2] > 0.0 else here[4]
		var walk: float = here[5] if at[2] > 0.0 else here[6]
		if x <= half + beside - walk:
			return y + 0.018
		var lift := 0.11 if walk > 0.3 else 0.0
		if x <= half + beside:
			return y + lift + 0.018
		var down := (x - half - beside) * (0.6 + lift) / 1.6      # as the verge falls
		return y + lift + 0.018 - down if down < 0.4 else NAN
	for s: int in tracks:
		var a := net.node(net.sa[s])
		var b := net.node(net.sb[s])
		var parts := maxi(1, ceili(a.distance_to(b) / 2.0))
		var n := Vector3(a.z - b.z, 0, b.x - a.x).normalized()
		var from := a
		var y0: float = top.call(a)
		for i in parts:
			var p := a.lerp(b, (i + 1.0) / parts)
			var y1: float = top.call(p)
			_rail_piece(top, from, y0, p, y1, n, 0)
			from = p
			y0 = y1


## Rails from u to w, whose height top() is known at both ends; halved where they go over a bend or the edge of the road.
func _rail_piece(top: Callable, u: Vector3, yu: float, w: Vector3, yw: float, n: Vector3, deep: int) -> void:
	var m := (u + w) / 2.0
	var ym: float = top.call(m)
	var none := int(is_nan(yu)) + int(is_nan(ym)) + int(is_nan(yw))
	if none == 3:
		return
	if deep < 5 and (none > 0 or absf(ym - (yu + yw) / 2.0) > 0.008):
		_rail_piece(top, u, yu, m, ym, n, deep + 1)
		_rail_piece(top, m, ym, w, yw, n, deep + 1)
		return
	if none > 0:
		return
	var shift := Vector3(route.origin.x, 0, route.origin.y)
	u = Vector3(u.x, yu, u.z) - shift
	w = Vector3(w.x, yw, w.z) - shift
	for rail: float in [-Trams.GAUGE, Trams.GAUGE]:
		_band([u, u + n, w, w + n], rail - 0.10, rail + 0.10, rail - 0.10, rail + 0.10, 0.0, 0.0, Trams.GROOVE)
		_band([u, u + n, w, w + n], rail - 0.04, rail + 0.04, rail - 0.04, rail + 0.04, 0.006, 0.006, Trams.STEEL)



## Lane markings of a street, by what the map says about its lanes.
func _mark(st: Array, marks: Array, h0: float, h1: float, d: float, open: Array) -> void:
	var line := func(x0: float, x1: float, wide: float) -> void:       # metres from the middle, here and further on
		_band(st, x0 - wide, x0 + wide, x1 - wide, x1 + wide, 0.012, 0.012, WHITE)
	for k in 2:
		var lane: float = marks[2 + k]
		if lane <= 0.0:
			continue
		var s := 1.0 - 2.0 * k
		var own := lane > 1.7              # a lane of its own has broad lines on both sides, and a buffer to the parking strip
		var gap := maxf(lane - 2.1, 0.0) + (0.12 if own else 0.0)
		var y := 0.012
		if open[k]:                        # red where cars turn across it
			_band(st, s * (h0 - lane), s * (h0 - gap), s * (h1 - lane), s * (h1 - gap), 0.008, 0.008, Color("d0343f"))
		if own and open[k]:                # blocks instead of a line
			for x: float in [h0 - lane, h0 - gap]:
				for j in 2:
					var a: Vector3 = st[0].lerp(st[2], j * 0.5 + 0.05)
					var b: Vector3 = st[0].lerp(st[2], j * 0.5 + 0.30)
					var r: Vector3 = st[1] - st[0]
					_band([a, a + r, b, b + r], s * x - 0.24, s * x + 0.24, s * x - 0.24, s * x + 0.24, y, y, WHITE)
		elif own:
			line.call(s * (h0 - lane), s * (h1 - lane), 0.11)
			if marks[4] & (2 << k):        # posts and bumps between two lines
				line.call(s * (h0 - lane - 0.55), s * (h1 - lane - 0.55), 0.09)
				if fmod(d, 4.0) < 0.9:
					_guard.append([d + 0.5, s * (h0 - lane - 0.28), fmod(d, 12.0) < 0.9])
			if gap > 0.2:
				line.call(s * (h0 - gap), s * (h1 - gap), 0.11)
		elif fmod(d, 4.0) < 1.9:
			line.call(s * (h0 - lane), s * (h1 - lane), 0.06)
	var n: int = marks[0] + marks[1]
	if n < 2:
		return
	var right: float = h0 - marks[2] - (0.6 if marks[4] & 2 else 0.0)
	var wide: float = (right + h0 - marks[3] - (0.6 if marks[4] & 4 else 0.0)) / n
	var dash := fmod(d, 12.0) < 3.9
	for k in range(1, n):
		var x0 := right - k * wide
		var x1 := x0 + (h1 - h0) * (1.0 - 2.0 * k / n)
		if k != marks[0]:
			if dash: line.call(x0, x1, 0.06)
		elif marks[4] & 1:
			if n > 2 and not open[0] and not open[1]:
				line.call(x0, x1, 0.07)
			elif dash:
				line.call(x0, x1, 0.06)


## The bicycle on the lane, upright for whoever rides towards it.
func _bike_mark(d: float, x: float) -> void:
	var c := route.at(d)
	var right := route.at(d, 1.0) - c
	var ahead := route.at(d + 1.0) - c
	c += right * x + Vector3.UP * 0.016
	var line := func(a: Vector2, b: Vector2) -> void:
		var p := c + right * a.x + ahead * a.y * 1.5
		var q := c + right * b.x + ahead * b.y * 1.5
		var t := (q - p).normalized()
		var n := Vector3(-t.z, 0, t.x) * 0.035
		_band([p, p + n, q, q + n], -1.0, 1.0, -1.0, 1.0, 0.0, 0.0, WHITE)
	for w: float in [-0.42, 0.42]:
		for i in 12:
			line.call(Vector2(w, 0.26) + Vector2.from_angle(i * TAU / 12) * 0.25, Vector2(w, 0.26) + Vector2.from_angle((i + 1) * TAU / 12) * 0.25)
	for p: Array in [[-0.42, 0.26, -0.18, 0.66], [-0.18, 0.66, 0.26, 0.66], [0.42, 0.26, 0.24, 0.74], [-0.18, 0.66, 0.02, 0.26], [0.02, 0.26, 0.26, 0.62], [-0.42, 0.26, 0.02, 0.26], [-0.28, 0.76, -0.10, 0.76], [0.14, 0.78, 0.30, 0.74]]:
		line.call(Vector2(p[0], p[1]), Vector2(p[2], p[3]))


const WHITE := Color("f4f4f4")
const ROADWAY := [Color("7f86a6"), Color("cbb487"), Color("b3adb0")]     # asphalt, loose, stones


func _strip(st: Array, x0: float, x1: float, y0: float, y1: float, c: Color) -> void:
	_band(st, x0, x1, x0, x1, y0, y1, c)


## A strip of the road from (x0 .. x1) to (x2 .. x3) metres right of the middle, y0 .. y1 high.
func _band(st: Array, x0: float, x1: float, x2: float, x3: float, y0: float, y1: float, c: Color) -> void:
	if x0 > x1:                       # always from left to right, so it faces up
		_band(st, x1, x0, x3, x2, y1, y0, c)
		return
	var r0: Vector3 = st[1] - st[0]
	var r1: Vector3 = st[3] - st[2]
	var a: Vector3 = st[0] + r0 * x0
	var b: Vector3 = st[0] + r0 * x1
	var e: Vector3 = st[2] + r1 * x2
	var f: Vector3 = st[2] + r1 * x3
	a.y += y0
	b.y += y1
	e.y += y0
	f.y += y1
	var n := (b - a).cross(e - a).normalized()
	var o := route.origin.posmod(4096.0)
	_road_v.append_array([a, f, b, a, e, f])
	_road_n.append_array([n, n, n, n, n, n])
	_road_c.append_array([c, c, c, c, c, c])
	var uv := [Vector2(o.x + a.x, o.y + a.z), Vector2(o.x + f.x, o.y + f.z), Vector2(o.x + b.x, o.y + b.z), Vector2(o.x + e.x, o.y + e.z)]
	_road_uv.append_array([uv[0], uv[1], uv[2], uv[0], uv[3], uv[1]])


func _frame(node: Node3D, d: float) -> Node3D:
	var f := Node3D.new()
	var here := route.at(d)
	var ahead := route.at(d + 3.0) if d + 3.0 < route.length else here * 2.0 - route.at(d - 3.0)
	f.position = here - node.position       # the zero point may have moved since the piece was made
	f.rotation.y = atan2(here.x - ahead.x, here.z - ahead.z)
	node.add_child(f)
	return f


func _gate(node: Node3D, d: float, text: String) -> void:
	var f := _frame(node, d)
	var wide := maxf(route.half_at(d) + 0.9, 3.0)
	for s in [-1, 1]:
		var post := CylinderMesh.new()
		post.top_radius = 0.16
		post.bottom_radius = 0.16
		post.height = 6.5
		_mesh(f, post, Cyclist.cel(Color("ffffff"))).position = Vector3(s * wide, 2.0, 0)
	var banner := BoxMesh.new()
	banner.size = Vector3(wide * 2.0 + 0.6, 1.3, 0.25)
	_mesh(f, banner, Cyclist.cel(Color("ff3b4e"))).position.y = 4.9
	_label(f, text, Vector3(0, 4.9, 0.14), 150)


func _sign(node: Node3D, d: float, text: String, x: float) -> void:
	var f := _frame(node, d)
	var post := CylinderMesh.new()
	post.top_radius = 0.05
	post.bottom_radius = 0.05
	post.height = 2.6
	_mesh(f, post, Cyclist.cel(Color("c9d1da"))).position = Vector3(x, 0.6, 0)
	var board := BoxMesh.new()
	board.size = Vector3(1.5, 0.7, 0.08)
	_mesh(f, board, Cyclist.cel(Color("2f6bff"))).position = Vector3(x, 1.9, 0)
	_label(f, text, Vector3(x, 1.9, 0.05), 64)


## [district, town, street] at distance d; empty strings where unknown.
func place_at(d: float) -> Array:
	var land: Variant = _land_at(d)
	if land == null:
		return ["", "", ""]
	var k: int = int(d / Route.STEP) - land.first
	return land.places[k] + [land.names[k]]


## Street names, side streets at junctions, and a yellow sign on entering a district or town.
func _name_signs(node: Node3D, start: float, stop: float) -> void:
	var a := ceili(start / Route.STEP)
	var b := ceili(stop / Route.STEP)
	var taken := []               # signs keep their distance; only those at junctions may not move
	for km in range(int(start / 1000.0), int(stop / 1000.0) + 2):
		taken.append(km * 1000.0)
	var put_up := func(d: float, rows: Array, bottom: float) -> void:
		var tries := range(9).map(func(k: int) -> float: return d + 7.0 * k).filter(func(x: float) -> bool: return not taken.any(func(t: float) -> bool: return absf(t - x) < 14.0))
		var spot := _spot(tries, _board_width(rows), 0.3) if not tries.is_empty() else Vector2(NAN, 0.0)
		if not is_nan(spot.x):
			taken.append(spot.x)
			_note_board(spot.x, spot.y, _board_width(rows))
			_board(_frame(node, spot.x), rows, spot.y, bottom)
	for land in [route.track] if town else lands:
		var last := {}            # name -> sample, so that a divided or crooked junction shows one sign
		for c in land.crossings:
			if c[0] >= b:
				break
			if c[0] - last.get(c[1], -100) < 30:
				continue
			last[c[1]] = c[0]
			if c[0] < a or c[0] == land.last:
				continue
			var text: String = ("← " if c[2] else "") + c[1] + (" →" if c[3] else "")
			var at := c[0] * Route.STEP as float
			var rows := [[text, 0.42, Color("f4f6ff"), INK]]
			var spot := _spot([maxf(at - 6.0, 0.0), at - 9.0, at - 12.0, at - 16.0, at - 3.0], _board_width(rows))
			if is_nan(spot.x):
				continue
			taken.append(spot.x)
			_note_board(spot.x, spot.y, _board_width(rows))
			_board(_frame(node, spot.x), rows, spot.y, 2.05)
	for i in range(a, b):
		var land: Variant = _land_at(i * Route.STEP)
		if land == null:
			continue
		var k: int = i - land.first
		var name: String = land.names[k]
		if name != "" and k + 15 < land.names.size() and land.names[k + 15] == name and (k == 0 or land.names[k - 1] != name):
			put_up.call(i * Route.STEP + 6.0, [[name, 0.34, BLUE, Color.WHITE]], 2.6)
		var before := place_at((i - 1) * Route.STEP) if i > 0 else ["", "", ""]
		var place: Array = land.places[k]
		var known: bool = before[0] + before[1] != "" or i == 0
		if known and town and not (_place_changes(k, before, place) if i > 0 else land.seg[k] >= 0 and land.net.kind[land.net.sway[land.seg[k]]] < 8):
			known = false
		if known and place[0] + place[1] != "" and (place[0] != before[0] or place[1] != before[1]):
			var rows := [[place[0], 0.75, YELLOW, INK]] if place[0] != "" else []
			rows.append([place[1], 0.5 if place[0] != "" else 0.75, YELLOW, INK])
			put_up.call(i * Route.STEP + (24.0 if i == 0 else 0.0), rows, 1.7)


## Yellow signs stand on real streets, not on paths and in yards, and only where the place then stays the same for a while.
func _place_changes(k: int, before: Array, place: Array) -> bool:
	var t := route.track
	if t.seg[k] < 0 or t.net.kind[t.net.sway[t.seg[k]]] > 7:
		return false
	for m in range(12, 61, 12):
		if k + m <= t.last and (t.places[k + m] as Array)[1 if place[0] == "" else 0] != place[1 if place[0] == "" else 0]:
			return false
		if k - m >= 0 and (t.places[k - m] as Array).slice(0, 2) == place.slice(0, 2):
			return false
	return before.slice(0, 2) != place.slice(0, 2)


static func _board_width(rows: Array) -> float:
	var wide := 0.8
	for r: Array in rows:
		if r[0] != "":
			wide = maxf(wide, ThemeDB.fallback_font.get_string_size(r[0], HORIZONTAL_ALIGNMENT_LEFT, -1, 64).x / 64.0 * r[1] * 0.62 + 0.3)
	return wide


## A sign on two posts right of the road. Rows from the top: [text, height, board colour, text colour].
func _board(f: Node3D, rows: Array, x := 3.9, bottom := 2.6) -> void:
	var wide := _board_width(rows)
	var y := bottom
	rows = rows.filter(func(r): return r[0] != "")
	for k in range(rows.size() - 1, -1, -1):
		var tall: float = rows[k][1]
		var board := BoxMesh.new()
		board.size = Vector3(wide, tall, 0.05)
		_mesh(f, board, Cyclist.cel(rows[k][2])).position = Vector3(x + wide / 2.0, y + tall / 2.0, 0)
		var l := _label(f, rows[k][0], Vector3(x + wide / 2.0, y + tall / 2.0, 0.035), 64)
		l.pixel_size = tall * 0.62 / 64.0
		l.modulate = rows[k][3]
		l.outline_size = 0
		y += tall
	for s in [0.12, wide - 0.12]:
		var pole := CylinderMesh.new()
		pole.top_radius = 0.035
		pole.bottom_radius = 0.035
		pole.height = y + 0.6
		pole.radial_segments = 8
		_mesh(f, pole, Cyclist.cel(Color("c9d1da"))).position = Vector3(x + s, y - pole.height / 2.0, -0.06)


## The name of a stop, on both sides of its post.
func _plate(f: Node3D, text: String) -> void:
	var tall := 0.24
	var wide := ThemeDB.fallback_font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 64).x / 64.0 * tall * 0.62 + 0.16
	var board := BoxMesh.new()
	board.size = Vector3(wide, tall, 0.03)
	var y := 2.1
	_mesh(f, board, plate_mat).position = Vector3(wide / 2.0 + 0.04, y, 0)
	for s: float in [1.0, -1.0]:
		var l := _label(f, text, Vector3(wide / 2.0 + 0.04, y, 0.022 * s), 64)
		l.rotation.y = 0.0 if s > 0.0 else PI
		l.pixel_size = tall * 0.62 / 64.0
		l.modulate = INK
		l.outline_size = 0
		l.visibility_range_end = 90.0


## The name of a shop or place on its wall. Colours follow Houses.Sign.
func _shop_sign(f: Node3D, text: String, style: int, tall: float) -> void:
	var look: Array = [[Color("f4f6ff"), INK], [Color("d8433c"), Color.WHITE], [Color("5a3b4e"), Color("ffe9c4")], [Color("e8b04a"), INK], [Color("24406e"), Color.WHITE],
		[Color("2f7f86"), Color.WHITE], [Color("2a4d9b"), Color.WHITE], [Color("2f8f6a"), Color.WHITE], [Color("7a3f6b"), Color.WHITE]][clampi(style, 0, 8)]
	var wide := ThemeDB.fallback_font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 48).x / 48.0 * tall
	var board := BoxMesh.new()
	board.size = Vector3(wide + tall * 0.7, tall * 1.5, 0.08)
	var m := _mesh(f, board, _paint(look[0]))
	m.visibility_range_end = 150.0
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var l := _label(f, text, Vector3(0, 0, 0.06), 48)
	l.pixel_size = tall / 48.0
	l.modulate = look[1]
	l.outline_size = 0
	l.visibility_range_end = 110.0


## One material per colour, so signs cost little.
func _paint(c: Color) -> ShaderMaterial:
	if not _paints.has(c):
		_paints[c] = Cyclist.cel(c, 0, 0)
	return _paints[c]


func _label(parent: Node3D, text: String, pos: Vector3, size: int) -> Label3D:
	var l := Label3D.new()
	l.text = text
	l.font_size = size
	l.outline_size = size / 6
	l.outline_modulate = Color("171329")
	l.pixel_size = 0.0065
	l.position = pos
	parent.add_child(l)
	return l


# --- sky dressing

## A cloud or tree crown: overlapping spheres (xyz, radius) with a wobbly surface.
static func puff(sd: int, blobs: Array, rough: float, S: int, R: int) -> ArrayMesh:
	var n := FastNoiseLite.new()
	n.seed = sd
	n.frequency = 0.9
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for b: Vector4 in blobs:
		var c := Vector3(b.x, b.y, b.z)
		for i in S:
			for j in R:
				var p := []
				for o in [[0, 0], [1, 0], [1, 1], [0, 1]]:
					var a: float = ((i + o[0]) % S) * TAU / S
					var t: float = (j + o[1]) * PI / R
					var d := Vector3(sin(t) * cos(a), cos(t), sin(t) * sin(a))
					p.append([c + d * b.w * (1 + rough * n.get_noise_3dv(d * 3 + c) * 2), d])
				for k in [0, 2, 1, 0, 3, 2]:
					st.set_normal(p[k][1])
					st.add_vertex(p[k][0])
	return st.commit()


func _build_backdrop() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	var cloud := Cyclist.cel(Color("ffffff"), 0, 0)
	cloud.shader = cloud.shader.duplicate()
	cloud.shader.code = cloud.shader.code.replace("specular_disabled;", "specular_disabled, fog_disabled;")
	cloud.set_shader_parameter("shade", Vector3(0.66, 0.80, 0.97))
	cloud.set_shader_parameter("cut", 0.05)
	for i in 22:
		var a := i * TAU / 22 + rng.randf_range(-0.08, 0.08)
		var blobs := []
		var wide := rng.randf_range(60, 105)
		for k in 16:
			var u := rng.randf_range(-1, 1)
			var r := rng.randf_range(15, 27) * (1.15 - absf(u) * 0.6)
			blobs.append(Vector4(u * wide, r * 0.35 + (1 - u * u) * rng.randf_range(0, 62), rng.randf_range(-10, 10), r))
		var c := _mesh(backdrop, puff(i + 20, blobs, 0.05, 14, 9), cloud)
		c.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		c.position = Vector3(sin(a) * 1150, 190 + (i % 3) * 60, -cos(a) * 1150)
		c.rotation.y = -a
		c.scale = Vector3.ONE * 1.5
	var n := FastNoiseLite.new()
	n.frequency = 0.011
	for layer in 2:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var radius := 1000.0 - layer * 180.0
		for i in 240:
			var p := []
			for k in [i, (i + 1) % 240]:
				var a: float = k * TAU / 240
				var top := (150.0 - layer * 65.0) + n.get_noise_2d(cos(a) * 190 + layer * 900, sin(a) * 190) * (240.0 - layer * 120.0)
				var out := Vector3(cos(a), 0, sin(a)) * radius
				p.append([out + Vector3.DOWN * 260, 0.0])
				p.append([out + Vector3.UP * maxf(top, 12.0), 1.0])
			for k in [0, 1, 3, 0, 3, 2]:
				st.set_uv(Vector2(0, p[k][1]))
				st.add_vertex(p[k][0])
		var m := ShaderMaterial.new()
		m.shader = preload("res://shaders/mountain.gdshader")
		m.set_shader_parameter("col", [Color("7fa6df"), Color("5f9fc0")][layer])
		var ridge := _mesh(backdrop, st.commit(), m)
		ridge.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mountains.append(ridge)
