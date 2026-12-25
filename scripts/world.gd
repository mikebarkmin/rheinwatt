class_name World extends Node3D
## Streams the land and the road around the rider, so routes can be any length.

var view := 5                 # terrain chunks in each direction, see Graphics
var houses_from := 400.0      # metres to the simple houses of the horizon
var near := 1.0               # share of the distances at which trees and plants are drawn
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
var daylight := Daylight.new(air)
var weather := Weather.new()
var focus: Variant = null     # fly mode: the point (city metres, height) around which the land is loaded instead of the rider
var town: CityMap             # the offline city map, while riding inside it
var _settled := []            # [middle, builder] once all land around is there
var _marks_wait := 0          # frames until the landmarks are looked through again
var _works := []              # closed roads whose barriers are still being made: [task, holder, node, place, turn]
var _warm := []               # models that will be needed sooner or later
var marks := {}               # landmark -> node
var _mark_job := []           # [task, id] while its mesh is being made
var credit := Label.new()
var facade_mat := ShaderMaterial.new()
var lamp: Mesh

var ground_mat := ShaderMaterial.new()
var road_mat := ShaderMaterial.new()
var guide_mat := ShaderMaterial.new()
var rock_mat := Cyclist.cel(Color("a7adc4"), 0, 2.0)
var tuft_mat := Cyclist.cel(Color.WHITE, 0, 0)
var flower_mat := Cyclist.cel(Color.WHITE, 0, 0)
var verge_mat := ShaderMaterial.new()
var meadow: Mesh
var corn: Mesh
var _verge := []                # pieces of the strip beside the road being made
var tree_mats: Array[ShaderMaterial] = []      # one for each kind in Flora
static var _models := []           # of the trees: [near, the same with few triangles]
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
	for m: ShaderMaterial in [ground_mat, road_mat, verge_mat]: m.shader = preload("res://shaders/ground.gdshader")
	ground_mat.set_shader_parameter("what", 3)
	ground_mat.set_shader_parameter("col", Color("6cc644"))
	ground_mat.set_shader_parameter("cut", 0.42)
	ground_mat.set_shader_parameter("shade", Vector3(0.42, 0.60, 0.72))
	road_mat.set_shader_parameter("what", 1)
	if _models.is_empty():
		for k in Flora.COUNT: _models.append([Flora.mesh(k), Flora.mesh(k, true)])
	for k in Flora.COUNT: tree_mats.append(Flora.material(k))
	rock = Props.rock()
	rock_mat.set_shader_parameter("leafy", 0.5)
	rock_mat.set_shader_parameter("sunny", 0.5)
	tuft = Props.grass()
	tuft_mat.set_shader_parameter("vertex_colors", true)
	flower = Props.flower()
	flower_mat.set_shader_parameter("vertex_colors", true)
	tuft_mat.set_shader_parameter("kind", 3)
	flower_mat.set_shader_parameter("kind", 4)
	for m: ShaderMaterial in [rock_mat, post_mat, works_mat, deck_mat]: m.set_shader_parameter("kind", 5)
	_wild.frequency = 0.02
	meadow = Props.stalks(false)
	corn = Props.stalks(true)
	verge_mat.set_shader_parameter("what", 2)
	verge_mat.set_shader_parameter("cut", 0.42)      # as the ground
	verge_mat.set_shader_parameter("shade", Vector3(0.42, 0.60, 0.72))
	post = Props.post()
	post_mat.set_shader_parameter("vertex_colors", true)
	lamp = Props.lamp()
	guide_mat.shader = preload("res://shaders/guide.gdshader")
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
	add_child(daylight)
	add_child(weather)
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
		source.status = Lang.t(OsmSource.ATTRIBUTION) + (Lang.t("  ·  Buildings, terrain and trees: Geobasis NRW, Landeshauptstadt Düsseldorf") if Streets.terrain() else "")
	elif real:
		source.start(route)
	else:
		source.stop()
	# with a horizon the haze is thin and goes on; without one the fog must hide the edge of the land
	_settled = []
	_marks_wait = 0
	_show_reach()
	air.fog_mode = Environment.FOG_MODE_EXPONENTIAL if horizon else Environment.FOG_MODE_DEPTH
	set_haze()


## How far the land goes and from where on the simple houses stand, see Graphics.
func set_reach(pieces: int, houses: float, share: float) -> void:
	view = pieces
	houses_from = houses
	_settled = []
	if not is_equal_approx(near, share):
		for k: Vector2i in chunks: _nearer(chunks[k], share / near)
		near = share
	_show_reach()


