class_name Vehicles extends RefCounted
## Cars, vans, buses, trams and ships: which there are, how often, in which colours, and what they are painted with.
## The shapes are drawn by tools/make_vehicles.gd, which writes models/vehicles/*.res. Fronts look towards +z.

## What a corner of a mesh is made of (UV.x), see shaders/vehicle.gdshader.
enum Stuff {PAINT, FIXED, GLASS, HEAD, TAIL, BRAKE, PANE, SIGN, FOAM, PORT, STARBOARD, MASTHEAD, BLINK, CABIN, HULL, STRIPE}      # the last two: small boats, see moor()

## Cars: how many of a hundred parked ones and of a hundred moving ones, and where in PAINTS their colours are.
const CARS := {
	"hatch": [25, 24, "all"], "estate": [17, 17, "all"], "saloon": [9, 11, "dark"], "suv": [20, 17, "all"], "mini": [11, 6, "old"], "ecar": [8, 9, "all"],
	"van": [4, 4, "work"], "bus_van": [3, 3, "all"], "delivery": [1, 5, "work"], "taxi": [1, 3, "taxi"], "camper": [1, 1, "camper"]}
## Grey, black and white on two of three cars, then blue and red, as on German roads.
const PAINTS := {
	"all": ["8d939d", "a9aeb6", "6a707b", "545a66", "bfc4ca", "3a3e49", "343843", "444955", "2f333d", "eceef0", "f3f4f4", "e4e6e8", "2f5b9c", "27406e", "4d86bd", "a82a32", "b93a36", "6f7a5c", "b08a5e", "3f6b66", "d98a35", "7f8fa3"],
	"dark": ["3a3e49", "343843", "444955", "2f333d", "545a66", "8d939d", "a9aeb6", "eceef0", "27406e", "5a2f36"],
	"old": ["b93a36", "d8b23c", "4d86bd", "2f5b9c", "e4e6e8", "8d939d", "5f8f6a", "2a2d35", "9fc3d6", "d9793f", "c9cdd2"],
	"work": ["eef0f1", "f3f4f4", "e9ebec", "eef0f1", "a9aeb6", "545a66", "2f5b9c", "e2b52f"],
	"taxi": ["efe6c4"], "camper": ["f1efe7", "8fb0b8", "b4bba0", "d9835c"]}
## Ships on the Rhine, in the order in which they come by.
const FLEET: PackedStringArray = ["barge_container", "barge_tanker", "excursion", "barge_coal", "convoy", "barge_gravel", "hotel", "barge_hatch", "barge_container", "barge_hatch"]
const BOATS: PackedStringArray = ["ferry", "sailboat", "motorboat"]
## Covers and stripes of small boats; every fourth has its hull in this colour and the stripes white.
const COVERS: PackedStringArray = ["2f5b9c", "27406e", "2f5b9c", "7c2f3a", "2f6a58", "343843", "3f7f93", "b9a47c", "a83a35", "6a707b"]
const TRAM := 9.6                  # length of one of the three parts of a tram
const WIRE := 5.5 + 0.24           # above the rails, see Trams
const NEAR := 95.0                 # from here on the simple shapes do, measured from the middle of a piece of land
const SEEN := 330.0

static var _meshes := {}           # only used on the main thread
static var _look: ShaderMaterial
static var _moored: ShaderMaterial


## A number from 0 up -> [which car, its paint]; the same number always gives the same car.
static func pick(luck: int, moving := false) -> Array:
	var roll := luck % 100
	for what: String in CARS:
		roll -= CARS[what][1 if moving else 0]
		if roll < 0:
			var tones: Array = PAINTS[CARS[what][2]]
			return [what, Color(str(tones[(luck / 100) % tones.size()]))]
	return ["hatch", Color("8d939d")]


## Adds a parked car to a MultiMesh buffer: 12 numbers for the place, 3 for the paint, and which car it is.
static func park(buf: PackedFloat32Array, p: Vector3, turn: float, luck: int) -> void:
	var car := pick(luck)
	_put(buf, p, turn, Vector3.ONE, car[1], CARS.keys().find(car[0]))


