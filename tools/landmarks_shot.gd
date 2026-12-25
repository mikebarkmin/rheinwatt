extends SceneTree
## Pictures of the landmarks, a rider beside each for scale, and the skyline from the Oberkassel bank:
##   godot --path . -s tools/landmarks_shot.gd -- OUT_DIR [ID ... | ID@DEGREES (from another side) | skyline | plain:ID (the distant version)]
const GROUND := 36.5        # town level for the skyline, metres above sea level
# from which side (degrees, 0 = from the south, 90 = from the east), height of the eye as a share of the landmark, closer (< 1) or further
const VIEW := {
	kaiserpfalz = [75, 0.9, 0.75], neanderthal = [200, 0.9, 0.9], uerdingen = [150, 0.6, 0.5], drehbruecke = [150, 1.0, 0.7], hafenbruecke = [100, 0.8, 0.7],
	theodor_heuss = [150, 0.8, 0.62], oberkassel = [170, 0.5, 0.6], rheinknie = [60, 0.5, 0.62], flughafen = [20, 1.4, 0.4], fleher = [50, 0.6, 0.72], hammer = [215, 0.9, 0.42], frings = [160, 1.0, 0.45],
	rheinturm = [40, 0.25, 1.0], zollhof = [-145, 0.3, 0.8], stadttor = [-55, 0.25, 0.95], landtag = [10, 2.2, 0.75], schlossturm = [-60, 0.3, 1.0], lambertus = [-70, 0.3, 0.95], rathaus = [20, 0.7, 0.8],
	tonhalle = [30, 0.9, 0.9], dreischeibenhaus = [-50, 0.2, 0.9], schauspielhaus = [-15, 0.5, 0.95], koe_bogen = [-40, 0.9, 0.7], koe_bogen_2 = [-130, 1.2, 0.8], johanneskirche = [-75, 0.2, 0.9], marx_haus = [160, 0.4, 0.95],
	hauptbahnhof = [-65, 0.5, 0.7], arena = [35, 1.8, 0.75], airport_tower = [30, 0.3, 0.9], antonius = [155, 0.35, 0.95], mauritius = [-20, 0.35, 0.95], buederich_tower = [-30, 0.4, 1.2], haus_meer = [10, 1.0, 0.75],
	teloy_muehle = [-35, 0.4, 1.1], quirinus = [-20, 0.6, 0.95], victoria = [20, 0.2, 0.95], colorium = [40, 0.2, 1.0],
	belsenplatz = [35, 0.5, 1.0], benediktus = [150, 0.4, 0.95], sakrament = [-10, 0.5, 0.9], barbarossaplatz = [15, 4.0, 0.8], alltours = [140, 0.9, 0.8], hafenpavillon = [55, 0.8, 1.2],
	burg_linn = [-140, 1.3, 0.9], dicker_turm = [30, 0.5, 1.4],
	margareta = [-20, 0.3, 0.95], hoehlenblick = [30, 0.4, 1.3], zeitfeld = [15, 0.4, 0.8], triton = [160, 0.9, 0.8], osterath_mill = [40, 0.4, 1.3], training_plane = [-15, 0.8, 0.45], lauvenburg = [-115, 0.4, 0.9],
	weisser_turm = [30, 0.3, 1.0], friedhof_heerdt = [-70, 0.9, 1.0], moschee = [-28, 0.4, 1.0],
	durchdringung = [-127, 0.6, 1.0], anker = [5, 0.9, 1.0], handweiser = [-12, 0.6, 1.0], goldstapel = [-20, 0.4, 1.0], schutzsegel = [20, 0.4, 1.0], amboss = [-37, 0.8, 1.2], radschlaeger = [-26, 0.5, 1.0], radschlaeger_2 = [-72, 0.5, 1.0], figuren = [0, 0.7, 1.0],
	uerdingen_peter = [-150, 0.4, 1.0], haus_zum_haus = [-130, 0.6, 1.0], obertor = [-135, 0.6, 1.0], trinsenturm = [60, 0.3, 1.0], peter_paul = [160, 0.3, 0.9], suitbertus = [-60, 0.3, 0.9], zollhaus = [-10, 0.3, 1.0],
	stephanus = [135, 0.2, 0.9], nikolaus = [75, 0.15, 0.9], lank_water_tower = [60, 0.2, 1.0]}

var cam := Camera3D.new()
var stage := Node3D.new()


func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	var a := OS.get_cmdline_user_args()
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-44, 52, 0)
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 600
	root.add_child(sun)
	var e := Environment.new()
	e.background_mode = Environment.BG_SKY
	e.sky = Sky.new()
	var sm := ShaderMaterial.new()
	sm.shader = load("res://shaders/sky.gdshader")
	e.sky.sky_material = sm
	e.ambient_light_source = Environment.AMBIENT_SOURCE_DISABLED
	var we := WorldEnvironment.new()
	we.environment = e
	root.add_child(we)
	cam.near = 0.3
	cam.far = 9000
	cam.fov = 50
	root.add_child(cam)
	root.add_child(stage)
	cam.make_current()
	for id in a.slice(1) if a.size() > 1 else Landmarks.ids() + ["skyline"]:
		for c in stage.get_children(): c.free()
		if id == "skyline": _skyline()
		else: _one(id)
		for i in 4: await process_frame
		root.get_texture().get_image().save_png("%s/%s.png" % [a[0], id.replace(":", "_")])
	stage.free()
	quit()