func _show_reach() -> void:
	facade_mat.set_shader_parameter("far_limit", houses_from if horizon else 0.0)
	if horizon: horizon.set_near(houses_from)


## Lets plants, trees and small things of a piece of land end earlier.
static func _nearer(node: Node3D, by: float) -> void:
	for n in node.get_children():
		if n is MultiMeshInstance3D:
			n.visibility_range_end *= by
			n.visibility_range_begin *= by


## Keeps the line about the map clear of a panel at the left.
func shift_credit(left: float, shown := true) -> void:
	var over: CanvasLayer = credit.get_parent()
	over.offset.x = left / 2.0
	over.visible = shown


## With a horizon the haze follows the time of day; without one the fog closes earlier in the mist.
func set_weather(mode: String) -> void:
	weather.set_mode(mode)
	for id: String in marks: marks[id].visible = not _sites[id].season or weather.look.lights
	daylight.gloom = weather.look.gloom
	daylight.set_mode(daylight.mode)
	set_haze()


func set_haze() -> void:
	air.fog_density = daylight.density() if horizon else 1.0
	air.fog_depth_begin = 160.0 if daylight.look.air > 700.0 else 40.0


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
	_place_works(true)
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
	guide_mat.set_shader_parameter("here", d)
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
		_marks_wait -= 1
		if _marks_wait <= 0 or not _mark_job.is_empty():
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
		node.visible = not _sites[id].season or weather.look.lights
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
	_marks_wait = 15                 # nothing is missing: a few times a second is enough


func _site(id: String) -> Dictionary:
	var s := Landmarks.site(id)
	_sites[id] = {at = Streets.project(s.lat, s.lon), far = s.far, reach = s.reach, season = Landmarks.SITES[id].has("season")}
	return _sites[id]


func _update_land(p: Vector2) -> void:
	var mid := Vector2i((p / ChunkBuilder.SIZE).floor())
	if jobs.is_empty() and stale.is_empty() and _settled == [mid, builder]:
		return
	var complete := jobs.is_empty()
	for k in jobs.keys():
		if WorkerThreadPool.is_task_completed(jobs[k][0]):
			WorkerThreadPool.wait_for_task_completion(jobs[k][0])
			var data: Dictionary = jobs[k][1][0]
			var outdated: bool = jobs[k][2] != builder and stale.has(k)
			jobs.erase(k)
			if chunks.has(k):
				chunks[k].queue_free()
			chunks[k] = _make_chunk(k, data)
			if near != 1.0: _nearer(chunks[k], near)
			if not outdated:
				stale.erase(k)
			break             # at most one per frame, to avoid stutter
	for k: Vector2i in chunks.keys():
		if maxi(absi(k.x - mid.x), absi(k.y - mid.y)) > view + 1:
			chunks[k].queue_free()
			chunks.erase(k)
			complete = false
			break             # freeing a whole row at once is a visible hitch
	for ring in view + 1:     # nearest first
		for x in range(-ring, ring + 1):
			for y in range(-ring, ring + 1):
				if maxi(absi(x), absi(y)) != ring:
					continue
				var k := mid + Vector2i(x, y)
				if jobs.has(k) or chunks.has(k) and not stale.has(k):
					continue
				complete = false
				if jobs.size() >= 8:
					break
				if town and not town.ready(Rect2(Vector2(k) * ChunkBuilder.SIZE, Vector2.ONE * ChunkBuilder.SIZE)):
					continue
				var holder := [null]
				var b := builder
				jobs[k] = [WorkerThreadPool.add_task(func(): holder[0] = b.build(k)), holder, b]
	_settled = [mid, builder] if complete and stale.is_empty() else []


## Whether everything around the rider is there.
func is_ready() -> bool:
	return paved and jobs.is_empty() and (town == null or town.is_idle() and _mark_job.is_empty() and (horizon == null or horizon.is_idle()))


## Loads on for some milliseconds. True once everything is there.
func hurry(d: float, msec: float) -> bool:
	var until := Time.get_ticks_usec() + int(msec * 1000.0)
	update(d, Vector3.ZERO)
	while not is_ready() and Time.get_ticks_usec() < until:
		OS.delay_usec(400)
		update(d, Vector3.ZERO)
	return is_ready()


## In the menu there is time to make one more of the models that would otherwise be made in the middle of a ride. False when all are there.
func warm_up() -> bool:
	if _warm.is_empty(): _warm = Shore.KINDS.keys() + [""]
	if _warm.size() == 1: return false
	Shore.mesh_of(_warm.pop_front())
	return true