## Adds a ship at its berth. variant: as in tools/build_ground.py, the length of a passenger ship, or for a barge from 6 on: at anchor in the river.
static func moor(buf: PackedFloat32Array, what: String, p: Vector3, turn: float, variant: int) -> void:
	var tone := Color(str(PAINTS.old[variant % 10]))
	if what == "ship": _put(buf, p, turn, Vector3(0.965, 1.0, 0.78) if variant > 60 else Vector3(0.8, 0.86, 0.75), tone, CARS.size() + FLEET.find("hotel" if variant > 60 else "excursion"))
	elif what == "barge": _put(buf, p, turn, Vector3.ONE if variant >= 6 else Vector3(0.86, 0.95, 0.84), tone, CARS.size() + FLEET.find(["barge_container", "barge_tanker", "barge_coal", "barge_gravel", "barge_hatch"][variant % 5]))
	elif what == "ferry": _put(buf, p, turn, Vector3.ONE, tone, CARS.size() + FLEET.size() + BOATS.find(what))
	else:
		var luck := absi(hash([roundi(p.x * 4.0), roundi(p.z * 4.0), variant]))
		_put(buf, p, turn, Vector3.ONE * (variant / 85.0), Color(COVERS[luck % COVERS.size()]), CARS.size() + FLEET.size() + BOATS.find(what))
		if luck / 100 % 4 == 0: buf[-1] += 0.5


static func _put(buf: PackedFloat32Array, p: Vector3, turn: float, size: Vector3, tone: Color, which: int) -> void:
	var c := cos(turn)
	var n := sin(turn)
	buf.append_array([c * size.x, 0.0, n * size.z, p.x, 0.0, size.y, 0.0, p.y, -n * size.x, 0.0, c * size.z, p.z, tone.r, tone.g, tone.b, float(which)])


## Shows the cars or ships of such a buffer: for each kind one MultiMesh close by and one of simple shapes further away.
static func show(node: Node3D, buf: PackedFloat32Array, near := NEAR, seen := SEEN) -> void:
	var names := PackedStringArray(CARS.keys()) + FLEET + BOATS
	var kinds := {}
	for i in range(0, buf.size(), 16):
		(kinds.get_or_add(int(buf[i + 15]), []) as Array).append(i)
	for kind: int in kinds:
		var own := PackedFloat32Array()
		for i: int in kinds[kind]:
			own.append_array(buf.slice(i, i + 12))
			own.append_array([1.0, 1.0, 1.0, 1.0])      # without colours of their own the renderer mixes up the custom data
			own.append_array(buf.slice(i + 12, i + 16))
		for far in 2:
			var mm := MultiMesh.new()
			mm.transform_format = MultiMesh.TRANSFORM_3D
			mm.use_colors = true
			mm.use_custom_data = true
			mm.mesh = mesh(names[kind] + ("_far" if far else ""))
			mm.instance_count = own.size() / 20
			mm.buffer = own
			var i := MultiMeshInstance3D.new()
			i.multimesh = mm
			i.material_override = look() if kind < CARS.size() else _berth()
			i.visibility_range_begin = near if far else 0.0
			i.visibility_range_end = seen if far else near
			if far: i.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			node.add_child(i)


## Ships at rest: lamps on in the cabins.
static func _berth() -> ShaderMaterial:
	if _moored == null:
		_moored = look(true)
		_moored.set_shader_parameter("inside", 0.8)
		_moored.set_shader_parameter("seat", -9.0)
	return _moored


## A ship under way with the water it stirs up.
static func ship(what: String, speed: float) -> MeshInstance3D:
	var i := node(what, Color(str(PAINTS.old[randi() % 10])), 320.0)
	drive(i, 0.0, 1.0, 0.0)
	(i.material_override as ShaderMaterial).set_shader_parameter("seat", -9.0)
	var box := i.mesh.get_aabb()
	var sheet := PlaneMesh.new()
	sheet.size = Vector2(56.0, box.size.z + 162.0)
	sheet.center_offset = Vector3(0, 0.30, box.get_center().z - 78.0)
	var m := ShaderMaterial.new()
	m.shader = preload("res://shaders/wake.gdshader")
	m.set_shader_parameter("size", Vector2(box.size.z / 2.0, box.size.x / 2.0))
	m.set_shader_parameter("speed", speed)
	var foam := MeshInstance3D.new()
	foam.mesh = sheet
	foam.material_override = m
	foam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	i.add_child(foam)
	return i


static func mesh(what: String) -> Mesh:
	if not _meshes.has(what): _meshes[what] = load("res://models/vehicles/%s.res" % what)
	return _meshes[what]


