class_name Weather extends Node3D
## Seasons and weather: colour of leaves, snow, wet roads, what falls from the sky, and Christmas lights in the pedestrian streets.
## Only the look and the sound change; speed and power stay as they are. The shaders read autumn, snow, wet, bare (no leaves), spring and frost (shader_globals).

const MODES := {"spring": "Spring blossom", "summer": "Summer, dry", "rain": "Summer rain", "autumn": "Autumn leaves", "storm": "Autumn rain", "winter": "Winter, frost", "snow": "Snow", "christmas": "Christmas", "clock": "As the calendar says"}
# gloom: how grey the light is; falls: 0 nothing, 1 rain, 2 snow, 3 leaves; much: how many of them; lights: Christmas lights
const LOOKS := {
	"spring": {autumn = 0.0, snow = 0.0, wet = 0.0, bare = 0.0, spring = 1.0, frost = 0.0, gloom = 0.0, falls = 0, much = 0.0, lights = false},
	"summer": {autumn = 0.0, snow = 0.0, wet = 0.0, bare = 0.0, spring = 0.0, frost = 0.0, gloom = 0.0, falls = 0, much = 0.0, lights = false},
	"rain": {autumn = 0.0, snow = 0.0, wet = 1.0, bare = 0.0, spring = 0.0, frost = 0.0, gloom = 0.75, falls = 1, much = 1.0, lights = false},
	"autumn": {autumn = 1.0, snow = 0.0, wet = 0.0, bare = 0.0, spring = 0.0, frost = 0.0, gloom = 0.10, falls = 3, much = 0.10, lights = false},
	"storm": {autumn = 1.0, snow = 0.0, wet = 1.0, bare = 0.0, spring = 0.0, frost = 0.0, gloom = 0.80, falls = 1, much = 0.8, lights = false},
	"winter": {autumn = 0.0, snow = 0.0, wet = 0.0, bare = 1.0, spring = 0.0, frost = 1.0, gloom = 0.25, falls = 0, much = 0.0, lights = false},
	"snow": {autumn = 0.0, snow = 1.0, wet = 0.0, bare = 1.0, spring = 0.0, frost = 0.0, gloom = 0.45, falls = 2, much = 1.0, lights = false},
	"christmas": {autumn = 0.0, snow = 0.75, wet = 0.0, bare = 1.0, spring = 0.0, frost = 0.0, gloom = 0.30, falls = 2, much = 0.35, lights = true},
}
const MANY := 1500
const APART := 26.0                   # metres between two garlands
const AROUND := 170.0
const BULBS: PackedStringArray = ["ffd98a", "ffd98a", "ff5a4a", "ffd98a", "7fe08a"]

var mode := "summer"
var look: Dictionary = LOOKS.summer
var _fall := MeshInstance3D.new()
var _mat := ShaderMaterial.new()
var _garland: Mesh
var _strings := {}                    # segment, number -> node
var _here := Vector2.INF
var _origin := Vector2.INF
var _was := Vector3.ZERO
var _ride := Vector3.ZERO


func _init() -> void:
	_mat.shader = preload("res://shaders/fall.gdshader")
	_fall.mesh = _flakes()
	_fall.material_override = _mat
	_fall.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_fall.custom_aabb = AABB(Vector3.ONE * -50000.0, Vector3.ONE * 100000.0)
	_fall.visible = false
	add_child(_fall)


static func _flakes() -> Mesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in MANY:
		var at := Vector3(rng.randf(), rng.randf(), rng.randf())
		var luck := Vector2(rng.randf(), rng.randf())
		for c: Vector2 in [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 0), Vector2(1, 1), Vector2(0, 1)]:
			st.set_uv(c)
			st.set_uv2(luck)
			st.add_vertex(at)
	return st.commit()


## The mode for a day of the year. Rain comes on one day in five, the same all day.
static func of_day(unix: int) -> String:
	var d := Time.get_date_dict_from_unix_time(unix)
	var n: int = d.month * 100 + d.day
	var rains := posmod(hash(unix / 86400), 5) == 0
	if n >= 1126 or n <= 106: return "christmas"
	if n <= 314: return "snow" if n <= 228 and posmod(hash(unix / 86400), 3) == 0 else "winter"
	if n <= 520: return "rain" if rains else "spring"
	if n >= 1001: return "storm" if rains else "autumn"
	return "rain" if rains else "summer"