## Blocks until the land around distance d is there (before showing a new route).
func finish_loading(d: float) -> void:
	_marks_wait = 0
	update(d, Vector3.ZERO)
	while not is_ready():
		OS.delay_msec(1)
		update(d, Vector3.ZERO)
	_place_works(true)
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
		node.set_meta("walls", data.get("walls", []))
		mat = ground_mat.duplicate()
		mat.set_shader_parameter("what", 0)
		mat.set_shader_parameter("stuffs", ImageTexture.create_from_image(data.stuffs))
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
				t.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, data.paving[pair[0]], [], {}, Mesh.ARRAY_CUSTOM_RG_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT if pair[0] == "road" else 0)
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
	if data.has("gardens"): Gardens.show(node, data.gardens)
	for k in Flora.COUNT:
		if not data.trees[k].is_empty():
			var near := _scatter(node, _models[k][0], tree_mats[k], data.trees[k], true)
			var far := _scatter(node, _models[k][1], tree_mats[k], data.trees[k], true)
			near.custom_aabb = near.get_aabb().merge(far.get_aabb())      # the range is measured from its middle: both must change over at once
			far.custom_aabb = near.custom_aabb
			near.visibility_range_end = Flora.NEAR
			far.visibility_range_begin = Flora.NEAR
			far.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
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


## No leaves closer to the camera than this.
func clear_leaves(metres: float) -> void:
	for m in tree_mats:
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
	if not _works.is_empty(): _place_works()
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


## Forty metres of the way ahead. In the city the streets of the map are ridden on (see Paving): only thin lines on both sides of the
## bicycle are added, in the colour of the slope, and what grows beside the street. Elsewhere, and where a recorded ride leaves
## the streets of the city, the road itself is made here.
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
	_verge = []
	var guide := []                    # [from, to, colour of the slope]
	while d < stop - 0.01:
		var turn: float = (st[-1] - st[-2]).dot(route.at(d + 4.0, 1.0) - route.at(d + 4.0)) if d + 4.0 < stop else 1.0
		var e := minf(d + (1.0 if turn < 0.985 or fmod(d, 2.0) > 0.5 else 2.0), stop)      # shorter pieces in tight bends
		st = [st[-2], st[-1], route.at(e), _road_right(e)]    # centre and one metre to the right, here and further on
		var g := route.grade_at(d)
		var land: Variant = _land_at(d)
		var i: int = int(d / Route.STEP) - land.first if land else 0
		var h0 := route.half_at(d)
		var h1 := route.half_at(e)
		if town and land.seg[i] >= 0:
			if absf(g) >= 0.03 or _turning(d):
				guide.append([d, e, Route.grade_color(g)])
			if land.bridge[i] == 0:
				for m in 2:
					var t := route.track
					var beside := t.at(t.park_l if m else t.park_r, d) + t.at(t.walk_l if m else t.walk_r, d)
					_verge.append([st[0], st[1] - st[0], st[2], st[3] - st[2], [1.0, -1.0][m], h0 + beside, h1 + beside, 0.0, 0.0, 0.0,
						Streets.shared().kinds[t.net.kind[t.net.sway[t.seg[i]]]] in ["path", "track"], true, 0.0, true])
			d = e
			continue
		var made: int = land.surface[i] if land else 0
		if town:                       # across country: a trodden path
			made = 1
			h0 = 1.2
			h1 = 1.2
		_band(st, -h0, h0, -h1, h1, 0.0, 0.0, ROADWAY[made])
		var one_way: bool = town != null or land != null and land.single[i] == 1
		var kerb := 0.20 if h0 > 1.6 else 0.10
		for s: float in [1.0, -1.0]:
			if absf(g) >= 0.03:        # shows the gradient; none where it is flat
				_band(st, s * h0, s * (h0 - kerb), s * h1, s * (h1 - kerb), 0.012, 0.012, Route.grade_color(g))
			if made == 0 and not one_way:
				_band(st, s * (h0 - 0.32), s * (h0 - 0.42), s * (h1 - 0.32), s * (h1 - 0.42), 0.012, 0.012, WHITE)
			if town:
				_verge.append([st[0], st[1] - st[0], st[2], st[3] - st[2], s, h0, h1, 1.6, 0.0, 0.6, true, true, 1.6, false])
			elif not (land != null and land.bridge[i] == 1):       # embankment, so the road never seems to float
				_band(st, s * h0, s * (h0 + 1.6), s * h1, s * (h1 + 1.6), 0.0, -1.6, Color("8fae5a"))
		if made == 0 and not one_way and fmod(d, 8.0) < 3.9:
			_strip(st, -0.07, 0.07, 0.012, 0.012, WHITE)
		d = e
	if not _road_v.is_empty():
		_mesh(node, _surface(), road_mat)
	if not guide.is_empty():
		for list in [_road_v, _road_n, _road_c, _road_uv]:
			list.clear()
		_ribbons(guide)
		_mesh(node, _surface(), guide_mat).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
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


