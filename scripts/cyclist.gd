class_name Cyclist extends Node3D
## A rider from RiderKit on a bike from BikeKit. Faces -z.
## P(f, y, x): f = forward, y = up, x = right. Metres.

const CEL := preload("res://shaders/cel.gdshader")
const INK := preload("res://shaders/ink.gdshader")
const LENS := preload("res://shaders/bike_lamp.gdshader")
const GLOW := preload("res://shaders/bike_glow.gdshader")
const BB := Vector2(0.0, 0.28)        # bottom bracket
const CRANK := 0.17
const BLACK := Color("23273a")

static var folder := ""                # "light/" while the other riders are built

var bike := "road"
var who := "woman"
var outfit := {}                      # what the rider wears, see RiderKit.outfit
var kit: Dictionary                   # the bike's entry in BikeKit.BIKES
var grips := {}                       # side -> where the hand rests
var head := Node3D.new()
var tails: Array[Node3D] = []         # what hangs from the hair, sways
var flying: Array[ShaderMaterial] = []  # the hair whose tips fly in the wind
var beat := 0.0
var rolled := 0.0                     # the wheel's angle at the last pose
var wind := 0.0                       # metres per second, softened
var body: Array[Node3D] = []          # hidden in first person
var skeleton := Skeleton3D.new()      # bones as in RiderKit.rest
var wheels: Array[Node3D] = []
var cranks := Node3D.new()
var pedals: Array[Node3D] = []
var shoes: Array[Node3D] = []
var front_lamp := Vector3.ZERO         # where the light comes from
var screen_speed := Label3D.new()
var screen_power := Label3D.new()


static func cel(col: Color, rim := 0.0, ink := 2.2) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = CEL
	m.set_shader_parameter("col", col)
	m.set_shader_parameter("rim", rim)
	if ink > 0.0:
		var o := ShaderMaterial.new()
		o.shader = INK
		o.set_shader_parameter("px", ink)
		m.next_pass = o
	return m


static func P(f: float, y: float, x := 0.0) -> Vector3:
	return Vector3(x, y, -f)


func _init(which := "road", figure := "woman", wear := {}) -> void:
	bike = which
	who = figure
	outfit = RiderKit.outfit(wear)
	kit = BikeKit.BIKES[bike]
	_build_bike()
	_build_cockpit()
	_build_lamps()
	_build_rider()
	pose(0.0, 0.0)


# --- bike

## The bike is modelled in CAD (art/), see tools/import_bike.gd.
func _build_bike() -> void:
	BikeKit.build(bike, "body", self, outfit)
	BikeKit.bottles(bike, self, outfit)
	for c: Vector2 in [kit.rear, kit.front]:
		var w := Node3D.new()
		w.position = P(c.x, c.y)
		add_child(w)
		wheels.append(w)
		BikeKit.build(bike, "wheel", w, outfit)
		Neon.on_wheel(bike, w, outfit)
	if kit.groups.has("cassette"): BikeKit.build(bike, "cassette", wheels[0])
	add_child(cranks)
	cranks.position = P(BB.x, BB.y)
	BikeKit.build(bike, "cranks", cranks, outfit)
	Neon.on_frame(bike, self, outfit)
	for s in [-1, 1]:
		var pedal := Node3D.new()
		add_child(pedal)
		pedals.append(pedal)
		BikeKit.build(bike, "pedal", pedal).rotation.y = PI if s < 0 else 0.0   # axle towards the crank
		if kit.label == "": continue
		var name := Label3D.new()
		name.text = kit.label
		name.font_size = 64
		name.outline_size = 0
		name.pixel_size = 0.0007
		add_child(name)
		var along := P(0.436, 0.424).normalized()
		var x: Vector3 = along * s
		var z := Vector3(s, 0, 0)
		name.transform = Transform3D(Basis(x, z.cross(x), z), P(0.25, 0.527, s * 0.0215))
		name.double_sided = false