func set_mode(what: String) -> void:
	mode = what if MODES.has(what) else "summer"
	look = LOOKS[of_day(int(Time.get_unix_time_from_system() + Time.get_time_zone_from_system().bias * 60)) if mode == "clock" else mode]
	for k: String in ["autumn", "snow", "wet", "bare", "spring", "frost"]: RenderingServer.global_shader_parameter_set(k, look[k])
	_fall.visible = look.falls > 0
	_mat.set_shader_parameter("what", maxi(look.falls, 1))
	# fewer of them: a larger box
	var wide: float = 26.0 / sqrt(maxf(look.much, 0.05))
	_mat.set_shader_parameter("box", Vector3(wide, 13.0, wide))
	_here = Vector2.INF
	if not look.lights: _clear()


func _clear() -> void:
	for k: Vector2i in _strings: _strings[k].queue_free()
	_strings.clear()


## at: the rider in the world; town: whether the ride is in the city map.
func update(dt: float, at: Vector3, origin: Vector2, town: bool) -> void:
	if dt > 0.0:
		var v := (at - _was) / dt
		_was = at
		_ride = _ride.lerp(v if v.length() < 30.0 else Vector3.ZERO, 1.0 - exp(-dt * 2.0))
		_mat.set_shader_parameter("ride", _ride)
	if not look.lights: return
	var p := Vector2(at.x, at.z) + origin
	if origin != _origin or not town:
		_clear()
		_origin = origin
		_here = Vector2.INF
	if not town or p.distance_to(_here) < 25.0: return
	_here = p
	var net := Streets.shared()
	var wanted := {}
	for s in net.inside(Rect2(p, Vector2.ZERO).grow(AROUND)):
		if not festive(net, s) or net.name_of(s) == "" or net.has_flag(s, Streets.BRIDGE | Streets.TUNNEL): continue
		var a := net.flat(net.sa[s])
		var b := net.flat(net.sb[s])
		var long := a.distance_to(b)
		if long < 14.0: continue
		var n := maxi(int(long / APART), 1)
		for i in n:
			var t := (i + 0.5) / n
			if a.lerp(b, t).distance_to(p) < AROUND: wanted[Vector2i(s, i)] = [a, b, t]
	for k: Vector2i in _strings.keys():
		if not wanted.has(k):
			_strings[k].queue_free()
			_strings.erase(k)
	for k: Vector2i in wanted:
		if not _strings.has(k): _hang(net, k, wanted[k][0], wanted[k][1], wanted[k][2])


## Pedestrian streets, and every small street of the old town.
static func festive(net: Streets, s: int) -> bool:
	var k := net.kind[net.sway[s]]
	return k == 14 or k in [4, 5, 7] and net.place(net.flat(net.sa[s]))[0] in ["Altstadt", "Carlstadt"]


func _hang(net: Streets, k: Vector2i, a: Vector2, b: Vector2, t: float) -> void:
	var node := MeshInstance3D.new()
	_strings[k] = node
	add_child(node)
	var mid := a.lerp(b, t)
	var dir := (b - a).normalized()
	var side := Vector2(-dir.y, dir.x)
	var half := clampf(net.width[net.sway[k.x]] / 20.0 + 0.35, 3.0, 7.0)
	for s in net.inside(Rect2(mid, Vector2.ZERO).grow(half + 4.0)):      # no post in the way of another street
		if s == k.x or net.kind[net.sway[s]] > 22: continue
		for e: float in [-half, half]:
			var foot := mid + side * e
			var on := Geometry2D.get_closest_point_to_segment(foot, net.flat(net.sa[s]), net.flat(net.sb[s]))
			if on.distance_to(foot) < 1.6: return
	for other: Vector2i in _strings:
		if other != k and _strings[other].mesh != null and Vector2(_strings[other].position.x, _strings[other].position.z).distance_to(mid - _origin) < 12.0: return
	if _garland == null: _garland = _make_garland()
	node.mesh = _garland
	node.visibility_range_end = AROUND
	var y := lerpf(Paving.top(net, k.x, net.sa[k.x]), Paving.top(net, k.x, net.sb[k.x]), t)
	var x := Vector3(side.x, 0, side.y)
	node.transform = Transform3D(Basis(x * half, Vector3.UP, x.cross(Vector3.UP)), Vector3(mid.x - _origin.x, y, mid.y - _origin.y))