## The material for a crowd of them, each with its paint in the custom data; or with `own` one for a single vehicle.
static func look(own := false, ink := 1.7) -> ShaderMaterial:
	if _look and not own: return _look
	var m := ShaderMaterial.new()
	m.shader = preload("res://shaders/vehicle.gdshader")
	var o := ShaderMaterial.new()
	o.shader = preload("res://shaders/ink.gdshader")
	o.set_shader_parameter("px", ink)
	o.set_shader_parameter("welded", true)
	m.next_pass = o
	if not own: _look = m
	return m


## One that moves, see drive(). Its simple shape takes over from `far` metres on.
static func node(what: String, paint := Color.WHITE, far := 60.0) -> MeshInstance3D:
	var i := MeshInstance3D.new()
	i.mesh = mesh(what)
	i.material_override = look(true)
	var m := i.material_override as ShaderMaterial
	m.set_shader_parameter("paint", Vector3(paint.r, paint.g, paint.b))
	m.set_shader_parameter("seat", 2.02 if what.begins_with("rail") else 1.62)
	m.set_shader_parameter("luck", randf())
	if ResourceLoader.exists("res://models/vehicles/%s_far.res" % what):
		var f := MeshInstance3D.new()
		f.mesh = mesh(what + "_far")
		f.material_override = i.material_override
		f.visibility_range_begin = far
		f.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		i.visibility_range_end = far
		i.add_child(f)
	return i


## roll: how far the wheels have turned, in radians; lit and brake: 0 ... 1.
static func drive(i: MeshInstance3D, roll: float, lit: float, brake: float) -> void:
	var m := i.material_override as ShaderMaterial
	m.set_shader_parameter("roll", fmod(roll, TAU))
	m.set_shader_parameter("lit", lit)
	m.set_shader_parameter("inside", lit)
	m.set_shader_parameter("brake", brake)


## Writes line and destination on the signs of a tram or a bus, in the amber of their lamps.
static func sign(i: MeshInstance3D, line: String, to: String) -> void:
	for s: Array in i.mesh.get_meta("signs", []):
		var l := Label3D.new()
		l.text = (line + "  " + to).strip_edges()
		l.font_size = 64
		var wide := ThemeDB.fallback_font.get_string_size(l.text, HORIZONTAL_ALIGNMENT_LEFT, -1, l.font_size).x
		l.pixel_size = minf(float(s[2]) * 0.80 / l.font_size, float(s[1]) * 0.94 / wide)
		l.outline_size = 0
		l.modulate = Color("ffb52e")
		l.double_sided = false
		l.transform = s[0]
		l.visibility_range_end = 120.0
		i.add_child(l)


static var _beams := {}
static var _glow: ShaderMaterial


## The light of the lamps on the road, and round the lamps themselves. Goes on a vehicle that moves.
static func beam(i: MeshInstance3D, what: String) -> void:
	if not _beams.has(what):
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var lamp: Vector3 = i.mesh.get_meta("lamp", Vector3(0.6, 0.7, 2.0))
		var quad := func(p: Array, corner: Array, n: Vector3) -> void:
			for k: int in [0, 1, 2, 0, 2, 3]:
				st.set_normal(n)
				st.set_uv([Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)][k])
				st.set_uv2(corner[k])
				st.add_vertex(p[k])
		var front := i.mesh.get_aabb().end.z
		quad.call([Vector3(-3.4, 0.04, front - 0.3), Vector3(3.4, 0.04, front - 0.3), Vector3(3.4, 0.04, front + 13.0), Vector3(-3.4, 0.04, front + 13.0)], [Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO], Vector3.UP)
		for s: float in [-1.0, 1.0]:
			var at := Vector3(lamp.x * s, lamp.y, lamp.z)
			quad.call([at, at, at, at], [Vector2(-0.7, -0.7), Vector2(0.7, -0.7), Vector2(0.7, 0.7), Vector2(-0.7, 0.7)], Vector3.BACK)
		_beams[what] = st.commit()
	if _glow == null:
		_glow = ShaderMaterial.new()
		_glow.shader = preload("res://shaders/headlight.gdshader")
	var b := MeshInstance3D.new()
	b.mesh = _beams[what]
	b.material_override = _glow
	b.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	b.extra_cull_margin = 1.0
	i.add_child(b)