func _surface() -> ArrayMesh:
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = _road_v
	a[Mesh.ARRAY_NORMAL] = _road_n
	a[Mesh.ARRAY_COLOR] = _road_c
	a[Mesh.ARRAY_TEX_UV] = _road_uv
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	return mesh


## Whether the way bends so much here that the lines help: at a corner or a junction where the ride turns off.
func _turning(d: float) -> bool:
	for shift: float in [-8.0, 0.0, 8.0]:
		var c := d + shift
		if c < 12.0 or c > route.length - 12.0:
			continue
		var a := route.at(c - 6.0) - route.at(c - 11.0)
		var b := route.at(c + 11.0) - route.at(c + 6.0)
		if absf(Vector2(a.x, a.z).angle_to(Vector2(b.x, b.z))) > 0.6:
			return true
	return false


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
		var half := route.half_at(d)
		var drop := clampf(route.at(d).y - land, 0.0, 2.5)
		var at_road := route.at(d) - node.position       # the drawn road ends a little before the last point
		var holder := [null]                # an excavator takes a quarter of a second: not in the middle of a picture
		_works.append([WorkerThreadPool.add_task(func() -> void: holder[0] = Roadworks.arrays(half, drop)), holder, node, at_road, atan2(-out.x, -out.y)])


## Puts up the barriers that are ready, or waits for all of them.
func _place_works(wait := false) -> void:
	for i in range(_works.size() - 1, -1, -1):
		var w: Array = _works[i]
		if not wait and not WorkerThreadPool.is_task_completed(w[0]): continue
		WorkerThreadPool.wait_for_task_completion(w[0])
		_works.remove_at(i)
		if not is_instance_valid(w[2]) or (w[2] as Node).is_queued_for_deletion(): continue
		var mesh := ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, w[1][0])
		var works := _mesh(w[2], mesh, works_mat)
		works.position = w[3]
		works.rotation.y = w[4]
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


## How much of the way from a to b (places in the ride) is free before the wall of a house, 0..1.
func free_way(a: Vector3, b: Vector3) -> float:
	if route.origin == Vector2.ZERO and town == null: return 1.0
	var p := Vector2(a.x, a.z) + route.origin
	var q := Vector2(b.x, b.z) + route.origin
	var chunk: Node3D = chunks.get(Vector2i((p / ChunkBuilder.SIZE).floor()))
	if chunk == null or not chunk.has_meta("walls"): return 1.0
	var box := Rect2(p, Vector2.ZERO).expand(q)
	var free := 1.0
	for wall: Array in chunk.get_meta("walls"):
		if not (wall[0] as Rect2).intersects(box): continue
		var ring: PackedVector2Array = wall[1]
		if Geometry2D.is_point_in_polygon(p, ring):          # in the gateway of a house, or a shoulder in the wall it rides along
			for i in ring.size():
				if absf((ring[i] - ring[i - 1]).normalized().dot((q - p).normalized())) > 0.7 and Geometry2D.get_closest_point_to_segment(p, ring[i - 1], ring[i]).distance_to(p) < 0.8: free = 0.0
			continue
		for i in ring.size():
			var hit: Variant = Geometry2D.segment_intersects_segment(p, q, ring[i - 1], ring[i])
			if hit != null: free = minf(free, p.distance_to(hit) / maxf(p.distance_to(q), 0.01))
	return free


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