## Two posts wound with lights and a string between them, with a star in the middle. One metre stands for half the width of the street.
static func _make_garland() -> Mesh:
	var posts := SurfaceTool.new()
	var bulbs := SurfaceTool.new()
	posts.begin(Mesh.PRIMITIVE_TRIANGLES)
	bulbs.begin(Mesh.PRIMITIVE_TRIANGLES)
	const FLAT := 0.25                 # undoes most of the stretching by half the width
	for s: float in [-1.0, 1.0]:
		_bar(posts, Vector3(s, -0.3, 0), Vector3(s, 5.4, 0), 0.05, FLAT, Color("2c4a3c"))
		for i in 16: _bulb(bulbs, Vector3(s + cos(i * 1.3) * 0.075 * FLAT, 0.9 + i * 0.28, sin(i * 1.3) * 0.075), 0.045, FLAT, Color(BULBS[0]))
	var before := Vector3(-1, 5.3, 0)
	for i in range(1, 25):
		var x := i / 12.0 - 1.0
		var p := Vector3(x, 5.3 - 0.75 * (1.0 - x * x), 0)
		_bar(posts, before, p, 0.012, 1.0, Color("22382e"))
		if i < 24: _bulb(bulbs, p + Vector3.DOWN * 0.09, 0.085, FLAT, Color(BULBS[i % BULBS.size()]))
		before = p
	for i in 10:                       # the star
		var a := i * TAU / 10.0
		var b := (i + 1) * TAU / 10.0
		var p := Vector3(sin(a) * FLAT, cos(a), 0) * (0.42 if i % 2 == 0 else 0.18)
		var q := Vector3(sin(b) * FLAT, cos(b), 0) * (0.42 if i % 2 == 1 else 0.18)
		var c := Vector3(0, 4.15, 0)
		for z: float in [0.05, -0.05]:
			for v: Vector3 in [Vector3(0, 0, z), p, q]:
				bulbs.set_color(Color("ffe9a8"))
				bulbs.add_vertex(c + v)
	_bar(posts, Vector3(0, 4.5, 0), Vector3(0, 4.6, 0), 0.012, FLAT, Color("22382e"))
	posts.generate_normals()
	var mesh := posts.commit()
	bulbs.commit(mesh)
	var dark := Cyclist.cel(Color.WHITE, 0, 0)
	dark.set_shader_parameter("vertex_colors", true)
	mesh.surface_set_material(0, dark)
	var glow := StandardMaterial3D.new()
	glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glow.vertex_color_use_as_albedo = true
	glow.vertex_color_is_srgb = true
	glow.cull_mode = BaseMaterial3D.CULL_DISABLED
	mesh.surface_set_material(1, glow)
	return mesh


static func _bar(st: SurfaceTool, a: Vector3, b: Vector3, r: float, squeeze: float, color: Color) -> void:
	var z := (b - a).normalized()
	var x := z.cross(Vector3.BACK).normalized()
	var y := Vector3.BACK
	st.set_color(color)
	for i in 6:
		var u := (x * cos(i * TAU / 6) * squeeze + y * sin(i * TAU / 6)) * r
		var v := (x * cos((i + 1) * TAU / 6) * squeeze + y * sin((i + 1) * TAU / 6)) * r
		for p: Vector3 in [a + u, b + u, b + v, a + u, b + v, a + v]: st.add_vertex(p)


static func _bulb(st: SurfaceTool, at: Vector3, r: float, squeeze: float, color: Color) -> void:
	st.set_color(color)
	var d := [Vector3.UP, Vector3.DOWN]
	var ring := [Vector3.RIGHT * squeeze, Vector3.BACK, Vector3.LEFT * squeeze, Vector3.FORWARD]
	for i in 4:
		for k in 2:
			for p: Vector3 in [d[k], ring[i], ring[(i + 1) % 4]]: st.add_vertex(at + p * r)