func _env() -> Environment:
	return (root.find_children("*", "WorldEnvironment", true, false)[0] as WorldEnvironment).environment


func _ground(y: float, col: Color, size := 20000.0, at := Vector2.ZERO, depth := 20000.0) -> void:
	var g := MeshInstance3D.new()
	var p := PlaneMesh.new()
	p.size = Vector2(size, depth)
	g.mesh = p
	g.position = Vector3(at.x, y, at.y)
	g.material_override = Cyclist.cel(col, 0, 0)
	stage.add_child(g)


func _one(id: String) -> void:
	var plain := id.begins_with("plain:")
	id = id.trim_prefix("plain:")
	var side_of := id.get_slice("@", 1) if "@" in id else ""
	id = id.get_slice("@", 0)
	cam.fov = 50
	_env().fog_enabled = false
	var s := Landmarks.site(id)
	var node := Landmarks.make(id)
	stage.add_child(node)
	for i in node.get_children():          # always the wanted version, whatever the distance
		i.visibility_range_begin = 0
		i.visibility_range_end = 0
		i.visible = node.get_child_count() == 1 or (i.get_index() == 1) == plain
		i.set_surface_override_material(0, Landmarks._material("paint", false))
		if i.mesh.get_surface_count() > 1: i.set_surface_override_material(1, Landmarks._material("ink", false))
	var v: Array = VIEW.get(id, [25, 0.3, 1.0]).duplicate()
	if side_of != "": v[0] = side_of.to_float()
	var bridge: bool = s.has("line")
	_ground(0.0, Color("4fa3d8") if bridge else Color("8fd06a"))
	if bridge: _road(id)
	var dir := Vector3(sin(deg_to_rad(v[0])), 0, cos(deg_to_rad(v[0])))
	var size := maxf(s.reach * 1.05, s.tall * 0.62)
	var dist: float = size / tan(deg_to_rad(25.0)) * v[2] * 1.15
	cam.position = dir * dist + Vector3.UP * maxf(2.0, s.tall * v[1])
	cam.look_at(Vector3(0, s.tall * 0.45, 0))
	var rider := Cyclist.new()
	stage.add_child(rider)
	var side := Vector3(dir.z, 0, -dir.x)
	var foot: Vector3 = dir * (s.reach + 3.0) + side * s.reach * 0.3
	if bridge:                              # on the deck, in the right-hand lane
		var f := Landmarks._frame(id)
		var p: Vector2 = f.a + f.u * f.long * 0.55 + f.n * f.wide * 0.38 - f.mid
		foot = Vector3(p.x, Landmarks._deck(f, f.long * 0.55) - Landmarks.RIVER, p.y)
	rider.position = foot
	rider.rotation.y = v[0] * PI / 180.0 + 1.2


## A plain grey road where the map will lay the real one.
func _road(id: String) -> void:
	var f := Landmarks._frame(id)
	for i in range(1, f.deck.size()):
		var m := []
		for d in [f.deck[i - 1], f.deck[i]]:
			var p: Vector2 = f.a + f.u * d[0] - f.mid
			m.append(Vector3(p.x, d[1] - Landmarks.RIVER - 0.5, p.y))
		var kit := Landmarks.Kit.new()
		kit.bar(m[0], m[1], f.wide, 1.0, Color("7b8194"))
		var r := MeshInstance3D.new()
		r.mesh = kit.mesh()
		r.set_surface_override_material(0, Landmarks._material("paint", false))
		stage.add_child(r)


func _skyline() -> void:
	var eye := Vector2(860, 1150)            # the meadow on the Oberkassel side, between the two bridges
	for id: String in Landmarks.ids():
		var s := Landmarks.site(id)
		var p := Landmarks.to_city(s.lat, s.lon) - eye
		var n := Landmarks.make(id)
		stage.add_child(n)
		n.position = Vector3(p.x, GROUND if s.base is String else s.base, p.y)
	_ground(28.2, Color("4fa3d8"))
	_ground(33.0, Color("8fd06a"), 700.0, Vector2(-120.0, 220.0), 900.0)
	_ground(GROUND, Color("9fcf86"), 9000.0, Vector2(4500 + 400, 0))
	_ground(GROUND, Color("9fcf86"), 9000.0, Vector2(0, 4500 + 1130), 9000.0)
	cam.position = Vector3(0, 35.0, 0)
	cam.fov = 60
	cam.look_at(Vector3(300, 85, 398))
	var e := _env()                               # the game's fog
	e.fog_enabled = true
	e.fog_mode = Environment.FOG_MODE_DEPTH
	e.fog_depth_begin = 160
	e.fog_depth_end = 470
	e.fog_depth_curve = 1.4
	e.fog_light_color = Color(0.50, 0.82, 0.95)
	e.fog_sky_affect = 0.0
	var rider := Cyclist.new()
	stage.add_child(rider)
	rider.position = Vector3(6, 33.0, 6)