## What the CAD model leaves out: the cables, and the live numbers on the bike computer.
func _build_cockpit() -> void:
	for s in [-1, 1]:
		for path: Array in kit.both: _cable(path, s)
	for path: Array in kit.single: _cable(path, 1)
	var unit := Node3D.new()
	add_child(unit)
	unit.position = P(kit.computer.x, kit.computer.y)
	unit.rotation.x = 0.34
	for l in [[screen_speed, 110, -0.019], [screen_power, 74, 0.012]]:
		l[0].font_size = l[1]
		l[0].pixel_size = 0.00019
		l[0].outline_size = 0
		l[0].modulate = Color("14203c")
		l[0].rotation.x = -PI / 2
		l[0].position = Vector3(0, 0.0080, l[2])
		unit.add_child(l[0])
	show_on_computer("--", "--")


## A white lamp below the computer and a red one on the seatpost, lit from the evening on, see Daylight.
func _build_lamps() -> void:
	front_lamp = P(kit.computer.x + 0.022, kit.computer.y - 0.036)
	for x: Array in [[front_lamp, Vector3(0.034, 0.030, 0.066), Color("fff4d6"), 0.0], [P(kit.tail_lamp.x, kit.tail_lamp.y), Vector3(0.034, 0.056, 0.030), Color("ff1c22"), PI]]:
		var lamp := Node3D.new()
		lamp.position = x[0]
		lamp.rotation.y = x[3]
		add_child(lamp)
		var body := MeshInstance3D.new()
		body.mesh = Shape.soft_box(x[1], 0.3)
		body.material_override = cel(BLACK, 0.0, 1.0)
		var lens := MeshInstance3D.new()
		lens.mesh = Shape.soft_box(Vector3(x[1].x * 0.82, x[1].y * 0.82, 0.010), 0.4)
		lens.position.z = -x[1].z / 2.0
		var glow := MeshInstance3D.new()
		glow.mesh = QuadMesh.new()
		glow.position.z = -x[1].z / 2.0 - 0.006
		glow.extra_cull_margin = 3.0
		glow.set_meta("glow", true)
		for part: Array in [[lens, LENS], [glow, GLOW]]:
			var m := ShaderMaterial.new()
			m.shader = part[1]
			m.set_shader_parameter("tint", x[2])
			part[0].material_override = m
			part[0].cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		for n: Node3D in [body, lens, glow]: lamp.add_child(n)


func _cable(path: Array, side: int) -> void:
	var i := MeshInstance3D.new()
	i.mesh = Shape.loft(path.map(func(p: Vector3) -> Vector3: return P(p.x, p.y, p.z * side)), [0.0028, 0.0028, 0.0028, 0.0028], Vector3.RIGHT, 14)
	i.material_override = cel(BLACK, 0.35, 0.8)
	add_child(i)


func show_on_computer(speed: String, power: String) -> void:
	screen_speed.text = speed
	screen_power.text = power + " W"


# --- rider