## What grows along a piece of road, and where that is not a street of the map also the strip between it and the land. False while the land is missing.
func _grow(node: Node3D) -> bool:
	var pieces: Array = node.get_meta("verge")[0]
	var origin: Vector2 = node.get_meta("verge")[1]
	var looks := []
	for p: Array in pieces:
		var near: Vector3 = p[0] + p[1] * p[4] * (p[5] + maxf(p[7], 0.9))
		var far: Vector3 = p[2] + p[3] * p[4] * (p[6] + maxf(p[12], 0.9))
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
		if not p[13]:                    # a street of the map has its own edge
			var row := []
			for e in 2:                  # here and further on: at the road, out on the land, and steeply down to land that lies deeper
				var look: Color = looks[i][e]
				var worn_grass := look.lerp(Color("86a84a"), 0.6) if look.g > look.b * 1.25 else look
				var edge: float = p[5 + e] + out
				for x: Array in [[p[5 + e], p[8], worn_grass], [edge, -p[9], look], [edge + 0.05, -p[9] - 2.0, look]]:
					row.append([(p[e * 2] + p[e * 2 + 1] * s * x[0]) + Vector3.UP * x[1], x[2]])
			for q: int in [0, 4, 1, 0, 3, 4, 1, 5, 2, 1, 4, 5] if s > 0.0 else [0, 1, 4, 0, 4, 3, 1, 2, 5, 1, 5, 4]:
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
			put.call(blades, (0.55 if p[13] else 0.08) + pow(rng.randf(), 1.6) * 1.5, rng.randf_range(0.55, 1.15), null)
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
	if not v.is_empty():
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


## The two lines beside the way of the rider, over the pieces [from, to, colour]. Their points are a mean over 2.5 m, so they bend evenly.
func _ribbons(pieces: Array) -> void:
	var k := 0
	while k < pieces.size():
		var last := k
		while last + 1 < pieces.size() and pieces[last + 1][0] - pieces[last][1] < 0.01: last += 1
		var from: float = pieces[k][0]
		var n := maxi(1, roundi((pieces[last][1] - from) / 0.5))
		for s: float in [-0.95, 0.95]:
			var raw := PackedVector3Array()
			for i in range(-5, n + 6):
				var d := clampf(from + i * 0.5, 0.0, route.length)
				raw.append(route.at(d, route.line_at(d) + s))
			var points := PackedVector3Array()
			for i in range(5, n + 6):
				var sum := raw[i] * 6.0
				for w in range(1, 6): sum += (raw[i - w] + raw[i + w]) * (6.0 - w)
				points.append(sum / 36.0)
			var piece := k
			var before := Vector3.ZERO            # half the width to the right, at the last point
			for i in points.size():
				var t := points[mini(i + 1, points.size() - 1)] - points[maxi(i - 1, 0)]
				var ahead := route.at(clampf(from + i * 0.5 + 0.5, 0.0, route.length)) - route.at(clampf(from + i * 0.5 - 0.5, 0.0, route.length))
				var right := Vector3(-t.z, 0, t.x).normalized() * 0.05
				if i > 0 and t.dot(ahead) > 0.0 and before != Vector3.ZERO:       # on the inner side of a very tight turn the line would run backwards
					while piece < last and from + (i - 0.5) * 0.5 > pieces[piece][1]: piece += 1
					var c: Color = pieces[piece][2]
					var a := points[i - 1] - before + Vector3(0, 0.02, 0)
					var b := points[i - 1] + before + Vector3(0, 0.02, 0)
					var e := points[i] - right + Vector3(0, 0.02, 0)
					var f := points[i] + right + Vector3(0, 0.02, 0)
					for v: Vector3 in [a, f, b, a, e, f]:
						_road_v.append(v)
						_road_n.append(Vector3.UP)
						_road_c.append(c)
						_road_uv.append(Vector2(from + i * 0.5, 0.0))      # how far along the ride
				before = right if t.dot(ahead) > 0.0 else Vector3.ZERO
		k = last + 1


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
		var at := PackedVector3Array()          # every corner once, the noise is slow
		var out := PackedVector3Array()
		for i in S:
			var a := i * TAU / S
			for j in R + 1:
				var t := j * PI / R
				var d := Vector3(sin(t) * cos(a), cos(t), sin(t) * sin(a))
				out.append(d)
				at.append(c + d * b.w * (1 + rough * n.get_noise_3dv(d * 3 + c) * 2))
		for i in S:
			for j in R:
				var p := [i * (R + 1) + j, (i + 1) % S * (R + 1) + j, (i + 1) % S * (R + 1) + j + 1, i * (R + 1) + j + 1]
				for k in [0, 2, 1, 0, 3, 2]:
					st.set_normal(out[p[k]])
					st.add_vertex(at[p[k]])
	return st.commit()


func _build_backdrop() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	var cloud := Cyclist.cel(Color("ffffff"), 0, 0)
	cloud.shader = cloud.shader.duplicate()
	cloud.shader.code = cloud.shader.code.replace("specular_disabled;", "specular_disabled, fog_disabled;").replace("	ALBEDO = c;", "	ALBEDO = c * (1.0 - 0.6 * lamps);")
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
