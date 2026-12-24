class_name Daylight extends Node3D
## Time of day: where the sun stands, how its light and the shadows look, sky, haze, lit windows, street lamps and the lamps of the
## bicycle. Every shader reads the same few values (shader_globals in project.godot), so the whole world changes together.

const MODES := {"day": "Midday", "morning": "Misty morning", "evening": "Evening sun", "night": "Night", "clock": "As outside now"}
# sun: height and direction in degrees; light and dim: what is multiplied to the lit and to the shaded side; sky: at the horizon and
# above; air: metres in which the haze takes two thirds of the colour; lamps: how much of the city's light is on
const LOOKS := {
	"day": {sun = Vector2(44, 52), light = Vector3(1, 1, 1), dim = Vector3(1, 1, 1), haze = Color(0.50, 0.82, 0.95), zenith = Color(0.045, 0.24, 0.72), air = 1700.0, lamps = 0.0},
	"morning": {sun = Vector2(17, 118), light = Vector3(1.0, 0.93, 0.82), dim = Vector3(0.88, 0.90, 0.96), haze = Color(0.86, 0.86, 0.80), zenith = Color(0.24, 0.47, 0.74), air = 420.0, lamps = 0.0},
	"evening": {sun = Vector2(13, -62), light = Vector3(1.04, 0.80, 0.56), dim = Vector3(0.78, 0.66, 0.80), haze = Color(0.98, 0.68, 0.44), zenith = Color(0.20, 0.24, 0.55), air = 1300.0, lamps = 0.45},
	"night": {sun = Vector2(38, 70), light = Vector3(0.27, 0.34, 0.56), dim = Vector3(0.24, 0.28, 0.46), haze = Color(0.10, 0.13, 0.27), zenith = Color(0.012, 0.02, 0.09), air = 900.0, lamps = 1.0},
}
const LIGHTS := 5                  # street lamps that really throw light: the ones nearest to the rider
const LAMPS := [0, 1, 2, 14, 15, 16]      # numbers in Furniture.KINDS

var mode := "day"
var look: Dictionary = LOOKS.day
var gloom := 0.0                    # 0 clear ... 1 heavy clouds, see Weather
var sun := DirectionalLight3D.new()
var beam := SpotLight3D.new()      # the front lamp of the bicycle
var pools: Array[OmniLight3D] = []
var _air: Environment
var _wait := 0.0


func _init(air: Environment) -> void:
	_air = air
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 80
	add_child(sun)
	beam.light_color = Color(1.0, 0.95, 0.82)
	beam.spot_range = 45.0
	beam.spot_angle = 15.0
	beam.spot_attenuation = 0.7
	beam.visible = false
	add_child(beam)
	for i in LIGHTS:
		var l := OmniLight3D.new()
		l.light_color = Color(1.0, 0.80, 0.50)
		l.omni_range = 15.0
		l.omni_attenuation = 0.9
		l.visible = false
		add_child(l)
		pools.append(l)


func set_mode(what: String) -> void:
	mode = what if MODES.has(what) else "day"
	_wait = 0.0
	apply(outside() if mode == "clock" else LOOKS[mode])


static func mix(a: Dictionary, b: Dictionary, t: float) -> Dictionary:
	var out := {}
	for k: String in a: out[k] = lerp(a[k], b[k], t)
	return out


## How high the sun stands over Düsseldorf, and whether it is still rising. unix: seconds, UTC.
static func sun_now(unix: float) -> Array:
	var day := fposmod(unix / 86400.0, 365.2422)                          # 1970 began on 1 January
	var tilt := deg_to_rad(-23.44) * cos(TAU * (day + 10.0) / 365.2422)
	var turn := (fposmod(unix / 3600.0, 24.0) + Streets.LON / 15.0 - 12.0) / 24.0 * TAU
	return [rad_to_deg(asin(sin(deg_to_rad(Streets.LAT)) * sin(tilt) + cos(deg_to_rad(Streets.LAT)) * cos(tilt) * cos(turn))), turn < 0.0]


static func outside(unix := Time.get_unix_time_from_system()) -> Dictionary:
	var now := sun_now(unix)
	var high: float = now[0]
	var low: Dictionary = LOOKS.morning if now[1] else LOOKS.evening
	if high < 1.0:
		return mix(LOOKS.night, low, smoothstep(-8.0, 1.0, high))
	return mix(low, LOOKS.day, smoothstep(3.0, 16.0, high))


func apply(to: Dictionary) -> void:
	look = to
	if gloom > 0.0:
		look = to.duplicate()
		var grey := (to.haze as Color).get_luminance()
		look.haze = (to.haze as Color).lerp(Color(grey * 0.80, grey * 0.84, grey * 0.92), gloom)
		look.zenith = (to.zenith as Color).lerp(Color(grey * 0.42, grey * 0.47, grey * 0.58), gloom * 0.9)
		look.light = (to.light as Vector3).lerp(Vector3.ONE * (to.light as Vector3).length() * 0.42 * Vector3(0.95, 1.0, 1.08), gloom)
		look.dim = (to.dim as Vector3) * lerpf(1.0, 0.94, gloom)
		look.air = float(to.air) * lerpf(1.0, 0.45, gloom)
	sun.rotation_degrees = Vector3(-look.sun.x, look.sun.y, 0)
	RenderingServer.global_shader_parameter_set("sun_light", look.light)
	RenderingServer.global_shader_parameter_set("sun_dim", look.dim)
	RenderingServer.global_shader_parameter_set("haze", Vector3(look.haze.r, look.haze.g, look.haze.b))
	RenderingServer.global_shader_parameter_set("haze_paint", look.haze)
	RenderingServer.global_shader_parameter_set("zenith", Vector3(look.zenith.r, look.zenith.g, look.zenith.b))
	RenderingServer.global_shader_parameter_set("haze_air", look.air)
	RenderingServer.global_shader_parameter_set("lamps", look.lamps)
	_air.fog_light_color = look.haze


## Fog thickness with the horizon in view, see World.load_route.
func density() -> float:
	return 1.0 / float(look.air)


## at: the rider in the world, lamp: the front lamp on the bicycle, which shines from there and so lights nothing behind it, origin: of the route. The nearest lamps light up the street.
func update(dt: float, at: Vector3, bike: Basis, lamp: Vector3, origin: Vector2, riding: bool) -> void:
	_wait -= dt
	if mode == "clock" and _wait < -60.0:
		apply(outside())
	var dark: float = smoothstep(0.35, 0.9, look.lamps)
	beam.visible = dark > 0.0 and riding
	beam.light_energy = 2.2 * dark
	if beam.visible:
		beam.global_transform = Transform3D(bike, at + bike * (lamp + Vector3(0, 0, -0.05))).rotated_local(Vector3.RIGHT, -0.055)
	if _wait > 0.0:
		return
	_wait = 0.3 if mode != "clock" else _wait
	var things := Things.shared()
	var spots := []
	if dark > 0.0 and things:
		var here := Vector2(at.x, at.z) + origin + Vector2(-bike.z.x, -bike.z.z) * 12.0
		for i in things.inside(Rect2(here, Vector2.ZERO).grow(60.0)):
			if things.kinds[i] in LAMPS:
				spots.append([things.place(i).distance_squared_to(here), i])
		spots.sort()
	for k in pools.size():
		pools[k].visible = k < spots.size()
		if pools[k].visible:
			var p := things.place(spots[k][1]) - origin
			pools[k].position = Vector3(p.x, at.y + (7.0 if things.kinds[spots[k][1]] == 2 else 4.4), p.y)
			pools[k].light_energy = 1.0 * dark