func _build_rider() -> void:
	add_child(skeleton)
	var rest := RiderKit.rest(who)
	for i in rest.size():
		skeleton.add_bone("bone%d" % i)
		skeleton.set_bone_rest(i, rest[i])
		skeleton.set_bone_pose(i, rest[i])
	for piece: Array in [["jersey", ""], ["jersey", "arms"], ["bibs", ""]]:
		var mesh := RiderKit.build(who, RiderKit.file(who, outfit, piece[0], piece[1]), skeleton, piece[0], outfit)
		mesh.skin = skeleton.create_skin_from_rest_transforms()
		mesh.skeleton = NodePath("..")
		if piece == ["jersey", ""]: body.append(mesh)
	for i in 2:
		var s: int = [-1, 1][i]
		var grip := P(kit.grip.x, kit.grip.y, s * kit.grip.z)
		grips[s] = grip
		var arm := RiderKit.arm(who, s, kit.grip)
		skeleton.set_bone_pose(3 + i * 4, arm[0])
		skeleton.set_bone_pose(4 + i * 4, arm[1])
		# hands and shoes are sculpted for the left and mirrored for the right
		var hand := RiderKit.build(who, RiderKit.file(who, outfit, "gloves"), self, "gloves", outfit)
		hand.position = grip
		hand.scale.x = -s
		var shoe := Node3D.new()
		add_child(shoe)
		shoes.append(shoe)
		RiderKit.build(who, RiderKit.file(who, outfit, "shoes"), shoe, "shoes", outfit).scale.x = -s
	add_child(head)
	head.position = P(RiderKit.HEAD.x, RiderKit.HEAD.y)
	head.rotation.x = -0.04
	RiderKit.build(who, who + "_head", head, "eyes", outfit)
	RiderKit.build(who, RiderKit.file(who, outfit, "hair"), head, "hair", outfit)
	if outfit.glasses.model != "none": RiderKit.build(who, "%s_glasses_%s" % [who, outfit.glasses.model], head, "glasses", outfit)
	RiderKit.build(who, RiderKit.file(who, outfit, "helmet"), head, "helmet", outfit)
	if RiderKit.WEAR.helmet[outfit.helmet.model].straps: RiderKit.build(who, who + "_straps", head)
	var hair: Dictionary = RiderKit.WEAR.hair[RiderKit.hair_style(who, outfit)]
	if not hair.has("tail"): return
	for s: int in [1, -1] if hair.has("pair") else [1]:
		var tail := Node3D.new()
		head.add_child(tail)
		tail.position = hair.at * Vector3(s, 1, 1)
		tails.append(tail)
		var hangs := RiderKit.build(who, RiderKit.file(who, outfit, "hair", "tail"), tail, "hair", outfit)
		hangs.scale.x = s
		if s > 0 and hair.has("loose"):
			for k in hangs.mesh.get_surface_count():
				var m: ShaderMaterial = hangs.get_surface_override_material(k)
				flying.append(m)
				if m.next_pass: flying.append(m.next_pass)
		if s < 0:      # the same materials for both
			for k in hangs.mesh.get_surface_count(): hangs.set_surface_override_material(k, tails[0].get_child(0).get_surface_override_material(k))


func set_first_person(on: bool) -> void:
	head.visible = not on
	for n in body:
		n.visible = not on


## The wind takes the tips of long hair: hardly at rest, wide and fast at speed.
func _fly(wheel: float) -> void:
	var dt := get_process_delta_time() if is_inside_tree() else 0.0
	if dt > 0.0: wind = lerpf(wind, minf(absf(wrapf(wheel - rolled, -PI, PI)) * kit.wheel / dt, 20.0), 1.0 - exp(-dt * 2.0))
	rolled = wheel
	beat = fmod(beat + dt * (1.6 + wind * 0.75), TAU * 5.0)      # five turns: the slower wave (0.6) closes there as well
	var far: float = RiderKit.WEAR.hair[RiderKit.hair_style(who, outfit)].loose * lerpf(0.12, 1.0, smoothstep(0.0, 11.0, wind))
	for m in flying:
		m.set_shader_parameter("loose", far)
		m.set_shader_parameter("beat", beat)


## Angles in radians: crank from cadence, wheel from distance ridden.
func pose(crank: float, wheel: float) -> void:
	for w in wheels:
		w.rotation.x = -wheel
	cranks.rotation.x = -crank
	for t in tails: t.rotation = Vector3(0.10 * sin(crank * 2.0), 0, 0.16 * sin(crank)) * RiderKit.WEAR.hair[RiderKit.hair_style(who, outfit)].sway
	if not flying.is_empty(): _fly(wheel)
	for i in 2:
		var s: int = [-1, 1][i]
		var a := crank + (PI if i == 0 else 0.0)
		var c := BB + Vector2(sin(a), cos(a)) * CRANK
		var tilt := 0.22 + 0.16 * sin(a + 2.2)    # ankle movement
		var fwd := Vector2(cos(tilt), -sin(tilt))
		var up := Vector2(sin(tilt), cos(tilt))
		var level := Basis(Vector3.RIGHT, -tilt)
		pedals[i].transform = Transform3D(level, P(c.x, c.y, s * 0.122))
		var heel := c + up * 0.022 - fwd * 0.075
		shoes[i].transform = Transform3D(level, P(heel.x, heel.y, s * 0.122))
		var ank := heel + up * 0.078 - fwd * 0.046
		var leg := RiderKit.leg(s, ank)
		skeleton.set_bone_pose(1 + i * 4, leg[0])
		skeleton.set_bone_pose(2 + i * 4, leg[1])
